class_name BuildGrid
extends Node2D

## Sistem bina grid pangkalan: lantai, dinding dan pintu.
##
## Peraturan penempatan (mengikut keputusan reka bentuk projek):
## 1. Tile mesti berada di atas asteroid atau pulau biome yang menyediakan
##    `boleh_bina_di` (group "Asteroid" / "BiomeKoloniAnt").
## 2. Tile pertama bebas di mana-mana dalam asteroid; tile seterusnya mesti
##    bersambung 4-jiran dengan tile sedia ada. Jadi tiada struktur terapung
##    dan tiada dinding terpencil di angkasa.
## 3. Dinding dan pintu mesti dibina di atas lantai sedia ada di sel yang sama,
##    bukan terus di permukaan asteroid.
##
## Lantai tidak berkolider (pemain terapung/berjalan di atasnya), tetapi
## setiap lantai menjadi zon bina (layer 3) supaya perabot boleh diletak di
## atasnya. Dinding menyekat pemain, pintu terbuka automatik bila pemain
## hampir. Mod Erase membuang tile yang tersalah letak.

const SAIZ_SEL: int = 16
const JENIS_LANTAI: int = 0
const JENIS_DINDING: int = 1
const JENIS_PINTU: int = 2
const JENIS_ERASE: int = 3
const JENIS_REPAIR: int = 4
const NAMA_JENIS: Array[String] = ["Floor", "Wall", "Door", "Erase", "Repair"]

# HP struktur: serangan husk/raider kena beberapa kali barulah tile pecah.
# Dinding dan pintu 3 kali, lantai 1 kali.
const HP_LANTAI: int = 1
const HP_DINDING: int = 3
const HP_PINTU: int = 3

# Layer 2 (nilai 2) = wall, layer 4 (nilai 8) = environment.
# Dinding/pintu mesti berada pada layer "wall" juga supaya semua sistem
# penglihatan dan peluru yang mengimbas layer wall (dron, mob, lendir) betul-
# betul terhalang oleh dinding yang dibina pemain, bukan tembus.
const LAYER_HALANGAN: int = 2 | 8
# Layer 3 (nilai 4) = zon bina. Preview perabot hanya boleh dipasang bila
# ia bertindih dengan zon ini.
const LAYER_ZON_BINA: int = 4
# Layer 1 (nilai 1) = badan perabot siap (Turret, Solar Module, Smelter...).
# Badan perabot diletak pada layer 1 | 2, jadi sel grid yang bertindih dengan
# perabot tidak boleh dijadikan lantai/dinding/pintu. Pemain juga layer 1,
# jadi badan pemain ditapis melalui kumpulan "Player".
const MASK_BADAN_PERABOT: int = 1
const RANCANGAN_PERABOT := preload("res://scene/level_3/build_system/RancanganPerabot.gd")
const JARAK_BUKA_PINTU: float = 22.0

# Pembinaan / nyahbina: tile dirancang (hijau/merah) dahulu, kemudian dibina
# atau dinyahbina apabila pemain cukup dekat. Bahan bina ialah Steel: lantai
# 1 keping, dinding dan pintu 3 keping.
const JARAK_BINA: float = 20.0
# Repair guna jarak sebelum 3beef53 (28 px). Pemain berdiri di sebelah dinding/
# pintu selalunya 21-27 px dari pusat tile; pada 20 px repair tidak bermula.
# Repair hanya dibatalkan melalui butang Cancel biru atau bila sasaran hilang.
const JARAK_REPAIR: float = 28.0
const MASA_BINA: float = 0.9
# Bunyi kerja (tukul/sepana/retak) diulang setiap JARAK_BUNYI_KERJA saat
# selagi kemajuan naik, supaya kedengaran seperti kerja sedang berjalan.
const JARAK_BUNYI_KERJA: float = 0.26
const ID_KELULI: String = "item_0009"
const NAMA_KELULI: String = "Steel"
const IKON_KELULI: String = "res://scene/Item/0009Steel/Image_steel.png"
const LALUAN_KELULI: String = "res://scene/Item/0009Steel/Steel.tscn"
# Kos bina tile dalam keping Steel.
const KOS_LANTAI: int = 1
const KOS_DINDING: int = 3
const KOS_PINTU: int = 3
# Kos baiki: 1 Steel bagi setiap HP yang hilang, bagi semua jenis tile.
const KOS_BAIKI: int = 1

# Aset tile: lantai, dinding dan pintu.
const TEKSTUR_LANTAI: Texture2D = preload("res://scene/level_3/build_system/tile_floor.png")
const TEKSTUR_DINDING: Texture2D = preload("res://scene/level_3/build_system/tile_wall_atlas.png")
# Atlas dinding 4x4 jubin 64px: indeks = bitmask jiran dinding (1=N, 2=E, 4=S, 8=W).
# Sisi yang tiada jiran dinding dilukis dengan rim, jadi lurus, belokan dan
# dinding dua ketebalan semuanya bercantum tanpa garis dalaman.
const SAIZ_JUBIN_DINDING: float = 64.0
# Tebal lapisan luar dinding (rim) dalam piksel dunia. Kolider dinding dipecah
# kepada lapisan dinding dalam dan lapisan dinding luar (rim) mengikut bentuk
# autotile yang sama dengan atlas.
const TEBAL_BINGKAI_DINDING: float = 1.5
const TEKSTUR_PINTU: Texture2D = preload("res://scene/level_3/build_system/tile_door.png")

# Ikon PNG untuk butang HUD bina (menggantikan teks Floor / Wall / Door / Erase).
# Ikon rumah ialah butang utama: menu mengembang bila ditekan.
const IKON_HUD_RUMAH: Texture2D = preload("res://scene/level_3/build_system/icons/icon_build_house.png")
const IKON_HUD_LANTAI: Texture2D = preload("res://scene/level_3/build_system/icons/icon_build_floor.png")
const IKON_HUD_DINDING: Texture2D = preload("res://scene/level_3/build_system/icons/icon_build_wall.png")
const IKON_HUD_PINTU: Texture2D = preload("res://scene/level_3/build_system/icons/icon_build_door.png")
const IKON_HUD_ERASE: Texture2D = preload("res://scene/level_3/build_system/icons/icon_build_erase.png")
const IKON_HUD_REPAIR: Texture2D = preload("res://scene/level_3/build_system/icons/icon_build_repair.png")
# Dua butang batal berwarna: merah = tanda nyahbina, hijau = rancangan binaan.
const IKON_HUD_BATAL_PADAM: Texture2D = preload("res://scene/level_3/build_system/icons/icon_build_batal_padam.png")
const IKON_HUD_BATAL_RANCANG: Texture2D = preload("res://scene/level_3/build_system/icons/icon_build_batal_rancang.png")
const IKON_HUD_BATAL_BAIKI: Texture2D = preload("res://scene/level_3/build_system/icons/icon_build_cancel.png")
const BAR_HP := preload("res://scene/level_3/build_system/BarHpStruktur.gd")

# Dipakai oleh AstroStateMachine supaya tap semasa mod bina tidak
# menggerakkan pemain.
static var mod_aktif: bool = false

var _tile: Dictionary = {}        # Vector2i -> jenis (tile siap dibina)
var _hp_tile: Dictionary = {}     # Vector2i -> HP semasa tile (serangan husk)
var _badan_pintu: Dictionary = {} # Vector2i -> StaticBody2D
var _badan_tile: Dictionary = {}  # Vector2i -> nod kolider/zon tile (body atau zon lantai)
var _pintu_dekat: Dictionary = {} # Vector2i -> bool
var _zon_lantai: Dictionary = {}  # Vector2i -> Area2D (zon bina perabot)
# Sel yang dinding/pintunya berdiri di atas lantai. Bila struktur itu
# dirobohkan atau dimusnahkan, lantai di bawahnya muncul semula.
var _lantai_bawah: Dictionary = {} # Vector2i -> true

# Tile dirancang (belum dibina) dan tanda nyahbina (belum dibuang).
var _rancang: Dictionary = {}     # Vector2i -> jenis
var _bina_kemajuan: Dictionary = {} # Vector2i -> float 0..1 (sedang dibina)
var _data_sebelum_sync: Dictionary = {}
var _padam_tanda: Dictionary = {} # Vector2i -> true (ditanda untuk nyahbina)
var _padam_kemajuan: Dictionary = {} # Vector2i -> float 0..1 (sedang nyahbina)
# Sel rangkaian kuasa yang disorot (biru) dari menu inverter.
var _sel_sorotan_kuasa: Dictionary = {} # Vector2i -> true
# Tile rosak yang dirancang untuk dibaiki (highlight biru) dan kemajuannya.
var _baiki_tanda: Dictionary = {} # Vector2i -> true
var _baiki_kemajuan: Dictionary = {} # Vector2i -> float 0..1 (sedang dibaiki)
# Kira detik bunyi kerja seterusnya; dikongsi kerana hanya satu tile dikerjakan
# pada satu masa.
var _bunyi_kerja_masa: float = 0.0
# Smoothing kemajuan pada klien multiplayer: nilai server terakhir dan masa
# terima, supaya bar/alfa animation licin antara snapshot 0.2 s. Hanya
# digunakan bila _mp_klien() true.
var _bina_kemajuan_terima: Dictionary = {}
var _bina_kemajuan_masa_terima: Dictionary = {}
var _bina_kemajuan_aktif: Dictionary = {}
var _padam_kemajuan_terima: Dictionary = {}
var _padam_kemajuan_masa_terima: Dictionary = {}
var _padam_kemajuan_aktif: Dictionary = {}
var _baiki_kemajuan_terima: Dictionary = {}
var _baiki_kemajuan_masa_terima: Dictionary = {}
var _baiki_kemajuan_aktif: Dictionary = {}
## True semasa muat snapshot reconnect/resume: kemajuan ditetapkan tepat,
## tiada pelicinan atau kesan siap dari nilai lama.
var _paksa_snap_kemajuan: bool = false

# Teks status sementara ("Wall built", "Constructing...") hilang sendiri selepas
# beberapa saat supaya tidak tertinggal di skrin bila menu rumah sudah ditutup
# dan kerja siap semasa pemain berjalan. Teks panduan mod (pilih Floor / Wall /
# Door) pula kekal sampai mod dibatalkan.
const MASA_STATUS_SEMENTARA: float = 1.2

# Bunyi siap (bina/baiki/roboh) dinaikkan sedikit daripada isipadu lalai -7.0
# supaya kedengaran jelas walaupun ada bunyi kerja dan tembakan lain.
const ISIPADU_BUNYI_SIAP: float = -3.0
var _status_masa: float = 0.0

var _mod: int = -1
var _jari: int = -1
var _hantu: Vector2i = Vector2i.ZERO
var _ada_hantu: bool = false

var _butang: Array[Button] = []
var _butang_batal_baiki: Button
var _butang_rumah: Button
var _kumpulan: Control
var _kanvas_hud: CanvasLayer
var _label_status: Label
var _tween_buka: Tween
var _buka: bool = false
var _siap: bool = false
const SAIZ_BUTANG: float = 32.0   # sama dengan butang Inventory / Weapon Attachment
const SAIZ_PILIHAN: float = 34.0
const LANGKAH_BUTANG: float = 38.0
const MASA_BUKA: float = 0.18
# Lapisan HUD untuk iklan terapung "-1" / "+1" Steel dekat pemain.
var _lapis_terapung: CanvasLayer
const WARNA_KELULI_KELUAR: Color = Color(1.0, 0.42, 0.36)
const WARNA_KELULI_MASUK: Color = Color(0.45, 1.0, 0.55)

# Animasi iklan Steel dikira sendiri tiap frame (tanpa Tween) dan Control
# dibina sekali sahaja lalu diguna semula: naik laju tetap, pudar smoothstep
# sampai habis. Tiada Control baru, tiada queue_free, tiada spike layout.
const MASA_IKLAN_KELULI: float = 0.65
const JARAK_IKLAN_KELULI: float = 14.0
const OFFSET_IKLAN_KELULI: float = 22.0
const IKLAN_KELULI_MULA_PUDAR: float = 0.35
const BIL_IKLAN_KELULI: int = 2 # 0 = kos bina (merah), 1 = Steel masuk (hijau)
var _iklan_keluli: Array[HBoxContainer] = []
var _iklan_keluli_label: Array[Label] = []
var _iklan_keluli_masa: Array[float] = []
var _iklan_keluli_goyang: Array[float] = []
var _iklan_keluli_pemain: Node2D = null
var _nod_pemain_cache: Node2D = null
var _ada_iklan_keluli: bool = false

# Sorotan biru pada tile rangkaian kuasa (dipanggil menu inverter).
func set_sorotan_kuasa(sel: Dictionary) -> void:
	_sel_sorotan_kuasa = sel
	queue_redraw()

func _ready() -> void:
	add_to_group("BuildGrid")
	mod_aktif = false
	_bina_hud()
	# Tunggu container siap susun butang sebelum label diletak di sebelahnya.
	await get_tree().process_frame
	_susun_hud()
	_set_buka(false)
	_siap = true

func _exit_tree() -> void:
	mod_aktif = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_UNPAUSED \
			or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT \
			or what == CanvasItem.NOTIFICATION_VISIBILITY_CHANGED:
		_reset_sentuhan()

