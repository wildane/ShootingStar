class_name IkonInteraksi
extends CanvasLayer

## HUD kanan pemain: SATU set butang yang kekal di tempat sama.
## - Slot atas: ikon character (astronaut) bila tiada sasaran, ikon perabot,
##   ikon beg, atau ikon Board/Scrap bila dekat kapal.
## - Slot kedua: butang Equipment (buka tab Character/equipment), atau ikon
##   Ship Inventory bila dekat kapal.
## - 5 slot bawah (tangan kanan, tangan kiri, drone, backpack, attachment)
##   kekal sama dalam semua keadaan.
##
## Tiada fade bila jarak kapal/perabot/beg berubah. Fade hanya digunakan bila
## pemain menaiki kapal (tukar kepada set butang kapal yang banyak) atau turun.
##
## SP dan MP guna logik yang sama: pemain tempatan (meta `local`) menentukan
## jarak. Kapal, beg dan perabot berkongsi perbandingan jarak yang sama supaya
## hanya satu ikon interaksi kelihatan pada satu masa.

const IkonWarna := preload("res://scene/ui/IkonWarna.gd")
const SafeArea := preload("res://scene/ui/SafeArea.gd")
const SkripInventoriHud := preload("res://scene/level_3/level_3_inventory.gd")
const SkripDrone := preload("res://scene/WeaponAttachment/Drone/DroneDeployer.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const DurabilityRef := preload("res://scene/Item/Durability.gd")
const GunUpgradeRef := preload("res://scene/astro/GunUpgrade.gd")
const ShipInventoryPanelRef := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")

## Ikon HUD kanan. LOLONG: butang slot bawah guna PNG 256 x 256 filled.
const IKON_EQUIPMENT: Texture2D = preload("res://scene/Inventory/btn_equipment.png")
const IKON_PEMAIN: Texture2D = preload("res://scene/ui/ikon_pemain_biru.png")
const IKON_INVENTORI_KAPAL: Texture2D = preload("res://scene/ui/ship_inventory_icon.svg")
const IKON_BOARD_LALAI: Texture2D = preload("res://scene/ui/ikon_kapal_biru.png")
const IKON_SCRAP: Texture2D = preload("res://scene/ui/ikon_kapal_scrap_merah.png")
const IKON_TANGAN_KANAN: Texture2D = preload("res://scene/ui/ikon/butang_tangan_kanan.png")
const IKON_TANGAN_KIRI: Texture2D = preload("res://scene/ui/ikon/butang_tangan_kiri.png")
const IKON_DRONE_LALAI: Texture2D = preload("res://scene/ui/ikon/butang_drone.png")
const IKON_BACKPACK_LALAI: Texture2D = preload("res://scene/ui/ikon/butang_backpack.png")
const IKON_ATTACHMENT_LALAI: Texture2D = preload("res://scene/ui/ikon/butang_attachment.png")
const IKON_UTILITY: Texture2D = preload("res://scene/ui/ikon/butang_utility.png")
const IKON_UNEQUIP_MERAH: Texture2D = preload("res://scene/ui/ikon/butang_unequip_merah.png")
const KOLUM_PANEL_EXPAND: int = 5
## Petak panel expand sama saiz dengan butang HUD kanan (38 x 38). Dengan
## content margin JIDAR_IKON 8, kawasan ikon visual = 38 - 2 x 8 = 22 px.
const SAIZ_PETAK_EXPAND: float = SAIZ_BUTANG_SLOT
const SELA_PETAK_EXPAND: int = 4
const JIDAR_PANEL_EXPAND: float = 0.0
const BINGKAI_PANEL_EXPAND: float = 0.0
const JIDAR_SKRIN_PANEL: float = 8.0
const JARAK_PANEL_EXPAND: float = 4.0
const LAMA_BUKA_EXPAND: float = 0.12
const LAMA_TUTUP_EXPAND: float = 0.08
const JARAK_SLIDE_EXPAND: float = 14.0
const DRONE_RINGAN: PackedScene = preload("res://scene/WeaponAttachment/Drone/DroneRingan.tscn")
const DRONE_SEDERHANA: PackedScene = preload("res://scene/WeaponAttachment/Drone/DroneSederhana.tscn")
const DRONE_BERAT: PackedScene = preload("res://scene/WeaponAttachment/Drone/DroneBerat.tscn")
const DRONE_NAMES: Array[String] = ["Mk I Combat Drone", "Mk II Combat Drone", "Mk III Combat Drone"]
const DRONE_ITEM_IDS: Array[String] = ["drone_ringan", "drone_sederhana", "drone_berat"]

## Kumpulan nod yang boleh diinteraksi (sama seperti pintasan F).
const KUMPULAN_INTERAKSI: Array[String] = [
	"Furniture", "PerabotNeutral", "Storage", "Turret", "Smelter", "Kitchen",
	"StesenCas", "ResearchTable", "SolarModule", "PowerInverter", "SpaceFactory",
]

## Jarak ikon kapal dan beg (nilai sama dengan SpaceshipActual/BegBarang).
const JARAK_KAPAL_DEKAT: float = 56.0
const JARAK_KAPAL_SCRAP: float = 28.0
const JARAK_BEG: float = 32.0

## Saiz dan kedudukan butang anchor atas: sama dengan ikon Board kapal.
const SAIZ_BUTANG: float = 46.0
## Saiz tetap 6 butang HUD bawah (Equipment + 5 slot). Dengan JIDAR_IKON 8,
## kotak ikon visual = 38 - 2 x 8 = 22 px, sama saiz visual dengan ikon HUD
## kapal (Weight 22 px; grid/kapal lebih kurang 20-24 px).
const SAIZ_BUTANG_SLOT: float = 38.0
## Pusat 46 px butang (17 + 23 = 40) sama aras pusat BuildButton (20..60).
const JIDAR_ATAS: float = 17.0
const JIDAR_IKON: float = 8.0
const OFFSET_KIRI: float = -58.0
const OFFSET_KANAN: float = -12.0
## Slot bawah dirapatkan ke arah ikon anchor (slot atas): kotak butang slot
## bawah 38 px bertindih 8 px pada padding lutsinar, jadi jarak visual ikon
## 22 px = 8 px sama rata. Slot atas kekal 46 px di JIDAR_ATAS dan tidak
## berubah kedudukan atau saiz.
const SELA_BUTANG: int = -8
## Tempoh pudar masuk/keluar bila set HUD pemain bertukar dengan set kapal.
const TEMPOH_TUKAR_SET: float = 0.2
const WARNA_BIRU := Color(0.37, 0.83, 1.0, 1.0)

## Ikon setiap jenis perabot (sama dengan ikon menu bina).
const SUMBER_IKON: Dictionary = {
	"smelter": preload("res://scene/level_3/build_system/smelter/smelter_sprite.png"),
	"kitchen": preload("res://scene/level_3/build_system/kitchen_table/Image_423.png"),
	"fabricator": preload("res://scene/level_3/build_system/fabricator/Image_873.png"),
	"storage": preload("res://scene/level_3/build_system/storage/StorageIcon.svg"),
	"charging": preload("res://scene/level_3/build_system/ChargingStation/ChargingStation.png"),
	"inverter": preload("res://scene/level_3/build_system/PowerInverter/Image_127.png"),
	"solar": preload("res://scene/level_3/build_system/SolarModule/Image_43.png"),
	"research": preload("res://scene/level_3/build_system/research_table/Image_334.png"),
	"turret": preload("res://scene/level_3/build_system/turret/TurretIcon.png"),
	"factory": preload("res://scene/level_3/build_system/SpaceFactory/spac_factory_icon.png"),
}

const NAMA_IKON: Dictionary = {
	"smelter": "Smelter",
	"kitchen": "Kitchen",
	"fabricator": "Fabricator",
	"storage": "Storage",
	"charging": "Charging Station",
	"inverter": "Power Inverter",
	"solar": "Solar Panel",
	"research": "Research Table",
	"turret": "Turret",
	"factory": "Space Factory",
}

var _butang: Button = null
var _slot_interaksi: Control = null
var _kolum: VBoxContainer = null
var _butang_inventori: Button = null
## Alias nama baharu untuk butang Equipment (slot kedua).
var _butang_equipment: Button = null
var _butang_tangan_kanan: Button = null
var _butang_tangan_kiri: Button = null
var _butang_drone: Button = null
var _butang_backpack: Button = null
var _butang_attachment: Button = null
var _id_kanan: String = "__"
var _id_kiri: String = "__"
var _id_backpack: String = "__"
var _tanda_ikon_kanan: String = "__"
var _tanda_ikon_kiri: String = "__"
var _tanda_ikon_backpack: String = "__"
var _tanda_kanan: String = "__"
var _tanda_kiri: String = "__"
var _tanda_backpack: String = "__"
var _tanda_drone: String = "__"
var _sasaran: Node = null
var _jenis: String = ""
var _cache_ikon: Dictionary = {}
var _panel_expand: Control = null
## Kekal null: tajuk dan mesej teks telah dibuang (tiada label dalam panel).
var _tajuk_expand: Label = null
var _senarai_expand: VBoxContainer = null
var _grid_expand: GridContainer = null
## Kekal null: tiada lagi mesej kosong dalam panel.
var _mesej_expand: Label = null
var _butang_unequip: Button = null
var _skrol_expand: ScrollContainer = null
var _slot_expand: String = ""
var _butang_expand: Button = null
var _saiz_petak_expand: float = SAIZ_PETAK_EXPAND
var _bantuan_alat: Control = null
var _bantuan_equip: Control = null
var _dalam_tindakan_expand: bool = false
var _tween_expand: Tween = null
var _panel_menutup: bool = false
# Sasaran set HUD pemain (true = dipapar) dan tween alpha semasa peralihan.
var _set_pemain_aktif: bool = true
var _tween_kolum: Tween = null
## Segar semula panel expand tertunda (isyarat inventori/pemain tempatan).
var _perlu_segar_expand: bool = false
## Instance id pemain tempatan terakhir untuk kesan segar semula.
var _id_pemain_expand: int = 0
## Cache kedudukan tengah menegak lajur HUD kanan supaya offset tidak ditulis
## semula setiap bingkai bila viewport dan safe area tidak berubah.
var _tengah_skrin_y: float = -1.0
var _tengah_inset_atas: float = -1.0
var _tengah_inset_bawah: float = -1.0
var _tengah_tinggi_kolum: float = -1.0

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("HudKanan")
	add_to_group("IkonInteraksi")
	_kolum = VBoxContainer.new()
	_kolum.name = "ButangSisiPemain"
	_kolum.anchor_left = 1.0
	_kolum.anchor_right = 1.0
	_kolum.anchor_top = 0.5
	_kolum.anchor_bottom = 0.5
	_kolum.offset_left = OFFSET_KIRI
	_kolum.offset_right = OFFSET_KANAN
	_kolum.offset_top = 0.0
	_kolum.offset_bottom = 0.0
	_kolum.grow_vertical = Control.GROW_DIRECTION_BOTH
	_kolum.add_theme_constant_override("separation", SELA_BUTANG)
	_kolum.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_kolum)

	_butang = Button.new()
	_butang.name = "ButangInteraksiPerabot"
	_butang.expand_icon = true
	_butang.flat = true
	_butang.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_butang.focus_mode = Control.FOCUS_NONE
	_butang.custom_minimum_size = Vector2(SAIZ_BUTANG, SAIZ_BUTANG)
	_butang.visible = false
	_butang.disabled = true
	_butang.pressed.connect(_tekan)
	_letak_gaya(_butang)
	# Slot #1 sentiasa ditempah walaupun ikon interaksi tersembunyi supaya
	# butang lain (inventori kekal #2) tidak naik/turun.
	_slot_interaksi = Control.new()
	_slot_interaksi.name = "SlotInteraksi"
	_slot_interaksi.custom_minimum_size = Vector2(SAIZ_BUTANG, SAIZ_BUTANG)
	_slot_interaksi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kolum.add_child(_slot_interaksi)
	_slot_interaksi.add_child(_butang)
	_butang.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bina_butang_slot_pemain()
	_bina_panel_expand()
	_letak_kolum_tengah()
	if is_inside_tree() and not get_viewport().size_changed.is_connected(_on_viewport_resize_expand):
		get_viewport().size_changed.connect(_on_viewport_resize_expand)
	_sambung_isyarat_inventori()

