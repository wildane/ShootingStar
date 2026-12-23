class_name Tutorial
extends CanvasLayer

# ==========================================================
# TUTORIAL PEMAIN BAHARU (SENARAI SEMAK + COACH MARK)
#
# Setiap langkah ada syarat sendiri (Callable), jadi tutorial maju ikut
# apa yang pemain buat — bukan ikut masa atau teks yang dipaksa.
# Untuk tambah langkah baharu, cukup tambah satu entri dalam
# _senarai_langkah(); UI dan penyimpanan status tidak perlu diubah.
#
# Status tutorial disimpan dalam user://tutorial.json (bebas daripada slot
# simpanan), jadi ia lepas sekali sahaja dan di-reset oleh
# SaveManager.mula_permainan_baru(). Setiap langkah yang lulus terus ditulis
# ke fail itu, jadi New Game bermula dari langkah 1 manakala Load Game
# menyambung semula pada langkah yang belum siap.
# ==========================================================

signal tamat

const SafeArea := preload("res://scene/ui/SafeArea.gd")
const LALUAN_STATUS: String = "user://tutorial.json"
const LAYER_TUTORIAL: int = 100  # bawah SaveMenu (101) supaya menu menutupinya

const FON_TAJUK: int = 7
const FON_TEKS: int = 9
const FON_SENARAI: int = 7

# Jarak pemain mesti bergerak sebelum langkah pertama dikira lulus.
const JARAK_BERGERAK: float = 40.0
# Jaring keselamatan: langkah tidak boleh menyekat pemain selama-lamanya.
const MASA_MAKS_LANGKAH: float = 25.0
# Beri masa fade hitam level_3 habis sebelum tutorial muncul.
const JEDA_MULA: float = 1.6
# Jarak pemain ke stesen cas yang dikira "sudah sampai".
const JARAK_CAS: float = 34.0
# Berapa keping Steel yang perlu dilebur dalam langkah relau.
const ID_KELULI: String = "item_0009"
const KELULI_PERLU: int = 4
# Berapa tile lantai yang perlu dibina dalam asteroid.
const LANTAI_PERLU: int = 4
# Berapa saat pemain mesti kekal dekat stesen cas sebelum langkah tenaga lulus.
const MASA_CAS: float = 3.0

# Senarai semak diletak di kanan skrin, di bawah bar hati & tenaga HUD.
# Bar itu bermula pada offset_top 6 dengan tinggi HpBar.SAIZ_MENEGAK (68),
# jadi 74 + 8 jarak = 82. Ia di kanan supaya tidak menutupi ikon hati.
const JIDAR_SENARAI: float = 8.0
const Y_SENARAI: float = 82.0

const WARNA_AKSEN: Color = Color(0.40, 0.80, 0.92)
const WARNA_TEKS: Color = Color(0.86, 0.95, 1.0)
const WARNA_REDUP: Color = Color(0.55, 0.65, 0.75, 0.80)
const WARNA_SIAP: Color = Color(0.45, 0.85, 0.55, 0.90)

var _akar: Control
var _kad: PanelContainer
var _label_teks: Label
var _cincin: Control
# Cincin kedua untuk ikon tenaga pada HUD (langkah tenaga sahaja).
var _cincin_hud: Control
var _senarai_semak: PanelContainer
var _butang_langkau: Button
# Butang pengesahan dalam kad teks (langkah penutup sahaja).
var _butang_sah: Button
var _baris: Array[Label] = []

var _langkah_semua: Array = []
var _langkah: int = 0
# Langkah pertama yang perlu dibuat semasa mula (hasil sambungan status).
var _langkah_awal: int = 0
var _masa_langkah: float = 0.0
var _aktif: bool = false
var _tamat: bool = false

var _pemain: Node2D = null
var _pos_asal: Vector2 = Vector2.ZERO
# Kiraan penggunaan objek semasa langkah bermula (pintu, meteor).
var _pintu_awal: int = 0
var _meteorit_awal: int = 0
# Berapa lama pemain sudah berada dekat stesen cas dalam langkah tenaga.
var _masa_dekat_cas: float = 0.0
# Bilangan Steel dalam beg semasa langkah relau bermula.
var _keluli_awal: int = 0
# Bilangan lantai siap semasa langkah bina lantai bermula.
var _lantai_awal: int = 0