# ==========================================
# HUD: butang Floor / Wall / Door / X
# ==========================================
func _bina_hud() -> void:
	_lapis_terapung = CanvasLayer.new()
	_lapis_terapung.name = "HudBinaGridTerapung"
	_lapis_terapung.layer = 91
	add_child(_lapis_terapung)

	# Butang rumah duduk dalam VBox yang sama dengan butang Weapon Attachment
	# dan Inventory di kiri atas, jadi jarak dan susunannya sama.
	var bekas := _bekas_butang()
	if bekas != null:
		_kanvas_hud = bekas.get_parent().get_parent() as CanvasLayer
	else:
		# Tanpa UI induk (ujian headless): bina bekas sendiri.
		var kanvas := CanvasLayer.new()
		kanvas.name = "HudBinaGrid"
		kanvas.layer = 90
		add_child(kanvas)
		_kanvas_hud = kanvas
		var margin := MarginContainer.new()
		margin.position = Vector2(6, 128)
		kanvas.add_child(margin)
		bekas = VBoxContainer.new()
		margin.add_child(bekas)

	var tema := _tema_butang()
	_butang_rumah = _buat_butang(IKON_HUD_RUMAH, "Build", _tema_butang(0.0))
	# toggle_mode + toggled = satu sumber kebenaran (elak auto-toggle Godot
	# bercanggah dengan handler pressed manual).
	_butang_rumah.toggle_mode = true
	_butang_rumah.custom_minimum_size = Vector2(SAIZ_BUTANG, SAIZ_BUTANG)
	_butang_rumah.size = Vector2(SAIZ_BUTANG, SAIZ_BUTANG)
	_butang_rumah.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_butang_rumah.toggled.connect(_on_rumah_toggled)
	bekas.add_child(_butang_rumah)

	# Menu mengembang sebagai overlay supaya VBox tidak berubah saiz.
	# 1st di sebelah ikon rumah (kanan), selebihnya menegak ke bawah dari situ.
	_kumpulan = Control.new()
	_kumpulan.name = "PilihanBina"
	_kumpulan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kumpulan.pivot_offset = Vector2.ZERO
	_kumpulan.visible = false
	# HUD inventori menyembunyikan/menunjukkan semua anak terus CanvasLayer.
	# Menu ini mengurus keterlihatannya sendiri ikut _buka; jangan ditimpa.
	_kumpulan.set_meta("hud_urus_visible", true)
	_kanvas_hud.add_child(_kumpulan)

	var ikon_jenis: Array[Texture2D] = [
		IKON_HUD_LANTAI, IKON_HUD_DINDING, IKON_HUD_PINTU, IKON_HUD_ERASE,
		IKON_HUD_REPAIR,
	]
	for i in range(ikon_jenis.size()):
		var butang := _buat_butang(ikon_jenis[i], NAMA_JENIS[i], tema)
		butang.toggle_mode = true
		butang.position = Vector2(LANGKAH_BUTANG, LANGKAH_BUTANG * float(i))
		butang.pressed.connect(_pilih.bind(i))
		_kumpulan.add_child(butang)
		_butang.append(butang)

	# Tiada butang Cancel umum: tekan ikon rumah sekali lagi untuk tutup menu
	# dan keluar dari mod. Dua butang batal berwarna duduk betul-betul di bawah
	# pilihan jenis supaya tanda yang tersalah letak boleh dibuang.
	var batal_padam := _buat_butang(IKON_HUD_BATAL_PADAM, "Cancel red marks (deconstruction)", tema)
	batal_padam.position = Vector2(LANGKAH_BUTANG, LANGKAH_BUTANG * float(ikon_jenis.size()))
	batal_padam.pressed.connect(batal_semua_padam)
	_kumpulan.add_child(batal_padam)

	var batal_rancang := _buat_butang(IKON_HUD_BATAL_RANCANG, "Cancel green plans (build)", tema)
	batal_rancang.position = Vector2(LANGKAH_BUTANG, LANGKAH_BUTANG * float(ikon_jenis.size() + 1))
	batal_rancang.pressed.connect(batal_semua_rancang)
	_kumpulan.add_child(batal_rancang)

	_butang_batal_baiki = _buat_butang(IKON_HUD_BATAL_BAIKI, "Cancel blue plans (repair)", tema)
	_butang_batal_baiki.name = "ButangBatalBaiki"
	_butang_batal_baiki.position = Vector2(LANGKAH_BUTANG, LANGKAH_BUTANG * float(ikon_jenis.size() + 2))
	_butang_batal_baiki.visible = false
	_butang_batal_baiki.pressed.connect(batal_semua_baiki)
	_kumpulan.add_child(_butang_batal_baiki)

	# Label status kekal nampak walaupun menu tertutup (menunjukkan mod aktif).
	# Ia diletak di kanan ikon rumah supaya tidak bertindih dengan menu.
	_label_status = Label.new()
	_label_status.custom_minimum_size = Vector2(150, 54)
	_label_status.size = Vector2(150, 54)
	_label_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label_status.add_theme_font_size_override("font_size", 6)
	_label_status.add_theme_color_override("font_color", Color(0.72, 0.93, 1.0))
	_label_status.top_level = true
	_kanvas_hud.add_child(_label_status)

	_bina_iklan_keluli()
	_susun_hud()
	_set_buka(false)

func _bekas_butang() -> Control:
	# VBox kiri atas yang menempatkan BuildSystem, Inventory dan Weapon Attachment.
	var ibu := get_parent()
	if ibu == null:
		return null
	return ibu.get_node_or_null("CanvasLayer/MarginContainer/VBoxContainer") as Control

func _buat_butang(ikon: Texture2D, tooltip: String, tema: Theme) -> Button:
	var butang := Button.new()
	butang.text = ""
	butang.icon = ikon
	butang.expand_icon = true
	butang.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	butang.tooltip_text = tooltip
	butang.focus_mode = Control.FOCUS_NONE
	butang.custom_minimum_size = Vector2(SAIZ_PILIHAN, SAIZ_PILIHAN)
	butang.size = Vector2(SAIZ_PILIHAN, SAIZ_PILIHAN)
	butang.theme = tema
	return butang

# Letak menu dan label berdasarkan kedudukan sebenar butang rumah dalam VBox.
func _susun_hud() -> void:
	if _butang_rumah == null:
		return
	var asas: Vector2 = _butang_rumah.global_position
	if _kumpulan != null:
		_kumpulan.global_position = asas
	if _label_status != null:
		_label_status.global_position = asas + Vector2(LANGKAH_BUTANG + SAIZ_BUTANG + 6.0, 2.0)

# Buka / tutup menu. Menutup akan membatalkan mod bina (tutup mod home).
func _tukar_buka() -> void:
	if not _siap:
		return
	if _buka:
		_batal()
	elif _dalam_kapal_bina():
		return
	else:
		# Hanya satu sistem bina boleh aktif: preview perabot yang masih
		# mengikut kursor mesti dibatalkan sebelum menu tile dibuka, kalau
		# tidak tap dunia meletak plan perabot dan plan tile serentak.
		_batal_preview_perabot()
		_set_buka(true)

## Handler tunggal untuk toggle butang Home. Abaikan isyarat yang terhasil
## daripada set_pressed_no_signal() (state sudah sepadan).
func _on_rumah_toggled(ditekan: bool) -> void:
	if not _siap:
		# Paksa balik ke state asal jika ada isyarat awal.
		_kemas_butang_rumah()
		return
	if not ditekan:
		_batal()
		return
	if _buka:
		_kemas_butang_rumah()
		return
	if _dalam_kapal_bina():
		_batal()
		return
	_batal_preview_perabot()
	_set_buka(true)

## Butang Home ialah paparan state sebenar (_buka / _mod), bukan sumber
## kebenaran. Setiap kali state berubah, butang diselaraskan semula.
func _kemas_butang_rumah() -> void:
	if is_instance_valid(_butang_rumah):
		_butang_rumah.set_pressed_no_signal(_buka or _mod >= 0)

## Reset input sentuhan yang mungkin tertinggal (jari hantu) selepas fokus
## hilang, menu ditutup atau pemain mati/respawn.
func _reset_sentuhan() -> void:
	_jari = -1
	_ada_hantu = false

# Batalkan preview perabot (BuildManager) yang masih aktif. BuildManager
# dipanggil melalui /root supaya ujian headless tanpa autoload tidak gagal.
func _batal_preview_perabot() -> void:
	var bm := get_node_or_null("/root/BuildManager")
	if bm != null and bm.mod_pembinaan and bm.has_method("batal_pembinaan"):
		bm.batal_pembinaan()

# Dipanggil BuildManager bila pemain memilih perabot: tutup mod bina tile
# supaya tidak ada dua sistem bina berjalan pada masa yang sama.
func tutup_mod() -> void:
	_batal()

func _set_buka(buka: bool) -> void:
	_buka = buka
	_kemas_butang_rumah()
	if _kumpulan == null:
		return
	_susun_hud()
	if _tween_buka != null and _tween_buka.is_valid():
		_tween_buka.kill()
	if buka:
		_tutup_menu_lain()
		if not _kumpulan.visible:
			_kumpulan.scale.x = 0.0
			_kumpulan.modulate.a = 0.0
		_kumpulan.visible = true
		_tween_buka = create_tween().set_parallel(true)
		_tween_buka.tween_property(_kumpulan, "scale:x", 1.0, MASA_BUKA).set_trans(Tween.TRANS_CUBIC)
		_tween_buka.tween_property(_kumpulan, "modulate:a", 1.0, MASA_BUKA)
	elif _kumpulan.visible:
		# Animasi tutup sama seperti buka, cuma terbalik, kemudian sembunyi.
		_tween_buka = create_tween().set_parallel(true)
		_tween_buka.tween_property(_kumpulan, "scale:x", 0.0, MASA_BUKA).set_trans(Tween.TRANS_CUBIC)
		_tween_buka.tween_property(_kumpulan, "modulate:a", 0.0, MASA_BUKA)
		_tween_buka.chain().tween_callback(_sembunyi_menu)

# Tutup menu HUD jiran (bina / dron) supaya tidak bertindih dengan menu ini.
func _tutup_menu_lain() -> void:
	if _butang_rumah == null:
		return
	var bekas := _butang_rumah.get_parent()
	if bekas == null:
		return
	for nod in bekas.get_children():
		if nod == _butang_rumah:
			continue
		if nod.has_method("tutup_menu_cepat"):
			nod.call("tutup_menu_cepat")
		elif nod.has_method("tutup_menu"):
			nod.call("tutup_menu")

func _sembunyi_menu() -> void:
	if _kumpulan == null or _buka:
		return
	_kumpulan.visible = false
	_kumpulan.scale.x = 0.0
	_kumpulan.modulate.a = 0.0

func _tema_butang(margin: float = 4.0) -> Theme:
	# Latar butang dibuang supaya hanya ikon PNG yang nampak. Margin kecil
	# mengekalkan ruang nafas yang sama antara ikon.
	var tema := Theme.new()
	var kosong := StyleBoxEmpty.new()
	kosong.set_content_margin_all(margin)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(1, 1, 1, 0.08)
	hover.set_corner_radius_all(4)
	hover.set_content_margin_all(margin)
	var pressed := StyleBoxFlat.new()
	pressed.bg_color = Color(0.4, 0.85, 1.0, 0.18)
	pressed.set_corner_radius_all(4)
	pressed.set_content_margin_all(margin)
	tema.set_stylebox("normal", "Button", kosong)
	tema.set_stylebox("hover", "Button", hover)
	tema.set_stylebox("pressed", "Button", pressed)
	tema.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	tema.set_stylebox("disabled", "Button", kosong)
	tema.set_color("font_color", "Button", Color(0.85, 0.97, 1, 1))
	tema.set_color("font_pressed_color", "Button", Color(0.05, 0.12, 0.16, 1))
	tema.set_color("icon_normal_color", "Button", Color(0.92, 0.98, 1, 1))
	tema.set_color("icon_hover_color", "Button", Color(1, 1, 1, 1))
	tema.set_color("icon_pressed_color", "Button", Color(0.75, 0.95, 1, 1))
	return tema

# ==========================================
# MOD BINA
# ==========================================
func _mp_klien() -> bool:
	if not has_node("/root/NetworkManager"):
		return false
	var nm = get_node("/root/NetworkManager")
	return bool(nm.get("aktif")) and bool(nm.get("is_ready")) and not bool(nm.get("mod_server"))

## Pemain dalam kapal tidak boleh akses plan/bina grid, dalam SP dan MP.
## Server (mod_server) tidak guna semakan pemain tempatan kerana ia memproses
## permintaan klien lain; server menapis klien dalam kapal di server_grid.
func _dalam_kapal_bina() -> bool:
	if _mod_server():
		return false
	return KetukanDunia.pemain_dalam_kapal(self)

func _hantar_bina(g: Vector2i) -> void:
	if not has_node("/root/NetworkManager"):
		return
	get_node("/root/NetworkManager").send({
		"type": "build_tap",
		"x": g.x,
		"y": g.y,
		"jenis": _mod,
	})

func _pilih(jenis: int) -> void:
	if _dalam_kapal_bina():
		return
	if _mod == jenis:
		_batal()
		return
	# Perabot dan tile tidak boleh dibina serentak.
	_batal_preview_perabot()
	_mod = jenis
	mod_aktif = true
	_ada_hantu = false
	_kemas_butang_batal_baiki()
	for i in range(_butang.size()):
		_butang[i].set_pressed_no_signal(i == jenis)
	if jenis == JENIS_ERASE:
		_status("Erase: tap a built tile to mark it. Go near to deconstruct and get the Steel back", true)
	elif jenis == JENIS_REPAIR:
		_status("Repair: tap a damaged tile to plan (1 Steel per missing HP). Go near to repair", true)
	elif jenis == JENIS_DINDING or jenis == JENIS_PINTU:
		_status("%s: tap a built floor to plan (%d Steel). Go near to build" % [NAMA_JENIS[jenis], kos_tile(jenis)], true)
	else:
		_status("%s: tap to plan (%d Steel). Go near to build" % [NAMA_JENIS[jenis], kos_tile(jenis)], true)

func _status(teks: String, kekal: bool = false) -> void:
	if _label_status == null:
		return
	_label_status.text = teks
	_status_masa = 0.0 if kekal or teks.is_empty() else MASA_STATUS_SEMENTARA

func _batal() -> void:
	_mod = -1
	mod_aktif = false
	_reset_sentuhan()
	_kemas_butang_batal_baiki()
	for butang in _butang:
		butang.set_pressed_no_signal(false)
	_status("")
	_set_buka(false)
	queue_redraw()

## Butang Cancel biru hanya muncul semasa mod Repair aktif.
func _kemas_butang_batal_baiki() -> void:
	if is_instance_valid(_butang_batal_baiki):
		_butang_batal_baiki.visible = _mod == JENIS_REPAIR

# ==========================================
# INPUT: tap = letak, heret = gerak hantu
# ==========================================
# Tap pada butang atas lain dalam VBox (di atas rumah) menutup mod home.
func _input(event: InputEvent) -> void:
	if not _buka or _dalam_kapal_bina():
		return
	var pos := Vector2.ZERO
	if event is InputEventScreenTouch and event.pressed:
		pos = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
	else:
		return
	if _tekan_dalam_hud(pos):
		return
	# Jika tap di dalam VBox (butang BuildSystem/Inventory/Weapon di atas), tutup mod home.
	var bekas := _bekas_butang()
	if bekas != null and bekas.get_global_rect().has_point(pos):
		get_viewport().set_input_as_handled()
		_batal()
		return
	# Tap di tempat lain (dunia) — biar untuk letak tile, jangan tutup menu/mod.