## Bina butang inventori + 5 slot peralatan di bawah ikon interaksi.
func _bina_butang_slot_pemain() -> void:
	_butang_inventori = _buat_butang_ikon("InventoryButton", IKON_EQUIPMENT, "Equipment")
	_butang_inventori.set_script(SkripInventoriHud)
	_butang_inventori.set("mod_buka", "pemain_equipment")
	_butang_equipment = _butang_inventori
	_kolum.add_child(_butang_inventori)

	_butang_tangan_kanan = _buat_butang_ikon("ButangTanganKanan", IKON_TANGAN_KANAN, "Right Hand")
	_butang_tangan_kanan.pressed.connect(_tekan_tangan.bind("right_hand"))
	_kolum.add_child(_butang_tangan_kanan)

	_butang_tangan_kiri = _buat_butang_ikon("ButangTanganKiri", IKON_TANGAN_KIRI, "Left Hand")
	_butang_tangan_kiri.pressed.connect(_tekan_tangan.bind("left_hand"))
	_kolum.add_child(_butang_tangan_kiri)

	_butang_drone = SkripDrone.new()
	_butang_drone.name = "WeaponAttachment"
	_butang_drone.custom_minimum_size = Vector2(SAIZ_BUTANG_SLOT, SAIZ_BUTANG_SLOT)
	_butang_drone.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_butang_drone.flat = true
	_butang_drone.expand_icon = true
	_butang_drone.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_butang_drone.focus_mode = Control.FOCUS_NONE
	_butang_drone.tooltip_text = "Drone"
	var senarai_drone: Array[PackedScene] = [DRONE_RINGAN, DRONE_SEDERHANA, DRONE_BERAT]
	_butang_drone.drone_scenes = senarai_drone
	_butang_drone.drone_names = DRONE_NAMES
	_butang_drone.drone_item_ids = DRONE_ITEM_IDS
	_butang_drone.spawn_icon = IKON_DRONE_LALAI
	_letak_gaya(_butang_drone)
	_kolum.add_child(_butang_drone)
	# Butang slot Drone HUD hanya membuka panel expand senarai dron. Aksi
	# aktifkan dron berlaku bila pemain tekan ikon dron dalam panel expand
	# (guna logik DroneDeployer._aktifkan yang sedia ada). Putuskan sambungan
	# toggle berasingan daripada DroneDeployer untuk butang HUD ini sahaja.
	var cb_diri := Callable(_butang_drone, "_on_self_pressed")
	if _butang_drone.pressed.is_connected(cb_diri):
		_butang_drone.pressed.disconnect(cb_diri)
	_butang_drone.pressed.connect(_tekan_drone)

	_butang_backpack = _buat_butang_ikon("ButangBackpack", IKON_BACKPACK_LALAI, "Backpack")
	_butang_backpack.pressed.connect(_tekan_backpack)
	_kolum.add_child(_butang_backpack)

	_butang_attachment = _buat_butang_ikon("ButangAttachment", IKON_ATTACHMENT_LALAI, "Attachment")
	_butang_attachment.pressed.connect(_tekan_attachment)
	_kolum.add_child(_butang_attachment)

func _buat_butang_ikon(nama: String, ikon: Texture2D, tooltip: String) -> Button:
	var butang := Button.new()
	butang.name = nama
	butang.custom_minimum_size = Vector2(SAIZ_BUTANG_SLOT, SAIZ_BUTANG_SLOT)
	butang.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	butang.icon = ikon
	butang.expand_icon = true
	butang.flat = true
	butang.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	butang.focus_mode = Control.FOCUS_NONE
	butang.tooltip_text = tooltip
	_letak_gaya(butang)
	return butang

func _letak_gaya(butang: Button) -> void:
	var gaya := StyleBoxFlat.new()
	gaya.set_border_width_all(2)
	gaya.set_corner_radius_all(10)
	gaya.set_content_margin_all(JIDAR_IKON)
	gaya.bg_color = Color(0.06, 0.16, 0.24, 0.85)
	gaya.border_color = WARNA_BIRU
	gaya.shadow_color = Color(WARNA_BIRU.r, WARNA_BIRU.g, WARNA_BIRU.b, 0.45)
	gaya.shadow_size = 7
	butang.add_theme_stylebox_override("normal", gaya)
	butang.add_theme_stylebox_override("hover", gaya)
	var ditekan := gaya.duplicate()
	ditekan.bg_color = Color(WARNA_BIRU.r * 0.2, WARNA_BIRU.g * 0.2, WARNA_BIRU.b * 0.2, 0.9)
	butang.add_theme_stylebox_override("pressed", ditekan)
	butang.add_theme_stylebox_override("disabled", gaya)
	butang.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func _process(_delta: float) -> void:
	_kemas_kini()

## Pusatkan seluruh blok HUD kanan pemain secara menegak pada sisi kanan
## skrin. Pusat dikira daripada saiz viewport sebenar; blok tidak dibenarkan
## masuk inset safe area atas (notch/status bar) atau bawah (home indicator).
func _letak_kolum_tengah() -> void:
	if _kolum == null or not is_instance_valid(_kolum):
		return
	var skrin: Vector2 = Vector2(480.0, 270.0)
	if is_inside_tree():
		skrin = get_viewport().get_visible_rect().size
	var tinggi: float = _kolum.get_combined_minimum_size().y
	if tinggi <= 0.0:
		tinggi = _kolum.size.y
	if tinggi <= 0.0:
		return
	var inset_atas: float = SafeArea.inset_atas()
	var inset_bawah: float = SafeArea.inset_bawah()
	if absf(skrin.y - _tengah_skrin_y) <= 0.01 \
			and absf(inset_atas - _tengah_inset_atas) <= 0.01 \
			and absf(inset_bawah - _tengah_inset_bawah) <= 0.01 \
			and absf(tinggi - _tengah_tinggi_kolum) <= 0.01:
		return
	_tengah_skrin_y = skrin.y
	_tengah_inset_atas = inset_atas
	_tengah_inset_bawah = inset_bawah
	_tengah_tinggi_kolum = tinggi
	var atas_selamat: float = clampf(inset_atas, 0.0, skrin.y)
	var bawah_selamat: float = maxf(atas_selamat, skrin.y - maxf(0.0, inset_bawah))
	var atas: float = skrin.y * 0.5 - tinggi * 0.5
	var atas_maks: float = bawah_selamat - tinggi
	if atas_maks < atas_selamat:
		atas = atas_selamat
	else:
		atas = clampf(atas, atas_selamat, atas_maks)
	var anchor_y: float = skrin.y * 0.5
	_kolum.offset_top = atas - anchor_y
	_kolum.offset_bottom = atas - anchor_y + tinggi

