class_name IkonInteraksi
extends CanvasLayer

## HUD kanan pemain: ikon interaksi (perabot/beg) di atas, ikon inventori
## pemain, kemudian 5 butang slot peralatan (tangan kanan, tangan kiri,
## drone, backpack, attachment).
##
## Ikon interaksi muncul di kedudukan yang SAMA dengan ikon Board kapal
## (76 px dari atas + inset safe area, 46 x 46 px, 12..58 px dari tepi kanan).
## Ikon mengikut perabot paling dekat yang sedang dalam jarak interaksi
## (`player_dekat`), dan tekan ikon membuka UI yang sama seperti tap perabot
## di dunia. Bila pemain jauh atau UI lain terbuka, ikon hilang.
##
## Bila pemain dekat atau memandu kapal (termasuk kapal rosak), seluruh set
## normal disembunyikan dan diganti dengan set kapal (ButangSisi). Bila jauh,
## set normal kembali.
##
## SP dan MP guna logik yang sama: pemain tempatan (meta `local`) menentukan
## jarak. Kapal dan beg berkongsi perbandingan jarak yang sama supaya hanya
## satu ikon interaksi kelihatan pada satu masa.

const IkonWarna := preload("res://scene/ui/IkonWarna.gd")
const SafeArea := preload("res://scene/ui/SafeArea.gd")
const SkripInventoriHud := preload("res://scene/level_3/level_3_inventory.gd")
const SkripDrone := preload("res://scene/WeaponAttachment/Drone/DroneDeployer.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")

## PNG butang HUD kanan pemain (semua 256 x 256, glow biru, latar telus).
const IKON_INVENTORI: Texture2D = preload("res://scene/Inventory/Image_442.png")
const IKON_TANGAN_KANAN: Texture2D = preload("res://scene/ui/ikon/butang_tangan_kanan.png")
const IKON_TANGAN_KIRI: Texture2D = preload("res://scene/ui/ikon/butang_tangan_kiri.png")
const IKON_DRONE_LALAI: Texture2D = preload("res://scene/ui/ikon/butang_drone.png")
const IKON_BACKPACK_LALAI: Texture2D = preload("res://scene/ui/ikon/butang_backpack.png")
const IKON_ATTACHMENT_LALAI: Texture2D = preload("res://scene/ui/ikon/butang_attachment.png")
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

## Saiz dan kedudukan butang: sama dengan ikon Board kapal.
const SAIZ_BUTANG: float = 46.0
const JIDAR_ATAS: float = 76.0
const JIDAR_IKON: float = 8.0
const OFFSET_KIRI: float = -58.0
const OFFSET_KANAN: float = -12.0
const SELA_BUTANG: int = 4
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
var _kolum: VBoxContainer = null
var _butang_inventori: Button = null
var _butang_tangan_kanan: Button = null
var _butang_tangan_kiri: Button = null
var _butang_drone: Button = null
var _butang_backpack: Button = null
var _butang_attachment: Button = null
var _id_kanan: String = "__"
var _id_kiri: String = "__"
var _id_backpack: String = "__"
var _sasaran: Node = null
var _jenis: String = ""
var _cache_ikon: Dictionary = {}

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("HudKanan")
	_kolum = VBoxContainer.new()
	_kolum.name = "ButangSisiPemain"
	_kolum.anchor_left = 1.0
	_kolum.anchor_right = 1.0
	_kolum.anchor_top = 0.0
	_kolum.anchor_bottom = 0.0
	var inset: float = SafeArea.inset_atas()
	_kolum.offset_left = OFFSET_KIRI
	_kolum.offset_right = OFFSET_KANAN
	_kolum.offset_top = JIDAR_ATAS + inset
	_kolum.offset_bottom = JIDAR_ATAS + inset
	_kolum.grow_vertical = Control.GROW_DIRECTION_END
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
	_kolum.add_child(_butang)
	_bina_butang_slot_pemain()

## Bina butang inventori + 5 slot peralatan di bawah ikon interaksi.
func _bina_butang_slot_pemain() -> void:
	_butang_inventori = _buat_butang_ikon("InventoryButton", IKON_INVENTORI, "Inventory")
	_butang_inventori.set_script(SkripInventoriHud)
	_kolum.add_child(_butang_inventori)

	_butang_tangan_kanan = _buat_butang_ikon("ButangTanganKanan", IKON_TANGAN_KANAN, "Right Hand")
	_butang_tangan_kanan.pressed.connect(_tekan_tangan.bind("right_hand"))
	_kolum.add_child(_butang_tangan_kanan)

	_butang_tangan_kiri = _buat_butang_ikon("ButangTanganKiri", IKON_TANGAN_KIRI, "Left Hand")
	_butang_tangan_kiri.pressed.connect(_tekan_tangan.bind("left_hand"))
	_kolum.add_child(_butang_tangan_kiri)

	_butang_drone = SkripDrone.new()
	_butang_drone.name = "WeaponAttachment"
	_butang_drone.custom_minimum_size = Vector2(SAIZ_BUTANG, SAIZ_BUTANG)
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
	_kolum.add_child(_butang_drone)

	_butang_backpack = _buat_butang_ikon("ButangBackpack", IKON_BACKPACK_LALAI, "Backpack")
	_butang_backpack.pressed.connect(_tekan_backpack)
	_kolum.add_child(_butang_backpack)

	# Attachment: disediakan untuk kegunaan akan datang (belum ada logik).
	_butang_attachment = _buat_butang_ikon("ButangAttachment", IKON_ATTACHMENT_LALAI, "Attachment")
	_kolum.add_child(_butang_attachment)