func _tekan_dalam_hud(pos: Vector2) -> bool:
	if _butang_rumah != null and _butang_rumah.get_global_rect().has_point(pos):
		return true
	if _kumpulan == null or not _kumpulan.visible:
		return false
	for anak in _kumpulan.get_children():
		if anak is Control and anak.visible and (anak as Control).get_global_rect().has_point(pos):
			return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if _mod < 0 or _dalam_kapal_bina():
		return
	# Telefon menghasilkan klik tetikus tiruan selepas sentuhan sebenar.
	# Abaikan klik tiruan supaya satu ketukan hanya buat satu tindakan.
	if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			if _jari != -1:
				return
			_jari = event.index
			_letak_dari_skrin(event.position)
		elif event.index == _jari:
			_jari = -1
		get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenDrag:
		_gerak_hantu(event.position)
		if _mod == JENIS_ERASE:
			padam(_hantu)
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_letak_dari_skrin(event.position)
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion:
		_gerak_hantu(event.position)
		if _mod == JENIS_ERASE and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			padam(_hantu)

func _gerak_hantu(pos_skrin: Vector2) -> void:
	_hantu = _sel_dari_dunia(_skrin_ke_dunia(pos_skrin))
	_ada_hantu = true
	queue_redraw()

func _letak_dari_skrin(pos_skrin: Vector2) -> void:
	_hantu = _sel_dari_dunia(_skrin_ke_dunia(pos_skrin))
	_ada_hantu = true
	letak(_hantu)

# ==========================================
# PENEMPATAN TILE
# ==========================================
# Boleh dipanggil terus (ujian) tanpa input skrin.
func letak(g: Vector2i) -> bool:
	if _mod < 0 or _dalam_kapal_bina():
		return false
	if _mp_klien():
		_hantar_bina(g)
		return true
	if _mod == JENIS_ERASE:
		return padam(g)
	if _mod == JENIS_REPAIR:
		return tanda_baiki(g)
	if not boleh_bina(g):
		if ada_perabot_di_sel(g):
			_status("Can't build here: furniture is in the way")
		elif _mod == JENIS_DINDING or _mod == JENIS_PINTU:
			_status("Can't build here: %s must stand on a built floor" % NAMA_JENIS[_mod])
		else:
			_status("Can't build here: must be on the asteroid and touch your base")
		_bunyi("rancang_gagal", to_global(_tengah_sel(g)))
		return false

	var jenis := _mod
	_rancang[g] = jenis
	_bina_kemajuan.erase(g)
	_status("%s planned (%d Steel)" % [NAMA_JENIS[jenis], kos_tile(jenis)])
	_bunyi("rancang_ok", to_global(_tengah_sel(g)))
	queue_redraw()
	return true

# Buang tile (dan kolidernya) dari grid. Boleh dipanggil terus untuk ujian.
func padam(g: Vector2i) -> bool:
	if _dalam_kapal_bina():
		return false
	if _mp_klien():
		get_node("/root/NetworkManager").send({"type": "build_tap", "x": g.x, "y": g.y, "jenis": JENIS_ERASE})
		return true
	# Batal rancangan: jika pembinaan sudah bermula, pulangkan bahan.
	if _rancang.has(g):
		var sedang_bina := _bina_kemajuan.has(g)
		var kos_rancang: int = kos_tile(int(_rancang[g]))
		_rancang.erase(g)
		_bina_kemajuan.erase(g)
		if sedang_bina:
			_pulangkan_keluli(kos_rancang)
			_status("Plan cancelled (+%d Steel)" % kos_rancang)
		else:
			_status("Plan cancelled")
		_bunyi("rancang_ok", to_global(_tengah_sel(g)))
		queue_redraw()
		return true
	# Tanda tile siap untuk nyahbina.
	if _tile.has(g):
		if _padam_tanda.has(g):
			_status("Already marked for deconstruction")
			_bunyi("rancang_gagal", to_global(_tengah_sel(g)))
			return false
		# Tanda nyahbina membatalkan rancangan baiki pada tile yang sama.
		_baiki_tanda.erase(g)
		_baiki_kemajuan.erase(g)
		_padam_tanda[g] = true
		_padam_kemajuan.erase(g)
		_status("Marked for deconstruction. Go near to deconstruct (materials back only if intact)")
		_bunyi("rancang_ok", to_global(_tengah_sel(g)))
		queue_redraw()
		return true
	_status("Nothing to erase here")
	_bunyi("rancang_gagal", to_global(_tengah_sel(g)))
	return false

# ==========================================
# BAIKI TILE (dinding / pintu / lantai)
# ==========================================
# Kos baiki = 1 Steel bagi setiap HP yang hilang. Tile penuh tak perlu dibaiki,
# dan lantai (HP maks 1) terus pecah bila kena serangan jadi ia jarang rosak.
func kos_repair_tile(g: Vector2i) -> int:
	if not _tile.has(g):
		return 0
	return (hp_maks_tile(int(_tile[g])) - hp_tile(g)) * KOS_BAIKI

func boleh_baiki(g: Vector2i) -> bool:
	return _tile.has(g) and hp_tile(g) < hp_maks_tile(int(_tile[g]))

# Rancang baiki (highlight biru), sama seperti rancangan bina dan tanda
# nyahbina: tiada apa-apa berlaku sehingga pemain cukup dekat. Tap berulang
# tidak membatalkan plan; guna butang Cancel biru atau biar sasaran hilang.
func tanda_baiki(g: Vector2i) -> bool:
	if _dalam_kapal_bina():
		return false
	if _mp_klien():
		get_node("/root/NetworkManager").send({"type": "build_tap", "x": g.x, "y": g.y, "jenis": JENIS_REPAIR})
		return true
	if not boleh_baiki(g):
		if _tile.has(g):
			_status(NAMA_JENIS[int(_tile[g])] + " is already intact")
		else:
			_status("Nothing to repair here")
		_bunyi("rancang_gagal", to_global(_tengah_sel(g)))
		return false
	if _baiki_kemajuan.has(g):
		_status("Already repairing " + NAMA_JENIS[int(_tile[g])])
		_bunyi("rancang_gagal", to_global(_tengah_sel(g)))
		return false
	if _baiki_tanda.has(g):
		# Tap berulang pada plan yang sama tidak membatalkan repair.
		# Repair hanya dibatalkan melalui butang Cancel biru atau bila
		# sasaran hilang/tidak lagi boleh dibaiki.
		_status("Already marked for repair")
		return false
	_baiki_tanda[g] = true
	_status("%s marked for repair (%d Steel). Go near to repair" % [
		NAMA_JENIS[int(_tile[g])], kos_repair_tile(g)])
	_bunyi("rancang_ok", to_global(_tengah_sel(g)))
	queue_redraw()
	return true

# Baiki satu tile rosak: tolak Steel, pulihkan HP penuh dan buang bar HP lama.
func baiki_tile(g: Vector2i) -> bool:
	if not _tile.has(g):
		_status("Nothing to repair here")
		return false
	var jenis := int(_tile[g])
	var maks: int = hp_maks_tile(jenis)
	if hp_tile(g) >= maks:
		_status(NAMA_JENIS[jenis] + " is already intact")
		return false
	var kos: int = (maks - hp_tile(g)) * KOS_BAIKI
	var pos_tile := to_global(_tengah_sel(g))
	if not _ada_keluli(kos, pos_tile) or not _tolak_keluli(kos, pos_tile):
		_status("Need %d %s to repair %s" % [kos, NAMA_KELULI, NAMA_JENIS[jenis]])
		return false
	_hp_tile[g] = maks
	var nod_tile := _nod_tile(g)
	if nod_tile != null:
		BAR_HP.buang(nod_tile)
	_apung_keluli(-kos)
	_status("%s repaired (%d Steel)" % [NAMA_JENIS[jenis], kos])
	_bunyi("baiki_siap", to_global(_tengah_sel(g)), ISIPADU_BUNYI_SIAP)
	queue_redraw()
	return true

# ==========================================
# BATAL TANDA MERAH / HIJAU
# ==========================================
# Batalkan semua tanda nyahbina (highlight merah). Tiada bahan terlibat kerana
# nyahbina belum menolak apa-apa bahan.
func batal_semua_padam() -> bool:
	if _dalam_kapal_bina():
		return false
	if _mp_klien():
		get_node("/root/NetworkManager").send({"type": "build_cancel_padam"})
		return true
	var bil: int = _padam_tanda.size()
	if bil == 0:
		_status("No deconstruction marks to cancel")
		return false
	_padam_tanda.clear()
	_padam_kemajuan.clear()
	_status("Cancelled %d deconstruction mark(s)" % bil)
	queue_redraw()
	return true

# Batalkan semua rancangan binaan (highlight hijau). Rancangan yang sudah mula
# dibina memulangkan Steel ikut jenis tile kerana bahan sudah ditolak.
func batal_semua_rancang() -> bool:
	if _dalam_kapal_bina():
		return false
	if _mp_klien():
		get_node("/root/NetworkManager").send({"type": "build_cancel_rancang"})
		return true
	var bil: int = _rancang.size()
	if bil == 0:
		_status("No build plans to cancel")
		return false
	var pulang: int = 0
	for g in _bina_kemajuan:
		if _rancang.has(g):
			pulang += kos_tile(int(_rancang[g]))
	_rancang.clear()
	_bina_kemajuan.clear()
	_pulangkan_keluli(pulang)
	if pulang > 0:
		_apung_keluli(pulang)
		_status("Cancelled %d plan(s) (+%d Steel)" % [bil, pulang])
	else:
		_status("Cancelled %d plan(s)" % bil)
	queue_redraw()
	return true

# Butang Cancel biru: batalkan semua rancangan baiki, pulangkan Steel kerja yang
# sudah bermula, lepas kunci sasaran dan tutup mod Home dengan bersih.
func batal_semua_baiki() -> bool:
	if _dalam_kapal_bina():
		return false
	var bil: int = _baiki_tanda.size()
	var ada_kerja: bool = bil > 0 or not _baiki_kemajuan.is_empty() or _mod == JENIS_REPAIR
	if _mp_klien():
		get_node("/root/NetworkManager").send({"type": "build_cancel_baiki"})
		_baiki_tanda.clear()
		_baiki_kemajuan.clear()
		_baiki_kemajuan_terima.clear()
		_baiki_kemajuan_masa_terima.clear()
		_baiki_kemajuan_aktif.clear()
		_batal()
		queue_redraw()
		return ada_kerja
	var pulang: int = 0
	for g in _baiki_kemajuan:
		if _baiki_tanda.has(g):
			pulang += kos_repair_tile(g)
	_baiki_tanda.clear()
	_baiki_kemajuan.clear()
	_baiki_kemajuan_terima.clear()
	_baiki_kemajuan_masa_terima.clear()
	_baiki_kemajuan_aktif.clear()
	if pulang > 0:
		_pulangkan_keluli(pulang)
		_apung_keluli(pulang)
	_batal()
	if bil > 0:
		_status("Cancelled %d repair plan(s)" % bil)
	queue_redraw()
	return ada_kerja

# Buang semua tile: dipakai sebelum memuat semula grid dari fail simpanan.
func kosongkan() -> void:
	for g in _tile.keys().duplicate():
		_buang_tile(g, false)
	_tile.clear()
	_lantai_bawah.clear()
	_rancang.clear()
	_bina_kemajuan.clear()
	_padam_tanda.clear()
	_padam_kemajuan.clear()
	_baiki_tanda.clear()
	_baiki_kemajuan.clear()
	_bina_kemajuan_terima.clear()
	_bina_kemajuan_masa_terima.clear()
	_bina_kemajuan_aktif.clear()
	_padam_kemajuan_terima.clear()
	_padam_kemajuan_masa_terima.clear()
	_padam_kemajuan_aktif.clear()
	_baiki_kemajuan_terima.clear()
	_baiki_kemajuan_masa_terima.clear()
	_baiki_kemajuan_aktif.clear()
	PowerGrid.tanda_kotor_semua("grid_kosongkan")
	queue_redraw()

# Buang satu tile siap sahaja (tanpa sentuh teks status). `pulih_lantai = false`
# dipakai semasa mengosongkan grid (muat semula simpanan) supaya tiada zon
# lantai baharu dicipta untuk grid yang akan dibina semula.
func _buang_tile(g: Vector2i, pulih_lantai: bool = true) -> void:
	_tile.erase(g)
	_hp_tile.erase(g)
	_padam_tanda.erase(g)
	_padam_kemajuan.erase(g)
	_baiki_tanda.erase(g)
	_baiki_kemajuan.erase(g)
	var nod_tile: Node2D = _badan_tile.get(g, null) as Node2D
	_badan_tile.erase(g)
	if nod_tile != null and is_instance_valid(nod_tile):
		# Bar HP hilang serta-merta bersama struktur yang dirobohkan.
		BAR_HP.buang(nod_tile)
		nod_tile.queue_free()
	var badan: StaticBody2D = _badan_pintu.get(g, null)
	if badan != null and is_instance_valid(badan) and badan != nod_tile:
		badan.queue_free()
	_badan_pintu.erase(g)
	_pintu_dekat.erase(g)
	var zon: Area2D = _zon_lantai.get(g, null)
	if zon != null and is_instance_valid(zon) and zon != nod_tile:
		zon.queue_free()
	_zon_lantai.erase(g)
	# Dinding/pintu yang berdiri di atas lantai: lantai itu muncul balik
	# selepas struktur di atasnya dirobohkan atau dimusnahkan.
	if pulih_lantai and _lantai_bawah.has(g):
		_lantai_bawah.erase(g)
		_tile[g] = JENIS_LANTAI
		_hp_tile[g] = HP_LANTAI
		_bina_zon_lantai(g)
	# Bentuk kolider jiran bergantung pada sambungan dinding/pintu, jadi
	# jiran perlu dibina semula selepas tile ini hilang atau bertukar jenis.
	_kemas_kini_kolider_jiran(g)