## Kemas kini ikon mengikut pemain dan perabot terdekat. Boleh dipanggil
## terus oleh ujian.
func _kemas_kini() -> void:
	if _butang == null or not is_instance_valid(_butang):
		return
	_letak_kolum_tengah()
	if _panel_expand == null or not is_instance_valid(_panel_expand):
		_bina_panel_expand()
	var pemain := pemain_tempatan(self)
	var id_pemain: int = pemain.get_instance_id() if pemain != null else 0
	if id_pemain != _id_pemain_expand:
		_id_pemain_expand = id_pemain
		if id_pemain != 0 and _panel_expand != null and _panel_expand.visible:
			_perlu_segar_expand = true
	_kemas_kini_slot(pemain)
	# Hanya set kapal yang banyak (semasa memandu) menggantikan HUD ini.
	# Dekat/jauh perabot, beg atau kapal tidak menukar set dan tidak fade.
	var kapal_aktif: bool = kapal_set_aktif(self)
	if _kolum != null and is_instance_valid(_kolum):
		_atur_set_pemain(not kapal_aktif)
	var ui_terbuka: bool = LapisanPanelUI.ui_dikunci(self) or KetukanDunia.ada_ui_terbuka(self)
	_atur_kolum_ui(ui_terbuka)
	if kapal_aktif:
		_sembunyi()
		_tutup_expand()
		return
	if ui_terbuka:
		_sembunyi()
		_tutup_expand()
		return
	if _perlu_segar_expand and not _dalam_tindakan_expand \
			and _panel_expand != null and is_instance_valid(_panel_expand) and _panel_expand.visible:
		_perlu_segar_expand = false
		_segarkan_expand()
	if pemain == null:
		_sembunyi()
		return
	var calon: Dictionary = _calon_gabungan(pemain)
	if calon.is_empty():
		_tetapkan_ikon_pemain()
		return
	var nod: Node = calon.get("nod")
	var jenis: String = str(calon.get("jenis_ikon", "perabot"))
	if jenis == "kapal":
		_tetapkan_ikon_kapal(nod, bool(calon.get("rosak", false)))
		return
	if nod != _sasaran or _jenis != jenis:
		_set_sasaran(nod, jenis)
	_butang.visible = true
	_butang.disabled = false
	_set_butang_kedua_ekuip()

## Slot atas lalai: ikon character (astronaut) bila tiada sasaran.
func _tetapkan_ikon_pemain() -> void:
	_sasaran = null
	_jenis = "pemain"
	_butang.icon = IKON_PEMAIN
	_butang.tooltip_text = "Character"
	_butang.visible = true
	_butang.disabled = false
	_set_butang_kedua_ekuip()

## Slot atas dan slot kedua bertukar ikut kapal terdekat (Board/Scrap +
## Ship Inventory).
func _tetapkan_ikon_kapal(kapal: Node, rosak: bool) -> void:
	if kapal == null or not is_instance_valid(kapal):
		_tetapkan_ikon_pemain()
		return
	# Jangan tutup panel expand hanya kerana kapal dekat: panel dimiliki butang
	# HUD kanan dan mesti kekal boleh ditekan pada setiap jarak dari kapal.
	# Panel masih ditutup bila pemain memandu kapal atau UI modal dibuka.
	_sasaran = kapal
	_jenis = "kapal_rosak" if rosak else "kapal"
	if rosak:
		var btn_scrap = kapal.get("_butang_scrap")
		var ikon_scrap: Texture2D = IKON_SCRAP
		if btn_scrap is Button and (btn_scrap as Button).icon != null:
			ikon_scrap = (btn_scrap as Button).icon
		_butang.icon = ikon_scrap
		_butang.tooltip_text = "Scrap"
		_butang.disabled = bool(kapal.get("_ui_dalam_kilang")) or bool(kapal.get("_sedang_scrap"))
	else:
		var btn_board = kapal.get("_butang_board")
		var ikon_board: Texture2D = IKON_BOARD_LALAI
		if btn_board is Button and (btn_board as Button).icon != null:
			ikon_board = (btn_board as Button).icon
		_butang.icon = ikon_board
		_butang.tooltip_text = "Board"
		_butang.disabled = bool(kapal.get("_ui_terbuka"))
	_butang.visible = true
	_set_butang_kedua_kapal(kapal)

func _set_butang_kedua_ekuip() -> void:
	if _butang_inventori == null or not is_instance_valid(_butang_inventori):
		return
	if _butang_inventori.icon != IKON_EQUIPMENT:
		_butang_inventori.icon = IKON_EQUIPMENT
	if _butang_inventori.tooltip_text != "Equipment":
		_butang_inventori.tooltip_text = "Equipment"
	_butang_inventori.set("sasaran_kapal", null)

func _set_butang_kedua_kapal(kapal: Node) -> void:
	if _butang_inventori == null or not is_instance_valid(_butang_inventori):
		return
	if _butang_inventori.icon != IKON_INVENTORI_KAPAL:
		_butang_inventori.icon = IKON_INVENTORI_KAPAL
	if _butang_inventori.tooltip_text != "Ship Inventory":
		_butang_inventori.tooltip_text = "Ship Inventory"
	_butang_inventori.set("sasaran_kapal", kapal)

## Pudar/tunjuk set HUD pemain dengan tween alpha; kedudukan tidak berubah.
func _atur_set_pemain(tunjuk: bool) -> void:
	if _kolum == null or not is_instance_valid(_kolum):
		return
	if tunjuk == _set_pemain_aktif:
		return
	_set_pemain_aktif = tunjuk
	if _tween_kolum != null and _tween_kolum.is_valid():
		_tween_kolum.kill()
	_tween_kolum = null
	if tunjuk:
		if not _kolum.visible:
			_kolum.modulate.a = 0.0
			_kolum.visible = true
		var a_asal: float = clampf(_kolum.modulate.a, 0.0, 1.0)
		if a_asal >= 0.999:
			_kolum.modulate.a = 1.0
			return
		_kolum.modulate.a = a_asal
		_tween_kolum = create_tween()
		_tween_kolum.tween_property(_kolum, "modulate:a", 1.0, TEMPOH_TUKAR_SET)
	else:
		if not _kolum.visible:
			_kolum.modulate.a = 0.0
			return
		var a_asal: float = clampf(_kolum.modulate.a, 0.0, 1.0)
		if a_asal <= 0.001:
			_kolum.modulate.a = 0.0
			_kolum.visible = false
			return
		_kolum.modulate.a = a_asal
		_tween_kolum = create_tween()
		_tween_kolum.tween_property(_kolum, "modulate:a", 0.0, TEMPOH_TUKAR_SET)
		_tween_kolum.tween_callback(_selesaikan_pudar_pemain)

func _selesaikan_pudar_pemain() -> void:
	_tween_kolum = null
	if _set_pemain_aktif:
		return
	if _kolum != null and is_instance_valid(_kolum):
		_kolum.modulate.a = 0.0
		_kolum.visible = false

## HUD kanan berada di bawah panel perabot/UI: sembunyi seluruh lajur semasa
## panel terbuka dan pulihkan bila ditutup tanpa ubah saiz/kedudukan/rupa.
func _atur_kolum_ui(ui_terbuka: bool) -> void:
	if _kolum == null or not is_instance_valid(_kolum):
		return
	if ui_terbuka:
		_kolum.visible = false
	elif _set_pemain_aktif:
		if not _kolum.visible:
			_kolum.visible = true
		if _tween_kolum == null or not _tween_kolum.is_valid():
			_kolum.modulate.a = 1.0

func _set_sasaran(nod: Node, jenis: String) -> void:
	_sasaran = nod
	_jenis = jenis
	if jenis == "beg":
		var ikon_beg: Texture2D = IKON_INVENTORI_KAPAL
		var btn_beg = nod.get("_butang") if nod != null else null
		if btn_beg is Button and (btn_beg as Button).icon != null:
			ikon_beg = (btn_beg as Button).icon
		_butang.icon = ikon_beg
		_butang.tooltip_text = "Open Bag"
		_set_butang_kedua_ekuip()
		return
	var kunci: String = jenis_ikon(nod)
	if kunci == "":
		kunci = jenis
	_butang.icon = _ikon_untuk(kunci)
	_butang.tooltip_text = str(NAMA_IKON.get(kunci, "Interact"))
	_set_butang_kedua_ekuip()

func _ikon_untuk(kunci: String) -> Texture2D:
	if _cache_ikon.has(kunci):
		return _cache_ikon[kunci]
	var sumber: Texture2D = SUMBER_IKON.get(kunci)
	var hasil: Texture2D = null
	if sumber != null:
		hasil = IkonWarna.ikon(sumber, IkonWarna.BIRU, "perabot_" + kunci)
	_cache_ikon[kunci] = hasil
	return hasil

func _sembunyi() -> void:
	if _butang != null and is_instance_valid(_butang):
		_butang.visible = false
		_butang.disabled = true
	_sasaran = null
	_jenis = ""
	_set_butang_kedua_ekuip()

