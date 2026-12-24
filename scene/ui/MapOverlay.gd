extends CanvasLayer
class_name MapOverlay

const SafeArea := preload("res://scene/ui/SafeArea.gd")

# ==========================================================
# MAP (Part A + Part B + Part C + Part D + Part E)
# Panel overlay dalam HUD. Permainan TIDAK dipause; pemain dan mob
# terus bergerak. Radar scan grid dalam radius RADIUS_SCAN sekitar
# pemain. Rekod kawasan dilalui disimpan ikut pemain: fail JSON lokal
# untuk SP, dan server (ikut email) untuk MP. Data rosak diabaikan.
# Part C: outline objek dari tekstur sprite (cache), kon pandang dan
# penanda pemain.
# Part D: panel hampir penuh skrin, outline wall/door dari BuildGrid,
# map boleh pan (drag) + butang kembali ke pemain, waypoint/marker
# yang disimpan ikut pemain, dan compass dalam HUD bila map ditutup.
# Part E: zoom (+/- dan pinch), latar hitam dengan border merah kawasan
# explore, nama tempat terhad, tema panel UI sedia ada, dan warna marker
# ikut jenis (player biru, kapal hijau + nama, mob merah).
# ==========================================================

const TEMA_PERABOT := preload("res://scene/ui/TemaPerabot.gd")
const WARNA_AKSEN: Color = Color("67cdeb")
const WARNA_TEKS: Color = Color("b9efff")
## Radius scan radar: 420 px bila naik kapal, separuh (210 px) bila jalan kaki.
const RADIUS_SCAN: float = 420.0
const RADIUS_SCAN_KAKI: float = RADIUS_SCAN * 0.5
const SAIZ_SEL: float = 20.0
const RADIUS_PAPARAN: float = 480.0
const SELANG_SCAN: float = 0.12
const SELANG_SIMPAN: float = 10.0
const FAIL_RADAR_LOKAL := "user://pemain_radar.json"
const FAIL_PENANDA_LOKAL := "user://pemain_penanda.json"
const DATA_SEL_MAKS: int = 50000
## Border/panel ikut tema UI sedia ada (TemaPerabot: cyan).
const WARNA_BINGKAI: Color = Color(0.36, 0.9, 1.0, 0.9)
const WARNA_LATAR_MAP: Color = Color(0.0, 0.0, 0.0, 1.0)
const WARNA_BORDER_EXPLORE: Color = Color(1.0, 0.22, 0.22, 1.0)
## Kawasan explore biasa dan kawasan buildable (hijau, ikut data asteroid/island).
const WARNA_EKSPLOR: Color = Color(0.07, 0.13, 0.16, 1.0)
const WARNA_BUILDABLE: Color = Color(0.12, 0.60, 0.25, 1.0)
## Kumpulan nod yang menyediakan `boleh_bina_di` (tempat floor boleh diletak).
const GRUP_BUILDABLE: Array[String] = ["Asteroid", "BiomeKoloniAnt"]
const WARNA_OBJEK: Color = Color(0.82, 0.97, 1.0, 0.96)
## Oren untuk mayat dan benda boleh mine/harvest (bijih, fish, meteorite, tumbuhan).
const WARNA_SUMBER: Color = Color("ff9b3b")
const WARNA_OREN: Color = WARNA_SUMBER
## Kuning/emas untuk beg barang yang jatuh.
const WARNA_BEG: Color = Color("ffd23b")
const WARNA_EMAS: Color = WARNA_BEG
const WARNA_DINDING: Color = Color(1.0, 0.78, 0.42, 0.98)
const WARNA_PINTU: Color = Color(0.55, 1.0, 0.65, 0.98)
## Garis bentuk pulau/planet Koloni Ant dalam map.
const WARNA_PULAU: Color = Color(0.85, 0.66, 0.42, 0.98)
const WARNA_PENANDA: Color = Color("ff5c7a")
const WARNA_PEMAIN: Color = Color("3b9dff")
const WARNA_KAPAL: Color = Color("4dff7a")
const WARNA_MOB: Color = Color("ff3b3b")
const WARNA_LOKASI: Color = Color(0.82, 0.95, 1.0, 0.95)
const ZOOM_MIN: float = 0.5
## Had zoom in dinaikkan supaya pemain boleh lihat detail peta lebih dekat
## (3.0 -> 8.0, kira-kira 10 tekanan butang + dari zoom 1.0).
const ZOOM_MAKS: float = 8.0
const ZOOM_LANGKAH: float = 1.25
const SELANG_OBJEK: float = 0.75
## Hadkan redraw lapisan dynamic ke ~10 fps.
const SELANG_LUKIS: float = 0.10
## Selang minimum bina semula tekstur statik semasa kawasan explore berubah.
const SELANG_STATIK: float = 0.5
const SAIZ_TEKSTUR_STATIK_MAKS: int = 2048
const OUTLINE_CACHE_MAKS: int = 512
const RADIUS_TEKAN_PENANDA: float = 16.0
const RADIUS_SAMPAI_PENANDA: float = 70.0
const JARAK_SERET_MIN: float = 6.0
const SKRIP_PENANDA_DUNIA := preload("res://scene/ui/PenandaDunia.gd")
const SKRIP_KOMPAS := preload("res://scene/ui/KompasPenanda.gd")
const SAIZ_TILE_BINA: float = 16.0
const SAIZ_JUBIN_DINDING: float = 64.0
## Panjang sub-segmen struktur statik (level wall/TheAquaHusk) dalam world px.
const SEGMEN_STRUKTUR_LANGKAH: float = 16.0
const TEKSTUR_DINDING: Texture2D = preload("res://scene/level_3/build_system/tile_wall_atlas.png")
const TEKSTUR_PINTU: Texture2D = preload("res://scene/level_3/build_system/tile_door.png")
## Dua nama tempat sahaja pada map.
const TEMPAT_GATE_POS := Vector2(141.0, 186.0)
const TEMPAT_AQUA_POS := Vector2(-40.0, -1200.0)
## Kumpulan objek dunia bukan mob yang dilukis outline di atas radar.
## Mob diambil dari group "mob" sahaja; peluru tidak pernah di-scan.
const GRUP_SCAN_OBJEK := [
	"Meteorit", "MeteoritLombongMP", "Asteroid", "Furniture", "PerabotNeutral",
	"Spaceship", "BegBarang", "BatuLombong", "BungaNektar", "KristalMadu",
	"SarangLebah", "Ikan", "Fish", "Storage", "Smelter", "Relau",
	"Turret", "PowerInverter", "ResearchTable", "Kitchen", "Pintu",
	"SolarModule", "SpaceFactory", "Drone", "DroneDeployer", "Mayat", "MayatServer", "StesenCas",
]
## Semua kumpulan objek/mob (untuk pengecualian struktur statik).
const GRUP_OBJEK := GRUP_SCAN_OBJEK + [
	"mob", "enemy", "enemies", "enemy_mp", "Raider", "miniboss", "Lebah",
]
## Kumpulan sumber boleh mine/harvest (warna oren).
const GRUP_SUMBER := [
	"Meteorit", "MeteoritLombongMP", "Asteroid", "BatuLombong",
	"BungaNektar", "KristalMadu", "SarangLebah", "Ikan", "Fish",
]
## Kumpulan mob (warna merah, kecuali ikan yang boleh di-harvest).
const GRUP_MOB := ["mob", "enemy", "enemies", "enemy_mp", "Raider", "miniboss", "Lebah"]
const GRUP_PELURU := ["Peluru", "peluru", "Bullet", "bullet", "Projectile", "projectile"]