# Cincin berdenyut yang menunjuk tempat pemain patut tekan/drag.
class CincinTunjuk:
	extends Control

	var masa: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		masa += delta
		queue_redraw()

	func _draw() -> void:
		var pusat: Vector2 = size * 0.5
		var denyut: float = 0.5 + 0.5 * sin(masa * 3.0)
		var jejari: float = 22.0 + denyut * 9.0
		# Warna aksen ditulis terus kerana kelas dalaman tidak nampak const induk.
		var warna := Color(0.40, 0.80, 0.92)
		draw_arc(pusat, jejari, 0.0, TAU, 48, Color(warna, 0.85), 2.0, true)
		draw_circle(pusat, 3.0, Color(warna, 0.95))


func _ready() -> void:
	layer = LAYER_TUTORIAL
	# Tutorial ikut pause permainan (default INHERIT): bila menu dibuka,
	# langkah tidak terus berdetik di belakang panel.
	if Tutorial.selesai():
		queue_free()
		return

	_bina_ui()

	# Sambung dari langkah yang belum siap. Kalau fail status kata semua
	# langkah sudah lulus (cth. fail lama tanpa bendera selesai), tutorial
	# tak perlu muncul langsung.
	_langkah_awal = _indeks_kemajuan()
	if _langkah_awal >= _langkah_semua.size():
		queue_free()
		return

	set_process(false)
	await _tunggu_pemain()
	if not is_inside_tree():
		return
	_mula_tutorial()


# ==========================================================
# LANGKAH TUTORIAL
# ==========================================================
# Setiap entri: id, label (senarai semak), teks (coach mark),
# cincin (Callable -> Vector2 skrin, pilihan) dan syarat (Callable -> bool).
func _senarai_langkah() -> Array:
	return [
		{
			"id": "bergerak",
			"label": "Move the astronaut",
			"teks": "Drag anywhere to move.\nTap the screen to go there.",
			"cincin": Callable(self, "_cincin_tengah"),
			"syarat": Callable(self, "_semak_bergerak"),
		},
		{
			"id": "pintu",
			"label": "Use the doorway",
			"teks": "Get close to an object and it glows green.\nWalk to the doorway, then tap it.",
			"sasaran_dunia": Callable(self, "_pos_dunia_pintu"),
			"mula": Callable(self, "_rekod_pintu"),
			"syarat": Callable(self, "_semak_pintu"),
			"masa_maks": 45.0,
		},
		{
			"id": "lombong",
			"label": "Mine a meteorite",
			"teks": "Fly into a meteorite to mine it.\nStay close — it takes a few hits.",
			"sasaran_dunia": Callable(self, "_pos_dunia_meteorit"),
			"mula": Callable(self, "_rekod_meteorit"),
			"syarat": Callable(self, "_semak_meteorit"),
			"masa_maks": 60.0,
		},
		{
			"id": "tenaga",
			"label": "Charge your energy",
			"teks": "Flying and drone shots drain your energy.\nThe charging station next to the doorway refills it —\nfollow the ring and stay beside it for 3 seconds.",
			"sasaran_dunia": Callable(self, "_pos_dunia_stesen_cas"),
			"cincin_hud": Callable(self, "_pos_hud_tenaga"),
			"mula": Callable(self, "_rekod_tenaga"),
			"syarat": Callable(self, "_semak_tenaga"),
			"masa_maks": 60.0,
		},
		{
			"id": "keluli",
			"label": "Smelt 4 steel",
			"teks": "Smelt 4 steel at the smelter.\nEach steel = 2 iron ore + 1 meteorite ice.",
			"sasaran_dunia": Callable(self, "_pos_dunia_relau"),
			"mula": Callable(self, "_rekod_keluli"),
			"syarat": Callable(self, "_semak_keluli"),
			"masa_maks": 180.0,
		},
		{
			"id": "lantai",
			"label": "Build 4 floors",
			"teks": "Fly into the asteroid and build 4 floors inside it.\nTap the build button, pick Floor, then tap a tile —\neach floor costs 1 steel.",
			"sasaran_dunia": Callable(self, "_pos_dunia_asteroid"),
			"mula": Callable(self, "_rekod_lantai"),
			"syarat": Callable(self, "_semak_lantai"),
			"masa_maks": 240.0,
		},
		{
			# Langkah penutup: tiada syarat, pemain tamatkan sendiri dengan
			# butang "Got it" selepas membaca penerangan.
			"id": "struktur",
			"label": "Build on the floors",
			"teks": "Every floor you build is a build zone.\nWalls, doors and furniture can all be placed on top of it —\npick one and tap a floor tile.",
			"sasaran_dunia": Callable(self, "_pos_dunia_asteroid"),
			"butang": "Got it",
			"masa_maks": 600.0,
		},
	]