## Tekan ikon: buka UI sasaran (perabot, beg, Board/Scrap kapal). Bila tiada
## sasaran (slot atas ikon Player/Character), buka UI Player Inventory mod
## Inventory seperti butang inventori asal.
func _tekan() -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	if _jenis == "pemain":
		_tekan_inventori_pemain()
		return
	if _sasaran == null or not is_instance_valid(_sasaran) or not is_inside_tree():
		return
	if KetukanDunia.ada_ui_terbuka(self, true):
		return
	var pemain := pemain_tempatan(self)
	if pemain == null:
		return
	var calon: Dictionary = _calon_gabungan(pemain)
	if calon.is_empty() or calon.get("nod") != _sasaran:
		_sembunyi()
		return
	var nod: Node = _sasaran
	if _jenis == "beg":
		if nod.has_method("_togol_panel"):
			nod.call("_togol_panel")
		return
	if _jenis == "kapal" or _jenis == "kapal_rosak":
		if _jenis == "kapal_rosak":
			if nod.has_method("_on_scrap"):
				nod.call("_on_scrap")
		elif nod.has_method("_togol_board"):
			nod.call("_togol_board")
		return
	if nod.is_in_group("SpaceFactory"):
		if nod.has_method("_buka_menu"):
			nod.call("_buka_menu")
	elif nod.has_method("_on_area_input_event"):
		if not bool(nod.get("player_dekat")):
			return
		_sembunyi()
		var sentuhan := InputEventScreenTouch.new()
		sentuhan.index = 0
		sentuhan.position = Vector2.ZERO
		sentuhan.pressed = true
		KetukanDunia.lupakan_tindakan()
		nod.call("_on_area_input_event", get_viewport(), sentuhan, 0)
		# Aksi maya daripada butang HUD bukan sentuhan skrin sebenar; jangan
		# biarkan kuncinya menahan ketukan seterusnya.
		KetukanDunia.lupakan_tindakan()
		return
	_sembunyi()

## true bila HUD kanan patut guna set kapal yang banyak: pemain sedang
## memandu kapal. Dekat/jauh kapal tidak mengaktifkan set ini.
static func kapal_set_aktif(dari: Node) -> bool:
	if dari == null or not is_instance_valid(dari) or not dari.is_inside_tree():
		return false
	for kapal in dari.get_tree().get_nodes_in_group("Spaceship"):
		if kapal == null or not is_instance_valid(kapal) or kapal.is_queued_for_deletion():
			continue
		if bool(kapal.get_meta("dari_server", false)):
			continue
		if bool(kapal.get("_dipandu")):
			return true
	return false

## Kapal tempatan terdekat dalam julat ikon (sihat 56 px, rosak 28 px).
static func _calon_kapal(pemain: Node2D) -> Dictionary:
	if pemain == null or not is_instance_valid(pemain) or not pemain.is_inside_tree():
		return {}
	if _dalam_kapal(pemain):
		return {}
	var terbaik: Dictionary = {}
	var jarak_terbaik: float = INF
	for kapal in pemain.get_tree().get_nodes_in_group("Spaceship"):
		if kapal == null or not is_instance_valid(kapal) or not (kapal is Node2D):
			continue
		if kapal.is_queued_for_deletion() or bool(kapal.get_meta("dari_server", false)):
			continue
		if bool(kapal.get("_dipandu")) or bool(kapal.get("_sedang_scrap")):
			continue
		if kapal.has_method("_pemain_dalam_kapal_lain") \
				and bool(kapal.call("_pemain_dalam_kapal_lain")):
			continue
		var rosak: bool = bool(kapal.get("_rosak"))
		var had: float = JARAK_KAPAL_DEKAT
		if rosak:
			var kunci_had = kapal.get("JARAK_SCRAP")
			had = float(kunci_had) if kunci_had != null else JARAK_KAPAL_SCRAP
		var jarak: float = (kapal as Node2D).global_position.distance_to(pemain.global_position)
		if jarak > had + 0.001:
			continue
		if jarak < jarak_terbaik:
			jarak_terbaik = jarak
			terbaik = {"nod": kapal, "jarak": jarak, "jenis": "kapal", "rosak": rosak}
	return terbaik

## Beg terdekat dalam julat ikon beg (32 px).
static func _calon_beg(pemain: Node2D) -> Dictionary:
	if pemain == null or not is_instance_valid(pemain) or not pemain.is_inside_tree():
		return {}
	var terbaik: Dictionary = {}
	var jarak_terbaik: float = INF
	for beg in pemain.get_tree().get_nodes_in_group("BegBarang"):
		if beg == null or not is_instance_valid(beg) or not (beg is Node2D):
			continue
		if beg.is_queued_for_deletion():
			continue
		var jarak: float = (beg as Node2D).global_position.distance_to(pemain.global_position)
		if jarak > JARAK_BEG + 0.001:
			continue
		if jarak < jarak_terbaik:
			jarak_terbaik = jarak
			terbaik = {"nod": beg, "jarak": jarak, "jenis": "beg"}
	return terbaik

## Calon terdekat antara kapal, beg dan perabot. Seri: kapal > beg > perabot.
static func _calon_gabungan(pemain: Node2D) -> Dictionary:
	if _dalam_kapal(pemain):
		return {}
	var kapal: Dictionary = _calon_kapal(pemain)
	var beg: Dictionary = _calon_beg(pemain)
	var perabot: Dictionary = calon_terdekat(pemain)
	var terbaik: Dictionary = {}
	if not kapal.is_empty():
		terbaik = kapal.duplicate()
		terbaik["jenis_ikon"] = "kapal"
	if not beg.is_empty():
		if terbaik.is_empty() \
				or float(beg.get("jarak", INF)) < float(terbaik.get("jarak", INF)) - 0.001:
			terbaik = beg.duplicate()
			terbaik["jenis_ikon"] = "beg"
	if not perabot.is_empty():
		if terbaik.is_empty() \
				or float(perabot.get("jarak", INF)) < float(terbaik.get("jarak", INF)) - 0.001:
			terbaik = perabot.duplicate()
			terbaik["jenis_ikon"] = "perabot"
	return terbaik

## Ikon butang slot tangan: ikon item bila equip, jika tidak PNG lalai.
func _ikon_slot_tangan(pemain: Node, slot: String, id: String, lalai: Texture2D) -> Texture2D:
	if pemain == null or not is_instance_valid(pemain) or id == "":
		return lalai
	var data: Dictionary = EquipSenjataRef.data_slot(pemain, slot)
	if str(data.get("id", "")) != id:
		data = EquipSenjataRef.data_lalai(id)
	var ikon: Texture2D = _tekstur_data(data)
	if ikon != null:
		return ikon
	var lalai_data: Texture2D = _tekstur_data(EquipSenjataRef.data_lalai(id))
	return lalai_data if lalai_data != null else lalai

## Ikon butang backpack: ikon item bila equip, jika tidak PNG lalai.
func _ikon_slot_backpack(pemain: Node, id: String, lalai: Texture2D) -> Texture2D:
	if pemain == null or not is_instance_valid(pemain) or id == "":
		return lalai
	var data: Dictionary = EquipAuroraRef.data_item("backpack")
	if str(data.get("id", "")) == id:
		var ikon: Texture2D = _tekstur_data(data)
		if ikon != null:
			return ikon
	if str(data.get("ikon_path", "")) != "":
		var tex: Texture2D = _tekstur_laluan(str(data.get("ikon_path", "")))
		if tex != null:
			return tex
	return lalai

func _tekstur_data(data: Dictionary) -> Texture2D:
	var ikon = GunUpgradeRef.ikon(data)
	if ikon is Texture2D:
		return ikon as Texture2D
	return _tekstur_laluan(str(data.get("ikon_path", "")))

func _tekstur_laluan(laluan: String) -> Texture2D:
	if laluan == "" or not ResourceLoader.exists(laluan):
		return null
	var tex = load(laluan)
	if tex is Texture2D:
		return tex as Texture2D
	return null

## Kemas kini ikon 5 butang slot ikut keadaan equip pemain semasa. Hanya
## mengubah tekstur bila id slot berubah (murah setiap bingkai).
func _data_equip_slot(pemain: Node, slot: String) -> Dictionary:
	if pemain == null or not is_instance_valid(pemain):
		return {}
	if slot == "backpack":
		return DurabilityRef.data_aurora(pemain, "backpack")
	if EquipSenjataRef.SLOTS.has(slot):
		return DurabilityRef.data_alat(pemain, slot)
	return {}

static func _tanda_data_slot(data: Dictionary) -> String:
	if data.is_empty():
		return ""
	var lamp: int = 1 if GunUpgradeRef.lamp_terpasang(data) else 0
	return "%s|%s|%d|%d|%d" % [str(data.get("id", "")), DurabilityRef.uid(data),
		DurabilityRef.nilai(data), lamp, GunUpgradeRef.level_dura(data)]

## Tandatangan ikon: tukar bila id, uid, lamp atau level upgrade berubah.
func _tanda_ikon_slot(data: Dictionary) -> String:
	if data.is_empty():
		return ""
	var lamp: int = 1 if GunUpgradeRef.lamp_terpasang(data) else 0
	return "%s|%s|%d|%d" % [str(data.get("id", "")), DurabilityRef.uid(data),
		lamp, GunUpgradeRef.level_dura(data)]

## Pasang bar durability dalam kawasan ikon 22 px di dalam butang HUD.
func _pasang_bar_hud(butang: Button, data: Dictionary) -> void:
	if butang == null or not is_instance_valid(butang):
		return
	var lama = butang.get_node_or_null("LapisanDurability")
	if lama != null:
		butang.remove_child(lama)
		lama.queue_free()
	if data.is_empty() or not DurabilityRef.ada(str(data.get("id", ""))):
		return
	var lapisan := Control.new()
	lapisan.name = "LapisanDurability"
	lapisan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lapisan.anchor_left = 0.5
	lapisan.anchor_top = 0.5
	lapisan.anchor_right = 0.5
	lapisan.anchor_bottom = 0.5
	lapisan.offset_left = -11.0
	lapisan.offset_top = -11.0
	lapisan.offset_right = 11.0
	lapisan.offset_bottom = 11.0
	lapisan.z_index = 2
	butang.add_child(lapisan)
	DurabilityRef.pasang_penanda(lapisan, data)

