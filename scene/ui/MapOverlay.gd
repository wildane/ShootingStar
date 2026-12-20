extends CanvasLayer
class_name MapOverlay

# ==========================================================
# RADAR MAP (Part A + Part B)
# Panel overlay dalam HUD. Permainan TIDAK dipause; pemain dan mob
# terus bergerak. Radar scan grid dalam radius RADIUS_SCAN sekitar
# pemain. Rekod kawasan dilalui disimpan ikut pemain: fail JSON lokal
# untuk SP, dan server (ikut email) untuk MP. Data rosak diabaikan.
# ==========================================================

const WARNA_AKSEN: Color = Color("67cdeb")
const WARNA_TEKS: Color = Color("b9efff")
const RADIUS_SCAN: float = 420.0
const SAIZ_SEL: float = 20.0
const RADIUS_PAPARAN: float = 480.0
const SELANG_SCAN: float = 0.12
const SELANG_SIMPAN: float = 10.0
const FAIL_RADAR_LOKAL := "user://pemain_radar.json"
const DATA_SEL_MAKS: int = 50000

var _pemain: Node2D = null
var _id_pemain: int = 0
var _terbuka: bool = false
## Rekod kawasan dilalui dalam memori: Vector2i sel -> true.
var _dilalui: Dictionary = {}
var _masa_scan: float = 0.0
var _pos_scan: Vector2 = Vector2.INF
var _masa_simpan: float = 0.0
var _kotor: bool = false
var _multiplayer: bool = false

var _akar: PanelContainer
var _kanvas: Control
var _butang_tutup: Button


func _init() -> void:
	name = "MapOverlay"
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_multiplayer = NetworkManager.aktif
	_bina_ui()
	set_process(true)
	if _multiplayer:
		if not NetworkManager.init_received.is_connected(_on_init_radar):
			NetworkManager.init_received.connect(_on_init_radar)
		_terapkan_data_radar(NetworkManager.radar_tersimpan, true)
	else:
		_muat_radar_lokal()


# ==========================================================
# UI
# ==========================================================
func _bina_ui() -> void:
	_akar = PanelContainer.new()
	_akar.name = "Akar"
	_akar.anchor_left = 0.0
	_akar.anchor_top = 0.0
	_akar.anchor_right = 0.0
	_akar.anchor_bottom = 0.0
	_akar.offset_left = 8.0
	_akar.offset_top = 96.0
	_akar.offset_right = 224.0
	_akar.offset_bottom = 338.0
	_akar.mouse_filter = Control.MOUSE_FILTER_STOP
	_akar.visible = false
	var gaya := StyleBoxFlat.new()
	gaya.bg_color = Color(0.02, 0.06, 0.09, 0.94)
	gaya.border_color = Color(WARNA_AKSEN, 0.7)
	gaya.set_border_width_all(1)
	gaya.set_corner_radius_all(6)
	gaya.content_margin_left = 8.0
	gaya.content_margin_right = 8.0
	gaya.content_margin_top = 6.0
	gaya.content_margin_bottom = 6.0
	_akar.add_theme_stylebox_override("panel", gaya)
	add_child(_akar)

	var susun := VBoxContainer.new()
	susun.add_theme_constant_override("separation", 4)
	_akar.add_child(susun)

	var baris := HBoxContainer.new()
	baris.add_theme_constant_override("separation", 6)
	susun.add_child(baris)

	var tajuk := Label.new()
	tajuk.text = "RADAR"
	tajuk.add_theme_font_size_override("font_size", 11)
	tajuk.add_theme_color_override("font_color", WARNA_TEKS)
	tajuk.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	baris.add_child(tajuk)

	var jarak := Control.new()
	jarak.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jarak.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris.add_child(jarak)

	_butang_tutup = Button.new()
	_butang_tutup.name = "ButangTutup"
	_butang_tutup.text = "TUTUP"
	_butang_tutup.focus_mode = Control.FOCUS_NONE
	_butang_tutup.add_theme_font_size_override("font_size", 9)
	_butang_tutup.add_theme_color_override("font_color", WARNA_AKSEN)
	_butang_tutup.pressed.connect(tutup)
	baris.add_child(_butang_tutup)

	_kanvas = Control.new()
	_kanvas.name = "KanvasRadar"
	_kanvas.custom_minimum_size = Vector2(200.0, 188.0)
	_kanvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kanvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_kanvas.clip_contents = true
	_kanvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kanvas.draw.connect(_lukis_radar)
	susun.add_child(_kanvas)

	var petunjuk := Label.new()
	petunjuk.text = "Gelap = belum dilalui"
	petunjuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	petunjuk.add_theme_font_size_override("font_size", 7)
	petunjuk.add_theme_color_override("font_color", Color(WARNA_TEKS, 0.75))
	petunjuk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	susun.add_child(petunjuk)


# ==========================================================
# BUKA / TUTUP
# ==========================================================
func terbuka() -> bool:
	return _terbuka


