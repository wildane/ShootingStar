extends CanvasLayer
class_name MapOverlay

# ==========================================================
# RADAR MAP (Part A)
# Panel overlay dalam HUD. Permainan TIDAK dipause; pemain dan mob
# terus bergerak. Semasa pemain bergerak, radar scan grid dalam radius
# RADIUS_SCAN sekitar pemain dan simpan kawasan yang sudah dilalui
# dalam memori (tiada simpan fail). Kawasan belum dilalui kekal gelap.
# ==========================================================

const WARNA_AKSEN: Color = Color("67cdeb")
const WARNA_TEKS: Color = Color("b9efff")
const RADIUS_SCAN: float = 420.0
const SAIZ_SEL: float = 20.0
const RADIUS_PAPARAN: float = 480.0
const SELANG_SCAN: float = 0.12

var _pemain: Node2D = null
var _id_pemain: int = 0
var _terbuka: bool = false
## Rekod kawasan dilalui dalam memori: Vector2i sel -> true.
var _dilalui: Dictionary = {}
var _masa_scan: float = 0.0
var _pos_scan: Vector2 = Vector2.INF

var _akar: PanelContainer
var _kanvas: Control
var _butang_tutup: Button


func _init() -> void:
	name = "MapOverlay"
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_bina_ui()
	set_process(true)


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
	if berubah and _terbuka and is_instance_valid(_kanvas):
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