func _kemas_kini_slot(pemain: Node) -> void:
	if _butang_tangan_kanan == null or not is_instance_valid(_butang_tangan_kanan):
		return
	var id_kanan: String = EquipSenjataRef.item_slot(pemain, "right_hand") if pemain != null and is_instance_valid(pemain) else ""
	var id_kiri: String = EquipSenjataRef.item_slot(pemain, "left_hand") if pemain != null and is_instance_valid(pemain) else ""
	var id_backpack: String = EquipAuroraRef.item_slot(pemain, "backpack") if pemain != null and is_instance_valid(pemain) else ""
	var id_drone: String = EquipSenjataRef.item_slot(pemain, "drone") if pemain != null and is_instance_valid(pemain) else ""
	var data_kanan: Dictionary = _data_equip_slot(pemain, "right_hand")
	var data_kiri: Dictionary = _data_equip_slot(pemain, "left_hand")
	var data_backpack: Dictionary = _data_equip_slot(pemain, "backpack")
	var tanda_ikon_kanan: String = _tanda_ikon_slot(data_kanan)
	if id_kanan != _id_kanan or tanda_ikon_kanan != _tanda_ikon_kanan:
		_id_kanan = id_kanan
		_tanda_ikon_kanan = tanda_ikon_kanan
		_butang_tangan_kanan.icon = _ikon_slot_tangan(pemain, "right_hand", id_kanan, IKON_TANGAN_KANAN)
	var tanda_ikon_kiri: String = _tanda_ikon_slot(data_kiri)
	if id_kiri != _id_kiri or tanda_ikon_kiri != _tanda_ikon_kiri:
		_id_kiri = id_kiri
		_tanda_ikon_kiri = tanda_ikon_kiri
		_butang_tangan_kiri.icon = _ikon_slot_tangan(pemain, "left_hand", id_kiri, IKON_TANGAN_KIRI)
	var tanda_ikon_backpack: String = _tanda_ikon_slot(data_backpack)
	if id_backpack != _id_backpack or tanda_ikon_backpack != _tanda_ikon_backpack:
		_id_backpack = id_backpack
		_tanda_ikon_backpack = tanda_ikon_backpack
		_butang_backpack.icon = _ikon_slot_backpack(pemain, id_backpack, IKON_BACKPACK_LALAI)
	var tanda_kanan: String = _tanda_data_slot(data_kanan)
	if tanda_kanan != _tanda_kanan:
		_tanda_kanan = tanda_kanan
		_pasang_bar_hud(_butang_tangan_kanan, data_kanan)
	var tanda_kiri: String = _tanda_data_slot(data_kiri)
	if tanda_kiri != _tanda_kiri:
		_tanda_kiri = tanda_kiri
		_pasang_bar_hud(_butang_tangan_kiri, data_kiri)
	var tanda_backpack: String = _tanda_data_slot(data_backpack)
	if tanda_backpack != _tanda_backpack:
		_tanda_backpack = tanda_backpack
		_pasang_bar_hud(_butang_backpack, data_backpack)
	if _butang_drone != null and is_instance_valid(_butang_drone):
		var data_drone: Dictionary = _data_equip_slot(pemain, "drone")
		var tanda_drone: String = _tanda_data_slot(data_drone) if id_drone != "" else ""
		if tanda_drone != _tanda_drone:
			_tanda_drone = tanda_drone
			_pasang_bar_hud(_butang_drone, data_drone)

## Butang inventori pemain dalam UI Player Inventory (jika ada).
func _ui_inventori_pemain() -> Node:
	if not is_inside_tree():
		return null
	for hud in get_tree().get_nodes_in_group("PlayerInventoryHUD"):
		if is_instance_valid(hud):
			return hud
	return null

## Buka UI Player Inventory daripada slot atas (SP dan MP guna laluan sama).
func _tekan_inventori_pemain() -> void:
	if KetukanDunia.ada_ui_terbuka(self, true):
		return
	var ui := _ui_inventori_pemain()
	if ui == null:
		return
	_tutup_expand()
	if ui.has_method("buka_paparan"):
		ui.call("buka_paparan", "pemain")
	elif ui.has_method("show_inventory"):
		ui.call("show_inventory")

## Panel expand HUD kanan: grid 5 lajur tetap, menempel di kiri ikon HUD
## yang ditekan. Saiz petak tetap 38 px (sama dengan butang HUD kanan).
func _bina_panel_expand() -> void:
	# Tiada PanelContainer/StyleBox: tiada border, tiada background panel gelap,
	# tiada tajuk dan tiada label. Hanya butang petak dalam grid 5 lajur.
	_panel_expand = Control.new()
	_panel_expand.name = "PanelExpandHud"
	_panel_expand.visible = false
	_panel_expand.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel_expand.anchor_left = 1.0
	_panel_expand.anchor_right = 1.0
	_panel_expand.anchor_top = 0.0
	_panel_expand.anchor_bottom = 0.0
	_panel_expand.offset_right = OFFSET_KIRI - JARAK_PANEL_EXPAND
	_panel_expand.offset_left = _panel_expand.offset_right - _lebar_panel_expand(SAIZ_PETAK_EXPAND)
	_panel_expand.offset_top = JIDAR_ATAS
	_panel_expand.offset_bottom = JIDAR_ATAS
	add_child(_panel_expand)
	_skrol_expand = ScrollContainer.new()
	_skrol_expand.name = "SkrolExpand"
	_skrol_expand.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_skrol_expand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_expand.add_child(_skrol_expand)
	_skrol_expand.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_senarai_expand = VBoxContainer.new()
	_senarai_expand.name = "SenaraiExpand"
	_senarai_expand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_senarai_expand.add_theme_constant_override("separation", 0)
	_senarai_expand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skrol_expand.add_child(_senarai_expand)
	_grid_expand = GridContainer.new()
	_grid_expand.name = "GridExpand"
	_grid_expand.columns = KOLUM_PANEL_EXPAND
	_grid_expand.add_theme_constant_override("h_separation", SELA_PETAK_EXPAND)
	_grid_expand.add_theme_constant_override("v_separation", SELA_PETAK_EXPAND)
	_grid_expand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid_expand.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_senarai_expand.add_child(_grid_expand)
	_butang_unequip = Button.new()
	_butang_unequip.name = "ButangUnequip"
	_butang_unequip.icon = IKON_UNEQUIP_MERAH
	_butang_unequip.expand_icon = true
	_butang_unequip.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_butang_unequip.focus_mode = Control.FOCUS_NONE
	_butang_unequip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_butang_unequip.pressed.connect(_tekan_unequip)

func _tekan_tangan(slot: String) -> void:
	_togol_expand(slot, _butang_tangan_kanan if slot == "right_hand" else _butang_tangan_kiri)

func _tekan_drone() -> void:
	_togol_expand("drone", _butang_drone)

func _tekan_backpack() -> void:
	_togol_expand("backpack", _butang_backpack)

func _tekan_attachment() -> void:
	_togol_expand("attachment", _butang_attachment)

## Sambung isyarat inventori sedia ada (SP/MP guna laluan sama). Dipanggil
## semula bila panel expand dibuka supaya sambungan tidak hilang selepas relog.
func _sambung_isyarat_inventori() -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null or not inv.has_signal("inventory_dikemaskini"):
		return
	if not inv.inventory_dikemaskini.is_connected(_on_inventori_hud_berubah):
		inv.inventory_dikemaskini.connect(_on_inventori_hud_berubah)

func _bersih_slot_hantu_hud() -> void:
	var pemain: Node = pemain_tempatan(self)
	if pemain == null or not is_instance_valid(pemain):
		return
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	var mentah = inv.get("senarai_barang")
	if typeof(mentah) != TYPE_ARRAY:
		return
	DurabilityRef.pastikan_uid_senarai(mentah)
	var lain: Array = []
	if is_inside_tree():
		for nod in get_tree().get_nodes_in_group("Spaceship"):
			if nod == null or not is_instance_valid(nod):
				continue
			var s = nod.get("simpanan")
			if typeof(s) == TYPE_ARRAY:
				lain.append_array(s)
	DurabilityRef.bersih_uid_hantu(pemain, mentah, lain)

func _on_inventori_hud_berubah() -> void:
	_bersih_slot_hantu_hud()
	if _panel_expand != null and is_instance_valid(_panel_expand) and _panel_expand.visible:
		if _dalam_tindakan_expand:
			_perlu_segar_expand = true
			return
		_segarkan_expand()

func _batal_tween_expand() -> void:
	if _tween_expand != null and _tween_expand.is_valid():
		_tween_expand.kill()
	_tween_expand = null