func _cincin_tengah() -> Vector2:
	return get_viewport().get_visible_rect().size * Vector2(0.5, 0.52)


func _semak_bergerak() -> bool:
	if not is_instance_valid(_pemain):
		return false
	return _pemain.global_position.distance_to(_pos_asal) > JARAK_BERGERAK


# Nod dalam kumpulan yang paling dekat dengan pemain, atau null.
func _nod_terdekat(kumpulan: String) -> Node2D:
	if not is_instance_valid(_pemain):
		return null

	var terbaik: Node2D = null
	var jarak_terbaik: float = INF
	for nod in get_tree().get_nodes_in_group(kumpulan):
		if not (nod is Node2D):
			continue
		var jarak: float = (nod as Node2D).global_position.distance_to(_pemain.global_position)
		if jarak < jarak_terbaik:
			jarak_terbaik = jarak
			terbaik = nod
	return terbaik


# Posisi dunia sasaran supaya cincin tutorial boleh menunjuk ke sana.
# Vector2.INF bermakna tiada objek dalam kumpulan itu.
func _pos_dunia_kumpulan(kumpulan: String, ofset: Vector2) -> Vector2:
	var nod := _nod_terdekat(kumpulan)
	if nod == null:
		return Vector2.INF
	return nod.global_position + ofset


# Jumlah kiraan penggunaan bagi semua nod dalam kumpulan (cth. berapa kali
# pintu dipakai atau meteor dipukul).
func _jumlah_kumpulan(kumpulan: String, kunci: String) -> int:
	var jumlah: int = 0
	for nod in get_tree().get_nodes_in_group(kumpulan):
		if kunci in nod:
			jumlah += int(nod.get(kunci))
	return jumlah


# Sprite pintu dilukis 8 px di atas asal nod.
func _pos_dunia_pintu() -> Vector2:
	return _pos_dunia_kumpulan("Pintu", Vector2(0.0, -8.0))


func _rekod_pintu() -> void:
	_pintu_awal = _jumlah_kumpulan("Pintu", "jumlah_digunakan")


func _semak_pintu() -> bool:
	return _jumlah_kumpulan("Pintu", "jumlah_digunakan") > _pintu_awal


func _pos_dunia_meteorit() -> Vector2:
	return _pos_dunia_kumpulan("Meteorit", Vector2.ZERO)


func _rekod_meteorit() -> void:
	_meteorit_awal = _jumlah_kumpulan("Meteorit", "jumlah_dilombong")


func _semak_meteorit() -> bool:
	return _jumlah_kumpulan("Meteorit", "jumlah_dilombong") > _meteorit_awal


# Sprite stesen cas lebih kurang 16 unit tinggi, jadi cincin dinaikkan sedikit.
func _pos_dunia_stesen_cas() -> Vector2:
	return _pos_dunia_kumpulan("StesenCas", Vector2(0.0, -8.0))


# Pusat bar tenaga di HUD (kumpulan "HudTenaga") supaya pemain nampak bar
# mana yang sedang diisi. Vector2.INF bermakna HUD tiada/tersembunyi.
func _pos_hud_tenaga() -> Vector2:
	var nod := get_tree().get_first_node_in_group("HudTenaga")
	if not (nod is Control):
		return Vector2.INF
	var kawalan := nod as Control
	if not kawalan.is_visible_in_tree():
		return Vector2.INF
	return kawalan.get_global_rect().get_center()