# ==========================================
# SIMPAN / MUAT TILE
# ==========================================
# Semua tile siap dan rancangan disimpan sebagai senarai koordinat grid.
func dapatkan_data_save() -> Dictionary:
	var senarai: Array = []
	for g in _tile:
		var entri_tile: Dictionary = {"x": g.x, "y": g.y, "jenis": int(_tile[g]), "hp": hp_tile(g)}
		# Lantai di bawah dinding/pintu diingati supaya ia muncul balik selepas
		# struktur itu dirobohkan walaupun selepas muat semula simpanan.
		if _lantai_bawah.has(g):
			entri_tile["lantai"] = true
		senarai.append(entri_tile)
	var senarai_rancang: Array = []
	for g in _rancang:
		var entri: Dictionary = {"x": g.x, "y": g.y, "jenis": int(_rancang[g])}
		if _bina_kemajuan.has(g):
			entri["kemajuan"] = float(_bina_kemajuan[g])
		senarai_rancang.append(entri)
	var senarai_padam: Array = []
	for g in _padam_tanda:
		var entri_padam: Dictionary = {"x": g.x, "y": g.y}
		if _padam_kemajuan.has(g):
			entri_padam["kemajuan"] = float(_padam_kemajuan[g])
		senarai_padam.append(entri_padam)
	var senarai_baiki: Array = []
	for g in _baiki_tanda:
		var entri_baiki: Dictionary = {"x": g.x, "y": g.y}
		if _baiki_kemajuan.has(g):
			entri_baiki["kemajuan"] = float(_baiki_kemajuan[g])
		senarai_baiki.append(entri_baiki)
	return {
		"tiles": senarai, "rancang": senarai_rancang,
		"padam_tanda": senarai_padam, "baiki_tanda": senarai_baiki,
	}

# Buang penjejakan pelicinan kemajuan klien (dipanggil bila reconnect/resume).
func reset_kemajuan_klien() -> void:
	_bina_kemajuan_terima.clear()
	_bina_kemajuan_masa_terima.clear()
	_bina_kemajuan_aktif.clear()
	_padam_kemajuan_terima.clear()
	_padam_kemajuan_masa_terima.clear()
	_padam_kemajuan_aktif.clear()
	_baiki_kemajuan_terima.clear()
	_baiki_kemajuan_masa_terima.clear()
	_baiki_kemajuan_aktif.clear()
	queue_redraw()

# Bina semula tile dari fail simpanan. Grid dikosongkan dahulu supaya tiada
# tile berganda kalau fungsi ini dipanggil dua kali. snap = true bila
# reconnect/snapshot: terus pakai nilai terkini tanpa pelicinan/kesan lama.
func muat_data_save(data: Dictionary, snap: bool = false) -> void:
	if snap:
		_paksa_snap_kemajuan = true
		_data_sebelum_sync = {}
		reset_kemajuan_klien()
	else:
		# Simpan snapshot sebelum sync supaya klien boleh mainkan kesan (bunyi/
		# iklan Steel) apabila binaan/nyahbina/baiki siap di server.
		_data_sebelum_sync = dapatkan_data_save()

	# Parse tile baharu tanpa kosongkan keseluruhan grid (elak flicker).
	var tile_baru: Dictionary = {}
	for item in data.get("tiles", []):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var jenis := int(item.get("jenis", JENIS_LANTAI))
		if jenis < JENIS_LANTAI or jenis > JENIS_PINTU:
			continue
		var g := Vector2i(int(item.get("x", 0)), int(item.get("y", 0)))
		tile_baru[g] = {
			"jenis": jenis,
			"hp": clampi(int(item.get("hp", hp_maks_tile(jenis))), 1, hp_maks_tile(jenis)),
			"lantai": bool(item.get("lantai", false)) and jenis != JENIS_LANTAI,
		}

	# Buang tile yang hilang atau berubah.
	for g in _tile.keys().duplicate():
		if not tile_baru.has(g):
			_buang_tile(g, false)
			continue
		var info: Dictionary = tile_baru[g]
		var jenis_lama := int(_tile[g])
		var hp_lama := int(_hp_tile.get(g, hp_maks_tile(jenis_lama)))
		var lantai_lama := _lantai_bawah.has(g)
		if jenis_lama != int(info["jenis"]) or hp_lama != int(info["hp"]) or lantai_lama != bool(info["lantai"]):
			_buang_tile(g, false)

	# Tambah tile baharu.
	for g in tile_baru:
		if _tile.has(g):
			continue
		var info: Dictionary = tile_baru[g]
		var jenis := int(info["jenis"])
		_tile[g] = jenis
		_hp_tile[g] = int(info["hp"])
		if bool(info["lantai"]):
			_lantai_bawah[g] = true
		_bina_kolider(g, jenis)

	# Tanda nyahbina.
	var padam_baru: Dictionary = {}
	for item in data.get("padam_tanda", []):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var g := Vector2i(int(item.get("x", 0)), int(item.get("y", 0)))
		padam_baru[g] = item
	for g in _padam_tanda.keys().duplicate():
		if not padam_baru.has(g):
			_padam_tanda.erase(g)
			_padam_kemajuan.erase(g)
			_padam_kemajuan_terima.erase(g)
			_padam_kemajuan_masa_terima.erase(g)
			_padam_kemajuan_aktif.erase(g)
	for g in padam_baru:
		if not _tile.has(g):
			continue
		var item: Dictionary = padam_baru[g]
		_padam_tanda[g] = true
		if item.has("kemajuan"):
			var _prog_p := clampf(float(item.get("kemajuan", 0.0)), 0.0, 0.99)
			_padam_kemajuan[g] = _prog_p
			var _prog_p_lama := float(_padam_kemajuan_terima.get(g, -1.0))
			_padam_kemajuan_terima[g] = _prog_p
			_padam_kemajuan_masa_terima[g] = Time.get_ticks_msec() / 1000.0
			_padam_kemajuan_aktif[g] = (not _paksa_snap_kemajuan) and ((_prog_p_lama < 0.0) or (_prog_p > _prog_p_lama + 0.001))
		else:
			_padam_kemajuan.erase(g)
			_padam_kemajuan_terima.erase(g)
			_padam_kemajuan_masa_terima.erase(g)
			_padam_kemajuan_aktif.erase(g)

	# Tanda baiki.
	var baiki_baru: Dictionary = {}
	for item in data.get("baiki_tanda", []):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var g := Vector2i(int(item.get("x", 0)), int(item.get("y", 0)))
		baiki_baru[g] = item
	for g in _baiki_tanda.keys().duplicate():
		if not baiki_baru.has(g):
			_baiki_tanda.erase(g)
			_baiki_kemajuan.erase(g)
			_baiki_kemajuan_terima.erase(g)
			_baiki_kemajuan_masa_terima.erase(g)
			_baiki_kemajuan_aktif.erase(g)
	for g in baiki_baru:
		if not boleh_baiki(g):
			continue
		var item: Dictionary = baiki_baru[g]
		_baiki_tanda[g] = true
		if item.has("kemajuan"):
			var _prog_b := clampf(float(item.get("kemajuan", 0.0)), 0.0, 0.99)
			_baiki_kemajuan[g] = _prog_b
			var _prog_b_lama := float(_baiki_kemajuan_terima.get(g, -1.0))
			_baiki_kemajuan_terima[g] = _prog_b
			_baiki_kemajuan_masa_terima[g] = Time.get_ticks_msec() / 1000.0
			_baiki_kemajuan_aktif[g] = (not _paksa_snap_kemajuan) and ((_prog_b_lama < 0.0) or (_prog_b > _prog_b_lama + 0.001))
		else:
			_baiki_kemajuan.erase(g)
			_baiki_kemajuan_terima.erase(g)
			_baiki_kemajuan_masa_terima.erase(g)
			_baiki_kemajuan_aktif.erase(g)

	# Rancangan (boleh bertindih dengan lantai).
	var rancang_baru: Dictionary = {}
	for item in data.get("rancang", []):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var jenis := int(item.get("jenis", JENIS_LANTAI))
		if jenis < JENIS_LANTAI or jenis > JENIS_PINTU:
			continue
		var g := Vector2i(int(item.get("x", 0)), int(item.get("y", 0)))
		rancang_baru[g] = {"jenis": jenis, "item": item}
	for g in _rancang.keys().duplicate():
		if not rancang_baru.has(g):
			_rancang.erase(g)
			_bina_kemajuan.erase(g)
			_bina_kemajuan_terima.erase(g)
			_bina_kemajuan_masa_terima.erase(g)
			_bina_kemajuan_aktif.erase(g)
	for g in rancang_baru:
		var info: Dictionary = rancang_baru[g]
		var jenis := int(info["jenis"])
		var item: Dictionary = info["item"]
		var boleh := false
		if not _tile.has(g):
			boleh = true
		elif int(_tile.get(g, -1)) == JENIS_LANTAI and (jenis == JENIS_DINDING or jenis == JENIS_PINTU):
			boleh = true
		if not boleh:
			if _rancang.has(g):
				_rancang.erase(g)
				_bina_kemajuan.erase(g)
			continue
		_rancang[g] = jenis
		if item.has("kemajuan"):
			var _prog_r := clampf(float(item.get("kemajuan", 0.0)), 0.0, 0.99)
			_bina_kemajuan[g] = _prog_r
			var _prog_r_lama := float(_bina_kemajuan_terima.get(g, -1.0))
			_bina_kemajuan_terima[g] = _prog_r
			_bina_kemajuan_masa_terima[g] = Time.get_ticks_msec() / 1000.0
			_bina_kemajuan_aktif[g] = (not _paksa_snap_kemajuan) and ((_prog_r_lama < 0.0) or (_prog_r > _prog_r_lama + 0.001))
		else:
			_bina_kemajuan.erase(g)
			_bina_kemajuan_terima.erase(g)
			_bina_kemajuan_masa_terima.erase(g)
			_bina_kemajuan_aktif.erase(g)

	PowerGrid.tanda_kotor_semua("grid_muat")
	queue_redraw()
	_papar_bar_hp_rosak()
	if not _paksa_snap_kemajuan:
		_kesan_sync_selesai(data)
	_paksa_snap_kemajuan = false

# Struktur yang masih cedera (HP < maks) tunjuk bar HP semula selepas load,
# supaya player tahu mana yang rosak walaupun raid sudah lama tamat.
# Kesan klien selepas terima snapshot server: bunyi siap dan iklan Steel.
# Ini memberi rasa seperti singleplayer walaupun logik jalan di server.
func _kesan_sync_selesai(data_baru: Dictionary) -> void:
	var _mp := false
	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		_mp = bool(nm.get("aktif")) and not bool(nm.get("mod_server"))
	if not _mp:
		return
	var lama: Dictionary = _data_sebelum_sync
	if lama.is_empty():
		return
	var tile_lama: Dictionary = {}
	var tile_baru: Dictionary = {}
	var hp_lama: Dictionary = {}
	for t in lama.get("tiles", []):
		if typeof(t) != TYPE_DICTIONARY: continue
		var g := Vector2i(int(t.get("x",0)), int(t.get("y",0)))
		tile_lama[g] = int(t.get("jenis", -1))
		hp_lama[g] = int(t.get("hp", hp_maks_tile(int(t.get("jenis", -1)))))
	for t in data_baru.get("tiles", []):
		if typeof(t) != TYPE_DICTIONARY: continue
		var g := Vector2i(int(t.get("x",0)), int(t.get("y",0)))
		tile_baru[g] = int(t.get("jenis", -1))

	var plan_lama: Dictionary = {}
	var plan_baru: Dictionary = {}
	for t in lama.get("rancang", []):
		if typeof(t) != TYPE_DICTIONARY: continue
		plan_lama[Vector2i(int(t.get("x",0)), int(t.get("y",0)))] = int(t.get("jenis", -1))
	for t in data_baru.get("rancang", []):
		if typeof(t) != TYPE_DICTIONARY: continue
		plan_baru[Vector2i(int(t.get("x",0)), int(t.get("y",0)))] = int(t.get("jenis", -1))

	var padam_lama: Dictionary = {}
	var padam_baru: Dictionary = {}
	for t in lama.get("padam_tanda", []):
		if typeof(t) != TYPE_DICTIONARY: continue
		padam_lama[Vector2i(int(t.get("x",0)), int(t.get("y",0)))] = true
	for t in data_baru.get("padam_tanda", []):
		if typeof(t) != TYPE_DICTIONARY: continue
		padam_baru[Vector2i(int(t.get("x",0)), int(t.get("y",0)))] = true

	var baiki_lama: Dictionary = {}
	var baiki_baru: Dictionary = {}
	for t in lama.get("baiki_tanda", []):
		if typeof(t) != TYPE_DICTIONARY: continue
		baiki_lama[Vector2i(int(t.get("x",0)), int(t.get("y",0)))] = true
	for t in data_baru.get("baiki_tanda", []):
		if typeof(t) != TYPE_DICTIONARY: continue
		baiki_baru[Vector2i(int(t.get("x",0)), int(t.get("y",0)))] = true

	# Binaan siap: ada plan lama, kini jadi tile.
	for g in plan_lama.keys():
		if not plan_baru.has(g) and tile_baru.has(g) and int(tile_baru[g]) == int(plan_lama[g]):
			_apung_keluli(-kos_tile(int(plan_lama[g])))
			_bunyi("bina_siap", to_global(_tengah_sel(g)), -6.0)

	# Rancangan baru mula dibina (server mula progress) => kesan mula bina.
	# (Bunyi kerja dikendalikan dalam _process.)
	for g in plan_baru.keys():
		var ada_mula_baru: bool = false
		for t in data_baru.get("rancang", []):
			if typeof(t) == TYPE_DICTIONARY and Vector2i(int(t.get("x",0)), int(t.get("y",0))) == g and t.has("kemajuan"):
				ada_mula_baru = true
				break
		var ada_mula_lama: bool = false
		for t in lama.get("rancang", []):
			if typeof(t) == TYPE_DICTIONARY and Vector2i(int(t.get("x",0)), int(t.get("y",0))) == g and t.has("kemajuan"):
				ada_mula_lama = true
				break
		if ada_mula_baru and not ada_mula_lama:
			_bunyi("bina", to_global(_tengah_sel(g)))

	# Demolish siap: tile lama hilang, tanda padam lama hilang.
	for g in padam_lama.keys():
		if not padam_baru.has(g) and tile_lama.has(g) and not tile_baru.has(g):
			var jenis_lama := int(tile_lama[g])
			if int(hp_lama.get(g, 0)) >= hp_maks_tile(jenis_lama):
				_apung_keluli(kos_tile(jenis_lama))
			_bunyi("roboh_siap", to_global(_tengah_sel(g)), -3.0)

	# Demolish siap: dinding/pintu menjadi lantai asal (lantai_bawah).
	for g in padam_lama.keys():
		if not padam_baru.has(g) and tile_lama.has(g) and tile_baru.has(g):
			var jenis_lama := int(tile_lama[g])
			var jenis_baru := int(tile_baru[g])
			if jenis_lama != JENIS_LANTAI and jenis_baru == JENIS_LANTAI:
				if int(hp_lama.get(g, 0)) >= hp_maks_tile(jenis_lama):
					_apung_keluli(kos_tile(jenis_lama))
				_bunyi("roboh_siap", to_global(_tengah_sel(g)), -3.0)

	# Repair siap: tanda baiki lama hilang, tile masih ada.
	for g in baiki_lama.keys():
		if not baiki_baru.has(g) and tile_baru.has(g):
			var jenis := int(tile_baru[g])
			var hp_sebelum := int(hp_lama.get(g, hp_maks_tile(jenis)))
			var kos := (hp_maks_tile(jenis) - hp_sebelum) * KOS_BAIKI
			if kos <= 0:
				kos = KOS_BAIKI
			_apung_keluli(-kos)
			_bunyi("baiki_siap", to_global(_tengah_sel(g)), -3.0)

	# Mula roboh / mula baiki.
	for g in padam_baru.keys():
		if not padam_lama.has(g):
			pass
	for g in baiki_baru.keys():
		if not baiki_lama.has(g):
			pass