var _pemain: Node2D = null
var _id_pemain: int = 0
var _terbuka: bool = false
## Rekod kawasan dilalui dalam memori: Vector2i sel -> true.
var _dilalui: Dictionary = {}
var _masa_scan: float = 0.0
var _pos_scan: Vector2 = Vector2.INF
var _radius_scan_akhir: float = -1.0
var _masa_simpan: float = 0.0
var _kotor: bool = false
var _multiplayer: bool = false
## Part C: cache outline tekstur dan senarai objek berdekatan.
var _cache_outline: Dictionary = {}
var _cache_jubin: Dictionary = {}
var _senarai_objek: Array = []
var _senarai_struktur: Array = []
## Cache segmen struktur statik (StaticBody2D/CollisionShape2D/Polygon2D).
var _segmen_struktur_statikk: Array = []
## Segmen garis bentuk pulau/planet Koloni Ant (ikut poligon sebenar).
var _segmen_pulau_statikk: Array = []
var _struktur_statikk_siap: bool = false
var _masa_objek: float = 0.0
var _masa_lukis: float = 0.0
var _pos_lukis: Vector2 = Vector2.INF
var _pusat_lukis: Vector2 = Vector2.INF
var _arah_lukis: Vector2 = Vector2.UP
var _arah_pandang: Vector2 = Vector2.UP
var _radius_lukis: float = 0.0
var _versi_lukis: int = -1
var _objek_kotor: bool = false
## Lapisan statik: kawasan explore, wall/door, struktur dan nama tempat
## dilukis sekali ke tekstur world-space lalu diguna semula.
var _stvp_statik: SubViewport = null
var _pelukis_statik: Node2D = null
var _tekstur_statik: Texture2D = null
var _kunci_statik: String = ""
var _statik_perlu_lukis: bool = false
var _versi_struktur_statik: int = -1
var _label_statik: String = ""
var _kotak_statik: Rect2 = Rect2()
var _st_asal: Vector2 = Vector2.ZERO
var _st_skala_tex: float = 1.0
var _st_saiz: Vector2 = Vector2.ONE
var _masa_statik_bina: float = -100.0
var _kira_lukis_statik: int = 0
var _versi_dilalui: int = 0
var _versi_struktur: int = 0
var _tanda_bina_statik: String = ""
var _tanda_struktur: String = ""
var _bbox_versi: int = -1
var _bbox_saiz: int = -1
var _bbox_min: Vector2i = Vector2i.ZERO
var _bbox_maks: Vector2i = Vector2i.ZERO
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

var _akar: PanelContainer
var _kanvas: Control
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
	_multiplayer = NetworkManager.aktif
	_bina_ui()
	_siapkan_lapisan_statik()
	set_process(true)
	if _multiplayer:
		if not NetworkManager.init_received.is_connected(_on_init_radar):
			NetworkManager.init_received.connect(_on_init_radar)
		if not NetworkManager.radar_update.is_connected(_on_radar_update):
			NetworkManager.radar_update.connect(_on_radar_update)
		_terapkan_data_radar(NetworkManager.radar_tersimpan, true)
	else:
		_muat_radar_lokal()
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
	# Guna tema UI sedia ada (sama macam SaveMenu / panel perabot).
	var tema_map := TEMA_PERABOT.bina_tema()
	_akar.theme = tema_map
	# Kandungan map sentuh border dalam panel: margin kiri/kanan/bawah sama
	# dengan tebal border (2 px), manakala ruang atas dikekalkan untuk bar tajuk.
	var gaya_panel: StyleBox = tema_map.get_stylebox("panel", "PanelContainer")
	if gaya_panel != null:
		var gaya_map := gaya_panel.duplicate() as StyleBox
		if gaya_map != null:
			gaya_map.content_margin_left = 2.0
			gaya_map.content_margin_right = 2.0
			gaya_map.content_margin_bottom = 2.0
			_akar.add_theme_stylebox_override("panel", gaya_map)
	add_child(_akar)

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
	_kanvas.name = "KanvasRadar"
	_kanvas.custom_minimum_size = Vector2(120.0, 120.0)
	_kanvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kanvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_kanvas.clip_contents = true
	_kanvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_kanvas.draw.connect(_lukis_radar)
	_kanvas.gui_input.connect(_on_kanvas_input)
	susun.add_child(_kanvas)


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
	if _stvp_statik != null:
		return
	_stvp_statik = SubViewport.new()
	_stvp_statik.name = "LapisanStatikMap"
	_stvp_statik.transparent_bg = true
	_stvp_statik.disable_3d = true
	_stvp_statik.gui_disable_input = true
	_stvp_statik.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_stvp_statik.size = Vector2i(1, 1)
	add_child(_stvp_statik)
	_pelukis_statik = Node2D.new()
	_pelukis_statik.name = "PelukisStatik"
	_stvp_statik.add_child(_pelukis_statik)
	_pelukis_statik.draw.connect(_lukis_lapisan_statik)
	_tekstur_statik = _stvp_statik.get_texture()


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
	_dipan = false
	_seret_tengah = false
	_seret_aktif = false
	_sentuhan.clear()
	_pinch_aktif = false
	_jarak_pinch = 0.0
	_akar.visible = true
	_masa_objek = 0.0
	_masa_lukis = 0.0
	_objek_kotor = false
	_segarkan_objek()
	if is_instance_valid(_kanvas):
		_kanvas.queue_redraw()
	_kemas_kompas()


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
	if _kotor or _penanda_kotor:
		simpan_sekarang()
	_kemas_kompas()


func _exit_tree() -> void:
	_buang_penanda_dunia()
	_buang_kompas()
	if _kotor or _penanda_kotor:
		simpan_sekarang()


# ==========================================================
# INPUT (pan + tekan marker)
# ==========================================================
func _input(event: InputEvent) -> void:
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
	if _terbuka:
		_segarkan_objek()
		if is_instance_valid(_kanvas):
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
	_pusat_lukis = Vector2.INF
	if is_instance_valid(_pemain):
		_rekod_scan()
	_segarkan_objek()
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
	simpan_sekarang()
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
	simpan_sekarang()
	if _terbuka and is_instance_valid(_kanvas):
		_kanvas.queue_redraw()
	_kemas_kompas()


## Kunci simpanan marker klien: SP ikut slot save, MP ikut email pemain.
func _kunci_penanda_lokal() -> String:
	if _multiplayer or NetworkManager.aktif:
		var email := str(NetworkManager.get("email")).strip_edges().to_lower()
		if email != "":
			return "mp:" + email
	return _kunci_lokal()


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
	var depan: Vector2 = arah_pandang_pemain()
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
# SCAN RADAR (memori sesi sahaja)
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
	# Radio scan sentiasa berjalan walaupun peta tertutup, ikut posisi dan
	# radius semasa (kapal 420 px, jalan kaki separuh).
	var radius_kini: float = radius_scan()
	_masa_scan += delta
	var pos_kini: Vector2 = _pemain.global_position
	var perlu_scan: bool = _pos_scan == Vector2.INF \
			or absf(radius_kini - _radius_scan_akhir) > 0.01 \
			or _pos_scan.distance_squared_to(pos_kini) > 0.25
	if perlu_scan and (_masa_scan >= SELANG_SCAN or _pos_scan == Vector2.INF
			or absf(radius_kini - _radius_scan_akhir) > 0.01):
		_masa_scan = 0.0
		_rekod_scan()
	_masa_simpan += delta
	if (_kotor or _penanda_kotor) and _masa_simpan >= SELANG_SIMPAN:
		_masa_simpan = 0.0
		simpan_sekarang()
	if _terbuka and is_instance_valid(_kanvas):
		# Lapisan statik di-cache dalam tekstur; lapisan dynamic sahaja
		# dilukis semula, dihadkan ke ~10 fps.
		_masa_lukis += delta
		_masa_objek += delta
		if _masa_objek >= SELANG_OBJEK:
			_masa_objek = 0.0
			_segarkan_objek()
		var arah_kini: Vector2 = arah_pandang_pemain()
		var pusat_kini: Vector2 = _pusat_pandangan()
		var berubah := _pos_lukis == Vector2.INF \
				or _pusat_lukis == Vector2.INF \
				or _pos_lukis.distance_squared_to(pos_kini) > 0.25 \
				or _pusat_lukis.distance_squared_to(pusat_kini) > 0.25 \
				or absf(_arah_lukis.angle_to(arah_kini)) > 0.02 \
				or absf(_radius_lukis - radius_kini) > 0.01 \
				or _versi_lukis != _versi_dilalui \
				or _objek_kotor or _statik_perlu_lukis
		if berubah and _masa_lukis >= SELANG_LUKIS:
			_masa_lukis = 0.0
			_objek_kotor = false
			_statik_perlu_lukis = false
			_kanvas.queue_redraw()
	else:
		_kemas_kompas()