func _buat_butang_ikon(nama: String, ikon: Texture2D, tooltip: String) -> Button:
	var butang := Button.new()
	butang.name = nama
	butang.custom_minimum_size = Vector2(SAIZ_BUTANG, SAIZ_BUTANG)
	butang.icon = ikon
	butang.expand_icon = true
	butang.flat = true
	butang.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	butang.focus_mode = Control.FOCUS_NONE
	butang.tooltip_text = tooltip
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
	butang.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func _process(_delta: float) -> void:
	_kemas_kini()

## Kemas kini ikon mengikut pemain dan perabot terdekat. Boleh dipanggil
## terus oleh ujian.
func _kemas_kini() -> void:
	if _butang == null or not is_instance_valid(_butang):
		return
	var pemain := pemain_tempatan(self)
	_kemas_kini_slot(pemain)
	# Set kapal (termasuk kapal rosak) menggantikan seluruh set HUD kanan.
	var kapal_aktif: bool = kapal_set_aktif(self)
	if _kolum != null and is_instance_valid(_kolum):
		_kolum.visible = not kapal_aktif
	if kapal_aktif:
		_sembunyi()
		return
	if LapisanPanelUI.ui_dikunci(self) or KetukanDunia.ada_ui_terbuka(self):
		_sembunyi()
		return
	if pemain == null:
		_sembunyi()
		return
	var calon: Dictionary = calon_terdekat(pemain)
	if calon.is_empty():
		_sembunyi()
		return
	var jarak: float = float(calon.get("jarak", INF))
	if ikon_lain_lebih_dekat(pemain, jarak):
		_sembunyi()
		return
	var nod: Node = calon.get("nod")
	if nod != _sasaran:
		_set_sasaran(nod, str(calon.get("jenis", "")))
	_butang.visible = true
	_butang.disabled = false

func _set_sasaran(nod: Node, jenis: String) -> void:
	_sasaran = nod
	_jenis = jenis
	var kunci: String = jenis_ikon(nod)
	if kunci == "":
		kunci = jenis
	_butang.icon = _ikon_untuk(kunci)
	_butang.tooltip_text = str(NAMA_IKON.get(kunci, "Interact"))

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

## Tekan ikon: buka UI perabot yang sama seperti tap terus di dunia.
func _tekan() -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	if _sasaran == null or not is_instance_valid(_sasaran) or not is_inside_tree():
		return
	if KetukanDunia.ada_ui_terbuka(self, true):
		return
	var pemain := pemain_tempatan(self)
	if pemain == null:
		return
	var calon: Dictionary = calon_terdekat(pemain)
	if calon.is_empty() or calon.get("nod") != _sasaran:
		_sembunyi()
		return
	if ikon_lain_lebih_dekat(pemain, float(calon.get("jarak", INF))):
		_sembunyi()
		return
	var nod: Node = _sasaran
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
		return
	_sembunyi()

## true bila HUD kanan patut guna set kapal: pemain sedang memandu kapal
## atau ada kapal tempatan terdekat (sihat atau rosak) yang menang di slot
## interaksi. Kapal jauh / pemain dalam kapal lain -> false.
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
		if bool(kapal.get("_ui_terdekat")):
			return true
	return false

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
	var ikon = data.get("ikon", null)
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
func _kemas_kini_slot(pemain: Node) -> void:
	if _butang_tangan_kanan == null or not is_instance_valid(_butang_tangan_kanan):
		return
	var id_kanan: String = ""
	var id_kiri: String = ""
	var id_backpack: String = ""
	if pemain != null and is_instance_valid(pemain):
		id_kanan = EquipSenjataRef.item_slot(pemain, "right_hand")
		id_kiri = EquipSenjataRef.item_slot(pemain, "left_hand")
		id_backpack = EquipAuroraRef.item_slot(pemain, "backpack")
	if id_kanan != _id_kanan:
		_id_kanan = id_kanan
		_butang_tangan_kanan.icon = _ikon_slot_tangan(pemain, "right_hand", id_kanan, IKON_TANGAN_KANAN)
	if id_kiri != _id_kiri:
		_id_kiri = id_kiri
		_butang_tangan_kiri.icon = _ikon_slot_tangan(pemain, "left_hand", id_kiri, IKON_TANGAN_KIRI)
	if id_backpack != _id_backpack:
		_id_backpack = id_backpack
		_butang_backpack.icon = _ikon_slot_backpack(pemain, id_backpack, IKON_BACKPACK_LALAI)

## Butang inventori pemain dalam UI Player Inventory (jika ada).
func _ui_inventori_pemain() -> Node:
	if not is_inside_tree():
		return null
	for hud in get_tree().get_nodes_in_group("PlayerInventoryHUD"):
		if is_instance_valid(hud):
			return hud
	return null

## Tekan butang tangan kanan/kiri: buka paparan Tools / Weapon. Tekan lagi
## pada paparan yang sama -> tutup.
func _tekan_tangan(_slot: String) -> void:
	_togol_paparan_pemain("pemain_tools_weapon")

## Tekan butang backpack: buka paparan Equipment. Tekan lagi -> tutup.
func _tekan_backpack() -> void:
	_togol_paparan_pemain("pemain_equipment")

func _togol_paparan_pemain(mod: String) -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	var ui := _ui_inventori_pemain()
	if ui == null:
		return
	if bool(ui.get("visible")) and str(ui.get("_mod")) == mod:
		ui.set("visible", false)
		if ui.has_method("_kosongkan_info"):
			ui.call("_kosongkan_info")
		return
	if ui.has_method("buka_paparan"):
		ui.call("buka_paparan", mod)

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
static func calon_terdekat(pemain: Node2D) -> Dictionary:
	if pemain == null or not is_instance_valid(pemain) or not pemain.is_inside_tree():
		return {}
	if _dalam_kapal(pemain):
		return {}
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