func _togol_expand(slot: String, butang: Button) -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	if _panel_expand == null or not is_instance_valid(_panel_expand):
		_bina_panel_expand()
	if _panel_expand == null or not is_instance_valid(_panel_expand):
		return
	_sambung_isyarat_inventori()
	if _panel_expand.visible and _slot_expand == slot and not _panel_menutup:
		_tutup_expand()
		return
	_batal_tween_expand()
	_panel_menutup = false
	_panel_expand.modulate.a = 1.0
	_slot_expand = slot
	_butang_expand = butang
	_segarkan_expand()
	_panel_expand.visible = true
	# Animasi: panel slide keluar ke kiri dari arah ikon HUD.
	var l_akhir: float = _panel_expand.offset_left
	var r_akhir: float = _panel_expand.offset_right
	_panel_expand.offset_left = l_akhir + JARAK_SLIDE_EXPAND
	_panel_expand.offset_right = r_akhir + JARAK_SLIDE_EXPAND
	_tween_expand = create_tween()
	_tween_expand.set_parallel(true)
	_tween_expand.tween_property(_panel_expand, "offset_left", l_akhir, LAMA_BUKA_EXPAND) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween_expand.tween_property(_panel_expand, "offset_right", r_akhir, LAMA_BUKA_EXPAND) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _tutup_expand(animasi: bool = false) -> void:
	if _panel_expand == null or not is_instance_valid(_panel_expand):
		return
	_batal_tween_expand()
	_perlu_segar_expand = false
	if animasi and _panel_expand.visible:
		# Tekan item: panel slide balik ke kanan menuju ikon sambil menutup.
		_panel_menutup = true
		var l: float = _panel_expand.offset_left
		var r: float = _panel_expand.offset_right
		_tween_expand = create_tween()
		_tween_expand.set_parallel(true)
		_tween_expand.tween_property(_panel_expand, "offset_left", l + JARAK_SLIDE_EXPAND,
			LAMA_TUTUP_EXPAND).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_tween_expand.tween_property(_panel_expand, "offset_right", r + JARAK_SLIDE_EXPAND,
			LAMA_TUTUP_EXPAND).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_tween_expand.tween_property(_panel_expand, "modulate:a", 0.0, LAMA_TUTUP_EXPAND)
		_tween_expand.chain().tween_callback(_selesaikan_tutup_expand)
		_slot_expand = ""
		_butang_expand = null
		return
	_panel_menutup = false
	_panel_expand.visible = false
	_panel_expand.modulate.a = 1.0
	_slot_expand = ""
	_butang_expand = null

func _selesaikan_tutup_expand() -> void:
	_tween_expand = null
	_panel_menutup = false
	if _panel_expand != null and is_instance_valid(_panel_expand):
		_panel_expand.visible = false
		_panel_expand.modulate.a = 1.0

func _letak_panel_expand() -> void:
	if _panel_expand == null or not is_instance_valid(_panel_expand):
		return
	var skrin: Vector2 = Vector2(480.0, 270.0)
	if is_inside_tree():
		skrin = get_viewport().get_visible_rect().size
	var lebar: float = _lebar_panel_expand(_saiz_petak_expand)
	var tinggi: float = _tinggi_panel_expand(_saiz_petak_expand)
	var inset_atas: float = SafeArea.inset_atas()
	var atas_min: float = JIDAR_SKRIN_PANEL + inset_atas
	var atas: float = JIDAR_ATAS + inset_atas
	if _butang_expand != null and is_instance_valid(_butang_expand):
		var r_butang: Rect2 = _butang_expand.get_global_rect()
		atas = r_butang.position.y
		if atas + tinggi > skrin.y - JIDAR_SKRIN_PANEL:
			atas = r_butang.end.y - tinggi
	var atas_maks: float = maxf(atas_min, skrin.y - JIDAR_SKRIN_PANEL - tinggi)
	atas = clampf(atas, atas_min, atas_maks)
	_panel_expand.offset_top = atas
	_panel_expand.offset_bottom = atas + tinggi
	_panel_expand.offset_right = OFFSET_KIRI - JARAK_PANEL_EXPAND
	_panel_expand.offset_left = _panel_expand.offset_right - lebar

func _on_viewport_resize_expand() -> void:
	_letak_kolum_tengah()
	if _panel_expand != null and is_instance_valid(_panel_expand) and _panel_expand.visible:
		_segarkan_expand()

func _kira_saiz_petak_expand() -> float:
	# Saiz tetap tidak ikut saiz viewport (SP dan MP sama).
	return SAIZ_PETAK_EXPAND

func _kolum_berkesan_expand() -> int:
	var n: int = 0
	if _grid_expand != null and is_instance_valid(_grid_expand):
		n = _grid_expand.get_child_count()
	return clampi(n, 1, KOLUM_PANEL_EXPAND)

func _baris_berkesan_expand() -> int:
	var n: int = 1
	if _grid_expand != null and is_instance_valid(_grid_expand):
		n = maxi(1, _grid_expand.get_child_count())
	return maxi(1, ceili(float(n) / float(KOLUM_PANEL_EXPAND)))

func _lebar_grid_expand(saiz: float) -> float:
	var kolum: int = _kolum_berkesan_expand()
	return float(kolum) * saiz + float((kolum - 1) * SELA_PETAK_EXPAND)

func _lebar_panel_expand(saiz: float) -> float:
	return _lebar_grid_expand(saiz)

func _tinggi_panel_expand(saiz: float) -> float:
	var baris: int = _baris_berkesan_expand()
	return float(baris) * saiz + float((baris - 1) * SELA_PETAK_EXPAND)

func _gaya_petak_expand(keadaan: String = "normal") -> StyleBoxFlat:
	var gaya := StyleBoxFlat.new()
	gaya.bg_color = Color(0.09, 0.22, 0.32, 0.9)
	gaya.set_border_width_all(0)
	gaya.set_corner_radius_all(6)
	gaya.set_content_margin_all(JIDAR_IKON)
	match keadaan:
		"hover":
			gaya.bg_color = Color(0.14, 0.32, 0.44, 0.95)
		"pressed":
			gaya.bg_color = Color(0.16, 0.34, 0.44, 0.96)
		"disabled":
			gaya.bg_color = Color(0.10, 0.14, 0.18, 0.5)
	return gaya

func _pasang_gaya_petak_expand(butang: Button) -> void:
	butang.focus_mode = Control.FOCUS_NONE
	butang.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	butang.expand_icon = true
	butang.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for keadaan in ["normal", "hover", "pressed", "disabled", "focus"]:
		if keadaan == "focus":
			butang.add_theme_stylebox_override(keadaan, StyleBoxEmpty.new())
		else:
			butang.add_theme_stylebox_override(keadaan, _gaya_petak_expand(keadaan))

func _petak_expand(butang: Button, _teks: String, saiz: float, _nama_petak: String = "") -> Button:
	# Petak ialah butang itu sendiri: tiada label nama, tiada VBox pembungkus.
	butang.custom_minimum_size = Vector2(saiz, saiz)
	butang.size = Vector2(saiz, saiz)
	butang.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	butang.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return butang

func _tajuk_slot(slot: String) -> String:
	match slot:
		"right_hand": return "Right Hand"
		"left_hand": return "Left Hand"
		"drone": return "Drone"
		"backpack": return "Backpack"
		"attachment": return "Attachment"
	return slot.capitalize()

func _id_equipped(slot: String) -> String:
	var pemain := pemain_tempatan(self)
	if pemain == null:
		return ""
	if slot == "backpack":
		return EquipAuroraRef.item_slot(pemain, "backpack")
	if EquipSenjataRef.SLOTS.has(slot):
		return EquipSenjataRef.item_slot(pemain, slot)
	return ""

static func _id_untuk_slot(slot: String, id_item: String) -> bool:
	if id_item == "":
		return false
	if slot == "left_hand" or slot == "right_hand":
		return EquipSenjataRef.adalah_alat_tangan(id_item)
	if slot == "drone":
		return EquipSenjataRef.adalah_drone(id_item)
	if slot == "backpack":
		return EquipAuroraRef.slot_untuk_id(id_item) == "backpack"
	if slot == "attachment":
		return EquipSenjataRef.slot_sah_untuk_id(id_item, "attachment")
	return false

func _senarai_item_untuk_slot(slot: String) -> Array:
	var hasil: Array = []
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return hasil
	var mentah = inv.get("senarai_barang")
	if typeof(mentah) != TYPE_ARRAY:
		return hasil
	_bersih_slot_hantu_hud()
	DurabilityRef.pastikan_uid_senarai(mentah)
	# Salinan dalam slot diutamakan: tunjuk salinan tepat (uid) yang dipakai
	# untuk jenis itu sahaja; salinan lain jenis sama tidak disenaraikan.
	var pemain := pemain_tempatan(self)
	var data_eq: Dictionary = _data_equip_slot(pemain, slot)
	var id_eq: String = str(data_eq.get("id", "")) if not data_eq.is_empty() else ""
	if id_eq != "" and not _id_untuk_slot(slot, id_eq):
		id_eq = ""
		data_eq = {}
	if not data_eq.is_empty() and int(data_eq.get("kuantiti", 0)) <= 0:
		data_eq["kuantiti"] = 1
	# Satu ikon per jenis: salinan boleh pakai (durability > 0) paling tinggi
	# bagi jenis yang tidak sedang dipakai dalam slot ini.
	var terbaik: Dictionary = {}
	var urutan: Array = []
	var id_eq_dimuat: bool = false
	for barang in (mentah as Array):
		if typeof(barang) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = barang
		var id_item: String = str(d.get("id", ""))
		if int(d.get("kuantiti", 0)) <= 0:
			continue
		if not _id_untuk_slot(slot, id_item):
			continue
		if id_item == id_eq:
			if not id_eq_dimuat:
				terbaik[id_item] = data_eq.duplicate(true)
				urutan.append(id_item)
				id_eq_dimuat = true
			continue
		if DurabilityRef.ada(id_item) and DurabilityRef.nilai(d) <= 0:
			continue
		if not terbaik.has(id_item):
			terbaik[id_item] = d
			urutan.append(id_item)
		elif DurabilityRef.nilai(d) > DurabilityRef.nilai(terbaik[id_item]):
			terbaik[id_item] = d
	if id_eq != "" and not id_eq_dimuat:
		terbaik[id_eq] = data_eq.duplicate(true)
		urutan.append(id_eq)
	for id_item in urutan:
		hasil.append((terbaik[id_item] as Dictionary).duplicate(true))
	return hasil