# Adakah pemain berada dalam jarak cas stesen terdekat?
func _dekat_stesen_cas() -> bool:
	if not is_instance_valid(_pemain):
		return false
	var stesen := _nod_terdekat("StesenCas")
	if stesen == null:
		return false
	return stesen.global_position.distance_to(_pemain.global_position) <= JARAK_CAS


func _rekod_tenaga() -> void:
	_masa_dekat_cas = 0.0


# Lulus hanya bila pemain kekal dekat stesen cas selama MASA_CAS saat.
# Beralih keluar dari kawasan menetapkan semula kiraan, jadi pemain kena
# duduk dekat stesen sampai masa habis.
func _semak_tenaga() -> bool:
	if not _dekat_stesen_cas():
		_masa_dekat_cas = 0.0
		return false
	_masa_dekat_cas += get_process_delta_time()
	return _masa_dekat_cas >= MASA_CAS


# Sprite relau lebih kurang 20 unit tinggi, jadi cincin dinaikkan sedikit.
func _pos_dunia_relau() -> Vector2:
	return _pos_dunia_kumpulan("Relau", Vector2(0.0, -8.0))


func _bilangan_keluli() -> int:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null or not inv.has_method("bilangan_item"):
		return 0
	return int(inv.bilangan_item(ID_KELULI))


func _rekod_keluli() -> void:
	_keluli_awal = _bilangan_keluli()


# Lulus bila Steel dalam beg bertambah KELULI_PERLU keping sejak langkah mula,
# jadi steel yang sudah ada sebelum ini tidak terus meluluskan langkah.
func _semak_keluli() -> bool:
	return _bilangan_keluli() - _keluli_awal >= KELULI_PERLU


# Asteroid pangkalan (kumpulan "Asteroid") — cincin menunjuk ke batu tempat
# pemain perlu membina lantai.
func _pos_dunia_asteroid() -> Vector2:
	return _pos_dunia_kumpulan("Asteroid", Vector2.ZERO)


# Bilangan tile lantai yang sudah siap dibina oleh BuildGrid.
func _bilangan_lantai() -> int:
	var grid := get_tree().get_first_node_in_group("BuildGrid")
	if grid == null or not grid.has_method("bilangan_tile"):
		return 0
	return int(grid.bilangan_tile())


func _rekod_lantai() -> void:
	_lantai_awal = _bilangan_lantai()


# Lulus bila lantai bertambah LANTAI_PERLU tile sejak langkah mula, jadi lantai
# yang sudah sedia ada tidak terus meluluskan langkah.
func _semak_lantai() -> bool:
	return _bilangan_lantai() - _lantai_awal >= LANTAI_PERLU


func _tunggu_pemain() -> void:
	# Player di-spawn oleh level_3 selepas JSON selesai dimuatkan, jadi
	# tutorial kena tunggu dia wujud dahulu.
	await get_tree().create_timer(JEDA_MULA).timeout
	var cubaan: int = 20
	while cubaan > 0:
		_pemain = get_tree().get_first_node_in_group("Player") as Node2D
		if is_instance_valid(_pemain):
			return
		cubaan -= 1
		await get_tree().create_timer(0.25).timeout


func _mula_tutorial() -> void:
	_pos_asal = _pemain.global_position
	_akar.visible = true
	_akar.modulate.a = 1.0
	set_process(true)
	print("[Tutorial] Sambung dari langkah %d/%d" % [_langkah_awal + 1, _langkah_semua.size()])
	_tunjuk_langkah(_langkah_awal)


func _tunjuk_langkah(indeks: int) -> void:
	if indeks >= _langkah_semua.size():
		_tutup_tutorial()
		return

	_langkah = indeks
	_masa_langkah = 0.0
	_aktif = true
	_label_teks.text = str(_langkah_semua[indeks].get("teks", ""))
	_letak_butang_sah(indeks)

	# Langkah boleh sediakan nilai awal sendiri (cth. kiraan pintu).
	var sediakan: Callable = _langkah_semua[indeks].get("mula", Callable())
	if sediakan.is_valid():
		sediakan.call()

	_letak_cincin(indeks)
	_segarkan_senarai()
	print("[Tutorial] Langkah %d: %s" % [indeks + 1, str(_langkah_semua[indeks].get("id", ""))])


