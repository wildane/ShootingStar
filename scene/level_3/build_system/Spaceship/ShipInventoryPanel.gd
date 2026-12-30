extends PanelContainer

## Panel inventori kapal: rupa dan susunan sama dengan panel Storage.
##
## Atas  : grid "SHIP INVENTORY" (isi kapal)
## Bawah : grid "PLAYER INVENTORY" (isi beg pemain)
##
## Cara pindah barang sama seperti Storage:
##   - tap slot        : papar keterangan barang di ruang Description
##   - double tap slot : pindah 1 keping (kapal <-> beg)
##   - seret slot      : pindah seluruh stack ke grid sebelah
##
## Panel ini HANYA menyimpan barang. Ia tidak memberi bahan kepada sistem
## bina, craft, smelter atau perabot lain.

const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")
const IkonWarna := preload("res://scene/ui/IkonWarna.gd")
const IKON_NAIK := preload("res://scene/ui/arrow_up.svg")
const IKON_TURUN := preload("res://scene/ui/arrow_down.svg")
const IKON_TAB_INVENTORI := preload("res://scene/ui/ship_inventory_icon.svg")
const IKON_BELAH := preload("res://scene/Inventory/ikon_split_half.png")
const IKON_PEMAIN := preload("res://scene/astro/base_state_player.png")
const IKON_RENAME := preload("res://scene/ui/ikon_rename.svg")
const IKON_UTILITY := preload("res://scene/ui/ikon/butang_utility.png")
const IKON_HP := preload("res://assets/ui/ikon_hp.png")
const IKON_TENAGA := preload("res://assets/ui/ikon_energy.png")
const TEKSTUR_KAPAL_KECIL := preload("res://scene/level_3/build_system/Spaceship/spaceship.png")
const TEKSTUR_KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/mining_ship.png")
const UpgradeKapalKecil := preload("res://scene/level_3/build_system/Spaceship/UpgradeKapalKecil.gd")
const UpgradeLombong := preload("res://scene/level_3/build_system/Spaceship/UpgradeLombong.gd")
const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")
const SeretInventoriRef := preload("res://scene/ui/SeretInventori.gd")
const InventoriSusunRef := preload("res://scene/Inventory/InventoriSusun.gd")
const DurabilityRef := preload("res://scene/Item/Durability.gd")
const GunUpgradeRef := preload("res://scene/astro/GunUpgrade.gd")
const PemainTempatanRef := preload("res://scene/astro/PemainTempatan.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const PistolVisualRef := preload("res://scene/astro/PistolVisual.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const ProfilPemainRef := preload("res://scene/ui/ProfilPemain.gd")
const SHADER_WARNA_KEPALA := preload("res://scene/ui/warna_kepala.gdshader")
const NAMA_KAPAL_LALAI: String = "Ship"
const NAMA_KAPAL_MAKS: int = 16
const UPGRADE_LOMBONG_MAKLUMAT: Dictionary = {
	"gerudi": {"nama": "Reinforced Drill", "ikon": "res://scene/level_3/build_system/icons/upgrade_reinforced_drill.png"},
	"efisien_tenaga": {"nama": "Efficient Energy", "ikon": "res://scene/level_3/build_system/icons/upgrade_efficient_energy.png"},
	"reinforced_hull": {"nama": "Reinforced Hull", "ikon": "res://scene/level_3/build_system/icons/upgrade_reinforced_hull.png"},
	"harvest_module": {"nama": "Harvest Module", "ikon": "res://scene/level_3/build_system/icons/upgrade_harvest_module.png"},
	"power_drill": {"nama": "Power Drill", "ikon": "res://scene/level_3/build_system/icons/upgrade_power_drill.png"},
}

## Grid 5 kolum x 4 baris setiap halaman.
const KOLUM_GRID: int = 5
const BARIS_GRID: int = 4
const SLOT_SESEHALAMAN: int = KOLUM_GRID * BARIS_GRID
const JIDAR_GRID: int = 2
const JIDAR_SKROL: float = 10.0
const SAIZ_SLOT_MIN: float = 12.0
const SAIZ_SLOT_MAKS: float = 44.0
const SAIZ_SLOT_LALAI: float = 32.0
## Panel Player Inventory: 5 x 4 slot saiz 37 px, tinggi grid tepat 154 px.
## Saiz ini menggunakan ruang bekas baris Search yang telah dibuang supaya
## tiada ruang kosong yang tinggal di antara tajuk INVENTORY dan grid.
const SAIZ_SLOT_MAKS_PEMAIN: float = 37.0
const TINGGI_GRID_PEMAIN: float = BARIS_GRID * SAIZ_SLOT_MAKS_PEMAIN + (BARIS_GRID - 1) * JIDAR_GRID
## Slot Equipment / Tools & Weapon: label di luar atas kotak slot. Tiga baris
## (label + kotak) mesti muat dalam TINGGI_HEADER_PEMAIN tanpa menukar panel.
const TINGGI_LABEL_SLOT_GANTI: float = 9.0
const BIL_BARIS_SLOT_GANTI: int = 3
const JARAK_BARIS_SLOT_GANTI: int = 3
## Ruang info tetap 50 px sama seperti Ship Inventory. Tinggi ini cukup untuk
## nama, butiran dan baris stat (Food/Thirsty/Weight) tanpa terpotong.
const TINGGI_KETERANGAN_PEMAIN: float = 50.0
## Tinggi tetap PNG/stat pemain di paparan Player Inventory. Dikurangkan 8 px
## daripada 120 px supaya ruang info 50 px muat dalam panel 264 x 472 tanpa
## mengubah saiz panel atau grid 5 x 4.
const TINGGI_HEADER_PEMAIN: float = 112.0
## Saiz panel sama dengan panel Storage (264 x 472 px).
const SAIZ_PANEL := Vector2(264.0, 472.0)
## Lebar kolum butang aksi dan jaraknya dengan kolum kiri footer.
const LEBAR_KOLUM_AKSI: float = 46.0
const JARAK_KOLUM_AKSI: float = 6.0
const SELA_DOUBLE_TAP: float = 0.35
const JARAK_SERET: float = 12.0
## Ikon seret dilukis 20 px di atas titik jari (sama dengan SeretInventori).
const JARAK_IKON_SERET: float = 20.0
## Toleransi sasaran slot equip supaya ikon yang nampak di atas slot diterima.
const JARAK_SASAR_EQUIP: float = 10.0
const WARNA_SLOT: Color = Color(0.054, 0.145, 0.211, 0.8)
const WARNA_BINGKAI_SLOT: Color = Color(0.36, 0.9, 1, 0.35)
const WARNA_SOROT_SASAR: Color = Color(0.36, 0.9, 1, 0.18)
const WARNA_BINGKAI_SASAR: Color = Color(0.36, 0.9, 1, 0.9)
## Part 13: highlight jelas untuk slot yang dipilih.
const WARNA_SLOT_TERPILIH: Color = Color(0.16, 0.34, 0.44, 0.96)
const WARNA_BINGKAI_TERPILIH: Color = Color(1.0, 0.82, 0.25, 1.0)
const TEKS_KETERANGAN_KOSONG: String = "Tap a slot for details."
## Mod paparan Player tambahan: UI Equipment (4 slot) dan UI Tools / Weapon
## (slot Tool + Weapon). Kedua-duanya guna panel Player Inventory yang sama;
## hanya bahagian stat di kanan avatar diganti dengan slot.
const MOD_PEMAIN: String = "pemain"
const MOD_EQUIPMENT: String = "pemain_equipment"
const MOD_TOOLS_WEAPON: String = "pemain_tools_weapon"
const MOD_STATUS: String = "pemain_status"
const SkillRef := preload("res://scene/Skill/Skill.gd")
## Meta pemain: pilihan tiga slot ({"left_hand": id, "right_hand": id, "drone": id}).
const META_TOOL_WEAPON: String = "pilihan_tool_weapon"
const SLOT_EQUIPMENT: Array = [["body", "Body"], ["head", "Head"], ["leg", "Leg"], ["hand", "Hand"], ["backpack", "Backpack"]]
const SLOT_TOOLS_WEAPON: Array = [["left_hand", "Left Hand"], ["right_hand", "Right Hand"], ["drone", "Drone"], ["utility", "Utility"]]
## Pilihan slot Tool/Weapon disimpan pada meta pemain supaya kekal antara
## paparan dan Up/Down boleh melindungi item tersebut. Slot Equipment ikut
## nilai Aurora yang dipasang.
## Label berat diletak di kanan baris pertama grid. Saiz fon mengecil ikut
## lebar ruang yang ada; teks Overweight! guna saiz tetap.
const SAIZ_FON_BERAT: int = 7
const SAIZ_FON_BERAT_MIN: int = 4
const SAIZ_FON_OVERWEIGHT: int = 6
const LEBAR_BERAT_MIN: float = 16.0

## Satu slot grid berisi barang.
class SlotGrid extends PanelContainer:
	var data: Dictionary = {}
	var dari_kapal: bool = false
	var terpilih: bool = false
	var adalah_equip: bool = false


signal ditutup

## Benar bila mod ialah panel Player (termasuk Equipment dan Tools / Weapon).
static func adalah_mod_pemain(mod: String) -> bool:
	return mod == "pemain" or mod == "pemain_equipment" or mod == "pemain_tools_weapon" or mod == "pemain_status"

var scroll_status: ScrollContainer = null
var senarai_status: VBoxContainer = null
var butang_status: Button = null

## Sumber pemilik panel ini (kapal atau beg). Sumber menyimpan array `simpanan`.
var kapal: Node = null
## "kapal" = panel inventori kapal; "beg" = panel beg (hanya ambil barang).
var mod_sumber: String = "kapal"
var tajuk_sumber: String = NAMA_KAPAL_LALAI
var label_tajuk_kapal: Label = null
var label_tajuk_pemain: Label = null
var label_tajuk_stat: Label = null
var butang_rename: Button = null
var butang_rename_stat: Button = null
var paparan_inventori: Control = null
var paparan_stat: Control = null
var lapisan_tab: Control = null
var butang_tab_inventori: Button = null
var butang_tab_stat: Button = null
var butang_tab_pemain: Button = null
var butang_kapal_pemain: Button = null
var butang_stat: Button = null
var butang_equipment: Button = null
var butang_tools_weapon: Button = null
var _id_kapal_naik_pemain: int = 0
var _sedang_tukar_paparan: bool = false
## Slot yang menggantikan ruang stat di kanan avatar (Equipment / Tools & Weapon).
var _kotak_slot_ganti: GridContainer = null
var _slot_ganti: Dictionary = {}
## Item dalam beg yang dipilih untuk slot Tool / Weapon (id item, "" = kosong).
var _pilihan_tool_weapon: Dictionary = {"left_hand": "", "right_hand": "", "drone": "", "attachment": ""}
## Snapshot data terakhir setiap slot Tool / Weapon supaya ikon dan keterangan
## kekal bila pemain tiada (ujian/UI) atau unit sudah keluar dari beg.
var _pilihan_data_tool_weapon: Dictionary = {}
var tab_aktif: String = "inventori"
var lapisan_rename: Control = null
var input_nama_kapal: LineEdit = null
var butang_simpan_nama: Button = null
var ikon_kapal_stat: TextureRect = null
var label_hp_stat: Label = null
var label_tenaga_stat: Label = null
var label_berat_stat: Label = null
var label_kelajuan_stat: Label = null
var label_kerosakan_stat: Label = null
var senarai_upgrade_stat: VBoxContainer = null
var _nama_kapal_lokal: String = NAMA_KAPAL_LALAI

var grid_kapal: GridContainer = null
var grid_beg: GridContainer = null
var _ikon_base_pemain: TextureRect = null
var _lapisan_rambut_pemain: TextureRect = null
var _mat_kulit_pemain: ShaderMaterial = null
var _mat_rambut_pemain: ShaderMaterial = null
var _label_nama_pemain: Label = null
var _label_jantina_pemain: Label = null
var _tanda_profil_pemain: Array = []
var scroll_kapal: ScrollContainer = null
var scroll_beg: ScrollContainer = null
var ikon_keterangan: TextureRect = null
var label_nama: Label = null
var label_butiran: Label = null
var label_maklumat: RichTextLabel = null
var pager_kapal: HBoxContainer = null
var butang_sebelum_kapal: Button = null
var label_halaman_kapal: Label = null
var butang_selepas_kapal: Button = null
var butang_down_kapal: Button = null
var butang_up_kapal: Button = null
var butang_use: Button = null
var butang_drop: Button = null
var butang_drop_semua: Button = null
var pager_beg: HBoxContainer = null
var butang_down_beg: Button = null
var butang_sebelum_beg: Button = null
var label_halaman_beg: Label = null
var butang_selepas_beg: Button = null
var butang_up_beg: Button = null
var butang_belah: Button = null
var _lapisan_belah: Control = null

var _ukuran_slot: float = SAIZ_SLOT_LALAI
var _id_keterangan: String = ""
var _uid_keterangan: String = ""
var _dari_kapal_keterangan: bool = false
var _data_keterangan: Dictionary = {}
var _halaman_kapal: int = 0
var _halaman_beg: int = 0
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
var _dalam_pindah: bool = false
var label_berat_pemain: Label = null
var label_berat_kapal: Label = null
var label_overweight_pemain: Label = null
var label_overweight_kapal: Label = null
var _lapisan_berat: Control = null
var _pengimbang_kiri_nama: Control = null

## Tandatangan kandungan terakhir yang dipaparkan. Panel menyemaknya setiap
## bingkai semasa terbuka supaya barang yang masuk semasa melombong (atau dari
## sumber lain) terus muncul tanpa perlu tutup dan buka semula.
var _tanda_data: Array = []
var _teks_butiran_semasa: String = ""

## Sediakan panel untuk satu kapal. UI dibina sekali sahaja.
func sediakan(kapal_pemilik: Node, mod: String = "kapal") -> void:
	kapal = kapal_pemilik
	mod_sumber = mod
	_pilihan_tool_weapon = {"left_hand": "", "right_hand": "", "drone": "", "attachment": ""}
	_pilihan_data_tool_weapon.clear()
	if mod_sumber == MOD_TOOLS_WEAPON or adalah_mod_pemain(mod_sumber):
		_muat_pilihan_weapon()
	if adalah_mod_pemain(mod_sumber):
		tajuk_sumber = "INVENTORY"
	elif mod_sumber == "beg":
		tajuk_sumber = "BAG INVENTORY"
	else:
		tajuk_sumber = NAMA_KAPAL_LALAI
	name = "PanelInventori"
	custom_minimum_size = SAIZ_PANEL
	TemaPerabot.pasang(self)
	# Tengah skrin, saiz tetap sama dengan panel Storage (264 x 472 px).
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	offset_left = -SAIZ_PANEL.x * 0.5
	offset_top = -SAIZ_PANEL.y * 0.5
	offset_right = SAIZ_PANEL.x * 0.5
	offset_bottom = SAIZ_PANEL.y * 0.5
	_bina_ui()
	_kemas_butang_aksi()
	_bina_lapisan_belah()
	var inv = get_node_or_null("/root/InventoryManager")
	if inv != null and inv.has_signal("inventory_dikemaskini"):
		if not inv.inventory_dikemaskini.is_connected(_on_inventori_berubah):
			inv.inventory_dikemaskini.connect(_on_inventori_berubah)
	for skrol in [scroll_kapal, scroll_beg]:
		if is_instance_valid(skrol):
			skrol.resized.connect(_on_grid_resized)
	visibility_changed.connect(_on_keterlihatan)
	LapisanPanelUI.daftar_panel(self, true)
	segarkan()
	_bina_lapisan_seret()

func _bina_ui() -> void:
	if adalah_mod_pemain(mod_sumber):
		_bina_ui_pemain()
		return
	var susun := VBoxContainer.new()
	susun.name = "VBoxContainer"
	susun.alignment = BoxContainer.ALIGNMENT_BEGIN
	susun.add_theme_constant_override("separation", 3)
	add_child(susun)

	var tajuk := Label.new()
	tajuk.name = "LabelSimpanan"
	tajuk.text = tajuk_sumber
	tajuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if mod_sumber == "kapal":
		tajuk.text = NAMA_KAPAL_LALAI
		label_tajuk_kapal = tajuk
		var baris_tajuk := HBoxContainer.new()
		baris_tajuk.name = "TajukKapal"
		baris_tajuk.alignment = BoxContainer.ALIGNMENT_CENTER
		baris_tajuk.add_theme_constant_override("separation", 4)
		susun.add_child(baris_tajuk)
		# Pengimbang kiri sama lebar dengan butang pensel supaya nama kapal
		# tepat di tengah panel (ikon pensel di sebelah kanan nama).
		var pengimbang_tajuk := Control.new()
		pengimbang_tajuk.name = "PengimbangTajukKapal"
		pengimbang_tajuk.custom_minimum_size = Vector2(22.0, 0.0)
		pengimbang_tajuk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		baris_tajuk.add_child(pengimbang_tajuk)
		baris_tajuk.add_child(tajuk)
		butang_rename = _cipta_butang_rename("ButangRenameKapal", baris_tajuk)
	else:
		susun.add_child(tajuk)

	# Baris kosong 18 px dikekalkan supaya susun atur grid tidak berubah.
	# Label berat kapal diletak di lapisan atas, sebaris dengan baris pertama grid.
	if mod_sumber == "kapal":
		var baris_info := HBoxContainer.new()
		baris_info.name = "BarisInfo"
		baris_info.custom_minimum_size = Vector2(0.0, 18.0)
		baris_info.add_theme_constant_override("separation", 4)
		susun.add_child(baris_info)
		var jarak_info := Control.new()
		jarak_info.name = "JarakInfo"
		jarak_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		jarak_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		baris_info.add_child(jarak_info)

	scroll_kapal = ScrollContainer.new()
	scroll_kapal.name = "ScrollSimpanan"
	scroll_kapal.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_kapal.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	susun.add_child(scroll_kapal)

	var tengah_kapal := HBoxContainer.new()
	tengah_kapal.name = "CenterSimpanan"
	tengah_kapal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tengah_kapal.alignment = BoxContainer.ALIGNMENT_CENTER
	scroll_kapal.add_child(tengah_kapal)

	grid_kapal = _cipta_grid("GridKapal")
	tengah_kapal.add_child(grid_kapal)

	pager_kapal = HBoxContainer.new()
	pager_kapal.name = "PagerSimpanan"
	pager_kapal.alignment = BoxContainer.ALIGNMENT_CENTER
	pager_kapal.add_theme_constant_override("separation", 4)
	susun.add_child(pager_kapal)
	# Part 13: Down di kiri Prev, Up di kanan Next; saiz sama 30 x 18.
	butang_down_kapal = _cipta_anak_panah("ButangDownSimpanan", "Down", 0,
		_turun_semua, true)
	pager_kapal.add_child(butang_down_kapal)
	TemaPerabot.kemas_butang_anak_panah(butang_down_kapal, IKON_TURUN, "Down")
	butang_sebelum_kapal = _cipta_anak_panah("SebelumSimpanan", "<", -1,
		_tukar_halaman_kapal)
	pager_kapal.add_child(butang_sebelum_kapal)
	label_halaman_kapal = Label.new()
	label_halaman_kapal.name = "HalamanSimpanan"
	label_halaman_kapal.text = "1/1"
	label_halaman_kapal.add_theme_font_size_override("font_size", 8)
	label_halaman_kapal.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pager_kapal.add_child(label_halaman_kapal)
	butang_selepas_kapal = _cipta_anak_panah("SelepasSimpanan", ">", 1,
		_tukar_halaman_kapal)
	pager_kapal.add_child(butang_selepas_kapal)
	butang_up_kapal = _cipta_anak_panah("ButangUpSimpanan", "Up", 1,
		_naik_semua, true)
	pager_kapal.add_child(butang_up_kapal)
	TemaPerabot.kemas_butang_anak_panah(butang_up_kapal, IKON_NAIK, "Up")

	# Baris tajuk pemain: nama tajuk di tengah, nilai berat pemain di kanan.
	var baris_tajuk_beg := HBoxContainer.new()
	baris_tajuk_beg.name = "BarisTajukPemain"
	baris_tajuk_beg.add_theme_constant_override("separation", 4)
	susun.add_child(baris_tajuk_beg)
	var tajuk_beg := Label.new()
	tajuk_beg.name = "LabelBeg"
	tajuk_beg.text = "PLAYER INVENTORY"
	tajuk_beg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tajuk_beg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if mod_sumber == "kapal":
		label_tajuk_pemain = tajuk_beg
		tajuk_beg.text = _nama_pemain_semasa()
	baris_tajuk_beg.add_child(tajuk_beg)

	scroll_beg = ScrollContainer.new()
	scroll_beg.name = "ScrollBeg"
	scroll_beg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_beg.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	susun.add_child(scroll_beg)

	var tengah_beg := HBoxContainer.new()
	tengah_beg.name = "CenterBeg"
	tengah_beg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tengah_beg.alignment = BoxContainer.ALIGNMENT_CENTER
	scroll_beg.add_child(tengah_beg)

	grid_beg = _cipta_grid("GridBeg")
	tengah_beg.add_child(grid_beg)

	pager_beg = HBoxContainer.new()
	pager_beg.name = "PagerBeg"
	pager_beg.alignment = BoxContainer.ALIGNMENT_CENTER
	# Pager Player Inventory: hanya anak panah halaman < > dan nombor halaman.
	# Pasangan Up/Down di sisi grid Beg kekal di pager_kapal; jangan ulang di sini.
	pager_beg.add_theme_constant_override("separation", 4)
	susun.add_child(pager_beg)
	butang_sebelum_beg = _cipta_anak_panah("SebelumBeg", "<", -1, _tukar_halaman_beg)
	pager_beg.add_child(butang_sebelum_beg)
	label_halaman_beg = Label.new()
	label_halaman_beg.name = "HalamanBeg"
	label_halaman_beg.text = "1/1"
	label_halaman_beg.add_theme_font_size_override("font_size", 8)
	label_halaman_beg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pager_beg.add_child(label_halaman_beg)
	butang_selepas_beg = _cipta_anak_panah("SelepasBeg", ">", 1, _tukar_halaman_beg)
	pager_beg.add_child(butang_selepas_beg)

	var kotak_keterangan := HBoxContainer.new()
	kotak_keterangan.name = "Keterangan"
	kotak_keterangan.custom_minimum_size = Vector2(0.0, 50.0 if not _slot_ganti_aktif() else 38.0)
	kotak_keterangan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kotak_keterangan.add_theme_constant_override("separation", 6)
	kotak_keterangan.clip_contents = true
	susun.add_child(kotak_keterangan)

	ikon_keterangan = TextureRect.new()
	ikon_keterangan.name = "IkonKeterangan"
	ikon_keterangan.custom_minimum_size = Vector2(40.0, 40.0)
	ikon_keterangan.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ikon_keterangan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ikon_keterangan.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ikon_keterangan.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	kotak_keterangan.add_child(ikon_keterangan)

	_bina_teks_keterangan(kotak_keterangan)

	# Part 13: butang Drop / Drop All di kanan teks keterangan, atas Close.
	var kolum_drop := VBoxContainer.new()
	kolum_drop.name = "ButangDropKolum"
	kolum_drop.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kolum_drop.add_theme_constant_override("separation", 2)
	kotak_keterangan.add_child(kolum_drop)
	butang_use = Button.new()
	butang_use.name = "ButangUse"
	butang_use.text = "Use"
	butang_use.custom_minimum_size = Vector2(46.0, 18.0)
	butang_use.add_theme_font_size_override("font_size", 7)
	butang_use.disabled = true
	butang_use.pressed.connect(_on_use_pressed)
	kolum_drop.add_child(butang_use)
	butang_drop = Button.new()
	butang_drop.name = "ButangDrop"
	butang_drop.text = "Drop"
	butang_drop.custom_minimum_size = Vector2(46.0, 18.0)
	butang_drop.add_theme_font_size_override("font_size", 7)
	butang_drop.disabled = true
	butang_drop.pressed.connect(_on_drop_pressed)
	kolum_drop.add_child(butang_drop)
	butang_drop_semua = Button.new()
	butang_drop_semua.name = "ButangDropAll"
	butang_drop_semua.text = "Drop All"
	butang_drop_semua.custom_minimum_size = Vector2(46.0, 18.0)
	butang_drop_semua.add_theme_font_size_override("font_size", 7)
	butang_drop_semua.disabled = true
	butang_drop_semua.pressed.connect(_on_drop_all_pressed)
	kolum_drop.add_child(butang_drop_semua)

	var baris_butang := HBoxContainer.new()
	baris_butang.name = "HBoxContainer"
	baris_butang.alignment = BoxContainer.ALIGNMENT_CENTER
	susun.add_child(baris_butang)

	var butang_tutup := Button.new()
	butang_tutup.name = "ButtonTutup"
	butang_tutup.text = "Close"
	butang_tutup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	butang_tutup.pressed.connect(_on_tutup)
	baris_butang.add_child(butang_tutup)
	_susun_footer_aksi(susun, pager_beg, kotak_keterangan, kolum_drop, baris_butang)
	if mod_sumber == "kapal":
		paparan_inventori = susun
		_bina_lapisan_berat()
		_bina_paparan_stat()
		_bina_lapisan_tab()
		_bina_lapisan_rename()
		_pilih_tab("inventori", false)
	elif mod_sumber == "beg":
		paparan_inventori = susun
		_bina_lapisan_berat()
		_susun_berat.call_deferred()

## Butang Use/Drop/Drop All mengisi tinggi kolum footer (dari bawah grid
## sampai atas Close). Lebar 46 px, jarak 2 px dan teks tengah dikekalkan.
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

func _cipta_butang_rename(nama: String, induk: Node) -> Button:
	var butang := Button.new()
	butang.name = nama
	butang.icon = IKON_RENAME
	butang.expand_icon = true
	butang.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	butang.custom_minimum_size = Vector2(22.0, 22.0)
	butang.tooltip_text = "Rename ship"
	butang.focus_mode = Control.FOCUS_NONE
	butang.add_theme_constant_override("icon_max_width", 10)
	for keadaan in ["normal", "hover", "pressed", "focus"]:
		var kotak := butang.get_theme_stylebox(keadaan)
		if kotak != null:
			var salinan := kotak.duplicate() as StyleBox
			if salinan != null:
				salinan.content_margin_left = 3.0
				salinan.content_margin_right = 3.0
				salinan.content_margin_top = 2.0
				salinan.content_margin_bottom = 2.0
				butang.add_theme_stylebox_override(keadaan, salinan)
	butang.pressed.connect(_on_rename_pressed)
	induk.add_child(butang)
	return butang

func _tambah_baris_stat(induk: VBoxContainer, tajuk: String, ikon: Texture2D,
		nama_label: String) -> Label:
	var baris := HBoxContainer.new()
	baris.name = "Baris_" + tajuk.replace(" ", "")
	baris.add_theme_constant_override("separation", 4)
	induk.add_child(baris)
	var rect := TextureRect.new()
	rect.custom_minimum_size = Vector2(16.0, 16.0)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture = ikon
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris.add_child(rect)
	var label := Label.new()
	label.text = tajuk
	label.add_theme_font_size_override("font_size", 9)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	baris.add_child(label)
	var nilai := Label.new()
	nilai.name = nama_label
	nilai.add_theme_font_size_override("font_size", 9)
	nilai.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	baris.add_child(nilai)
	return nilai

func _bina_paparan_stat() -> void:
	var margin := MarginContainer.new()
	margin.name = "PaparanStat"
	margin.add_theme_constant_override("margin_left", 34)
	margin.visible = false
	add_child(margin)
	paparan_stat = margin
	var susun := VBoxContainer.new()
	susun.name = "IsiStat"
	susun.alignment = BoxContainer.ALIGNMENT_BEGIN
	susun.add_theme_constant_override("separation", 4)
	margin.add_child(susun)

	var baris_tajuk := HBoxContainer.new()
	baris_tajuk.name = "TajukKapalStat"
	baris_tajuk.alignment = BoxContainer.ALIGNMENT_CENTER
	baris_tajuk.add_theme_constant_override("separation", 4)
	susun.add_child(baris_tajuk)
	label_tajuk_stat = Label.new()
	label_tajuk_stat.name = "LabelSimpananStat"
	label_tajuk_stat.text = NAMA_KAPAL_LALAI
	label_tajuk_stat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pengimbang_stat := Control.new()
	pengimbang_stat.name = "PengimbangTajukStat"
	pengimbang_stat.custom_minimum_size = Vector2(22.0, 0.0)
	pengimbang_stat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris_tajuk.add_child(pengimbang_stat)
	baris_tajuk.add_child(label_tajuk_stat)
	butang_rename_stat = _cipta_butang_rename("ButangRenameStat", baris_tajuk)

	var atas := HBoxContainer.new()
	atas.name = "StatAtas"
	atas.add_theme_constant_override("separation", 8)
	atas.custom_minimum_size = Vector2(0.0, 104.0)
	susun.add_child(atas)

	ikon_kapal_stat = TextureRect.new()
	ikon_kapal_stat.name = "IkonKapalStat"
	ikon_kapal_stat.custom_minimum_size = Vector2(104.0, 96.0)
	ikon_kapal_stat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ikon_kapal_stat.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ikon_kapal_stat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ikon_kapal_stat.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ikon_kapal_stat.texture = TEKSTUR_KAPAL_KECIL
	ikon_kapal_stat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atas.add_child(ikon_kapal_stat)

	var kolum_stat := VBoxContainer.new()
	kolum_stat.name = "StatKapal"
	kolum_stat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kolum_stat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Jarak rapat supaya 5 baris stat muat dalam tinggi 104 px sedia ada
	# tanpa mengubah saiz panel.
	kolum_stat.add_theme_constant_override("separation", 1)
	atas.add_child(kolum_stat)
	label_hp_stat = _tambah_baris_stat(kolum_stat, "HP", IKON_HP, "LabelHPKapal")
	label_tenaga_stat = _tambah_baris_stat(kolum_stat, "Energy", IKON_TENAGA, "LabelTenagaKapal")
	label_berat_stat = _tambah_baris_stat(kolum_stat, "Weight", null, "LabelBeratKapal")
	label_kelajuan_stat = _tambah_baris_stat(kolum_stat, "Speed", null, "LabelKelajuanKapal")
	label_kerosakan_stat = _tambah_baris_stat(kolum_stat, "Damage", null, "LabelKerosakanKapal")

	var label_upgrade := Label.new()
	label_upgrade.name = "LabelUpgrade"
	label_upgrade.text = "Upgrades"
	label_upgrade.add_theme_font_size_override("font_size", 10)
	susun.add_child(label_upgrade)

	var skrol := ScrollContainer.new()
	skrol.name = "ScrollUpgrade"
	skrol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	skrol.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	susun.add_child(skrol)
	senarai_upgrade_stat = VBoxContainer.new()
	senarai_upgrade_stat.name = "SenaraiUpgrade"
	senarai_upgrade_stat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	senarai_upgrade_stat.add_theme_constant_override("separation", 2)
	skrol.add_child(senarai_upgrade_stat)

	var baris_butang := HBoxContainer.new()
	baris_butang.name = "BarisTutupStat"
	baris_butang.alignment = BoxContainer.ALIGNMENT_CENTER
	susun.add_child(baris_butang)
	var butang_tutup := Button.new()
	butang_tutup.name = "ButtonTutupStat"
	butang_tutup.text = "Close"
	butang_tutup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	butang_tutup.pressed.connect(_on_tutup)
	baris_butang.add_child(butang_tutup)

func _cipta_butang_tab(nama: String, ikon: Texture2D, tab: String, tip: String) -> Button:
	var butang := Button.new()
	butang.name = nama
	butang.icon = ikon
	butang.expand_icon = true
	butang.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	butang.toggle_mode = true
	butang.focus_mode = Control.FOCUS_NONE
	butang.tooltip_text = tip
	butang.mouse_filter = Control.MOUSE_FILTER_STOP
	butang.custom_minimum_size = Vector2(28.0, 28.0)
	butang.size = Vector2(28.0, 28.0)
	butang.add_theme_constant_override("icon_max_width", 18)
	butang.pressed.connect(_pilih_tab.bind(tab))
	butang.gui_input.connect(_on_tab_gui_input.bind(tab))
	return butang

func _bina_lapisan_tab() -> void:
	var lapis := Control.new()
	lapis.name = "LapisanTab"
	lapis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lapis)
	lapisan_tab = lapis
	butang_tab_inventori = _cipta_butang_tab("TabInventori", IKON_TAB_INVENTORI,
		"inventori", "Inventory")
	lapis.add_child(butang_tab_inventori)
	butang_tab_stat = _cipta_butang_tab("TabStat", _ikon_tab_stat(),
		"stat", "Ship Stats")
	lapis.add_child(butang_tab_stat)
	butang_tab_pemain = _cipta_butang_tab_pemain()
	lapis.add_child(butang_tab_pemain)

