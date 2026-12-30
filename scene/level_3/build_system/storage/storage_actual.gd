extends StaticBody2D

## Storage: perabot simpanan bersaiz 2x2 jubin lantai (4 tile).
##
## Pemain berdiri dekat dan tap peti untuk buka menu simpanan. Isi peti dan beg
## dipaparkan sebagai grid slot macam menu inventori:
##   - tap slot        : papar keterangan barang di ruang Description
##   - double tap slot : pindah 1 keping (peti <-> beg), ulang untuk 1-1
##   - seret slot      : pindah seluruh stack ke grid sebelah
## Slot peti tiada had: grid membesar ikut bilangan jenis barang.
## Seretan dikesan sendiri (bukan drag terbina Godot) supaya sama-sama jalan
## dengan tetikus dan sentuhan.
## Kandungan disimpan di dalam nod ini. Bila peti dimusnahkan raider atau
## dirobohkan pemain, Part 14 menjatuhkan semua kandungan sebagai beg yang
## despawn selepas 10 minit - ia bukan peti selamat.

const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")
const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")
const SkillRef := preload("res://scene/Skill/Skill.gd")
const DialogSahkan := preload("res://scene/ui/DialogSahkan.gd")
const REPAIR := preload("res://scene/level_3/build_system/RepairStruktur.gd")
const PANEL_REPAIR := preload("res://scene/level_3/build_system/PanelRepair.gd")
const IKON_NAIK := preload("res://scene/ui/arrow_up.svg")
const IKON_TURUN := preload("res://scene/ui/arrow_down.svg")
const SeretInventoriRef := preload("res://scene/ui/SeretInventori.gd")
const InventoriSusunRef := preload("res://scene/Inventory/InventoriSusun.gd")
const DurabilityRef := preload("res://scene/Item/Durability.gd")
const ItemDibuangRef := preload("res://scene/Item/ItemDibuang.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const ShipInventoryPanelRef := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const IKON_BELAH := preload("res://scene/Inventory/ikon_split_half.png")

## Grid 5 kolum x 4 baris setiap halaman. Saiz slot dikira sendiri supaya
## muat dalam panel, jadi ikon boleh dibesarkan.
const KOLUM_GRID: int = 5
const BARIS_GRID: int = 4
const SLOT_SESEHALAMAN: int = KOLUM_GRID * BARIS_GRID
## Jarak antara slot dan ruang simpanan untuk bar skrol menegak.
const JIDAR_GRID: int = 2
const JIDAR_SKROL: float = 10.0
## Had saiz slot (piksel) supaya ikon tidak terlalu besar atau terlalu kecil.
const SAIZ_SLOT_MIN: float = 12.0
const SAIZ_SLOT_MAKS: float = 44.0
const SAIZ_SLOT_LALAI: float = 32.0
## Sela masa maksimum antara dua tap pada slot yang sama (saat).
const SELA_DOUBLE_TAP: float = 0.35
## Jarak jari/tetikus mesti bergerak sebelum ia dikira seretan (piksel).
const JARAK_SERET: float = 12.0
## Sela minimum antara dua tap pada perabot (saat).
const SELA_MASA_MINIMUM: float = 0.2
const WARNA_SLOT: Color = Color(0.054, 0.145, 0.211, 0.8)
const WARNA_BINGKAI_SLOT: Color = Color(0.36, 0.9, 1, 0.35)
## Warna sorotan grid yang akan menerima stack semasa seret.
const WARNA_SOROT_SASAR: Color = Color(0.36, 0.9, 1, 0.18)
const WARNA_BINGKAI_SASAR: Color = Color(0.36, 0.9, 1, 0.9)
## Part 13: highlight jelas untuk slot yang dipilih.
const WARNA_SLOT_TERPILIH: Color = Color(0.16, 0.34, 0.44, 0.96)
const WARNA_BINGKAI_TERPILIH: Color = Color(1.0, 0.82, 0.25, 1.0)
const TEKS_KETERANGAN_KOSONG: String = "Tap a slot for details."

## Satu slot grid yang berisi barang. Tiada butang: semua tindakan melalui tap
## dan seretan yang dikesan oleh storage_actual.gd.
class SlotGrid extends PanelContainer:
	var data: Dictionary = {}
	var dari_simpanan: bool = false
	var terpilih: bool = false


@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")
@onready var area_penderia: Area2D = get_node_or_null("Area2D")

@onready var menu_ui = get_node_or_null("CanvasLayer/MenuUI")
@onready var ikon_keterangan: TextureRect = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/Keterangan/IkonKeterangan")
@onready var label_nama: Label = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/Keterangan/TeksKeterangan/IsiKeterangan/LabelNama")
@onready var label_butiran: Label = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/Keterangan/TeksKeterangan/IsiKeterangan/LabelButiran")
@onready var label_maklumat: RichTextLabel = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/Keterangan/TeksKeterangan/IsiKeterangan/LabelMaklumat")
@onready var center_simpanan: HBoxContainer = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/ScrollSimpanan/CenterSimpanan")
@onready var center_beg: HBoxContainer = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/ScrollBeg/CenterBeg")
@onready var scroll_simpanan: ScrollContainer = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/ScrollSimpanan")
@onready var scroll_beg: ScrollContainer = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/ScrollBeg")
@onready var butang_tutup = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/HBoxContainer/ButtonTutup")
@onready var butang_demolish = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/HBoxContainer/ButtonDemolish")
@onready var carian: LineEdit = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/BarisCarian/Carian")
@onready var label_berat_pemain: Label = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/BarisTajukBeg/LabelBeratPemain")
@onready var pager_simpanan: HBoxContainer = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/PagerSimpanan")
@onready var butang_sebelum_simpanan: Button = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/PagerSimpanan/SebelumSimpanan")
@onready var label_halaman_simpanan: Label = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/PagerSimpanan/HalamanSimpanan")
@onready var butang_selepas_simpanan: Button = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/PagerSimpanan/SelepasSimpanan")
@onready var pager_beg: HBoxContainer = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/PagerBeg")
@onready var butang_sebelum_beg: Button = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/PagerBeg/SebelumBeg")
@onready var label_halaman_beg: Label = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/PagerBeg/HalamanBeg")
@onready var butang_selepas_beg: Button = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/PagerBeg/SelepasBeg")
## Part 13: butang Up/Down dan Drop/Drop All dibina dalam kod.
var butang_down_simpanan: Button = null
var butang_up_simpanan: Button = null
var butang_belah: Button = null
var _lapisan_belah: Control = null
var butang_use: Button = null
var butang_drop: Button = null
var butang_drop_semua: Button = null

## Grid dibina dalam kod supaya isinya mudah dibina semula.
var grid_simpanan: GridContainer = null
var grid_beg: GridContainer = null
## Kandungan peti: setiap entri {id, nama, ikon, ikon_path, scene_path, kuantiti}.
var simpanan: Array[Dictionary] = []
var player_dekat: bool = false
var masa_ketikan_terakhir: float = 0.0
var _panel_repair = null
## Saiz slot semasa; dikira semula bila panel berubah saiz.
var _ukuran_slot: float = SAIZ_SLOT_LALAI
## Barang yang sedang dipaparkan dalam ruang Description.
var _id_keterangan: String = ""
var _uid_keterangan: String = ""
var _dari_simpanan_keterangan: bool = false
var _data_keterangan: Dictionary = {}
## Halaman grid semasa dan teks carian (menapis kedua-dua grid).
var _halaman_simpanan: int = 0
var _halaman_beg: int = 0
var _teks_carian: String = ""
## Keadaan tap/seret semasa pada slot (logik seret kongsi).
var _seret = SeretInventoriRef.new()
var _slot_ditekan:
	get:
		return _seret.slot_ditekan
	set(nilai):
		_seret.slot_ditekan = nilai
var _seret_aktif:
	get:
		return _seret.seret_aktif
	set(nilai):
		_seret.seret_aktif = nilai
var _slot_tap_terakhir = null
## Slot tepat yang dipilih (satu sahaja) untuk bingkai kuning.
var _slot_terpilih: SlotGrid = null
var _masa_tap_terakhir: float = 0.0
## Elak grid dibina semula berulang kali semasa satu pemindahan barang.
var _dalam_pindah: bool = false
## Tandatangan kandungan terakhir yang dipaparkan. Panel menyemaknya setiap
## bingkai semasa terbuka supaya perubahan dari luar (smelter, lombong, dll.)
## terus muncul tanpa perlu tutup dan buka semula.
var _tanda_data: Array = []
## Grid perlu dibina semula pada buka seterusnya (halaman/carian berubah semasa tutup).
var _grid_perlu_bina: bool = false
## Cache ikon slot supaya buka menu berulang tidak memuat semula tekstur/scene item.
var _cache_ikon: Dictionary = {}
## Tandatangan terakhir untuk berat; elak kira semula setiap bingkai bila data sama.
var _tanda_berat: Array = []
## Selang kemas kini teks timer makanan (saat), bukan setiap bingkai.
var _timer_keterangan: float = 0.0
## Pembilang untuk ujian headless: pastikan tiada kerja teks/berat berulang setiap bingkai.
var kira_kemas_berat: int = 0
var kira_kemas_teks: int = 0

func _ready() -> void:
	add_to_group("Furniture")
	add_to_group("Storage")

	if area_penderia:
		area_penderia.input_pickable = true
		area_penderia.body_entered.connect(_on_body_entered)
		area_penderia.body_exited.connect(_on_body_exited)
		# Laluan input_event Area2D tidak disambung: _input sahaja (satu laluan).

	if menu_ui:
		menu_ui.hide()
		TemaPerabot.pasang(menu_ui)
		menu_ui.visibility_changed.connect(_on_menu_keterlihatan)
	if butang_tutup: butang_tutup.pressed.connect(_on_butang_tutup_pressed)
	if butang_demolish: butang_demolish.pressed.connect(_on_butang_demolish_pressed)
	if carian: carian.text_changed.connect(_on_carian_berubah)
	if butang_sebelum_simpanan:
		butang_sebelum_simpanan.pressed.connect(_tukar_halaman_simpanan.bind(-1))
	if butang_selepas_simpanan:
		butang_selepas_simpanan.pressed.connect(_tukar_halaman_simpanan.bind(1))
	if butang_sebelum_beg:
		butang_sebelum_beg.pressed.connect(_tukar_halaman_beg.bind(-1))
	if butang_selepas_beg:
		butang_selepas_beg.pressed.connect(_tukar_halaman_beg.bind(1))

	var inv = get_node_or_null("/root/InventoryManager")
	if inv and inv.has_signal("inventory_dikemaskini"):
		if not inv.inventory_dikemaskini.is_connected(_on_inventori_berubah):
			inv.inventory_dikemaskini.connect(_on_inventori_berubah)

	_bina_butang_part13()
	_kemas_butang_aksi()
	_bina_grid()
	_bina_lapisan_belah()
	_bina_lapisan_seret()
	_bina_panel_repair()
	for skrol in [scroll_simpanan, scroll_beg]:
		if is_instance_valid(skrol):
			skrol.resized.connect(_on_grid_resized)
	_kemas_kini_senarai()

# Part 13: Down di kiri Prev, Up di kanan Next; Drop/Drop All di kanan
# keterangan item, atas butang Close.
func _bina_butang_part13() -> void:
	if is_instance_valid(pager_simpanan):
		butang_down_simpanan = Button.new()
		butang_down_simpanan.name = "ButangDownSimpanan"
		butang_down_simpanan.text = "Down"
		butang_down_simpanan.custom_minimum_size = Vector2(30.0, 18.0)
		butang_down_simpanan.add_theme_font_size_override("font_size", 9)
		butang_down_simpanan.pressed.connect(_turun_semua)
		pager_simpanan.add_child(butang_down_simpanan)
		pager_simpanan.move_child(butang_down_simpanan, 0)
		TemaPerabot.kemas_butang_anak_panah(butang_down_simpanan, IKON_TURUN, "Down")
		butang_up_simpanan = Button.new()
		butang_up_simpanan.name = "ButangUpSimpanan"
		butang_up_simpanan.text = "Up"
		butang_up_simpanan.custom_minimum_size = Vector2(30.0, 18.0)
		butang_up_simpanan.add_theme_font_size_override("font_size", 9)
		butang_up_simpanan.pressed.connect(_naik_semua)
		pager_simpanan.add_child(butang_up_simpanan)
		TemaPerabot.kemas_butang_anak_panah(butang_up_simpanan, IKON_NAIK, "Up")
		pager_simpanan.add_theme_constant_override("separation", 4)
	if is_instance_valid(pager_beg):
		pager_beg.add_theme_constant_override("separation", 4)
	var vbox := menu_ui.get_node_or_null("VBoxContainer") if menu_ui != null else null
	var keterangan = vbox.get_node_or_null("Keterangan") if vbox != null else null
	var penutup = vbox.get_node_or_null("HBoxContainer") if vbox != null else null
	if vbox != null and keterangan is HBoxContainer and is_instance_valid(pager_beg):
		# Footer: pager + keterangan + Close di kiri, butang aksi di kanan.
		# Kolum butang mengisi tinggi penuh dari bawah grid sampai bawah panel;
		# pager diberi pampasan jarak supaya kekal tepat di tengah panel.
		# Sama seperti panel Ship/BAG/Player: guna _susun_footer_aksi supaya
		# pager, keterangan, Close dan kolum butang aksi disusun sama.
		var kolum := VBoxContainer.new()
		kolum.name = "ButangDropKolum"
		kolum.add_theme_constant_override("separation", 2)
		butang_use = Button.new()
		butang_use.name = "ButangUse"
		butang_use.text = "Use"
		butang_use.custom_minimum_size = Vector2(46.0, 18.0)
		butang_use.add_theme_font_size_override("font_size", 7)
		butang_use.visible = true
		butang_use.disabled = true
		butang_use.pressed.connect(_on_use_pressed)
		kolum.add_child(butang_use)
		butang_drop = Button.new()
		butang_drop.name = "ButangDrop"
		butang_drop.text = "Drop"
		butang_drop.custom_minimum_size = Vector2(46.0, 18.0)
		butang_drop.add_theme_font_size_override("font_size", 7)
		butang_drop.visible = true
		butang_drop.disabled = true
		butang_drop.pressed.connect(_on_drop_pressed)
		kolum.add_child(butang_drop)
		butang_drop_semua = Button.new()
		butang_drop_semua.name = "ButangDropAll"
		butang_drop_semua.text = "Drop All"
		butang_drop_semua.custom_minimum_size = Vector2(46.0, 18.0)
		butang_drop_semua.add_theme_font_size_override("font_size", 7)
		butang_drop_semua.visible = true
		butang_drop_semua.disabled = true
		butang_drop_semua.pressed.connect(_on_drop_all_pressed)
		kolum.add_child(butang_drop_semua)
		_susun_footer_aksi(vbox as VBoxContainer, pager_beg, keterangan, kolum, penutup)

## Susun pager + keterangan + Close di kiri dan kolum butang aksi di kanan.
## Sama seperti panel Ship/BAG/Player. Kolum butang mengisi tinggi penuh dari
## bawah grid sampai bawah panel; pager kekal tepat di tengah panel.
func _susun_footer_aksi(susun: VBoxContainer, pager: Control, kotak: Control,
		kolum: VBoxContainer, baris_butang: Control) -> void:
	if not is_instance_valid(susun) or not is_instance_valid(pager) \
			or not is_instance_valid(kotak) or not is_instance_valid(kolum):
		return
	var indeks: int = pager.get_index()
	for nod in [pager, kotak, baris_butang]:
		if nod != null and is_instance_valid(nod) and nod.get_parent() == susun:
			susun.remove_child(nod)
	if kolum.get_parent() != null:
		kolum.get_parent().remove_child(kolum)
	_pusat_pager_kolum_storan(pager as HBoxContainer, 52.0)
	var baris := HBoxContainer.new()
	baris.name = "BarisBawah"
	baris.add_theme_constant_override("separation", 6)
	var kiri := VBoxContainer.new()
	kiri.name = "KolumKeterangan"
	kiri.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kiri.add_theme_constant_override("separation", 3)
	kiri.add_child(pager)
	kiri.add_child(kotak)
	if baris_butang != null and is_instance_valid(baris_butang):
		kiri.add_child(baris_butang)
	baris.add_child(kiri)
	kolum.custom_minimum_size = Vector2(46.0, 0.0)
	kolum.size_flags_vertical = Control.SIZE_EXPAND_FILL
	baris.add_child(kolum)
	susun.add_child(baris)
	susun.move_child(baris, indeks)

## Sama seperti panel Ship/Player: butang Use/Drop/Drop All mengisi tinggi kolum
## (dari bawah grid sampai atas Close), lebar 46 px, jarak 2 px dikekalkan.
func _kemas_butang_aksi() -> void:
	for nod in [butang_use, butang_drop, butang_drop_semua]:
		if not is_instance_valid(nod):
			continue
		var butang := nod as Button
		butang.custom_minimum_size = Vector2(46.0, 14.0)
		butang.size_flags_vertical = Control.SIZE_EXPAND_FILL
		butang.alignment = HORIZONTAL_ALIGNMENT_CENTER
		for keadaan in ["normal", "hover", "pressed", "disabled", "focus"]:
			var kotak: StyleBox = butang.get_theme_stylebox(keadaan)
			if kotak == null:
				continue
			var salinan := kotak.duplicate() as StyleBox
			if salinan == null:
				continue
			salinan.content_margin_top = 1.0
			salinan.content_margin_bottom = 1.0
			butang.add_theme_stylebox_override(keadaan, salinan)

## Jarak fleksibel kiri/kanan pada baris pager: anak panah kekal di sisi dan
## pager (<, nombor, >) tepat di tengah panel kerana kedua-dua jarak sama lebar.
func _jarak_anak_panah_storan(pager: HBoxContainer, kiri: Button, kanan: Button) -> void:
	if pager == null or not is_instance_valid(kiri) or not is_instance_valid(kanan):
		return
	if pager.get_node_or_null("JarakPagerKiri") != null:
		return
	var jarak_kiri := Control.new()
	jarak_kiri.name = "JarakPagerKiri"
	jarak_kiri.mouse_filter = Control.MOUSE_FILTER_IGNORE
	jarak_kiri.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pager.add_child(jarak_kiri)
	pager.move_child(jarak_kiri, kiri.get_index() + 1)
	var jarak_kanan := Control.new()
	jarak_kanan.name = "JarakPagerKanan"
	jarak_kanan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	jarak_kanan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pager.add_child(jarak_kanan)
	pager.move_child(jarak_kanan, kanan.get_index())

## Pager di kolum kiri footer: beri pampasan jarak kiri (lebar kolum aksi +
## jarak) supaya pager kekal tepat di tengah panel, bukan di tengah kolum kiri.
func _pusat_pager_kolum_storan(pager: HBoxContainer, pampasan: float) -> void:
	if pager == null or not is_instance_valid(pager):
		return
	if pager.get_node_or_null("JarakKolumKiri") != null:
		return
	pager.alignment = BoxContainer.ALIGNMENT_BEGIN
	if pampasan > 0.0:
		var pad_kiri := Control.new()
		pad_kiri.name = "PadKolumKiri"
		pad_kiri.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var jarak: float = float(pager.get_theme_constant("separation"))
		pad_kiri.custom_minimum_size = Vector2(maxf(pampasan - jarak, 0.0), 0.0)
		pager.add_child(pad_kiri)
		pager.move_child(pad_kiri, 0)
	var jarak_kiri := Control.new()
	jarak_kiri.name = "JarakKolumKiri"
	jarak_kiri.mouse_filter = Control.MOUSE_FILTER_IGNORE
	jarak_kiri.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pager.add_child(jarak_kiri)
	if pampasan > 0.0:
		pager.move_child(jarak_kiri, 1)
	else:
		pager.move_child(jarak_kiri, 0)
	var jarak_kanan := Control.new()
	jarak_kanan.name = "JarakKolumKanan"
	jarak_kanan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	jarak_kanan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pager.add_child(jarak_kanan)

# Grid slot dibina sekali di sini; isinya dibina semula bila kandungan berubah.
func _bina_grid() -> void:
	if center_simpanan != null and grid_simpanan == null:
		grid_simpanan = _cipta_grid()
		center_simpanan.add_child(grid_simpanan)
	if center_beg != null and grid_beg == null:
		grid_beg = _cipta_grid()
		center_beg.add_child(grid_beg)

func _cipta_gaya_belah(keadaan: String = "normal") -> StyleBoxFlat:
	var gaya := StyleBoxFlat.new()
	gaya.bg_color = WARNA_SLOT
	gaya.border_color = Color(0.36, 0.9, 1.0, 0.9)
	gaya.set_border_width_all(2)
	gaya.set_corner_radius_all(6)
	gaya.set_content_margin_all(4.0)
	match keadaan:
		"hover":
			gaya.bg_color = Color(0.098, 0.278, 0.38, 0.96)
		"pressed":
			gaya.bg_color = Color(0.16, 0.34, 0.44, 0.96)
		"focus":
			gaya.draw_center = false
			gaya.border_color = Color(0.5, 0.97, 1.0, 1.0)
	return gaya

func _bina_lapisan_belah() -> void:
	if menu_ui == null or is_instance_valid(_lapisan_belah):
		return
	var lapis := Control.new()
	lapis.name = "LapisanBelah"
	lapis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_ui.add_child(lapis)
	_lapisan_belah = lapis
	butang_belah = Button.new()
	butang_belah.name = "ButangSplitHalf"
	butang_belah.icon = IKON_BELAH
	butang_belah.expand_icon = true
	butang_belah.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	butang_belah.focus_mode = Control.FOCUS_NONE
	butang_belah.tooltip_text = "Split Half"
	butang_belah.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	butang_belah.custom_minimum_size = Vector2(28.0, 28.0)
	butang_belah.size = Vector2(28.0, 28.0)
	butang_belah.add_theme_constant_override("icon_max_width", 22)
	for keadaan in ["normal", "hover", "pressed", "focus"]:
		butang_belah.add_theme_stylebox_override(keadaan, _cipta_gaya_belah(keadaan))
	butang_belah.pressed.connect(_on_belah_half_pressed)
	lapis.add_child(butang_belah)
	menu_ui.resized.connect(_susun_butang_belah_storan)
	_susun_butang_belah_storan.call_deferred()

## Butang Split Half di kanan grid (baris pertama), sebelah paparan berat.
func _susun_butang_belah_storan() -> void:
	if not is_instance_valid(butang_belah) or not is_instance_valid(_lapisan_belah):
		return
	if menu_ui == null or not is_instance_valid(menu_ui):
		return
	var grid: GridContainer = null
	if is_instance_valid(grid_simpanan):
		grid = grid_simpanan
	elif is_instance_valid(grid_beg):
		grid = grid_beg
	if not is_instance_valid(grid) or grid.get_child_count() == 0:
		return
	var slot: Control = grid.get_child(0) as Control
	if slot == null:
		return
	var pr: Rect2 = menu_ui.get_global_rect()
	var gr: Rect2 = grid.get_global_rect()
	var x_abs: float = clampf(gr.end.x + 3.0, pr.position.x + 2.0,
		pr.end.x - 2.0 - 28.0)
	var y_abs: float = slot.get_global_rect().get_center().y
	butang_belah.visible = true
	butang_belah.position = Vector2(x_abs, y_abs - 14.0) - _lapisan_belah.global_position

# Lapisan bantuan seret kongsi: anak CanvasLayer yang sama dengan menu tetapi
# di atasnya, jadi ikon terapung tidak terpotong ScrollContainer.
func _bina_lapisan_seret() -> void:
	if menu_ui == null:
		return
	_seret.pasang(menu_ui.get_parent(), _ukuran_slot, _kawasan_sasaran_seret,
		_lepas_seret_slot)

func _cipta_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = KOLUM_GRID
	grid.add_theme_constant_override("h_separation", JIDAR_GRID)
	grid.add_theme_constant_override("v_separation", JIDAR_GRID)
	# Klik pada ruang kosong antara slot tidak perlu disekat.
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return grid

# Panel baiki: bahan repair + butang Repair di atas butang tutup/demolish.
func _bina_panel_repair() -> void:
	if menu_ui == null:
		return
	var vbox := menu_ui.get_node_or_null("VBoxContainer")
	if vbox == null:
		return
	_panel_repair = PANEL_REPAIR.new()
	vbox.add_child(_panel_repair)
	vbox.move_child(_panel_repair, 1)
	_panel_repair.sediakan(self)
	_panel_repair.selesai_baiki.connect(_segarkan_repair)

func _segarkan_repair() -> void:
	if is_instance_valid(_panel_repair):
		_panel_repair.segarkan()

# ==========================================================
# 📋 GRID SIMPANAN / BEG
# ==========================================================
# Bina semula dua grid slot: isi peti (tiada had jenis) dan isi beg pemain.
# Setiap grid memaparkan satu halaman 5 x 4 slot; halaman lain melalui pager.
## Tandatangan ringkas kandungan peti dan beg pemain.
func _tanda_semasa() -> Array:
	var tanda: Array = []
	for entri in simpanan:
		tanda.append("s:%s:%d" % [str(entri.get("id", "")), int(entri.get("kuantiti", 0))])
	var inv = get_node_or_null("/root/InventoryManager")
	if inv != null:
		for barang in inv.senarai_barang:
			if typeof(barang) == TYPE_DICTIONARY:
				tanda.append("b:%s:%d" % [str(barang.get("id", "")), int(barang.get("kuantiti", 0))])
	var pemain := _pemain_equipment()
	if pemain != null:
		for slot in EquipAuroraRef.SLOTS:
			tanda.append("eq:%s:%s" % [str(slot), EquipAuroraRef.item_slot(pemain, str(slot))])
	return tanda


## Kemas kini panel secara realtime semasa terbuka: kandungan peti atau beg
## berubah dari mana-mana sumber, grid dan keterangan terus disegarkan.
## Bila pemain menaiki kapal, menu ditutup kerana konsol hanya untuk pemain
## yang berjalan kaki.
func _process(delta: float) -> void:
	if menu_ui == null or not menu_ui.visible:
		return
	if not KetukanDunia.pemain_berjalan_kaki(self):
		menu_ui.hide()
		return
	if not _dalam_pindah:
		_timer_keterangan -= delta
		if _timer_keterangan <= 0.0:
			_timer_keterangan = 0.25
			_kemas_kini_timer_keterangan()
	if _dalam_pindah or _seret_aktif or _slot_ditekan != null:
		return
	var tanda_sekarang: Array = _tanda_semasa()
	if tanda_sekarang != _tanda_berat:
		_tanda_berat = tanda_sekarang
		_kemas_kini_berat()
	if tanda_sekarang != _tanda_data:
		_kemas_kini_senarai()


func _kemas_kini_senarai() -> void:
	# Slot lama dibuang serta-merta: objeknya tidak sah selepas ini, jadi
	# keadaan tap/seret perlu direset.
	_selesai_seret()
	_slot_tap_terakhir = null
	_kemas_kini_ukuran_slot()
	for grid in [grid_simpanan, grid_beg]:
		if is_instance_valid(grid):
			for anak in grid.get_children():
				grid.remove_child(anak)
				anak.queue_free()

	var senarai_simpanan: Array = _senarai_simpanan_ditapis()
	var senarai_beg: Array = _senarai_beg_ditapis()
	_halaman_simpanan = _halaman_sah(_halaman_simpanan, senarai_simpanan.size())
	_halaman_beg = _halaman_sah(_halaman_beg, senarai_beg.size())
	_isi_grid(grid_simpanan, senarai_simpanan, _halaman_simpanan, true)
	_isi_grid(grid_beg, senarai_beg, _halaman_beg, false)
	_kemas_kini_pager(pager_simpanan, butang_sebelum_simpanan, label_halaman_simpanan,
		butang_selepas_simpanan, senarai_simpanan.size(), _halaman_simpanan)
	_kemas_kini_pager(pager_beg, butang_sebelum_beg, label_halaman_beg,
		butang_selepas_beg, senarai_beg.size(), _halaman_beg)

	# Jumlah barang mungkin berubah: Description sedia ada dikemas kini, bukan
	# dikosongkan, supaya pemain nampak baki kepingan selepas pindah 1-1.
	_segarkan_keterangan()
	_kemas_kini_berat()
	_susun_butang_belah_storan.call_deferred()
	_tanda_data = _tanda_semasa()
	_tanda_berat = _tanda_data
	_grid_perlu_bina = false

# Saiz slot dikira daripada ruang sebenar panel: 5 kolum x 4 baris mesti muat,
# jadi panel kecil automatik dapat slot lebih kecil. Ruang bar skrol disimpan
# awal supaya grid tidak terpotong kalau kandungan melebihi satu halaman.
func _kira_ukuran_slot() -> float:
	var rujukan: ScrollContainer = scroll_simpanan
	if not is_instance_valid(rujukan):
		rujukan = scroll_beg
	if not is_instance_valid(rujukan) or rujukan.size.x <= 0.0 or rujukan.size.y <= 0.0:
		return SAIZ_SLOT_LALAI
	var lebar: float = rujukan.size.x - JIDAR_SKROL - JIDAR_GRID * (KOLUM_GRID - 1)
	var tinggi: float = rujukan.size.y - JIDAR_GRID * (BARIS_GRID - 1)
	var sisi: float = minf(lebar / KOLUM_GRID, tinggi / BARIS_GRID)
	return clampf(sisi, SAIZ_SLOT_MIN, SAIZ_SLOT_MAKS)

func _kemas_kini_ukuran_slot() -> void:
	var sisi: float = _kira_ukuran_slot()
	if absf(sisi - _ukuran_slot) < 0.5:
		return
	_ukuran_slot = sisi
	_seret.set_ukuran_slot(_ukuran_slot)

func _jidar_ikon_slot() -> int:
	return maxi(1, int(round(_ukuran_slot * 0.1)))

func _saiz_fon_slot() -> int:
	return clampi(int(round(_ukuran_slot * 0.33)), 5, 9)

# Panel berubah saiz (skrin telefon berbeza): slot dikira semula dan grid
# dibina semula supaya ikon sentiasa muat.
func _on_grid_resized() -> void:
	if _seret_aktif or _dalam_pindah:
		return
	if absf(_kira_ukuran_slot() - _ukuran_slot) < 0.5:
		return
	_kemas_kini_senarai()

# Carian menapis kedua-dua grid: nama barang mesti mengandungi teks carian.
func _nama_paparan_item(data: Dictionary) -> String:
	return EquipAuroraRef.nama_kanonik(str(data.get("id", "")), str(data.get("nama", "Item")))

func _sepadan_carian(nama: String) -> bool:
	return _teks_carian.is_empty() or _teks_carian in nama.to_lower()

func _senarai_simpanan_ditapis() -> Array:
	var hasil: Array = []
	for entri in simpanan:
		if _sepadan_carian(_nama_paparan_item(entri)):
			hasil.append(entri)
	return hasil

## Benar bila item sedang dipakai sebagai equipment. Item equipped kekal dalam
## inventori sebagai sumber pemilikan tetapi tidak disenaraikan dalam grid.
func _id_sedang_dipakai(id_item: String) -> bool:
	if id_item.is_empty():
		return false
	var pemain := _pemain_equipment()
	if pemain == null:
		return false
	var slot: String = EquipAuroraRef.slot_untuk_id(id_item)
	if slot == "":
		return false
	return EquipAuroraRef.slot_aktif(pemain, slot)

func _aurora_eq_lebih_tinggi_atau_sama(pemain: Node2D, slot: String, data_pilih) -> bool:
	if pemain == null or slot == "" or not EquipAuroraRef.slot_aktif(pemain, slot):
		return false
	if typeof(data_pilih) != TYPE_DICTIONARY:
		return false
	var data_eq: Dictionary = DurabilityRef.data_aurora(pemain, slot)
	if data_eq.is_empty():
		return false
	var u_eq: String = DurabilityRef.uid(data_eq)
	var u_p: String = DurabilityRef.uid(data_pilih)
	if u_eq != "" and u_eq == u_p:
		return true
	return DurabilityRef.nilai(data_eq) >= DurabilityRef.nilai(data_pilih)

func _pemain_equipment() -> Node2D:
	return _pemain_untuk_drop()

## Benar bila item dipakai dalam slot Equipment atau Tool / Weapon pemain.
func _id_dilindungi(id_item: String) -> bool:
	return ShipInventoryPanelRef.id_dilindungi_pemain(_pemain_equipment(), id_item)

func _senarai_beg_ditapis() -> Array:
	var hasil: Array = []
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return hasil
	DurabilityRef.pastikan_uid_senarai(inv.senarai_barang)
	# Sembunyi SATU unit bagi setiap equipment yang dipakai; baki non-stack kekal.
	# Model baharu sudah pindah unit equipped keluar dari inventori.
	var pemain_eq := _pemain_equipment()
	var sudah_dipindah: bool = pemain_eq != null and bool(pemain_eq.get_meta("equip_dipindah", false))
	var sembunyi_uid: Dictionary = {}
	if pemain_eq != null and not sudah_dipindah:
		for slot_u in EquipAuroraRef.SLOTS:
			var u_au: String = EquipAuroraRef.uid_slot(pemain_eq, str(slot_u))
			if u_au != "":
				sembunyi_uid[u_au] = true
		for slot_tw_u in EquipSenjataRef.SLOTS:
			var u_tw: String = EquipSenjataRef.uid_slot(pemain_eq, str(slot_tw_u))
			if u_tw != "":
				sembunyi_uid[u_tw] = true
	var sudah_sembunyi: Dictionary = {}
	for barang in inv.senarai_barang:
		if typeof(barang) != TYPE_DICTIONARY:
			continue
		var banyak: int = int(barang.get("kuantiti", 0))
		if banyak <= 0:
			continue
		var id_barang: String = str(barang.get("id", ""))
		var uid_b: String = DurabilityRef.uid(barang)
		if uid_b != "" and bool(sembunyi_uid.get(uid_b, false)):
			continue
		if not sudah_dipindah and _id_sedang_dipakai(id_barang) and not bool(sudah_sembunyi.get(id_barang, false)):
			sudah_sembunyi[id_barang] = true
			banyak -= 1
			if banyak <= 0:
				continue
			var baki: Dictionary = (barang as Dictionary).duplicate(true)
			baki["kuantiti"] = banyak
			if _sepadan_carian(str(baki.get("nama", ""))):
				hasil.append(baki)
			continue
		if _sepadan_carian(str(barang.get("nama", ""))):
			hasil.append(barang)
	return hasil

func _bilangan_halaman(jumlah: int) -> int:
	return maxi(1, ceili(float(jumlah) / float(SLOT_SESEHALAMAN)))

func _halaman_sah(halaman: int, jumlah: int) -> int:
	return clampi(halaman, 0, _bilangan_halaman(jumlah) - 1)

# Satu halaman grid: slot berisi untuk barang halaman ini dan slot kosong
# selebihnya, supaya grid sentiasa 5 x 4 dan saiz ikon tidak berubah.
func _isi_grid(grid: GridContainer, senarai: Array, halaman: int, dari_simpanan: bool) -> void:
	if not is_instance_valid(grid):
		return
	var mula: int = halaman * SLOT_SESEHALAMAN
	for i in range(SLOT_SESEHALAMAN):
		var indeks: int = mula + i
		if indeks < senarai.size():
			grid.add_child(_bina_slot(senarai[indeks], dari_simpanan))
		else:
			grid.add_child(_bina_slot_kosong())

# Pager sentiasa memakan satu baris supaya tinggi menu (dan saiz ikon) tidak
# berubah; anak panah hanya aktif bila ada lebih daripada satu halaman.
func _kemas_kini_pager(pager, butang_sebelum, label_halaman, butang_selepas,
		jumlah: int, halaman: int) -> void:
	if not is_instance_valid(pager):
		return
	var jumlah_halaman: int = _bilangan_halaman(jumlah)
	if is_instance_valid(label_halaman):
		label_halaman.text = "%d/%d" % [halaman + 1, jumlah_halaman]
	if is_instance_valid(butang_sebelum):
		butang_sebelum.disabled = halaman <= 0
	if is_instance_valid(butang_selepas):
		butang_selepas.disabled = halaman >= jumlah_halaman - 1

func _on_carian_berubah(teks: String) -> void:
	_teks_carian = teks.strip_edges().to_lower()
	_halaman_simpanan = 0
	_halaman_beg = 0
	_slot_tap_terakhir = null
	_kemas_kini_senarai()

func _kemas_kini_berat() -> void:
	if is_instance_valid(label_berat_pemain):
		kira_kemas_berat += 1
		var berat_p: float = InventoriSusunRef.berat_pemain(self)
		var teks: String = InventoriSusunRef.teks_berat_pemain(berat_p)
		if label_berat_pemain.text != teks:
			label_berat_pemain.text = teks
		var kuning: bool = StatusPemainRef.berat_amaran(berat_p, StatusPemainRef.HAD_BERAT_PEMAIN)
		var warna: Color = StatusPemainRef.WARNA_BERAT_AMARAN if kuning else Color.WHITE
		if label_berat_pemain.modulate != warna:
			label_berat_pemain.modulate = warna

func _tukar_halaman_simpanan(langkah: int) -> void:
	_halaman_simpanan = _halaman_sah(_halaman_simpanan + langkah,
		_senarai_simpanan_ditapis().size())
	_kemas_kini_senarai()
	Sfx.mainkan("klik", -8.0)

func _tukar_halaman_beg(langkah: int) -> void:
	_halaman_beg = _halaman_sah(_halaman_beg + langkah, _senarai_beg_ditapis().size())
	_kemas_kini_senarai()
	Sfx.mainkan("klik", -8.0)

## Kiri/kanan: tukar halaman pager < > yang aktif (storan atau beg pemain).
## Sama seperti panel Ship/Beg/Player: grid sumber item terpilih diutamakan
## bila kedua-dua grid ada lebih daripada satu halaman; jika tidak, grid
## storan diutamakan, kemudian grid beg pemain.
func tukar_halaman_pintasan(langkah: int) -> bool:
	if menu_ui == null or not is_instance_valid(menu_ui) or not menu_ui.visible:
		return false
	var atas_total: int = _bilangan_halaman(_senarai_simpanan_ditapis().size())
	var bawah_total: int = _bilangan_halaman(_senarai_beg_ditapis().size())
	var guna_bawah: bool = false
	if atas_total > 1 and bawah_total > 1:
		guna_bawah = not _id_keterangan.is_empty() and not _dari_simpanan_keterangan
	elif atas_total <= 1 and bawah_total > 1:
		guna_bawah = true
	if guna_bawah and bawah_total > 1:
		var tujuan_b: int = clampi(_halaman_beg + langkah, 0, bawah_total - 1)
		if tujuan_b == _halaman_beg:
			return false
		_tukar_halaman_beg(langkah)
		return true
	if not guna_bawah and atas_total > 1:
		var tujuan_a: int = clampi(_halaman_simpanan + langkah, 0, atas_total - 1)
		if tujuan_a == _halaman_simpanan:
			return false
		_tukar_halaman_simpanan(langkah)
		return true
	return false

## Benar bila slot data ini ialah slot yang sedang dipilih. Item stack ikut
## id; item non-stack (Equipment/Weapon/Drone) ikut slot dict itu sendiri supaya
## hanya satu unit yang sama jenis ditanda.
func _slot_sama(data_slot: Dictionary, data_pilihan: Dictionary) -> bool:
	if data_slot.is_empty() or data_pilihan.is_empty():
		return false
	if is_same(data_slot, data_pilihan):
		return true
	var id: String = str(data_pilihan.get("id", ""))
	if id.is_empty() or str(data_slot.get("id", "")) != id:
		return false
	# Item non-stack ikut uid; item stack hanya sama jika rujukan data sama.
	# Dua slot jenis sama mesti kekal berasingan semasa klik/drag.
	if InventoriSusunRef.boleh_stack(id):
		return false
	var u1: String = DurabilityRef.uid(data_slot)
	var u2: String = DurabilityRef.uid(data_pilihan)
	if u1 != "" or u2 != "":
		return u1 != "" and u1 == u2
	return false

# Satu slot grid: ikon kecil di tengah dan jumlah di penjuru bawah kanan.
func _bina_slot(data: Dictionary, dari_simpanan: bool) -> SlotGrid:
	var slot := SlotGrid.new()
	slot.data = data
	slot.dari_simpanan = dari_simpanan
	# Highlight ditetapkan selepas grid dibina oleh _tandakan_slot_terpilih
	# supaya hanya satu slot tepat yang bertanda.
	slot.terpilih = false
	_hiaskan_slot(slot, false)

	var jidar := MarginContainer.new()
	jidar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for sisi in ["left", "top", "right", "bottom"]:
		jidar.add_theme_constant_override("margin_" + sisi, _jidar_ikon_slot())
	var ikon := TextureRect.new()
	ikon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tekstur = data.get("ikon")
	if tekstur is Texture2D:
		ikon.texture = tekstur
	jidar.add_child(ikon)
	slot.add_child(jidar)

	# Jumlah diletak di bucu kanan bawah slot. Label diletak dalam lapisan
	# penuh slot dan teksnya diratakan ke kanan bawah, jadi angka sentiasa
	# rapat pada bucu walaupun saiz slot berubah.
	var lapisan := Control.new()
	lapisan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(lapisan)

	var jumlah := Label.new()
	jumlah.text = str(int(data.get("kuantiti", 0)))
	jumlah.mouse_filter = Control.MOUSE_FILTER_IGNORE
	jumlah.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	jumlah.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	jumlah.add_theme_font_size_override("font_size", _saiz_fon_slot())
	jumlah.add_theme_color_override("font_outline_color", Color.BLACK)
	jumlah.add_theme_constant_override("outline_size", 2)
	lapisan.add_child(jumlah)
	# Label memenuhi lapisan slot dan teks dirapatkan ke kanan bawah, jadi
	# angka sentiasa berada di bucu kanan bawah slot.
	jumlah.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	DurabilityRef.pasang_penanda(slot, data)

	slot.tooltip_text = _nama_paparan_item(data)
	slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slot.gui_input.connect(_on_slot_gui_input.bind(slot))
	return slot

# Slot kosong: kotak gelap berbempel cyan; tekan untuk clear pilihan semasa.
func _bina_slot_kosong() -> SlotGrid:
	var slot := SlotGrid.new()
	_hiaskan_slot(slot)
	slot.mouse_filter = Control.MOUSE_FILTER_STOP
	slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slot.gui_input.connect(_on_slot_kosong_gui_input)
	return slot

func _on_slot_kosong_gui_input(event: InputEvent) -> void:
	var tekan: bool = (event is InputEventMouseButton
		and event.button_index == MOUSE_BUTTON_LEFT
		and event.pressed) \
		or (event is InputEventScreenTouch and event.pressed)
	if not tekan:
		return
	get_viewport().set_input_as_handled()
	_slot_tap_terakhir = null
	_masa_tap_terakhir = 0.0
	_kosongkan_keterangan()

func _hiaskan_slot(slot: SlotGrid, terpilih: bool = false) -> void:
	slot.custom_minimum_size = Vector2(_ukuran_slot, _ukuran_slot)
	var gaya := StyleBoxFlat.new()
	gaya.bg_color = WARNA_SLOT_TERPILIH if terpilih else WARNA_SLOT
	gaya.border_color = WARNA_BINGKAI_TERPILIH if terpilih else WARNA_BINGKAI_SLOT
	gaya.set_border_width_all(3 if terpilih else 1)
	gaya.set_corner_radius_all(3)
	gaya.set_content_margin_all(1.0)
	slot.add_theme_stylebox_override("panel", gaya)

# Tekan slot bermula di sini (menerusi emulasi mouse untuk sentuhan). Lepas
# dan gerakan diproses dalam _input supaya sentuhan asli pun dikenali.
func _on_slot_gui_input(event: InputEvent, slot: SlotGrid) -> void:
	var tekan: bool = (event is InputEventMouseButton
		and event.button_index == MOUSE_BUTTON_LEFT
		and event.pressed)
	if not tekan:
		return
	get_viewport().set_input_as_handled()
	_seret.tekan(slot, event.position)

# Tap didaftar pada lepas: tap kedua cepat pada slot sama = pindah 1 keping.
func _selesai_tekan(pos: Vector2) -> void:
	var slot = _seret.slot_ditekan
	var seret: bool = _seret.seret_aktif
	_seret.selesai()
	_lepas_seret_slot(slot, pos, seret)

func _lepas_seret_slot(slot, pos: Vector2, seret: bool) -> void:
	if not is_instance_valid(slot):
		return
	if seret:
		if _cuba_gabung_slot(slot, pos):
			return
		# Tindakan ikut grid sasaran yang sama dengan sorotan yang dipaparkan.
		var sasaran = _grid_sasaran_untuk(slot, pos)
		if sasaran == grid_simpanan:
			_simpan(slot.data)
		elif sasaran == grid_beg:
			_ambil(slot.data)
		return

	var masa := Time.get_ticks_msec() / 1000.0
	if _slot_tap_terakhir == slot and masa - _masa_tap_terakhir <= SELA_DOUBLE_TAP:
		_slot_tap_terakhir = null
		_masa_tap_terakhir = 0.0
		_pindah_satu(slot.data, slot.dari_simpanan)
		return
	_slot_tap_terakhir = slot
	_masa_tap_terakhir = masa
	_papar_keterangan(slot.data, slot.dari_simpanan, slot)

# Seret dari peti hanya boleh masuk beg dan sebaliknya, jadi grid asal tidak
# pernah disorot: pemain nampak terus di mana stack akan mendarat.
func _grid_sasaran_untuk(slot, pos: Vector2):
	if not is_instance_valid(slot):
		return null
	var sasaran = grid_beg if slot.dari_simpanan else grid_simpanan
	if not is_instance_valid(sasaran):
		return null
	var kotak: Rect2 = _kawasan_nampak(sasaran)
	if kotak.size.x <= 0.0 or kotak.size.y <= 0.0:
		return null
	if not kotak.has_point(pos):
		return null
	return sasaran

# Bahagian grid yang benar-benar kelihatan dalam ScrollContainer (grid tanpa
# had boleh lebih besar daripada kawasan skrol).
func _kawasan_nampak(grid) -> Rect2:
	var kotak: Rect2 = grid.get_global_rect()
	var skrol = scroll_simpanan if grid == grid_simpanan else scroll_beg
	if is_instance_valid(skrol):
		kotak = kotak.intersection(skrol.get_global_rect())
	return kotak

func _kawasan_sasaran_seret(slot, pos: Vector2) -> Rect2:
	var sasaran = _grid_sasaran_untuk(slot, pos)
	if sasaran == null:
		return Rect2()
	return _kawasan_nampak(sasaran)

## Cari slot grid (simpanan atau Player) di bawah pos lepas seret.
func _slot_sasaran_di_pos(pos: Vector2):
	for grid in [grid_simpanan, grid_beg]:
		if not is_instance_valid(grid) or not grid.is_visible_in_tree():
			continue
		var kawasan: Rect2 = _kawasan_nampak(grid)
		if kawasan.size.x <= 0.0 or kawasan.size.y <= 0.0 or not kawasan.has_point(pos):
			continue
		for anak in grid.get_children():
			if not (anak is SlotGrid) or not is_instance_valid(anak) or not anak.visible:
				continue
			if (anak as Control).get_global_rect().has_point(pos):
				var d = anak.data
				if typeof(d) == TYPE_DICTIONARY and not (d as Dictionary).is_empty():
					return anak
	return null

func _cuba_gabung_slot(slot, pos: Vector2) -> bool:
	if not is_instance_valid(slot):
		return false
	var sasaran_slot = _slot_sasaran_di_pos(pos)
	if sasaran_slot == null or sasaran_slot == slot:
		return false
	var sumber: Dictionary = slot.data if typeof(slot.data) == TYPE_DICTIONARY else {}
	var sasaran: Dictionary = sasaran_slot.data if typeof(sasaran_slot.data) == TYPE_DICTIONARY else {}
	if not InventoriSusunRef.boleh_gabung_entri(sumber, sasaran):
		return false
	return _gabung_slot(slot, sasaran_slot)

func _cari_entri_gabung(senarai: Array, data: Dictionary):
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and is_same(e, data):
			return e
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == str(data.get("id", "")) \
				and int(e.get("kuantiti", 0)) == int(data.get("kuantiti", 0)):
			return e
	return null

func _cari_indeks_entri_gabung(senarai: Array, data: Dictionary) -> int:
	for i in senarai.size():
		if typeof(senarai[i]) == TYPE_DICTIONARY and is_same(senarai[i], data):
			return i
	for i in senarai.size():
		if typeof(senarai[i]) == TYPE_DICTIONARY and str(senarai[i].get("id", "")) == str(data.get("id", "")) \
				and int(senarai[i].get("kuantiti", 0)) == int(data.get("kuantiti", 0)):
			return i
	return -1

func _buang_entri_gabung(senarai: Array, entri: Dictionary) -> void:
	for i in senarai.size():
		if typeof(senarai[i]) == TYPE_DICTIONARY and is_same(senarai[i], entri):
			senarai.remove_at(i)
			return

## Gabung stack dari slot ke slot sasaran yang id sama (SP tempatan atau MP
## melalui server). Lebihan akibat had berat kekal di slot sumber.
func _gabung_slot(slot, sasaran_slot) -> bool:
	var id_item: String = str(slot.data.get("id", ""))
	var inv = get_node_or_null("/root/InventoryManager")
	var sumber_dari_storan: bool = bool(slot.dari_simpanan)
	var sasaran_dari_storan: bool = bool(sasaran_slot.dari_simpanan)
	var sumber_tok: String = "storan" if sumber_dari_storan else "pemain"
	var sasaran_tok: String = "storan" if sasaran_dari_storan else "pemain"
	var senarai_s: Array = simpanan if sumber_dari_storan else (inv.senarai_barang if inv != null else [])
	var senarai_t: Array = simpanan if sasaran_dari_storan else (inv.senarai_barang if inv != null else [])
	var mentah_s = _cari_entri_gabung(senarai_s, slot.data)
	var mentah_t = _cari_entri_gabung(senarai_t, sasaran_slot.data)
	if mentah_s == null or mentah_t == null or is_same(mentah_s, mentah_t):
		return false
	if _pelanggan_multiplayer():
		var idx_s: int = _cari_indeks_entri_gabung(senarai_s, slot.data)
		var idx_t: int = _cari_indeks_entri_gabung(senarai_t, sasaran_slot.data)
		if idx_s < 0 or idx_t < 0:
			return false
		NetworkManager.send({
			"type": "inventori_gabung",
			"id": id_item,
			"sumber": sumber_tok, "sumber_indeks": idx_s,
			"sasaran": sasaran_tok, "sasaran_indeks": idx_t,
			"x": global_position.x, "y": global_position.y,
		})
		Sfx.mainkan("klik", -8.0)
		return true
	var sumber: Dictionary = mentah_s
	var sasaran: Dictionary = mentah_t
	var diminta: int = int(sumber.get("kuantiti", 0))
	var jumlah: int = diminta
	if sumber_tok != sasaran_tok and sasaran_tok == "pemain":
		jumlah = _kuantiti_ikut_berat_pemain(id_item, diminta)
	if jumlah < 0:
		jumlah = 0
	if jumlah <= 0:
		return true
	var berhenti: bool = sasaran_tok == "storan"
	var dalam_sebelum: bool = _dalam_pindah
	_dalam_pindah = true
	var pindah: int = InventoriSusunRef.gabung_ke_entri(sumber, sasaran, jumlah, berhenti)
	if pindah > 0 and int(sumber.get("kuantiti", 0)) <= 0:
		_buang_entri_gabung(senarai_s, sumber)
	if pindah > 0 and (sumber_tok == "pemain" or sasaran_tok == "pemain") and inv != null \
			and inv.has_method("kemas_kini_selepas_batch"):
		inv.call("kemas_kini_selepas_batch")
	_dalam_pindah = dalam_sebelum
	Sfx.mainkan("klik", -8.0)
	_kemas_kini_senarai()
	return true

func _mula_seret() -> void:
	_seret.mula()

# Lepas atau batal seretan: keadaan dan semua bantuan visual dikosongkan.
# Dipanggil juga bila menu ditutup supaya ikon tidak tertinggal di skrin.
func _selesai_seret() -> void:
	_seret.selesai()

# Ruang Description bersaiz tetap: ikon besar, nama dan butiran. Kandungan
# berubah ikut barang tetapi tinggi ruang tidak, jadi grid tidak mengecil atau
# membesar bila sesuatu slot ditekan.
func _teks_butiran(data: Dictionary) -> String:
	var teks := "%d units" % int(data.get("kuantiti", 0))
	if StatusPemainRef.adalah_makanan_bertimer(str(data.get("id", ""))):
		var baki: String = StatusPemainRef.teks_baki_masa(data)
		if baki != "":
			teks += " - Expires in %s" % baki
	teks += DurabilityRef.teks_butiran(data)
	return teks

func _kemas_kini_teks_keterangan(data: Dictionary) -> void:
	kira_kemas_teks += 1
	if is_instance_valid(label_butiran):
		var teks: String = _teks_butiran(data)
		if label_butiran.text != teks:
			label_butiran.text = teks
	var maklumat := StatusPemainRef.teks_maklumat_item_bbcode(data)
	if is_instance_valid(label_maklumat):
		if label_maklumat.text != maklumat:
			label_maklumat.text = maklumat
		var tunjuk: bool = maklumat != ""
		if label_maklumat.visible != tunjuk:
			label_maklumat.visible = tunjuk

func _kemas_kini_timer_keterangan() -> void:
	if _id_keterangan.is_empty() or not is_instance_valid(label_butiran):
		return
	# Hanya makanan bertimer yang teksnya berubah ikut masa; item lain kekal
	# sama sehingga data berubah (dikemas kini oleh _segarkan_keterangan).
	if not StatusPemainRef.adalah_makanan_bertimer(_id_keterangan):
		return
	var data = _cari_data_keterangan(_dari_simpanan_keterangan)
	if data == null:
		return
	_kemas_kini_teks_keterangan(data)

func _papar_keterangan(data: Dictionary, dari_simpanan: bool, slot_asal = null) -> void:
	_id_keterangan = str(data.get("id", ""))
	_uid_keterangan = DurabilityRef.uid(data)
	_dari_simpanan_keterangan = dari_simpanan
	_data_keterangan = data
	var ikon = data.get("ikon")
	if is_instance_valid(ikon_keterangan):
		ikon_keterangan.texture = ikon if ikon is Texture2D else null
	if is_instance_valid(label_nama):
		label_nama.text = _nama_paparan_item(data)
	_kemas_kini_teks_keterangan(data)
	_tandakan_slot_terpilih(data, dari_simpanan, slot_asal)
	_kemas_kini_butang_drop()

## Cari satu slot sahaja untuk data yang dipilih (tanpa slot klik).
func _cari_slot_untuk_data(data: Dictionary, dari_simpanan: bool, slot_asal = null) -> SlotGrid:
	if slot_asal is SlotGrid and is_instance_valid(slot_asal):
		return slot_asal as SlotGrid
	if data.is_empty():
		return null
	# Kekalkan slot tepat yang masih wujud dalam grid selepas segar semula.
	if is_instance_valid(_slot_terpilih) and _slot_terpilih.is_inside_tree() \
			and _slot_terpilih.get_parent() != null \
			and _slot_terpilih.dari_simpanan == dari_simpanan \
			and _slot_sama(_slot_terpilih.data, data):
		return _slot_terpilih
	for grid in [grid_simpanan, grid_beg]:
		if not is_instance_valid(grid):
			continue
		for anak in grid.get_children():
			if not (anak is SlotGrid):
				continue
			var s := anak as SlotGrid
			if s.dari_simpanan == dari_simpanan and is_same(s.data, data):
				return s
	for grid in [grid_simpanan, grid_beg]:
		if not is_instance_valid(grid):
			continue
		for anak in grid.get_children():
			if not (anak is SlotGrid):
				continue
			var s := anak as SlotGrid
			if s.dari_simpanan == dari_simpanan and _slot_sama(s.data, data):
				return s
	return null

func _tandakan_slot_terpilih(data: Dictionary, dari_simpanan: bool, slot_asal = null) -> void:
	var slot_pilih: SlotGrid = _cari_slot_untuk_data(data, dari_simpanan, slot_asal)
	_slot_terpilih = slot_pilih
	for grid in [grid_simpanan, grid_beg]:
		if not is_instance_valid(grid):
			continue
		for anak in grid.get_children():
			if not (anak is SlotGrid):
				continue
			var s := anak as SlotGrid
			var sama: bool = s == slot_pilih
			s.terpilih = sama
			_hiaskan_slot(s, sama)

func _kemas_kini_butang_drop() -> void:
	var tunjuk: bool = not _id_keterangan.is_empty() \
		and _cari_data_keterangan(_dari_simpanan_keterangan) != null
	# Use hanya untuk item dari grid Player (bawah), bukan grid Storage (atas):
	# makanan/minuman atau pasang/tanggal equipment (sama seperti Player/Ship
	# Inventory). Butang kekal disabled bila item tidak boleh digunakan.
	var pemain := _pemain_equipment()
	var slot_aurora: String = EquipAuroraRef.slot_untuk_id(_id_keterangan)
	var aurora_terpilih: bool = not _dari_simpanan_keterangan and slot_aurora != ""
	var boleh_use: bool = tunjuk and not _dari_simpanan_keterangan \
		and (StatusPemainRef.boleh_dimakan(_id_keterangan) or aurora_terpilih)
	# Butang sentiasa kelihatan seperti panel Player/Ship: hanya disabled
	# berubah ikut pilihan semasa, bukan keterlihatan.
	if is_instance_valid(butang_use):
		butang_use.visible = true
		if aurora_terpilih:
			butang_use.text = "Unequip" if EquipAuroraRef.slot_aktif(pemain, slot_aurora) else "Equip"
		else:
			butang_use.text = "Use"
		butang_use.disabled = not boleh_use
	if is_instance_valid(butang_drop):
		butang_drop.visible = true
		butang_drop.disabled = not tunjuk
	if is_instance_valid(butang_drop_semua):
		butang_drop_semua.visible = true
		butang_drop_semua.disabled = not tunjuk

# Kemas kini Description untuk barang yang sama selepas barang berpindah:
# jumlah terbaru dipaparkan dan ruang hanya dikosongkan bila barang itu sudah
# tiada di kedua-dua belah.
func _segarkan_keterangan() -> void:
	if _id_keterangan.is_empty():
		_tandakan_slot_terpilih({}, false)
		return
	var data = _cari_data_keterangan(_dari_simpanan_keterangan)
	if data != null:
		_papar_keterangan(data, _dari_simpanan_keterangan)
		return
	data = _cari_data_keterangan(not _dari_simpanan_keterangan)
	if data != null:
		_papar_keterangan(data, not _dari_simpanan_keterangan)
		return
	_kosongkan_keterangan()

func _data_masih_ada(data: Dictionary, dari_simpanan: bool) -> bool:
	if data.is_empty():
		return false
	var u_data: String = DurabilityRef.uid(data)
	if dari_simpanan:
		for entri in simpanan:
			if typeof(entri) != TYPE_DICTIONARY or int(entri.get("kuantiti", 0)) <= 0:
				continue
			if is_same(entri, data) or (u_data != "" and DurabilityRef.uid(entri) == u_data):
				return true
		return false
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return false
	for barang in inv.senarai_barang:
		if typeof(barang) != TYPE_DICTIONARY or int(barang.get("kuantiti", 0)) <= 0:
			continue
		if is_same(barang, data) or (u_data != "" and DurabilityRef.uid(barang) == u_data):
			return true
	return false

# Data barang yang dipaparkan, dicari di peti atau di beg (null jika tiada).
func _cari_data_keterangan(dari_simpanan: bool):
	if dari_simpanan:
		if _dari_simpanan_keterangan and _data_masih_ada(_data_keterangan, true):
			return _data_keterangan
		if _uid_keterangan != "":
			for entri_u in simpanan:
				if typeof(entri_u) == TYPE_DICTIONARY and DurabilityRef.uid(entri_u) == _uid_keterangan \
						and str(entri_u.get("id", "")) == _id_keterangan and int(entri_u.get("kuantiti", 0)) > 0:
					return entri_u
		var entri = _cari_entri(_id_keterangan)
		if entri != null and int(entri.get("kuantiti", 0)) > 0:
			return entri
		return null
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return null
	if not _dari_simpanan_keterangan and _data_masih_ada(_data_keterangan, false):
		return _data_keterangan
	if _uid_keterangan != "":
		for barang_u in inv.senarai_barang:
			if typeof(barang_u) == TYPE_DICTIONARY and DurabilityRef.uid(barang_u) == _uid_keterangan \
					and str(barang_u.get("id", "")) == _id_keterangan and int(barang_u.get("kuantiti", 0)) > 0:
				return barang_u
	for barang in inv.senarai_barang:
		if typeof(barang) == TYPE_DICTIONARY \
				and str(barang.get("id", "")) == _id_keterangan \
				and int(barang.get("kuantiti", 0)) > 0:
			return barang
	return null

func _kosongkan_keterangan() -> void:
	_id_keterangan = ""
	_uid_keterangan = ""
	_data_keterangan = {}
	if is_instance_valid(ikon_keterangan):
		ikon_keterangan.texture = null
	if is_instance_valid(label_nama):
		label_nama.text = TEKS_KETERANGAN_KOSONG
	if is_instance_valid(label_butiran):
		label_butiran.text = ""
	if is_instance_valid(label_maklumat):
		label_maklumat.text = ""
		label_maklumat.visible = false
	_tandakan_slot_terpilih({}, false)
	_kemas_kini_butang_drop()

# ==========================================================
# SPLIT HALF
# ==========================================================
func _on_belah_half_pressed() -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	_belah_separuh()

func _cari_indeks_raw_belah(senarai: Array, data: Dictionary) -> int:
	for i in senarai.size():
		if typeof(senarai[i]) == TYPE_DICTIONARY and is_same(senarai[i], data):
			return i
	for i in senarai.size():
		if typeof(senarai[i]) != TYPE_DICTIONARY:
			continue
		var e: Dictionary = senarai[i]
		if str(e.get("id", "")) == str(data.get("id", "")) \
				and int(e.get("kuantiti", 0)) == int(data.get("kuantiti", 0)):
			return i
	return -1

## Split separuh item terpilih (grid Storage atau Player). Tiada tindakan jika
## item non-stack/1 unit atau tiada slot kosong pada halaman semasa.
func _belah_separuh() -> bool:
	if _id_keterangan.is_empty():
		return false
	var data_var = _cari_data_keterangan(_dari_simpanan_keterangan)
	if not (data_var is Dictionary):
		return false
	var data: Dictionary = data_var
	if not InventoriSusunRef.boleh_belah(data):
		return false
	var id_item: String = str(data.get("id", ""))
	var jumlah: int = int(data.get("kuantiti", 0))
	var dari_storan: bool = _dari_simpanan_keterangan
	var raw: Array = []
	var indeks: int = -1
	if dari_storan:
		# Tiada had entri: halaman penuh masih ada slot di halaman seterusnya.
		raw = simpanan
		indeks = _cari_indeks_raw_belah(raw, data)
	else:
		var inv = get_node_or_null("/root/InventoryManager")
		if inv == null:
			return false
		var senarai = inv.get("senarai_barang")
		if typeof(senarai) != TYPE_ARRAY:
			return false
		raw = senarai
		indeks = _cari_indeks_raw_belah(raw, data)
	if indeks < 0:
		return false
	if _pelanggan_multiplayer():
		NetworkManager.send({
			"type": "storage_aksi",
			"x": global_position.x, "y": global_position.y,
			"aksi": "belah",
			"sumber": "simpanan" if dari_storan else "pemain",
			"id": id_item, "indeks": indeks, "jumlah": jumlah,
		})
		Sfx.mainkan("klik", -8.0)
		return true
	_dalam_pindah = true
	var hasil: Dictionary = InventoriSusunRef.belah_entri(raw, indeks)
	if hasil.is_empty():
		_dalam_pindah = false
		return false
	if not dari_storan:
		var inv2 = get_node_or_null("/root/InventoryManager")
		if inv2 != null and inv2.has_method("kemas_kini_selepas_batch"):
			inv2.call("kemas_kini_selepas_batch")
	_dalam_pindah = false
	Sfx.mainkan("klik", -8.0)
	_kemas_kini_senarai()
	return true

# ==========================================================
# 🌐 MULTIPLAYER (server-authoritative)
# ==========================================================
# Peti dalam multiplayer dimiliki server: papar kandungan yang dihantar server,
# dan hantar tindakan pindah barang kepada server untuk disahkan.
func _pelanggan_multiplayer() -> bool:
	return NetworkManager.aktif and not NetworkManager.mod_server and bool(get_meta("server_spawned", false))

## Had berat pemain (100): bilangan unit yang muat dalam baki berat pemain.
func _kuantiti_ikut_berat_pemain(id: String, diminta: int) -> int:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return 0
	var senarai = inv.get("senarai_barang")
	var berat_p: float = StatusPemainRef.berat_senarai(
		senarai if typeof(senarai) == TYPE_ARRAY else [])
	return StatusPemainRef.kuantiti_ikut_baki_berat(
		berat_p, StatusPemainRef.HAD_BERAT_PEMAIN, id, diminta)

func _hantar_aksi_storan(aksi: String, id_barang: String, jumlah: int, drag: bool = false,
		indeks: int = -1, durability: int = -1, uid_item: String = "") -> void:
	if id_barang.is_empty():
		return
	var mesej := {
		"type": "storage_aksi",
		"x": global_position.x,
		"y": global_position.y,
		"aksi": aksi,
		"id": id_barang,
		"jumlah": jumlah,
		"drag": drag,
	}
	if indeks >= 0:
		mesej["indeks"] = indeks
	if durability >= 0 and DurabilityRef.ada(id_barang):
		mesej["durability"] = durability
	if uid_item != "" and DurabilityRef.ada(id_barang):
		mesej["uid"] = uid_item
	NetworkManager.send(mesej)
	# Bunyi sama seperti laluan SP selepas pindahan berjaya.
	Sfx.mainkan("klik", -8.0)

# Terapkan kandungan peti rasmi daripada server (mesej kesan storage_state).
func pakai_keadaan_storan(senarai_mentah) -> void:
	var senarai: Array = senarai_mentah if typeof(senarai_mentah) == TYPE_ARRAY else []
	pakai_data_simpanan_tambahan({"simpanan_storan": senarai})

# ==========================================================
# 🔗 API BAHAN UNTUK SISTEM BINA / BAIKI / CRAFT
# ==========================================================
# Bilangan satu jenis bahan yang ada dalam peti.
func bilangan_storan(id_barang: String) -> int:
	var jumlah := 0
	for entri in simpanan:
		if str(entri.get("id", "")) == id_barang:
			jumlah += int(entri.get("kuantiti", 0))
	return jumlah

# Ambil sehingga `banyak` keping dari peti (bukan 1-1). Pulangkan bilangan
# yang benar-benar diambil supaya pemanggil tahu bakinya.
func ambil_storan(id_barang: String, banyak: int) -> int:
	if banyak <= 0:
		return 0
	var entri = _cari_entri(id_barang)
	if entri == null:
		return 0
	var ada: int = int(entri.get("kuantiti", 0))
	var ambil: int = mini(ada, banyak)
	if ambil <= 0:
		return 0
	entri.set("kuantiti", ada - ambil)
	StatusPemainRef.potong_tamat(entri, ambil)
	if int(entri.get("kuantiti", 0)) <= 0:
		simpanan.erase(entri)
	# Menu peti mungkin sedang dibuka: isinya perlu dikemas kini.
	if menu_ui != null and menu_ui.visible and not _seret_aktif:
		_kemas_kini_senarai()
	return ambil

# Entri simpanan untuk satu id barang (null jika belum ada).
func _cari_entri(id: String):
	for entri in simpanan:
		if str(entri.get("id", "")) == id:
			return entri
	return null

# ==========================================================
# 📥 PINDAH BARANG (1 KEPING / SEMUA STACK)
# ==========================================================
# Pindah SATU keping: peti -> beg (dari_simpanan) atau beg -> peti.
## Buang satu unit tepat dari beg pemain (kekalkan durability yang dipilih).
func _buang_data_inv(data: Dictionary, id: String) -> bool:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null or id.is_empty():
		return false
	if not InventoriSusunRef.boleh_stack(id):
		var arr = inv.get("senarai_barang")
		if typeof(arr) == TYPE_ARRAY:
			DurabilityRef.pastikan_uid_senarai(arr)
			var idx: int = DurabilityRef.cari_indeks_identiti(arr, data)
			if idx >= 0 and str((arr as Array)[idx].get("id", "")) == id:
				var uid_e: String = DurabilityRef.uid((arr as Array)[idx])
				if _pelanggan_multiplayer():
					if uid_e != "":
						NetworkManager.inventori_buang(id, 1, uid_e)
						return true
				else:
					(arr as Array).remove_at(idx)
					inv.inventory_dikemaskini.emit()
					return true
		return false
	return bool(inv.tolak_item(id, 1))

func _pindah_satu(data: Dictionary, dari_simpanan: bool) -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	var inv = get_node_or_null("/root/InventoryManager")
	var id := str(data.get("id", ""))
	if id.is_empty():
		return
	# Multiplayer: peti milik server. Hantar permintaan dan tunggu state rasmi.
	if _pelanggan_multiplayer():
		var dura_p: int = DurabilityRef.nilai(data) if (DurabilityRef.ada(id) and typeof(data) == TYPE_DICTIONARY) else -1
		var uid_p: String = DurabilityRef.uid(data) if (DurabilityRef.ada(id) and typeof(data) == TYPE_DICTIONARY) else ""
		_hantar_aksi_storan("ambil" if dari_simpanan else "simpan", id, 1, false, -1, dura_p, uid_p)
		return
	if inv == null:
		return

	_dalam_pindah = true
	if dari_simpanan:
		var entri = _cari_entri_untuk(data, id)
		if entri == null or _kuantiti_ikut_berat_pemain(id, 1) <= 0:
			_dalam_pindah = false
			return
		var masa_keluar: Array = StatusPemainRef.salin_tamat(entri, 1)
		inv.tambah_item(DurabilityRef.salin_dura(entri, {
			"id": id,
			"nama": str(entri.get("nama", "Item")),
			"ikon": entri.get("ikon"),
			"scene_path": str(entri.get("scene_path", "")),
			"masa_tamat": masa_keluar,
		}), true)
		entri.set("kuantiti", int(entri.get("kuantiti", 0)) - 1)
		StatusPemainRef.potong_tamat(entri, 1)
		if int(entri.get("kuantiti", 0)) <= 0:
			simpanan.erase(entri)
		inv.kemas_kini_selepas_batch()
	else:
		var masa_masuk: Array = inv.masa_tamat_untuk(id, 1) if inv.has_method("masa_tamat_untuk") else []
		if not _buang_data_inv(data, id):
			_dalam_pindah = false
			return
		if not InventoriSusunRef.boleh_stack(id):
			var baru := DurabilityRef.salin_dura(data, {
				"id": id,
				"nama": str(data.get("nama", "Item")),
				"ikon": data.get("ikon"),
				"ikon_path": _laluan_ikon(data.get("ikon")),
				"scene_path": str(data.get("scene_path", "")),
				"kuantiti": 1,
			})
			simpanan.append(baru)
		else:
			var entri = _cari_entri(id)
			if entri == null:
				entri = {
					"id": id,
					"nama": str(data.get("nama", "Item")),
					"ikon": data.get("ikon"),
					"ikon_path": _laluan_ikon(data.get("ikon")),
					"scene_path": str(data.get("scene_path", "")),
					"kuantiti": 0,
				}
				simpanan.append(entri)
			entri.set("kuantiti", int(entri.get("kuantiti", 0)) + 1)
			StatusPemainRef.tambah_tamat(entri, 1, masa_masuk, -1.0, true)
	_dalam_pindah = false

	Sfx.mainkan("klik", -8.0)
	_kemas_kini_senarai()

## Terima sama ada id ringkas (String, maksud semua unit jenis itu) atau data
## slot (Dictionary, bawa kuantiti slot untuk item non-stack).
func _id_dan_kuantiti_slot(data) -> Array:
	if typeof(data) == TYPE_DICTIONARY:
		return [str(data.get("id", "")), int(data.get("kuantiti", -1))]
	return [str(data), -1]

func _cari_entri_untuk(data, id: String):
	if typeof(data) == TYPE_DICTIONARY and not InventoriSusunRef.boleh_stack(id):
		DurabilityRef.pastikan_uid_senarai(simpanan)
		var idx: int = DurabilityRef.cari_indeks_identiti(simpanan, data)
		if idx >= 0 and int((simpanan as Array)[idx].get("kuantiti", 0)) > 0 \
				and str((simpanan as Array)[idx].get("id", "")) == id:
			return simpanan[idx]
		return null
	return _cari_entri(id)

# Masukkan kepingan satu jenis barang dari beg ke dalam peti (seret stack).
# Item non-stack: drag hanya bawa unit dari slot itu; Up/Down pindah semua.
# Stack berbilang (hasil Split Half): drag hanya bawa kuantiti stack dipilih.
# Barang dalam peti dianggap dipindahkan sepenuhnya: beg tidak menyimpan salinan.
func _simpan(data, sebagai_seret: bool = true) -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	var inv = get_node_or_null("/root/InventoryManager")
	var pasangan: Array = _id_dan_kuantiti_slot(data)
	var id: String = str(pasangan[0])
	var kuantiti_slot: int = int(pasangan[1])
	if id.is_empty():
		return
	var boleh_stack: bool = InventoriSusunRef.boleh_stack(id)
	var data_dict: Dictionary = data if typeof(data) == TYPE_DICTIONARY else {}
	var senarai_p_var = inv.get("senarai_barang") if inv != null else []
	var senarai_p: Array = senarai_p_var if typeof(senarai_p_var) == TYPE_ARRAY else []
	var ada_total: int = int(inv.bilangan_item(id)) if inv != null else 0
	var stack_berbilang: bool = boleh_stack and sebagai_seret and inv != null \
		and InventoriSusunRef.ada_banyak_stack(senarai_p, id) and kuantiti_slot > 0
	# Multiplayer: stack biasa dihantar -1; drag non-stack atau Split Half hantar
	# kuantiti tepat bersama indeks entri supaya server tolak stack yang dipilih.
	if _pelanggan_multiplayer():
		var jumlah_mp: int = -1
		if not boleh_stack and not data_dict.is_empty():
			jumlah_mp = 1
		elif stack_berbilang:
			jumlah_mp = clampi(kuantiti_slot, 1, maxi(ada_total, 1))
		var indeks_mp: int = InventoriSusunRef.cari_indeks_entri(senarai_p, data_dict) if stack_berbilang else -1
		var dura_mp: int = DurabilityRef.nilai(data_dict) if (DurabilityRef.ada(id) and not data_dict.is_empty()) else -1
		var uid_mp: String = DurabilityRef.uid(data_dict) if (DurabilityRef.ada(id) and not data_dict.is_empty()) else ""
		_hantar_aksi_storan("simpan", id, jumlah_mp, sebagai_seret, indeks_mp, dura_mp, uid_mp)
		return
	if inv == null:
		return
	if ada_total <= 0:
		return
	var pindah: int = ada_total
	if stack_berbilang:
		pindah = mini(kuantiti_slot, ada_total)
	elif not boleh_stack:
		pindah = 1 if not data_dict.is_empty() else ada_total

	var indeks_src: int = InventoriSusunRef.cari_indeks_entri(senarai_p, data_dict) if stack_berbilang else -1
	# Data barang diambil dari beg supaya ikon dan scene_path boleh disimpan.
	var sumber: Dictionary = {}
	if stack_berbilang and indeks_src >= 0 and indeks_src < senarai_p.size():
		sumber = senarai_p[indeks_src]
	DurabilityRef.pastikan_uid_senarai(senarai_p)
	if sumber.is_empty() and not boleh_stack and not data_dict.is_empty():
		for barang in inv.senarai_barang:
			if typeof(barang) == TYPE_DICTIONARY and is_same(barang, data_dict):
				sumber = barang
				break
		if sumber.is_empty():
			var idx_src_u: int = DurabilityRef.cari_indeks_identiti(senarai_p, data_dict)
			if idx_src_u >= 0:
				sumber = senarai_p[idx_src_u]
	if sumber.is_empty():
		for barang in inv.senarai_barang:
			if typeof(barang) == TYPE_DICTIONARY and str(barang.get("id", "")) == id:
				sumber = barang
				break
	if sumber.is_empty():
		return

	var masa_masuk2: Array = StatusPemainRef.salin_tamat(sumber, pindah) \
		if stack_berbilang else (inv.masa_tamat_untuk(id, pindah) if inv.has_method("masa_tamat_untuk") else [])
	_dalam_pindah = true
	if stack_berbilang and indeks_src >= 0 and indeks_src < senarai_p.size():
		if InventoriSusunRef.tolak_entri_kuantiti(senarai_p, indeks_src, pindah) <= 0:
			_dalam_pindah = false
			return
		if inv.has_signal("inventory_dikemaskini"):
			inv.emit_signal("inventory_dikemaskini")
	elif not boleh_stack and not data_dict.is_empty():
		if not _buang_data_inv(data_dict, id):
			_dalam_pindah = false
			return
	elif not inv.tolak_item(id, pindah):
		_dalam_pindah = false
		return
	if not boleh_stack:
		for i in pindah:
			simpanan.append(DurabilityRef.salin_dura(sumber, {
				"id": id,
				"nama": str(sumber.get("nama", "Item")),
				"ikon": sumber.get("ikon"),
				"ikon_path": _laluan_ikon(sumber.get("ikon")),
				"scene_path": str(sumber.get("scene_path", "")),
				"kuantiti": 1,
			}))
	else:
		var entri = _cari_entri(id)
		if entri == null:
			entri = {
				"id": id,
				"nama": str(sumber.get("nama", "Item")),
				"ikon": sumber.get("ikon"),
				"ikon_path": _laluan_ikon(sumber.get("ikon")),
				"scene_path": str(sumber.get("scene_path", "")),
				"kuantiti": 0,
			}
			simpanan.append(entri)
		entri.set("kuantiti", int(entri.get("kuantiti", 0)) + pindah)
		StatusPemainRef.tambah_tamat(entri, pindah, masa_masuk2, -1.0, true)
	DurabilityRef.pastikan_uid_senarai(simpanan)
	_dalam_pindah = false
	SkillRef.catat_tempatan("carry", maxi(pindah, 1))
	Sfx.mainkan("klik", -8.0)
	_kemas_kini_senarai()

# Ambil semula kepingan satu jenis barang dari peti ke beg (seret stack).
# Item non-stack: drag hanya ambil unit dari slot itu; Down pindah semua.
# Stack berbilang (hasil Split Half): drag hanya ambil kuantiti stack dipilih.
func _ambil(data, sebagai_seret: bool = true) -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	var inv = get_node_or_null("/root/InventoryManager")
	var pasangan: Array = _id_dan_kuantiti_slot(data)
	var id: String = str(pasangan[0])
	var kuantiti_slot: int = int(pasangan[1])
	if id.is_empty():
		return
	var boleh_stack: bool = InventoriSusunRef.boleh_stack(id)
	var data_dict: Dictionary = data if typeof(data) == TYPE_DICTIONARY else {}
	var senarai_s: Array = simpanan
	var stack_berbilang: bool = boleh_stack and sebagai_seret \
		and InventoriSusunRef.ada_banyak_stack(senarai_s, id) and kuantiti_slot > 0
	# Multiplayer: stack biasa dihantar -1; drag non-stack atau Split Half hantar
	# kuantiti tepat bersama indeks entri supaya server ambil stack yang dipilih.
	if _pelanggan_multiplayer():
		var jumlah_mp: int = -1
		if not boleh_stack and not data_dict.is_empty():
			jumlah_mp = 1
		elif stack_berbilang:
			jumlah_mp = maxi(kuantiti_slot, 1)
		var indeks_mp: int = InventoriSusunRef.cari_indeks_entri(senarai_s, data_dict) if stack_berbilang else -1
		var dura_mp: int = DurabilityRef.nilai(data_dict) if (DurabilityRef.ada(id) and not data_dict.is_empty()) else -1
		var uid_mp: String = DurabilityRef.uid(data_dict) if (DurabilityRef.ada(id) and not data_dict.is_empty()) else ""
		_hantar_aksi_storan("ambil", id, jumlah_mp, sebagai_seret, indeks_mp, dura_mp, uid_mp)
		return
	if inv == null:
		return
	var indeks_src: int = InventoriSusunRef.cari_indeks_entri(senarai_s, data_dict) if stack_berbilang else -1
	var entri = senarai_s[indeks_src] if (indeks_src >= 0 and indeks_src < senarai_s.size()) \
		else _cari_entri_untuk(data, id)
	if entri == null:
		return
	var jumlah_ada: int = int(entri.get("kuantiti", 0))
	if boleh_stack:
		jumlah_ada = bilangan_storan(id)
	if jumlah_ada <= 0:
		return
	var diminta: int = jumlah_ada
	if stack_berbilang:
		diminta = mini(kuantiti_slot, int(entri.get("kuantiti", 0)))
	elif not boleh_stack and sebagai_seret and kuantiti_slot > 0:
		diminta = mini(kuantiti_slot, jumlah_ada)
	if diminta <= 0:
		return
	var banyak: int = _kuantiti_ikut_berat_pemain(id, diminta)
	if banyak <= 0:
		return
	var masa_ambil: Array = StatusPemainRef.salin_tamat(entri, banyak)
	_dalam_pindah = true
	# tambah_item menambah 1 keping setiap panggilan, jadi diulang.
	for i in banyak:
		var satu_masa: Array = []
		if i < masa_ambil.size():
			satu_masa.append(masa_ambil[i])
		inv.tambah_item(DurabilityRef.salin_dura(entri, {
			"id": id,
			"nama": str(entri.get("nama", "Item")),
			"ikon": entri.get("ikon"),
			"scene_path": str(entri.get("scene_path", "")),
			"masa_tamat": satu_masa,
		}), true)
	if banyak > 0:
		inv.kemas_kini_selepas_batch()
		SkillRef.catat_tempatan("carry", banyak)
	var baki_ambil: int = banyak
	if stack_berbilang and indeks_src >= 0 and indeks_src < senarai_s.size() \
			and is_same(senarai_s[indeks_src], entri):
		baki_ambil -= InventoriSusunRef.tolak_entri_kuantiti(senarai_s, indeks_src, baki_ambil)
	if not boleh_stack and baki_ambil > 0:
		for i_s in range(simpanan.size() - 1, -1, -1):
			if not is_same(simpanan[i_s], entri):
				continue
			var ada_e: int = int(entri.get("kuantiti", 0))
			var ambil_e: int = mini(ada_e, baki_ambil)
			entri.set("kuantiti", ada_e - ambil_e)
			StatusPemainRef.potong_tamat(entri, ambil_e)
			if int(entri.get("kuantiti", 0)) <= 0:
				simpanan.remove_at(i_s)
			baki_ambil -= ambil_e
			break
	for i in range(simpanan.size() - 1, -1, -1):
		if baki_ambil <= 0:
			break
		var e_s: Dictionary = simpanan[i]
		if str(e_s.get("id", "")) != id:
			continue
		var ada_s: int = int(e_s.get("kuantiti", 0))
		var ambil_s: int = mini(ada_s, baki_ambil)
		if ambil_s <= 0:
			continue
		e_s.set("kuantiti", ada_s - ambil_s)
		StatusPemainRef.potong_tamat(e_s, ambil_s)
		baki_ambil -= ambil_s
		if int(e_s.get("kuantiti", 0)) <= 0:
			simpanan.remove_at(i)
	_dalam_pindah = false
	Sfx.mainkan("klik", -8.0)
	_kemas_kini_senarai()

# ==========================================================
# PART 13: UP/DOWN SEMUA, DROP/DROP ALL
# ==========================================================
## Up: pindah SEMUA item daripada pemain ke peti.
func _naik_semua() -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	var id_senarai: Array = []
	var entri_nonstack: Array = []
	for e in inv.senarai_barang:
		if typeof(e) == TYPE_DICTIONARY and int(e.get("kuantiti", 0)) > 0:
			var id_e := str(e.get("id", ""))
			if id_e.is_empty() or _id_dilindungi(id_e):
				continue
			if InventoriSusunRef.boleh_stack(id_e):
				if not id_senarai.has(id_e):
					id_senarai.append(id_e)
			else:
				entri_nonstack.append(e)
	if _pelanggan_multiplayer():
		for e in entri_nonstack:
			var id_n := str(e.get("id", ""))
			_hantar_aksi_storan("simpan", id_n, 1, false, -1, DurabilityRef.nilai(e), DurabilityRef.uid(e))
		for id in id_senarai:
			_hantar_aksi_storan("simpan", id, -1, false)
		return
	for e in entri_nonstack:
		_simpan(e, false)
	for id in id_senarai:
		_simpan(id, false)

## Down: pindah SEMUA item daripada peti ke pemain.
func _turun_semua() -> void:
	if _pelanggan_multiplayer():
		var id_mp: Array = []
		var entri_mp: Array = []
		for e in simpanan:
			if int(e.get("kuantiti", 0)) > 0:
				var id_m := str(e.get("id", ""))
				if id_m.is_empty() or _id_dilindungi(id_m):
					continue
				if InventoriSusunRef.boleh_stack(id_m):
					if not id_mp.has(id_m):
						id_mp.append(id_m)
				else:
					entri_mp.append(e)
		for e in entri_mp:
			var id_n := str(e.get("id", ""))
			_hantar_aksi_storan("ambil", id_n, 1, false, -1, DurabilityRef.nilai(e), DurabilityRef.uid(e))
		for id in id_mp:
			_hantar_aksi_storan("ambil", id, -1, false)
		return
	var id_senarai: Array = []
	var entri_senarai: Array = []
	for e in simpanan.duplicate():
		if typeof(e) != TYPE_DICTIONARY or int(e.get("kuantiti", 0)) <= 0:
			continue
		var id_s := str(e.get("id", ""))
		if id_s.is_empty() or _id_dilindungi(id_s):
			continue
		if InventoriSusunRef.boleh_stack(id_s):
			if not id_senarai.has(id_s):
				id_senarai.append(id_s)
		else:
			entri_senarai.append(e)
	for e in entri_senarai:
		_ambil(e, false)
	for id in id_senarai:
		_ambil(id, false)

func _pemain_untuk_drop() -> Node2D:
	if not is_inside_tree():
		return null
	var pertama: Node2D = null
	for nod in get_tree().get_nodes_in_group("Player"):
		if nod == null or not is_instance_valid(nod) or not (nod is Node2D) or nod.is_queued_for_deletion():
			continue
		if bool(nod.get_meta("local", false)) or not NetworkManager.aktif:
			return nod as Node2D
		if pertama == null:
			pertama = nod as Node2D
	return pertama

func _posisi_pemain_untuk_drop() -> Vector2:
	var pemain := _pemain_untuk_drop()
	if pemain != null:
		return pemain.global_position
	return global_position

func _ibu_beg_untuk_drop() -> Node:
	if is_inside_tree() and get_tree().current_scene != null:
		return get_tree().current_scene
	return get_parent()

## Butang Use: makan/minum item makanan atau air yang dipilih dari grid
## Player (SP & MP). Item dari grid Storage tidak boleh di-Use.
func _on_use_pressed() -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	if _id_keterangan.is_empty() or _dari_simpanan_keterangan:
		return
	if _cari_data_keterangan(false) == null:
		return
	var pemain := _pemain_equipment()
	var inv_eq = get_node_or_null("/root/InventoryManager")
	var mp_eq: bool = NetworkManager.aktif and not NetworkManager.mod_server and NetworkManager.is_ready
	var slot_aurora: String = EquipAuroraRef.slot_untuk_id(_id_keterangan)
	if slot_aurora != "":
		if pemain != null:
			if EquipAuroraRef.slot_aktif(pemain, slot_aurora):
				var data_pulang_au: Dictionary = DurabilityRef.data_aurora(pemain, slot_aurora)
				EquipAuroraRef.set_slot(pemain, slot_aurora, false)
				if mp_eq:
					NetworkManager.equip_aksi(_id_keterangan, slot_aurora, false, DurabilityRef.nilai(data_pulang_au), DurabilityRef.uid(data_pulang_au))
				elif inv_eq != null:
					inv_eq.tambah_item(data_pulang_au, true)
			else:
				if _aurora_eq_lebih_tinggi_atau_sama(pemain, slot_aurora, _cari_data_keterangan(false)):
					return
				var data_pilih_a = _cari_data_keterangan(false)
				var data_a: Dictionary = data_pilih_a if typeof(data_pilih_a) == TYPE_DICTIONARY else {}
				if DurabilityRef.nilai(data_a) <= 0:
					return
				var lama_a: Dictionary = DurabilityRef.data_aurora(pemain, slot_aurora) if EquipAuroraRef.slot_aktif(pemain, slot_aurora) else {}
				if not mp_eq and (inv_eq == null or not _buang_data_inv(data_a, _id_keterangan)):
					return
				if not lama_a.is_empty() and inv_eq != null:
					inv_eq.tambah_item(lama_a, true)
				EquipAuroraRef.set_slot(pemain, slot_aurora, true)
				EquipAuroraRef.set_dura(pemain, slot_aurora, DurabilityRef.nilai(data_a))
				EquipAuroraRef.set_uid(pemain, slot_aurora, DurabilityRef.uid(data_a))
				if mp_eq:
					NetworkManager.equip_aksi(_id_keterangan, slot_aurora, true, DurabilityRef.nilai(data_a), DurabilityRef.uid(data_a))
			if not mp_eq and inv_eq != null:
				inv_eq.kemas_kini_selepas_batch()
			if pemain != null:
				pemain.set_meta("equip_dipindah", true)
			Sfx.mainkan("klik", -8.0)
			_kemas_kini_senarai()
		return
	if not StatusPemainRef.boleh_dimakan(_id_keterangan):
		return
	var id := _id_keterangan
	if _pelanggan_multiplayer():
		NetworkManager.inventori_guna(id)
		Sfx.mainkan("klik", -8.0)
		return
	if pemain == null:
		return
	var status := pemain.get_node_or_null("StatusPemain")
	if status == null or not status.has_method("guna_item"):
		return
	if bool(status.call("guna_item", id)):
		Sfx.mainkan("klik", -8.0)
		_kemas_kini_senarai()

func _on_drop_pressed() -> void:
	_drop_item(false)

func _on_drop_all_pressed() -> void:
	_drop_item(true)

## Drop 1 unit atau Drop All stack terpilih sahaja (Part 13).
func _drop_item(semua: bool) -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null or _id_keterangan.is_empty():
		return
	var data = _cari_data_keterangan(_dari_simpanan_keterangan)
	if data == null:
		return
	var id := str(data.get("id", ""))
	var ada := int(data.get("kuantiti", 0))
	if id.is_empty() or ada <= 0:
		return
	var jumlah: int = ada if semua else 1
	if _pelanggan_multiplayer():
		var mesej_mp := {
			"type": "inventori_drop",
			"sumber": "storan" if _dari_simpanan_keterangan else "pemain",
			"x": global_position.x, "y": global_position.y,
			"id": id, "jumlah": -1 if semua else 1,
		}
		if DurabilityRef.ada(id):
			mesej_mp["durability"] = DurabilityRef.nilai(data)
			var uid_d: String = DurabilityRef.uid(data)
			if uid_d != "":
				mesej_mp["uid"] = uid_d
		NetworkManager.send(mesej_mp)
		Sfx.mainkan("klik", -8.0)
		return
	var ikon_path := str(data.get("ikon_path", ""))
	if ikon_path.is_empty():
		ikon_path = _laluan_ikon(data.get("ikon"))
	var salinan := DurabilityRef.salin_dura(data, {
		"id": id, "nama": str(data.get("nama", "Item")),
		"ikon": data.get("ikon"), "ikon_path": ikon_path,
		"scene_path": str(data.get("scene_path", "")), "kuantiti": 0,
	})
	var masa_drop: Array = []
	_dalam_pindah = true
	if _dari_simpanan_keterangan:
		var entri = _cari_entri_untuk(data, id) if not InventoriSusunRef.boleh_stack(id) else _cari_entri(id)
		if entri == null or int(entri.get("kuantiti", 0)) <= 0:
			_dalam_pindah = false
			return
		var diambil: int = mini(jumlah, int(entri.get("kuantiti", 0)))
		masa_drop = StatusPemainRef.salin_tamat(entri, diambil)
		entri.set("kuantiti", int(entri.get("kuantiti", 0)) - diambil)
		StatusPemainRef.potong_tamat(entri, diambil)
		if int(entri.get("kuantiti", 0)) <= 0:
			simpanan.erase(entri)
		salinan["kuantiti"] = diambil
	else:
		masa_drop = inv.masa_tamat_untuk(id, jumlah) if inv.has_method("masa_tamat_untuk") else []
		var ok_drop_b: bool = _buang_data_inv(data, id) if (not InventoriSusunRef.boleh_stack(id) and jumlah == 1) else inv.tolak_item(id, jumlah)
		if not ok_drop_b:
			_dalam_pindah = false
			return
		salinan["kuantiti"] = jumlah
	if not masa_drop.is_empty():
		salinan["masa_tamat"] = masa_drop
	_dalam_pindah = false
	var ibu_beg: Node = _ibu_beg_untuk_drop()
	var pos_pemain: Vector2 = _posisi_pemain_untuk_drop()
	var pos_beg: Vector2 = pos_pemain
	if _dari_simpanan_keterangan:
		# Drop dari storage: cari tempat kosong terdekat di tepi storage,
		# tidak bertindih perabot storage atau binaan lain.
		pos_beg = BegBarang.pos_drop_selamat(ibu_beg, global_position, 16.0, null, pos_pemain)
	else:
		var pemain_drop := _pemain_untuk_drop()
		pos_beg = BegBarang.pos_drop_selamat(ibu_beg, pos_pemain, 6.0, pemain_drop, pos_pemain)
	BegBarang.spawn_atau_gabung(ibu_beg, pos_beg, [salinan])
	Sfx.mainkan("klik", -8.0)
	_kemas_kini_senarai()

func _laluan_ikon(ikon) -> String:
	if ikon is Texture2D and not ikon.resource_path.is_empty():
		return ikon.resource_path
	return ""

func _on_inventori_berubah() -> void:
	# Beg berubah semasa menu dibuka (item drop, craft): grid perlu disegarkan.
	# Semasa pemindahan peti <-> beg, grid disegarkan sekali di hujung sahaja.
	if _dalam_pindah:
		return
	if menu_ui != null and menu_ui.visible:
		_kemas_kini_senarai()

# ==========================================================
# 💾 SIMPAN / MUAT KANDUNGAN PETI
# ==========================================================
# Kandungan peti ikut masuk fail simpanan melalui SaveComponent. Kandungan
# kosong tidak ditulis supaya data slot kekal kecil.
func get_data_simpanan_tambahan() -> Dictionary:
	if simpanan.is_empty():
		return {}
	var senarai: Array = []
	for entri in simpanan:
		var e_simpan := {
			"id": str(entri.get("id", "")),
			"nama": _nama_paparan_item(entri),
			"ikon_path": str(entri.get("ikon_path", "")),
			"scene_path": str(entri.get("scene_path", "")),
			"kuantiti": int(entri.get("kuantiti", 0)),
		}
		if entri.has("masa_tamat"):
			e_simpan["masa_tamat"] = entri.get("masa_tamat")
		if entri.has("timer_pause_mula"):
			e_simpan["timer_pause_mula"] = entri.get("timer_pause_mula")
		if entri.has("durability"):
			e_simpan["durability"] = DurabilityRef.nilai(entri)
		var uid_s: String = DurabilityRef.uid(entri)
		if uid_s != "":
			e_simpan["uid"] = uid_s
		DurabilityRef.siapkan(e_simpan, entri)
		senarai.append(e_simpan)
	return {"simpanan_storan": senarai}

func pakai_data_simpanan_tambahan(data: Dictionary) -> void:
	simpanan.clear()
	for entri in data.get("simpanan_storan", []):
		if typeof(entri) != TYPE_DICTIONARY:
			continue
		if ItemDibuangRef.dibuang(str(entri.get("id", ""))):
			continue
		var banyak: int = int(entri.get("kuantiti", 0))
		if banyak <= 0:
			continue
		var ikon_path := str(entri.get("ikon_path", ""))
		if ikon_path.is_empty():
			ikon_path = NetworkManager.laluan_ikon_item(entri)
		var scene_path := str(entri.get("scene_path", ""))
		var boleh_stack_b: bool = InventoriSusunRef.boleh_stack(str(entri.get("id", "")))
		var ikon_b: Texture2D = _muat_ikon(ikon_path, scene_path)
		var ulang_b: int = 1 if boleh_stack_b else banyak
		for _u in ulang_b:
			var jumlah_b: int = banyak if boleh_stack_b else 1
			var e_baru := {
				"id": str(entri.get("id", "")),
				"nama": _nama_paparan_item(entri),
				"ikon": ikon_b,
				"ikon_path": ikon_path,
				"scene_path": scene_path,
				"kuantiti": jumlah_b,
			}
			DurabilityRef.siapkan(e_baru, entri)
			if DurabilityRef.ada(str(entri.get("id", ""))):
				DurabilityRef.pastikan_uid(e_baru)
			if StatusPemainRef.adalah_makanan_bertimer(str(entri.get("id", ""))):
				StatusPemainRef.muat_tamat_berhenti(e_baru, entri)
			simpanan.append(e_baru)
	_kemas_kini_senarai()

# Ikon dipulihkan dari laluan tekstur; kalau tiada, baca semula dari scene item.
func _muat_ikon(ikon_path: String, scene_path: String) -> Texture2D:
	var kunci: String = ikon_path + "|" + scene_path
	if _cache_ikon.has(kunci):
		return _cache_ikon[kunci] as Texture2D
	var hasil: Texture2D = null
	if not ikon_path.is_empty() and ResourceLoader.exists(ikon_path):
		hasil = load(ikon_path) as Texture2D
	elif not scene_path.is_empty() and ResourceLoader.exists(scene_path):
		var scene := load(scene_path) as PackedScene
		if scene != null:
			var item := scene.instantiate()
			if item != null:
				if "ikon_barang" in item:
					hasil = item.get("ikon_barang") as Texture2D
				item.free()
	_cache_ikon[kunci] = hasil
	return hasil

# ==========================================================
# 🧲 PENDERIA PEMAIN & MENU
# ==========================================================
## Hanya pemain TEMPATAN boleh buka/tutup menu dan menetapkan player_dekat.
## Puppet pemain jauh (MultiplayerWorld set meta local=false dan id_jauh) dan
## bot ialah CharacterBody2D juga; mereka tidak boleh sentuh menu pemain ini.
func _pemain_tempatan(body: Node2D) -> bool:
	if not (body is CharacterBody2D):
		return false
	if body.has_meta("dari_server") and bool(body.get_meta("dari_server", false)):
		return false
	if body.has_meta("id_jauh"):
		return false
	if body.get_meta("local", false):
		return true
	# Single player tiada meta local: pemain tunggal dalam kumpulan Player.
	for p in get_tree().get_nodes_in_group("Player"):
		if p == body:
			return true
	return false

func _on_body_entered(body: Node2D):
	if _pemain_tempatan(body):
		player_dekat = true

func _on_body_exited(body: Node2D):
	if _pemain_tempatan(body):
		player_dekat = false
		_selesai_seret()
		if menu_ui: menu_ui.hide()

# Menu ditutup (butang Close, tap peti lagi, pemain beredar): seretan semasa
# dibatalkan terus supaya hantu dan sorotan tidak kekal di skrin.
func _on_menu_keterlihatan() -> void:
	if menu_ui == null or not menu_ui.visible:
		_selesai_seret()
		if _halaman_simpanan != 0 or _halaman_beg != 0 or not _teks_carian.is_empty() \
				or (is_instance_valid(carian) and not carian.text.is_empty()):
			_grid_perlu_bina = true
		_halaman_simpanan = 0
		_halaman_beg = 0
		if is_instance_valid(carian):
			carian.text = ""
		_teks_carian = ""

# ==========================================================
# 🖱️ INPUT: SERETAN SLOT DAN KLIK PERABOT
# ==========================================================
# _input berjalan sebelum GUI, jadi gerakan dan lepas jari boleh dikesan di
# sini untuk kedua-dua tetikus dan sentuhan.
func _input(event: InputEvent) -> void:
	if _seret.kendalikan(event):
		get_viewport().set_input_as_handled()
		return
	_klik_perabot(event)

# AstroStateMachine menandakan klik kiri sebagai "handled", jadi physics
# picking Area2D tidak pernah mencetus input_event perabot. _input berjalan
# lebih awal, jadi klik dihantar sebagai sentuhan maya (sama macam perabot lain).
func _klik_perabot(event: InputEvent) -> void:
	# Satu laluan input sahaja: sentuhan sebenar atau tetikus sebenar. Tetikus
	# tiruan daripada sentuhan ditolak, jadi satu ketukan tidak menjadi dua.
	var pos := KetukanDunia.posisi_ketukan(event)
	if pos == Vector2.INF:
		return
	# Konsol hanya boleh diakses bila pemain berjalan kaki, bukan dari dalam
	# kapal. Semak sebelum jarak dan kawasan supaya ketukan tidak memetik apa-apa.
	if not KetukanDunia.pemain_berjalan_kaki(self):
		return
	if not player_dekat or area_penderia == null:
		return
	var kawalan := get_viewport().gui_get_hovered_control()
	if kawalan != null and kawalan.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return
	if KunciMenuSentuh.dalam_menu(menu_ui, pos):
		return
	if not _klik_dalam_kawasan(pos):
		return
	var sentuhan := InputEventScreenTouch.new()
	sentuhan.index = 0
	sentuhan.position = pos
	sentuhan.pressed = true
	_on_area_input_event(get_viewport(), sentuhan, 0)
	get_viewport().set_input_as_handled()

func _klik_dalam_kawasan(pos_skrin: Vector2) -> bool:
	var titik: Vector2 = area_penderia.to_local(get_canvas_transform().affine_inverse() * pos_skrin)
	var ada_bentuk := false
	for anak in area_penderia.get_children():
		if anak is CollisionShape2D and anak.shape is RectangleShape2D:
			ada_bentuk = true
			var jejari: Vector2 = anak.shape.size * 0.5 + Vector2(2.0, 2.0)
			if Rect2(anak.position - jejari, jejari * 2.0).has_point(titik):
				return true
	if ada_bentuk:
		return false
	return titik.length() < 16.0

func _on_area_input_event(_viewport: Node, event: InputEvent, _shape_idx: int):
	var ada_sentuhan = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed)
	if ada_sentuhan and player_dekat and KetukanDunia.pemain_berjalan_kaki(self):
		# Satu tindakan bagi setiap bingkai: event kedua bagi ketukan sama ditelan.
		if not KetukanDunia.mula_tindakan():
			return
		if menu_ui:
			if menu_ui.visible:
				Sfx.mainkan("menu_tutup", -7.0)
			menu_ui.visible = !menu_ui.visible
			if menu_ui.visible:
				KunciMenuSentuh.kunci(menu_ui)
				_susun_butang_belah_storan.call_deferred()
				Sfx.mainkan("menu_fabrikasi", -7.0)
				_segarkan_repair()
				var grid_kosong: bool = not is_instance_valid(grid_simpanan) \
					or grid_simpanan.get_child_count() == 0 \
					or not is_instance_valid(grid_beg) or grid_beg.get_child_count() == 0
				var saiz_berubah: bool = absf(_kira_ukuran_slot() - _ukuran_slot) >= 0.5
				if _grid_perlu_bina or grid_kosong or saiz_berubah \
						or _tanda_semasa() != _tanda_data:
					_kemas_kini_senarai()
				else:
					_kemas_kini_ukuran_slot()
					_segarkan_keterangan()
					_kemas_kini_berat()
		get_viewport().set_input_as_handled()