func _rekod_scan() -> void:
	if not is_instance_valid(_pemain):
		return
	var pos: Vector2 = _pemain.global_position
	var radius: float = radius_scan()
	var tengah := Vector2i(floori(pos.x / SAIZ_SEL), floori(pos.y / SAIZ_SEL))
	var jejari := int(ceil(radius / SAIZ_SEL)) + 1
	var r2: float = radius * radius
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
	_radius_scan_akhir = radius
	if berubah:
		_kotor = true
		_versi_dilalui += 1


func _dalam_kapal() -> bool:
	if not is_instance_valid(_pemain):
		return false
	return _pemain.is_in_group("DalamKapal") or bool(_pemain.get_meta("dalam_kapal", false))


func radius_scan() -> float:
	return RADIUS_SCAN if _dalam_kapal() else RADIUS_SCAN_KAKI


## Objek dan data live hanya sah dalam sel yang pernah di-scan/dilalui DAN
## dalam radius scan semasa pemain. Logik sama untuk SP dan MP.
func dalam_kawasan_scan(pos_dunia: Vector2) -> bool:
	var sel := Vector2i(floori(pos_dunia.x / SAIZ_SEL), floori(pos_dunia.y / SAIZ_SEL))
	if not _dilalui.has(sel):
		return false
	if not is_instance_valid(_pemain):
		return false
	var radius: float = radius_scan()
	return pos_dunia.distance_squared_to(_pemain.global_position) <= radius * radius


func sel_diterokai(pos_dunia: Vector2) -> bool:
	var sel := Vector2i(floori(pos_dunia.x / SAIZ_SEL), floori(pos_dunia.y / SAIZ_SEL))
	return _dilalui.has(sel)


func bilangan_sel_diterokai() -> int:
	return _dilalui.size()


func kosongkan_rekod() -> void:
	_dilalui.clear()
	_pos_scan = Vector2.INF
	_radius_scan_akhir = -1.0
	_versi_dilalui += 1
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
	_radius_scan_akhir = -1.0
	_versi_dilalui += 1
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
## Rekod radar MP kekal dihantar ke server; marker waypoint client-side sahaja.
func simpan_sekarang() -> void:
	if _multiplayer:
		if NetworkManager.is_ready and str(NetworkManager.get("user_id")) != "":
			if _kotor:
				NetworkManager.send({"type": "radar_simpan", "sel": data_radar()})
				_kotor = false
	else:
		if _kotor:
			_simpan_radar_lokal()
			_kotor = false
	if _penanda_kotor:
		_simpan_penanda_lokal()
		_penanda_kotor = false


func _on_init_radar(_data) -> void:
	if not _multiplayer:
		return
	# Init/reconnect server: gabung sel server dengan memori semasa supaya
	# tiada rekod hilang dan rekod pemain lain tidak bercampur.
	_terapkan_data_radar(NetworkManager.radar_tersimpan, false)


## Semua kepingan radar sudah tiba: gabung ke peta semasa.
func _on_radar_update(_sel) -> void:
	if not _multiplayer:
		return
	_terapkan_data_radar(NetworkManager.radar_tersimpan, false)


# ==========================================================
# PART C: OUTLINE OBJEK, KON PANDANG, PENANDA
# ==========================================================
## Arah pandang semasa pemain. Utamakan sprite aktif yang diputar oleh
## state pemain; fallback kepada halaju, kemudian arah terakhir.
func arah_pandang_pemain() -> Vector2:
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
	return _arah_pandang


func _cari_sprite_objek(nod: Node) -> Node:
	if nod is Sprite2D:
		var s0 := nod as Sprite2D
		if s0.visible and s0.texture != null:
			return s0
	elif nod is AnimatedSprite2D:
		var a0 := nod as AnimatedSprite2D
		if a0.visible and a0.sprite_frames != null:
			return a0
	var terbaik: Node = null
	var luas_terbaik: float = -1.0
	for anak in nod.get_children():
		if anak is Sprite2D:
			var spr := anak as Sprite2D
			if not spr.visible or spr.texture == null:
				continue
			var nama := spr.name.to_lower()
			if nama.contains("crack") or nama.contains("retak") or nama.contains("preview") \
					or nama.contains("glow") or nama.contains("shield") or nama.contains("spark"):
				continue
			var luas := float(spr.texture.get_width() * spr.texture.get_height())
			if luas > luas_terbaik:
				luas_terbaik = luas
				terbaik = spr
		elif anak is AnimatedSprite2D:
			var asp := anak as AnimatedSprite2D
			if not asp.visible or asp.sprite_frames == null:
				continue
			var tex := _tekstur_anak_animasi(asp)
			var luas := float(tex.get_width() * tex.get_height()) if tex != null else 0.0
			if luas > luas_terbaik:
				luas_terbaik = luas
				terbaik = asp
	if terbaik != null:
		return terbaik
	for anak in nod.get_children():
		if anak is Node2D and not (anak is Sprite2D) and not (anak is AnimatedSprite2D):
			var dalam := _cari_sprite_objek(anak)
			if dalam != null:
				return dalam
	return null


func _tambah_objek_calon(senarai: Array, dilihat: Dictionary, n: Node,
		pos: Vector2, maks: float) -> void:
	if not is_instance_valid(n) or not (n is Node2D):
		return
	if n.is_in_group("Player"):
		return
	# Jangan sekali-kali scan/lukis peluru.
	for g_peluru in GRUP_PELURU:
		if n.is_in_group(g_peluru):
			return
	if not (n as Node2D).is_visible_in_tree():
		return
	var nid := int(n.get_instance_id())
	if dilihat.has(nid):
		return
	var pos_n: Vector2 = (n as Node2D).global_position
	if pos_n.distance_squared_to(pos) > maks * maks:
		return
	# Objek/mob di luar kawasan explore atau luar radius scan semasa tidak
	# ditunjuk di map.
	if not dalam_kawasan_scan(pos_n):
		return
	var spr := _cari_sprite_objek(n)
	if spr == null:
		return
	dilihat[nid] = true
	var jenis := jenis_objek(n)
	var label := _nama_kapal(n) if jenis == "kapal" else ""
	senarai.append({"nod": n, "sprite": spr, "jenis": jenis, "label": label})


## Segarkan senarai objek berdekatan (bukan setiap frame). Mob hanya
## diambil dari group "mob"; peluru dan seluruh scene tree tidak di-scan.
func _segarkan_objek() -> void:
	_segarkan_struktur()
	var senarai_baru: Array = []
	if is_inside_tree() and is_instance_valid(_pemain):
		var pos: Vector2 = _pusat_pandangan()
		var maks: float = RADIUS_PAPARAN * 2.0 / maxf(_zoom, ZOOM_MIN)
		var dilihat: Dictionary = {}
		for g in GRUP_SCAN_OBJEK:
			for n in get_tree().get_nodes_in_group(g):
				_tambah_objek_calon(senarai_baru, dilihat, n, pos, maks)
		for n in get_tree().get_nodes_in_group("mob"):
			_tambah_objek_calon(senarai_baru, dilihat, n, pos, maks)
	_senarai_objek = senarai_baru
	_objek_kotor = true