func _process(delta: float) -> void:
	if not _aktif:
		return

	_masa_langkah += delta

	# Cincin ikut sasaran dalam dunia (pintu/perabot) setiap bingkai, jadi ia
	# kekal di tempat betul walaupun kamera bergerak.
	var sasaran: Callable = _langkah_semua[_langkah].get("sasaran_dunia", Callable())
	if sasaran.is_valid():
		_letak_cincin_dunia(sasaran.call())

	# Cincin pada ikon tenaga HUD (kalau langkah ini ada sasaran HUD).
	_letak_cincin_hud(_langkah_semua[_langkah].get("cincin_hud", Callable()))

	var syarat: Callable = _langkah_semua[_langkah].get("syarat", Callable())
	var lulus: bool = syarat.is_valid() and bool(syarat.call())
	var masa_maks: float = float(_langkah_semua[_langkah].get("masa_maks", MASA_MAKS_LANGKAH))
	if lulus or _masa_langkah >= masa_maks:
		_lulus_langkah()


func _lulus_langkah() -> void:
	if not _aktif:
		return
	_aktif = false
	_langkah += 1
	_simpan_status()
	Sfx.mainkan("klik", -7.0)
	_tunjuk_langkah(_langkah)


func _tutup_tutorial() -> void:
	if _tamat:
		return

	_aktif = false
	_tamat = true
	set_process(false)
	_simpan_status()
	Sfx.mainkan("menu_tutup", -7.0)
	tamat.emit()

	var tween := create_tween()
	tween.tween_property(_akar, "modulate:a", 0.0, 0.35)
	await tween.finished
	queue_free()


# ==========================================================
# UI
# ==========================================================
func _bina_ui() -> void:
	_akar = Control.new()
	_akar.name = "AkarTutorial"
	_akar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_akar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_akar.visible = false
	add_child(_akar)

	# Tiada lapisan gelap: glow hijau pada pintu/perabot mesti kekal jelas
	# kelihatan, jadi hanya kad teks dan cincin yang dilukis.
	_bina_senarai_semak()
	_bina_kad()

	_cincin = CincinTunjuk.new()
	_cincin.visible = false
	_akar.add_child(_cincin)

	_cincin_hud = CincinTunjuk.new()
	_cincin_hud.visible = false
	_akar.add_child(_cincin_hud)


# Kotak gaya gelap berbingkai biru, sama rupa dengan peta dan panel menu.
func _kotak_gaya() -> StyleBoxFlat:
	var gaya := StyleBoxFlat.new()
	gaya.bg_color = Color(0.04, 0.06, 0.10, 0.88)
	gaya.border_color = Color(WARNA_AKSEN, 0.55)
	gaya.set_border_width_all(1)
	gaya.set_corner_radius_all(6)
	gaya.content_margin_left = 7.0
	gaya.content_margin_right = 7.0
	gaya.content_margin_top = 5.0
	gaya.content_margin_bottom = 6.0
	return gaya


func _bina_senarai_semak() -> void:
	_langkah_semua = _senarai_langkah()

	_senarai_semak = PanelContainer.new()
	_senarai_semak.name = "SenaraiSemak"
	# Posisi sebenar ditetapkan oleh _tempat_senarai() selepas saiz panel
	# diketahui, kerana panel berlabuh ke tepi kanan skrin.
	_senarai_semak.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_senarai_semak.add_theme_stylebox_override("panel", _kotak_gaya())
	_akar.add_child(_senarai_semak)

	var susunan := VBoxContainer.new()
	susunan.add_theme_constant_override("separation", 2)
	_senarai_semak.add_child(susunan)

	var baris_tajuk := HBoxContainer.new()
	baris_tajuk.add_theme_constant_override("separation", 6)
	susunan.add_child(baris_tajuk)

	var tajuk := Label.new()
	tajuk.text = "GETTING STARTED"
	tajuk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tajuk.add_theme_font_size_override("font_size", FON_TAJUK)
	tajuk.add_theme_color_override("font_color", WARNA_AKSEN)
	baris_tajuk.add_child(tajuk)

	_butang_langkau = Button.new()
	_butang_langkau.text = "Skip"
	_butang_langkau.flat = true
	_butang_langkau.focus_mode = Control.FOCUS_NONE
	_butang_langkau.add_theme_font_size_override("font_size", FON_TAJUK)
	_butang_langkau.add_theme_color_override("font_color", WARNA_REDUP)
	_butang_langkau.pressed.connect(_tutup_tutorial)
	baris_tajuk.add_child(_butang_langkau)

	_baris.clear()
	for data in _langkah_semua:
		var label := Label.new()
		label.text = "[ ] " + str(data.get("label", ""))
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		# Lebar paksa dikecilkan (dulu 168) supaya kotak tidak menutup banyak
		# skrin kanan. 80 masih memuatkan baris terpanjang dalam satu baris,
		# jadi senarai kekal senang dibaca.
		label.custom_minimum_size = Vector2(80.0, 0.0)
		label.add_theme_font_size_override("font_size", FON_SENARAI)
		label.add_theme_color_override("font_color", WARNA_REDUP)
		susunan.add_child(label)
		_baris.append(label)

	Sfx.pasang_klik(self)
	# Kekalkan panel rapat ke tepi kanan bila saiz skrin berubah (cth. putar skrin).
	if not _akar.resized.is_connected(_tempat_senarai):
		_akar.resized.connect(_tempat_senarai)
	_kemas_senarai()


