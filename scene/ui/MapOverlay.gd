extends CanvasLayer
class_name MapOverlay

const SafeArea := preload("res://scene/ui/SafeArea.gd")

# ==========================================================
# MAP RINGAN (client-side sahaja)
# Peta hanya melukis bentuk statik dunia yang kekal sekali (asteroid besar,
# The Gate, The Aqua Husk, pulau Koloni Ant, dan dinding statik level), titik
# pemain, titik kapal, marker waypoint pilihan pemain, label "The Gate", nama
# kapal di sebelah marker kapal, dan kawasan dijelajah client-side (ingatan
# sahaja). Tiada simpan data peta, tiada server/save, dan tiada viewport besar.
# ==========================================================

const TEMA_PERABOT := preload("res://scene/ui/TemaPerabot.gd")
const WARNA_AKSEN: Color = Color("67cdeb")
const WARNA_TEKS: Color = Color("b9efff")
const RADIUS_PAPARAN: float = 480.0
## Panel peta: latar hitam dengan sempadan merah bergerigi.
const WARNA_BINGKAI: Color = Color(1.0, 0.22, 0.22, 1.0)
const WARNA_LATAR_MAP: Color = Color(0.0, 0.0, 0.0, 1.0)
## Garis bentuk pulau/planet dalam map.
const WARNA_PULAU: Color = Color(1.0, 0.78, 0.42, 1.0)
## Garis struktur statik kekal (dinding level, The Gate, The Aqua Husk, asteroid).
const WARNA_STATIK: Color = Color(0.92, 0.99, 1.0, 1.0)
## Isian lembut kawasan yang sudah dijelajah dan sempadannya.
const WARNA_DIJELAJAH: Color = Color(0.16, 0.30, 0.36, 0.92)
const WARNA_SEMPADAN_DIJELAJAH: Color = Color(1.0, 0.28, 0.28, 0.72)
## Grid halus latar peta (alpha rendah supaya tidak terlalu terang).
const WARNA_GRID: Color = Color(0.55, 0.84, 0.95, 0.10)
const WARNA_GRID_UTAMA: Color = Color(0.60, 0.88, 0.98, 0.16)
const SAIZ_GRID_DUNIA: float = 32.0
## Jejak kawasan dijelajah: grid ringan client-side, tiada simpan/server.
const SAIZ_SEL_DIJELAJAH: float = 24.0
const RADIUS_DIJELAJAH_KAKI: int = 5
const RADIUS_DIJELAJAH_KAPAL: int = 8
const SEL_DIJELAJAH_MAKS: int = 20000
var _skill_sel_baharu: int = 0
const JARAK_KEMAS_DIJELAJAH: float = 10.0
const TEBAL_BINGKAI_PETA: float = 4.0
const WARNA_PENANDA: Color = Color("ff5c7a")
const WARNA_PEMAIN: Color = Color("3b9dff")
const WARNA_KAPAL: Color = Color("4dff7a")
const WARNA_LOKASI: Color = Color(0.82, 0.95, 1.0, 0.95)
const ZOOM_MIN: float = 0.5
const ZOOM_MAKS: float = 3.0
const ZOOM_LANGKAH: float = 1.25
## Hadkan redraw marker dynamic ke ~10 fps semasa peta dibuka.
const SELANG_LUKIS: float = 0.10
const RADIUS_TEKAN_PENANDA: float = 16.0
const RADIUS_SAMPAI_PENANDA: float = 70.0
const JARAK_SERET_MIN: float = 6.0
const SKRIP_PENANDA_DUNIA := preload("res://scene/ui/PenandaDunia.gd")
const SKRIP_KOMPAS := preload("res://scene/ui/KompasPenanda.gd")
## Panjang sub-segmen struktur statik dalam world px.
const SEGMEN_STRUKTUR_LANGKAH: float = 16.0
const FAIL_PENANDA_LOKAL := "user://pemain_penanda.json"
## Posisi lalai label The Gate / The Aqua Husk tidak dipaparkan sebagai label.
const TEMPAT_GATE_POS := Vector2(141.0, 186.0)
## Kumpulan objek dinamik/perabot/pintu binaan yang TIDAK dilukis pada peta.
## Jika StaticBody2D atau ibu bapanya dalam kumpulan ini, ia diabaikan.
const GRUP_BUKAN_STATIK: Array[String] = [
	"Player", "BuildGrid", "Furniture", "PerabotNeutral", "Pintu",
	"SolarModule", "PowerInverter", "Smelter", "Relau", "Storage",
	"SpaceFactory", "Turret", "ResearchTable", "Kitchen", "ChargingStation",
	"StesenCas", "Drone", "DroneDeployer", "Spaceship",
	"Meteorit", "MeteoritLombongMP", "Asteroid", "BatuLombong",
	"BungaNektar", "KristalMadu", "SarangLebah", "Ikan", "Fish",
	"BegBarang", "Mayat", "MayatServer", "mob", "enemy", "enemies",
	"enemy_mp", "Raider", "miniboss", "Lebah", "BiomeLebah",
]
## Kumpulan bentuk dunia kekal yang dilukis sekali (tanpa Biome Lebah).
const GRUP_BENTUK_DUNIA: Array[String] = ["Asteroid", "BiomeKoloniAnt"]

var _pemain: Node2D = null
var _terbuka: bool = false
## Cache segmen statik dunia: [Vector2 a, Vector2 b, Color warna, float tebal].
var _segmen_statik: Array = []
## Jejak kawasan dijelajah dalam ingatan (client-side; tiada fail/server).
var _kawasan_dijelajah: Dictionary = {}
var _pos_dijelajah_terakhir: Vector2 = Vector2.INF
var _versi_dijelajah: int = 0
var _versi_latar_dilukis: int = -1
var _label_kapal_dilukis: Array[String] = []
var _peta_pusat_semasa: Vector2 = Vector2.ZERO
var _peta_tengah_semasa: Vector2 = Vector2.ZERO
var _peta_skala_semasa: float = 0.0
var _peta_saiz_semasa: Vector2 = Vector2.ZERO
var _label_gate: Dictionary = {}
var _statik_siap: bool = false
var _kira_bina_statik: int = 0
var _kira_lukis_statik: int = 0
## Rekod ringkas lukisan terakhir untuk ujian/pengesahan (bukan state gameplay).
var _pemain_dilukis: bool = false
var _pemain_dalam_kapal_dilukis: bool = false
var _marker_pemain_dunia: Vector2 = Vector2.INF
var _marker_kapal_dunia: Array[Vector2] = []
var _label_dilukis: Array[String] = []
## Part D: waypoint, pan dan compass.
var _zoom: float = 1.0
var _sentuhan: Dictionary = {}
var _jarak_pinch: float = 0.0
var _pinch_aktif: bool = false
var _ada_penanda: bool = false
var _penanda: Vector2 = Vector2.INF
var _penanda_kotor: bool = false
var _penanda_dunia: Node2D = null
var _dipan: bool = false
var _pusat_pan: Vector2 = Vector2.ZERO
var _seret_tengah: bool = false
var _seret_aktif: bool = false
var _seret_mula: Vector2 = Vector2.ZERO
var _pos_seret_akhir: Vector2 = Vector2.ZERO
var _sudut_kompas: float = 99.0
var _teks_kompas: String = ""
var _masa_lukis: float = 0.0

var _akar: PanelContainer
var _bingkai: Control
var _kanvas: Control
var _latar: ColorRect
var _lapisan_latar: Node2D
var _lapisan_statik: Node2D
var _butang_tutup: Button
var _butang_tengah: Button
var _butang_zoom_masuk: Button
var _butang_zoom_keluar: Button
var _kompas: Node2D = null
## Jarak compass di atas bumbung visual kapal (px).
const JIDAR_KOMPAS_KAPAL: float = 10.0