## Buka panel radar. Parameter kamera/hud dikekalkan untuk keserasian
## panggilan lama; radar kini tidak menukar kamera dan tidak pause game.
func buka(kamera_peta = null, kamera_pemain = null, hud = null,
		pusat: Vector2 = Vector2.ZERO, pemain: Node2D = null) -> void:
	if _terbuka:
		return
	var calon: Node2D = null
	if pemain != null and is_instance_valid(pemain):
		calon = pemain
	elif kamera_peta is Node2D and kamera_pemain == null and hud == null:
		calon = kamera_peta
	elif is_instance_valid(kamera_pemain) and kamera_pemain.get_parent() is Node2D:
		calon = kamera_pemain.get_parent() as Node2D
	if calon != null:
		_pemain = calon
	elif not is_instance_valid(_pemain):
		var p := get_tree().get_first_node_in_group("Player")
		if p is Node2D:
			_pemain = p as Node2D
	if is_instance_valid(_pemain):
		var id_baru := int(_pemain.get_instance_id())
		if _id_pemain != 0 and _id_pemain != id_baru:
			# Rekod ikut pemain sendiri; jangan bawa rekod pemain lain.
			_dilalui.clear()
		_id_pemain = id_baru
		_rekod_scan()
	_terbuka = true
	_akar.visible = true
	if is_instance_valid(_kanvas):
		_kanvas.queue_redraw()


func tutup() -> void:
	if not _terbuka:
		return
	_terbuka = false
	if is_instance_valid(_akar):
		_akar.visible = false
	if _kotor:
		simpan_sekarang()


func _exit_tree() -> void:
	if _kotor:
		simpan_sekarang()


# ==========================================================
# INPUT
# ==========================================================
func _input(event: InputEvent) -> void:
	if not _terbuka:
		return
	if event.is_action_pressed("ui_cancel"):
		tutup()
		get_viewport().set_input_as_handled()


# ==========================================================
# SCAN RADAR (memori sesi sahaja)
# ==========================================================
func _process(delta: float) -> void:
	if not is_instance_valid(_pemain):
		var p := get_tree().get_first_node_in_group("Player")
		if p is Node2D:
			_pemain = p as Node2D
		else:
			return
	_masa_scan += delta
	if _pos_scan == Vector2.INF or _masa_scan >= SELANG_SCAN:
		_masa_scan = 0.0
		_rekod_scan()
	_masa_simpan += delta
	if _kotor and _masa_simpan >= SELANG_SIMPAN:
		_masa_simpan = 0.0
		simpan_sekarang()
	if _terbuka and is_instance_valid(_kanvas):
		_kanvas.queue_redraw()


func _rekod_scan() -> void:
	if not is_instance_valid(_pemain):
		return
	var pos: Vector2 = _pemain.global_position
	var tengah := Vector2i(floori(pos.x / SAIZ_SEL), floori(pos.y / SAIZ_SEL))
	var jejari := int(ceil(RADIUS_SCAN / SAIZ_SEL)) + 1
	var r2: float = RADIUS_SCAN * RADIUS_SCAN
	var berubah := false
	for dx in range(-jejari, jejari + 1):
		for dy in range(-jejari, jejari + 1):
			var sel := Vector2i(tengah.x + dx, tengah.y + dy)
			if _dilalui.has(sel):
				continue
			var pusat := Vector2((float(sel.x) + 0.5) * SAIZ_SEL,
				(float(sel.y) + 0.5) * SAIZ_SEL)
			if pusat.distance_squared_to(pos) <= r2:
				_dilalui[sel] = true
				berubah = true
	_pos_scan = pos
	if berubah:
		_kotor = true
		if _terbuka and is_instance_valid(_kanvas):
			_kanvas.queue_redraw()


func radius_scan() -> float:
	return RADIUS_SCAN


func sel_diterokai(pos_dunia: Vector2) -> bool:
	var sel := Vector2i(floori(pos_dunia.x / SAIZ_SEL), floori(pos_dunia.y / SAIZ_SEL))
	return _dilalui.has(sel)


func bilangan_sel_diterokai() -> int:
	return _dilalui.size()


func kosongkan_rekod() -> void:
	_dilalui.clear()
	_pos_scan = Vector2.INF
	if _terbuka and is_instance_valid(_kanvas):
		_kanvas.queue_redraw()


func paksa_scan() -> void:
	_rekod_scan()


# ==========================================================
# SIMPAN / MUAT RADAR (Part B)
# ==========================================================
func data_radar() -> Array:
	var hasil: Array = []
	for sel in _dilalui.keys():
		if typeof(sel) == TYPE_VECTOR2I:
			hasil.append(sel.x)
			hasil.append(sel.y)
	return hasil


## Baca senarai sel [x,y,x,y...] dengan selamat. Data rosak -> kosong.
func _baca_sel(mentah) -> Dictionary:
	var hasil: Dictionary = {}
	if typeof(mentah) != TYPE_ARRAY:
		return hasil
	if mentah.size() % 2 != 0 or mentah.size() > DATA_SEL_MAKS * 2:
		return hasil
	for i in range(0, mentah.size(), 2):
		var x = mentah[i]
		var y = mentah[i + 1]
		if not ((typeof(x) == TYPE_INT or typeof(x) == TYPE_FLOAT) \
				and (typeof(y) == TYPE_INT or typeof(y) == TYPE_FLOAT)):
			return {}
		var fx := float(x)
		var fy := float(y)
		if not is_finite(fx) or not is_finite(fy) or absf(fx) > 100000.0 or absf(fy) > 100000.0:
			return {}
		hasil[Vector2i(int(fx), int(fy))] = true
	return hasil