# PanelContainer ikut saiz kandungan, bukan saiz anchor.
func _kemas_senarai() -> void:
	await get_tree().process_frame
	if is_instance_valid(_senarai_semak):
		_senarai_semak.size = _senarai_semak.get_combined_minimum_size()
		_tempat_senarai()


# Letak senarai semak di kanan skrin, di bawah bar hati & tenaga.
func _tempat_senarai() -> void:
	if not is_instance_valid(_senarai_semak) or not is_instance_valid(_akar):
		return
	_senarai_semak.position = Vector2(
		_akar.size.x - _senarai_semak.size.x - JIDAR_SENARAI,
		Y_SENARAI + SafeArea.inset_atas())


func _bina_kad() -> void:
	_kad = PanelContainer.new()
	_kad.name = "KadTeks"
	_kad.anchor_left = 0.5
	_kad.anchor_right = 0.5
	_kad.anchor_top = 1.0
	_kad.anchor_bottom = 1.0
	_kad.offset_left = 0.0
	_kad.offset_right = 0.0
	_kad.offset_top = -14.0
	_kad.offset_bottom = -14.0
	# Kad membesar ke atas ikut kandungan, jadi langkah yang ada butang
	# pengesahan tidak terpotong di luar skrin.
	_kad.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_kad.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_kad.custom_minimum_size = Vector2(248.0, 0.0)
	_kad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kad.add_theme_stylebox_override("panel", _kotak_gaya())
	_akar.add_child(_kad)

	var susunan := VBoxContainer.new()
	susunan.add_theme_constant_override("separation", 6)
	susunan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kad.add_child(susunan)

	_label_teks = Label.new()
	_label_teks.text = ""
	_label_teks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label_teks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_teks.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label_teks.add_theme_font_size_override("font_size", FON_TEKS)
	_label_teks.add_theme_color_override("font_color", WARNA_TEKS)
	_label_teks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	susunan.add_child(_label_teks)

	_butang_sah = Button.new()
	_butang_sah.name = "ButangSah"
	_butang_sah.text = "Got it"
	_butang_sah.focus_mode = Control.FOCUS_NONE
	_butang_sah.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_butang_sah.add_theme_font_size_override("font_size", FON_SENARAI)
	_butang_sah.add_theme_color_override("font_color", WARNA_AKSEN)
	_butang_sah.visible = false
	_butang_sah.pressed.connect(_semak_butang_sah)
	susunan.add_child(_butang_sah)


# Butang pengesahan hanya muncul pada langkah yang tetapkan kunci "butang".
func _letak_butang_sah(indeks: int) -> void:
	if not is_instance_valid(_butang_sah):
		return
	var teks: String = str(_langkah_semua[indeks].get("butang", ""))
	_butang_sah.text = teks
	_butang_sah.visible = teks != ""


# Pemain tekan "Got it" -> langkah ditutup dan tutorial tamat.
func _semak_butang_sah() -> void:
	if _aktif:
		_lulus_langkah()