func _init() -> void:
	name = "MapOverlay"
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if not is_in_group("PetaOverlay"):
		add_to_group("PetaOverlay")
	_bina_ui()
	_siapkan_lapisan_statik()
	set_process(true)
	# Marker waypoint sentiasa client-side (fail klien) untuk SP dan MP.
	_muat_penanda_lokal()
	_kemas_kompas()


# ==========================================================
# UI (semua teks English)
# ==========================================================
func _bina_ui() -> void:
	_akar = PanelContainer.new()
	_akar.name = "Akar"
	# Panel hampir penuh skrin, masih dalam HUD.
	_akar.anchor_left = 0.0
	_akar.anchor_top = 0.0
	_akar.anchor_right = 1.0
	_akar.anchor_bottom = 1.0
	_akar.offset_left = 8.0
	_akar.offset_top = 8.0 + SafeArea.inset_atas()
	_akar.offset_right = -8.0
	_akar.offset_bottom = -8.0
	_akar.mouse_filter = Control.MOUSE_FILTER_STOP
	_akar.visible = false
	# Tema butang ikut UI sedia ada; panel peta kekal hitam dengan sempadan
	# merah bergerigi (tiada bingkai cyan di dalam kanvas).
	var tema_map := TEMA_PERABOT.bina_tema()
	_akar.theme = tema_map
	var gaya_map := StyleBoxFlat.new()
	gaya_map.bg_color = WARNA_LATAR_MAP
	gaya_map.border_color = WARNA_BINGKAI
	gaya_map.set_border_width_all(int(TEBAL_BINGKAI_PETA))
	gaya_map.set_corner_radius_all(0)
	gaya_map.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	gaya_map.shadow_size = 8
	gaya_map.content_margin_left = TEBAL_BINGKAI_PETA
	gaya_map.content_margin_right = TEBAL_BINGKAI_PETA
	gaya_map.content_margin_bottom = TEBAL_BINGKAI_PETA
	gaya_map.content_margin_top = 8.0
	_akar.add_theme_stylebox_override("panel", gaya_map)
	add_child(_akar)
	# Lapisan sempadan bergerigi di atas panel (di bawah tidak menutup peta).
	_bingkai = Control.new()
	_bingkai.name = "BingkaiGerigiPeta"
	_bingkai.anchor_left = 0.0
	_bingkai.anchor_top = 0.0
	_bingkai.anchor_right = 1.0
	_bingkai.anchor_bottom = 1.0
	_bingkai.offset_left = 8.0
	_bingkai.offset_top = 8.0 + SafeArea.inset_atas()
	_bingkai.offset_right = -8.0
	_bingkai.offset_bottom = -8.0
	_bingkai.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bingkai.visible = false
	_bingkai.draw.connect(_lukis_bingkai_gerigi)
	_bingkai.resized.connect(_bingkai.queue_redraw)
	add_child(_bingkai)

	var susun := VBoxContainer.new()
	susun.add_theme_constant_override("separation", 4)
	_akar.add_child(susun)

	var margin_baris := MarginContainer.new()
	margin_baris.add_theme_constant_override("margin_left", 6)
	margin_baris.add_theme_constant_override("margin_right", 6)
	susun.add_child(margin_baris)

	var baris := HBoxContainer.new()
	baris.add_theme_constant_override("separation", 6)
	margin_baris.add_child(baris)

	var tajuk := Label.new()
	tajuk.name = "TajukMap"
	tajuk.text = "MAP"
	tajuk.add_theme_font_size_override("font_size", 12)
	tajuk.add_theme_color_override("font_color", WARNA_TEKS)
	tajuk.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	baris.add_child(tajuk)

	var jarak := Control.new()
	jarak.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jarak.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris.add_child(jarak)

	_butang_zoom_keluar = Button.new()
	_butang_zoom_keluar.name = "ButangZoomKeluar"
	_butang_zoom_keluar.text = "-"
	_butang_zoom_keluar.tooltip_text = "Zoom out"
	_butang_zoom_keluar.focus_mode = Control.FOCUS_NONE
	_butang_zoom_keluar.custom_minimum_size = Vector2(36.0, 32.0)
	_butang_zoom_keluar.add_theme_font_size_override("font_size", 16)
	_butang_zoom_keluar.pressed.connect(zoom_keluar)
	baris.add_child(_butang_zoom_keluar)

	_butang_zoom_masuk = Button.new()
	_butang_zoom_masuk.name = "ButangZoomMasuk"
	_butang_zoom_masuk.text = "+"
	_butang_zoom_masuk.tooltip_text = "Zoom in"
	_butang_zoom_masuk.focus_mode = Control.FOCUS_NONE
	_butang_zoom_masuk.custom_minimum_size = Vector2(36.0, 32.0)
	_butang_zoom_masuk.add_theme_font_size_override("font_size", 16)
	_butang_zoom_masuk.pressed.connect(zoom_masuk)
	baris.add_child(_butang_zoom_masuk)

	_butang_tengah = Button.new()
	_butang_tengah.name = "ButangTengah"
	# Ikon bulat gaya GPS locate-me: bulatan dengan titik di tengah.
	_butang_tengah.text = ""
	_butang_tengah.tooltip_text = "Center on player"
	_butang_tengah.focus_mode = Control.FOCUS_NONE
	_butang_tengah.custom_minimum_size = Vector2(38.0, 32.0)
	_butang_tengah.pressed.connect(tengah_pada_pemain)
	_butang_tengah.icon = _buat_ikon_lokasi()
	_butang_tengah.expand_icon = true
	_butang_tengah.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_butang_tengah.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_butang_tengah.add_theme_constant_override("icon_max_width", 24)
	baris.add_child(_butang_tengah)
	var ikon_lokasi := Control.new()
	ikon_lokasi.name = "IkonLokasi"
	ikon_lokasi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ikon_lokasi.visible = false
	_butang_tengah.add_child(ikon_lokasi)
	ikon_lokasi.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ikon_lokasi.draw.connect(_lukis_ikon_lokasi.bind(ikon_lokasi))
	ikon_lokasi.resized.connect(ikon_lokasi.queue_redraw)

	_butang_tutup = Button.new()
	_butang_tutup.name = "ButangTutup"
	_butang_tutup.text = "CLOSE"
	_butang_tutup.focus_mode = Control.FOCUS_NONE
	_butang_tutup.pressed.connect(tutup)
	baris.add_child(_butang_tutup)

	_kanvas = Control.new()
	_kanvas.name = "KanvasPeta"
	_kanvas.custom_minimum_size = Vector2(120.0, 120.0)
	_kanvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kanvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_kanvas.clip_contents = true
	_kanvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_kanvas.draw.connect(_lukis_peta)
	_kanvas.gui_input.connect(_on_kanvas_input)
	_kanvas.resized.connect(_kanvas.queue_redraw)
	susun.add_child(_kanvas)

	_latar = ColorRect.new()
	_latar.name = "LatarMap"
	_latar.color = WARNA_LATAR_MAP
	_latar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# show_behind_parent: di belakang lukisan marker _kanvas, tetapi di atas
	# latar panel. z_index negatif akan melukis di belakang latar panel.
	_latar.show_behind_parent = true
	_latar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_kanvas.add_child(_latar)