func _papar_bar_hp_rosak() -> void:
	for g in _tile:
		var maks: int = hp_maks_tile(int(_tile[g]))
		var baki: int = hp_tile(g)
		if baki >= maks:
			continue
		var nod_tile := _nod_tile(g)
		if nod_tile != null:
			BAR_HP.papar(nod_tile, baki, maks)

# Dipakai preview bangunan luar (contoh: Solar Module) supaya struktur yang
# dibina pemain (lantai/dinding/pintu, termasuk yang masih berstatus rancangan)
# tidak boleh ditindih. Bangunan luar hanya sah di permukaan kosong.
func ada_struktur_di_kawasan(rect_dunia: Rect2) -> bool:
	var sel_awal := _sel_dari_dunia(to_local(rect_dunia.position))
	var sel_akhir := _sel_dari_dunia(to_local(rect_dunia.end))
	for x in range(mini(sel_awal.x, sel_akhir.x), maxi(sel_awal.x, sel_akhir.x) + 1):
		for y in range(mini(sel_awal.y, sel_akhir.y), maxi(sel_awal.y, sel_akhir.y) + 1):
			var g := Vector2i(x, y)
			if _tile.has(g) or _rancang.has(g):
				return true
	return false

# ==========================================
# SASARAN SERANGAN HUSK (PANGKALAN)
# ==========================================
# Titik tengah semua tile yang dibina. Vector2.ZERO jika belum ada binaan.
func pusat_binaan() -> Vector2:
	if _tile.is_empty():
		return Vector2.ZERO
	var jumlah := Vector2.ZERO
	for g in _tile:
		jumlah += to_global(_tengah_sel(g))
	return jumlah / float(_tile.size())

# Tile siap terdekat dari posisi dunia, dalam jarak_maks.
# {} jika tiada tile dalam jarak itu.
# Tile terdekat dengan posisi dunia. `kecuali_lantai = true` mengabaikan tile
# lantai: raider hanya memusnahkan dinding/pintu, lantai tak menghalang laluan.
func sasaran_terdekat(pos_dunia: Vector2, jarak_maks: float, kecuali_lantai: bool = false) -> Dictionary:
	var hasil: Dictionary = {}
	var jarak_terbaik: float = jarak_maks
	for g in _tile:
		if kecuali_lantai and int(_tile[g]) == JENIS_LANTAI:
			continue
		var pusat := to_global(_tengah_sel(g))
		var jarak := pos_dunia.distance_to(pusat)
		if jarak <= jarak_terbaik:
			jarak_terbaik = jarak
			hasil = {"jenis": "grid", "grid": g, "posisi": pusat, "tile": int(_tile[g]), "hp": hp_tile(g)}
	return hasil

# HP penuh sesuatu jenis tile (lantai 1, dinding & pintu 3).
func hp_maks_tile(jenis: int) -> int:
	match jenis:
		JENIS_DINDING:
			return HP_DINDING
		JENIS_PINTU:
			return HP_PINTU
	return HP_LANTAI

# Kos bina sesuatu jenis tile dalam keping Steel (lantai 1, dinding & pintu 3).
func kos_tile(jenis: int) -> int:
	match jenis:
		JENIS_DINDING:
			return KOS_DINDING
		JENIS_PINTU:
			return KOS_PINTU
	return KOS_LANTAI

# HP semasa tile (0 jika tile tiada).
func hp_tile(g: Vector2i) -> int:
	if not _tile.has(g):
		return 0
	return int(_hp_tile.get(g, hp_maks_tile(int(_tile[g]))))

# Satu serangan husk/raider: kurangkan HP dahulu. Tile musnah hanya bila HP
# habis. Pulang true bila tile pecah.
func kena_serangan(g: Vector2i) -> bool:
	if not _tile.has(g):
		return false
	var jenis := int(_tile[g])
	var baki: int = hp_tile(g) - 1
	if baki <= 0:
		return hancurkan(g)
	_hp_tile[g] = baki
	# Struktur cedera tetapi belum pecah: bunyi retak.
	_bunyi("retak", to_global(_tengah_sel(g)))
	queue_redraw()
	# Player nampak baki HP di atas struktur yang baru kena serangan.
	var nod_tile := _nod_tile(g)
	if nod_tile != null:
		BAR_HP.papar(nod_tile, baki, hp_maks_tile(jenis))
	print("BuildGrid: %s di %s kena serangan, HP tinggal %d/%d" % [
		NAMA_JENIS[jenis], g, baki, hp_maks_tile(jenis)])
	return false

# Nod visual/kolider bagi sesuatu tile (dinding/pintu: StaticBody2D,
# lantai: zon Area2D). Dipakai untuk meletak bar HP di atasnya.
func _nod_tile(g: Vector2i) -> Node2D:
	var nod: Node2D = _badan_tile.get(g, null) as Node2D
	if nod != null and is_instance_valid(nod):
		return nod
	nod = _badan_pintu.get(g, null) as Node2D
	if nod != null and is_instance_valid(nod):
		return nod
	nod = get_node_or_null("Grid_%d_%d" % [g.x, g.y]) as Node2D
	if nod == null:
		nod = _zon_lantai.get(g, null) as Node2D
	return nod

# Nod tile untuk kegunaan luar/ujian.
func nod_tile(g: Vector2i) -> Node2D:
	return _nod_tile(g)

# Husk memusnahkan satu tile dengan satu serangan: visual, kolider dinding/pintu
# dan zon lantai terus dibuang dari grid.
func hancurkan(g: Vector2i) -> bool:
	if not _tile.has(g):
		return false
	var jenis := int(_tile[g])
	var pos := to_global(_tengah_sel(g))
	_buang_tile(g)
	PowerGrid.tanda_kotor_semua("grid_hancur")
	# Struktur yang runtuh kena serang guna bunyi roboh yang sama macam nyahbina.
	_bunyi("roboh_siap", pos, ISIPADU_BUNYI_SIAP)
	queue_redraw()
	print("BuildGrid: %s di %s musnah diserang husk" % [NAMA_JENIS[jenis], g])
	return true

# Bilangan tile siap dibina bagi satu jenis (lalai: lantai). Dipakai tutorial
# untuk mengira kemajuan "bina 4 lantai".
func bilangan_tile(jenis: int = JENIS_LANTAI) -> int:
	var jumlah: int = 0
	for g in _tile:
		if int(_tile[g]) == jenis:
			jumlah += 1
	# Lantai di bawah dinding/pintu masih lantai, jadi ia dikira juga.
	if jenis == JENIS_LANTAI:
		jumlah += _lantai_bawah.size()
	return jumlah


func boleh_bina(g: Vector2i) -> bool:
	if _rancang.has(g):
		return false
	# Perabot bukan tile grid, jadi ia tidak wujud dalam _tile/_rancang. Tanpa
	# semakan ini pemain boleh membina dinding di dalam perabot atau meletak
	# lantai di bawah Solar Module.
	if ada_perabot_di_sel(g):
		return false
	# Zon larangan bina (contoh: dalam Space Factory): tiada tile di sini.
	if ZonBinaan.titik_dalam_zon(get_world_2d(), to_global(_tengah_sel(g))):
		return false
	var jenis_lama: int = int(_tile[g]) if _tile.has(g) else -1
	if _mod == JENIS_DINDING or _mod == JENIS_PINTU:
		# Dinding dan pintu mesti berdiri di atas lantai sedia ada, bukan terus
		# di permukaan asteroid. Satu sel hanya simpan satu jenis tile, jadi
		# lantai itu bertukar menjadi dinding/pintu apabila binaan siap.
		return jenis_lama == JENIS_LANTAI and _atas_asteroid(_tengah_sel(g))
	if jenis_lama >= 0:
		return false
	var tengah: Vector2 = _tengah_sel(g)
	if not _atas_asteroid(tengah):
		return false
	if _tile.is_empty() and _rancang.is_empty():
		return true
	# Asteroid atau pulau biome yang belum ada tile langsung: tile pertama
	# bebas di mana-mana dalam kawasan buildable-nya (termasuk pulau Koloni Ant).
	if _asteroid_kosong_di(tengah):
		return true
	for arah: Vector2i in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		var jiran: Vector2i = g + arah
		if _tile.has(jiran) or _rancang.has(jiran):
			return true
	return false

# Adakah sel grid ini diduduki perabot - sama ada yang sudah siap didirikan
# atau yang masih berstatus rancangan (kad hijau)? Semakan dibuat pada ruang
# dunia, kerana perabot boleh lebih besar daripada satu sel dan tidak disimpan
# dalam grid.
func ada_perabot_di_sel(g: Vector2i) -> bool:
	var tengah := to_global(_tengah_sel(g))
	var sel := Rect2(tengah - Vector2(SAIZ_SEL, SAIZ_SEL) * 0.5, Vector2(SAIZ_SEL, SAIZ_SEL))

	# 1. Rancangan perabot yang sudah diletak tetapi belum dibina.
	for nod in get_tree().get_nodes_in_group(RANCANGAN_PERABOT.KUMPULAN_RANCANGAN):
		if not is_instance_valid(nod):
			continue
		var tapak: Rect2 = RANCANGAN_PERABOT.tapak_dunia(nod)
		if tapak.size.x > 0.0 and tapak.size.y > 0.0 and tapak.intersects(sel):
			return true

	# 2. Perabot siap: imbas badan fizik pada layer perabot di kawasan sel ini.
	var ruang := get_world_2d().direct_space_state
	if ruang == null:
		return false
	var bentuk := RectangleShape2D.new()
	bentuk.size = sel.size
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = bentuk
	params.transform = Transform2D(0.0, tengah)
	params.collision_mask = MASK_BADAN_PERABOT
	params.collide_with_bodies = true
	params.collide_with_areas = false
	for hasil in ruang.intersect_shape(params, 8):
		var badan := hasil.get("collider") as Node
		# Pemain juga berada pada layer 1: dia tidak sepatutnya menghalang
		# pembinaan di bawah kakinya sendiri.
		if badan != null and is_instance_valid(badan) and not badan.is_in_group("Player"):
			return true
	return false

func _asteroid_bina_untuk(pos: Vector2) -> Array:
	# Asteroid pangkalan dan pulau biome (contoh Koloni Ant) sama-sama guna
	# data buildable sebenar masing-masing melalui `boleh_bina_di`.
	var hasil: Array = []
	var dilihat: Dictionary = {}
	for nama_kumpulan in ["Asteroid", "BiomeKoloniAnt"]:
		for asteroid in get_tree().get_nodes_in_group(nama_kumpulan):
			if not is_instance_valid(asteroid) or not asteroid.has_method("boleh_bina_di"):
				continue
			var id_nod: int = asteroid.get_instance_id()
			if dilihat.has(id_nod):
				continue
			dilihat[id_nod] = true
			if asteroid.boleh_bina_di(pos):
				hasil.append(asteroid)
	return hasil


func _atas_asteroid(pos: Vector2) -> bool:
	return not _asteroid_bina_untuk(pos).is_empty()


func _asteroid_kosong_di(pos: Vector2) -> bool:
	for asteroid in _asteroid_bina_untuk(pos):
		var ada: bool = false
		for g in _tile.keys():
			if asteroid.boleh_bina_di(_tengah_sel(g)):
				ada = true
				break
		if not ada:
			for g in _rancang.keys():
				if asteroid.boleh_bina_di(_tengah_sel(g)):
					ada = true
					break
		if not ada:
			return true
	return false

func _bina_kolider(g: Vector2i, jenis: int) -> void:
	if jenis == JENIS_LANTAI:
		_bina_zon_lantai(g)
		return
	var badan := StaticBody2D.new()
	badan.name = "Grid_%d_%d" % [g.x, g.y]
	badan.position = _tengah_sel(g)
	badan.collision_layer = LAYER_HALANGAN
	badan.collision_mask = 0
	add_child(badan)
	# Simpan nod sendiri (jangan harap nama): selepas muat semula, nama boleh
	# bertukar kalau nod lama masih menunggu queue_free.
	badan.set_meta("grid_sel", g)
	_badan_tile[g] = badan
	if jenis == JENIS_PINTU:
		_badan_pintu[g] = badan
	_bina_bentuk_kolider(badan, g, jenis)
	# Dinding/pintu jiran berkongsi tepi: bentuk inner/outer mereka berubah
	# bila sambungan bertambah atau hilang.
	_kemas_kini_kolider_jiran(g)