func _on_butang_tutup_pressed():
	Sfx.mainkan("menu_tutup", -7.0)
	if menu_ui: menu_ui.hide()

# ==========================================================
# 🔨 ROBOOH
# ==========================================================
# Kos bina sebenar (dipaparkan dalam kad rancangan dan dipulangkan semasa
# Demolish): 4 Steel + 2 Basic Iron Ore. Sumber tunggal: server multiplayer
# juga guna fungsi statik ini.
static func kos_bina_data() -> Array:
	return [
		{"id": "item_0009", "nama": "Steel", "ikon_path": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn", "jumlah": 4},
		{"id": "item_0001", "nama": "Basic Iron Ore", "ikon_path": "res://scene/Item/0001BasicIronOre/Image_959.png", "scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn", "jumlah": 2},
	]

func kos_bina() -> Array:
	var hasil: Array = []
	for d in kos_bina_data():
		hasil.append({
			"id": str(d["id"]),
			"nama": str(d["nama"]),
			"ikon": load(str(d["ikon_path"])),
			"scene_path": str(d["scene_path"]),
			"diperlukan": int(d["jumlah"]),
		})
	return hasil

func _on_butang_demolish_pressed() -> void:
	# Amaran jelas: barang di dalam peti hilang bila peti dirobohkan.
	var mesej := "Demolish Storage?"
	if not simpanan.is_empty():
		mesej = "Demolish Storage? All stored items will drop in a bag."
	DialogSahkan.tanya(self, "DEMOLISH", mesej, "Demolish", _roboh_sekarang)

func _roboh_sekarang() -> void:
	# Multiplayer: hantar permintaan demolish ke server; server yang sahkan.
	if NetworkManager.aktif and not NetworkManager.mod_server and bool(get_meta("server_spawned", false)):
		NetworkManager.send({"type": "storage_demolish", "x": global_position.x, "y": global_position.y})
		if menu_ui:
			menu_ui.hide()
		return
	# Peti yang rosak dirobohkan tanpa pulangan bahan bina (sama macam
	# perabot lain). Part 14: kandungan peti jatuh sebagai beg, bukan hilang
	# serta-merta; beg despawn 10 minit kemudian.
	if not REPAIR.rosak(self):
		BahanBinaan.pulangkan(self)
	if not simpanan.is_empty():
		var _Beg = load("res://scene/level_3/build_system/beg/BegBarang.gd")
		if _Beg != null:
			var _ibu: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
			_Beg.spawn(_ibu, global_position, simpanan.duplicate(true))
	simpanan.clear()
	player_dekat = false
	if sprite:
		sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	Sfx.mainkan_di("roboh_siap", global_position, -3.0)
	queue_free()