func _buat_ikon_lokasi() -> ImageTexture:
	var saiz := 28
	var img := Image.create(saiz, saiz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var pusat := Vector2(float(saiz - 1) * 0.5, float(saiz - 1) * 0.5)
	var warna := Color(0.85, 0.97, 1.0, 0.98)
	for y in saiz:
		for x in saiz:
			var d := Vector2(float(x), float(y)).distance_to(pusat)
			if absf(d - 9.0) <= 1.15 or d <= 3.0:
				img.set_pixel(x, y, warna)
	return ImageTexture.create_from_image(img)


func _lukis_ikon_lokasi(ikon: Control) -> void:
	if ikon == null or not is_instance_valid(ikon):
		return
	var saiz: Vector2 = ikon.size
	if saiz.x <= 0.0 or saiz.y <= 0.0:
		return
	var pusat: Vector2 = saiz * 0.5
	var jejari: float = minf(saiz.x, saiz.y) * 0.27
	var warna: Color = Color(0.85, 0.97, 1.0, 0.98)
	ikon.draw_arc(pusat, jejari, 0.0, TAU, 28, warna, 1.8, true)
	ikon.draw_circle(pusat, maxf(2.0, jejari * 0.30), warna)


func _siapkan_lapisan_statik() -> void:
	if not is_instance_valid(_kanvas):
		return
	if _lapisan_latar == null or not is_instance_valid(_lapisan_latar):
		_lapisan_latar = Node2D.new()
		_lapisan_latar.name = "LapisanLatarPeta"
		# Di atas latar panel, di bawah lapisan statik dan marker _kanvas.
		_lapisan_latar.show_behind_parent = true
		_lapisan_latar.visible = false
		_kanvas.add_child(_lapisan_latar)
		_lapisan_latar.draw.connect(_lukis_latar_peta)
	if _lapisan_statik != null and is_instance_valid(_lapisan_statik):
		return
	_lapisan_statik = Node2D.new()
	_lapisan_statik.name = "LapisanStatikMap"
	# show_behind_parent: garisan statik di atas latar panel dan di bawah
	# marker _kanvas. z_index negatif menyebabkan garisan tertutup latar panel.
	_lapisan_statik.show_behind_parent = true
	_lapisan_statik.visible = false
	_kanvas.add_child(_lapisan_statik)
	_lapisan_statik.draw.connect(_lukis_lapisan_statik)


## Sempadan panel merah bergerigi (dilukis dalam margin panel).
func _lukis_bingkai_gerigi() -> void:
	if _bingkai == null or not is_instance_valid(_bingkai):
		return
	var w: float = _bingkai.size.x
	var h: float = _bingkai.size.y
	if w <= 0.0 or h <= 0.0:
		return
	var langkah: float = 14.0
	var tinggi: float = 6.0
	var x: float = 0.0
	while x < w:
		var x_tengah: float = minf(x + langkah * 0.5, w)
		var x_hujung: float = minf(x + langkah, w)
		_bingkai.draw_colored_polygon(PackedVector2Array([
			Vector2(x, 0.0), Vector2(x_tengah, tinggi), Vector2(x_hujung, 0.0),
		]), WARNA_BINGKAI)
		_bingkai.draw_colored_polygon(PackedVector2Array([
			Vector2(x, h), Vector2(x_tengah, h - tinggi), Vector2(x_hujung, h),
		]), WARNA_BINGKAI)
		x += langkah
	var y: float = 0.0
	while y < h:
		var y_tengah: float = minf(y + langkah * 0.5, h)
		var y_hujung: float = minf(y + langkah, h)
		_bingkai.draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, y), Vector2(tinggi, y_tengah), Vector2(0.0, y_hujung),
		]), WARNA_BINGKAI)
		_bingkai.draw_colored_polygon(PackedVector2Array([
			Vector2(w, y), Vector2(w - tinggi, y_tengah), Vector2(w, y_hujung),
		]), WARNA_BINGKAI)
		y += langkah


# ==========================================================
# BUKA / TUTUP
# ==========================================================
func terbuka() -> bool:
	return _terbuka


## Buka panel peta. Parameter kamera/hud dikekalkan untuk keserasian
## panggilan lama; peta tidak menukar kamera dan tidak pause game.
func buka(kamera_peta = null, kamera_pemain = null, hud = null,
		pusat: Vector2 = Vector2.ZERO, pemain: Node2D = null) -> void:
	if LapisanPanelUI.ui_dikunci(self):
		tutup()
		return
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
	_terbuka = true
	_dipan = false
	_seret_tengah = false
	_seret_aktif = false
	_sentuhan.clear()
	_pinch_aktif = false
	_jarak_pinch = 0.0
	_akar.visible = true
	if _bingkai != null and is_instance_valid(_bingkai):
		_bingkai.visible = true
		_bingkai.queue_redraw()
	_masa_lukis = 0.0
	_pastikan_statik()
	_tanda_dijelajah_dari_pemain()
	_kemas_kompas()
	if is_instance_valid(_kanvas):
		_kanvas.queue_redraw()
	if _lapisan_latar != null and is_instance_valid(_lapisan_latar):
		_lapisan_latar.queue_redraw()


func tutup() -> void:
	if not _terbuka:
		return
	_terbuka = false
	_seret_tengah = false
	_seret_aktif = false
	_sentuhan.clear()
	_pinch_aktif = false
	_jarak_pinch = 0.0
	if is_instance_valid(_akar):
		_akar.visible = false
	if is_instance_valid(_bingkai):
		_bingkai.visible = false
	if _penanda_kotor:
		_simpan_penanda_lokal()
		_penanda_kotor = false
	_kemas_kompas()


func _exit_tree() -> void:
	_buang_penanda_dunia()
	_buang_kompas()
	if _penanda_kotor:
		_simpan_penanda_lokal()
		_penanda_kotor = false


# ==========================================================
# INPUT (pan + tekan marker)
# ==========================================================
func _input(event: InputEvent) -> void:
	if LapisanPanelUI.ui_dikunci(self):
		if _terbuka:
			tutup()
		return
	if not _terbuka:
		return
	if event.is_action_pressed("ui_cancel"):
		tutup()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMagnifyGesture:
		_ubah_zoom((event as InputEventMagnifyGesture).factor)
		get_viewport().set_input_as_handled()


func _on_kanvas_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_mula_seret(mb.position)
		else:
			_selesaikan_seret(mb.position)
		_kanvas.accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _seret_tengah:
			_kemas_kini_seret(mm.position)
			_kanvas.accept_event()
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_sentuhan[st.index] = st.position
		else:
			_sentuhan.erase(st.index)
		if _sentuhan.size() >= 2:
			_seret_tengah = false
			_seret_aktif = false
			_pinch_aktif = true
			_jarak_pinch = _jarak_dua_sentuhan()
		elif _pinch_aktif:
			if _sentuhan.is_empty():
				_pinch_aktif = false
				_jarak_pinch = 0.0
		else:
			if st.pressed:
				_mula_seret(st.position)
			else:
				_selesaikan_seret(st.position)
		_kanvas.accept_event()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _sentuhan.has(sd.index):
			_sentuhan[sd.index] = sd.position
		if _sentuhan.size() >= 2:
			var jarak := _jarak_dua_sentuhan()
			if _jarak_pinch > 0.0 and jarak > 0.0:
				_ubah_zoom(jarak / _jarak_pinch)
			_jarak_pinch = jarak
			_pinch_aktif = true
			_kanvas.accept_event()
		elif _seret_tengah:
			_kemas_kini_seret(sd.position)
			_kanvas.accept_event()


func _jarak_dua_sentuhan() -> float:
	if _sentuhan.size() < 2:
		return 0.0
	var pos: Array = _sentuhan.values()
	return (pos[0] as Vector2).distance_to(pos[1] as Vector2)


# ==========================================================
# ZOOM (kekal antara buka/tutup dalam sesi)
# ==========================================================
func zoom_semasa() -> float:
	return _zoom


func zoom_masuk() -> void:
	_ubah_zoom(ZOOM_LANGKAH)


func zoom_keluar() -> void:
	_ubah_zoom(1.0 / ZOOM_LANGKAH)


func _ubah_zoom(faktor: float) -> void:
	if not is_finite(faktor) or faktor <= 0.0:
		return
	var baharu := clampf(_zoom * faktor, ZOOM_MIN, ZOOM_MAKS)
	if absf(baharu - _zoom) < 0.0001:
		return
	_zoom = baharu
	if _terbuka and is_instance_valid(_kanvas):
		_kanvas.queue_redraw()


func _mula_seret(pos: Vector2) -> void:
	_seret_tengah = true
	_seret_aktif = false
	_seret_mula = pos
	_pos_seret_akhir = pos