## Butang tab Player Inventory: di bawah ikon kapal, buka paparan Player
## Inventory (panel Character) terus.
func _cipta_butang_tab_pemain() -> Button:
	var butang := Button.new()
	butang.name = "TabPemain"
	butang.icon = _ikon_tab_pemain()
	butang.expand_icon = true
	butang.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	butang.focus_mode = Control.FOCUS_NONE
	butang.tooltip_text = "Player Inventory"
	butang.mouse_filter = Control.MOUSE_FILTER_STOP
	butang.custom_minimum_size = Vector2(28.0, 28.0)
	butang.size = Vector2(28.0, 28.0)
	butang.add_theme_constant_override("icon_max_width", 18)
	var gaya := _gaya_tab(false)
	for keadaan in ["normal", "hover", "pressed", "focus"]:
		butang.add_theme_stylebox_override(keadaan, gaya)
	butang.pressed.connect(_buka_panel_pemain)
	butang.gui_input.connect(_on_tab_pemain_gui_input)
	return butang

func _on_tab_pemain_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_buka_panel_pemain()
		accept_event()

func _on_butang_pemain_gui_input(event: InputEvent, mod: String) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_buka_paparan_pemain(mod)
		accept_event()

func _ikon_tab_pemain() -> Texture2D:
	return IkonWarna.ikon(IKON_PEMAIN, IkonWarna.BIRU, "pemain_biru")

func _buka_panel_pemain() -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	if mod_sumber != "kapal" or not is_inside_tree():
		return
	var ui: Node = null
	for nod in get_tree().get_nodes_in_group("UI_Dunia"):
		if nod is PlayerInventoryUI and is_instance_valid(nod):
			ui = nod
			break
	if ui == null:
		return
	ditutup.emit()
	if ui.has_method("show_inventory"):
		ui.call("show_inventory")
	elif ui is CanvasItem:
		(ui as CanvasItem).visible = true
	Sfx.mainkan("klik", -8.0)

func _bina_lapisan_rename() -> void:
	var lapis := Control.new()
	lapis.name = "LapisanRename"
	lapis.mouse_filter = Control.MOUSE_FILTER_STOP
	lapis.visible = false
	add_child(lapis)
	lapisan_rename = lapis
	var latar := ColorRect.new()
	latar.color = Color(0.0, 0.0, 0.0, 0.55)
	latar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	latar.mouse_filter = Control.MOUSE_FILTER_STOP
	lapis.add_child(latar)
	var tengah := CenterContainer.new()
	tengah.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tengah.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lapis.add_child(tengah)
	var kotak := PanelContainer.new()
	kotak.name = "KotakRename"
	kotak.theme = TemaPerabot.bina_tema()
	kotak.custom_minimum_size = Vector2(188.0, 0.0)
	tengah.add_child(kotak)
	var susun := VBoxContainer.new()
	susun.add_theme_constant_override("separation", 6)
	kotak.add_child(susun)
	var tajuk := Label.new()
	tajuk.text = "Rename Ship"
	tajuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	susun.add_child(tajuk)
	input_nama_kapal = LineEdit.new()
	input_nama_kapal.name = "InputNamaKapal"
	input_nama_kapal.max_length = NAMA_KAPAL_MAKS
	input_nama_kapal.placeholder_text = NAMA_KAPAL_LALAI
	input_nama_kapal.virtual_keyboard_enabled = true
	input_nama_kapal.text_submitted.connect(_on_nama_kapal_dihantar)
	susun.add_child(input_nama_kapal)
	var baris := HBoxContainer.new()
	baris.name = "BarisButangRename"
	baris.add_theme_constant_override("separation", 4)
	susun.add_child(baris)
	var batal := Button.new()
	batal.name = "ButangBatalNama"
	batal.text = "Cancel"
	batal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	batal.pressed.connect(_tutup_rename)
	baris.add_child(batal)
	butang_simpan_nama = Button.new()
	butang_simpan_nama.name = "ButangSimpanNama"
	butang_simpan_nama.text = "Save"
	butang_simpan_nama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	butang_simpan_nama.pressed.connect(_simpan_nama_kapal)
	baris.add_child(butang_simpan_nama)

func _nama_kapal_sah(nilai: String) -> String:
	var teks := ""
	for c in nilai.strip_edges():
		if c.unicode_at(0) < 32 or c.unicode_at(0) == 127:
			continue
		if c == " " or c == "\t":
			if teks != "" and not teks.ends_with(" "):
				teks += " "
			continue
		teks += c
	teks = teks.strip_edges()
	if teks.length() > NAMA_KAPAL_MAKS:
		teks = teks.substr(0, NAMA_KAPAL_MAKS).strip_edges()
	if teks == "":
		return NAMA_KAPAL_LALAI
	return teks

func _nama_kapal_semasa() -> String:
	if kapal != null and is_instance_valid(kapal):
		if "nama_kapal" in kapal:
			var nilai = kapal.get("nama_kapal")
			if nilai is String:
				return _nama_kapal_sah(nilai)
		if kapal.has_method("nama_kapal_semasa"):
			var nilai2 = kapal.call("nama_kapal_semasa")
			if nilai2 is String:
				return _nama_kapal_sah(nilai2)
	return _nama_kapal_sah(_nama_kapal_lokal)

func _nama_pemain_semasa() -> String:
	if NetworkManager.aktif and not NetworkManager.mod_server:
		var nama := str(NetworkManager.nama).strip_edges()
		if nama != "":
			return nama
	return "Player"

func _on_rename_pressed() -> void:
	if not is_instance_valid(lapisan_rename):
		return
	lapisan_rename.visible = true
	input_nama_kapal.text = _nama_kapal_semasa()
	input_nama_kapal.grab_focus()
	input_nama_kapal.select_all()

func _tutup_rename() -> void:
	if is_instance_valid(lapisan_rename):
		lapisan_rename.visible = false

func _on_nama_kapal_dihantar(_teks: String) -> void:
	_simpan_nama_kapal()

func _simpan_nama_kapal() -> void:
	if not is_instance_valid(input_nama_kapal):
		return
	var nama := _nama_kapal_sah(input_nama_kapal.text)
	_nama_kapal_lokal = nama
	if kapal != null and is_instance_valid(kapal):
		if _kapal_mp():
			NetworkManager.send({
				"type": "kapal_nama", "kapal": int(kapal.get_meta("id_server", 0)),
				"nama": nama,
			})
		if kapal.has_method("set_nama_kapal"):
			kapal.call("set_nama_kapal", nama)
		elif "nama_kapal" in kapal:
			kapal.set("nama_kapal", nama)
	elif not NetworkManager.aktif and is_inside_tree() \
			and get_tree().current_scene != null \
			and get_tree().current_scene.scene_file_path.ends_with("level_3.tscn") \
			and SaveManager.slot_aktif != "":
		SaveManager.save_game()
	_tutup_rename()
	_kemas_kini_tajuk_dan_stat()
	Sfx.mainkan("klik", -8.0)

func _gaya_tab(aktif: bool) -> StyleBoxFlat:
	var gaya := StyleBoxFlat.new()
	gaya.bg_color = WARNA_SLOT_TERPILIH if aktif else WARNA_SLOT
	gaya.border_color = WARNA_BINGKAI_TERPILIH if aktif else WARNA_BINGKAI_SLOT
	gaya.set_border_width_all(2 if aktif else 1)
	gaya.set_corner_radius_all(4)
	gaya.set_content_margin_all(2.0)
	return gaya

func _kemas_kini_tab() -> void:
	for pasangan in [[butang_tab_inventori, "inventori"], [butang_tab_stat, "stat"]]:
		var butang = pasangan[0]
		if butang == null or not is_instance_valid(butang):
			continue
		var aktif: bool = str(pasangan[1]) == tab_aktif
		var gaya := _gaya_tab(aktif)
		for keadaan in ["normal", "hover", "pressed", "focus"]:
			butang.add_theme_stylebox_override(keadaan, gaya)
		butang.set_pressed_no_signal(aktif)

func _pilih_tab(tab: String, mainkan_bunyi: bool = true) -> void:
	if mod_sumber != "kapal":
		return
	tab_aktif = "stat" if tab == "stat" else "inventori"
	if is_instance_valid(paparan_inventori):
		paparan_inventori.visible = tab_aktif == "inventori"
	if is_instance_valid(paparan_stat):
		paparan_stat.visible = tab_aktif == "stat"
	if is_instance_valid(_lapisan_berat):
		_lapisan_berat.visible = tab_aktif == "inventori"
	if is_instance_valid(_lapisan_belah):
		_lapisan_belah.visible = tab_aktif == "inventori"
	if tab_aktif == "inventori":
		_susun_berat.call_deferred()
		_susun_butang_belah.call_deferred()
	_kemas_kini_tab()
	if tab_aktif == "inventori":
		_susun_ikon_tab.call_deferred()
	else:
		_kemas_kini_tajuk_dan_stat()
	if mainkan_bunyi:
		Sfx.mainkan("klik", -8.0)

func _on_tab_gui_input(event: InputEvent, tab: String) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_pilih_tab(tab)
		accept_event()

func _susun_ikon_tab() -> void:
	if not is_instance_valid(lapisan_tab) or not is_instance_valid(grid_kapal):
		return
	if not is_instance_valid(butang_tab_inventori) or not is_instance_valid(butang_tab_stat):
		return
	var saiz_btn: float = 28.0
	var y_grid: float = grid_kapal.global_position.y
	if grid_kapal.size.y <= 0.0 and is_instance_valid(scroll_kapal):
		y_grid = scroll_kapal.global_position.y
	var y1: float = y_grid - lapisan_tab.global_position.y
	var offset: float = (_ukuran_slot - saiz_btn) * 0.5
	butang_tab_inventori.position = Vector2(3.0, y1 + offset)
	butang_tab_stat.position = Vector2(3.0, y1 + _ukuran_slot + float(JIDAR_GRID) + offset)
	if is_instance_valid(butang_tab_pemain):
		butang_tab_pemain.position = Vector2(3.0,
			y1 + 2.0 * (_ukuran_slot + float(JIDAR_GRID)) + offset)

func _senarai_upgrade_semasa() -> Array:
	var hasil: Array = []
	if kapal == null or not is_instance_valid(kapal):
		return hasil
	var jenis := "kapal_kecil"
	if kapal.has_method("jenis_kapal"):
		jenis = str(kapal.call("jenis_kapal"))
	if jenis == "kapal_lombong":
		for id in UpgradeLombong.ID:
			var maklumat: Dictionary = UPGRADE_LOMBONG_MAKLUMAT.get(id, {})
			var level: int = 0
			if kapal.has_method("level_upgrade"):
				level = int(kapal.call("level_upgrade", id))
			hasil.append({
				"id": id,
				"nama": str(maklumat.get("nama", id)),
				"ikon": str(maklumat.get("ikon", "")),
				"level": level,
				"maks": UpgradeLombong.level_maks(id),
			})
	else:
		for id in UpgradeKapalKecil.ID:
			var level: int = 0
			if kapal.has_method("level_upgrade"):
				level = int(kapal.call("level_upgrade", id))
			hasil.append({
				"id": id,
				"nama": UpgradeKapalKecil.nama(id),
				"ikon": UpgradeKapalKecil.ikon(id),
				"level": level,
				"maks": UpgradeKapalKecil.level_maks(id),
			})
	return hasil

func _tekstur_kapal_semasa() -> Texture2D:
	if kapal != null and is_instance_valid(kapal) and kapal.has_method("_tekstur_kapal"):
		var teks = kapal.call("_tekstur_kapal")
		if teks is Texture2D:
			return teks
	var jenis := "kapal_kecil"
	if kapal != null and is_instance_valid(kapal) and kapal.has_method("jenis_kapal"):
		jenis = str(kapal.call("jenis_kapal"))
	return TEKSTUR_KAPAL_LOMBONG if jenis == "kapal_lombong" else TEKSTUR_KAPAL_KECIL

## Kapal yang sedang dipandu pemain (SP & MP): nod dalam kumpulan Spaceship
## dengan bendera dipandu aktif, bukan cermin server. Null jika tidak naik kapal.
func _kapal_dipandu_semasa() -> Node:
	if not is_inside_tree():
		return null
	for nod in get_tree().get_nodes_in_group("Spaceship"):
		if nod == null or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if nod.get_meta("dari_server", false):
			continue
		if nod.has_method("dipandu") and bool(nod.call("dipandu")):
			return nod
	return null

func _tekstur_kapal_nod(nod: Node) -> Texture2D:
	if nod != null and is_instance_valid(nod):
		if nod.has_method("_tekstur_kapal"):
			var teks = nod.call("_tekstur_kapal")
			if teks is Texture2D:
				return teks
		var jenis := "kapal_kecil"
		if nod.has_method("jenis_kapal"):
			jenis = str(nod.call("jenis_kapal"))
		return TEKSTUR_KAPAL_LOMBONG if jenis == "kapal_lombong" else TEKSTUR_KAPAL_KECIL
	return TEKSTUR_KAPAL_KECIL

func _ikon_kapal_naik(nod: Node) -> Texture2D:
	return IkonWarna.ikon(_tekstur_kapal_nod(nod), IkonWarna.BIRU, "kapal_biru")

## Ikon tab stat: biru glow daripada PNG kapal semasa. Small ship guna PNG
## siap ikon_kapal_biru.png; kapal lain (contoh Mining Ship) dijana daripada
## PNG kapal itu sendiri tanpa fail PNG baharu.
func _ikon_tab_stat() -> Texture2D:
	return IkonWarna.ikon(_tekstur_kapal_semasa(), IkonWarna.BIRU, "kapal_biru")

func _kemas_kini_tajuk_dan_stat() -> void:
	if mod_sumber != "kapal":
		return
	if is_instance_valid(butang_tab_stat):
		butang_tab_stat.icon = _ikon_tab_stat()
	var nama_kapal := _nama_kapal_semasa()
	if is_instance_valid(label_tajuk_kapal):
		label_tajuk_kapal.text = nama_kapal
	if is_instance_valid(label_tajuk_stat):
		label_tajuk_stat.text = nama_kapal
	if is_instance_valid(label_tajuk_pemain):
		label_tajuk_pemain.text = _nama_pemain_semasa()
	if not is_instance_valid(paparan_stat):
		return
	if is_instance_valid(ikon_kapal_stat):
		ikon_kapal_stat.texture = _tekstur_kapal_semasa()
	var hp_v: float = 0.0
	var hp_maks_v: float = 0.0
	var tenaga_v: float = 0.0
	var tenaga_maks_v: float = 0.0
	var berat_v: float = 0.0
	var had_berat: float = StatusPemainRef.HAD_BERAT_KAPAL
	var kerosakan_v: float = 0.0
	var ada_hp: bool = false
	if kapal != null and is_instance_valid(kapal):
		if "hp" in kapal:
			hp_v = float(kapal.get("hp"))
			hp_maks_v = float(kapal.get("hp_maks"))
			ada_hp = true
		if "tenaga" in kapal:
			tenaga_v = float(kapal.get("tenaga"))
			tenaga_maks_v = float(kapal.get("tenaga_maks"))
		if kapal.has_method("berat_kapal_berkesan"):
			berat_v = float(kapal.call("berat_kapal_berkesan"))
		else:
			var simpanan_k = kapal.get("simpanan")
			var inv = get_node_or_null("/root/InventoryManager")
			var inv_p: Array = []
			if inv != null and typeof(inv.get("senarai_barang")) == TYPE_ARRAY:
				inv_p = inv.get("senarai_barang")
			berat_v = StatusPemainRef.berat_kapal(
				(simpanan_k if typeof(simpanan_k) == TYPE_ARRAY else []), inv_p)
		if kapal.has_method("kerosakan_peluru"):
			kerosakan_v = float(kapal.call("kerosakan_peluru"))
		elif "kerosakan_lombong" in kapal:
			kerosakan_v = float(kapal.get("kerosakan_lombong"))
	if is_instance_valid(label_hp_stat):
		label_hp_stat.text = ("%d/%d" % [int(round(hp_v)), int(round(hp_maks_v))]) if ada_hp else "--"
	if is_instance_valid(label_tenaga_stat):
		label_tenaga_stat.text = "%d/%d" % [int(round(tenaga_v)), int(round(tenaga_maks_v))]
	if is_instance_valid(label_berat_stat):
		label_berat_stat.text = "%d/%d" % [int(round(berat_v)), int(round(had_berat))]
		var kuning_s: bool = StatusPemainRef.berat_amaran(berat_v, had_berat)
		label_berat_stat.modulate = StatusPemainRef.WARNA_BERAT_AMARAN if kuning_s else Color.WHITE
	_kemas_kini_kelajuan_kapal(berat_v, had_berat)
	if is_instance_valid(label_kerosakan_stat):
		label_kerosakan_stat.text = str(int(round(kerosakan_v)))
	_segarkan_senarai_upgrade()

func _segarkan_senarai_upgrade() -> void:
	if not is_instance_valid(senarai_upgrade_stat):
		return
	for anak in senarai_upgrade_stat.get_children():
		senarai_upgrade_stat.remove_child(anak)
		anak.queue_free()
	for up in _senarai_upgrade_semasa():
		var baris := HBoxContainer.new()
		baris.name = "Upgrade_" + str(up.get("id", ""))
		baris.add_theme_constant_override("separation", 4)
		baris.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ikon := TextureRect.new()
		ikon.custom_minimum_size = Vector2(20.0, 20.0)
		ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ikon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var laluan := str(up.get("ikon", ""))
		if laluan != "" and ResourceLoader.exists(laluan):
			var teks = load(laluan)
			if teks is Texture2D:
				ikon.texture = teks
		baris.add_child(ikon)
		var label_nama := Label.new()
		label_nama.name = "NamaUpgrade"
		label_nama.text = str(up.get("nama", ""))
		label_nama.add_theme_font_size_override("font_size", 9)
		label_nama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label_nama.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		baris.add_child(label_nama)
		var label_level := Label.new()
		label_level.name = "LevelUpgrade"
		label_level.text = "Lv %d/%d" % [int(up.get("level", 0)), int(up.get("maks", 0))]
		label_level.add_theme_font_size_override("font_size", 9)
		label_level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		baris.add_child(label_level)
		senarai_upgrade_stat.add_child(baris)

func _cipta_grid(nama: String) -> GridContainer:
	var grid := GridContainer.new()
	grid.name = nama
	grid.columns = KOLUM_GRID
	grid.add_theme_constant_override("h_separation", JIDAR_GRID)
	grid.add_theme_constant_override("v_separation", JIDAR_GRID)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return grid

func _cipta_anak_panah(nama: String, teks: String, langkah: int,
		sasaran: Callable, tanpa_bind: bool = false) -> Button:
	var butang := Button.new()
	butang.name = nama
	butang.text = teks
	butang.custom_minimum_size = Vector2(30.0, 18.0)
	butang.add_theme_font_size_override("font_size", 9)
	if tanpa_bind:
		butang.pressed.connect(sasaran)
	else:
		butang.pressed.connect(sasaran.bind(langkah))
	return butang

func _on_tutup() -> void:
	ditutup.emit()

func show_inventory() -> void:
	if LapisanPanelUI.ui_dikunci(self):
		visible = false
		return
	visible = true
	if mod_sumber == MOD_TOOLS_WEAPON or adalah_mod_pemain(mod_sumber):
		_muat_pilihan_weapon()
	segarkan()