# Arah jiran dinding: bitmask sama dengan atlas (1=N, 2=E, 4=S, 8=W).
func _arahan_dinding() -> Array:
	return [
		[Vector2i(0, -1), 1, "N"],
		[Vector2i(1, 0), 2, "E"],
		[Vector2i(0, 1), 4, "S"],
		[Vector2i(-1, 0), 8, "W"],
	]

## Bitmask dinding/pintu yang sudah dibina sahaja. Pintu dikira sambungan
## dinding supaya tepi yang bertemu pintu tidak membina lapisan rim luar.
func topeng_kolider_dinding(g: Vector2i) -> int:
	var topeng := 0
	for pasangan in _arahan_dinding():
		var jiran: Vector2i = g + (pasangan[0] as Vector2i)
		var j: int = int(_tile.get(jiran, -1))
		if j == JENIS_DINDING or j == JENIS_PINTU:
			topeng |= int(pasangan[1])
	return topeng

## Poligon setempat (berpusat pada tengah sel) untuk lapisan kolider dinding.
## `lapisan`: "dalam" = badan dinding, "luar" = jalur rim pada sisi terdedah.
func poligon_kolider_dinding(g: Vector2i, lapisan: String = "dalam") -> PackedVector2Array:
	var topeng := topeng_kolider_dinding(g)
	var separuh: float = float(SAIZ_SEL) * 0.5
	var tebal: float = TEBAL_BINGKAI_DINDING
	var kiri: float = -separuh
	var kanan: float = separuh
	var atas: float = -separuh
	var bawah: float = separuh
	if lapisan == "dalam":
		if (topeng & 8) == 0:
			kiri += tebal
		if (topeng & 2) == 0:
			kanan -= tebal
		if (topeng & 1) == 0:
			atas += tebal
		if (topeng & 4) == 0:
			bawah -= tebal
		return PackedVector2Array([
			Vector2(kiri, atas), Vector2(kanan, atas),
			Vector2(kanan, bawah), Vector2(kiri, bawah),
		])
	# Lapisan luar dipanggil melalui poligon_kolider_dinding_luar(g, sisi).
	return PackedVector2Array()

## Poligon jalur rim luar untuk satu sisi terdedah (N/E/S/W).
func poligon_kolider_dinding_luar(g: Vector2i, sisi: String) -> PackedVector2Array:
	var topeng := topeng_kolider_dinding(g)
	var separuh: float = float(SAIZ_SEL) * 0.5
	var tebal: float = TEBAL_BINGKAI_DINDING
	match sisi:
		"N":
			if (topeng & 1) != 0:
				return PackedVector2Array()
			return PackedVector2Array([
				Vector2(-separuh, -separuh), Vector2(separuh, -separuh),
				Vector2(separuh, -separuh + tebal), Vector2(-separuh, -separuh + tebal),
			])
		"E":
			if (topeng & 2) != 0:
				return PackedVector2Array()
			return PackedVector2Array([
				Vector2(separuh - tebal, -separuh), Vector2(separuh, -separuh),
				Vector2(separuh, separuh), Vector2(separuh - tebal, separuh),
			])
		"S":
			if (topeng & 4) != 0:
				return PackedVector2Array()
			return PackedVector2Array([
				Vector2(-separuh, separuh - tebal), Vector2(separuh, separuh - tebal),
				Vector2(separuh, separuh), Vector2(-separuh, separuh),
			])
		"W":
			if (topeng & 8) != 0:
				return PackedVector2Array()
			return PackedVector2Array([
				Vector2(-separuh, -separuh), Vector2(-separuh + tebal, -separuh),
				Vector2(-separuh + tebal, separuh), Vector2(-separuh, separuh),
			])
	return PackedVector2Array()

## Bina semula anak kolider poligon bagi satu badan dinding/pintu.
func _bina_bentuk_kolider(badan: StaticBody2D, g: Vector2i, jenis: int) -> void:
	if badan == null or not is_instance_valid(badan):
		return
	for anak in badan.get_children():
		if anak is CollisionPolygon2D or anak is CollisionShape2D:
			badan.remove_child(anak)
			anak.queue_free()
	if jenis == JENIS_DINDING:
		var dalam := CollisionPolygon2D.new()
		dalam.name = "InnerWall"
		dalam.polygon = poligon_kolider_dinding(g, "dalam")
		badan.add_child(dalam)
		for pasangan in _arahan_dinding():
			var sisi := str(pasangan[2])
			var poligon := poligon_kolider_dinding_luar(g, sisi)
			if poligon.size() < 3:
				continue
			var luar := CollisionPolygon2D.new()
			luar.name = "OuterWall_%s" % sisi
			luar.polygon = poligon
			badan.add_child(luar)
		return
	# Pintu: satu poligon penuh sel; masih poligon, bukan RectangleShape2D.
	var separuh: float = float(SAIZ_SEL) * 0.5
	var pintu := CollisionPolygon2D.new()
	pintu.name = "DoorWall"
	pintu.polygon = PackedVector2Array([
		Vector2(-separuh, -separuh), Vector2(separuh, -separuh),
		Vector2(separuh, separuh), Vector2(-separuh, separuh),
	])
	badan.add_child(pintu)

## Bina semula bentuk kolider semua jiran berhampiran selepas tile berubah.
func _kemas_kini_kolider_jiran(g: Vector2i) -> void:
	for pasangan in _arahan_dinding():
		var jiran: Vector2i = g + (pasangan[0] as Vector2i)
		var jenis := int(_tile.get(jiran, -1))
		if jenis != JENIS_DINDING and jenis != JENIS_PINTU:
			continue
		var badan = _badan_tile.get(jiran, null)
		if badan is StaticBody2D and is_instance_valid(badan):
			_bina_bentuk_kolider(badan as StaticBody2D, jiran, jenis)

# Buang zon bina lantai (kalau ada) sebelum sel itu bertukar jadi dinding/pintu.
func _buang_zon_lantai(g: Vector2i) -> void:
	var zon: Area2D = _zon_lantai.get(g, null)
	if zon != null and is_instance_valid(zon):
		zon.queue_free()
	_zon_lantai.erase(g)
	if _badan_tile.get(g, null) == zon:
		_badan_tile.erase(g)

# Lantai tiada kolider, tetapi ia menjadi zon bina (layer 3) supaya preview
# perabot menganggap sel ini sebagai lantai yang sah untuk membina.
func _bina_zon_lantai(g: Vector2i) -> void:
	var zon := Area2D.new()
	zon.name = "Lantai_%d_%d" % [g.x, g.y]
	zon.position = _tengah_sel(g)
	zon.collision_layer = LAYER_ZON_BINA
	zon.collision_mask = 0
	# Preview perabot mengimbas kawasan ini; zon tidak perlu mengimbas apa-apa.
	zon.monitoring = false
	zon.monitorable = true
	var bentuk := CollisionShape2D.new()
	var segi := RectangleShape2D.new()
	segi.size = Vector2(SAIZ_SEL, SAIZ_SEL)
	bentuk.shape = segi
	zon.add_child(bentuk)
	add_child(zon)
	zon.set_meta("grid_sel", g)
	_badan_tile[g] = zon
	_zon_lantai[g] = zon

# ==========================================
# PEMBINAAN / NYAHBINA BERASASKAN JARAK
# ==========================================
# Sumber bahan bina: pemain (beg) dan Storage yang berada pada zon bina yang
# sama dengan tile yang sedang dibina/dibaiki. Bina tile hanya berlaku bila
# pemain dekat tile itu, jadi posisi rujukan ialah sel tile, bukan pemain.
func _sumber_bahan() -> Node:
	for nod in get_tree().get_nodes_in_group("Player"):
		if is_instance_valid(nod):
			return nod
	return self

func _ada_keluli(banyak: int = 1, pos_rujukan: Vector2 = Vector2.INF) -> bool:
	return BahanBinaan.bilangan_tersedia(_sumber_bahan(), ID_KELULI, pos_rujukan) >= banyak

func _tolak_keluli(banyak: int = 1, pos_rujukan: Vector2 = Vector2.INF) -> bool:
	return BahanBinaan.tolak_bahan(_sumber_bahan(),
		[{"id": ID_KELULI, "diperlukan": banyak}], pos_rujukan)

# Pulangkan Steel ke beg. tambah_item hanya menambah 1 keping setiap panggilan,
# jadi keping yang dipulangkan diulang satu demi satu.
func _pulangkan_keluli(banyak: int = 1) -> void:
	if banyak <= 0:
		return
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	var ikon_tex: Texture2D = null
	if ResourceLoader.exists(IKON_KELULI):
		ikon_tex = load(IKON_KELULI)
	for _i in banyak:
		inv.tambah_item({
			"id": ID_KELULI,
			"nama": NAMA_KELULI,
			"ikon": ikon_tex,
			"ikon_path": IKON_KELULI,
			"scene_path": LALUAN_KELULI,
		})

# Dua iklan Steel dibina SEKALI di sini (merah kos bina, hijau Steel masuk)
# supaya tidak ada Control baru / susun atur / rasterisasi fon setiap tile.
func _bina_iklan_keluli() -> void:
	if _lapis_terapung == null:
		return
	var ikon_tex: Texture2D = null
	if ResourceLoader.exists(IKON_KELULI):
		ikon_tex = load(IKON_KELULI)
	for i in BIL_IKLAN_KELULI:
		var baris := HBoxContainer.new()
		baris.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Saiz ikon/fon sama dengan popup "+1 <nama>" smelter dan popup drop,
		# supaya semua iklan "+/-N nama" nampak seragam.
		baris.add_theme_constant_override("separation", 1)
		if ikon_tex != null:
			var ikon := TextureRect.new()
			ikon.texture = ikon_tex
			ikon.custom_minimum_size = Vector2(7, 7)
			ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ikon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			baris.add_child(ikon)
		var teks := Label.new()
		teks.text = ("-%d %s" if i == 0 else "+%d %s") % [KOS_LANTAI, NAMA_KELULI]
		teks.add_theme_font_size_override("font_size", 7)
		teks.add_theme_color_override("font_color", WARNA_KELULI_KELUAR if i == 0 else WARNA_KELULI_MASUK)
		teks.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.09, 0.95))
		teks.add_theme_constant_override("outline_size", 3)
		baris.add_child(teks)
		_lapis_terapung.add_child(baris)
		baris.reset_size()
		# Iklan disediakan tersembunyi dan bukan popup aktif sehingga dipaparkan.
		LapisanPanelUI.lepas_popup(baris)
		_iklan_keluli.append(baris)
		_iklan_keluli_label.append(teks)
		_iklan_keluli_masa.append(-1.0)
		_iklan_keluli_goyang.append(0.0)

# Iklan terapung ikon Steel dekat pemain: negatif = kos bina (merah),
# positif = binaan dinyahbina (hijau). Naik sedikit lalu pudar.
func _apung_keluli(banyak: int) -> void:
	if _iklan_keluli.is_empty():
		return
	var pemain: Node2D = null
	for nod in get_tree().get_nodes_in_group("Player"):
		if nod == null or not is_instance_valid(nod) or not (nod is Node2D):
			continue
		if bool(nod.get_meta("local", false)):
			pemain = nod as Node2D
			break
		if pemain == null:
			pemain = nod as Node2D
	if pemain == null or not is_instance_valid(pemain):
		return

	var i: int = 0 if banyak < 0 else 1
	var teks: String = ("+%d %s" if banyak > 0 else "-%d %s") % [absi(banyak), NAMA_KELULI]
	# Teks sama tidak diukur semula; hanya berubah bila jumlah kos berubah.
	if _iklan_keluli_label[i].text != teks:
		_iklan_keluli_label[i].text = teks
		_iklan_keluli[i].reset_size()
	_iklan_keluli_pemain = pemain
	_iklan_keluli_masa[i] = 0.0
	_iklan_keluli_goyang[i] = randf_range(-4.0, 4.0)
	_iklan_keluli[i].modulate.a = 1.0
	_ada_iklan_keluli = true
	# Letak posisi serta-merta supaya tiada frame pertama tersasar.
	_kemas_kini_iklan_keluli(0.0)

func _process(delta: float) -> void:
	# Mod bina mesti ditutup bila pemain masuk kapal (MP) atau mati. Tanpa
	# ini mod dan butang Home kekal aktif sampai pemain menekannya semula.
	if (_dalam_kapal_bina() or _pemain_mati()) and (_mod >= 0 or _buka):
		_batal()
	_kemas_kunci_gerak()
	_kemas_kini_iklan_keluli(delta)
	if _status_masa > 0.0:
		_status_masa -= delta
		if _status_masa <= 0.0 and _label_status != null:
			_label_status.text = ""

# Bina / roboh / baiki tile sedang berjalan: grid masuk kumpulan aksi supaya
# pemain berhenti (lihat AstroAntaramuka.gerak_disekat).
func _kemas_kunci_gerak() -> void:
	var aktif: bool = not (_bina_kemajuan.is_empty() and _padam_kemajuan.is_empty() and _baiki_kemajuan.is_empty())
	if aktif == is_in_group(&"AksiSekatGerak"):
		return
	if aktif:
		add_to_group(&"AksiSekatGerak")
	else:
		remove_from_group(&"AksiSekatGerak")

# Animasi iklan dikira sendiri: posisi disemak semula setiap frame dari
# kedudukan pemain, jadi iklan ikut pemain/kamera sepanjang hayatnya.
func _kemas_kini_iklan_keluli(delta: float) -> void:
	if not _ada_iklan_keluli:
		return
	_ada_iklan_keluli = false
	var pemain := _iklan_keluli_pemain
	var ada_pemain: bool = pemain != null and is_instance_valid(pemain)
	var pos_skrin := Vector2.ZERO
	if ada_pemain:
		pos_skrin = get_viewport().get_canvas_transform() * pemain.global_position
	for i in _iklan_keluli.size():
		if _iklan_keluli_masa[i] < 0.0:
			continue
		var baris: HBoxContainer = _iklan_keluli[i]
		if not ada_pemain:
			_iklan_keluli_masa[i] = -1.0
			LapisanPanelUI.lepas_popup(baris)
			continue
		_iklan_keluli_masa[i] += delta
		var t: float = _iklan_keluli_masa[i] / MASA_IKLAN_KELULI
		if t >= 1.0:
			_iklan_keluli_masa[i] = -1.0
			baris.modulate.a = 0.0
			LapisanPanelUI.lepas_popup(baris)
			continue
		_ada_iklan_keluli = true
		LapisanPanelUI.papar(baris, true)
		baris.position = pos_skrin + Vector2(
			-baris.size.x * 0.5 + _iklan_keluli_goyang[i],
			-OFFSET_IKLAN_KELULI - JARAK_IKLAN_KELULI * t)
		var p: float = clampf((t - IKLAN_KELULI_MULA_PUDAR) / (1.0 - IKLAN_KELULI_MULA_PUDAR), 0.0, 1.0)
		baris.modulate.a = 1.0 - (p * p * (3.0 - 2.0 * p))