func _kemas_kini_seret(pos: Vector2) -> void:
	if not _seret_tengah:
		return
	if not _seret_aktif:
		if pos.distance_to(_seret_mula) < JARAK_SERET_MIN:
			return
		_seret_aktif = true
		if not _dipan:
			_pusat_pan = _pusat_pandangan()
			_dipan = true
		_pos_seret_akhir = _seret_mula
	var skala := _skala_semasa()
	if skala > 0.0:
		_pusat_pan -= (pos - _pos_seret_akhir) / skala
	_pos_seret_akhir = pos
	# Redraw dihadkan oleh _process (~10 fps), bukan setiap event drag.


func _selesaikan_seret(pos: Vector2) -> void:
	if not _seret_tengah:
		return
	var diklik := not _seret_aktif
	_seret_tengah = false
	_seret_aktif = false
	if diklik:
		_tekan_peta(pos)


func _tekan_peta(pos_layar: Vector2) -> void:
	if not is_instance_valid(_pemain) or not is_instance_valid(_kanvas):
		return
	var skala := _skala_semasa()
	if skala <= 0.0:
		return
	if _ada_penanda and _skrin_untuk_dunia(_penanda).distance_to(pos_layar) <= RADIUS_TEKAN_PENANDA:
		buang_penanda()
		return
	var tengah: Vector2 = _kanvas.size * 0.5
	var dunia: Vector2 = _pusat_pandangan() + (pos_layar - tengah) / skala
	tetapkan_penanda(dunia)


func _skala_semasa() -> float:
	if not is_instance_valid(_kanvas):
		return 0.0
	if _kanvas.size.x <= 0.0 or _kanvas.size.y <= 0.0:
		return 0.0
	return minf(_kanvas.size.x, _kanvas.size.y) / (2.0 * RADIUS_PAPARAN) * _zoom


func _pusat_pandangan() -> Vector2:
	if _dipan:
		return _pusat_pan
	if is_instance_valid(_pemain):
		return _pemain.global_position
	return _pusat_pan


func _skrin_untuk_dunia(pos_dunia: Vector2) -> Vector2:
	if not is_instance_valid(_kanvas):
		return Vector2.ZERO
	var skala := _skala_semasa()
	return _kanvas.size * 0.5 + (pos_dunia - _pusat_pandangan()) * skala


func sedang_dipan() -> bool:
	return _dipan


## Kembali cepat ke posisi pemain (butang CENTER).
func tengah_pada_pemain() -> void:
	_dipan = false
	_seret_tengah = false
	_seret_aktif = false
	if is_instance_valid(_kanvas):
		_kanvas.queue_redraw()


# ==========================================================
# WAYPOINT / MARKER (Part D)
# ==========================================================
func ada_penanda() -> bool:
	return _ada_penanda


func posisi_penanda() -> Vector2:
	return _penanda if _ada_penanda else Vector2.INF


func data_penanda() -> Array:
	if not _ada_penanda:
		return []
	return [_penanda.x, _penanda.y]


func _baca_penanda(mentah) -> Dictionary:
	if typeof(mentah) != TYPE_ARRAY or mentah.size() != 2:
		return {"ada": false, "pos": Vector2.ZERO}
	var x = mentah[0]
	var y = mentah[1]
	if not ((typeof(x) == TYPE_INT or typeof(x) == TYPE_FLOAT) \
			and (typeof(y) == TYPE_INT or typeof(y) == TYPE_FLOAT)):
		return {"ada": false, "pos": Vector2.ZERO}
	var fx := float(x)
	var fy := float(y)
	if not is_finite(fx) or not is_finite(fy) or absf(fx) > 100000.0 or absf(fy) > 100000.0:
		return {"ada": false, "pos": Vector2.ZERO}
	return {"ada": true, "pos": Vector2(fx, fy)}


func _terapkan_penanda(mentah) -> void:
	var b := _baca_penanda(mentah)
	_ada_penanda = bool(b["ada"])
	_penanda = (b["pos"] as Vector2) if _ada_penanda else Vector2.INF
	_kemas_penanda_dunia()
	if _terbuka and is_instance_valid(_kanvas):
		_kanvas.queue_redraw()
	_kemas_kompas()


## Tunjukkan marker yang sama dalam dunia sebenar pada posisi dunia yang sama.
func _kemas_penanda_dunia() -> void:
	if not _ada_penanda:
		_buang_penanda_dunia()
		return
	if not is_instance_valid(_penanda_dunia):
		var akar: Node = get_parent()
		if akar == null or not akar.is_inside_tree():
			return
		if not (akar is Node2D):
			var adegan := get_tree().current_scene
			if adegan is Node2D:
				akar = adegan
		var nod: Node2D = SKRIP_PENANDA_DUNIA.new()
		nod.name = "PenandaDunia"
		akar.add_child(nod)
		_penanda_dunia = nod
	_penanda_dunia.global_position = _penanda


func _buang_penanda_dunia() -> void:
	if is_instance_valid(_penanda_dunia):
		_penanda_dunia.queue_free()
	_penanda_dunia = null


## Bila pemain sampai dekat marker, buang marker dari dunia, map, compass
## dan simpanan klien (SP & MP).
func _semak_sampai_penanda() -> void:
	if not _ada_penanda or not is_instance_valid(_pemain):
		return
	if _pemain.global_position.distance_to(_penanda) <= RADIUS_SAMPAI_PENANDA:
		buang_penanda()


## Letak atau pindah marker pada posisi dunia. Disimpan serta-merta.
func tetapkan_penanda(pos_dunia: Vector2) -> void:
	if not is_finite(pos_dunia.x) or not is_finite(pos_dunia.y):
		return
	_ada_penanda = true
	_penanda = pos_dunia
	_penanda_kotor = true
	_kemas_penanda_dunia()
	_simpan_penanda_lokal()
	_penanda_kotor = false
	if _terbuka and is_instance_valid(_kanvas):
		_kanvas.queue_redraw()
	_kemas_kompas()


func buang_penanda() -> void:
	if not _ada_penanda:
		return
	_ada_penanda = false
	_penanda = Vector2.INF
	_penanda_kotor = true
	_kemas_penanda_dunia()
	_simpan_penanda_lokal()
	_penanda_kotor = false
	if _terbuka and is_instance_valid(_kanvas):
		_kanvas.queue_redraw()
	_kemas_kompas()


## Kunci simpanan marker klien: SP ikut slot save, MP ikut email pemain.
func _kunci_penanda_lokal() -> String:
	if NetworkManager.aktif:
		var email := str(NetworkManager.get("email")).strip_edges().to_lower()
		if email != "":
			return "mp:" + email
	return _kunci_lokal()


func _kunci_lokal() -> String:
	var sm := get_node_or_null("/root/SaveManager")
	var slot := ""
	if sm != null:
		slot = str(sm.get("slot_aktif"))
	if slot != "":
		return "slot:" + slot
	return "lokal"


func _muat_penanda_lokal() -> void:
	if not FileAccess.file_exists(FAIL_PENANDA_LOKAL):
		return
	var f := FileAccess.open(FAIL_PENANDA_LOKAL, FileAccess.READ)
	if f == null:
		return
	var j := JSON.new()
	var ok := j.parse(f.get_as_text()) == OK
	f.close()
	if not ok or typeof(j.data) != TYPE_DICTIONARY:
		_terapkan_penanda([])
		return
	_terapkan_penanda(j.data.get(_kunci_penanda_lokal(), []))