# ==========================================================
# GRID: ISI KAPAL DAN ISI BEG
# ==========================================================
## Tandatangan ringkas kandungan kapal dan beg pemain.
func _tanda_semasa() -> Array:
	var tanda: Array = []
	if kapal != null and is_instance_valid(kapal):
		var simpanan = kapal.get("simpanan")
		if simpanan != null:
			for entri in simpanan:
				if typeof(entri) == TYPE_DICTIONARY:
					var id_k := str(entri.get("id", ""))
					var t_k := "k:%s:%d" % [id_k, int(entri.get("kuantiti", 0))]
					if DurabilityRef.ada(id_k):
						t_k += ":%d" % DurabilityRef.nilai(entri)
					tanda.append(t_k)
					if id_k == GunUpgradeRef.ID_GUN:
						tanda.append("ki:%s:%s:%s:%d" % [DurabilityRef.uid(entri),
							str(GunUpgradeRef.lamp_terpasang(entri)),
							str(DurabilityRef.nilai(entri)), GunUpgradeRef.level_dura(entri)])
		if mod_sumber == "kapal":
			tanda.append("n:%s" % _nama_kapal_semasa())
			tanda.append("p:%s" % _nama_pemain_semasa())
			if "hp" in kapal:
				tanda.append("hp:%d:%d" % [int(round(float(kapal.get("hp")))), int(round(float(kapal.get("hp_maks"))))])
			if "tenaga" in kapal:
				tanda.append("en:%d:%d" % [int(round(float(kapal.get("tenaga")))), int(round(float(kapal.get("tenaga_maks"))))])
			for up in _senarai_upgrade_semasa():
				tanda.append("u:%s:%d" % [str(up.get("id", "")), int(up.get("level", 0))])
	var inv = get_node_or_null("/root/InventoryManager")
	if inv != null:
		for barang in inv.senarai_barang:
			if typeof(barang) == TYPE_DICTIONARY:
				var id_b := str(barang.get("id", ""))
				var t_b := "b:%s:%d" % [id_b, int(barang.get("kuantiti", 0))]
				if DurabilityRef.ada(id_b):
					t_b += ":%d" % DurabilityRef.nilai(barang)
				tanda.append(t_b)
				if id_b == GunUpgradeRef.ID_GUN:
					tanda.append("bi:%s:%s:%s:%d" % [DurabilityRef.uid(barang),
						str(GunUpgradeRef.lamp_terpasang(barang)),
						str(DurabilityRef.nilai(barang)), GunUpgradeRef.level_dura(barang)])
	var pemain := _pemain_tempatan()
	if pemain != null:
		for pakai in DurabilityRef.senarai_dipakai(pemain):
			if typeof(pakai) != TYPE_DICTIONARY:
				continue
			var d_pakai: Dictionary = pakai.get("data", {})
			tanda.append("e:%s:%s:%d" % [
				str(pakai.get("slot", "")), str(d_pakai.get("id", "")), DurabilityRef.nilai(d_pakai)])
			if str(d_pakai.get("id", "")) == GunUpgradeRef.ID_GUN:
				tanda.append("ei:%s:%s:%s:%s:%d" % [str(pakai.get("slot", "")),
					DurabilityRef.uid(d_pakai), str(GunUpgradeRef.lamp_terpasang(d_pakai)),
					str(DurabilityRef.nilai(d_pakai)), GunUpgradeRef.level_dura(d_pakai)])
	var sm = get_node_or_null("/root/SkillManager")
	if sm != null:
		tanda.append("s:%s" % str(sm.call("tanda")))
	return tanda


## Kemas kini panel secara realtime semasa terbuka: perubahan inventori kapal
## (contoh hasil lombong masuk) atau beg terus dipaparkan.
func _process(_delta: float) -> void:
	if not visible or _dalam_pindah:
		return
	_kemas_kini_avatar_pemain()
	_kemas_kini_berat()
	_kemas_kini_timer_keterangan()
	_kemas_kini_butang_kapal_pemain()
	if _seret_aktif or _slot_ditekan != null:
		return
	if _tanda_semasa() != _tanda_data:
		segarkan()


## Bina semula kedua-dua grid dan pager. Dipanggil bila panel dibuka, bila
## barang berpindah, dan bila beg berubah.
func segarkan() -> void:
	if mod_sumber == MOD_STATUS:
		_selesai_seret()
		_slot_tap_terakhir = null
		_segarkan_status()
		_kemas_kini_avatar_pemain()
		_kemas_kini_butang_kapal_pemain()
		_tanda_data = _tanda_semasa()
		return
	_selesai_seret()
	_slot_tap_terakhir = null
	_kemas_kini_ukuran_slot()
	for grid in [grid_kapal, grid_beg]:
		if not is_instance_valid(grid):
			continue
		for anak in grid.get_children():
			grid.remove_child(anak)
			anak.queue_free()

	var senarai_kapal: Array = _senarai_kapal()
	_bersih_slot_hantu()
	var senarai_beg: Array = _senarai_beg()
	_halaman_kapal = clampi(_halaman_kapal, 0, _bilangan_halaman(senarai_kapal.size()) - 1)
	_halaman_beg = clampi(_halaman_beg, 0, _bilangan_halaman(senarai_beg.size()) - 1)
	_isi_grid(grid_kapal, senarai_kapal, _halaman_kapal, true)
	_isi_grid(grid_beg, senarai_beg, _halaman_beg, false)
	_kemas_kini_pager(butang_sebelum_kapal, label_halaman_kapal, butang_selepas_kapal,
		senarai_kapal.size(), _halaman_kapal)
	_kemas_kini_pager(butang_sebelum_beg, label_halaman_beg, butang_selepas_beg,
		senarai_beg.size(), _halaman_beg)
	_kemas_kini_slot_ganti()
	_segarkan_keterangan()
	_kemas_kini_tajuk_dan_stat()
	_kemas_kini_avatar_pemain()
	_kemas_kini_berat()
	_susun_berat.call_deferred()
	_susun_butang_belah.call_deferred()
	_kemas_kini_butang_kapal_pemain()
	_susun_ikon_tab.call_deferred()
	_tanda_data = _tanda_semasa()

func _senarai_kapal() -> Array:
	var hasil: Array = []
	if kapal == null or not is_instance_valid(kapal):
		return hasil
	var simpanan = kapal.get("simpanan")
	if simpanan == null:
		return hasil
	if not _kapal_mp():
		DurabilityRef.pastikan_uid_senarai(simpanan)
	for entri in simpanan:
		if typeof(entri) != TYPE_DICTIONARY:
			continue
		if int(entri.get("kuantiti", 0)) <= 0:
			continue
		hasil.append(entri)
	return hasil

## Bilangan unit yang sedang dipakai bagi setiap id equipment. Satu unit
## disembunyikan dari grid; baki unit lain (non-stack) kekal kelihatan.
func _unit_equip_tersembunyi() -> Dictionary:
	var kira: Dictionary = {}
	# Model baharu: equip sudah pindah 1 unit keluar dari inventori, jadi baki
	# dalam beg mesti kekal kelihatan. Untuk data lama yang belum dipindah,
	# sembunyi satu unit equipped daripada grid.
	var pemain: Node = PemainTempatanRef.cari(get_tree()) if is_inside_tree() else null
	if pemain != null and bool(pemain.get_meta("equip_dipindah", false)):
		return kira
	for slot in EquipAuroraRef.SLOTS:
		if _aurora_sedang_dipakai(str(slot)):
			var id_slot: String = EquipAuroraRef.id_untuk_slot(str(slot))
			kira[id_slot] = int(kira.get(id_slot, 0)) + 1
	return kira

func _tanda_equip_dipindah() -> void:
	if not is_inside_tree():
		return
	var pemain: Node = PemainTempatanRef.cari(get_tree())
	if pemain != null:
		pemain.set_meta("equip_dipindah", true)

func _unit_equip_uid_tersembunyi() -> Dictionary:
	var kira: Dictionary = {}
	var pemain: Node = PemainTempatanRef.cari(get_tree()) if is_inside_tree() else null
	if pemain == null or bool(pemain.get_meta("equip_dipindah", false)):
		return kira
	for slot in EquipAuroraRef.SLOTS:
		if _aurora_sedang_dipakai(str(slot)):
			var u: String = EquipAuroraRef.uid_slot(pemain, str(slot))
			if u != "":
				kira[u] = true
	for slot in EquipSenjataRef.SLOTS:
		var u_tw: String = EquipSenjataRef.uid_slot(pemain, str(slot))
		if u_tw != "":
			kira[u_tw] = true
	return kira

func _senarai_beg() -> Array:
	var hasil: Array = []
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return hasil
	if not _kapal_mp():
		DurabilityRef.pastikan_uid_senarai(inv.senarai_barang)
	var sembunyi: Dictionary = _unit_equip_tersembunyi()
	var sembunyi_uid: Dictionary = _unit_equip_uid_tersembunyi()
	for barang in inv.senarai_barang:
		if typeof(barang) != TYPE_DICTIONARY:
			continue
		var banyak: int = int(barang.get("kuantiti", 0))
		if banyak <= 0:
			continue
		var id_barang: String = str(barang.get("id", ""))
		var uid_barang: String = DurabilityRef.uid(barang)
		if uid_barang != "" and bool(sembunyi_uid.get(uid_barang, false)):
			continue
		if int(sembunyi.get(id_barang, 0)) > 0:
			sembunyi[id_barang] = int(sembunyi[id_barang]) - 1
			banyak -= 1
			if banyak <= 0:
				continue
			var baki: Dictionary = (barang as Dictionary).duplicate(true)
			baki["kuantiti"] = banyak
			hasil.append(baki)
			continue
		hasil.append(barang)
	return hasil

func _bilangan_halaman(jumlah: int) -> int:
	return maxi(1, ceili(float(jumlah) / float(SLOT_SESEHALAMAN)))

func _kira_ukuran_slot() -> float:
	var rujukan: ScrollContainer = scroll_kapal
	if not is_instance_valid(rujukan):
		rujukan = scroll_beg
	if not is_instance_valid(rujukan) or rujukan.size.x <= 0.0 or rujukan.size.y <= 0.0:
		return SAIZ_SLOT_LALAI
	var lebar: float = rujukan.size.x - JIDAR_SKROL - JIDAR_GRID * (KOLUM_GRID - 1)
	var tinggi: float = rujukan.size.y - JIDAR_GRID * (BARIS_GRID - 1)
	var sisi: float = minf(lebar / KOLUM_GRID, tinggi / BARIS_GRID)
	var maks: float = SAIZ_SLOT_MAKS
	if adalah_mod_pemain(mod_sumber):
		maks = SAIZ_SLOT_MAKS_PEMAIN
	return clampf(sisi, SAIZ_SLOT_MIN, maks)

func _kemas_kini_ukuran_slot() -> void:
	var sisi: float = _kira_ukuran_slot()
	if absf(sisi - _ukuran_slot) < 0.5:
		return
	_ukuran_slot = sisi
	_seret.set_ukuran_slot(sisi)

func _on_grid_resized() -> void:
	if _seret_aktif or _dalam_pindah:
		return
	if absf(_kira_ukuran_slot() - _ukuran_slot) < 0.5:
		_susun_ikon_tab.call_deferred()
		_susun_butang_belah.call_deferred()
		return
	segarkan()

func _isi_grid(grid: GridContainer, senarai: Array, halaman: int,
		dari_kapal: bool) -> void:
	if not is_instance_valid(grid):
		return
	var mula: int = halaman * SLOT_SESEHALAMAN
	for i in range(SLOT_SESEHALAMAN):
		var indeks: int = mula + i
		if indeks < senarai.size():
			grid.add_child(_bina_slot(senarai[indeks], dari_kapal))
		else:
			grid.add_child(_bina_slot_kosong())

func _kemas_kini_pager(butang_sebelum: Button, label_halaman: Label,
		butang_selepas: Button, jumlah: int, halaman: int) -> void:
	var jumlah_halaman: int = _bilangan_halaman(jumlah)
	if is_instance_valid(label_halaman):
		label_halaman.text = "%d/%d" % [halaman + 1, jumlah_halaman]
	if is_instance_valid(butang_sebelum):
		butang_sebelum.disabled = halaman <= 0
	if is_instance_valid(butang_selepas):
		butang_selepas.disabled = halaman >= jumlah_halaman - 1

func _tukar_halaman_kapal(langkah: int) -> void:
	_halaman_kapal = clampi(_halaman_kapal + langkah, 0,
		_bilangan_halaman(_senarai_kapal().size()) - 1)
	segarkan()
	Sfx.mainkan("klik", -8.0)

func _tukar_halaman_beg(langkah: int) -> void:
	_halaman_beg = clampi(_halaman_beg + langkah, 0,
		_bilangan_halaman(_senarai_beg().size()) - 1)
	segarkan()
	Sfx.mainkan("klik", -8.0)

## Tab: tukar tab Ship Inventory (Inventory <-> Ship Stats).
func tukar_tab_pintasan() -> bool:
	if not visible or is_queued_for_deletion():
		return false
	if mod_sumber != "kapal" or not is_instance_valid(paparan_stat):
		return false
	_pilih_tab("stat" if tab_aktif == "inventori" else "inventori")
	return true

## Kiri/kanan: tukar halaman pager < > yang aktif. Guna grid sumber item
## terpilih bila kedua-dua grid ada lebih daripada satu halaman; jika tidak,
## grid atas (kapal/beg/storan) diutamakan, kemudian grid pemain.
func tukar_halaman_pintasan(langkah: int) -> bool:
	if not visible or is_queued_for_deletion():
		return false
	var atas_total: int = 0
	var bawah_total: int = 0
	if mod_sumber != MOD_PEMAIN and is_instance_valid(pager_kapal):
		atas_total = _bilangan_halaman(_senarai_kapal().size())
	if is_instance_valid(pager_beg):
		bawah_total = _bilangan_halaman(_senarai_beg().size())
	var guna_bawah: bool = mod_sumber == MOD_PEMAIN
	if not guna_bawah and atas_total > 1 and bawah_total > 1:
		guna_bawah = not _id_keterangan.is_empty() and not _dari_kapal_keterangan
	elif not guna_bawah:
		guna_bawah = atas_total <= 1 and bawah_total > 1
	if guna_bawah and bawah_total > 1:
		var tujuan_b: int = clampi(_halaman_beg + langkah, 0, bawah_total - 1)
		if tujuan_b == _halaman_beg:
			return false
		_tukar_halaman_beg(langkah)
		return true
	if not guna_bawah and atas_total > 1:
		var tujuan_a: int = clampi(_halaman_kapal + langkah, 0, atas_total - 1)
		if tujuan_a == _halaman_kapal:
			return false
		_tukar_halaman_kapal(langkah)
		return true
	return false

func _jidar_ikon_slot() -> int:
	return maxi(1, int(round(_ukuran_slot * 0.1)))

func _saiz_fon_slot() -> int:
	return clampi(int(round(_ukuran_slot * 0.33)), 5, 9)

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
	# Jangan padankan ikut id sahaja kerana dua slot jenis sama mesti kekal
	# berasingan (satu klik/drag tidak boleh menanda atau memindah kedua-duanya).
	if InventoriSusunRef.boleh_stack(id):
		return false
	var u1: String = DurabilityRef.uid(data_slot)
	var u2: String = DurabilityRef.uid(data_pilihan)
	if u1 != "" or u2 != "":
		return u1 != "" and u1 == u2
	return false

func _bina_slot(data: Dictionary, dari_kapal: bool) -> SlotGrid:
	var slot := SlotGrid.new()
	slot.data = data
	slot.dari_kapal = dari_kapal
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
	var tekstur = GunUpgradeRef.ikon(data)
	if tekstur is Texture2D:
		ikon.texture = tekstur
	jidar.add_child(ikon)
	slot.add_child(jidar)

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
	jumlah.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lapisan.add_child(jumlah)
	DurabilityRef.pasang_penanda(slot, data)

	slot.tooltip_text = _nama_paparan_item(data)
	slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slot.gui_input.connect(_on_slot_gui_input.bind(slot))
	return slot

func _bina_slot_kosong() -> SlotGrid:
	var slot := SlotGrid.new()
	_hiaskan_slot(slot)
	# Slot kosong boleh ditekan untuk clear pilihan semasa.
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
	slot.add_theme_stylebox_override("panel", _gaya_slot(terpilih))

func _gaya_slot(terpilih: bool) -> StyleBoxFlat:
	var gaya := StyleBoxFlat.new()
	gaya.bg_color = WARNA_SLOT_TERPILIH if terpilih else WARNA_SLOT
	gaya.border_color = WARNA_BINGKAI_TERPILIH if terpilih else WARNA_BINGKAI_SLOT
	gaya.set_border_width_all(3 if terpilih else 1)
	gaya.set_corner_radius_all(3)
	gaya.set_content_margin_all(1.0)
	return gaya

# ==========================================================
# TAP, DOUBLE TAP DAN SERET
# ==========================================================
func _on_slot_gui_input(event: InputEvent, slot: SlotGrid) -> void:
	# Sama seperti storage: hanya MouseButton (sentuhan diemulasi mouse)
	# supaya tidak ada double-trigger pada peranti sentuh.
	var tekan: bool = (event is InputEventMouseButton
		and event.button_index == MOUSE_BUTTON_LEFT
		and event.pressed)
	if not tekan:
		return
	get_viewport().set_input_as_handled()
	_seret.tekan(slot, event.position)

func _input(event: InputEvent) -> void:
	if _kendali_slot(event):
		get_viewport().set_input_as_handled()
		return

func _kendali_slot(event: InputEvent) -> bool:
	return _seret.kendalikan(event)

func _selesai_tekan(pos: Vector2) -> void:
	var slot = _seret.slot_ditekan
	var seret: bool = _seret.seret_aktif
	_seret.selesai()
	_lepas_seret_slot(slot, pos, seret)

func _lepas_seret_slot(slot, pos: Vector2, seret: bool) -> void:
	if not is_instance_valid(slot):
		return
	if seret:
		if slot.adalah_equip:
			if _pos_dalam_kawasan(grid_beg, pos):
				if mod_sumber == MOD_EQUIPMENT and not _slot_ganti_untuk(slot).is_empty():
					# Slot Equipment: seret keluar ke beg = tanggal item dalam slot itu.
					_tanggal_item_equip(slot.data, _slot_ganti_untuk(slot))
				elif mod_sumber == MOD_TOOLS_WEAPON:
					_tanggal_item_equip(slot.data, _slot_ganti_untuk(slot))
			return
		if _slot_ganti_aktif():
			# Slot Equipment / Tool / Weapon: lepas item dari beg ke slot
			# yang sepadan dengan item = pasang. Guna semakan ikut jenis item
			# supaya slot jiran yang bertindih toleransi tidak menang secara salah.
			var id_sasaran: String = _slot_ganti_sasaran_di_pos(slot.data, pos)
			if not id_sasaran.is_empty():
				_pasang_ke_slot_equipment(slot.data, id_sasaran)
			return
		if _cuba_gabung_slot(slot, pos):
			return
		var sasaran = _grid_sasaran_untuk(slot, pos)
		if sasaran == grid_kapal:
			_simpan(slot.data)
		elif sasaran == grid_beg:
			_ambil(slot.data)
		return

	var masa := Time.get_ticks_msec() / 1000.0
	if _slot_tap_terakhir == slot and masa - _masa_tap_terakhir <= SELA_DOUBLE_TAP:
		_slot_tap_terakhir = null
		_masa_tap_terakhir = 0.0
		if slot.adalah_equip:
			if mod_sumber == MOD_TOOLS_WEAPON:
				# Slot Left Hand / Right Hand / Drone: double-tap = unequip ke beg.
				_tanggal_item_equip(slot.data, _slot_ganti_untuk(slot))
			elif mod_sumber == MOD_EQUIPMENT:
				# Slot Equipment: double-tap = tanggal item Aurora.
				var data_slot: Dictionary = _data_slot_ganti(_slot_ganti_untuk(slot))
				if not data_slot.is_empty() \
						and EquipAuroraRef.slot_untuk_id(str(data_slot.get("id", ""))) != "":
					_tanggal_aurora(data_slot)
		elif mod_sumber == MOD_TOOLS_WEAPON and not slot.dari_kapal and not slot.adalah_equip:
			_pilih_untuk_slot_tool_weapon(slot.data)
		elif mod_sumber != MOD_TOOLS_WEAPON and not slot.dari_kapal and not slot.adalah_equip \
				and _boleh_equip_tw_dari_pemain(str(slot.data.get("id", ""))):
			# Double-tap dron/Gun dalam Player Inventory = equip ke slot Weapon.
			_pilih_untuk_slot_tool_weapon(slot.data)
		elif not slot.dari_kapal and EquipAuroraRef.slot_untuk_id(str(slot.data.get("id", ""))) != "":
			# Double tap item Aurora dalam grid = pasang ke slot Equipment.
			_pasang_aurora(slot.data)
		else:
			_pindah_satu(slot.data, slot.dari_kapal)
		return
	_slot_tap_terakhir = slot
	_masa_tap_terakhir = masa
	if slot.adalah_equip:
		if not slot.data.is_empty():
			_papar_keterangan(slot.data, false, slot)
		else:
			_kosongkan_keterangan()
		return
	_papar_keterangan(slot.data, slot.dari_kapal, slot)

func _induk_lapisan_seret() -> Node:
	var nod: Node = get_parent()
	while nod != null and not (nod is CanvasLayer):
		nod = nod.get_parent()
	if nod != null:
		return nod
	return get_parent()

func _bina_lapisan_seret() -> void:
	if not is_inside_tree():
		return
	var induk := _induk_lapisan_seret()
	if induk == null:
		return
	_seret.pasang(induk, _ukuran_slot, _kawasan_sasaran_seret,
		_lepas_seret_slot)

func angkat_lapisan_seret() -> void:
	_seret.angkat_lapisan()

func _mula_seret() -> void:
	_seret.mula()

func _gerak_seret(pos: Vector2) -> void:
	_seret.gerak(pos)

## Cari slot grid (kapal/beg atau Player) di bawah pos lepas seret.
func _slot_sasaran_di_pos(pos: Vector2):
	for grid in [grid_kapal, grid_beg]:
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

## Cuba gabung stack ke slot sasaran yang id sama. Pulang true jika sasaran
## ialah slot id sama dan penggabungan dikendalikan (termasuk had berat 0).
func _cuba_gabung_slot(slot, pos: Vector2) -> bool:
	if not is_instance_valid(slot) or slot.adalah_equip:
		return false
	var sasaran_slot = _slot_sasaran_di_pos(pos)
	if sasaran_slot == null or sasaran_slot == slot or sasaran_slot.adalah_equip:
		return false
	var sumber: Dictionary = slot.data if typeof(slot.data) == TYPE_DICTIONARY else {}
	var sasaran: Dictionary = sasaran_slot.data if typeof(sasaran_slot.data) == TYPE_DICTIONARY else {}
	if not InventoriSusunRef.boleh_gabung_entri(sumber, sasaran):
		return false
	return _gabung_slot(slot, sasaran_slot)

func _mp_klien_gabung() -> bool:
	if not NetworkManager.aktif or NetworkManager.mod_server:
		return false
	return adalah_mod_pemain(mod_sumber) or _kapal_mp()

func _senarai_untuk_dari(dari_kapal: bool) -> Array:
	if dari_kapal:
		if kapal == null or not is_instance_valid(kapal):
			return []
		var s = kapal.get("simpanan")
		return s if typeof(s) == TYPE_ARRAY else []
	return _senarai_inventori_pemain()

func _cari_entri_dalam_senarai(senarai: Array, data: Dictionary):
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
	var sumber_dari_kapal: bool = bool(slot.dari_kapal)
	var sasaran_dari_kapal: bool = bool(sasaran_slot.dari_kapal)
	var sumber_tok: String = "pemain" if not sumber_dari_kapal else ("beg" if mod_sumber == "beg" else "kapal")
	var sasaran_tok: String = "pemain" if not sasaran_dari_kapal else ("beg" if mod_sumber == "beg" else "kapal")
	var senarai_s: Array = _senarai_untuk_dari(sumber_dari_kapal)
	var senarai_t: Array = _senarai_untuk_dari(sasaran_dari_kapal)
	var mentah_s = _cari_entri_dalam_senarai(senarai_s, slot.data)
	var mentah_t = _cari_entri_dalam_senarai(senarai_t, sasaran_slot.data)
	if mentah_s == null or mentah_t == null or is_same(mentah_s, mentah_t):
		return false
	if _mp_klien_gabung():
		var idx_s: int = _cari_indeks_entri_gabung(senarai_s, slot.data)
		var idx_t: int = _cari_indeks_entri_gabung(senarai_t, sasaran_slot.data)
		if idx_s < 0 or idx_t < 0:
			return false
		var mesej := {
			"type": "inventori_gabung",
			"id": id_item,
			"sumber": sumber_tok, "sumber_indeks": idx_s,
			"sasaran": sasaran_tok, "sasaran_indeks": idx_t,
		}
		if kapal != null and is_instance_valid(kapal) and kapal.has_meta("id_server"):
			mesej["kapal"] = int(kapal.get_meta("id_server", 0))
		NetworkManager.send(mesej)
		Sfx.mainkan("klik", -8.0)
		return true
	var sumber: Dictionary = mentah_s
	var sasaran: Dictionary = mentah_t
	var diminta: int = int(sumber.get("kuantiti", 0))
	var jumlah: int = diminta
	if sumber_tok != sasaran_tok:
		if sasaran_tok == "pemain":
			jumlah = _kuantiti_ikut_berat("pemain", id_item, diminta)
		elif sasaran_tok == "kapal":
			jumlah = _kuantiti_ikut_berat("kapal", id_item, diminta)
	if jumlah < 0:
		jumlah = 0
	if jumlah <= 0:
		return true
	var berhenti: bool = sasaran_tok == "kapal" and mod_sumber == "kapal"
	var dalam_sebelum: bool = _dalam_pindah
	_dalam_pindah = true
	var pindah: int = InventoriSusunRef.gabung_ke_entri(sumber, sasaran, jumlah, berhenti)
	if pindah > 0 and int(sumber.get("kuantiti", 0)) <= 0:
		_buang_entri_gabung(senarai_s, sumber)
	if pindah > 0:
		if (sumber_tok == "pemain" or sasaran_tok == "pemain") and inv != null \
				and inv.has_method("kemas_kini_selepas_batch"):
			inv.call("kemas_kini_selepas_batch")
		if (sumber_dari_kapal or sasaran_dari_kapal) and kapal != null and is_instance_valid(kapal) \
				and kapal.has_signal("simpanan_dikemaskini"):
			kapal.emit_signal("simpanan_dikemaskini")
	_dalam_pindah = dalam_sebelum
	Sfx.mainkan("klik", -8.0)
	segarkan()
	return true

func _grid_sasaran_untuk(slot, pos: Vector2):
	if not is_instance_valid(slot):
		return null
	var sasaran = grid_beg if slot.get("dari_kapal") == true else grid_kapal
	if not is_instance_valid(sasaran):
		return null
	var kotak: Rect2 = _kawasan_nampak(sasaran)
	if kotak.size.x <= 0.0 or kotak.size.y <= 0.0:
		return null
	if not kotak.has_point(pos):
		return null
	return sasaran