func _pemain_tempatan() -> Node2D:
	if _nod_pemain_cache != null and is_instance_valid(_nod_pemain_cache) \
			and _nod_pemain_cache.is_in_group("Player"):
		return _nod_pemain_cache
	var pertama: Node2D = null
	for nod in get_tree().get_nodes_in_group("Player"):
		if nod == null or not is_instance_valid(nod) or not (nod is Node2D):
			continue
		if bool(nod.get_meta("local", false)):
			_nod_pemain_cache = nod as Node2D
			return _nod_pemain_cache
		if pertama == null:
			pertama = nod as Node2D
	_nod_pemain_cache = pertama
	return pertama

func _pemain_mati() -> bool:
	if _mod_server():
		return false
	var pemain := _pemain_tempatan()
	if pemain == null:
		return false
	var hc := pemain.get_node_or_null("HealthComponent")
	if hc == null:
		return false
	if bool(hc.get("is_dead")):
		return true
	if "hp" in hc and int(hc.get("hp")) <= 0:
		return true
	return false

func _mod_server() -> bool:
	var nm = get_node_or_null("/root/NetworkManager")
	return nm != null and bool(nm.get("mod_server"))

func _pemain_dekat(g: Vector2i, pos_pemain: Vector2) -> bool:
	return pos_pemain.x < INF \
		and pos_pemain.distance_to(to_global(_tengah_sel(g))) <= JARAK_BINA

## Repair guna JARAK_REPAIR (28 px) supaya berjalan pada jarak berdiri dekat
## sasaran, termasuk klien MP melalui laluan server yang sama.
func _pemain_dekat_repair(g: Vector2i, pos_pemain: Vector2) -> bool:
	return pos_pemain.x < INF \
		and pos_pemain.distance_to(to_global(_tengah_sel(g))) <= JARAK_REPAIR

func _kemas_kini_pembinaan(delta: float, pos_pemain: Vector2) -> void:
	if _rancang.is_empty():
		return
	# Bina satu demi satu. Sasaran yang sudah bermula diutamakan, tetapi ia
	# tidak boleh menyekat sasaran lain yang berada dalam jarak pemain:
	# tanpa ini binaan setengah jalan yang ditinggalkan mengunci semua plan.
	var sasaran: Vector2i = Vector2i.ZERO
	var ada_sasaran := false
	var jarak_terbaik := INF
	var sudah_bermula := false

	for g in _rancang.keys():
		if not _pemain_dekat(g, pos_pemain):
			continue
		var bermula := _bina_kemajuan.has(g)
		if bermula:
			sasaran = g
			ada_sasaran = true
			sudah_bermula = true
			break
		var jarak := pos_pemain.distance_to(to_global(_tengah_sel(g)))
		if jarak < jarak_terbaik:
			jarak_terbaik = jarak
			sasaran = g
			ada_sasaran = true

	if not ada_sasaran:
		# Tiada yang dalam jarak / binaan bermula sedang menunggu pemain kembali.
		return

	# Mula binaan: tolak Steel ikut jenis tile sekarang.
	var kos_bina: int = kos_tile(int(_rancang[sasaran]))
	var pos_sasaran := to_global(_tengah_sel(sasaran))
	if not sudah_bermula:
		if not _ada_keluli(kos_bina, pos_sasaran):
			_status("Need %d %s to build %s" % [kos_bina, NAMA_KELULI, NAMA_JENIS[int(_rancang[sasaran])]])
			return
		if not _tolak_keluli(kos_bina, pos_sasaran):
			return
		_bina_kemajuan[sasaran] = 0.0
		_bunyi_kerja_masa = 0.0
		_status("Constructing " + NAMA_JENIS[int(_rancang[sasaran])] + "...")

	_bina_kemajuan[sasaran] = float(_bina_kemajuan.get(sasaran, 0.0)) + delta / MASA_BINA
	queue_redraw()
	if float(_bina_kemajuan[sasaran]) < 1.0:
		_bunyi_kerja("bina", sasaran, delta)
		return

	# Siap dibina: jadikan tile sebenar.
	var jenis := int(_rancang[sasaran])
	_rancang.erase(sasaran)
	_bina_kemajuan.erase(sasaran)
	var ada_lantai_bawah: bool = int(_tile.get(sasaran, -1)) == JENIS_LANTAI
	_tile[sasaran] = jenis
	_hp_tile[sasaran] = hp_maks_tile(jenis)
	# Dinding/pintu mengambil tempat lantai di sel yang sama: buang zon bina
	# perabot lantai lama dahulu supaya tiada zon tertinggal di bawah dinding,
	# tetapi ingat lantai itu supaya ia muncul balik bila struktur dirobohkan.
	if jenis != JENIS_LANTAI:
		_buang_zon_lantai(sasaran)
		if ada_lantai_bawah:
			_lantai_bawah[sasaran] = true
	_bina_kolider(sasaran, jenis)
	_status(NAMA_JENIS[jenis] + " built")
	_bunyi("bina_siap", to_global(_tengah_sel(sasaran)), ISIPADU_BUNYI_SIAP)
	_apung_keluli(-kos_bina)
	PowerGrid.tanda_kotor_semua("grid_bina")
	queue_redraw()

func _kemas_kini_nyahbina(delta: float, pos_pemain: Vector2) -> void:
	if _padam_tanda.is_empty():
		return
	var sasaran: Vector2i = Vector2i.ZERO
	var ada_sasaran := false
	var jarak_terbaik := INF
	var sudah_bermula := false

	for g in _padam_tanda.keys().duplicate():
		if not _tile.has(g):
			_padam_tanda.erase(g)
			_padam_kemajuan.erase(g)
			continue
		if not _pemain_dekat(g, pos_pemain):
			continue
		var bermula := _padam_kemajuan.has(g)
		if bermula:
			sasaran = g
			ada_sasaran = true
			sudah_bermula = true
			break
		var jarak := pos_pemain.distance_to(to_global(_tengah_sel(g)))
		if jarak < jarak_terbaik:
			jarak_terbaik = jarak
			sasaran = g
			ada_sasaran = true

	if not ada_sasaran:
		return

	if not sudah_bermula:
		_padam_kemajuan[sasaran] = 0.0
		_bunyi_kerja_masa = 0.0
		_status("Deconstructing " + NAMA_JENIS[int(_tile[sasaran])] + "...")

	_padam_kemajuan[sasaran] = float(_padam_kemajuan.get(sasaran, 0.0)) + delta / MASA_BINA
	queue_redraw()
	if float(_padam_kemajuan[sasaran]) < 1.0:
		_bunyi_kerja("roboh", sasaran, delta)
		return

	# Siap nyahbina: buang tile. Bahan hanya dipulangkan kalau struktur masih
	# utuh; dinding/pintu yang sudah rosak kena serangan tak beri apa-apa.
	var jenis := int(_tile.get(sasaran, JENIS_LANTAI))
	var kos_jenis: int = kos_tile(jenis)
	var utuh: bool = hp_tile(sasaran) >= hp_maks_tile(jenis)
	_buang_tile(sasaran)
	if utuh:
		_pulangkan_keluli(kos_jenis)
		_status("%s deconstructed (+%d Steel)" % [NAMA_JENIS[jenis], kos_jenis])
		_apung_keluli(kos_jenis)
	else:
		_status(NAMA_JENIS[jenis] + " deconstructed (damaged, no materials)")
	_bunyi("roboh_siap", to_global(_tengah_sel(sasaran)), ISIPADU_BUNYI_SIAP)
	PowerGrid.tanda_kotor_semua("grid_roboh")
	queue_redraw()

# Pintu terbuka (kolider dimatikan) bila pemain berada dekat. Tile dirancang
# dibina satu demi satu apabila pemain dekat; tile yang ditanda nyahbina
# dipadam satu demi satu dan bahan dipulangkan.
# Baiki tile yang ditanda biru, satu demi satu, hanya bila pemain dekat.
# Kos ditolak bila kerja bermula (bukan semasa merancang).
func _kemas_kini_baiki(delta: float, pos_pemain: Vector2) -> void:
	if _baiki_tanda.is_empty():
		return
	var sasaran: Vector2i = Vector2i.ZERO
	var ada_sasaran := false
	var jarak_terbaik := INF
	var sudah_bermula := false

	for g in _baiki_tanda.keys().duplicate():
		if not boleh_baiki(g):
			_baiki_tanda.erase(g)
			_baiki_kemajuan.erase(g)
			continue
		if not _pemain_dekat_repair(g, pos_pemain):
			continue
		var bermula := _baiki_kemajuan.has(g)
		if bermula:
			sasaran = g
			ada_sasaran = true
			sudah_bermula = true
			break
		var jarak := pos_pemain.distance_to(to_global(_tengah_sel(g)))
		if jarak < jarak_terbaik:
			jarak_terbaik = jarak
			sasaran = g
			ada_sasaran = true

	if not ada_sasaran:
		return

	var jenis := int(_tile.get(sasaran, JENIS_LANTAI))
	if not sudah_bermula:
		var kos: int = kos_repair_tile(sasaran)
		var pos_tile := to_global(_tengah_sel(sasaran))
		if not _ada_keluli(kos, pos_tile) or not _tolak_keluli(kos, pos_tile):
			_status("Need %d %s to repair %s" % [kos, NAMA_KELULI, NAMA_JENIS[jenis]])
			return
		_baiki_kemajuan[sasaran] = 0.0
		_bunyi_kerja_masa = 0.0
		_status("Repairing " + NAMA_JENIS[jenis] + "...")

	_baiki_kemajuan[sasaran] = float(_baiki_kemajuan.get(sasaran, 0.0)) + delta / MASA_BINA
	queue_redraw()
	if float(_baiki_kemajuan[sasaran]) < 1.0:
		_bunyi_kerja("baiki", sasaran, delta)
		return

	# Siap dibaiki: pulihkan HP penuh dan buang bar HP lama.
	var kos_siap: int = kos_repair_tile(sasaran)
	_hp_tile[sasaran] = hp_maks_tile(jenis)
	var nod_tile := _nod_tile(sasaran)
	if nod_tile != null:
		BAR_HP.buang(nod_tile)
	_baiki_tanda.erase(sasaran)
	_baiki_kemajuan.erase(sasaran)
	_apung_keluli(-kos_siap)
	_status("%s repaired (%d Steel)" % [NAMA_JENIS[jenis], kos_siap])
	_bunyi("baiki_siap", to_global(_tengah_sel(sasaran)), ISIPADU_BUNYI_SIAP)
	queue_redraw()

# ==========================================
# BUNYI KERJA BINA / BAIKI / ROBOH
# ==========================================
# Sfx diambil melalui /root (bukan nama autoload) supaya ujian headless yang
# berjalan tanpa autoload tidak gagal.
func _bunyi(nama: String, pos: Vector2, isipadu_db: float = -7.0) -> void:
	# Server: bunyi kerja dan bunyi siap tile sudah dimainkan klien (kemajuan
	# grid disync + _kesan_sync_selesai). Hanya bunyi rancang/retak disiarkan.
	var nm = get_node_or_null("/root/NetworkManager")
	if nm != null and bool(nm.get("mod_server")):
		if nama == "bina" or nama == "roboh" or nama == "baiki" or nama == "bina_siap" or nama == "roboh_siap" or nama == "baiki_siap":
			return
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan_di"):
		sfx.mainkan_di(nama, pos, isipadu_db)

# Ketukan kerja diulang setiap JARAK_BUNYI_KERJA saat, bukan setiap frame.
func _bunyi_kerja(nama: String, g: Vector2i, delta: float) -> void:
	_bunyi_kerja_masa -= delta
	if _bunyi_kerja_masa > 0.0:
		return
	_bunyi_kerja_masa = JARAK_BUNYI_KERJA
	_bunyi(nama, to_global(_tengah_sel(g)))

## Licinkan kemajuan bina/nyahbina/baiki pada klien multiplayer antara
## snapshot server: guna nilai server terakhir sebagai anchor dan majukan ikut
## masa pada kadar yang sama (MASA_BINA). Server tetap betulkan state akhir.
func _kemas_kini_kemajuan_klien(delta: float) -> void:
	var sekarang := Time.get_ticks_msec() / 1000.0
	for g in _bina_kemajuan.keys().duplicate():
		var terima := float(_bina_kemajuan_terima.get(g, -1.0))
		if terima < 0.0:
			continue
		if bool(_bina_kemajuan_aktif.get(g, false)):
			var masa_terima := float(_bina_kemajuan_masa_terima.get(g, sekarang))
			var nilai := terima + (sekarang - masa_terima) / MASA_BINA
			_bina_kemajuan[g] = clampf(nilai, 0.0, 0.99)
		else:
			_bina_kemajuan[g] = terima
	for g in _padam_kemajuan.keys().duplicate():
		var terima := float(_padam_kemajuan_terima.get(g, -1.0))
		if terima < 0.0:
			continue
		if bool(_padam_kemajuan_aktif.get(g, false)):
			var masa_terima := float(_padam_kemajuan_masa_terima.get(g, sekarang))
			var nilai := terima + (sekarang - masa_terima) / MASA_BINA
			_padam_kemajuan[g] = clampf(nilai, 0.0, 0.99)
		else:
			_padam_kemajuan[g] = terima
	for g in _baiki_kemajuan.keys().duplicate():
		var terima := float(_baiki_kemajuan_terima.get(g, -1.0))
		if terima < 0.0:
			continue
		if bool(_baiki_kemajuan_aktif.get(g, false)):
			var masa_terima := float(_baiki_kemajuan_masa_terima.get(g, sekarang))
			var nilai := terima + (sekarang - masa_terima) / MASA_BINA
			_baiki_kemajuan[g] = clampf(nilai, 0.0, 0.99)
		else:
			_baiki_kemajuan[g] = terima