func _letak_cincin(indeks: int) -> void:
	var pusat: Vector2 = get_viewport().get_visible_rect().size * Vector2(0.5, 0.52)
	var pautan: Callable = _langkah_semua[indeks].get("cincin", Callable())
	if pautan.is_valid():
		var hasil = pautan.call()
		if hasil is Vector2:
			pusat = hasil

	# Langkah yang menunjuk objek dalam dunia dikemas kini setiap bingkai.
	var sasaran: Callable = _langkah_semua[indeks].get("sasaran_dunia", Callable())
	if sasaran.is_valid():
		_letak_cincin_dunia(sasaran.call())
		return

	_cincin.size = Vector2(72.0, 72.0)
	_cincin.position = pusat - _cincin.size * 0.5
	_cincin.visible = true


# Cincin skrin pada elemen HUD; laluan kosong menyembunyikannya.
func _letak_cincin_hud(pautan: Callable) -> void:
	if not is_instance_valid(_cincin_hud):
		return
	var pusat = pautan.call() if pautan.is_valid() else Vector2.INF
	if not (pusat is Vector2) or pusat == Vector2.INF:
		_cincin_hud.visible = false
		return
	_cincin_hud.size = Vector2(64.0, 64.0)
	_cincin_hud.position = pusat - _cincin_hud.size * 0.5
	_cincin_hud.visible = true


# Tukar posisi dunia ke posisi skrin, dan rapatkan ke tepi skrin bila sasaran
# berada di luar pandangan supaya pemain tahu arah yang perlu dituju.
func _letak_cincin_dunia(pos_dunia) -> void:
	if not (pos_dunia is Vector2) or pos_dunia == Vector2.INF:
		_cincin.visible = false
		return

	var saiz_skrin: Vector2 = get_viewport().get_visible_rect().size
	var skrin: Vector2 = get_viewport().get_canvas_transform() * pos_dunia
	skrin.x = clampf(skrin.x, 28.0, saiz_skrin.x - 28.0)
	skrin.y = clampf(skrin.y, 28.0, saiz_skrin.y - 28.0)
	_cincin.size = Vector2(72.0, 72.0)
	_cincin.position = skrin - _cincin.size * 0.5
	_cincin.visible = true


func _segarkan_senarai() -> void:
	for i in _baris.size():
		var label: Label = _baris[i]
		var nama: String = str(_langkah_semua[i].get("label", ""))
		if i < _langkah:
			label.text = "[x] " + nama
			label.add_theme_color_override("font_color", WARNA_SIAP)
		elif i == _langkah:
			label.text = "> " + nama
			label.add_theme_color_override("font_color", WARNA_AKSEN)
		else:
			label.text = "[ ] " + nama
			label.add_theme_color_override("font_color", WARNA_REDUP)


# ==========================================================
# STATUS TUTORIAL (user://tutorial.json)
# ==========================================================
# Bebas daripada slot simpanan: tutorial lepas sekali sahaja untuk
# pemasangan ini, dan di-reset bila pemain mula permainan baharu.
static func selesai() -> bool:
	return bool(_baca_status().get("selesai", false))


# Indeks langkah yang perlu disambung semula daripada status tersimpan.
# Di-clamp supaya fail lama atau rosak tidak menyebabkan crash.
func _indeks_kemajuan() -> int:
	var data := Tutorial._baca_status()
	var simpan := int(data.get("langkah", 0))
	return clampi(simpan, 0, _langkah_semua.size())


static func _baca_status() -> Dictionary:
	if not FileAccess.file_exists(LALUAN_STATUS):
		return {}
	var fail := FileAccess.open(LALUAN_STATUS, FileAccess.READ)
	if fail == null:
		return {}
	var teks := fail.get_as_text()
	fail.close()
	var data = JSON.parse_string(teks)
	return data if data is Dictionary else {}


# Dipanggil SaveManager semasa "New Game" supaya tutorial bermula semula.
static func reset() -> void:
	if FileAccess.file_exists(LALUAN_STATUS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LALUAN_STATUS))


func _simpan_status() -> void:
	var fail := FileAccess.open(LALUAN_STATUS, FileAccess.WRITE)
	if fail == null:
		return
	fail.store_string(JSON.stringify({"selesai": _tamat, "langkah": _langkah}))
	fail.close()