func _kawasan_nampak(grid) -> Rect2:
	var kotak: Rect2 = grid.get_global_rect()
	var skrol = scroll_kapal if grid == grid_kapal else scroll_beg
	if is_instance_valid(skrol):
		kotak = kotak.intersection(skrol.get_global_rect())
	return kotak

func _kawasan_sasaran_seret(slot, pos: Vector2) -> Rect2:
	if is_instance_valid(slot) and slot.adalah_equip:
		var kotak_beg: Rect2 = _kawasan_nampak(grid_beg)
		if kotak_beg.size.x > 0.0 and kotak_beg.size.y > 0.0 and kotak_beg.has_point(pos):
			return kotak_beg
		return Rect2()
	if _slot_ganti_aktif():
		# Slot Equipment / Tool / Weapon di bawah jari (atau ikon terapung)
		# mengikut peraturan highlight yang sama seperti grid Storage/Ship.
		# Equipment hanya menyerlahkan slot yang betul di bawah kursor. Tool /
		# Weapon mengekalkan fallback slot auto apabila jari di slot tidak sah.
		var id_sasaran: String = _slot_ganti_sasaran_di_pos(slot.data, pos)
		if id_sasaran.is_empty() and mod_sumber == MOD_TOOLS_WEAPON:
			id_sasaran = _slot_ganti_sasaran_untuk(slot.data)
		if id_sasaran.is_empty():
			return Rect2()
		return _slot_ganti_rect(id_sasaran)
	var sasaran = _grid_sasaran_untuk(slot, pos)
	if sasaran == null:
		return Rect2()
	return _kawasan_nampak(sasaran)

func _pos_dalam_kawasan(grid, pos: Vector2) -> bool:
	if not is_instance_valid(grid):
		return false
	var kotak: Rect2 = _kawasan_nampak(grid)
	return kotak.size.x > 0.0 and kotak.size.y > 0.0 and kotak.has_point(pos)

## Slot Equipment yang sepadan untuk satu item (Aurora ikut bahagiannya,
## untuk slot Body). "" jika item bukan item peralatan.
func _slot_ganti_sasaran_untuk(data) -> String:
	if typeof(data) != TYPE_DICTIONARY:
		return ""
	var id_item: String = str((data as Dictionary).get("id", ""))
	if id_item == "":
		return ""
	if mod_sumber == MOD_TOOLS_WEAPON:
		return _slot_auto_untuk_id(id_item)
	if mod_sumber != MOD_EQUIPMENT:
		return ""
	var slot_aurora: String = EquipAuroraRef.slot_untuk_id(id_item)
	if slot_aurora != "":
		return slot_aurora
	return ""

## Slot Equipment / Tool / Weapon sah untuk item ini di bawah titik jari atau
## ikon terapung (20 px di atas jari). "" jika tiada.
func _slot_ganti_sasaran_di_pos(data, pos: Vector2) -> String:
	if typeof(data) != TYPE_DICTIONARY:
		return ""
	var id_item: String = str((data as Dictionary).get("id", ""))
	if id_item.is_empty():
		return ""
	var id_tetap: String = _slot_ganti_sasaran_untuk(data)
	if id_tetap.is_empty():
		return ""
	var titik_semak: Array = [pos, pos - Vector2(0.0, JARAK_IKON_SERET)]
	# 1) Tepat di atas satu slot: sah -> slot itu; tidak sah (cth. Drill di
	#    slot Drone) -> tiada sasaran supaya pemanggil guna slot auto, bukan
	#    slot jiran yang hanya bertindih dalam toleransi grow.
	for titik in titik_semak:
		for id in _slot_ganti.keys():
			var id_slot: String = str(id)
			var kotak: Rect2 = _slot_ganti_rect(id_slot)
			if kotak.size.x <= 0.0 or kotak.size.y <= 0.0:
				continue
			if kotak.has_point(titik):
				if _slot_ganti_sah_untuk(id_slot, id_item, id_tetap):
					return id_slot
				return ""
	# 2) Toleransi sasaran di sekeliling slot sah (ikon terapung di atas jari).
	#    Pilih slot sah yang pusatnya paling dekat supaya dua tangan yang
	#    kotaknya bertindih tolerance tidak memilih slot salah ikut susunan.
	for titik in titik_semak:
		var terbaik: String = ""
		var jarak_terbaik: float = INF
		for id in _slot_ganti.keys():
			var id_slot: String = str(id)
			if not _slot_ganti_sah_untuk(id_slot, id_item, id_tetap):
				continue
			var kotak: Rect2 = _slot_ganti_rect(id_slot)
			if kotak.size.x <= 0.0 or kotak.size.y <= 0.0:
				continue
			if kotak.grow(JARAK_SASAR_EQUIP).has_point(titik):
				var jarak: float = kotak.get_center().distance_squared_to(titik)
				if jarak < jarak_terbaik:
					jarak_terbaik = jarak
					terbaik = id_slot
		if terbaik != "":
			return terbaik
	return ""

## Benar bila satu slot Equipment / Tool / Weapon sah untuk item tersebut.
func _slot_ganti_sah_untuk(id_slot: String, id_item: String, id_tetap: String) -> bool:
	if mod_sumber == MOD_TOOLS_WEAPON:
		return EquipSenjataRef.slot_sah_untuk_id(id_item, id_slot)
	return id_slot == id_tetap

func _slot_ganti_rect(id_slot: String) -> Rect2:
	if not _slot_ganti.has(id_slot):
		return Rect2()
	var slot: SlotGrid = _slot_ganti[id_slot].get("slot")
	if not is_instance_valid(slot):
		return Rect2()
	return slot.get_global_rect()

## Slot Equipment yang berada dekat titik jari/ikon terapung. Titik jari terus
## diutamakan; titik ikon terapung (20 px di atas jari) dipakai jika tiada.
## Kotak tepat disemak dahulu, kemudian tolerance ikut slot terdekat supaya
## tetapan grid 2 kolum yang rapat tidak memulangkan slot jiran.
func _slot_ganti_di_pos(pos: Vector2) -> String:
	for titik in [pos, pos - Vector2(0.0, JARAK_IKON_SERET)]:
		for id in _slot_ganti.keys():
			var kotak: Rect2 = _slot_ganti_rect(str(id))
			if kotak.size.x <= 0.0 or kotak.size.y <= 0.0:
				continue
			if kotak.has_point(titik):
				return str(id)
	for titik in [pos, pos - Vector2(0.0, JARAK_IKON_SERET)]:
		var terbaik: String = ""
		var jarak_terbaik: float = INF
		for id in _slot_ganti.keys():
			var kotak: Rect2 = _slot_ganti_rect(str(id))
			if kotak.size.x <= 0.0 or kotak.size.y <= 0.0:
				continue
			if kotak.grow(JARAK_SASAR_EQUIP).has_point(titik):
				var jarak: float = kotak.get_center().distance_squared_to(titik)
				if jarak < jarak_terbaik:
					jarak_terbaik = jarak
					terbaik = str(id)
		if terbaik != "":
			return terbaik
	return ""

## Lepas item peralatan ke slot Equipment yang sepadan (drag dari beg).
## Item Aurora hanya mengisi bahagiannya sendiri. Di slot Body, Basic EVA Suit
## saling menggantikan (tukar item).
func _pasang_ke_slot_equipment(data: Dictionary, id_sasaran: String) -> void:
	if id_sasaran == "":
		return
	var id_item: String = str(data.get("id", ""))
	if mod_sumber == MOD_TOOLS_WEAPON:
		if not EquipSenjataRef.slot_sah_untuk_id(id_item, id_sasaran):
			return
		_pasang_tool_weapon(data, id_sasaran)
		return
	if mod_sumber != MOD_EQUIPMENT:
		return
	var slot_aurora: String = EquipAuroraRef.slot_untuk_id(id_item)
	if slot_aurora != "":
		# Satu item Aurora hanya untuk bahagiannya sendiri.
		if slot_aurora != id_sasaran:
			return
		_pasang_aurora(data)
		return

## Tanggal item peralatan yang dipaparkan dalam satu slot Equipment.
func _tanggal_item_equip(data: Dictionary, slot_id: String = "") -> void:
	if data.is_empty():
		return
	var id_item: String = str(data.get("id", ""))
	if mod_sumber == MOD_TOOLS_WEAPON:
		_tanggal_tool_weapon(data, slot_id)
		return
	if EquipAuroraRef.slot_untuk_id(id_item) != "":
		_tanggal_aurora(data)

func _mp_klien_aktif() -> bool:
	return NetworkManager.aktif and not NetworkManager.mod_server and NetworkManager.is_ready

func _bilangan_di_beg(id_item: String) -> int:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return 0
	return int(inv.bilangan_item(id_item))

func _buang_satu_dari_beg(id_item: String, data: Dictionary = {}) -> bool:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null or _bilangan_di_beg(id_item) <= 0:
		return false
	if not data.is_empty() and not InventoriSusunRef.boleh_stack(id_item):
		var arr = inv.get("senarai_barang")
		if typeof(arr) == TYPE_ARRAY:
			DurabilityRef.pastikan_uid_senarai(arr)
			var idx: int = DurabilityRef.cari_indeks_identiti(arr, data)
			if idx >= 0 and str((arr as Array)[idx].get("id", "")) == id_item:
				var uid_e: String = DurabilityRef.uid((arr as Array)[idx])
				if _mp_klien_aktif():
					if uid_e != "":
						NetworkManager.inventori_buang(id_item, 1, uid_e)
						return true
				else:
					(arr as Array).remove_at(idx)
					inv.inventory_dikemaskini.emit()
					return true
	return bool(inv.tolak_item(id_item, 1))

func _pulang_satu_ke_beg(data: Dictionary) -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null or data.is_empty():
		return
	inv.tambah_item(data, true)
	inv.kemas_kini_selepas_batch()

## Benar bila satu bahagian Aurora sedang dipakai pada pemain.
func _aurora_sedang_dipakai(slot: String) -> bool:
	if slot == "":
		return false
	if not is_inside_tree():
		return false
	var pemain: Node = PemainTempatanRef.cari(get_tree())
	if pemain == null:
		return false
	return EquipAuroraRef.slot_aktif(pemain, slot)

func _data_aurora_semasa(id_item: String) -> Dictionary:
	var slot: String = EquipAuroraRef.slot_untuk_id(id_item)
	if slot == "":
		return {}
	var pemain: Node = _pemain_tempatan()
	if pemain != null and EquipAuroraRef.slot_aktif(pemain, slot):
		var data_eq: Dictionary = DurabilityRef.data_aurora(pemain, slot)
		if not data_eq.is_empty():
			var def: Dictionary = EquipAuroraRef.data_item(slot)
			if not (data_eq.get("ikon") is Texture2D):
				data_eq["ikon"] = def.get("ikon")
			if str(data_eq.get("ikon_path", "")) == "":
				data_eq["ikon_path"] = str(def.get("ikon_path", ""))
			var nama_eq: String = EquipAuroraRef.nama_paparan(id_item)
			if nama_eq != "":
				data_eq["nama"] = nama_eq
			elif str(data_eq.get("nama", "")) == "":
				data_eq["nama"] = str(def.get("nama", ""))
			if int(data_eq.get("kuantiti", 0)) <= 0:
				data_eq["kuantiti"] = 1
			return data_eq
	var senarai: Array = _senarai_inventori_pemain()
	var entri: Dictionary = EquipAuroraRef.cari_entri(senarai, id_item)
	if not entri.is_empty():
		return entri
	return EquipAuroraRef.data_item(slot)

## Data item Aurora yang sedang dipakai untuk satu slot Equipment. Kosong jika
## tiada. Data definisi dipakai sebagai sandaran supaya ikon dan visual kekal
## walaupun sinkron inventori (MP) belum tiba; equipment tidak ditanggalkan
## secara senyap di sini.
func _data_aurora_slot(slot: String) -> Dictionary:
	if not _aurora_sedang_dipakai(slot):
		return {}
	var id_item: String = EquipAuroraRef.id_untuk_slot(slot)
	var data: Dictionary = _data_aurora_semasa(id_item)
	var def: Dictionary = EquipAuroraRef.data_item(slot)
	if data.is_empty():
		data = def
	if not (data.get("ikon") is Texture2D):
		data["ikon"] = def.get("ikon")
	if str(data.get("id", "")).is_empty():
		data["id"] = id_item
	var nama_slot: String = EquipAuroraRef.nama_paparan(id_item)
	if nama_slot != "":
		data["nama"] = nama_slot
	elif str(data.get("nama", "")).is_empty():
		data["nama"] = def.get("nama", "")
	if str(data.get("ikon_path", "")).is_empty():
		data["ikon_path"] = def.get("ikon_path", "")
	if str(data.get("scene_path", "")) == "":
		data["scene_path"] = ""
	if int(data.get("kuantiti", 0)) <= 0:
		data["kuantiti"] = 1
	var pm_a: Node = _pemain_tempatan()
	if pm_a != null and EquipAuroraRef.slot_aktif(pm_a, slot):
		data["durability"] = EquipAuroraRef.dura_slot(pm_a, slot)
		var u_slot: String = EquipAuroraRef.uid_slot(pm_a, slot)
		if u_slot != "":
			data["uid"] = u_slot
	else:
		DurabilityRef.siapkan(data)
	return data

func _set_aurora_slot(slot: String, aktif: bool) -> void:
	if not is_inside_tree() or slot == "":
		return
	var pemain: Node = PemainTempatanRef.cari(get_tree())
	if pemain == null:
		return
	EquipAuroraRef.set_slot(pemain, slot, aktif)

func _pasang_aurora(data: Dictionary) -> void:
	if mod_sumber != MOD_PEMAIN and mod_sumber != MOD_EQUIPMENT:
		return
	var id_item: String = str(data.get("id", ""))
	var slot: String = EquipAuroraRef.slot_untuk_id(id_item)
	if slot == "":
		return
	var sudah: bool = _aurora_sedang_dipakai(slot)
	var pm_eq: Node = _pemain_tempatan()
	var data_lama_eq: Dictionary = DurabilityRef.data_aurora(pm_eq, slot) if sudah and pm_eq != null else {}
	if sudah:
		var u_lama: String = DurabilityRef.uid(data_lama_eq)
		var u_baru: String = DurabilityRef.uid(data)
		if u_baru != "" and u_lama == u_baru:
			return
		if not data_lama_eq.is_empty() and DurabilityRef.nilai(data_lama_eq) >= DurabilityRef.nilai(data):
			return
	if _bilangan_di_beg(id_item) <= 0:
		return
	if DurabilityRef.nilai(data) <= 0:
		return
	var mp: bool = _mp_klien_aktif()
	if mp:
		_set_aurora_slot(slot, true)
		var pm_am: Node = _pemain_tempatan()
		if pm_am != null:
			EquipAuroraRef.set_dura(pm_am, slot, DurabilityRef.nilai(data))
			EquipAuroraRef.set_uid(pm_am, slot, DurabilityRef.uid(data))
		NetworkManager.equip_aksi(id_item, slot, true, DurabilityRef.nilai(data), DurabilityRef.uid(data))
	else:
		var dalam_sebelum: bool = _dalam_pindah
		_dalam_pindah = true
		var ok_buang: bool = _buang_satu_dari_beg(id_item, data)
		if ok_buang:
			if sudah and not data_lama_eq.is_empty():
				_pulang_satu_ke_beg(data_lama_eq)
			_set_aurora_slot(slot, true)
			var pm_as: Node = _pemain_tempatan()
			if pm_as != null:
				EquipAuroraRef.set_dura(pm_as, slot, DurabilityRef.nilai(data))
				EquipAuroraRef.set_uid(pm_as, slot, DurabilityRef.uid(data))
		_dalam_pindah = dalam_sebelum
		if not ok_buang:
			return
	_tanda_equip_dipindah()
	Sfx.mainkan("klik", -8.0)
	segarkan()

func _tanggal_aurora(data: Dictionary) -> void:
	if mod_sumber != MOD_PEMAIN and mod_sumber != MOD_EQUIPMENT:
		return
	var slot: String = EquipAuroraRef.slot_untuk_id(str(data.get("id", "")))
	if slot == "" or not _aurora_sedang_dipakai(slot):
		return
	var pm_au: Node = _pemain_tempatan()
	var data_pulang: Dictionary = DurabilityRef.data_aurora(pm_au, slot) if pm_au != null else EquipAuroraRef.data_item(slot)
	var uid_pulang: String = DurabilityRef.uid(data_pulang)
	var dura_pulang: int = DurabilityRef.nilai(data_pulang)
	_set_aurora_slot(slot, false)
	if _mp_klien_aktif():
		NetworkManager.equip_aksi(str(data.get("id", EquipAuroraRef.id_untuk_slot(slot))), slot, false, dura_pulang, uid_pulang)
	else:
		_pulang_satu_ke_beg(data_pulang)
	_tanda_equip_dipindah()
	Sfx.mainkan("klik", -8.0)
	segarkan()

func _selesai_seret() -> void:
	_seret.selesai()

# ==========================================================
# KETERANGAN BARANG
# ==========================================================
func _teks_butiran(data: Dictionary) -> String:
	var id_item := str(data.get("id", ""))
	var kuantiti: int = int(data.get("kuantiti", 0))
	var ada_baki: bool = false
	var baki := ""
	if StatusPemainRef.adalah_makanan_bertimer(id_item):
		baki = StatusPemainRef.teks_baki_masa(data)
		ada_baki = baki != ""
	# Info Player: item durable satu unit papar penerangan tool di bawah nama,
	# tanpa "1 units"; baris durability + weight diurus di _maklumat_item_bbcode.
	if adalah_mod_pemain(mod_sumber):
		if DurabilityRef.ada(id_item):
			return StatusPemainRef.penerangan_item(data)
		# Item satu unit tanpa timer tidak perlu "1 units"; baris Weight di bawah nama.
		if kuantiti <= 1 and not ada_baki:
			return ""
	var teks := ""
	if mod_sumber == "beg":
		teks = "%d units - double-tap to take 1" % kuantiti
	else:
		teks = "%d units" % kuantiti
	if ada_baki:
		teks += " - Expires in %s" % baki
	if not adalah_mod_pemain(mod_sumber):
		teks += DurabilityRef.teks_butiran(data)
	return teks

## Baris maklumat RichTextLabel. Mod Player: durability dahulu, kemudian
## weight (cth "Durability 25/100   Weight 2"). Mod lain kekal seperti sedia ada.
func _maklumat_item_bbcode(data: Dictionary) -> String:
	var maklumat := StatusPemainRef.teks_maklumat_item_bbcode(data)
	if not adalah_mod_pemain(mod_sumber):
		return maklumat
	var id_item := str(data.get("id", ""))
	if not DurabilityRef.ada(id_item):
		return maklumat
	var teks_dura := "Durability %d/%d" % [DurabilityRef.nilai(data), DurabilityRef.maks(data)]
	var dura := "[color=#%s]%s[/color]" % [
		StatusPemainRef.WARNA_MAKLUMAT_WEIGHT.to_html(false), teks_dura]
	if maklumat == "":
		return dura
	return dura + "   " + maklumat

func _bina_teks_keterangan(kotak: HBoxContainer) -> void:
	# Pembalut tetap 50 px: kandungan banyak/sedikit stat tidak mengubah saiz,
	# border atau kedudukan kotak Keterangan.
	var bungkus := Control.new()
	bungkus.name = "TeksKeterangan"
	bungkus.custom_minimum_size = Vector2(0.0,
		TINGGI_KETERANGAN_PEMAIN if adalah_mod_pemain(mod_sumber) else 50.0)
	bungkus.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bungkus.clip_contents = true
	bungkus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kotak.add_child(bungkus)
	var teks := VBoxContainer.new()
	teks.name = "IsiKeterangan"
	teks.add_theme_constant_override("separation", 0)
	teks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	teks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bungkus.add_child(teks)

	label_nama = Label.new()
	label_nama.name = "LabelNama"
	label_nama.theme_type_variation = &""
	label_nama.add_theme_font_size_override("font_size", 10)
	label_nama.text = TEKS_KETERANGAN_KOSONG
	label_nama.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_nama.max_lines_visible = 2
	teks.add_child(label_nama)

	label_butiran = Label.new()
	label_butiran.name = "LabelButiran"
	label_butiran.add_theme_font_size_override("font_size", 8)
	label_butiran.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_butiran.max_lines_visible = 2
	teks.add_child(label_butiran)

	label_maklumat = _cipta_label_maklumat()
	teks.add_child(label_maklumat)