## Jenis marker objek: kapal (hijau), beg (emas), mayat/sumber (oren),
## mob (merah), atau objek lain.
func jenis_objek(nod: Node) -> String:
	if nod == null or not is_instance_valid(nod):
		return "objek"
	if nod.is_in_group("Spaceship"):
		return "kapal"
	if nod.is_in_group("BegBarang"):
		return "beg"
	if nod.is_in_group("Mayat") or nod.is_in_group("MayatServer"):
		return "mayat"
	for g in GRUP_SUMBER:
		if nod.is_in_group(g):
			return "sumber"
	for g in GRUP_MOB:
		if nod.is_in_group(g):
			return "mob"
	return "objek"


func warna_objek(jenis: String) -> Color:
	match jenis:
		"kapal":
			return WARNA_KAPAL
		"mob":
			return WARNA_MOB
		"beg", "bag", "drop", "emas":
			return WARNA_BEG
		"mayat", "sumber", "lombong", "harvest", "bijih", "fish", "ikan", "tumbuhan", "meteorit":
			return WARNA_SUMBER
		_:
			return WARNA_OBJEK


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


## Nama kapal yang dipaparkan di sebelah marker hijau pada map.
func senarai_label_kapal() -> Array:
	var hasil: Array = []
	for e in _senarai_objek:
		if str(e.get("jenis", "")) != "kapal":
			continue
		var nod = e.get("nod")
		if not is_instance_valid(nod) or not (nod is Node2D):
			continue
		var pos_obj: Vector2 = (nod as Node2D).global_position
		if not dalam_kawasan_scan(pos_obj):
			continue
		var nama := str(e.get("label", ""))
		if nama != "":
			hasil.append(nama)
	return hasil


## Dua nama tempat sahaja pada map (The Gate dan The Aqua Husk).
func label_tempat_map() -> Array:
	var pos_gate := TEMPAT_GATE_POS
	var pos_aqua := TEMPAT_AQUA_POS
	if is_inside_tree():
		var gate := get_tree().get_first_node_in_group("Pintu")
		if gate is Node2D:
			pos_gate = (gate as Node2D).global_position
		var bos := get_tree().get_first_node_in_group("miniboss")
		if bos is Node2D:
			var asal = bos.get("titik_asal")
			if typeof(asal) == TYPE_VECTOR2 and (asal as Vector2) != Vector2.ZERO:
				pos_aqua = asal
			elif (bos as Node2D).global_position != Vector2.ZERO:
				pos_aqua = (bos as Node2D).global_position
	return [
		{"nama": "The Gate", "pos": pos_gate},
		{"nama": "The Aqua Husk", "pos": pos_aqua},
	]


## Bilangan sisi border merah kawasan explore (sisi bersebelahan belum explore).
func kira_sisi_sempadan_explore() -> int:
	var n := 0
	for sel in _dilalui.keys():
		if typeof(sel) != TYPE_VECTOR2I:
			continue
		for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
			if not _dilalui.has((sel as Vector2i) + (d as Vector2i)):
				n += 1
	return n


## Segarkan jubin wall/door yang dibina dalam BuildGrid (client-side).
func _segarkan_struktur() -> void:
	if not _struktur_statikk_siap:
		_bina_cache_struktur_statikk()
	if _segmen_pulau_statikk.is_empty() and is_inside_tree():
		_bina_pulau_statikk()
	var baharu: Array = []
	var cincang: int = 17
	var bilangan: int = 0
	if is_inside_tree():
		var grid := get_tree().get_first_node_in_group("BuildGrid")
		if grid != null:
			var tile = grid.get("_tile")
			if typeof(tile) == TYPE_DICTIONARY:
				var kamus: Dictionary = tile
				for g in kamus.keys():
					if typeof(g) != TYPE_VECTOR2I:
						continue
					var jenis := int(kamus[g])
					# 1 = Wall, 2 = Door (sama dengan BuildGrid.JENIS_DINDING / JENIS_PINTU).
					if jenis != 1 and jenis != 2:
						continue
					baharu.append({"sel": g, "jenis": jenis})
					cincang = int((cincang ^ hash(g) ^ (jenis * 31)) * 16777619) & 0x7fffffff
					bilangan += 1
	var tanda := "%d:%d" % [bilangan, cincang]
	if tanda != _tanda_struktur:
		_tanda_struktur = tanda
		_senarai_struktur = baharu
		_versi_struktur += 1


## Badan statik yang dianggap struktur level (bukan BuildGrid/perabot/objek).
func _badan_struktur_statikk(badan: StaticBody2D) -> bool:
	if (badan.collision_layer & 2) == 0:
		return false
	if badan.is_in_group("Player") or badan.is_in_group("BuildGrid"):
		return false
	for g in GRUP_OBJEK:
		if badan.is_in_group(g):
			return false
	var p := badan.get_parent()
	while p != null:
		if p.is_in_group("BuildGrid") or p.is_in_group("Player"):
			return false
		for g in GRUP_OBJEK:
			if p.is_in_group(g):
				return false
		p = p.get_parent()
	return true


func _tambah_segmen_world(a: Vector2, b: Vector2) -> void:
	var panjang := a.distance_to(b)
	if panjang < 0.05:
		return
	var bil := maxi(1, int(ceil(panjang / SEGMEN_STRUKTUR_LANGKAH)))
	var sebelum := a
	for i in range(1, bil + 1):
		var kini := a.lerp(b, float(i) / float(bil))
		_segmen_struktur_statikk.append(PackedVector2Array([sebelum, kini]))
		sebelum = kini


func _tambah_poligon_ke_segmen(titik: PackedVector2Array, xf: Transform2D, tutup: bool) -> void:
	var n := titik.size()
	if n < 2:
		return
	var jumlah := n if tutup else n - 1
	for i in range(jumlah):
		var a: Vector2 = xf * titik[i]
		var b: Vector2 = xf * titik[(i + 1) % n]
		_tambah_segmen_world(a, b)


func _tambah_bentuk_ke_segmen(shape: Shape2D, xf: Transform2D) -> void:
	if shape == null:
		return
	if shape is RectangleShape2D:
		var half := (shape as RectangleShape2D).size * 0.5
		var pts := PackedVector2Array([
			Vector2(-half.x, -half.y), Vector2(half.x, -half.y),
			Vector2(half.x, half.y), Vector2(-half.x, half.y),
		])
		_tambah_poligon_ke_segmen(pts, xf, true)
	elif shape is ConvexPolygonShape2D:
		_tambah_poligon_ke_segmen((shape as ConvexPolygonShape2D).points, xf, true)
	elif shape is ConcavePolygonShape2D:
		var segs: PackedVector2Array = (shape as ConcavePolygonShape2D).segments
		var i := 0
		while i + 1 < segs.size():
			_tambah_segmen_world(xf * segs[i], xf * segs[i + 1])
			i += 2
	elif shape is SegmentShape2D:
		var sg := shape as SegmentShape2D
		_tambah_segmen_world(xf * sg.a, xf * sg.b)
	elif shape is CircleShape2D:
		var r := (shape as CircleShape2D).radius
		var pts := PackedVector2Array()
		for i in 16:
			pts.append(Vector2.from_angle(TAU * float(i) / 16.0) * r)
		_tambah_poligon_ke_segmen(pts, xf, true)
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
		_tambah_poligon_ke_segmen(pts, xf, true)