func _terapkan_data_radar(mentah, ganti: bool) -> void:
	var sel := _baca_sel(mentah)
	if ganti:
		_dilalui = sel
	else:
		for k in sel.keys():
			_dilalui[k] = true
	_pos_scan = Vector2.INF
	if _terbuka and is_instance_valid(_kanvas):
		_kanvas.queue_redraw()


func muat_data_radar(mentah) -> void:
	_terapkan_data_radar(mentah, true)


func _kunci_lokal() -> String:
	var sm := get_node_or_null("/root/SaveManager")
	var slot := ""
	if sm != null:
		slot = str(sm.get("slot_aktif"))
	if slot != "":
		return "slot:" + slot
	return "lokal"


func _muat_radar_lokal() -> void:
	if not FileAccess.file_exists(FAIL_RADAR_LOKAL):
		return
	var f := FileAccess.open(FAIL_RADAR_LOKAL, FileAccess.READ)
	if f == null:
		return
	var teks := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(teks) != OK or typeof(j.data) != TYPE_DICTIONARY:
		# Fail rosak: mula kosong, jangan crash.
		_dilalui.clear()
		return
	_terapkan_data_radar(j.data.get(_kunci_lokal(), []), true)


func _simpan_radar_lokal() -> void:
	var data: Dictionary = {}
	if FileAccess.file_exists(FAIL_RADAR_LOKAL):
		var f0 := FileAccess.open(FAIL_RADAR_LOKAL, FileAccess.READ)
		if f0 != null:
			var j0 := JSON.new()
			var ok0 := j0.parse(f0.get_as_text()) == OK
			f0.close()
			if ok0 and typeof(j0.data) == TYPE_DICTIONARY:
				data = j0.data
	data[_kunci_lokal()] = data_radar()
	var f := FileAccess.open(FAIL_RADAR_LOKAL, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()


## Simpan sekarang (dipanggil berkala, masa tutup peta, atau keluar dunia).
func simpan_sekarang() -> void:
	if _multiplayer:
		if NetworkManager.is_ready and str(NetworkManager.get("user_id")) != "":
			NetworkManager.send({"type": "radar_simpan", "sel": data_radar()})
			_kotor = false
		return
	_simpan_radar_lokal()
	_kotor = false


func _on_init_radar(_data) -> void:
	if not _multiplayer:
		return
	# Init/reconnect server: gabung sel server dengan memori semasa supaya
	# tiada rekod hilang dan rekod pemain lain tidak bercampur.
	_terapkan_data_radar(NetworkManager.radar_tersimpan, false)


# ==========================================================
# LUKISAN RADAR
# ==========================================================
func _lukis_radar() -> void:
	if not is_instance_valid(_kanvas):
		return
	var w: float = _kanvas.size.x
	var h: float = _kanvas.size.y
	if w <= 0.0 or h <= 0.0:
		return
	_kanvas.draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), Color(0.01, 0.025, 0.04, 1.0))
	if not is_instance_valid(_pemain):
		return
	var pos: Vector2 = _pemain.global_position
	var tengah := Vector2(w * 0.5, h * 0.5)
	var skala: float = minf(w, h) / (2.0 * RADIUS_PAPARAN)
	if skala <= 0.0:
		return
	var asal_dunia := pos - tengah / skala
	var akhir_dunia := pos + (Vector2(w, h) - tengah) / skala
	var min_x := floori(asal_dunia.x / SAIZ_SEL)
	var max_x := floori(akhir_dunia.x / SAIZ_SEL)
	var min_y := floori(asal_dunia.y / SAIZ_SEL)
	var max_y := floori(akhir_dunia.y / SAIZ_SEL)
	var saiz_layar: float = SAIZ_SEL * skala
	for cx in range(min_x, max_x + 1):
		for cy in range(min_y, max_y + 1):
			var sel := Vector2i(cx, cy)
			if not _dilalui.has(sel):
				continue
			var pusat := Vector2((float(cx) + 0.5) * SAIZ_SEL,
				(float(cy) + 0.5) * SAIZ_SEL)
			var layar := tengah + (pusat - pos) * skala
			var saiz := Vector2(saiz_layar, saiz_layar)
			_kanvas.draw_rect(Rect2(layar - saiz * 0.5, saiz),
				Color(0.20, 0.55, 0.65, 0.95))
	# Cincin radius scan dan penanda posisi pemain.
	_kanvas.draw_arc(tengah, RADIUS_SCAN * skala, 0.0, TAU, 48,
		Color(WARNA_AKSEN, 0.45), 1.0)
	_kanvas.draw_circle(tengah, 3.0, WARNA_AKSEN)