func _cipta_label_maklumat() -> RichTextLabel:
	var label := RichTextLabel.new()
	label.name = "LabelMaklumat"
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.custom_minimum_size = Vector2(0.0, 12.0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("normal_font_size", StatusPemainRef.SAIZ_FON_MAKLUMAT)
	label.add_theme_color_override("default_color", StatusPemainRef.WARNA_MAKLUMAT_WEIGHT)
	label.visible = false
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _kemas_kini_teks_keterangan(data: Dictionary) -> void:
	if is_instance_valid(label_butiran):
		var teks := _teks_butiran(data)
		label_butiran.text = teks
		label_butiran.visible = teks != ""
	var maklumat := _maklumat_item_bbcode(data)
	if is_instance_valid(label_maklumat):
		label_maklumat.text = maklumat
		label_maklumat.visible = maklumat != ""

func _kemas_kini_timer_keterangan() -> void:
	if _id_keterangan.is_empty() or not is_instance_valid(label_butiran):
		return
	var data = _cari_data_keterangan(_dari_kapal_keterangan)
	if data == null:
		data = _cari_data_keterangan(not _dari_kapal_keterangan)
	if data == null:
		return
	var teks := _teks_butiran(data)
	var maklumat := _maklumat_item_bbcode(data)
	var berubah: bool = teks != _teks_butiran_semasa \
		or (is_instance_valid(label_butiran) and label_butiran.text != teks) \
		or (is_instance_valid(label_maklumat) and label_maklumat.text != maklumat)
	if berubah:
		_teks_butiran_semasa = teks
		_kemas_kini_teks_keterangan(data)

func _papar_keterangan(data: Dictionary, dari_kapal: bool, slot_asal = null) -> void:
	_id_keterangan = str(data.get("id", ""))
	_uid_keterangan = DurabilityRef.uid(data)
	_dari_kapal_keterangan = dari_kapal
	_data_keterangan = data
	var ikon = GunUpgradeRef.ikon(data)
	if is_instance_valid(ikon_keterangan):
		# Sama seperti info item Storage: ikon kekal kecil 40x40 di kiri teks,
		# jangan regangkan penuh (node_ikon_penuh) supaya tidak bertindih teks.
		node_ikon_kecil(ikon_keterangan)
		ikon_keterangan.texture = ikon if ikon is Texture2D else null
	if is_instance_valid(label_nama):
		label_nama.text = _nama_paparan_item(data)
	_teks_butiran_semasa = _teks_butiran(data)
	_kemas_kini_teks_keterangan(data)
	_tandakan_slot_terpilih(data, dari_kapal, slot_asal)
	_kemas_kini_butang_drop()

## Cari satu slot sahaja untuk data yang dipilih (tanpa slot klik). Slot
## Equipment/Weapon diutamakan, kemudian padanan data tepat, kemudian padanan
## pertama. Hanya satu slot dipulangkan supaya tiada highlight berbilang.
func _cari_slot_untuk_data(data: Dictionary, dari_kapal: bool, slot_asal = null) -> SlotGrid:
	if slot_asal is SlotGrid and is_instance_valid(slot_asal):
		return slot_asal as SlotGrid
	if data.is_empty():
		return null
	var id: String = str(data.get("id", ""))
	# Kekalkan slot tepat yang masih sah (contoh slot Weapon kekal selepas
	# segarkan) walaupun ada item jenis sama di slot lain.
	if is_instance_valid(_slot_terpilih):
		var kekal: bool = false
		if not kekal:
			for slot_id in _slot_ganti.keys():
				if _slot_ganti[slot_id].get("slot") == _slot_terpilih:
					kekal = true
					break
		var data_lama: Dictionary = _slot_terpilih.data
		if kekal and not data_lama.is_empty() and _slot_sama(data_lama, data):
			return _slot_terpilih
	if not dari_kapal:
		var calon_ganti: Array = []
		for slot_id in _slot_ganti.keys():
			var sg = _slot_ganti[slot_id].get("slot")
			if not is_instance_valid(sg):
				continue
			var data_sg: Dictionary = (sg as SlotGrid).data
			if data_sg.is_empty():
				continue
			if is_same(data_sg, data):
				return sg as SlotGrid
			if not id.is_empty() and str(data_sg.get("id", "")) == id:
				calon_ganti.append(sg)
		if calon_ganti.size() > 0:
			return calon_ganti[0] as SlotGrid
	for grid in [grid_kapal, grid_beg]:
		if not is_instance_valid(grid):
			continue
		for anak in grid.get_children():
			if not (anak is SlotGrid):
				continue
			var s := anak as SlotGrid
			if s.dari_kapal == dari_kapal and is_same(s.data, data):
				return s
	for grid in [grid_kapal, grid_beg]:
		if not is_instance_valid(grid):
			continue
		for anak in grid.get_children():
			if not (anak is SlotGrid):
				continue
			var s := anak as SlotGrid
			if s.dari_kapal == dari_kapal and _slot_sama(s.data, data):
				return s
	return null

func _tandakan_slot_terpilih(data: Dictionary, dari_kapal: bool, slot_asal = null) -> void:
	var slot_pilih: SlotGrid = _cari_slot_untuk_data(data, dari_kapal, slot_asal)
	_slot_terpilih = slot_pilih
	for grid in [grid_kapal, grid_beg]:
		if not is_instance_valid(grid):
			continue
		for anak in grid.get_children():
			if not (anak is SlotGrid):
				continue
			var s := anak as SlotGrid
			var sama: bool = s == slot_pilih
			s.terpilih = sama
			_hiaskan_slot(s, sama)
	for slot_id in _slot_ganti.keys():
		var slot_ganti = _slot_ganti[slot_id].get("slot")
		if not is_instance_valid(slot_ganti):
			continue
		slot_ganti.terpilih = slot_ganti == slot_pilih
	if not _slot_ganti.is_empty():
		_kemas_kini_slot_ganti()

func _kemas_kini_butang_drop() -> void:
	var data_semasa = _cari_data_keterangan(_dari_kapal_keterangan) if not _id_keterangan.is_empty() else null
	var ada_item: bool = data_semasa != null
	# Use hanya untuk makanan/minuman dari grid Player (bawah), bukan grid
	# Ship/BAG (atas). Butang kekal kelihatan; hanya disable bila tidak boleh.
	var slot_aurora: String = EquipAuroraRef.slot_untuk_id(_id_keterangan)
	var aurora_terpilih: bool = (mod_sumber == MOD_PEMAIN or mod_sumber == MOD_EQUIPMENT) \
		and not _dari_kapal_keterangan and slot_aurora != ""
	var tw_terpilih: bool = not _dari_kapal_keterangan and not _id_keterangan.is_empty() \
		and (mod_sumber == MOD_TOOLS_WEAPON or _boleh_equip_tw_dari_pemain(_id_keterangan))
	var boleh_use: bool = ada_item and not _dari_kapal_keterangan \
		and (StatusPemainRef.boleh_dimakan(_id_keterangan) or aurora_terpilih or tw_terpilih)
	if is_instance_valid(butang_use):
		butang_use.visible = true
		if aurora_terpilih:
			butang_use.text = "Unequip" if _aurora_sedang_dipakai(slot_aurora) else "Equip"
		elif tw_terpilih:
			butang_use.text = "Unequip" if _tool_weapon_sedang_dipakai(_id_keterangan) else "Equip"
		else:
			butang_use.text = "Use"
		butang_use.disabled = not boleh_use
	if is_instance_valid(butang_drop):
		butang_drop.visible = true
		butang_drop.disabled = not ada_item
	if is_instance_valid(butang_drop_semua):
		butang_drop_semua.visible = true
		butang_drop_semua.disabled = not ada_item

func _segarkan_keterangan() -> void:
	if _id_keterangan.is_empty():
		_tandakan_slot_terpilih({}, false)
		_kemas_kini_butang_drop()
		return
	var data = _cari_data_keterangan(_dari_kapal_keterangan)
	if data != null:
		_papar_keterangan(data, _dari_kapal_keterangan)
		return
	data = _cari_data_keterangan(not _dari_kapal_keterangan)
	if data != null:
		_papar_keterangan(data, not _dari_kapal_keterangan)
		return
	_kosongkan_keterangan()

func _data_masih_ada(data: Dictionary, dari_kapal: bool) -> bool:
	if data.is_empty():
		return false
	var senarai: Array = _senarai_kapal() if dari_kapal else _senarai_beg()
	var u_data: String = DurabilityRef.uid(data)
	for entri in senarai:
		if typeof(entri) != TYPE_DICTIONARY or int(entri.get("kuantiti", 0)) <= 0:
			continue
		if is_same(entri, data):
			return true
		if u_data != "" and DurabilityRef.uid(entri) == u_data:
			return true
	return false

func _cari_data_keterangan(dari_kapal: bool):
	# Data yang dipilih masih ada dalam senarai yang sama (termasuk unit beg
	# berasingan dengan id sama seperti item dipakai) diutamakan supaya unit
	# itu tidak tertukar dengan snapshot equipment.
	if _dari_kapal_keterangan == dari_kapal and _data_masih_ada(_data_keterangan, dari_kapal):
		return _data_keterangan
	if not dari_kapal and _tool_weapon_sedang_dipakai(_id_keterangan):
		var slot_tw: String = _slot_dipakai_untuk_id(_id_keterangan)
		if mod_sumber != MOD_TOOLS_WEAPON and not _boleh_equip_tw_dari_pemain(_id_keterangan):
			slot_tw = ""
		if slot_tw != "":
			var data_tw: Dictionary = _data_slot_ganti(slot_tw)
			if not data_tw.is_empty():
				var u_tw: String = DurabilityRef.uid(data_tw)
				if _uid_keterangan == "" or u_tw == _uid_keterangan:
					return data_tw
	var slot_aurora: String = EquipAuroraRef.slot_untuk_id(_id_keterangan)
	if not dari_kapal and slot_aurora != "" and _aurora_sedang_dipakai(slot_aurora):
		var data_aurora: Dictionary = _data_aurora_semasa(_id_keterangan)
		if not data_aurora.is_empty():
			var u_au: String = DurabilityRef.uid(data_aurora)
			if _uid_keterangan == "" or u_au == "" or u_au == _uid_keterangan:
				return data_aurora
	var senarai: Array = _senarai_kapal() if dari_kapal else _senarai_beg()
	if _uid_keterangan != "":
		for entri in senarai:
			if typeof(entri) == TYPE_DICTIONARY and DurabilityRef.uid(entri) == _uid_keterangan \
					and str(entri.get("id", "")) == _id_keterangan:
				return entri
	for entri in senarai:
		if str(entri.get("id", "")) == _id_keterangan:
			return entri
	return null

func _kosongkan_keterangan() -> void:
	_id_keterangan = ""
	_uid_keterangan = ""
	_data_keterangan = {}
	_teks_butiran_semasa = ""
	if is_instance_valid(ikon_keterangan):
		ikon_keterangan.texture = null
	if is_instance_valid(label_nama):
		label_nama.text = TEKS_KETERANGAN_KOSONG
	if is_instance_valid(label_butiran):
		label_butiran.text = ""
		label_butiran.visible = false
	if is_instance_valid(label_maklumat):
		label_maklumat.text = ""
		label_maklumat.visible = false
	_tandakan_slot_terpilih({}, false)
	_kemas_kini_butang_drop()

# ==========================================================
# SPLIT HALF
# ==========================================================
func _cipta_butang_belah() -> Button:
	var butang := Button.new()
	butang.name = "ButangSplitHalf"
	butang.icon = IKON_BELAH
	butang.expand_icon = true
	butang.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	butang.focus_mode = Control.FOCUS_NONE
	butang.tooltip_text = "Split Half"
	butang.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	butang.custom_minimum_size = Vector2(28.0, 28.0)
	butang.size = Vector2(28.0, 28.0)
	butang.add_theme_constant_override("icon_max_width", 22)
	for keadaan in ["normal", "hover", "pressed", "focus"]:
		butang.add_theme_stylebox_override(keadaan, _gaya_tile_butang(false, keadaan))
	butang.pressed.connect(_on_belah_half_pressed)
	return butang

func _bina_lapisan_belah() -> void:
	if is_instance_valid(_lapisan_belah):
		return
	var lapis := Control.new()
	lapis.name = "LapisanBelah"
	lapis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lapis)
	_lapisan_belah = lapis
	butang_belah = _cipta_butang_belah()
	lapis.add_child(butang_belah)
	resized.connect(_susun_butang_belah)
	_susun_butang_belah.call_deferred()

## Butang Split Half di kanan grid: Player Inventory dan panel Bag sebaris
## baris pertama; panel Ship sebaris baris kedua, sebelah paparan berat.
func _susun_butang_belah() -> void:
	if not is_instance_valid(butang_belah) or not is_instance_valid(_lapisan_belah):
		return
	if mod_sumber == "kapal" and tab_aktif == "stat":
		return
	var grid: GridContainer = null
	if mod_sumber != MOD_PEMAIN and is_instance_valid(grid_kapal):
		grid = grid_kapal
	elif is_instance_valid(grid_beg):
		grid = grid_beg
	if not is_instance_valid(grid) or grid.get_child_count() == 0:
		return
	var indeks_baris: int = KOLUM_GRID if mod_sumber == "kapal" else 0
	var slot: Control = grid.get_child(mini(indeks_baris, grid.get_child_count() - 1)) as Control
	if slot == null:
		slot = grid.get_child(0) as Control
	if slot == null:
		return
	var pr: Rect2 = get_global_rect()
	var gr: Rect2 = grid.get_global_rect()
	var x_abs: float = clampf(gr.end.x + 3.0, pr.position.x + 2.0,
		pr.end.x - 2.0 - 28.0)
	var y_abs: float = slot.get_global_rect().get_center().y
	butang_belah.visible = true
	butang_belah.position = Vector2(x_abs, y_abs - 14.0) - _lapisan_belah.global_position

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

func _on_belah_half_pressed() -> void:
	_belah_separuh()

## Split separuh item terpilih. Tiada tindakan jika item non-stack/1 unit,
## tiada slot kosong pada halaman semasa, atau item tidak dijumpai.
func _belah_separuh() -> bool:
	if _id_keterangan.is_empty():
		return false
	var data_var = _cari_data_keterangan(_dari_kapal_keterangan)
	if not (data_var is Dictionary):
		return false
	var data: Dictionary = data_var
	if not InventoriSusunRef.boleh_belah(data):
		return false
	var id_item: String = str(data.get("id", ""))
	var jumlah: int = int(data.get("kuantiti", 0))
	var dari_atas: bool = _dari_kapal_keterangan
	var raw: Array = []
	var indeks: int = -1
	if dari_atas:
		if kapal == null or not is_instance_valid(kapal):
			return false
		var mentah = kapal.get("simpanan")
		if typeof(mentah) != TYPE_ARRAY:
			return false
		raw = mentah
		# Kapal ada had 40 entri; beg tiada had. Halaman penuh bukan bermakna
		# inventori penuh: stack baharu boleh masuk halaman seterusnya.
		if mod_sumber == "kapal" and raw.size() >= 40:
			return false
		indeks = _cari_indeks_raw_belah(raw, data)
	else:
		raw = _senarai_inventori_pemain()
		indeks = _cari_indeks_raw_belah(raw, data)
	if indeks < 0:
		return false
	var mp_klien: bool = NetworkManager.aktif and not NetworkManager.mod_server \
		and (adalah_mod_pemain(mod_sumber) or _kapal_mp())
	if mp_klien:
		if dari_atas:
			if mod_sumber == "beg":
				NetworkManager.send({
					"type": "beg_belah",
					"beg": int(kapal.get_meta("id_server", 0)),
					"id": id_item, "indeks": indeks, "jumlah": jumlah,
				})
			else:
				NetworkManager.send({
					"type": "kapal_belah",
					"kapal": int(kapal.get_meta("id_server", 0)),
					"id": id_item, "indeks": indeks, "jumlah": jumlah,
				})
		else:
			NetworkManager.send({
				"type": "inventori_belah",
				"id": id_item, "indeks": indeks, "jumlah": jumlah,
			})
		Sfx.mainkan("klik", -8.0)
		return true
	_dalam_pindah = true
	var hasil: Dictionary = InventoriSusunRef.belah_entri(raw, indeks)
	if hasil.is_empty():
		_dalam_pindah = false
		return false
	if not dari_atas:
		var inv = get_node_or_null("/root/InventoryManager")
		if inv != null and inv.has_method("kemas_kini_selepas_batch"):
			inv.call("kemas_kini_selepas_batch")
	_dalam_pindah = false
	Sfx.mainkan("klik", -8.0)
	segarkan()
	return true

# ==========================================================
# PINDAH BARANG (1 KEPING / SEMUA STACK)
# ==========================================================
## Pindah satu keping: kapal -> beg atau beg -> kapal.
func _kapal_mp() -> bool:
	return NetworkManager.aktif and not NetworkManager.mod_server \
		and kapal != null and is_instance_valid(kapal) and kapal.has_meta("id_server")

## Senarai inventori pemain tempatan (SP atau cermin MP).
func _senarai_inventori_pemain() -> Array:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return []
	var senarai = inv.get("senarai_barang")
	if typeof(senarai) != TYPE_ARRAY:
		return []
	if not (NetworkManager.aktif and not NetworkManager.mod_server):
		DurabilityRef.pastikan_uid_senarai(senarai)
	return senarai

## Bersihkan slot/pilihan yang masih mengingati uid atau id salinan yang sudah
## tiada dalam inventori pemain (contoh dipindah ke kapal atau dibuang).
func _bersih_slot_hantu(pemain: Node = null) -> void:
	if pemain == null:
		pemain = _pemain_tempatan()
	if pemain == null or not is_instance_valid(pemain):
		return
	var senarai_p: Array = _senarai_inventori_pemain()
	var senarai_k: Array = []
	if kapal != null and is_instance_valid(kapal):
		var s = kapal.get("simpanan")
		if typeof(s) == TYPE_ARRAY:
			senarai_k = s
	DurabilityRef.bersih_uid_hantu(pemain, senarai_p, senarai_k)
	for slot_v in EquipSenjataRef.SLOTS:
		var s_tw: String = str(slot_v)
		var aktif: String = EquipSenjataRef.item_slot(pemain, s_tw)
		var ingat: String = str(_pilihan_tool_weapon.get(s_tw, ""))
		if aktif == "" and ingat != "":
			if _bilangan_di_beg(ingat) <= 0:
				_pilihan_tool_weapon[s_tw] = ""
		elif aktif != "" and ingat != "" and aktif != ingat:
			_pilihan_tool_weapon[s_tw] = aktif

## Data sumber MP yang sah untuk dihantar ke server (uid + durability sebenar).
func _data_mp_tersah(data: Dictionary, dari_kapal: bool) -> Dictionary:
	var id := str(data.get("id", ""))
	if id == "" or not DurabilityRef.ada(id):
		return data
	var senarai: Array = []
	if dari_kapal:
		if kapal != null and is_instance_valid(kapal):
			var s = kapal.get("simpanan")
			if typeof(s) == TYPE_ARRAY:
				senarai = s
	else:
		senarai = _senarai_inventori_pemain()
	var u: String = DurabilityRef.uid(data)
	if u != "":
		var idx_u: int = DurabilityRef.cari_indeks_uid(senarai, u)
		if idx_u >= 0 and str((senarai as Array)[idx_u].get("id", "")) == id:
			return senarai[idx_u]
	var idx_i: int = DurabilityRef.cari_indeks_identiti(senarai, data)
	if idx_i >= 0 and str((senarai as Array)[idx_i].get("id", "")) == id:
		return senarai[idx_i]
	return data

## Berat semasa destinasi bagi had berat: pemain 1000, kapal 10000 termasuk
## inventori pemain. Jenis lain tiada had.
func _kuantiti_ikut_berat(jenis: String, id: String, diminta: int) -> int:
	if jenis == "pemain":
		var berat_p: float = StatusPemainRef.berat_senarai(_senarai_inventori_pemain())
		return StatusPemainRef.kuantiti_ikut_baki_berat(
			berat_p, StatusPemainRef.HAD_BERAT_PEMAIN, id, diminta)
	if jenis == "kapal":
		var simpanan = kapal.get("simpanan") if kapal != null and is_instance_valid(kapal) else []
		var senarai_k: Array = simpanan if typeof(simpanan) == TYPE_ARRAY else []
		var berat_k: float = StatusPemainRef.berat_kapal(
			senarai_k, _senarai_inventori_pemain())
		return StatusPemainRef.kuantiti_ikut_baki_berat(
			berat_k, StatusPemainRef.HAD_BERAT_KAPAL, id, diminta)
	return diminta

func _hantar_pindah_mp(id: String, jumlah: int, arah: String, drag: bool = false,
		indeks: int = -1, durability: int = -1, uid_item: String = "") -> void:
	if id == "" or jumlah <= 0 or kapal == null or not is_instance_valid(kapal):
		return
	if mod_sumber == "beg":
		if arah != "ke_beg" and arah != "ke_kapal":
			return
		var mesej_b := {
			"type": "beg_ambil" if arah == "ke_beg" else "beg_simpan",
			"beg": int(kapal.get_meta("id_server", 0)),
			"id": id, "jumlah": jumlah, "drag": drag,
		}
		if indeks >= 0:
			mesej_b["indeks"] = indeks
		if durability >= 0 and DurabilityRef.ada(id):
			mesej_b["durability"] = durability
		if uid_item != "" and DurabilityRef.ada(id):
			mesej_b["uid"] = uid_item
		NetworkManager.send(mesej_b)
	else:
		var mesej_k := {
			"type": "kapal_pindah", "kapal": int(kapal.get_meta("id_server", 0)),
			"id": id, "jumlah": jumlah, "arah": arah, "drag": drag,
		}
		if indeks >= 0:
			mesej_k["indeks"] = indeks
		if durability >= 0 and DurabilityRef.ada(id):
			mesej_k["durability"] = durability
		if uid_item != "" and DurabilityRef.ada(id):
			mesej_k["uid"] = uid_item
		NetworkManager.send(mesej_k)
	Sfx.mainkan("klik", -8.0)

## Equip item dari beg ke slot Tool / Weapon, atau unequip jika item yang
## sama dipilih lagi. Drone dan Gun hanya untuk slot Weapon; item lain Tool.
## Slot auto untuk satu id: Drone -> Drone; tool/Gun -> Right Hand dahulu,
## kemudian Left Hand. Jika kedua-dua tangan penuh, Right Hand ditukar
## (item lama dipulangkan ke beg seperti cara tukar sedia ada).
func _slot_auto_untuk_id(id_item: String) -> String:
	if EquipSenjataRef.adalah_drone(id_item):
		return "drone"
	if EquipSenjataRef.adalah_lampiran(id_item):
		return EquipSenjataRef.slot_untuk_id(id_item)
	if EquipSenjataRef.adalah_alat_tangan(id_item):
		return EquipSenjataRef.slot_tangan_auto(_pemain_tempatan(), id_item)
	return ""

func _slot_dipakai_untuk_id(id_item: String) -> String:
	if id_item.is_empty():
		return ""
	for s in ["attachment", "right_hand", "left_hand", "drone"]:
		if str(_pilihan_tool_weapon.get(s, "")) == id_item:
			return str(s)
	var pemain := _pemain_tempatan()
	if pemain != null:
		for s in ["attachment", "right_hand", "left_hand", "drone"]:
			if EquipSenjataRef.item_slot(pemain, str(s)) == id_item:
				return str(s)
	return ""

func _pilih_untuk_slot_tool_weapon(data: Dictionary) -> void:
	var id: String = str(data.get("id", ""))
	if id.is_empty():
		return
	if mod_sumber != MOD_TOOLS_WEAPON and not _boleh_equip_tw_dari_pemain(id):
		return
	var slot: String = _slot_auto_untuk_id(id)
	if slot.is_empty():
		return
	var sedang: String = str(_pilihan_tool_weapon.get(slot, ""))
	if _bilangan_di_beg(id) <= 0:
		var slot_lama: String = _slot_dipakai_untuk_id(id)
		if slot_lama != "":
			_tanggal_tool_weapon(data if not data.is_empty() else _data_slot_ganti(slot_lama), slot_lama)
			return
		# Serasi ujian API lama: tiada unit untuk dipindah, simpan pilihan sahaja.
		_set_pilihan_tool_weapon(slot, id, data)
		Sfx.mainkan("klik", -8.0)
		segarkan()
		_lapor_pilihan_tool_weapon()
		return
	_pasang_tool_weapon(data, slot)

## Benar bila item ialah Drone atau tool/Gun yang boleh di-equip dari Player.
func _boleh_equip_tw_dari_pemain(id_item: String) -> bool:
	if id_item.is_empty():
		return false
	if EquipSenjataRef.adalah_drone(id_item) or EquipSenjataRef.adalah_alat_tangan(id_item) \
			or EquipSenjataRef.adalah_lampiran(id_item):
		return true
	var pemain := _pemain_tempatan()
	if pemain != null and EquipSenjataRef.ada_di_slot(pemain, id_item):
		return true
	return _slot_dipakai_untuk_id(id_item) != ""

func _tool_weapon_sedang_dipakai(id_item: String) -> bool:
	if id_item.is_empty():
		return false
	return _slot_dipakai_untuk_id(id_item) != ""

## Pasang item dari beg ke satu slot Tool / Weapon. Item lama dalam slot
## dikembalikan ke beg; beg <-> slot hanya satu unit setiap satu item.
func _pasang_tool_weapon(data: Dictionary, slot: String = "") -> void:
	if mod_sumber != MOD_PEMAIN and mod_sumber != MOD_EQUIPMENT \
			and mod_sumber != MOD_TOOLS_WEAPON:
		return
	var id_item: String = str(data.get("id", ""))
	if id_item.is_empty():
		return
	if DurabilityRef.nilai(data) <= 0:
		return
	if slot == "":
		slot = _slot_auto_untuk_id(id_item)
	if not EquipSenjataRef.slot_sah_untuk_id(id_item, slot):
		return
	if _bilangan_di_beg(id_item) <= 0:
		return
	if mod_sumber != MOD_TOOLS_WEAPON and not _boleh_equip_tw_dari_pemain(id_item):
		return
	var lama_id: String = str(_pilihan_tool_weapon.get(slot, ""))
	var lama_data: Dictionary = _data_slot_ganti(slot) if lama_id != "" else {}
	var uid_baru: String = DurabilityRef.uid(data)
	if lama_id == id_item:
		# Id sama: tolak hanya bila salinan yang sama (uid sama). Dua Gun id
		# sama dengan uid/level berbeza mesti boleh bertukar walaupun durability
		# salinan baharu lebih rendah.
		var uid_lama: String = DurabilityRef.uid(lama_data)
		if id_item != GunUpgradeRef.ID_GUN:
			if uid_baru != "" and uid_lama != "" and uid_baru == uid_lama:
				return
			if not lama_data.is_empty() and DurabilityRef.nilai(lama_data) >= DurabilityRef.nilai(data):
				return
		elif uid_baru != "" and uid_lama != "":
			if uid_baru == uid_lama:
				return
		elif not lama_data.is_empty() and is_same(lama_data, data):
			return
	if _mp_klien_aktif():
		_set_pilihan_tool_weapon(slot, id_item, data)
		NetworkManager.equip_aksi(id_item, slot, true, DurabilityRef.nilai(data), uid_baru)
		_tanda_equip_dipindah()
		Sfx.mainkan("klik", -8.0)
		segarkan()
		_lapor_pilihan_tool_weapon()
		return
	var dalam_sebelum: bool = _dalam_pindah
	_dalam_pindah = true
	var ok_buang: bool = _buang_satu_dari_beg(id_item, data)
	if not ok_buang:
		_dalam_pindah = dalam_sebelum
		return
	if lama_id != "":
		var pulang: Dictionary = lama_data if not lama_data.is_empty() else EquipSenjataRef.data_lalai(lama_id)
		_pulang_satu_ke_beg(pulang)
	_set_pilihan_tool_weapon(slot, id_item, data)
	_dalam_pindah = dalam_sebelum
	_tanda_equip_dipindah()
	Sfx.mainkan("klik", -8.0)
	segarkan()
	_lapor_pilihan_tool_weapon()

## Unequip satu slot Tool / Weapon dan pulangkan item ke beg.
func _tanggal_tool_weapon(data: Dictionary = {}, slot: String = "") -> void:
	if mod_sumber != MOD_PEMAIN and mod_sumber != MOD_EQUIPMENT \
			and mod_sumber != MOD_TOOLS_WEAPON:
		return
	var id_item: String = str(data.get("id", ""))
	if slot == "":
		slot = _slot_dipakai_untuk_id(id_item)
	if slot == "":
		slot = _slot_auto_untuk_id(id_item)
	if not EquipSenjataRef.SLOTS.has(slot):
		return
	var lama_id: String = str(_pilihan_tool_weapon.get(slot, ""))
	if id_item == "":
		id_item = lama_id
	if id_item == "" or id_item != lama_id:
		return
	var data_slot_eq: Dictionary = _data_slot_ganti(slot)
	var data_pulang: Dictionary = data if not data.is_empty() else data_slot_eq
	if not data_slot_eq.is_empty():
		var u_eq: String = DurabilityRef.uid(data_slot_eq)
		var u_p: String = DurabilityRef.uid(data_pulang)
		if u_eq != "" and (u_p == "" or u_p != u_eq):
			data_pulang = data_slot_eq
	if data_pulang.is_empty():
		data_pulang = EquipSenjataRef.data_lalai(id_item)
	var uid_pulang: String = DurabilityRef.uid(data_pulang)
	var dura_pulang: int = DurabilityRef.nilai(data_pulang)
	if _mp_klien_aktif():
		_set_pilihan_tool_weapon(slot, "")
		NetworkManager.equip_aksi(id_item, slot, false, dura_pulang, uid_pulang)
		_tanda_equip_dipindah()
		Sfx.mainkan("klik", -8.0)
		segarkan()
		_lapor_pilihan_tool_weapon()
		return
	_set_pilihan_tool_weapon(slot, "")
	_pulang_satu_ke_beg(data_pulang)
	_tanda_equip_dipindah()
	Sfx.mainkan("klik", -8.0)
	segarkan()
	_lapor_pilihan_tool_weapon()

func _lapor_pilihan_tool_weapon() -> void:
	if not is_inside_tree():
		return
	for hud in get_tree().get_nodes_in_group("PlayerInventoryHUD"):
		if is_instance_valid(hud) and hud.has_signal("panel_ditukar"):
			hud.emit_signal("panel_ditukar", self, mod_sumber)
			return

## Jenis item untuk slot Tool / Weapon. Drone dan Pistol = weapon; selain itu
## (cth pickaxe, drill) = tool.
static func _jenis_slot_tool(id_item: String) -> bool:
	return not EquipSenjataRef.adalah_weapon(id_item)

## Tolak satu unit tepat daripada kapal (kekalkan durability item yang dipilih).
func _kapal_tolak_data(data: Dictionary) -> int:
	if kapal == null or not is_instance_valid(kapal):
		return 0
	var id := str(data.get("id", ""))
	if not InventoriSusunRef.boleh_stack(id):
		var arr = kapal.get("simpanan")
		if typeof(arr) == TYPE_ARRAY:
			DurabilityRef.pastikan_uid_senarai(arr)
			var idx: int = DurabilityRef.cari_indeks_identiti(arr, data)
			if idx >= 0 and str((arr as Array)[idx].get("id", "")) == id:
				(arr as Array).remove_at(idx)
				if kapal.has_signal("simpanan_dikemaskini"):
					kapal.emit_signal("simpanan_dikemaskini")
				return 1
	return int(kapal.call("tolak_simpanan", id, 1))