## Bina cache segmen struktur statik sekali sahaja (level wall, The Gate,
## The Aqua Husk, StaticBody2D + CollisionPolygon2D/CollisionShape2D).
func _bina_cache_struktur_statikk() -> void:
	_segmen_struktur_statikk.clear()
	if not is_inside_tree():
		_struktur_statikk_siap = false
		return
	_struktur_statikk_siap = true
	var semua := get_tree().root.find_children("*", "StaticBody2D", true, false)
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
				_tambah_poligon_ke_segmen(cp.polygon, cp.global_transform, true)
			elif anak is CollisionShape2D:
				var cs := anak as CollisionShape2D
				if cs.disabled or cs.shape == null:
					continue
				_tambah_bentuk_ke_segmen(cs.shape, cs.global_transform)
	_bina_pulau_statikk()


## Bina segmen garis bentuk pulau/planet daripada poligon sebenar
## (group BiomeKoloniAnt), bukan petak.
func _bina_pulau_statikk() -> void:
	_segmen_pulau_statikk.clear()
	if not is_inside_tree():
		return
	for n in get_tree().get_nodes_in_group("BiomeKoloniAnt"):
		if not is_instance_valid(n) or not n.has_method("poligon_map"):
			continue
		var pol: PackedVector2Array = n.call("poligon_map")
		if pol.size() < 3:
			continue
		for i in range(pol.size()):
			var a: Vector2 = pol[i]
			var b: Vector2 = pol[(i + 1) % pol.size()]
			var panjang := a.distance_to(b)
			if panjang < 0.05:
				continue
			var bil := maxi(1, int(ceil(panjang / SEGMEN_STRUKTUR_LANGKAH)))
			var sebelum := a
			for j in range(1, bil + 1):
				var kini := a.lerp(b, float(j) / float(bil))
				_segmen_pulau_statikk.append(PackedVector2Array([sebelum, kini]))
				sebelum = kini


func segmen_pulau_statikk() -> Array:
	return _segmen_pulau_statikk.duplicate()


## Bilangan segmen garis pulau yang berada dalam sel sudah diterokai.
func bilangan_segmen_pulau_terlihat() -> int:
	var n := 0
	for s in _segmen_pulau_statikk:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var mid := (a + b) * 0.5
		var sel := Vector2i(floori(mid.x / SAIZ_SEL), floori(mid.y / SAIZ_SEL))
		if _dilalui.has(sel):
			n += 1
	return n


func struktur_statikk_siap() -> bool:
	return _struktur_statikk_siap


func bilangan_segmen_struktur_statikk() -> int:
	return _segmen_struktur_statikk.size()


func segmen_struktur_statikk() -> Array:
	return _segmen_struktur_statikk.duplicate()


## Bilangan segmen struktur statik yang berada dalam sel sudah diterokai.
func kira_segmen_struktur_statikk_terlihat() -> int:
	var n := 0
	for s in _segmen_struktur_statikk:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var mid := (a + b) * 0.5
		var sel := Vector2i(floori(mid.x / SAIZ_SEL), floori(mid.y / SAIZ_SEL))
		if _dilalui.has(sel):
			n += 1
	return n


func _lukis_struktur_statikk(c: CanvasItem, pusat: Vector2, tengah: Vector2,
		skala: float, w: float, h: float) -> void:
	if c != null and not _segmen_pulau_statikk.is_empty():
		for s in _segmen_pulau_statikk:
			var pa: Vector2 = s[0]
			var pb: Vector2 = s[1]
			var pmid := (pa + pb) * 0.5
			var psel := Vector2i(floori(pmid.x / SAIZ_SEL), floori(pmid.y / SAIZ_SEL))
			if not _dilalui.has(psel):
				continue
			var psa := tengah + (pa - pusat) * skala
			var psb := tengah + (pb - pusat) * skala
			if (psa.x < 0.0 and psb.x < 0.0) or (psa.x > w and psb.x > w) \
					or (psa.y < 0.0 and psb.y < 0.0) or (psa.y > h and psb.y > h):
				continue
			c.draw_line(psa, psb, WARNA_PULAU, 1.35, true)
	if c == null or _segmen_struktur_statikk.is_empty():
		return
	for s in _segmen_struktur_statikk:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var mid := (a + b) * 0.5
		var sel := Vector2i(floori(mid.x / SAIZ_SEL), floori(mid.y / SAIZ_SEL))
		if not _dilalui.has(sel):
			continue
		var sa := tengah + (a - pusat) * skala
		var sb := tengah + (b - pusat) * skala
		if (sa.x < 0.0 and sb.x < 0.0) or (sa.x > w and sb.x > w) \
				or (sa.y < 0.0 and sb.y < 0.0) or (sa.y > h and sb.y > h):
			continue
		c.draw_line(sa, sb, WARNA_DINDING, 1.15, true)


func _tekstur_anak_animasi(spr: AnimatedSprite2D) -> Texture2D:
	if spr.sprite_frames == null or spr.sprite_frames.get_animation_names().is_empty():
		return null
	var anim := spr.animation
	if not spr.sprite_frames.has_animation(anim):
		anim = spr.sprite_frames.get_animation_names()[0]
	var kira: int = spr.sprite_frames.get_frame_count(anim)
	if kira <= 0:
		return null
	var idx: int = clampi(spr.frame, 0, kira - 1)
	return spr.sprite_frames.get_frame_texture(anim, idx)


## Poligon outline dalam koordinat lokal sprite (dari alpha tekstur, bukan
## kotak collision). Hasil di-cache ikut tekstur/frame/offset/flip.
func _poligon_untuk_sprite(spr: Node) -> Array:
	if spr == null or not is_instance_valid(spr):
		return []
	var tex: Texture2D = null
	var pangkal := Rect2()
	var saiz_penuh := Vector2.ZERO
	var centered := true
	var offset := Vector2.ZERO
	var flip_h := false
	var flip_v := false
	var jenis := ""
	if spr is Sprite2D:
		var s := spr as Sprite2D
		tex = s.texture
		if tex == null:
			return []
		jenis = "S"
		centered = s.centered
		offset = s.offset
		flip_h = s.flip_h
		flip_v = s.flip_v
		saiz_penuh = tex.get_size()
		pangkal = Rect2(Vector2.ZERO, saiz_penuh)
		if s.region_enabled:
			pangkal = s.region_rect
		elif s.hframes > 1 or s.vframes > 1:
			var fw := saiz_penuh.x / float(maxi(s.hframes, 1))
			var fh := saiz_penuh.y / float(maxi(s.vframes, 1))
			var koor := s.frame_coords
			pangkal = Rect2(Vector2(koor.x * fw, koor.y * fh), Vector2(fw, fh))
	elif spr is AnimatedSprite2D:
		var a := spr as AnimatedSprite2D
		tex = _tekstur_anak_animasi(a)
		if tex == null:
			return []
		jenis = "A"
		centered = a.centered
		offset = a.offset
		flip_h = a.flip_h
		flip_v = a.flip_v
		saiz_penuh = tex.get_size()
		pangkal = Rect2(Vector2.ZERO, saiz_penuh)
	else:
		return []
	var kunci := "%s|%d|%s|%s|%s|%s|%s" % [jenis, int(tex.get_instance_id()),
		str(pangkal), str(centered), str(offset), str(flip_h), str(flip_v)]
	if _cache_outline.has(kunci):
		return _cache_outline[kunci]
	var img: Image = tex.get_image()
	if img == null:
		return []
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var rp := Rect2i(int(pangkal.position.x), int(pangkal.position.y),
		int(pangkal.size.x), int(pangkal.size.y))
	if rp.position != Vector2i.ZERO or rp.size != img.get_size():
		if rp.size.x <= 0 or rp.size.y <= 0:
			return []
		img = img.get_region(rp)
	var saiz := Vector2(img.get_width(), img.get_height())
	var bm := BitMap.new()
	bm.create_from_image_alpha(img, 0.2)
	var mentah := bm.opaque_to_polygons(Rect2(Vector2.ZERO, saiz), 1.0)
	var poligon: Array = []
	for p in mentah:
		if p.size() < 3:
			continue
		var lokal := PackedVector2Array()
		for titik in p:
			var q: Vector2 = titik
			if flip_h:
				q.x = saiz.x - q.x
			if flip_v:
				q.y = saiz.y - q.y
			if centered:
				q -= saiz * 0.5
			q += offset
			lokal.append(q)
		poligon.append(lokal)
	if _cache_outline.size() >= OUTLINE_CACHE_MAKS:
		_cache_outline.clear()
	_cache_outline[kunci] = poligon
	return poligon