func _physics_process(delta: float) -> void:
	var pemain := _pemain_tempatan()
	var pos_pemain := Vector2(INF, INF)
	if pemain != null and is_instance_valid(pemain):
		pos_pemain = pemain.global_position

	var _mp := false
	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		_mp = bool(nm.get("aktif")) and not bool(nm.get("mod_server"))
	if not _mp:
		_kemas_kini_pembinaan(delta, pos_pemain)
		_kemas_kini_nyahbina(delta, pos_pemain)
		_kemas_kini_baiki(delta, pos_pemain)
	else:
		# Klien multiplayer tidak jalankan logik pembinaan (server authority),
		# tetapi kemajuan yang disync dilicinkan ikut masa (interpolasi) supaya
		# bar/alfa animation tidak tersekat-sekat antara snapshot 0.2 s.
		_kemas_kini_kemajuan_klien(delta)
		if not (_bina_kemajuan.is_empty() and _padam_kemajuan.is_empty() and _baiki_kemajuan.is_empty()):
			queue_redraw()
		if not _bina_kemajuan.is_empty():
			_bunyi_kerja("bina", _bina_kemajuan.keys()[0], delta)
		elif not _padam_kemajuan.is_empty():
			_bunyi_kerja("roboh", _padam_kemajuan.keys()[0], delta)
		elif not _baiki_kemajuan.is_empty():
			_bunyi_kerja("baiki", _baiki_kemajuan.keys()[0], delta)

	if _badan_pintu.is_empty():
		return
	for g in _badan_pintu:
		var pusat := to_global(_tengah_sel(g))
		var dekat: bool = pos_pemain.x < INF \
			and pos_pemain.distance_to(pusat) <= JARAK_BUKA_PINTU
		if bool(_pintu_dekat.get(g, false)) == dekat:
			continue
		_pintu_dekat[g] = dekat
		var badan: StaticBody2D = _badan_pintu[g]
		badan.set_deferred("collision_layer", 0 if dekat else LAYER_HALANGAN)
		queue_redraw()

# ==========================================
# LUKISAN
# ==========================================
# Retak pada tile rosak (dinding/pintu/lantai): makin banyak HP hilang, makin
# banyak garis retak. Bentuk ditentukan oleh sel, jadi ia kekal sama setiap redraw.
func _lukis_retak(g: Vector2i, rect: Rect2) -> void:
	if not _tile.has(g):
		return
	var maks: int = hp_maks_tile(int(_tile[g]))
	var baki: int = hp_tile(g)
	if baki >= maks:
		return
	var rosak: float = 1.0 - float(baki) / float(maks)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(g)
	var pusat: Vector2 = rect.get_center()
	var garis: int = 2 + int(rosak * 2.0)
	for i in garis:
		var arah: float = rng.randf_range(0.0, TAU)
		var panjang: float = rect.size.x * rng.randf_range(0.3, 0.5)
		var mula: Vector2 = pusat + Vector2(cos(arah), sin(arah)) * rect.size.x * rng.randf_range(0.0, 0.18)
		var hujung: Vector2 = mula + Vector2(cos(arah), sin(arah)) * panjang
		var a: Vector2 = mula
		for j in 3:
			var b: Vector2 = a.lerp(hujung, 0.34)
			b += Vector2(rng.randf_range(-1.6, 1.6), rng.randf_range(-1.6, 1.6))
			draw_line(a, b, Color(0.04, 0.03, 0.04, 0.85), maxf(1.0, rect.size.x * 0.07))
			draw_line(a + Vector2(0.6, 0.6), b + Vector2(0.6, 0.6), Color(0.9, 0.93, 1.0, 0.22), 1.0)
			a = b

func _draw() -> void:
	var saiz := Vector2(SAIZ_SEL, SAIZ_SEL)
	for g in _tile:
		var rect := Rect2(Vector2(g) * SAIZ_SEL, saiz)
		match int(_tile[g]):
			JENIS_LANTAI:
				draw_texture_rect(TEKSTUR_LANTAI, rect, false, Color(1, 1, 1, 0.95))
				draw_rect(rect, Color(0.28, 0.66, 0.82, 0.22), false, 1.0)
			JENIS_DINDING:
				var topeng := _topeng_dinding(g)
				var jubin := Rect2(
					Vector2(float(topeng % 4), float(topeng / 4)) * SAIZ_JUBIN_DINDING,
					Vector2(SAIZ_JUBIN_DINDING, SAIZ_JUBIN_DINDING))
				draw_texture_rect_region(TEKSTUR_DINDING, rect, jubin)
			JENIS_PINTU:
				# Pintu dalam dinding menegak dipusing 90 darjah supaya bingkai
				# atas/bawahnya sejajar dengan arah dinding.
				var menegak: bool = _jiran_jenis(g, Vector2i(0, -1), JENIS_DINDING) \
					and _jiran_jenis(g, Vector2i(0, 1), JENIS_DINDING)
				var terbuka: bool = bool(_pintu_dekat.get(g, false))
				var warna := Color(0.6, 0.95, 1.0, 0.4) if terbuka else Color(1, 1, 1)
				if menegak:
					draw_set_transform(rect.get_center(), PI * 0.5, Vector2.ONE)
					draw_texture_rect(TEKSTUR_PINTU, Rect2(-saiz * 0.5, saiz), false, warna)
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				else:
					draw_texture_rect(TEKSTUR_PINTU, rect, false, warna)
				if terbuka:
					draw_rect(rect, Color(0.5, 1.0, 1.0, 0.5), false, 1.0)

		_lukis_retak(g, rect)

		# Tanda nyahbina: overlay merah + bar kemajuan.
		if _padam_tanda.has(g):
			var kemajuan := float(_padam_kemajuan.get(g, 0.0))
			draw_rect(rect, Color(1.0, 0.25, 0.2, 0.28))
			draw_rect(rect, Color(1.0, 0.35, 0.25, 0.9), false, 1.5)
			if kemajuan > 0.0:
				var isi := Rect2(rect.position.x + 1, rect.end.y - 4, (rect.size.x - 2) * clampf(kemajuan, 0.0, 1.0), 3)
				draw_rect(Rect2(rect.position.x + 1, rect.end.y - 4, rect.size.x - 2, 3), Color(0.15, 0.05, 0.05, 0.8))
				draw_rect(isi, Color(1.0, 0.45, 0.35, 0.95))

	# Sorotan sambungan kuasa (butang di menu inverter): tile rangkaian biru.
	for g in _sel_sorotan_kuasa:
		if not _tile.has(g):
			continue
		var rect_sorot := Rect2(Vector2(g) * SAIZ_SEL, saiz)
		draw_rect(rect_sorot, Color(0.25, 0.6, 1.0, 0.38))
		draw_rect(rect_sorot, Color(0.55, 0.8, 1.0, 0.95), false, 1.5)

	# Tanda baiki (biru) + bar kemajuan: tile rosak menunggu player dekat.
	for g in _baiki_tanda:
		var rect := Rect2(Vector2(g) * SAIZ_SEL, saiz)
		var kemajuan := float(_baiki_kemajuan.get(g, 0.0))
		draw_rect(rect, Color(0.3, 0.62, 1.0, 0.30))
		draw_rect(rect, Color(0.5, 0.8, 1.0, 0.9), false, 1.5)
		if kemajuan > 0.0:
			draw_rect(Rect2(rect.position.x + 1, rect.end.y - 4, rect.size.x - 2, 3), Color(0.05, 0.08, 0.15, 0.8))
			var isi := Rect2(rect.position.x + 1, rect.end.y - 4, (rect.size.x - 2) * clampf(kemajuan, 0.0, 1.0), 3)
			draw_rect(isi, Color(0.5, 0.82, 1.0, 0.95))

	# Tile dirancang (belum dibina): hijau + bar kemajuan pembinaan.
	for g in _rancang:
		var rect := Rect2(Vector2(g) * SAIZ_SEL, saiz)
		var jenis := int(_rancang[g])
		var kemajuan := float(_bina_kemajuan.get(g, 0.0))
		var alfa := 0.45 + kemajuan * 0.35
		match jenis:
			JENIS_LANTAI:
				draw_texture_rect(TEKSTUR_LANTAI, rect, false, Color(0.45, 1.0, 0.55, alfa))
			JENIS_DINDING:
				var topeng := _topeng_dinding_rancang(g)
				var jubin := Rect2(
					Vector2(float(topeng % 4), float(topeng / 4)) * SAIZ_JUBIN_DINDING,
					Vector2(SAIZ_JUBIN_DINDING, SAIZ_JUBIN_DINDING))
				draw_texture_rect_region(TEKSTUR_DINDING, rect, jubin, Color(0.45, 1.0, 0.55, alfa))
			JENIS_PINTU:
				var menegak: bool = _jiran_jenis_rancang_atau_bina(g, Vector2i(0, -1), JENIS_DINDING) \
					and _jiran_jenis_rancang_atau_bina(g, Vector2i(0, 1), JENIS_DINDING)
				var warna := Color(0.45, 1.0, 0.55, alfa)
				if menegak:
					draw_set_transform(rect.get_center(), PI * 0.5, Vector2.ONE)
					draw_texture_rect(TEKSTUR_PINTU, Rect2(-saiz * 0.5, saiz), false, warna)
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				else:
					draw_texture_rect(TEKSTUR_PINTU, rect, false, warna)
		draw_rect(rect, Color(0.4, 1.0, 0.5, 0.85), false, 1.5)
		if kemajuan > 0.0:
			draw_rect(Rect2(rect.position.x + 1, rect.end.y - 4, rect.size.x - 2, 3), Color(0.05, 0.15, 0.05, 0.8))
			var isi := Rect2(rect.position.x + 1, rect.end.y - 4, (rect.size.x - 2) * clampf(kemajuan, 0.0, 1.0), 3)
			draw_rect(isi, Color(0.45, 1.0, 0.55, 0.95))

	if _ada_hantu and _mod >= 0:
		var rect := Rect2(Vector2(_hantu) * SAIZ_SEL, saiz)
		var sah: bool
		if _mod == JENIS_ERASE:
			sah = _boleh_padam_hantu(_hantu)
		elif _mod == JENIS_REPAIR:
			sah = boleh_baiki(_hantu)
		else:
			sah = boleh_bina(_hantu)
		var warna := Color(1.0, 0.42, 0.32, 0.35) if _mod == JENIS_ERASE and sah \
			else (Color(0.4, 1.0, 0.6, 0.30) if sah else Color(1.0, 0.35, 0.35, 0.30))
		if _mod == JENIS_REPAIR:
			warna = Color(0.35, 0.66, 1.0, 0.32) if sah else Color(1.0, 0.35, 0.35, 0.30)
		draw_rect(rect, warna)
		draw_rect(rect, warna.lightened(0.4), false, 2.0)

# ==========================================
# ZON BINA (RUJUKAN SUMBER BAHAN)
# ==========================================
# Adakah dua posisi dunia berada pada zon bina yang sama? Zon bina ialah
# kumpulan lantai yang bersambung 4-jiran. Lantai yang masih berstatus
# rancangan dikira juga, jadi plan yang akan bercantum dengan zon sedia ada
# boleh memakai bahan dari Storage dalam zon itu.
func zon_sama(pos_a: Vector2, pos_b: Vector2) -> bool:
	var mula := _sel_dari_dunia(to_local(pos_a))
	var sasaran := _sel_dari_dunia(to_local(pos_b))
	if not _sel_zon_bina(mula) or not _sel_zon_bina(sasaran):
		return false
	if mula == sasaran:
		return true
	var dilawati: Dictionary = {mula: true}
	var tindanan: Array = [mula]
	while not tindanan.is_empty():
		var cur: Vector2i = tindanan.pop_back()
		for arah: Vector2i in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var jiran: Vector2i = cur + arah
			if dilawati.has(jiran) or not _sel_zon_bina(jiran):
				continue
			if jiran == sasaran:
				return true
			dilawati[jiran] = true
			tindanan.append(jiran)
	return false

# Sel sebahagian zon bina: lantai siap, lantai di bawah dinding/pintu, atau
# lantai yang masih dirancang.
func _sel_zon_bina(g: Vector2i) -> bool:
	if _lantai_bawah.has(g):
		return true
	if int(_tile.get(g, -1)) == JENIS_LANTAI:
		return true
	return int(_rancang.get(g, -1)) == JENIS_LANTAI


# ==========================================
# UTILITI
# ==========================================
func _skrin_ke_dunia(pos_skrin: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * pos_skrin

func _sel_dari_dunia(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / float(SAIZ_SEL)), floori(pos.y / float(SAIZ_SEL)))

func _tengah_sel(g: Vector2i) -> Vector2:
	return Vector2(g) * SAIZ_SEL + Vector2(SAIZ_SEL, SAIZ_SEL) * 0.5

func _jiran_jenis(g: Vector2i, arah: Vector2i, jenis: int) -> bool:
	return int(_tile.get(g + arah, -1)) == jenis

func _jiran_jenis_rancang_atau_bina(g: Vector2i, arah: Vector2i, jenis: int) -> bool:
	var jiran := g + arah
	return int(_tile.get(jiran, -1)) == jenis or int(_rancang.get(jiran, -1)) == jenis

# Bitmask jiran dinding: pintu dan rancangan dinding/pintu dikira sebagai
# sambungan supaya rim tidak putus semasa merancang atau selepas dibina.
func _topeng_dinding(g: Vector2i) -> int:
	var topeng := 0
	var arah_bit := [
		[Vector2i(0, -1), 1],
		[Vector2i(1, 0), 2],
		[Vector2i(0, 1), 4],
		[Vector2i(-1, 0), 8],
	]
	for pasangan: Array in arah_bit:
		var jiran: Vector2i = g + (pasangan[0] as Vector2i)
		var j: int = int(_tile.get(jiran, -1))
		if j == -1:
			j = int(_rancang.get(jiran, -1))
		if j == JENIS_DINDING or j == JENIS_PINTU:
			topeng |= int(pasangan[1])
	return topeng

func _topeng_dinding_rancang(g: Vector2i) -> int:
	return _topeng_dinding(g)

func _boleh_padam_hantu(g: Vector2i) -> bool:
	return _rancang.has(g) or (_tile.has(g) and not _padam_tanda.has(g))