func _pindah_satu(data: Dictionary, dari_kapal: bool) -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	var id := str(data.get("id", ""))
	if inv == null or id.is_empty():
		return
	# Part 14: beg hanya untuk mengambil barang; simpan ke beg menyusul Part 13.
	if _kapal_mp():
		var data_mp: Dictionary = _data_mp_tersah(data, dari_kapal)
		var dura_p: int = DurabilityRef.nilai(data_mp) if DurabilityRef.ada(id) else -1
		var uid_p: String = DurabilityRef.uid(data_mp) if DurabilityRef.ada(id) else ""
		_hantar_pindah_mp(id, 1, "ke_beg" if dari_kapal else "ke_kapal", false, -1, dura_p, uid_p)
		return
	var kapal_ok: bool = kapal != null and is_instance_valid(kapal)

	_dalam_pindah = true
	if dari_kapal:
		if _kuantiti_ikut_berat("pemain", id, 1) <= 0:
			_dalam_pindah = false
			return
		var masa_pindah: Array = StatusPemainRef.salin_tamat(data, 1)
		if not kapal_ok or _kapal_tolak_data(data) <= 0:
			_dalam_pindah = false
			return
		inv.tambah_item(DurabilityRef.salin_dura(data, {
			"id": id,
			"nama": str(data.get("nama", "Item")),
			"ikon": data.get("ikon"),
			"scene_path": str(data.get("scene_path", "")),
			"masa_tamat": masa_pindah,
		}), true)
		inv.kemas_kini_selepas_batch()
	else:
		if not kapal_ok or not bool(kapal.call("boleh_simpan", id)):
			_dalam_pindah = false
			return
		if mod_sumber != "beg" and _kuantiti_ikut_berat("kapal", id, 1) <= 0:
			_dalam_pindah = false
			return
		var masa_pindah2: Array = inv.masa_tamat_untuk(id, 1) if inv.has_method("masa_tamat_untuk") else []
		if not _buang_satu_dari_beg(id, data):
			_dalam_pindah = false
			return
		kapal.call("tambah_simpanan", DurabilityRef.salin_dura(data, {
			"id": id,
			"nama": str(data.get("nama", "Item")),
			"ikon": data.get("ikon"),
			"scene_path": str(data.get("scene_path", "")),
			"masa_tamat": masa_pindah2,
		}), 1)
	_dalam_pindah = false
	Sfx.mainkan("klik", -8.0)
	segarkan()

## Seret stack: masukkan kepingan jenis ini dari beg ke kapal ikut had berat
## destinasi. `sebagai_seret` = drag pemain (item non-stack bawa satu slot;
## stack hasil Split Half bawa kuantiti stack itu sahaja).
## Butang Up guna false supaya semua unit dihantar.
func _simpan(data: Dictionary, sebagai_seret: bool = true) -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	var id := str(data.get("id", ""))
	if inv == null or id.is_empty() or kapal == null or not is_instance_valid(kapal):
		return
	var senarai_p: Array = _senarai_inventori_pemain()
	var jumlah_semasa: int = int(inv.bilangan_item(id))
	if jumlah_semasa <= 0:
		return
	var boleh_stack: bool = InventoriSusunRef.boleh_stack(id)
	# Drag item non-stack hanya bawa unit dari slot itu. Stack berbilang (hasil
	# Split Half) pula hanya bawa kuantiti stack yang dipilih; item biasa kekal
	# pindah semua unit jenis seperti tingkah laku lama.
	var stack_berbilang: bool = boleh_stack and sebagai_seret \
		and InventoriSusunRef.ada_banyak_stack(senarai_p, id) \
		and int(data.get("kuantiti", 0)) > 0
	var diminta: int = jumlah_semasa
	if stack_berbilang:
		diminta = clampi(int(data.get("kuantiti", 1)), 1, jumlah_semasa)
	elif not boleh_stack:
		diminta = 1
	var indeks_src: int = InventoriSusunRef.cari_indeks_entri(senarai_p, data) if stack_berbilang else -1
	if _kapal_mp():
		var data_mp: Dictionary = _data_mp_tersah(data, false) if not boleh_stack else data
		var dura_mp: int = DurabilityRef.nilai(data_mp) if (not boleh_stack and DurabilityRef.ada(id)) else -1
		var uid_mp: String = DurabilityRef.uid(data_mp) if (not boleh_stack and DurabilityRef.ada(id)) else ""
		_hantar_pindah_mp(id, diminta, "ke_kapal", sebagai_seret, indeks_src if stack_berbilang else -1, dura_mp, uid_mp)
		return
	if not bool(kapal.call("boleh_simpan", id)):
		return

	var sumber: Dictionary = {}
	if stack_berbilang and indeks_src >= 0 and indeks_src < senarai_p.size():
		sumber = senarai_p[indeks_src]
	if sumber.is_empty() and not boleh_stack and typeof(data) == TYPE_DICTIONARY and not (data as Dictionary).is_empty():
		for barang in inv.senarai_barang:
			if typeof(barang) == TYPE_DICTIONARY and is_same(barang, data):
				sumber = barang
				break
		if sumber.is_empty():
			DurabilityRef.pastikan_uid_senarai(senarai_p)
			var idx_sumber: int = DurabilityRef.cari_indeks_identiti(senarai_p, data)
			if idx_sumber >= 0:
				sumber = senarai_p[idx_sumber]
	if sumber.is_empty() and boleh_stack:
		for barang in inv.senarai_barang:
			if typeof(barang) == TYPE_DICTIONARY and str(barang.get("id", "")) == id:
				sumber = barang
				break
	if sumber.is_empty():
		return
	var ada: int = diminta
	if mod_sumber != "beg":
		ada = _kuantiti_ikut_berat("kapal", id, ada)
		if ada <= 0:
			return

	var masa_simpan: Array = StatusPemainRef.salin_tamat(sumber, ada) \
		if stack_berbilang else (inv.masa_tamat_untuk(id, ada) if inv.has_method("masa_tamat_untuk") else [])
	_dalam_pindah = true
	var ok_tolak: bool = false
	if stack_berbilang and indeks_src >= 0 and indeks_src < senarai_p.size():
		ok_tolak = InventoriSusunRef.tolak_entri_kuantiti(senarai_p, indeks_src, ada) > 0
		if ok_tolak and inv.has_signal("inventory_dikemaskini"):
			inv.emit_signal("inventory_dikemaskini")
	elif not boleh_stack:
		ok_tolak = _buang_satu_dari_beg(id, sumber)
	else:
		ok_tolak = inv.tolak_item(id, ada)
	if not ok_tolak:
		_dalam_pindah = false
		return
	kapal.call("tambah_simpanan", DurabilityRef.salin_dura(sumber, {
		"id": id,
		"nama": str(sumber.get("nama", "Item")),
		"ikon": sumber.get("ikon"),
		"scene_path": str(sumber.get("scene_path", "")),
		"masa_tamat": masa_simpan,
	}), ada)
	_dalam_pindah = false
	Sfx.mainkan("klik", -8.0)
	segarkan()

## Seret stack: ambil kepingan jenis ini dari kapal ke beg ikut had berat
## pemain. `sebagai_seret` = drag pemain (item non-stack ambil satu slot;
## stack hasil Split Half ambil kuantiti stack itu sahaja).
## Butang Down guna false supaya semua unit dihantar.
func _ambil(data: Dictionary, sebagai_seret: bool = true) -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	var id := str(data.get("id", ""))
	if inv == null or id.is_empty() or kapal == null or not is_instance_valid(kapal):
		return
	var senarai_k_var = kapal.get("simpanan")
	var senarai_k: Array = senarai_k_var if typeof(senarai_k_var) == TYPE_ARRAY else []
	var boleh_stack: bool = InventoriSusunRef.boleh_stack(id)
	var jumlah_ada: int = int(data.get("kuantiti", 0))
	if kapal.has_method("bilangan_simpanan") and (boleh_stack or typeof(data) != TYPE_DICTIONARY):
		jumlah_ada = int(kapal.call("bilangan_simpanan", id))
	if jumlah_ada <= 0:
		return
	var stack_berbilang: bool = boleh_stack and sebagai_seret \
		and InventoriSusunRef.ada_banyak_stack(senarai_k, id) \
		and int(data.get("kuantiti", 0)) > 0
	# Item non-stack: drag/klik hanya ambil unit dari slot itu. Stack berbilang
	# (Split Half): drag hanya ambil kuantiti stack yang dipilih. Down (bukan
	# seret) masih memindah semua unit jenis yang sama.
	var diminta: int = jumlah_ada
	if stack_berbilang:
		diminta = clampi(int(data.get("kuantiti", 1)), 1, jumlah_ada)
	elif not boleh_stack:
		diminta = 1
	var indeks_src: int = InventoriSusunRef.cari_indeks_entri(senarai_k, data) if stack_berbilang else -1
	if _kapal_mp():
		var data_mp: Dictionary = _data_mp_tersah(data, true) if not boleh_stack else data
		var dura_mp: int = DurabilityRef.nilai(data_mp) if (not boleh_stack and DurabilityRef.ada(id)) else -1
		var uid_mp: String = DurabilityRef.uid(data_mp) if (not boleh_stack and DurabilityRef.ada(id)) else ""
		_hantar_pindah_mp(id, diminta, "ke_beg", sebagai_seret, indeks_src if stack_berbilang else -1, dura_mp, uid_mp)
		return
	var banyak: int = _kuantiti_ikut_berat("pemain", id, diminta)
	if banyak <= 0:
		return
	var masa_ambil: Array = StatusPemainRef.salin_tamat(data, banyak)
	var diambil: int = 0
	if not InventoriSusunRef.boleh_stack(id):
		for _n in banyak:
			var ambil_satu: int = _kapal_tolak_data(data)
			if ambil_satu <= 0:
				break
			diambil += ambil_satu
	elif stack_berbilang and indeks_src >= 0 and indeks_src < senarai_k.size():
		diambil = InventoriSusunRef.tolak_entri_kuantiti(senarai_k, indeks_src, banyak)
		if diambil > 0:
			if kapal.has_signal("simpanan_dikemaskini"):
				kapal.emit_signal("simpanan_dikemaskini")
			if kapal.has_method("_segarkan_panel_jika_buka"):
				kapal.call("_segarkan_panel_jika_buka")
	else:
		diambil = int(kapal.call("tolak_simpanan", id, banyak))
	if diambil <= 0:
		return
	_dalam_pindah = true
	for i in diambil:
		var satu_masa: Array = []
		if i < masa_ambil.size():
			satu_masa.append(masa_ambil[i])
		inv.tambah_item(DurabilityRef.salin_dura(data, {
			"id": id,
			"nama": str(data.get("nama", "Item")),
			"ikon": data.get("ikon"),
			"scene_path": str(data.get("scene_path", "")),
			"masa_tamat": satu_masa,
		}), true)
	inv.kemas_kini_selepas_batch()
	_dalam_pindah = false
	Sfx.mainkan("klik", -8.0)
	segarkan()

# ==========================================================
# PART 13: UP/DOWN SEMUA, DROP/DROP ALL
# ==========================================================
## Up: pindah SEMUA item daripada pemain ke inventori (kapal/storage).
func _naik_semua() -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null or kapal == null or not is_instance_valid(kapal):
		return
	var pemain := _pemain_tempatan()
	if _kapal_mp():
		var senarai_mp: Array = []
		for e in inv.senarai_barang:
			if typeof(e) == TYPE_DICTIONARY and int(e.get("kuantiti", 0)) > 0:
				var id_mp := str(e.get("id", ""))
				if id_mp == "" or id_dilindungi_pemain(pemain, id_mp):
					continue
				if InventoriSusunRef.boleh_stack(id_mp):
					senarai_mp.append([id_mp, int(e.get("kuantiti", 0)), -1, ""])
				else:
					senarai_mp.append([id_mp, 1, DurabilityRef.nilai(e), DurabilityRef.uid(e)])
		for pasangan in senarai_mp:
			_hantar_pindah_mp(str(pasangan[0]), int(pasangan[1]), "ke_kapal", false, -1, int(pasangan[2]), str(pasangan[3]))
		return
	var id_senarai: Array = []
	var entri_nonstack: Array = []
	for e in inv.senarai_barang:
		if typeof(e) == TYPE_DICTIONARY and int(e.get("kuantiti", 0)) > 0:
			var id_e := str(e.get("id", ""))
			if id_e == "" or id_dilindungi_pemain(pemain, id_e):
				continue
			if InventoriSusunRef.boleh_stack(id_e):
				if not id_senarai.has(id_e):
					id_senarai.append(id_e)
			else:
				entri_nonstack.append(e)
	for e in entri_nonstack:
		_simpan(e, false)
	for id in id_senarai:
		_simpan({"id": id}, false)
	Sfx.mainkan("klik", -8.0)

## Down: pindah SEMUA item daripada inventori (kapal/storage) ke pemain.
func _turun_semua() -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null or kapal == null or not is_instance_valid(kapal):
		return
	var pemain := _pemain_tempatan()
	if _kapal_mp():
		var senarai_mp: Array = []
		for e in _senarai_kapal():
			if int(e.get("kuantiti", 0)) > 0:
				var id_mp2 := str(e.get("id", ""))
				if id_mp2 == "" or id_dilindungi_pemain(pemain, id_mp2):
					continue
				if InventoriSusunRef.boleh_stack(id_mp2):
					senarai_mp.append([id_mp2, int(e.get("kuantiti", 0)), -1, ""])
				else:
					senarai_mp.append([id_mp2, 1, DurabilityRef.nilai(e), DurabilityRef.uid(e)])
		for pasangan in senarai_mp:
			_hantar_pindah_mp(str(pasangan[0]), int(pasangan[1]), "ke_beg", false, -1, int(pasangan[2]), str(pasangan[3]))
		return
	var senarai: Array = []
	var id_stack: Array = []
	for e in _senarai_kapal():
		var id_k := str(e.get("id", ""))
		if id_k == "" or id_dilindungi_pemain(pemain, id_k):
			continue
		if InventoriSusunRef.boleh_stack(id_k):
			if not id_stack.has(id_k):
				id_stack.append(id_k)
				senarai.append(e)
		else:
			senarai.append(e)
	for e in senarai:
		_ambil(e, false)
	Sfx.mainkan("klik", -8.0)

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
	if kapal != null and is_instance_valid(kapal):
		return kapal.global_position
	return global_position

func _ibu_beg_untuk_drop() -> Node:
	if is_inside_tree() and get_tree().current_scene != null:
		return get_tree().current_scene
	return get_parent()

## Butang Use: makan/minum item makanan atau air yang dipilih (SP & MP).
func _pemain_untuk_guna() -> Node2D:
	if not is_inside_tree():
		return null
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and (bool(p.get_meta("local", false)) or not NetworkManager.aktif):
			return p as Node2D
	return null

func _on_use_pressed() -> void:
	if _id_keterangan.is_empty():
		return
	# Hanya item daripada inventori Player (grid bawah) boleh di-Use.
	if _dari_kapal_keterangan:
		return
	if mod_sumber == MOD_TOOLS_WEAPON or _boleh_equip_tw_dari_pemain(_id_keterangan):
		if mod_sumber == MOD_PEMAIN or mod_sumber == MOD_EQUIPMENT or mod_sumber == MOD_TOOLS_WEAPON:
			var slot_tw: String = _slot_dipakai_untuk_id(_id_keterangan)
			var data_equip = _cari_data_keterangan(false)
			if data_equip == null or not (data_equip is Dictionary) or (data_equip as Dictionary).is_empty():
				data_equip = _data_keterangan
			# Item sudah di-equip dan tiada salinan dalam beg = unequip (Use).
			if slot_tw != "" and _bilangan_di_beg(_id_keterangan) <= 0:
				var data_tw: Dictionary = data_equip if data_equip is Dictionary else {}
				if data_tw.is_empty() and mod_sumber == MOD_TOOLS_WEAPON:
					data_tw = _data_slot_ganti(slot_tw)
				if data_tw.is_empty():
					data_tw = EquipSenjataRef.data_lalai(_id_keterangan)
				_tanggal_tool_weapon(data_tw, slot_tw)
				return
			if data_equip is Dictionary and not (data_equip as Dictionary).is_empty():
				_pasang_tool_weapon(data_equip)
			return
	if mod_sumber == MOD_PEMAIN or mod_sumber == MOD_EQUIPMENT:
		var slot_aurora: String = EquipAuroraRef.slot_untuk_id(_id_keterangan)
		if slot_aurora != "":
			if _aurora_sedang_dipakai(slot_aurora):
				_tanggal_aurora({"id": _id_keterangan})
			else:
				var data_aurora = _cari_data_keterangan(false)
				if data_aurora != null:
					_pasang_aurora(data_aurora)
			return
	if not StatusPemainRef.boleh_dimakan(_id_keterangan):
		return
	if _cari_data_keterangan(false) == null:
		return
	var id := _id_keterangan
	if NetworkManager.aktif and not NetworkManager.mod_server:
		NetworkManager.inventori_guna(id)
		Sfx.mainkan("klik", -8.0)
		return
	var pemain := _pemain_untuk_guna()
	if pemain == null:
		return
	var status := pemain.get_node_or_null("StatusPemain")
	if status == null or not status.has_method("guna_item"):
		return
	if bool(status.call("guna_item", id)):
		Sfx.mainkan("klik", -8.0)
		segarkan()

func _on_drop_pressed() -> void:
	_drop_item(false)

func _on_drop_all_pressed() -> void:
	_drop_item(true)

## Drop 1 unit atau Drop All stack terpilih sahaja (Part 13).
func _drop_item(semua: bool) -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null or _id_keterangan.is_empty():
		return
	var data = _cari_data_keterangan(_dari_kapal_keterangan)
	if data == null:
		return
	var id := str(data.get("id", ""))
	var ada := int(data.get("kuantiti", 0))
	if id.is_empty() or ada <= 0:
		return
	var jumlah: int = ada if semua else 1
	var dari_beg: bool = _dari_kapal_keterangan and mod_sumber == "beg"
	# MP: semua drop (termasuk Player Inventory yang tiada kapal) diurus server.
	var mp_klien: bool = NetworkManager.aktif and not NetworkManager.mod_server \
		and (adalah_mod_pemain(mod_sumber) or _kapal_mp())
	if mp_klien:
		var sumber_mp := "pemain"
		if _dari_kapal_keterangan:
			sumber_mp = "beg" if dari_beg else "kapal"
		var mesej := {
			"type": "inventori_drop", "sumber": sumber_mp,
			"id": id, "jumlah": -1 if semua else 1,
		}
		if DurabilityRef.ada(id):
			mesej["durability"] = DurabilityRef.nilai(data)
			var uid_drop: String = DurabilityRef.uid(data)
			if uid_drop != "":
				mesej["uid"] = uid_drop
		if sumber_mp == "kapal":
			mesej["kapal"] = int(kapal.get_meta("id_server", 0))
		elif sumber_mp == "beg":
			mesej["beg"] = int(kapal.get_meta("id_server", 0))
		NetworkManager.send(mesej)
		Sfx.mainkan("klik", -8.0)
		return
	var salinan := DurabilityRef.salin_dura(data, {
		"id": id, "nama": str(data.get("nama", "Item")),
		"ikon": data.get("ikon"), "ikon_path": str(data.get("ikon_path", "")),
		"scene_path": str(data.get("scene_path", "")), "kuantiti": 0,
	})
	_dalam_pindah = true
	if _dari_kapal_keterangan:
		if kapal == null or not is_instance_valid(kapal):
			_dalam_pindah = false
			return
		var masa_drop: Array = StatusPemainRef.salin_tamat(data, jumlah)
		var diambil: int = _kapal_tolak_data(data) if not InventoriSusunRef.boleh_stack(id) else int(kapal.call("tolak_simpanan", id, jumlah))
		if diambil <= 0:
			_dalam_pindah = false
			return
		salinan["kuantiti"] = diambil
		if not masa_drop.is_empty():
			salinan["masa_tamat"] = masa_drop
	else:
		var masa_drop2: Array = inv.masa_tamat_untuk(id, jumlah) if inv.has_method("masa_tamat_untuk") else []
		var ok_drop: bool = _buang_satu_dari_beg(id, data) if (not InventoriSusunRef.boleh_stack(id) and jumlah == 1) else inv.tolak_item(id, jumlah)
		if not ok_drop:
			_dalam_pindah = false
			return
		salinan["kuantiti"] = jumlah
		if not masa_drop2.is_empty():
			salinan["masa_tamat"] = masa_drop2
	_dalam_pindah = false
	var ibu_beg: Node = _ibu_beg_untuk_drop()
	var pos_beg: Vector2 = _posisi_pemain_untuk_drop()
	if _dari_kapal_keterangan and not dari_beg and kapal != null and is_instance_valid(kapal):
		# Drop manual dari inventori kapal: beg keluar di tepi luar badan
		# kapal, guna helper selamat yang sama.
		pos_beg = BegBarang.pos_drop_selamat(ibu_beg, kapal.global_position,
			BegBarang.jejari_kapal(kapal), kapal)
	else:
		# Drop dari inventori pemain/beg: cari tempat kosong terdekat di tepi pemain.
		var pemain_drop := _pemain_untuk_drop()
		pos_beg = BegBarang.pos_drop_selamat(ibu_beg, pos_beg, 6.0, pemain_drop, pos_beg)
	if dari_beg:
		# Drop dari BAG INVENTORY: beg baharu, bukan gabung semula ke beg sumber.
		BegBarang.spawn(ibu_beg, pos_beg, [salinan])
	else:
		BegBarang.spawn_atau_gabung(ibu_beg, pos_beg, [salinan])
	Sfx.mainkan("klik", -8.0)
	segarkan()

func _on_inventori_berubah() -> void:
	if _dalam_pindah or not visible:
		return
	segarkan()

## Panel ditutup atau disembunyikan: bersihkan bantuan seret dan kembali ke
## halaman pertama.
func _on_keterlihatan() -> void:
	if visible:
		segarkan()
		# Panel kapal/beg dipanggil move_to_front() bila dibuka; naikkan semula
		# lapisan seret supaya ikon terapung & sorotan tidak tertutup panel.
		angkat_lapisan_seret.call_deferred()
		_susun_ikon_tab.call_deferred()
		_susun_butang_belah.call_deferred()
		return
	_selesai_seret()
	_tutup_rename()
	if mod_sumber == "kapal":
		_pilih_tab("inventori", false)
	_halaman_kapal = 0
	_halaman_beg = 0

## Baris pager dengan anak panah di sisi: jarak fleksibel kiri/kanan yang
## sama lebar mengekalkan pager (<, nombor, >) tepat di tengah panel.
func _jarak_anak_panah(pager: HBoxContainer, kiri: Button, kanan: Button) -> void:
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

## Pager dalam kolum kiri footer: kolum kanan (46 px + jarak) mengurangkan
## lebar kolum kiri, jadi jarak kiri diberi pampasan supaya pager kekal tepat
## di tengah panel, bukan di tengah kolum kiri.
func _pusat_pager_kolum(pager: HBoxContainer, pampasan: float) -> void:
	if pager == null or not is_instance_valid(pager):
		return
	if pager.get_node_or_null("JarakKolumKiri") != null:
		return
	pager.alignment = BoxContainer.ALIGNMENT_BEGIN
	if pampasan > 0.0:
		# Pad tetap di kiri menampung lebar kolum aksi; tolak satu jarak (gap
		# sebelum jarak fleksibel) supaya pager betul-betul di tengah panel.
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

## Susun pager + keterangan + Close di kiri dan kolum butang aksi di kanan.
## Kolum butang mengisi tinggi penuh dari bawah grid sampai bawah panel (rapat
## dengan grid), manakala pager kekal tepat di tengah panel. BAG turut ada
## kolum untuk butang Use supaya susun atur sama dengan panel lain.
func _susun_footer_aksi(susun: VBoxContainer, pager: Control,
		kotak: Control, kolum: VBoxContainer, baris_butang: Control) -> void:
	if not is_instance_valid(susun) or not is_instance_valid(pager) \
			or not is_instance_valid(kotak) or not is_instance_valid(kolum):
		return
	var indeks: int = pager.get_index()
	for nod in [pager, kotak, baris_butang]:
		if nod != null and is_instance_valid(nod) and nod.get_parent() == susun:
			susun.remove_child(nod)
	if kolum.get_parent() != null:
		kolum.get_parent().remove_child(kolum)
	var ada_kolum: bool = true
	var pampasan: float = (LEBAR_KOLUM_AKSI + JARAK_KOLUM_AKSI) if ada_kolum else 0.0
	_pusat_pager_kolum(pager as HBoxContainer, pampasan)
	var baris := HBoxContainer.new()
	baris.name = "BarisBawah"
	baris.add_theme_constant_override("separation", JARAK_KOLUM_AKSI)
	var kiri := VBoxContainer.new()
	kiri.name = "KolumKeterangan"
	kiri.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kiri.add_theme_constant_override("separation", 3)
	kiri.add_child(pager)
	kiri.add_child(kotak)
	if baris_butang != null and is_instance_valid(baris_butang):
		kiri.add_child(baris_butang)
	baris.add_child(kiri)
	if ada_kolum:
		kolum.custom_minimum_size = Vector2(LEBAR_KOLUM_AKSI, 0.0)
		kolum.size_flags_vertical = Control.SIZE_EXPAND_FILL
		baris.add_child(kolum)
	susun.add_child(baris)
	susun.move_child(baris, indeks)

## Butang ikon Ship Inventory dalam paparan Player Inventory. Rupa sama dengan
## butang tab (28x28, ikon 18 px, glow biru).
func _cipta_butang_kapal_pemain() -> Button:
	var butang := Button.new()
	butang.name = "ButangShipInventory"
	butang.expand_icon = true
	butang.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	butang.focus_mode = Control.FOCUS_NONE
	butang.tooltip_text = "Ship Inventory"
	butang.mouse_filter = Control.MOUSE_FILTER_STOP
	butang.custom_minimum_size = Vector2(28.0, 28.0)
	butang.size = Vector2(28.0, 28.0)
	butang.add_theme_constant_override("icon_max_width", 18)
	var gaya := _gaya_tab(false)
	for keadaan in ["normal", "hover", "pressed", "focus"]:
		butang.add_theme_stylebox_override(keadaan, gaya)
	butang.pressed.connect(_on_butang_kapal_pemain_pressed)
	return butang

## Kemas kini butang Ship Inventory ikut kapal yang sedang dinaiki. Butang
## tersembunyi bila pemain tidak menaiki kapal.
func _kemas_kini_butang_kapal_pemain() -> void:
	if not adalah_mod_pemain(mod_sumber) or not is_instance_valid(butang_kapal_pemain):
		return
	var kapal_naik := _kapal_dipandu_semasa()
	if kapal_naik == null:
		butang_kapal_pemain.visible = false
		if is_instance_valid(_pengimbang_kiri_nama):
			_pengimbang_kiri_nama.visible = true
		_id_kapal_naik_pemain = 0
		return
	butang_kapal_pemain.visible = true
	if is_instance_valid(_pengimbang_kiri_nama):
		_pengimbang_kiri_nama.visible = false
	var id: int = kapal_naik.get_instance_id()
	if id != _id_kapal_naik_pemain:
		_id_kapal_naik_pemain = id
		butang_kapal_pemain.icon = _ikon_kapal_naik(kapal_naik)