## Poligon jubin struktur (wall/door) dalam unit tile 16px, berpusat di 0.
func _poligon_jubin(tex: Texture2D, rp: Rect2, kunci: String) -> Array:
	if _cache_jubin.has(kunci):
		return _cache_jubin[kunci]
	if tex == null or rp.size.x <= 0.0 or rp.size.y <= 0.0:
		return []
	var img: Image = tex.get_image()
	if img == null:
		return []
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var r := Rect2i(int(rp.position.x), int(rp.position.y), int(rp.size.x), int(rp.size.y))
	if r.position != Vector2i.ZERO or r.size != img.get_size():
		if r.position.x < 0 or r.position.y < 0 \
				or r.end.x > img.get_width() or r.end.y > img.get_height():
			return []
		img = img.get_region(r)
	var saiz := Vector2(img.get_width(), img.get_height())
	var bm := BitMap.new()
	bm.create_from_image_alpha(img, 0.2)
	var mentah := bm.opaque_to_polygons(Rect2(Vector2.ZERO, saiz), 1.0)
	var poligon: Array = []
	for p in mentah:
		if p.size() < 3:
			continue
		var lokal := PackedVector2Array()
		for titik in p:
			var q: Vector2 = (titik / saiz - Vector2(0.5, 0.5)) * SAIZ_TILE_BINA
			lokal.append(q)
		poligon.append(lokal)
	if _cache_jubin.size() >= OUTLINE_CACHE_MAKS:
		_cache_jubin.clear()
	_cache_jubin[kunci] = poligon
	return poligon


func bilangan_cache_outline() -> int:
	return _cache_outline.size()


func bilangan_cache_jubin() -> int:
	return _cache_jubin.size()


func senarai_objek_radar() -> Array:
	return _senarai_objek.duplicate()


func senarai_struktur_radar() -> Array:
	return _senarai_struktur.duplicate(true)


## Bilangan tile wall/door yang selnya sudah diterokai (dilukis di map).
func bilangan_struktur_map() -> int:
	var n := 0
	for e in _senarai_struktur:
		var g: Vector2i = e.get("sel", Vector2i.ZERO)
		var pusat := (Vector2(g) + Vector2(0.5, 0.5)) * SAIZ_TILE_BINA
		var sel := Vector2i(floori(pusat.x / SAIZ_SEL), floori(pusat.y / SAIZ_SEL))
		if _dilalui.has(sel):
			n += 1
	return n


func _lukis_struktur(c: CanvasItem, pusat: Vector2, tengah: Vector2,
		skala: float, w: float, h: float) -> void:
	if c == null or _senarai_struktur.is_empty():
		return
	var grid: Node = null
	if is_inside_tree():
		grid = get_tree().get_first_node_in_group("BuildGrid")
	var tile_dict = grid.get("_tile") if grid != null else null
	for e in _senarai_struktur:
		var g: Vector2i = e.get("sel", Vector2i.ZERO)
		var jenis := int(e.get("jenis", 0))
		var pusat_tile := (Vector2(g) + Vector2(0.5, 0.5)) * SAIZ_TILE_BINA
		var sel := Vector2i(floori(pusat_tile.x / SAIZ_SEL), floori(pusat_tile.y / SAIZ_SEL))
		if not _dilalui.has(sel):
			continue
		var layar_tile := tengah + (pusat_tile - pusat) * skala
		if layar_tile.x < -60.0 or layar_tile.x > w + 60.0 \
				or layar_tile.y < -60.0 or layar_tile.y > h + 60.0:
			continue
		var poligon: Array = []
		var warna: Color = WARNA_DINDING
		var putaran := 0.0
		if jenis == 1:
			var topeng := 0
			if grid != null and grid.has_method("_topeng_dinding"):
				topeng = int(grid.call("_topeng_dinding", g))
			elif typeof(tile_dict) == TYPE_DICTIONARY:
				for pasangan in [
					[Vector2i(0, -1), 1], [Vector2i(1, 0), 2],
					[Vector2i(0, 1), 4], [Vector2i(-1, 0), 8],
				]:
					var j := int((tile_dict as Dictionary).get(g + (pasangan[0] as Vector2i), -1))
					if j == 1 or j == 2:
						topeng |= int(pasangan[1])
			var jubin := Rect2(
				Vector2(float(topeng % 4), float(topeng / 4)) * SAIZ_JUBIN_DINDING,
				Vector2(SAIZ_JUBIN_DINDING, SAIZ_JUBIN_DINDING))
			poligon = _poligon_jubin(TEKSTUR_DINDING, jubin, "W|%d" % topeng)
			warna = WARNA_DINDING
		elif jenis == 2:
			var menegak := false
			if typeof(tile_dict) == TYPE_DICTIONARY:
				var kamus: Dictionary = tile_dict
				menegak = int(kamus.get(g + Vector2i(0, -1), -1)) == 1 \
					and int(kamus.get(g + Vector2i(0, 1), -1)) == 1
			if menegak:
				putaran = PI * 0.5
			poligon = _poligon_jubin(TEKSTUR_PINTU,
				Rect2(Vector2.ZERO, TEKSTUR_PINTU.get_size()), "D|%d" % int(menegak))
			warna = WARNA_PINTU
		if poligon.is_empty():
			continue
		var xf := Transform2D(putaran, Vector2.ZERO)
		for p in poligon:
			if p.size() < 3:
				continue
			var layar := PackedVector2Array()
			layar.resize(p.size() + 1)
			for i in range(p.size()):
				var q: Vector2 = xf * (p[i] as Vector2)
				layar[i] = layar_tile + q * skala
			layar[p.size()] = layar[0]
			c.draw_polyline(layar, warna, 1.15, true)


func _lukis_teks_map(c: CanvasItem, pos: Vector2, teks: String, warna: Color,
		saiz: int = 9) -> void:
	if c == null:
		return
	var fon: Font = ThemeDB.fallback_font
	if fon == null or teks == "":
		return
	c.draw_string_outline(fon, pos, teks, HORIZONTAL_ALIGNMENT_LEFT, -1, saiz, 2,
		Color(0.0, 0.0, 0.0, 0.95))
	c.draw_string(fon, pos, teks, HORIZONTAL_ALIGNMENT_LEFT, -1, saiz, warna)


func _lukis_label_tempat(c: CanvasItem, pusat: Vector2, tengah: Vector2,
		skala: float, w: float, h: float) -> void:
	if c == null:
		return
	for e in label_tempat_map():
		var pos: Vector2 = e.get("pos", Vector2.ZERO)
		var layar := tengah + (pos - pusat) * skala
		if layar.x < -120.0 or layar.x > w + 40.0 or layar.y < -30.0 or layar.y > h + 30.0:
			continue
		_lukis_teks_map(c, layar + Vector2(4.0, -4.0), str(e.get("nama", "")), WARNA_LOKASI, 9)