func _segarkan_expand() -> void:
	if _panel_expand == null or not is_instance_valid(_panel_expand) or _slot_expand == "" \
			or _grid_expand == null or not is_instance_valid(_grid_expand):
		return
	_saiz_petak_expand = _kira_saiz_petak_expand()
	_bersih_slot_hantu_hud()
	var ada_equip: bool = _id_equipped(_slot_expand) != ""
	var senarai: Array = _senarai_item_untuk_slot(_slot_expand)
	if _butang_unequip.get_parent() != null:
		_butang_unequip.get_parent().remove_child(_butang_unequip)
	for anak in _grid_expand.get_children():
		_grid_expand.remove_child(anak)
		anak.queue_free()
	var saiz: float = _saiz_petak_expand
	_butang_unequip.visible = true
	_butang_unequip.disabled = not ada_equip
	# Bila tiada item dan tiada equip: Unequip pudar/kelabu (blur/disabled).
	_butang_unequip.modulate = Color(0.62, 0.68, 0.74, 0.5) if _butang_unequip.disabled else Color.WHITE
	_pasang_gaya_petak_expand(_butang_unequip)
	_grid_expand.add_child(_petak_expand(_butang_unequip, "", saiz, "PetakUnequip"))
	for data in senarai:
		_grid_expand.add_child(_butang_item_expand(data, saiz))
	var lebar_grid: float = _lebar_grid_expand(saiz)
	var tinggi_grid: float = _tinggi_panel_expand(saiz)
	_grid_expand.custom_minimum_size = Vector2(lebar_grid, tinggi_grid)
	var tinggi_skrin: float = 270.0
	if is_inside_tree():
		tinggi_skrin = get_viewport().get_visible_rect().size.y
	var tinggi_maks: float = maxf(40.0, tinggi_skrin - 2.0 * JIDAR_SKRIN_PANEL - 48.0)
	_skrol_expand.custom_minimum_size = Vector2(lebar_grid, clampf(tinggi_grid, 20.0, tinggi_maks))
	_panel_expand.custom_minimum_size = Vector2(lebar_grid, tinggi_grid)
	_letak_panel_expand()

func _butang_item_expand(data: Dictionary, saiz: float) -> Button:
	var id_item: String = str(data.get("id", ""))
	var nama: String = EquipSenjataRef.nama_kanonik(id_item, str(data.get("nama", id_item)))
	var butang := Button.new()
	butang.name = "Item_%s" % id_item
	butang.icon = _ikon_item_data(id_item, data)
	butang.tooltip_text = nama
	_pasang_gaya_petak_expand(butang)
	butang.pressed.connect(_pilih_item_expand.bind(_slot_expand, data))
	if DurabilityRef.ada(id_item):
		if DurabilityRef.nilai(data) <= 0:
			_pasang_overlay_rosak(butang, saiz)
		_pasang_bar_expand(butang, data, saiz)
	return _petak_expand(butang, nama, saiz, "PetakItem_%s" % id_item)

## Bar durability dalam kawasan ikon 22 px butang panel expand.
func _pasang_bar_expand(butang: Button, data: Dictionary, saiz: float) -> void:
	var lapisan := Control.new()
	lapisan.name = "LapisanDurability"
	lapisan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var saiz_ikon: float = maxf(1.0, saiz - 2.0 * JIDAR_IKON)
	var separuh: float = saiz_ikon * 0.5
	lapisan.anchor_left = 0.5
	lapisan.anchor_top = 0.5
	lapisan.anchor_right = 0.5
	lapisan.anchor_bottom = 0.5
	lapisan.offset_left = -separuh
	lapisan.offset_top = -separuh
	lapisan.offset_right = separuh
	lapisan.offset_bottom = separuh
	lapisan.z_index = 2
	butang.add_child(lapisan)
	DurabilityRef.pasang_penanda(lapisan, data)

## Overlay retak merah di atas ikon 22 px untuk item durability 0. Saiz petak
## 38 px kekal; overlay tidak menerima input supaya butang petak tetap boleh ditekan.
func _pasang_overlay_rosak(butang: Button, saiz: float) -> void:
	if DurabilityRef.OVERLAY_TEX == null:
		return
	var lapisan := TextureRect.new()
	lapisan.name = "OverlayRosak"
	lapisan.texture = DurabilityRef.OVERLAY_TEX
	lapisan.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lapisan.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lapisan.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	lapisan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var saiz_ikon: float = maxf(1.0, saiz - 2.0 * JIDAR_IKON)
	var separuh: float = saiz_ikon * 0.5
	lapisan.anchor_left = 0.5
	lapisan.anchor_top = 0.5
	lapisan.anchor_right = 0.5
	lapisan.anchor_bottom = 0.5
	lapisan.offset_left = -separuh
	lapisan.offset_top = -separuh
	lapisan.offset_right = separuh
	lapisan.offset_bottom = separuh
	lapisan.z_index = 2
	butang.add_child(lapisan)

func _ikon_item_data(id_item: String, data: Dictionary) -> Texture2D:
	var ikon_gun = GunUpgradeRef.ikon(data)
	if ikon_gun is Texture2D:
		return ikon_gun as Texture2D
	var ikon = data.get("ikon", null)
	if ikon is Texture2D:
		return ikon as Texture2D
	var tex: Texture2D = _tekstur_laluan(str(data.get("ikon_path", "")))
	if tex != null:
		return tex
	var lalai: Dictionary = EquipSenjataRef.data_lalai(id_item)
	if lalai.get("ikon") is Texture2D:
		return lalai["ikon"] as Texture2D
	if EquipAuroraRef.slot_untuk_id(id_item) == "backpack":
		var data_beg: Dictionary = EquipAuroraRef.data_item("backpack")
		if data_beg.get("ikon") is Texture2D:
			return data_beg["ikon"] as Texture2D
	return null

## Panel ShipInventoryPanel tersembunyi khusus untuk guna laluan equip/unequip
## sedia ada (SP dan MP) tanpa membuka panel inventori penuh.
func _panel_bantuan(mod: String) -> Control:
	if mod == "pemain_tools_weapon":
		if _bantuan_alat == null or not is_instance_valid(_bantuan_alat):
			_bantuan_alat = ShipInventoryPanelRef.new()
			_bantuan_alat.name = "PanelBantuanAlatHud"
			_bantuan_alat.visible = false
			add_child(_bantuan_alat)
			_bantuan_alat.call("sediakan", null, mod)
			_bantuan_alat.visible = false
		return _bantuan_alat
	if _bantuan_equip == null or not is_instance_valid(_bantuan_equip):
		_bantuan_equip = ShipInventoryPanelRef.new()
		_bantuan_equip.name = "PanelBantuanEquipHud"
		_bantuan_equip.visible = false
		add_child(_bantuan_equip)
		_bantuan_equip.call("sediakan", null, mod)
		_bantuan_equip.visible = false
	return _bantuan_equip

func _pilih_item_expand(slot: String, data: Dictionary) -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	if slot == "" or data.is_empty():
		return
	# Jangan tukar jika salinan dalam slot ialah salinan yang sama atau lebih
	# tinggi durability daripada salinan yang ditekan. Untuk slot Drone, tekan
	# ikon dron yang sudah equipped tetap menghidupkan dron dalam satu tekan.
	var pemain: Node = pemain_tempatan(self)
	if pemain != null and is_instance_valid(pemain):
		var eq: Dictionary = _data_equip_slot(pemain, slot)
		if not eq.is_empty() and str(eq.get("id", "")) == str(data.get("id", "")):
			var u_eq: String = DurabilityRef.uid(eq)
			var u_sel: String = DurabilityRef.uid(data)
			# Salinan yang sama (uid sama) tidak ditukar. Salinan id sama tetapi
			# uid berbeza ialah Gun/alat lain dan mesti boleh dipilih walaupun
			# durability lebih rendah.
			var salinan_sama: bool = (u_eq != "" and u_eq == u_sel) \
				or (u_eq == "" and u_sel == "" and is_same(eq, data))
			if str(data.get("id", "")) != GunUpgradeRef.ID_GUN:
				salinan_sama = salinan_sama \
					or DurabilityRef.nilai(eq) >= DurabilityRef.nilai(data)
			if salinan_sama:
				if slot == "drone":
					_dalam_tindakan_expand = true
					_aktifkan_drone_expand(str(data.get("id", "")))
					_dalam_tindakan_expand = false
				_tutup_expand(true)
				if slot == "drone":
					_kemas_kini_ikon_selepas_aksi()
				return
	_dalam_tindakan_expand = true
	if slot == "backpack":
		var eq: Control = _panel_bantuan("pemain_equipment")
		eq.call("_pasang_aurora", data)
	else:
		var tw: Control = _panel_bantuan("pemain_tools_weapon")
		tw.call("_muat_pilihan_weapon")
		tw.call("_pasang_tool_weapon", data, slot)
		if slot == "drone":
			_aktifkan_drone_expand(str(data.get("id", "")))
	_dalam_tindakan_expand = false
	_tutup_expand(true)
	_kemas_kini_ikon_selepas_aksi()