## Tekan butang Ship Inventory: tutup paparan Player Inventory dan buka panel
## inventori kapal yang sedang dinaiki.
func _on_butang_kapal_pemain_pressed() -> void:
	if not adalah_mod_pemain(mod_sumber):
		return
	var kapal_naik := _kapal_dipandu_semasa()
	if kapal_naik == null:
		return
	ditutup.emit()
	if kapal_naik.has_method("buka_panel_inventori"):
		kapal_naik.call("buka_panel_inventori")
	Sfx.mainkan("klik", -8.0)

## Mod Player tambahan yang menggantikan ruang stat dengan kotak slot.
func _slot_ganti_aktif() -> bool:
	return mod_sumber == MOD_EQUIPMENT or mod_sumber == MOD_TOOLS_WEAPON

## Tile butang ikon (Stat, Equipment, Tools / Weapon): saiz tetap 30 px,
## ikon 22 px, tiada label. Gaya sama seperti tab inventory kapal: tile rounded
## navy gelap, border cyan, border kuning untuk paparan aktif.
const SAIZ_TILE_BUTANG: float = 30.0
const SAIZ_IKON_TILE_BUTANG: float = 22.0
const JARAK_BUTANG_PEMAIN: int = 4

## Bina tile butang ikon untuk buka paparan Stat, Equipment atau Tools / Weapon.
## Border kuning ditetapkan ikut mod_sumber semasa; panel dibina semula bila
## tukar paparan, jadi border sentiasa ikut paparan yang sedang dibuka.
func _cipta_butang_pemain(nama: String, fail_ikon: String, label: String, mod_tile: String) -> Button:
	var butang := Button.new()
	butang.name = nama
	butang.text = ""
	var laluan: String = "res://scene/Inventory/" + fail_ikon
	butang.icon = load(laluan) as Texture2D if ResourceLoader.exists(laluan) else null
	butang.expand_icon = true
	butang.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	butang.focus_mode = Control.FOCUS_NONE
	butang.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	butang.tooltip_text = label
	butang.custom_minimum_size = Vector2(SAIZ_TILE_BUTANG, SAIZ_TILE_BUTANG)
	butang.size = Vector2(SAIZ_TILE_BUTANG, SAIZ_TILE_BUTANG)
	butang.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	butang.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	butang.add_theme_constant_override("icon_max_width", int(SAIZ_IKON_TILE_BUTANG))
	var aktif: bool = mod_sumber == mod_tile
	for keadaan in ["normal", "hover", "pressed", "disabled", "focus"]:
		butang.add_theme_stylebox_override(keadaan, _gaya_tile_butang(aktif, keadaan))
	return butang

func _gaya_tile_butang(aktif: bool, keadaan: String = "normal") -> StyleBoxFlat:
	var gaya := StyleBoxFlat.new()
	gaya.bg_color = WARNA_SLOT
	gaya.border_color = WARNA_BINGKAI_TERPILIH if aktif else Color(0.36, 0.9, 1.0, 0.9)
	gaya.set_border_width_all(2)
	gaya.set_corner_radius_all(6)
	gaya.set_content_margin_all(4.0)
	match keadaan:
		"hover":
			gaya.bg_color = Color(0.098, 0.278, 0.38, 0.96)
		"pressed":
			gaya.bg_color = Color(0.16, 0.34, 0.44, 0.96)
		"disabled":
			gaya.bg_color = Color(0.054, 0.145, 0.211, 0.55)
		"focus":
			gaya.draw_center = false
			gaya.border_color = Color(0.5, 0.97, 1.0, 1.0)
	return gaya

## Butang Stat: kembali ke paparan stat asal (Health, Hunger, Thirsty,
## Weight, Speed).
func _on_butang_stat_pressed() -> void:
	_buka_paparan_pemain(MOD_PEMAIN)

func _on_butang_equipment_pressed() -> void:
	_buka_paparan_pemain(MOD_EQUIPMENT)

func _on_butang_tools_weapon_pressed() -> void:
	_buka_paparan_pemain(MOD_TOOLS_WEAPON)

func _on_butang_status_pressed() -> void:
	_buka_paparan_pemain(MOD_STATUS)

## Tutup paparan Player semasa dan buka paparan Player yang diminta. Panel
## baharu dibina di atas nod HUD Player Inventory yang sama supaya grid, pager,
## butang aksi, seret dan sorting kekal sama.
func _buka_paparan_pemain(mod: String) -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	# Abaikan isyarat butang lama/dwi (cth iPhone menghantar `pressed` semula
	# bila butang yang ditekan disembunyikan semasa pertukaran paparan).
	if _sedang_tukar_paparan or not visible or not is_inside_tree():
		return
	if mod == mod_sumber:
		return
	var ui: Node = null
	var pokok := get_tree()
	for nod in pokok.get_nodes_in_group("UI_Dunia"):
		if nod is PlayerInventoryUI and is_instance_valid(nod):
			ui = nod
			break
	if ui != null and ui.has_method("buka_paparan"):
		# Panel pemain: tukar paparan pada nod HUD yang sama terus tanpa
		# tutup/buka semula HUD (elak pertukaran keterlihatan bersarang).
		_sedang_tukar_paparan = true
		ui.call("buka_paparan", mod)
		_sedang_tukar_paparan = false
		Sfx.mainkan("klik", -8.0)
		return
	ditutup.emit()
	if not is_inside_tree():
		return
	if ui != null and ui.has_method("show_inventory"):
		ui.call("show_inventory")
	elif ui is CanvasItem:
		(ui as CanvasItem).visible = true
	Sfx.mainkan("klik", -8.0)

## Nama slot yang menggantikan stat untuk mod semasa (kosong untuk mod lain).
func _senarai_slot_ganti() -> Array:
	if mod_sumber == MOD_EQUIPMENT:
		return SLOT_EQUIPMENT
	if mod_sumber == MOD_TOOLS_WEAPON:
		return SLOT_TOOLS_WEAPON
	return []

## Bina kotak slot di ruang stat: 5 slot Equipment atau 4 slot Tool / Weapon
## (kedua-duanya 2 kolum supaya muat dalam tinggi header tetap).
func _bina_slot_ganti(kotak: GridContainer) -> void:
	_slot_ganti.clear()
	for pasangan in _senarai_slot_ganti():
		var id: String = str(pasangan[0])
		var label: String = str(pasangan[1])
		# Bekas menegak: label di luar atas kotak slot, kemudian kotak slot.
		# Alignment END mengekalkan kotak di tempat yang sama bila label
		# disembunyikan (slot berisi).
		var bekas := VBoxContainer.new()
		bekas.name = "BekasSlot_%s" % id.capitalize()
		bekas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bekas.alignment = BoxContainer.ALIGNMENT_END
		bekas.add_theme_constant_override("separation", 0)
		bekas.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var label_slot: Label = _label_slot_ganti(label)
		bekas.add_child(label_slot)
		var slot := SlotGrid.new()
		slot.name = "Slot_%s" % id.capitalize()
		slot.adalah_equip = true
		slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		slot.custom_minimum_size = Vector2(28.0, 28.0)
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		slot.tooltip_text = label
		_hiaskan_slot(slot, false)
		for anak in slot.get_children():
			slot.remove_child(anak)
			anak.queue_free()
		var ruang_ikon := Control.new()
		ruang_ikon.name = "RuangIkonSlot"
		ruang_ikon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ruang_ikon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		slot.add_child(ruang_ikon)
		slot.set_meta("label_slot", label_slot)
		slot.set_meta("ikon_slot", ruang_ikon)
		# Slot Equipment / Tool / Weapon guna laluan input yang sama seperti slot
		# Equipment / Tool / Weapon (drag, highlight, double-tap).
		slot.gui_input.connect(_on_slot_gui_input.bind(slot))
		bekas.add_child(slot)
		kotak.add_child(bekas)
		_slot_ganti[id] = {"slot": slot, "label": label, "bekas": bekas, "label_ui": label_slot}
	_kemas_kini_gaya_slot_ganti()
	_kemas_kini_slot_ganti()

func _label_slot_ganti(teks: String) -> Label:
	var label := Label.new()
	label.name = "LabelSlot"
	label.text = teks
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = false
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 6)
	label.add_theme_color_override("font_color", Color(0.65, 0.9, 1.0, 0.9))
	label.custom_minimum_size = Vector2(0.0, TINGGI_LABEL_SLOT_GANTI)
	return label

func _data_slot_ganti(id: String) -> Dictionary:
	if id == "utility":
		return {}
	if mod_sumber == MOD_EQUIPMENT:
		# Slot Aurora (Body/Head/Leg/Hand/Backpack).
		return _data_aurora_slot(id)
	if mod_sumber == MOD_TOOLS_WEAPON:
		var pemain: Node = _pemain_tempatan()
		var id_meta: String = EquipSenjataRef.item_slot(pemain, id) if pemain != null else ""
		var id_item: String = id_meta if id_meta != "" else str(_pilihan_tool_weapon.get(id, ""))
		if id_meta != "":
			_pilihan_tool_weapon[id] = id_meta
		if id_item.is_empty():
			return {}
		if pemain != null and EquipSenjataRef.item_slot(pemain, id) == id_item:
			# Slot sedang aktif: snapshot equipped ialah satu-satunya sumber
			# durability sebenar (bukan entri beg lama yang mungkin 100).
			var data_eq: Dictionary = DurabilityRef.data_alat(pemain, id)
			if data_eq.is_empty() or str(data_eq.get("id", "")) != id_item:
				data_eq = EquipSenjataRef.data_slot(pemain, id)
			if data_eq.is_empty() or str(data_eq.get("id", "")) != id_item:
				data_eq = EquipSenjataRef.data_lalai(id_item)
			DurabilityRef.siapkan(data_eq)
			if int(data_eq.get("kuantiti", 0)) <= 0:
				data_eq["kuantiti"] = 1
			return _pastikan_ikon_data(data_eq, id_item)
		if pemain == null:
			var snap = _pilihan_data_tool_weapon.get(id, {})
			if typeof(snap) == TYPE_DICTIONARY and str((snap as Dictionary).get("id", "")) == id_item:
				var data_snap: Dictionary = (snap as Dictionary).duplicate(true)
				DurabilityRef.siapkan(data_snap)
				if int(data_snap.get("kuantiti", 0)) <= 0:
					data_snap["kuantiti"] = 1
				return _pastikan_ikon_data(data_snap, id_item)
			var data_lalai: Dictionary = EquipSenjataRef.data_lalai(id_item)
			if not data_lalai.is_empty():
				DurabilityRef.siapkan(data_lalai)
				return _pastikan_ikon_data(data_lalai, id_item)
		for barang in _senarai_inventori_pemain():
			if typeof(barang) == TYPE_DICTIONARY and str(barang.get("id", "")) == id_item:
				return barang
		var snap_akhir = _pilihan_data_tool_weapon.get(id, {})
		if typeof(snap_akhir) == TYPE_DICTIONARY and str((snap_akhir as Dictionary).get("id", "")) == id_item:
			return _pastikan_ikon_data((snap_akhir as Dictionary).duplicate(true), id_item)
		return {}
	return {}

## Ikon peralatan mengisi slot penuh (tiada jidar dalam).
func node_ikon_penuh(ikon: TextureRect) -> void:
	ikon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ikon.offset_left = 0.0
	ikon.offset_top = 0.0
	ikon.offset_right = 0.0
	ikon.offset_bottom = 0.0

## Ikon info item kekal 40x40 di kiri teks, sama seperti Storage_Actual.tscn
## (IkonKeterangan): saiz tetap, tidak meregang penuh ruang Keterangan.
func node_ikon_kecil(ikon: TextureRect) -> void:
	ikon.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	ikon.custom_minimum_size = Vector2(40.0, 40.0)
	ikon.size = Vector2(40.0, 40.0)
	ikon.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	ikon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ikon.offset_left = 0.0
	ikon.offset_top = 0.0
	ikon.offset_right = 40.0
	ikon.offset_bottom = 40.0

func _nama_paparan_item(data: Dictionary) -> String:
	return EquipAuroraRef.nama_kanonik(str(data.get("id", "")), str(data.get("nama", "Item")))

## Pastikan data item mempunyai Texture2D jika ikon_path wujud.
func _pastikan_ikon_data(data: Dictionary, id_item: String) -> Dictionary:
	var hasil: Dictionary = data.duplicate(true)
	if hasil.is_empty():
		hasil = EquipSenjataRef.data_lalai(id_item)
	if str(hasil.get("id", "")) == "" and id_item != "":
		hasil["id"] = id_item
	hasil["nama"] = _nama_paparan_item(hasil)
	if str(hasil.get("id", "")) == GunUpgradeRef.ID_GUN:
		var ikon_gun = GunUpgradeRef.ikon(hasil)
		if ikon_gun is Texture2D:
			hasil["ikon"] = ikon_gun
			hasil["ikon_path"] = GunUpgradeRef.laluan_ikon(hasil)
		return hasil
	if hasil.get("ikon") is Texture2D:
		return hasil
	var laluan: String = str(hasil.get("ikon_path", ""))
	if laluan != "" and ResourceLoader.exists(laluan):
		var tex = load(laluan)
		if tex is Texture2D:
			hasil["ikon"] = tex as Texture2D
	if not (hasil.get("ikon") is Texture2D):
		var lalai: Dictionary = EquipSenjataRef.data_lalai(id_item)
		if lalai.get("ikon") is Texture2D:
			hasil["ikon"] = lalai["ikon"]
	return hasil

func _kemas_kini_slot_ganti() -> void:
	if _slot_ganti.is_empty():
		return
	for id in _slot_ganti.keys():
		var maklumat: Dictionary = _slot_ganti[id]
		var slot: SlotGrid = maklumat.get("slot")
		if not is_instance_valid(slot):
			continue
		var data: Dictionary = _data_slot_ganti(id)
		slot.data = data
		slot.dari_kapal = false
		slot.adalah_equip = true
		slot.add_theme_stylebox_override("panel", _gaya_slot(slot.terpilih))
		var ruang: Control = slot.get_meta("ikon_slot", null)
		if is_instance_valid(ruang):
			for anak in ruang.get_children():
				ruang.remove_child(anak)
				anak.queue_free()
			if not data.is_empty():
				var ikon := TextureRect.new()
				ikon.mouse_filter = Control.MOUSE_FILTER_IGNORE
				ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				node_ikon_penuh(ikon)
				# Ikon mengisi slot penuh (label disembunyikan bila berisi).
				var tekstur = GunUpgradeRef.ikon(data)
				if tekstur is Texture2D:
					ikon.texture = tekstur
				ruang.add_child(ikon)
				DurabilityRef.pasang_penanda(ruang, data)
			elif str(id) == "utility":
				# Slot Utility kosong: papar ikon tambah sebagai penanda.
				var ikon_tambah := TextureRect.new()
				ikon_tambah.name = "IkonUtility"
				ikon_tambah.mouse_filter = Control.MOUSE_FILTER_IGNORE
				ikon_tambah.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ikon_tambah.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				ikon_tambah.texture = IKON_UTILITY
				node_ikon_penuh(ikon_tambah)
				ruang.add_child(ikon_tambah)
		var nama: String = _nama_paparan_item(data)
		# Label slot (Head/Body/Leg/Hand/Backpack/Left Hand/Right Hand/Drone)
		# disembunyikan bila slot berisi supaya ikon memenuhi slot penuh.
		if is_instance_valid(slot.get_meta("label_slot", null)):
			var label_slot: Label = slot.get_meta("label_slot") as Label
			label_slot.text = str(maklumat.get("label", id))
			label_slot.visible = data.is_empty()
		if data.is_empty():
			slot.tooltip_text = str(maklumat.get("label", id))
		else:
			slot.tooltip_text = "%s: %s" % [str(maklumat.get("label", id)), nama]

## Saiz kotak slot ikut ukuran slot grid semasa (maks 38 px) supaya muat ruang
## stat tanpa mengubah saiz panel 264 x 472.
func _kemas_kini_gaya_slot_ganti() -> void:
	# Equipment (5 slot) dan Tools & Weapon (4 slot) guna 2 kolum; bilangan
	# baris dikira daripada bilangan slot. Label berada di luar atas kotak, jadi
	# saiz kotak dihadkan supaya semua baris muat dalam TINGGI_HEADER_PEMAIN.
	var saiz_maks: float = 34.0 if mod_sumber == MOD_EQUIPMENT else 32.0
	var bil_slot: int = maxi(1, _senarai_slot_ganti().size())
	var bil_baris: int = maxi(1, int(ceil(float(bil_slot) / 2.0)))
	var tinggi_baris: float = (TINGGI_HEADER_PEMAIN
		- float(bil_baris) * TINGGI_LABEL_SLOT_GANTI
		- float(bil_baris - 1) * float(JARAK_BARIS_SLOT_GANTI)) \
		/ float(bil_baris)
	var saiz: float = clampf(_ukuran_slot, 22.0, minf(saiz_maks, floorf(tinggi_baris)))
	for id in _slot_ganti.keys():
		var maklumat: Dictionary = _slot_ganti[id]
		var slot: SlotGrid = maklumat.get("slot")
		if is_instance_valid(slot):
			slot.custom_minimum_size = Vector2(saiz, saiz)
		var bekas: Control = maklumat.get("bekas") as Control
		if is_instance_valid(bekas):
			bekas.custom_minimum_size = Vector2(0.0, TINGGI_LABEL_SLOT_GANTI + saiz)

## API untuk DroneDeployer: id item dalam slot Tool / Weapon ("" = kosong).
func id_slot_tool_weapon(slot: String) -> String:
	var s: String = _slot_ui_normalis(slot)
	var id_item: String = str(_pilihan_tool_weapon.get(s, ""))
	if id_item == "":
		var pemain: Node = _pemain_tempatan()
		if pemain != null:
			id_item = EquipSenjataRef.item_slot(pemain, s)
			if id_item != "":
				_pilihan_tool_weapon[s] = id_item
	return id_item

static func _slot_ui_normalis(slot: String) -> String:
	match str(slot):
		"left", "left_hand", "kiri":
			return "left_hand"
		"right", "right_hand", "kanan", "tool":
			return "right_hand"
		"drone", "weapon":
			return "drone"
		"attachment", "lampiran":
			return "attachment"
	return ""

func _pemain_tempatan() -> Node:
	if not is_inside_tree():
		return null
	return PemainTempatanRef.cari(get_tree())

## Benar bila item sedang dipakai dalam slot Equipment (Aurora)
## atau dipilih dalam slot Tool / Weapon pemain. Up/Down tidak menyentuh item ini.
static func id_dilindungi_pemain(pemain: Node, id_item: String) -> bool:
	if pemain == null or not is_instance_valid(pemain) or id_item.is_empty():
		return false
	var slot_items = EquipAuroraRef.slot_items(pemain)
	if typeof(slot_items) == TYPE_DICTIONARY:
		for nilai in (slot_items as Dictionary).values():
			if str(nilai) == id_item:
				return true
	for nilai in EquipSenjataRef.slot_items(pemain).values():
		if str(nilai) == id_item:
			return true
	return false

## Baca pilihan Tool / Weapon yang disimpan pada pemain supaya slot kekal
## menunjuk item yang sama selepas panel dibuka semula (dan Up/Down boleh
## melindungi item tersebut). Pistol aktif menjadi sandaran slot Weapon.
func _muat_pilihan_weapon() -> void:
	var pemain: Node = _pemain_tempatan()
	var pilihan: Dictionary = {"left_hand": "", "right_hand": "", "drone": "", "attachment": ""}
	if pemain != null:
		var semasa: Dictionary = EquipSenjataRef.slot_items(pemain)
		for s in EquipSenjataRef.SLOTS:
			pilihan[str(s)] = str(semasa.get(str(s), ""))
	_pilihan_tool_weapon = pilihan

## Tetapkan satu slot Left Hand / Right Hand / Drone / Attachment (dan snapshot
## datanya) pada pemain. Pilihan disimpan pada meta pemain supaya kekal antara
## paparan dan MP (SP dan MP guna logik yang sama).
func _set_pilihan_tool_weapon(slot: String, id_item: String, data: Dictionary = {}) -> void:
	var s: String = _slot_ui_normalis(slot)
	if not _pilihan_tool_weapon.has(s):
		return
	_pilihan_tool_weapon[s] = id_item
	if id_item == "":
		_pilihan_data_tool_weapon.erase(s)
	elif not data.is_empty():
		_pilihan_data_tool_weapon[s] = data.duplicate(true)
	var pemain: Node = _pemain_tempatan()
	if pemain != null:
		EquipSenjataRef.set_slot(pemain, s, id_item, data)

func _slot_ganti_untuk(slot) -> String:
	for id in _slot_ganti.keys():
		if _slot_ganti[id].get("slot") == slot:
			return str(id)
	return ""

## Tekan slot Equipment: papar keterangan item Aurora (jika ada).
## Tekan slot Tool / Weapon: papar keterangan item yang dipilih, atau kosongkan.
func _on_slot_ganti_gui_input(event: InputEvent, slot: SlotGrid) -> void:
	var tekan: bool = event is InputEventMouseButton \
		and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	if not tekan:
		return
	get_viewport().set_input_as_handled()
	# Laluan sama seperti _on_slot_gui_input: mula drag dan tanda hanya slot ini.
	_seret.tekan(slot, event.position)
	var id: String = _slot_ganti_untuk(slot)
	if id.is_empty():
		return
	var data: Dictionary = _data_slot_ganti(id)
	if data.is_empty():
		_kosongkan_keterangan()
		return
	if mod_sumber == MOD_TOOLS_WEAPON:
		# Tekan slot Tool / Weapon kosong = pilih item seterusnya dari beg.
		pass
	_papar_keterangan(data, false, slot)

func _profil_pemain_semasa() -> Dictionary:
	var data: Dictionary = {}
	var pemain: Node = _pemain_tempatan()
	if pemain != null and is_instance_valid(pemain):
		var meta: Dictionary = ProfilPemainRef.baca_meta(pemain)
		if pemain.has_meta(ProfilPemainRef.META_NAMA):
			data["nama_pemain"] = str(meta.get("nama_pemain", ""))
		if pemain.has_meta("jantina"):
			data["jantina"] = str(meta.get("jantina", "lelaki"))
		if pemain.has_meta(ProfilPemainRef.META_WARNA_KULIT):
			data["warna_kulit"] = int(meta.get("warna_kulit", 0))
		if pemain.has_meta(ProfilPemainRef.META_WARNA_RAMBUT):
			data["warna_rambut"] = int(meta.get("warna_rambut", 0))
		if pemain.has_meta(ProfilPemainRef.META_GAYA_RAMBUT):
			data["gaya_rambut"] = meta.get("gaya_rambut", 0)
	if not NetworkManager.aktif and not SaveManager.profil_penciptaan.is_empty():
		var simpan: Dictionary = ProfilPemainRef.normalisasi(SaveManager.profil_penciptaan)
		for k in simpan.keys():
			if not data.has(k):
				data[k] = simpan[k]
	if str(data.get("nama_pemain", "")).strip_edges() == "" \
			and NetworkManager.aktif and not NetworkManager.mod_server:
		data["nama_pemain"] = str(NetworkManager.nama).strip_edges()
	return ProfilPemainRef.normalisasi(data)

func _lapisan_kepala_pemain(nama: String, mat: ShaderMaterial) -> TextureRect:
	var tr := TextureRect.new()
	tr.name = nama
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.clip_contents = false
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.material = mat
	return tr

func _kemas_kini_avatar_pemain() -> void:
	if _ikon_base_pemain == null or not is_instance_valid(_ikon_base_pemain):
		return
	var profil: Dictionary = _profil_pemain_semasa()
	var tanda: Array = [
		str(profil.get("nama_pemain", "")),
		str(profil.get("jantina", "lelaki")),
		int(profil.get("warna_kulit", 0)),
		int(profil.get("warna_rambut", 0)),
		int(profil.get("gaya_rambut", 0)),
	]
	if tanda == _tanda_profil_pemain:
		return
	_tanda_profil_pemain = tanda
	var gaya: int = int(profil.get("gaya_rambut", 0))
	var lap: Dictionary = ProfilPemainRef.lapisan_gaya(gaya)
	if lap.is_empty():
		lap = ProfilPemainRef.lapisan_gaya(
			ProfilPemainRef.gaya_untuk(str(profil.get("jantina", "lelaki"))))
	_ikon_base_pemain.texture = lap.get("kulit") as Texture2D
	if _lapisan_rambut_pemain != null and is_instance_valid(_lapisan_rambut_pemain):
		_lapisan_rambut_pemain.texture = lap.get("rambut") as Texture2D
	var warna_kulit: Color = ProfilPemainRef.warna_kulit_ke(int(profil.get("warna_kulit", 0)))
	var warna_rambut: Color = ProfilPemainRef.warna_rambut_ke(int(profil.get("warna_rambut", 0)))
	if _mat_kulit_pemain != null:
		_mat_kulit_pemain.set_shader_parameter("mod_lapisan", 1)
		_mat_kulit_pemain.set_shader_parameter("warna_kulit", warna_kulit)
		_mat_kulit_pemain.set_shader_parameter("warna_rambut", warna_rambut)
	if _mat_rambut_pemain != null:
		_mat_rambut_pemain.set_shader_parameter("mod_lapisan", 2)
		_mat_rambut_pemain.set_shader_parameter("warna_kulit", warna_kulit)
		_mat_rambut_pemain.set_shader_parameter("warna_rambut", warna_rambut)
	var nama: String = str(profil.get("nama_pemain", "")).strip_edges()
	if nama == "":
		nama = _nama_pemain_semasa()
	if _label_nama_pemain != null:
		_label_nama_pemain.text = "Name : %s" % nama
	if _label_jantina_pemain != null:
		var jantina_teks: String = "Female" if str(profil.get("jantina", "lelaki")) == "perempuan" else "Male"
		_label_jantina_pemain.text = "Gender : %s" % jantina_teks