func _simpan_penanda_lokal() -> void:
	var data: Dictionary = {}
	if FileAccess.file_exists(FAIL_PENANDA_LOKAL):
		var f0 := FileAccess.open(FAIL_PENANDA_LOKAL, FileAccess.READ)
		if f0 != null:
			var j0 := JSON.new()
			var ok0 := j0.parse(f0.get_as_text()) == OK
			f0.close()
			if ok0 and typeof(j0.data) == TYPE_DICTIONARY:
				data = j0.data
	var kunci := _kunci_penanda_lokal()
	if _ada_penanda:
		data[kunci] = data_penanda()
	else:
		data.erase(kunci)
	var f := FileAccess.open(FAIL_PENANDA_LOKAL, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()


func arah_ke_penanda() -> Vector2:
	if not _ada_penanda or not is_instance_valid(_pemain):
		return Vector2.ZERO
	var d: Vector2 = _penanda - _pemain.global_position
	if d.length_squared() < 0.0001:
		return Vector2.ZERO
	return d.normalized()


func jarak_penanda() -> float:
	if not _ada_penanda or not is_instance_valid(_pemain):
		return 0.0
	return _pemain.global_position.distance_to(_penanda)


## Arah relatif marker berbanding hadapan pemain (radian, 0 = depan).
func sudut_kompas_relatif() -> float:
	if not _ada_penanda or not is_instance_valid(_pemain):
		return 0.0
	var d: Vector2 = _penanda - _pemain.global_position
	if d.length_squared() < 0.0001:
		return 0.0
	var depan: Vector2 = _arah_pandang_pemain()
	if depan.length_squared() < 0.0001:
		depan = Vector2.UP
	return depan.angle_to(d)


## Sudut anak panah pada skrin: menunjuk terus ke arah marker dari pemain.
func sudut_kompas_dunia() -> float:
	if not _ada_penanda or not is_instance_valid(_pemain):
		return 0.0
	var d: Vector2 = _penanda - _pemain.global_position
	if d.length_squared() < 0.0001:
		return 0.0
	return d.angle() + PI * 0.5


func teks_kompas() -> String:
	if not _ada_penanda or not is_instance_valid(_pemain):
		return ""
	return "MARKER %d m" % int(round(jarak_penanda()))


func kompas_aktif() -> bool:
	return is_instance_valid(_kompas) and _kompas.visible and _kompas.is_inside_tree()


func _buang_kompas() -> void:
	if is_instance_valid(_kompas):
		_kompas.queue_free()
	_kompas = null


## Arah pandang pemain untuk kompas; fallback arah terakhir.
func _arah_pandang_pemain() -> Vector2:
	if is_instance_valid(_pemain):
		var spr_angkasa := _pemain.get_node_or_null("SpriteAngkasa") as Node2D
		if spr_angkasa != null and spr_angkasa.visible:
			var a := Vector2.UP.rotated(spr_angkasa.rotation)
			if a.length_squared() > 0.0001:
				return a.normalized()
		var spr_base := _pemain.get_node_or_null("SpriteBase") as Node2D
		if spr_base != null and spr_base.visible:
			var b := Vector2.DOWN.rotated(spr_base.rotation)
			if b.length_squared() > 0.0001:
				return b.normalized()
		var vel = _pemain.get("velocity")
		if typeof(vel) == TYPE_VECTOR2 and (vel as Vector2).length_squared() > 1.0:
			return (vel as Vector2).normalized()
	return Vector2.UP


## Posisi tempatan compass sebagai anak pemain: di atas label nama pemain.
func _posisi_kompas_lokal() -> Vector2:
	if is_instance_valid(_pemain):
		for anak in _pemain.get_children():
			if anak is Control and str(anak.name).begins_with("LabelNama_") and anak.visible:
				var lbl := anak as Control
				if lbl.size.y <= 0.0:
					lbl.reset_size()
				return Vector2(lbl.position.x + lbl.size.x * 0.5, lbl.position.y - 8.0)
	return Vector2(0.0, -17.0)


## Kapal tempatan yang sedang dipandu pemain ini (SP/MP, client-side).
## Kapal cermin dari server (dari_server) tidak dipakai supaya compass kekal
## pada kapal yang benar-benar dipandu oleh klien.
func _kapal_host_kompas() -> Node2D:
	if not is_instance_valid(_pemain) or not _pemain.is_inside_tree():
		return null
	var calon: Node2D = null
	for kapal in get_tree().get_nodes_in_group("Spaceship"):
		if kapal == null or not is_instance_valid(kapal) or not (kapal is Node2D):
			continue
		if kapal.is_queued_for_deletion():
			continue
		if bool(kapal.get_meta("dari_server", false)):
			continue
		var dipandu: bool = bool(kapal.call("dipandu")) if kapal.has_method("dipandu") \
			else bool(kapal.get("_dipandu"))
		if not dipandu:
			continue
		var pemandu = kapal.get("_pemain")
		if pemandu == _pemain:
			return kapal as Node2D
		# Fallback: sesi lama/MP mungkin belum sempat menetapkan _pemain pada
		# kapal, tetapi pemain sudah sah berada dalam kapal.
		if (pemandu == null or not is_instance_valid(pemandu)) and _dalam_kapal():
			calon = kapal as Node2D
	return calon if _dalam_kapal() else null


## Posisi tempatan compass di atas bumbung sprite kapal.
func _posisi_kompas_kapal_lokal(kapal: Node2D) -> Vector2:
	var separuh: float = 16.0
	var spr = kapal.get("_sprite")
	if spr is Sprite2D and (spr as Sprite2D).texture != null:
		var s := spr as Sprite2D
		separuh = absf(float(s.texture.get_height()) * s.scale.y) * 0.5
	else:
		var bentuk = kapal.get_node_or_null("CollisionShape2D")
		if bentuk is CollisionShape2D and (bentuk as CollisionShape2D).shape is CircleShape2D:
			separuh = ((bentuk as CollisionShape2D).shape as CircleShape2D).radius
	return Vector2(0.0, -separuh - JIDAR_KOMPAS_KAPAL)


func _kemas_kompas() -> void:
	var patut: bool = _ada_penanda and not _terbuka \
		and is_instance_valid(_pemain) and _pemain.is_inside_tree()
	if not patut:
		_buang_kompas()
		return
	# Bila pemain menaiki kapal, badan pemain disembunyikan. Pindahkan compass
	# sebagai anak kapal supaya ia terus kelihatan di atas kapal; bila turun,
	# hos kembali kepada pemain.
	var kapal := _kapal_host_kompas()
	var hos: Node2D = _pemain
	if kapal != null and is_instance_valid(kapal):
		hos = kapal
	if not is_instance_valid(_kompas):
		var nod: Node2D = SKRIP_KOMPAS.new()
		nod.name = "KompasPenanda"
		hos.add_child(nod)
		_kompas = nod
	elif _kompas.get_parent() != hos:
		if _kompas.get_parent() != null:
			_kompas.get_parent().remove_child(_kompas)
		hos.add_child(_kompas)
	_kompas.visible = true
	if hos == kapal:
		_kompas.position = _posisi_kompas_kapal_lokal(kapal)
	else:
		_kompas.position = _posisi_kompas_lokal()
	_kompas.rotation = -hos.global_rotation
	var sudut := sudut_kompas_dunia()
	if absf(angle_difference(_sudut_kompas, sudut)) > 0.005:
		_sudut_kompas = sudut
		if _kompas.has_method("set_sudut"):
			_kompas.call("set_sudut", sudut)


# ==========================================================
# PROSES RINGAN
# ==========================================================
func _process(delta: float) -> void:
	if not is_instance_valid(_pemain):
		var p := get_tree().get_first_node_in_group("Player")
		if p is Node2D:
			_pemain = p as Node2D
		else:
			_kemas_kompas()
			return
	_semak_sampai_penanda()
	_tanda_dijelajah_dari_pemain()
	if not _terbuka:
		_kemas_kompas()
		return
	# Peta dibuka: hanya redraw marker (~10 fps). Tiada scan dunia.
	_masa_lukis += delta
	if _masa_lukis >= SELANG_LUKIS:
		_masa_lukis = 0.0
		if is_instance_valid(_kanvas):
			_kanvas.queue_redraw()


## Tanda kawasan di sekeliling pemain sebagai sudah dijelajah (client-side,
## ingatan sahaja). Tiada simpan, tiada server dan tiada semakan nod dunia.
func _tanda_dijelajah_dari_pemain() -> void:
	if not is_instance_valid(_pemain) or not _pemain.is_inside_tree():
		return
	if _pemain.has_meta("local") and not bool(_pemain.get_meta("local")):
		return
	var pos: Vector2 = _posisi_pemain_map()
	if not pos.is_finite():
		return
	if _pos_dijelajah_terakhir.is_finite() \
			and _pos_dijelajah_terakhir.distance_to(pos) < JARAK_KEMAS_DIJELAJAH:
		return
	_pos_dijelajah_terakhir = pos
	_tanda_dijelajah_di(pos)


func _tanda_dijelajah_di(pos: Vector2) -> void:
	var sel_pusat := Vector2i(floori(pos.x / SAIZ_SEL_DIJELAJAH),
		floori(pos.y / SAIZ_SEL_DIJELAJAH))
	var radius: int = RADIUS_DIJELAJAH_KAPAL if _dalam_kapal() else RADIUS_DIJELAJAH_KAKI
	var sm_skill = get_node_or_null("/root/SkillManager")
	if sm_skill != null:
		radius = maxi(1, int(round(float(radius) * float(sm_skill.call("darab", "map_radius")))))
	var baru: bool = false
	var baru_kira: int = 0
	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			if dx * dx + dy * dy > radius * radius:
				continue
			var sel := Vector2i(sel_pusat.x + dx, sel_pusat.y + dy)
			if _kawasan_dijelajah.has(sel):
				continue
			if _kawasan_dijelajah.size() >= SEL_DIJELAJAH_MAKS:
				break
			_kawasan_dijelajah[sel] = true
			baru = true
			baru_kira += 1
	if baru:
		if sm_skill != null:
			_skill_sel_baharu += baru_kira
			while _skill_sel_baharu >= 100:
				_skill_sel_baharu -= 100
				sm_skill.call("tambah_aksi", "explore", 1)
		_versi_dijelajah += 1
		if _terbuka and _lapisan_latar != null and is_instance_valid(_lapisan_latar):
			_lapisan_latar.queue_redraw()


func _dalam_kapal() -> bool:
	if not is_instance_valid(_pemain):
		return false
	return _pemain.is_in_group("DalamKapal") or bool(_pemain.get_meta("dalam_kapal", false))


func _posisi_pemain_map() -> Vector2:
	if not is_instance_valid(_pemain):
		return Vector2.INF
	if _dalam_kapal():
		var kapal := _kapal_host_kompas()
		if kapal != null and is_instance_valid(kapal):
			return kapal.global_position
	return _pemain.global_position


# ==========================================================
# LAPISAN STATIK (disediakan sekali sahaja)
# ==========================================================
func _pastikan_statik() -> void:
	if _statik_siap:
		return
	_bina_statik()


func _bina_statik() -> void:
	_segmen_statik.clear()
	_statik_siap = true
	_kira_bina_statik += 1
	if not is_inside_tree():
		_statik_siap = false
		return
	_bina_segmen_bentuk_dunia()
	_bina_segmen_struktur_statikk()
	_bina_label_gate()
	if _lapisan_latar != null and is_instance_valid(_lapisan_latar):
		_lapisan_latar.visible = true
		_lapisan_latar.queue_redraw()
	if _lapisan_statik != null and is_instance_valid(_lapisan_statik):
		_lapisan_statik.visible = true
		_lapisan_statik.queue_redraw()


func _bina_segmen_bentuk_dunia() -> void:
	var dilihat: Dictionary = {}
	for nama_kumpulan in GRUP_BENTUK_DUNIA:
		for n in get_tree().get_nodes_in_group(nama_kumpulan):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			var nid := int(n.get_instance_id())
			if dilihat.has(nid):
				continue
			dilihat[nid] = true
			var node := n as Node2D
			var poligon := PackedVector2Array()
			if node.has_method("poligon_map"):
				var hasil = node.call("poligon_map")
				if typeof(hasil) == TYPE_PACKED_VECTOR2_ARRAY:
					poligon = hasil
			elif typeof(node.get("_poligon")) == TYPE_PACKED_VECTOR2_ARRAY:
				var lokal: PackedVector2Array = node.get("_poligon")
				for p in lokal:
					poligon.append(node.to_global(p))
			if poligon.size() < 3:
				continue
			var warna: Color = WARNA_PULAU if node.is_in_group("BiomeKoloniAnt") else WARNA_STATIK
			_tambah_poligon_segmen(poligon, warna, 2.0)


## Badan statik yang dianggap struktur level kekal (bukan BuildGrid/perabot/
## pintu binaan/mesin/objek dinamik).
func _badan_struktur_statikk(badan: StaticBody2D) -> bool:
	if (badan.collision_layer & 2) == 0:
		return false
	var p: Node = badan
	while p != null:
		for g in GRUP_BUKAN_STATIK:
			if p.is_in_group(g):
				return false
		p = p.get_parent()
	return true


func _bina_segmen_struktur_statikk() -> void:
	# Hadkan imbasan kepada adegan semasa (dunia level) dan bukan seluruh root
	# termasuk autoload; fallback root bila tiada adegan semasa.
	var akar: Node = get_tree().current_scene
	if akar == null or not is_instance_valid(akar):
		akar = get_tree().root
	var semua := akar.find_children("*", "StaticBody2D", true, false)
	for n in semua:
		var badan := n as StaticBody2D
		if badan == null or not is_instance_valid(badan):
			continue
		if not _badan_struktur_statikk(badan):
			continue
		for anak in badan.get_children():
			if anak is CollisionPolygon2D:
				var cp := anak as CollisionPolygon2D
				if cp.disabled or cp.polygon.size() < 2:
					continue
				_tambah_poligon_segmen_transform(cp.polygon, cp.global_transform, WARNA_STATIK, 1.9)
			elif anak is CollisionShape2D:
				var cs := anak as CollisionShape2D
				if cs.disabled or cs.shape == null:
					continue
				_tambah_bentuk_segmen(cs.shape, cs.global_transform, WARNA_STATIK, 1.9)


func _bina_label_gate() -> void:
	var pos_gate := TEMPAT_GATE_POS
	var gate := get_tree().get_first_node_in_group("Pintu")
	if gate is Node2D:
		pos_gate = (gate as Node2D).global_position
	_label_gate = {"nama": "The Gate", "pos": pos_gate}


func _tambah_segmen_world(a: Vector2, b: Vector2, warna: Color, tebal: float) -> void:
	var panjang := a.distance_to(b)
	if panjang < 0.05:
		return
	var bil := maxi(1, int(ceil(panjang / SEGMEN_STRUKTUR_LANGKAH)))
	var sebelum := a
	for i in range(1, bil + 1):
		var kini := a.lerp(b, float(i) / float(bil))
		_segmen_statik.append([sebelum, kini, warna, tebal])
		sebelum = kini


func _tambah_poligon_segmen(titik: PackedVector2Array, warna: Color, tebal: float) -> void:
	_tambah_poligon_segmen_transform(titik, Transform2D.IDENTITY, warna, tebal)


func _tambah_poligon_segmen_transform(titik: PackedVector2Array, xf: Transform2D,
		warna: Color, tebal: float, tutup: bool = true) -> void:
	var n := titik.size()
	if n < 2:
		return
	var jumlah := n if tutup else n - 1
	for i in range(jumlah):
		var a: Vector2 = xf * titik[i]
		var b: Vector2 = xf * titik[(i + 1) % n]
		_tambah_segmen_world(a, b, warna, tebal)


func _tambah_bentuk_segmen(shape: Shape2D, xf: Transform2D, warna: Color, tebal: float) -> void:
	if shape == null:
		return
	if shape is RectangleShape2D:
		var half := (shape as RectangleShape2D).size * 0.5
		var pts := PackedVector2Array([
			Vector2(-half.x, -half.y), Vector2(half.x, -half.y),
			Vector2(half.x, half.y), Vector2(-half.x, half.y),
		])
		_tambah_poligon_segmen_transform(pts, xf, warna, tebal, true)
	elif shape is ConvexPolygonShape2D:
		_tambah_poligon_segmen_transform((shape as ConvexPolygonShape2D).points, xf, warna, tebal, true)
	elif shape is ConcavePolygonShape2D:
		var segs: PackedVector2Array = (shape as ConcavePolygonShape2D).segments
		var i := 0
		while i + 1 < segs.size():
			_tambah_segmen_world(xf * segs[i], xf * segs[i + 1], warna, tebal)
			i += 2
	elif shape is SegmentShape2D:
		var sg := shape as SegmentShape2D
		_tambah_segmen_world(xf * sg.a, xf * sg.b, warna, tebal)
	elif shape is CircleShape2D:
		var r := (shape as CircleShape2D).radius
		var pts := PackedVector2Array()
		for i in 16:
			pts.append(Vector2.from_angle(TAU * float(i) / 16.0) * r)
		_tambah_poligon_segmen_transform(pts, xf, warna, tebal, true)
	elif shape is CapsuleShape2D:
		var cap := shape as CapsuleShape2D
		var r := cap.radius
		var hh := maxf(cap.height * 0.5 - r, 0.0)
		var pts := PackedVector2Array()
		for i in range(7):
			var a := PI + PI * float(i) / 6.0
			pts.append(Vector2(cos(a) * r, -hh + sin(a) * r))
		for i in range(7):
			var a := PI * float(i) / 6.0
			pts.append(Vector2(cos(a) * r, hh + sin(a) * r))
		_tambah_poligon_segmen_transform(pts, xf, warna, tebal, true)


## Dilukis sekali ke lapisan statik (koordinat dunia). Pan/zoom hanya
## mengubah transform lapisan; tiada redraw atau scan semula.
func _lukis_lapisan_statik() -> void:
	_kira_lukis_statik += 1
	if _lapisan_statik == null or not is_instance_valid(_lapisan_statik):
		return
	# Lapisan gelap nipis di bawah garis supaya sempadan kekal tajam dan jelas.
	for s in _segmen_statik:
		_lapisan_statik.draw_line(s[0], s[1], Color(0.0, 0.0, 0.0, 0.62),
			float(s[3]) + 2.6, true)
	for s in _segmen_statik:
		_lapisan_statik.draw_line(s[0], s[1], s[2], float(s[3]), true)


## Latar peta dalam koordinat skrin: isian kawasan dijelajah, grid halus dan
## sempadan kawasan merah bergerigi. Dilukis di bawah lapisan statik.
func _lukis_latar_peta() -> void:
	if _lapisan_latar == null or not is_instance_valid(_lapisan_latar):
		return
	var w: float = _peta_saiz_semasa.x
	var h: float = _peta_saiz_semasa.y
	var skala: float = _peta_skala_semasa
	if w <= 0.0 or h <= 0.0 or skala <= 0.0:
		return
	var pusat: Vector2 = _peta_pusat_semasa
	var tengah: Vector2 = _peta_tengah_semasa
	var asal_dunia := pusat - tengah / skala
	var akhir_dunia := pusat + (Vector2(w, h) - tengah) / skala
	var min_x := floori(asal_dunia.x / SAIZ_SEL_DIJELAJAH)
	var max_x := floori(akhir_dunia.x / SAIZ_SEL_DIJELAJAH)
	var min_y := floori(asal_dunia.y / SAIZ_SEL_DIJELAJAH)
	var max_y := floori(akhir_dunia.y / SAIZ_SEL_DIJELAJAH)
	var saiz_sel: float = SAIZ_SEL_DIJELAJAH * skala
	for cx in range(min_x, max_x + 1):
		for cy in range(min_y, max_y + 1):
			var sel := Vector2i(cx, cy)
			if not _kawasan_dijelajah.has(sel):
				continue
			var pusat_sel := Vector2((float(cx) + 0.5) * SAIZ_SEL_DIJELAJAH,
				(float(cy) + 0.5) * SAIZ_SEL_DIJELAJAH)
			var layar := tengah + (pusat_sel - pusat) * skala
			var rect := Rect2(layar - Vector2(saiz_sel, saiz_sel) * 0.5,
				Vector2(saiz_sel + 0.6, saiz_sel + 0.6))
			_lapisan_latar.draw_rect(rect, WARNA_DIJELAJAH)
			if not _kawasan_dijelajah.has(Vector2i(cx, cy - 1)):
				_lapisan_latar.draw_line(rect.position, Vector2(rect.end.x, rect.position.y),
					WARNA_SEMPADAN_DIJELAJAH, 1.4, true)
			if not _kawasan_dijelajah.has(Vector2i(cx + 1, cy)):
				_lapisan_latar.draw_line(Vector2(rect.end.x, rect.position.y), rect.end,
					WARNA_SEMPADAN_DIJELAJAH, 1.4, true)
			if not _kawasan_dijelajah.has(Vector2i(cx, cy + 1)):
				_lapisan_latar.draw_line(rect.end, Vector2(rect.position.x, rect.end.y),
					WARNA_SEMPADAN_DIJELAJAH, 1.4, true)
			if not _kawasan_dijelajah.has(Vector2i(cx - 1, cy)):
				_lapisan_latar.draw_line(Vector2(rect.position.x, rect.end.y), rect.position,
					WARNA_SEMPADAN_DIJELAJAH, 1.4, true)
	# Grid halus: jarak dunia dilaras supaya kekal nipis bila zoom.
	var langkah: float = SAIZ_GRID_DUNIA
	while langkah * skala < 18.0:
		langkah *= 2.0
	var gx: float = floorf(asal_dunia.x / langkah) * langkah
	while gx <= akhir_dunia.x + langkah:
		var sx: float = tengah.x + (gx - pusat.x) * skala
		if sx >= 0.0 and sx <= w:
			var utama: bool = int(round(gx / langkah)) % 4 == 0
			_lapisan_latar.draw_line(Vector2(sx, 0.0), Vector2(sx, h),
				WARNA_GRID_UTAMA if utama else WARNA_GRID, 1.0, true)
		gx += langkah
	var gy: float = floorf(asal_dunia.y / langkah) * langkah
	while gy <= akhir_dunia.y + langkah:
		var sy: float = tengah.y + (gy - pusat.y) * skala
		if sy >= 0.0 and sy <= h:
			var utama_y: bool = int(round(gy / langkah)) % 4 == 0
			_lapisan_latar.draw_line(Vector2(0.0, sy), Vector2(w, sy),
				WARNA_GRID_UTAMA if utama_y else WARNA_GRID, 1.0, true)
		gy += langkah
	_versi_latar_dilukis = _versi_dijelajah


func _kemas_transform_statik(tengah: Vector2, pusat: Vector2, skala: float) -> void:
	if _lapisan_statik == null or not is_instance_valid(_lapisan_statik):
		return
	_lapisan_statik.position = tengah - pusat * skala
	_lapisan_statik.scale = Vector2(skala, skala)


func statik_siap() -> bool:
	return _statik_siap


func bilangan_bina_statik() -> int:
	return _kira_bina_statik


func bilangan_lukis_lapisan_statik() -> int:
	return _kira_lukis_statik


func segmen_statik() -> Array:
	return _segmen_statik.duplicate(true)


func label_tempat_map() -> Array:
	if _label_gate.is_empty():
		return [{"nama": "The Gate", "pos": TEMPAT_GATE_POS}]
	return [_label_gate.duplicate()]


# ==========================================================
# LUKISAN PETA (marker sahaja; latar & bentuk statik di anak lapisan)
# ==========================================================
func _lukis_teks_map(c: CanvasItem, pos: Vector2, teks: String, warna: Color,
		saiz: int = 9) -> void:
	if c == null or teks == "":
		return
	var fon: Font = ThemeDB.fallback_font
	if fon == null:
		return
	c.draw_string_outline(fon, pos, teks, HORIZONTAL_ALIGNMENT_LEFT, -1, saiz, 2,
		Color(0.0, 0.0, 0.0, 0.95))
	c.draw_string(fon, pos, teks, HORIZONTAL_ALIGNMENT_LEFT, -1, saiz, warna)


## Nama kapal untuk label di sebelah marker hijau.
func _nama_kapal(nod: Node) -> String:
	if nod == null or not is_instance_valid(nod):
		return ""
	if nod.has_method("nama_kapal_semasa"):
		var n = nod.call("nama_kapal_semasa")
		if n != null and str(n) != "":
			return str(n)
	var nama = nod.get("nama_kapal")
	if nama != null and str(nama) != "":
		return str(nama)
	return ""


## Nama semua kapal sah yang dipaparkan pada peta.
func senarai_label_kapal() -> Array:
	var hasil: Array = []
	if not is_inside_tree():
		return hasil
	for kapal in get_tree().get_nodes_in_group("Spaceship"):
		if kapal == null or not is_instance_valid(kapal) or not (kapal is Node2D):
			continue
		if kapal.is_queued_for_deletion():
			continue
		var nama := _nama_kapal(kapal)
		if nama != "":
			hasil.append(nama)
	return hasil


func _lukis_glow_marker(pos: Vector2, warna: Color, jejari: float) -> void:
	var lapis: Array = [[11.0, 0.06], [8.0, 0.10], [5.5, 0.15]]
	for l in lapis:
		_kanvas.draw_circle(pos, jejari + float(l[0]),
			Color(warna.r, warna.g, warna.b, float(l[1])))


func _lukis_label_gate(pusat: Vector2, tengah: Vector2, skala: float, w: float, h: float) -> void:
	for e in label_tempat_map():
		var pos: Vector2 = e.get("pos", Vector2.ZERO)
		var layar := tengah + (pos - pusat) * skala
		if layar.x < -120.0 or layar.x > w + 40.0 or layar.y < -30.0 or layar.y > h + 30.0:
			continue
		var nama := str(e.get("nama", ""))
		_lukis_teks_map(_kanvas, layar + Vector2(4.0, -4.0), nama, WARNA_LOKASI, 9)
		_label_dilukis.append(nama)


## Marker waypoint pilihan pemain (client-side).
func _lukis_penanda_waypoint(pusat: Vector2, tengah: Vector2, skala: float) -> void:
	if not _ada_penanda:
		return
	var p := tengah + (_penanda - pusat) * skala
	_kanvas.draw_circle(p, 7.0, Color(0.08, 0.02, 0.04, 0.92))
	_kanvas.draw_arc(p, 7.0, 0.0, TAU, 20, Color(1.0, 0.95, 0.97, 0.95), 1.6, true)
	_kanvas.draw_colored_polygon(PackedVector2Array([
		p + Vector2(0.0, -9.0), p + Vector2(5.0, 0.0), p + Vector2(0.0, 9.0), p + Vector2(-5.0, 0.0),
	]), WARNA_PENANDA)
	_kanvas.draw_circle(p, 2.0, Color(1.0, 1.0, 1.0, 0.98))


func _lukis_peta() -> void:
	_label_dilukis.clear()
	_label_kapal_dilukis.clear()
	_marker_kapal_dunia.clear()
	_pemain_dilukis = false
	_pemain_dalam_kapal_dilukis = false
	if not is_instance_valid(_kanvas):
		return
	var w: float = _kanvas.size.x
	var h: float = _kanvas.size.y
	if w <= 0.0 or h <= 0.0:
		return
	if not is_instance_valid(_pemain):
		return
	var pusat: Vector2 = _pusat_pandangan()
	var tengah := Vector2(w * 0.5, h * 0.5)
	var skala := _skala_semasa()
	if skala <= 0.0:
		return
	_pastikan_statik()
	_kemas_transform_statik(tengah, pusat, skala)
	var latar_berubah: bool = _peta_pusat_semasa != pusat \
		or _peta_tengah_semasa != tengah or not is_equal_approx(_peta_skala_semasa, skala) \
		or _peta_saiz_semasa != Vector2(w, h) \
		or _versi_latar_dilukis != _versi_dijelajah
	_peta_pusat_semasa = pusat
	_peta_tengah_semasa = tengah
	_peta_skala_semasa = skala
	_peta_saiz_semasa = Vector2(w, h)
	if latar_berubah and _lapisan_latar != null and is_instance_valid(_lapisan_latar):
		_lapisan_latar.queue_redraw()
	_lukis_label_gate(pusat, tengah, skala, w, h)
	# Kapal: sentiasa ditunjuk tanpa scan walaupun jauh, dengan glow dan nama.
	for kapal in get_tree().get_nodes_in_group("Spaceship"):
		if kapal == null or not is_instance_valid(kapal) or not (kapal is Node2D):
			continue
		if kapal.is_queued_for_deletion():
			continue
		var kapal_nod := kapal as Node2D
		var pos_kapal: Vector2 = kapal_nod.global_position
		_marker_kapal_dunia.append(pos_kapal)
		var layar_kapal := tengah + (pos_kapal - pusat) * skala
		_lukis_glow_marker(layar_kapal, WARNA_KAPAL, 4.8)
		_kanvas.draw_circle(layar_kapal, 6.4, Color(0.0, 0.0, 0.0, 0.65))
		_kanvas.draw_circle(layar_kapal, 4.4, WARNA_KAPAL)
		_kanvas.draw_arc(layar_kapal, 6.2, 0.0, TAU, 18, WARNA_KAPAL, 1.4, true)
		var nama_kapal := _nama_kapal(kapal_nod)
		if nama_kapal != "":
			_lukis_teks_map(_kanvas, layar_kapal + Vector2(10.0, 4.0), nama_kapal,
				WARNA_KAPAL, 10)
			_label_kapal_dilukis.append(nama_kapal)
	# Pemain: bulat biru dengan glow lembut. Bila dalam kapal, ditunjuk di
	# posisi kapal yang dipandu dengan bulatan biru di atas marker hijau kapal.
	var pos_pemain: Vector2 = _posisi_pemain_map()
	if pos_pemain.is_finite():
		_pemain_dilukis = true
		_pemain_dalam_kapal_dilukis = _dalam_kapal()
		_marker_pemain_dunia = pos_pemain
		var layar_pemain := tengah + (pos_pemain - pusat) * skala
		_lukis_glow_marker(layar_pemain, WARNA_PEMAIN, 5.8)
		_kanvas.draw_circle(layar_pemain, 7.4, Color(0.0, 0.0, 0.0, 0.75))
		_kanvas.draw_circle(layar_pemain, 5.6, WARNA_PEMAIN)
		if _pemain_dalam_kapal_dilukis:
			_kanvas.draw_arc(layar_pemain, 8.6, 0.0, TAU, 18, WARNA_PEMAIN, 1.4, true)
	_lukis_penanda_waypoint(pusat, tengah, skala)


# ==========================================================
# AKSES RINGKAS UNTUK UJIAN
# ==========================================================
func posisi_marker_pemain_dilukis() -> Vector2:
	return _marker_pemain_dunia


func pemain_dilukis() -> bool:
	return _pemain_dilukis


func pemain_dalam_kapal_dilukis() -> bool:
	return _pemain_dalam_kapal_dilukis


func posisi_marker_kapal_dilukis() -> Array:
	return _marker_kapal_dunia.duplicate()


func label_dilukis() -> Array:
	return _label_dilukis.duplicate()


func label_kapal_dilukis() -> Array:
	return _label_kapal_dilukis.duplicate()


func bilangan_sel_dijelajah() -> int:
	return _kawasan_dijelajah.size()