func _lukis_objek(pusat: Vector2, tengah: Vector2, skala: float, w: float, h: float) -> void:
	if _senarai_objek.is_empty():
		return
	var tebal: float = 1.15
	for e in _senarai_objek:
		var nod = e.get("nod")
		var spr = e.get("sprite")
		if not is_instance_valid(nod) or not is_instance_valid(spr):
			continue
		if spr is CanvasItem and not (spr as CanvasItem).is_visible_in_tree():
			continue
		var pos_obj: Vector2 = (nod as Node2D).global_position
		if not dalam_kawasan_scan(pos_obj):
			continue
		var layar_obj := tengah + (pos_obj - pusat) * skala
		if layar_obj.x < -80.0 or layar_obj.x > w + 80.0 \
				or layar_obj.y < -80.0 or layar_obj.y > h + 80.0:
			continue
		var jenis := str(e.get("jenis", "objek"))
		var warna := warna_objek(jenis)
		var poligon: Array = _poligon_untuk_sprite(spr)
		if not poligon.is_empty():
			var xf: Transform2D = (spr as Node2D).global_transform
			for p in poligon:
				if p.size() < 3:
					continue
				var layar := PackedVector2Array()
				layar.resize(p.size() + 1)
				for i in range(p.size()):
					var wp: Vector2 = xf * p[i]
					layar[i] = tengah + (wp - pusat) * skala
				layar[p.size()] = layar[0]
				_kanvas.draw_polyline(layar, warna, tebal, true)
		if jenis == "kapal":
			# Marker kapal hijau dengan nama kapal di sebelahnya.
			_kanvas.draw_circle(layar_obj, 3.0, warna)
			var nama := str(e.get("label", ""))
			if nama != "":
				_lukis_teks_map(_kanvas, layar_obj + Vector2(7.0, -5.0), nama, WARNA_KAPAL, 8)
		elif jenis == "beg":
			_kanvas.draw_circle(layar_obj, 2.6, warna)


## Marker pemain: bulat biru sahaja, tiada kon pandang.
func _lukis_penanda_pemain(tengah: Vector2, _arah: Vector2 = Vector2.ZERO) -> void:
	_kanvas.draw_circle(tengah, 5.4, WARNA_PEMAIN)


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


## Kemas sempadan sel explore; bbox hanya dikira semula bila data berubah.
func _kemas_bbox_dilalui() -> bool:
	if _dilalui.is_empty():
		_bbox_versi = _versi_dilalui
		_bbox_saiz = 0
		return false
	if _bbox_versi == _versi_dilalui and _bbox_saiz == _dilalui.size():
		return true
	var min_x := 2147483647
	var min_y := 2147483647
	var max_x := -2147483647
	var max_y := -2147483647
	for k in _dilalui.keys():
		if typeof(k) != TYPE_VECTOR2I:
			continue
		var sel := k as Vector2i
		min_x = mini(min_x, sel.x)
		min_y = mini(min_y, sel.y)
		max_x = maxi(max_x, sel.x)
		max_y = maxi(max_y, sel.y)
	if min_x > max_x or min_y > max_y:
		return false
	_bbox_min = Vector2i(min_x, min_y)
	_bbox_maks = Vector2i(max_x, max_y)
	_bbox_versi = _versi_dilalui
	_bbox_saiz = _dilalui.size()
	return true


## Nod yang menentukan kawasan buildable sebenar (asteroid + pulau biome).
func _senarai_nod_boleh_bina() -> Array:
	var hasil: Array = []
	if not is_inside_tree():
		return hasil
	var dilihat: Dictionary = {}
	for nama_kumpulan in GRUP_BUILDABLE:
		for n in get_tree().get_nodes_in_group(nama_kumpulan):
			if not is_instance_valid(n) or not n.has_method("boleh_bina_di"):
				continue
			var id_nod: int = n.get_instance_id()
			if dilihat.has(id_nod):
				continue
			dilihat[id_nod] = true
			hasil.append(n)
	return hasil


func _tanda_boleh_bina() -> String:
	var bahagian: Array = []
	for n in _senarai_nod_boleh_bina():
		var pos: Vector2 = (n as Node2D).global_position if n is Node2D else Vector2.ZERO
		bahagian.append("%d@%.1f,%.1f" % [n.get_instance_id(), pos.x, pos.y])
	bahagian.sort()
	return ",".join(bahagian)


func _titik_boleh_bina(pos_dunia: Vector2, nod_bina: Array) -> bool:
	for n in nod_bina:
		if is_instance_valid(n) and bool(n.call("boleh_bina_di", pos_dunia)):
			return true
	return false


## Adakah titik dunia ini dalam kawasan boleh letak floor (data sebenar)?
func sel_boleh_bina(pos_dunia: Vector2) -> bool:
	return _titik_boleh_bina(pos_dunia, _senarai_nod_boleh_bina())


## Warna sel explore: hijau bila pusat sel dalam kawasan buildable.
func warna_sel_explore(sel: Vector2i) -> Color:
	var pusat_sel := Vector2((float(sel.x) + 0.5) * SAIZ_SEL,
		(float(sel.y) + 0.5) * SAIZ_SEL)
	if _titik_boleh_bina(pusat_sel, _senarai_nod_boleh_bina()):
		return WARNA_BUILDABLE
	return WARNA_EKSPLOR


## Bilangan sel yang sudah diterokai dan berada dalam kawasan buildable.
func bilangan_sel_explore_boleh_bina() -> int:
	var nod_bina: Array = _senarai_nod_boleh_bina()
	var jumlah: int = 0
	for k in _dilalui.keys():
		if typeof(k) != TYPE_VECTOR2I:
			continue
		var sel := k as Vector2i
		var pusat_sel := Vector2((float(sel.x) + 0.5) * SAIZ_SEL,
			(float(sel.y) + 0.5) * SAIZ_SEL)
		if _titik_boleh_bina(pusat_sel, nod_bina):
			jumlah += 1
	return jumlah


func _lukis_kawasan_explore(c: CanvasItem, pusat: Vector2, tengah: Vector2,
		skala: float, w: float, h: float) -> void:
	if c == null or _dilalui.is_empty():
		return
	var asal_dunia := pusat - tengah / skala
	var akhir_dunia := pusat + (Vector2(w, h) - tengah) / skala
	var min_x := floori(asal_dunia.x / SAIZ_SEL)
	var max_x := floori(akhir_dunia.x / SAIZ_SEL)
	var min_y := floori(asal_dunia.y / SAIZ_SEL)
	var max_y := floori(akhir_dunia.y / SAIZ_SEL)
	var saiz_layar: float = SAIZ_SEL * skala
	var tebal_border: float = 1.5
	var nod_bina: Array = _senarai_nod_boleh_bina()
	for cx in range(min_x, max_x + 1):
		for cy in range(min_y, max_y + 1):
			var sel := Vector2i(cx, cy)
			if not _dilalui.has(sel):
				continue
			var pusat_sel := Vector2((float(cx) + 0.5) * SAIZ_SEL,
				(float(cy) + 0.5) * SAIZ_SEL)
			var layar := tengah + (pusat_sel - pusat) * skala
			var saiz := Vector2(saiz_layar, saiz_layar)
			var rect := Rect2(layar - saiz * 0.5, saiz)
			# Lorek kawasan explore (hijau jika buildable); luar border merah = belum explore.
			var warna_sel: Color = WARNA_BUILDABLE \
				if _titik_boleh_bina(pusat_sel, nod_bina) else WARNA_EKSPLOR
			c.draw_rect(rect, warna_sel)
			var kiri := rect.position.x
			var kanan := rect.end.x
			var atas := rect.position.y
			var bawah := rect.end.y
			if not _dilalui.has(Vector2i(cx, cy - 1)):
				c.draw_line(Vector2(kiri, atas), Vector2(kanan, atas), WARNA_BORDER_EXPLORE, tebal_border, true)
			if not _dilalui.has(Vector2i(cx + 1, cy)):
				c.draw_line(Vector2(kanan, atas), Vector2(kanan, bawah), WARNA_BORDER_EXPLORE, tebal_border, true)
			if not _dilalui.has(Vector2i(cx, cy + 1)):
				c.draw_line(Vector2(kanan, bawah), Vector2(kiri, bawah), WARNA_BORDER_EXPLORE, tebal_border, true)
			if not _dilalui.has(Vector2i(cx - 1, cy)):
				c.draw_line(Vector2(kiri, bawah), Vector2(kiri, atas), WARNA_BORDER_EXPLORE, tebal_border, true)