func _bina_ui_pemain() -> void:
	_tanda_profil_pemain = []
	var susun := VBoxContainer.new()
	susun.name = "VBoxContainer"
	susun.alignment = BoxContainer.ALIGNMENT_BEGIN
	# 2 px dalam paparan Player (stat/Equipment/Tools) supaya baris tile ikon
	# muat tanpa mengubah saiz panel 264 x 472 atau avatar.
	susun.add_theme_constant_override("separation", 2)
	add_child(susun)

	# Header: nama karakter + kepala pemain berlapis mengisi separuh kiri.
	var header_atas := VBoxContainer.new()
	header_atas.name = "HeaderInventory"
	header_atas.add_theme_constant_override("separation", 2)
	susun.add_child(header_atas)

	# Baris nama: butang Ship Inventory di kiri (bucu kiri atas), nama pemain
	# di tengah. Butang disembunyikan bila pemain tidak menaiki kapal.
	var baris_nama := HBoxContainer.new()
	baris_nama.name = "BarisNamaPemain"
	baris_nama.add_theme_constant_override("separation", 4)
	header_atas.add_child(baris_nama)

	butang_kapal_pemain = _cipta_butang_kapal_pemain()
	butang_kapal_pemain.visible = false
	baris_nama.add_child(butang_kapal_pemain)

	# Pengimbang kiri 28 px muncul bila butang Ship Inventory tersembunyi,
	# supaya nama pemain sentiasa tepat di tengah baris/panel.
	_pengimbang_kiri_nama = Control.new()
	_pengimbang_kiri_nama.name = "PengimbangNamaKiri"
	_pengimbang_kiri_nama.custom_minimum_size = Vector2(28.0, 28.0)
	_pengimbang_kiri_nama.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris_nama.add_child(_pengimbang_kiri_nama)

	var label_nama_karakter := Label.new()
	label_nama_karakter.name = "NamaKarakter"
	var tajuk_karakter := "Character"
	if NetworkManager.aktif and not NetworkManager.mod_server and str(NetworkManager.nama) != "":
		tajuk_karakter = str(NetworkManager.nama)
	label_nama_karakter.text = tajuk_karakter
	label_nama_karakter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_nama_karakter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_nama_karakter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	baris_nama.add_child(label_nama_karakter)

	# Pengimbang kiri supaya nama kekal di tengah baris.
	var pengimbang := Control.new()
	pengimbang.name = "PengimbangNama"
	pengimbang.custom_minimum_size = Vector2(28.0, 28.0)
	pengimbang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris_nama.add_child(pengimbang)

	var baris_header := HBoxContainer.new()
	baris_header.name = "HeaderBaseState"
	# Rapatkan bar status dengan kepala pemain tanpa bertindih.
	baris_header.add_theme_constant_override("separation", 2)
	baris_header.custom_minimum_size = Vector2(0.0, TINGGI_HEADER_PEMAIN)
	header_atas.add_child(baris_header)

	var kolom_avatar := VBoxContainer.new()
	kolom_avatar.name = "KolomAvatarPemain"
	kolom_avatar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kolom_avatar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	kolom_avatar.add_theme_constant_override("separation", 1)
	kolom_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris_header.add_child(kolom_avatar)

	_mat_kulit_pemain = ShaderMaterial.new()
	_mat_kulit_pemain.shader = SHADER_WARNA_KEPALA
	_mat_kulit_pemain.set_shader_parameter("mod_lapisan", 1)
	_mat_rambut_pemain = ShaderMaterial.new()
	_mat_rambut_pemain.shader = SHADER_WARNA_KEPALA
	_mat_rambut_pemain.set_shader_parameter("mod_lapisan", 2)

	# Dua lapisan kepala yang sama seperti skrin Player Creation: kulit (dengan
	# telinga) di bawah, rambut di atas. BaseState kekal nama nod untuk ujian UI.
	var ikon_base := _lapisan_kepala_pemain("BaseState", _mat_kulit_pemain)
	ikon_base.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ikon_base.size_flags_vertical = Control.SIZE_EXPAND_FILL
	kolom_avatar.add_child(ikon_base)
	_ikon_base_pemain = ikon_base
	_lapisan_rambut_pemain = _lapisan_kepala_pemain("LapisanRambut", _mat_rambut_pemain)
	ikon_base.add_child(_lapisan_rambut_pemain)
	_lapisan_rambut_pemain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Gap kecil antara kepala dengan baris Name, kemudian dua baris teks tema.
	var jarak_nama := Control.new()
	jarak_nama.name = "JarakKepalaNama"
	jarak_nama.custom_minimum_size = Vector2(0.0, 2.0)
	jarak_nama.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kolom_avatar.add_child(jarak_nama)

	_label_nama_pemain = Label.new()
	_label_nama_pemain.name = "LabelNamaPemain"
	_label_nama_pemain.text = "Name : "
	_label_nama_pemain.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_nama_pemain.add_theme_font_size_override("font_size", 7)
	_label_nama_pemain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kolom_avatar.add_child(_label_nama_pemain)

	_label_jantina_pemain = Label.new()
	_label_jantina_pemain.name = "LabelJantinaPemain"
	_label_jantina_pemain.text = "Gender : "
	_label_jantina_pemain.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_jantina_pemain.add_theme_font_size_override("font_size", 7)
	_label_jantina_pemain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kolom_avatar.add_child(_label_jantina_pemain)
	_kemas_kini_avatar_pemain()

	# Tiga bar status (Health/Hunger/Thirsty) di sebelah kanan kepala pemain.
	# UI Equipment / Tools & Weapon ganti ruang stat ini dengan kotak slot.
	if _slot_ganti_aktif():
		var ruang_slot := VBoxContainer.new()
		ruang_slot.name = "RuangSlotPemain"
		ruang_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ruang_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ruang_slot.size_flags_stretch_ratio = 1.05
		ruang_slot.add_theme_constant_override("separation", 2)
		baris_header.add_child(ruang_slot)
		_kotak_slot_ganti = GridContainer.new()
		_kotak_slot_ganti.name = "KotakSlotPemain"
		_kotak_slot_ganti.columns = 2
		_kotak_slot_ganti.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_kotak_slot_ganti.add_theme_constant_override("h_separation", 4)
		_kotak_slot_ganti.add_theme_constant_override("v_separation", JARAK_BARIS_SLOT_GANTI)
		ruang_slot.add_child(_kotak_slot_ganti)
		_bina_slot_ganti(_kotak_slot_ganti)
	else:
		var status_pemain := preload("res://scene/ui/StatusPemainPanel.gd").new()
		status_pemain.name = "RuangStatPemain"
		status_pemain.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		status_pemain.size_flags_vertical = Control.SIZE_EXPAND_FILL
		# Sedikit lebih lebar daripada ruang PNG supaya status bergerak ke kiri
		# sedikit dan lebih rapat dengan astronaut.
		status_pemain.size_flags_stretch_ratio = 1.05
		baris_header.add_child(status_pemain)

	# Tiga tile butang ikon (Stat, Equipment, Tools / Weapon) di bawah
	# avatar/stat, sebelah kiri, sebelah menyebelah, di atas heading INVENTORY.
	# Ruang JarakHeaderGrid (fleksibel) menampung baris ini; saiz panel
	# 264 x 472 dan baris INVENTORY + grid tidak berubah. Baki ruang tepat
	# 30 px supaya ruang info 50 px (sama seperti Ship Inventory) muat.
	var jarak_header := Control.new()
	jarak_header.name = "JarakHeaderGrid"
	jarak_header.size_flags_vertical = Control.SIZE_EXPAND_FILL
	jarak_header.custom_minimum_size = Vector2(0.0, SAIZ_TILE_BUTANG)
	jarak_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if mod_sumber == MOD_STATUS:
		# Tab Status: baris tab kekal rapat di bawah header, tidak terapung.
		jarak_header.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	susun.add_child(jarak_header)
	var baris_butang_pemain := HBoxContainer.new()
	baris_butang_pemain.name = "BarisButangPemain"
	baris_butang_pemain.alignment = BoxContainer.ALIGNMENT_BEGIN
	baris_butang_pemain.add_theme_constant_override("separation", JARAK_BUTANG_PEMAIN)
	baris_butang_pemain.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	jarak_header.add_child(baris_butang_pemain)
	baris_butang_pemain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	butang_stat = _cipta_butang_pemain("ButangStat", "btn_stat.png", "Stat", MOD_PEMAIN)
	butang_stat.pressed.connect(_on_butang_stat_pressed)
	butang_stat.gui_input.connect(_on_butang_pemain_gui_input.bind(MOD_PEMAIN))
	baris_butang_pemain.add_child(butang_stat)
	butang_equipment = _cipta_butang_pemain("ButangEquipment", "btn_equipment.png", "Equipment", MOD_EQUIPMENT)
	butang_equipment.pressed.connect(_on_butang_equipment_pressed)
	butang_equipment.gui_input.connect(_on_butang_pemain_gui_input.bind(MOD_EQUIPMENT))
	baris_butang_pemain.add_child(butang_equipment)
	butang_tools_weapon = _cipta_butang_pemain("ButangToolsWeapon", "btn_tools_weapon.png", "Tools / Weapon", MOD_TOOLS_WEAPON)
	butang_tools_weapon.pressed.connect(_on_butang_tools_weapon_pressed)
	butang_tools_weapon.gui_input.connect(_on_butang_pemain_gui_input.bind(MOD_TOOLS_WEAPON))
	baris_butang_pemain.add_child(butang_tools_weapon)
	butang_status = _cipta_butang_pemain("ButangStatus", "btn_status.png", "Status", MOD_STATUS)
	butang_status.pressed.connect(_on_butang_status_pressed)
	butang_status.gui_input.connect(_on_butang_pemain_gui_input.bind(MOD_STATUS))
	baris_butang_pemain.add_child(butang_status)

	if mod_sumber == MOD_STATUS:
		_bina_ui_status(susun)
		return

	var tajuk := Label.new()
	tajuk.name = "TajukInventory"
	tajuk.text = "INVENTORY"
	tajuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	susun.add_child(tajuk)

	# Player dan Ship tiada kotak search; hanya Storage yang ada search.
	scroll_beg = ScrollContainer.new()
	scroll_beg.name = "ScrollBeg"
	scroll_beg.size_flags_vertical = Control.SIZE_FILL
	scroll_beg.custom_minimum_size = Vector2(0.0, TINGGI_GRID_PEMAIN)
	scroll_beg.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	susun.add_child(scroll_beg)

	var wadah_beg := VBoxContainer.new()
	wadah_beg.name = "WadahBeg"
	wadah_beg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wadah_beg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_beg.add_child(wadah_beg)

	var tengah_beg := HBoxContainer.new()
	tengah_beg.name = "CenterBeg"
	tengah_beg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tengah_beg.alignment = BoxContainer.ALIGNMENT_CENTER
	wadah_beg.add_child(tengah_beg)

	grid_beg = _cipta_grid("GridBeg")
	tengah_beg.add_child(grid_beg)

	pager_beg = HBoxContainer.new()
	pager_beg.name = "PagerBeg"
	pager_beg.alignment = BoxContainer.ALIGNMENT_CENTER
	pager_beg.add_theme_constant_override("separation", 4)
	susun.add_child(pager_beg)
	butang_sebelum_beg = _cipta_anak_panah("SebelumBeg", "<", -1, _tukar_halaman_beg)
	pager_beg.add_child(butang_sebelum_beg)
	label_halaman_beg = Label.new()
	label_halaman_beg.name = "HalamanBeg"
	label_halaman_beg.text = "1/1"
	label_halaman_beg.add_theme_font_size_override("font_size", 8)
	label_halaman_beg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pager_beg.add_child(label_halaman_beg)
	butang_selepas_beg = _cipta_anak_panah("SelepasBeg", ">", 1, _tukar_halaman_beg)
	pager_beg.add_child(butang_selepas_beg)

	var kotak_keterangan := HBoxContainer.new()
	kotak_keterangan.name = "Keterangan"
	# Ruang info tetap 50 px, sama seperti layout Ship Inventory.
	kotak_keterangan.custom_minimum_size = Vector2(0.0, TINGGI_KETERANGAN_PEMAIN)
	kotak_keterangan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kotak_keterangan.add_theme_constant_override("separation", 6)
	kotak_keterangan.clip_contents = true
	susun.add_child(kotak_keterangan)

	ikon_keterangan = TextureRect.new()
	ikon_keterangan.name = "IkonKeterangan"
	ikon_keterangan.custom_minimum_size = Vector2(40.0, 40.0)
	ikon_keterangan.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ikon_keterangan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ikon_keterangan.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ikon_keterangan.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	kotak_keterangan.add_child(ikon_keterangan)

	_bina_teks_keterangan(kotak_keterangan)

	var kolum_drop := VBoxContainer.new()
	kolum_drop.name = "ButangDropKolum"
	kolum_drop.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kolum_drop.add_theme_constant_override("separation", 2)
	kotak_keterangan.add_child(kolum_drop)
	butang_use = Button.new()
	butang_use.name = "ButangUse"
	butang_use.text = "Use"
	butang_use.custom_minimum_size = Vector2(46.0, 18.0)
	butang_use.add_theme_font_size_override("font_size", 7)
	butang_use.disabled = true
	butang_use.pressed.connect(_on_use_pressed)
	kolum_drop.add_child(butang_use)
	butang_drop = Button.new()
	butang_drop.name = "ButangDrop"
	butang_drop.text = "Drop"
	butang_drop.custom_minimum_size = Vector2(46.0, 18.0)
	butang_drop.add_theme_font_size_override("font_size", 7)
	butang_drop.disabled = true
	butang_drop.pressed.connect(_on_drop_pressed)
	kolum_drop.add_child(butang_drop)
	butang_drop_semua = Button.new()
	butang_drop_semua.name = "ButangDropAll"
	butang_drop_semua.text = "Drop All"
	butang_drop_semua.custom_minimum_size = Vector2(46.0, 18.0)
	butang_drop_semua.add_theme_font_size_override("font_size", 7)
	butang_drop_semua.disabled = true
	butang_drop_semua.pressed.connect(_on_drop_all_pressed)
	kolum_drop.add_child(butang_drop_semua)

	var baris_butang := HBoxContainer.new()
	baris_butang.name = "HBoxContainer"
	baris_butang.alignment = BoxContainer.ALIGNMENT_CENTER
	susun.add_child(baris_butang)

	var butang_tutup := Button.new()
	butang_tutup.name = "CloseButton"
	butang_tutup.text = "Close"
	butang_tutup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	butang_tutup.pressed.connect(_on_tutup)
	baris_butang.add_child(butang_tutup)
	_susun_footer_aksi(susun, pager_beg, kotak_keterangan, kolum_drop, baris_butang)

func _bina_lapisan_berat() -> void:
	var lapis := Control.new()
	lapis.name = "LapisanBerat"
	lapis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lapis)
	_lapisan_berat = lapis
	label_berat_kapal = _cipta_label_berat("LabelBeratKapal")
	label_overweight_kapal = _cipta_label_overweight("OverweightKapal")
	label_berat_pemain = _cipta_label_berat("LabelBeratPemain")
	label_overweight_pemain = _cipta_label_overweight("OverweightPemain")
	if mod_sumber == "beg":
		# Beg tiada had berat; hanya berat pemain (x/1000) dipaparkan.
		label_berat_kapal.visible = false
		label_overweight_kapal.visible = false
	resized.connect(_susun_berat)

func _cipta_label_berat(nama: String) -> Label:
	var label := Label.new()
	label.name = nama
	label.text = "0/0"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", SAIZ_FON_BERAT)
	_lapisan_berat.add_child(label)
	return label

func _cipta_label_overweight(nama: String) -> Label:
	var label := Label.new()
	label.name = nama
	label.text = StatusPemainRef.TEKS_OVERWEIGHT
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label.clip_text = true
	label.visible = false
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", SAIZ_FON_OVERWEIGHT)
	label.add_theme_color_override("font_color", StatusPemainRef.WARNA_OVERWEIGHT)
	_lapisan_berat.add_child(label)
	return label

## Ruang label berat: kanan baris pertama grid hingga tepi kanan panel.
func _kemas_label_berat(label: Label, overd: Label, grid: GridContainer) -> void:
	if not is_instance_valid(label) or not is_instance_valid(_lapisan_berat):
		return
	if not is_instance_valid(grid) or grid.get_child_count() == 0:
		return
	var slot: Control = grid.get_child(0) as Control
	if slot == null:
		return
	var lapis_asal: Vector2 = _lapisan_berat.global_position
	var grid_r: Rect2 = grid.get_global_rect()
	var kiri: float = grid_r.end.x - lapis_asal.x + 2.0
	var kanan: float = _lapisan_berat.size.x - 4.0
	var lebar: float = maxf(kanan - kiri, LEBAR_BERAT_MIN)
	var font: Font = label.get_theme_font("font")
	var saiz: int = StatusPemainRef.saiz_fon_untuk_lebar(label.text, font, lebar,
		SAIZ_FON_BERAT, SAIZ_FON_BERAT_MIN)
	if int(label.get_theme_font_size("font_size")) != saiz:
		label.add_theme_font_size_override("font_size", saiz)
	var tinggi: float = maxf(label.get_minimum_size().y, 1.0)
	label.size = Vector2(lebar, tinggi)
	var tengah_baris: float = slot.get_global_rect().get_center().y - lapis_asal.y
	label.position = Vector2(kiri, tengah_baris - tinggi * 0.5)
	if is_instance_valid(overd) and overd.visible:
		var tinggi_o: float = maxf(overd.get_minimum_size().y, 1.0)
		overd.size = Vector2(lebar, tinggi_o)
		overd.position = Vector2(kiri, label.position.y + tinggi + 1.0)

func _susun_berat() -> void:
	if not is_instance_valid(_lapisan_berat):
		return
	_kemas_label_berat(label_berat_kapal, label_overweight_kapal, grid_kapal)
	_kemas_label_berat(label_berat_pemain, label_overweight_pemain, grid_beg)
	if is_instance_valid(butang_belah):
		_susun_butang_belah()

func _kemas_kini_berat() -> void:
	if is_instance_valid(label_berat_pemain):
		var berat_p: float = InventoriSusunRef.berat_pemain(self)
		var had_p: float = StatusPemainRef.HAD_BERAT_PEMAIN
		label_berat_pemain.text = InventoriSusunRef.teks_berat_pemain(berat_p)
		var kuning_p: bool = StatusPemainRef.berat_amaran(berat_p, had_p)
		label_berat_pemain.modulate = StatusPemainRef.WARNA_BERAT_AMARAN if kuning_p else Color.WHITE
		if is_instance_valid(label_overweight_pemain):
			label_overweight_pemain.visible = StatusPemainRef.berat_penuh(berat_p, had_p)
	if is_instance_valid(label_berat_kapal) and mod_sumber != "beg":
		var berat: float = 0.0
		if kapal != null and is_instance_valid(kapal) and kapal.has_method("berat_kapal_berkesan"):
			berat = float(kapal.call("berat_kapal_berkesan"))
		else:
			berat = InventoriSusunRef.berat_kapal_pemain(self)
		label_berat_kapal.text = InventoriSusunRef.teks_berat_kapal(berat)
		var had_k: float = StatusPemainRef.HAD_BERAT_KAPAL
		var kuning_k: bool = StatusPemainRef.berat_amaran(berat, had_k)
		label_berat_kapal.modulate = StatusPemainRef.WARNA_BERAT_AMARAN if kuning_k else Color.WHITE
		if is_instance_valid(label_overweight_kapal):
			label_overweight_kapal.visible = StatusPemainRef.berat_penuh(berat, had_k)
		_kemas_kini_kelajuan_kapal(berat, had_k)
	_susun_berat()

func _kemas_kini_kelajuan_kapal(berat_v: float, had_berat: float) -> void:
	if not is_instance_valid(label_kelajuan_stat):
		return
	# Guna kelajuan sebenar kapal daripada nod kapal (termasuk semua upgrade yang
	# dipasang), kemudian penalti berat 90%/100% kongsi dengan logik gerak. Tiada
	# formula upgrade berasingan dikira di panel.
	var kelajuan_sebenar: float = 0.0
	if kapal != null and is_instance_valid(kapal):
		if kapal.has_method("kelajuan_sebenar_kapal"):
			kelajuan_sebenar = float(kapal.call("kelajuan_sebenar_kapal"))
		elif "kelajuan" in kapal:
			kelajuan_sebenar = float(kapal.get("kelajuan"))
		elif kapal.has_method("kelajuan_asas_kapal"):
			kelajuan_sebenar = float(kapal.call("kelajuan_asas_kapal"))
	label_kelajuan_stat.text = str(StatusPemainRef.kelajuan_berkesan(kelajuan_sebenar, berat_v, had_berat))

func _tekstr_base_state() -> Texture2D:
	var sumber := load("res://scene/astro/Image_829.png") as Texture2D
	if sumber == null:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = sumber
	var lebar := int(sumber.get_width() * 0.5)
	atlas.region = Rect2(0, 0, lebar, sumber.get_height())
	return atlas

# ==========================================================
# TAB STATUS: senarai 24 skill ikut kategori (saiz tetap)
# ==========================================================
func _skill_data_tempatan() -> Dictionary:
	var sm = get_node_or_null("/root/SkillManager")
	if sm != null and typeof(sm.get("data")) == TYPE_DICTIONARY:
		return sm.data
	return SkillRef.lalai()

func _bina_ui_status(susun: VBoxContainer) -> void:
	var tajuk_s := Label.new()
	tajuk_s.name = "TajukStatus"
	tajuk_s.text = "STATUS"
	tajuk_s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	susun.add_child(tajuk_s)
	scroll_status = ScrollContainer.new()
	scroll_status.name = "ScrollStatus"
	scroll_status.custom_minimum_size = Vector2(0.0, 60.0)
	scroll_status.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_status.clip_contents = true
	scroll_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_status.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	susun.add_child(scroll_status)
	senarai_status = VBoxContainer.new()
	senarai_status.name = "SenaraiSkill"
	senarai_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	senarai_status.add_theme_constant_override("separation", 4)
	scroll_status.add_child(senarai_status)
	var baris_tutup_s := HBoxContainer.new()
	baris_tutup_s.name = "BarisTutupStatus"
	baris_tutup_s.alignment = BoxContainer.ALIGNMENT_CENTER
	susun.add_child(baris_tutup_s)
	var butang_tutup_s := Button.new()
	butang_tutup_s.name = "CloseButton"
	butang_tutup_s.text = "Close"
	butang_tutup_s.custom_minimum_size = Vector2(80.0, 20.0)
	butang_tutup_s.add_theme_font_size_override("font_size", 8)
	butang_tutup_s.pressed.connect(_on_tutup)
	baris_tutup_s.add_child(butang_tutup_s)
	_segarkan_status()

func _segarkan_status() -> void:
	if not is_instance_valid(senarai_status):
		return
	for anak in senarai_status.get_children():
		senarai_status.remove_child(anak)
		anak.queue_free()
	var state: Dictionary = _skill_data_tempatan()
	for kategori in SkillRef.KATEGORI:
		var tajuk_kat := Label.new()
		tajuk_kat.name = "Kategori_" + str(kategori)
		tajuk_kat.text = str(kategori).to_upper()
		tajuk_kat.add_theme_font_size_override("font_size", 8)
		tajuk_kat.add_theme_color_override("font_color", Color(0.45, 0.9, 1.0))
		senarai_status.add_child(tajuk_kat)
		for s in SkillRef.kategori_skill(str(kategori)):
			senarai_status.add_child(_cipta_baris_skill(state, s))

func _cipta_baris_skill(state: Dictionary, s: Dictionary) -> HBoxContainer:
	var id: String = str(s.get("id", ""))
	var baris := HBoxContainer.new()
	baris.name = "Skill_" + id
	baris.add_theme_constant_override("separation", 4)
	var ikon := TextureRect.new()
	ikon.name = "IkonSkill"
	ikon.custom_minimum_size = Vector2(22.0, 22.0)
	ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ikon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	ikon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var laluan: String = str(s.get("ikon", ""))
	if laluan != "" and ResourceLoader.exists(laluan):
		ikon.texture = load(laluan) as Texture2D
	baris.add_child(ikon)
	var kolum := VBoxContainer.new()
	kolum.name = "MaklumatSkill"
	kolum.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kolum.add_theme_constant_override("separation", 1)
	baris.add_child(kolum)
	var atas := HBoxContainer.new()
	atas.name = "BarisNamaSkill"
	atas.add_theme_constant_override("separation", 4)
	kolum.add_child(atas)
	var label_nama := Label.new()
	label_nama.name = "NamaSkill"
	label_nama.text = str(s.get("nama", id))
	label_nama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_nama.add_theme_font_size_override("font_size", 8)
	atas.add_child(label_nama)
	var lv: int = int(SkillRef.level(state, id))
	var label_level := Label.new()
	label_level.name = "LevelSkill"
	label_level.text = "Level %d" % lv
	label_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label_level.add_theme_font_size_override("font_size", 8)
	label_level.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	atas.add_child(label_level)
	var bar_xp := ProgressBar.new()
	bar_xp.name = "XpBar"
	bar_xp.custom_minimum_size = Vector2(0.0, 6.0)
	bar_xp.show_percentage = false
	bar_xp.min_value = 0.0
	if lv >= SkillRef.MAX_LEVEL:
		bar_xp.max_value = 100.0
		bar_xp.value = 100.0
	else:
		var perlu: int = SkillRef.xp_untuk_level(lv)
		bar_xp.max_value = float(perlu)
		bar_xp.value = float(clampi(SkillRef.xp(state, id), 0, perlu))
	var gaya_latar := StyleBoxFlat.new()
	gaya_latar.bg_color = Color(0.04, 0.11, 0.17, 0.95)
	gaya_latar.set_corner_radius_all(3)
	var gaya_isi := StyleBoxFlat.new()
	gaya_isi.bg_color = Color(0.25, 0.82, 1.0, 0.95)
	gaya_isi.set_corner_radius_all(3)
	bar_xp.add_theme_stylebox_override("background", gaya_latar)
	bar_xp.add_theme_stylebox_override("fill", gaya_isi)
	kolum.add_child(bar_xp)
	var label_efek := Label.new()
	label_efek.name = "EfekSkill"
	label_efek.text = SkillRef.teks_efek(state, id)
	label_efek.add_theme_font_size_override("font_size", 7)
	label_efek.add_theme_color_override("font_color", Color(0.78, 0.94, 1.0))
	label_efek.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_efek.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kolum.add_child(label_efek)
	var teks_ms: String = SkillRef.teks_milestone(state, id)
	var label_ms := Label.new()
	label_ms.name = "MilestoneSkill"
	label_ms.text = teks_ms
	label_ms.visible = teks_ms != ""
	label_ms.add_theme_font_size_override("font_size", 7)
	label_ms.add_theme_color_override("font_color", Color(1.0, 0.65, 0.3))
	label_ms.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_ms.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kolum.add_child(label_ms)
	return baris