## Hidupkan dron yang baru dipilih/dipasang dalam slot Drone melalui logik
## DroneDeployer sedia ada (SP dan MP guna laluan yang sama). Jika dron jenis
## sama sudah aktif, biarkan hidup (tidak togol mati).
func _aktifkan_drone_expand(id_item: String) -> void:
	if id_item == "" or _butang_drone == null or not is_instance_valid(_butang_drone):
		return
	if not _butang_drone.has_method("_aktifkan") or not _butang_drone.has_method("_indeks_drone_id"):
		return
	var pemain: Node = pemain_tempatan(self)
	if pemain == null or not is_instance_valid(pemain):
		return
	if EquipSenjataRef.item_slot(pemain, "drone") != id_item:
		return
	var i: int = int(_butang_drone.call("_indeks_drone_id", id_item))
	if i < 0:
		return
	if int(_butang_drone.get("active_index")) == i:
		return
	_butang_drone.call("_aktifkan", i)

func _tekan_unequip() -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	var slot: String = _slot_expand
	if slot == "":
		return
	if _id_equipped(slot) == "":
		return
	_dalam_tindakan_expand = true
	if slot == "backpack":
		var eq: Control = _panel_bantuan("pemain_equipment")
		var data_aurora = eq.call("_data_slot_ganti", "backpack")
		if typeof(data_aurora) != TYPE_DICTIONARY or (data_aurora as Dictionary).is_empty():
			data_aurora = {"id": _id_equipped(slot)}
		eq.call("_tanggal_aurora", data_aurora)
	else:
		var tw: Control = _panel_bantuan("pemain_tools_weapon")
		tw.call("_muat_pilihan_weapon")
		var data_alat = tw.call("_data_slot_ganti", slot)
		tw.call("_tanggal_tool_weapon", data_alat, slot)
	_dalam_tindakan_expand = false
	_tutup_expand(true)
	_kemas_kini_ikon_selepas_aksi()

func _kemas_kini_ikon_selepas_aksi() -> void:
	_kemas_kini_slot(pemain_tempatan(self))
	if _butang_drone != null and is_instance_valid(_butang_drone) \
			and _butang_drone.has_method("_kemas_kini_alat"):
		_butang_drone.call("_kemas_kini_alat")

# ==========================================================
# LOGIK KONGSI: pemain tempatan, calon perabot, jarak
# ==========================================================
## Pemain tempatan (meta `local`). Dalam SP, pemain tunggal fallback.
static func pemain_tempatan(dari: Node) -> Node2D:
	if dari == null or not is_instance_valid(dari) or not dari.is_inside_tree():
		return null
	var pertama: Node2D = null
	for p in dari.get_tree().get_nodes_in_group("Player"):
		if p == null or not is_instance_valid(p) or not (p is Node2D):
			continue
		if p.is_queued_for_deletion():
			continue
		if bool(p.get_meta("dari_server", false)):
			continue
		if bool(p.get_meta("local", false)):
			return p as Node2D
		if pertama == null and not NetworkManager.aktif:
			pertama = p as Node2D
	return pertama

static func _dalam_kapal(pemain: Node2D) -> bool:
	return pemain.is_in_group("DalamKapal") or bool(pemain.get_meta("dalam_kapal", false))

## Perabot paling dekat yang ikonnya boleh dipaparkan: dalam jarak interaksi
## sedia ada (`player_dekat`), menunya belum terbuka, dan pemain berjalan kaki.
## Hasil diimbas sekali untuk satu pemain dalam satu bingkai: IkonInteraksi,
## beg dan kapal berkongsi imbasan yang sama supaya tiada pengimbasan berulang.
static var _calon_bingkai: int = -1
static var _calon_pemain: int = 0
static var _calon_posisi: Vector2 = Vector2.INF
static var _calon_hasil: Dictionary = {}
static var kira_imbas_calon: int = 0

static func calon_terdekat(pemain: Node2D) -> Dictionary:
	if pemain == null or not is_instance_valid(pemain) or not pemain.is_inside_tree():
		return {}
	if _dalam_kapal(pemain):
		return {}
	var bingkai: int = Engine.get_process_frames()
	var id_pemain: int = pemain.get_instance_id()
	var posisi: Vector2 = pemain.global_position
	if bingkai == _calon_bingkai and id_pemain == _calon_pemain and posisi == _calon_posisi:
		return _calon_hasil
	kira_imbas_calon += 1
	var terbaik: Dictionary = {}
	var jarak_terbaik: float = INF
	var dilihat: Dictionary = {}
	var pokok := pemain.get_tree()
	for kumpulan in KUMPULAN_INTERAKSI:
		for nod in pokok.get_nodes_in_group(kumpulan):
			if nod == null or not is_instance_valid(nod):
				continue
			var id: int = nod.get_instance_id()
			if dilihat.has(id):
				continue
			dilihat[id] = true
			if not _boleh_ikon(nod):
				continue
			var jarak: float = _jarak_ke(nod, pemain)
			if jarak < jarak_terbaik:
				jarak_terbaik = jarak
				var jenis: String = "konsol" if nod.is_in_group("SpaceFactory") else "menu"
				terbaik = {"nod": nod, "jarak": jarak, "jenis": jenis}
	_calon_bingkai = bingkai
	_calon_pemain = id_pemain
	_calon_posisi = posisi
	_calon_hasil = terbaik
	return terbaik

static func _boleh_ikon(nod: Node) -> bool:
	if not nod.is_inside_tree() or nod.is_queued_for_deletion():
		return false
	if bool(nod.get_meta("dari_server", false)):
		return false
	if nod.is_in_group("RancanganPerabotDiletak"):
		return false
	if nod.is_in_group("SpaceFactory"):
		if not nod.has_method("_buka_menu") or nod.get("menyala") != true:
			return false
		var menu_k = nod.get("_menu")
		return menu_k is CanvasItem and not (menu_k as CanvasItem).visible
	if not nod.has_method("_on_area_input_event"):
		return false
	if nod.get("player_dekat") != true:
		return false
	var menu = nod.get("menu_ui")
	return menu is CanvasItem and not (menu as CanvasItem).visible

static func _jarak_ke(nod: Node, pemain: Node2D) -> float:
	if nod.is_in_group("SpaceFactory") and nod.has_method("_jarak_pemain"):
		return float(nod.call("_jarak_pemain"))
	if nod is Node2D:
		return (nod as Node2D).global_position.distance_to(pemain.global_position)
	return INF

## Benar bila ada perabot yang ikonnya boleh muncul dan lebih dekat daripada
## jarak ini. Dipakai kapal/beg supaya hanya satu ikon interaksi dipaparkan.
static func perabot_lebih_dekat(pemain: Node2D, jarak: float) -> bool:
	var calon: Dictionary = calon_terdekat(pemain)
	if calon.is_empty():
		return false
	return float(calon.get("jarak", INF)) < jarak - 0.001

## Benar bila ikon kapal atau beg berada dalam julat dan tidak lebih jauh
## daripada jarak perabot (seri dimenangkan oleh kapal/beg).
static func ikon_lain_lebih_dekat(pemain: Node2D, jarak: float) -> bool:
	if pemain == null or not is_instance_valid(pemain) or not pemain.is_inside_tree():
		return false
	var pokok := pemain.get_tree()
	for kapal in pokok.get_nodes_in_group("Spaceship"):
		if kapal == null or not is_instance_valid(kapal) or not (kapal is Node2D):
			continue
		if kapal.is_queued_for_deletion() or bool(kapal.get_meta("dari_server", false)):
			continue
		if bool(kapal.get("_dipandu")):
			continue
		var had: float = JARAK_KAPAL_SCRAP if bool(kapal.get("_rosak")) else JARAK_KAPAL_DEKAT
		var d: float = (kapal as Node2D).global_position.distance_to(pemain.global_position)
		if d <= had + 0.001 and d <= jarak + 0.001:
			return true
	for beg in pokok.get_nodes_in_group("BegBarang"):
		if beg == null or not is_instance_valid(beg) or not (beg is Node2D):
			continue
		if beg.is_queued_for_deletion():
			continue
		var d2: float = (beg as Node2D).global_position.distance_to(pemain.global_position)
		if d2 <= JARAK_BEG + 0.001 and d2 <= jarak + 0.001:
			return true
	return false

## Kunci jenis ikon (smelter/kitchen/fabricator/storage/...).
static func jenis_ikon(nod: Node) -> String:
	if nod == null or not is_instance_valid(nod):
		return ""
	if nod.is_in_group("SpaceFactory"):
		return "factory"
	if nod.is_in_group("Storage"):
		return "storage"
	if nod.is_in_group("StesenCas"):
		return "charging"
	if nod.is_in_group("PowerInverter"):
		return "inverter"
	if nod.is_in_group("SolarModule"):
		return "solar"
	if nod.is_in_group("ResearchTable"):
		return "research"
	if nod.is_in_group("Turret"):
		return "turret"
	if nod.is_in_group("Smelter") or nod.is_in_group("Kitchen"):
		var ns: String = str(nod.get("nama_stesen")).to_lower()
		if ns.contains("fabricator"):
			return "fabricator"
		if ns.contains("kitchen"):
			return "kitchen"
		return "smelter"
	return ""