## Dilukis ke SubViewport statik sekali bila geometri/kandungan berubah.
func _lukis_lapisan_statik() -> void:
	if _pelukis_statik == null or not is_instance_valid(_pelukis_statik):
		return
	_kira_lukis_statik += 1
	var c: CanvasItem = _pelukis_statik
	var pusat: Vector2 = _st_asal
	var tengah := Vector2.ZERO
	var skala: float = _st_skala_tex
	var w: float = _st_saiz.x
	var h: float = _st_saiz.y
	_lukis_kawasan_explore(c, pusat, tengah, skala, w, h)
	_lukis_struktur(c, pusat, tengah, skala, w, h)
	_lukis_struktur_statikk(c, pusat, tengah, skala, w, h)
	_lukis_label_tempat(c, pusat, tengah, skala, w, h)


func _lukis_statik_ke_kanvas(pusat: Vector2, tengah: Vector2,
		skala: float, w: float, h: float) -> void:
	_lukis_kawasan_explore(_kanvas, pusat, tengah, skala, w, h)
	_lukis_struktur(_kanvas, pusat, tengah, skala, w, h)
	_lukis_struktur_statikk(_kanvas, pusat, tengah, skala, w, h)
	_lukis_label_tempat(_kanvas, pusat, tengah, skala, w, h)


## Pastikan tekstur statik world-space sedia. Ia diguna semula untuk pan,
## zoom dan pergerakan pemain; dibina semula hanya bila explore/wall/
## nama tempat berubah (dengan had kadar semasa explore berterusan).
func _pastikan_lapisan_statik() -> void:
	if not _kemas_bbox_dilalui():
		_tekstur_statik = null
		_kotak_statik = Rect2()
		_kunci_statik = "kosong|%d" % _versi_dilalui
		return
	var min_w := Vector2(_bbox_min) * SAIZ_SEL - Vector2(SAIZ_SEL, SAIZ_SEL)
	var max_w := (Vector2(_bbox_maks) + Vector2.ONE) * SAIZ_SEL + Vector2(SAIZ_SEL, SAIZ_SEL)
	var kotak := Rect2(min_w, max_w - min_w)
	var saiz_world: Vector2 = kotak.size
	var skala_tex := minf(1.0, float(SAIZ_TEKSTUR_STATIK_MAKS) / maxf(maxf(saiz_world.x, saiz_world.y), 1.0))
	var saiz_tex := Vector2i(maxi(1, int(ceil(saiz_world.x * skala_tex))),
		maxi(1, int(ceil(saiz_world.y * skala_tex))))
	var label_key := str(label_tempat_map())
	var tanda_bina := _tanda_boleh_bina()
	var kunci := "%s|%d|%d|%d|%s|%s|%s" % [str(kotak), _versi_dilalui,
		_dilalui.size(), _versi_struktur, str(saiz_tex), label_key, tanda_bina]
	if kunci == _kunci_statik and _tekstur_statik != null and _kotak_statik.size.x > 0.0:
		return
	var sekarang := float(Time.get_ticks_msec()) / 1000.0
	var struktur_berubah := _versi_struktur != _versi_struktur_statik \
			or label_key != _label_statik or tanda_bina != _tanda_bina_statik
	# Semasa pemain meneroka kawasan baharu, bina semula tekstur statik
	# paling kerap sekali setiap SELANG_STATIK; perubahan wall/nama serta-merta.
	if _kunci_statik != "" and _tekstur_statik != null \
			and not struktur_berubah \
			and (sekarang - _masa_statik_bina) < SELANG_STATIK:
		_statik_perlu_lukis = true
		return
	_kunci_statik = kunci
	_versi_struktur_statik = _versi_struktur
	_label_statik = label_key
	_tanda_bina_statik = tanda_bina
	_kotak_statik = kotak
	_st_asal = kotak.position
	_st_skala_tex = skala_tex
	_st_saiz = Vector2(saiz_tex)
	_masa_statik_bina = sekarang
	if _stvp_statik == null:
		_siapkan_lapisan_statik()
	if _stvp_statik == null or _pelukis_statik == null:
		_tekstur_statik = null
		return
	if _stvp_statik.size != saiz_tex:
		_stvp_statik.size = saiz_tex
	_pelukis_statik.queue_redraw()
	_stvp_statik.render_target_update_mode = SubViewport.UPDATE_ONCE
	_tekstur_statik = _stvp_statik.get_texture()
	# Redraw dynamic seterusnya selepas viewport statik siap dilukis.
	_statik_perlu_lukis = true


func ada_tekstur_statik() -> bool:
	return _tekstur_statik != null and _kotak_statik.size.x > 0.0


func bilangan_lukis_lapisan_statik() -> int:
	return _kira_lukis_statik


func _lukis_radar() -> void:
	if not is_instance_valid(_kanvas):
		return
	var w: float = _kanvas.size.x
	var h: float = _kanvas.size.y
	if w <= 0.0 or h <= 0.0:
		return
	# Latar map hitam.
	_kanvas.draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), WARNA_LATAR_MAP)
	if not is_instance_valid(_pemain):
		return
	var pusat: Vector2 = _pusat_pandangan()
	var tengah := Vector2(w * 0.5, h * 0.5)
	var skala := _skala_semasa()
	if skala <= 0.0:
		return
	# Lapisan statik (explore, wall/door, struktur, nama tempat) daripada
	# tekstur cache; lapisan dynamic sahaja dilukis setiap redraw.
	_pastikan_lapisan_statik()
	if _tekstur_statik != null and _kotak_statik.size.x > 0.0:
		var pos_teks: Vector2 = tengah + (_kotak_statik.position - pusat) * skala
		_kanvas.draw_texture_rect(_tekstur_statik, Rect2(pos_teks, _kotak_statik.size * skala), false)
	else:
		_lukis_statik_ke_kanvas(pusat, tengah, skala, w, h)
	_lukis_objek(pusat, tengah, skala, w, h)
	var pos_pemain: Vector2 = _pemain.global_position
	var layar_pemain := tengah + (pos_pemain - pusat) * skala
	var radius_semasa: float = radius_scan()
	_kanvas.draw_arc(layar_pemain, radius_semasa * skala, 0.0, TAU, 48,
		Color(WARNA_AKSEN, 0.40), 1.0)
	var arah: Vector2 = arah_pandang_pemain()
	if arah.length_squared() < 0.0001:
		arah = Vector2.UP
	_arah_pandang = arah.normalized()
	_lukis_penanda_pemain(layar_pemain)
	_lukis_penanda_waypoint(pusat, tengah, skala)
	_pos_lukis = pos_pemain
	_pusat_lukis = pusat
	_arah_lukis = _arah_pandang
	_radius_lukis = radius_semasa
	_versi_lukis = _versi_dilalui
