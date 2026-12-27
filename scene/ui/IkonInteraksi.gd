class_name IkonInteraksi
extends CanvasLayer

## Ikon interaksi perabot di sebelah kanan skrin.
##
## Satu ikon biru muncul di kedudukan yang SAMA dengan ikon Board kapal
## (76 px dari atas + inset safe area, 46 x 46 px, 12..58 px dari tepi kanan).
## Ikon mengikut perabot paling dekat yang sedang dalam jarak interaksi
## (`player_dekat`), dan tekan ikon membuka UI yang sama seperti tap perabot
## di dunia. Bila pemain jauh atau UI lain terbuka, ikon hilang.
##
## SP dan MP guna logik yang sama: pemain tempatan (meta `local`) menentukan
## jarak. Kapal dan beg berkongsi perbandingan jarak yang sama supaya hanya
## satu ikon interaksi kelihatan pada satu masa.

const IkonWarna := preload("res://scene/ui/IkonWarna.gd")
const SafeArea := preload("res://scene/ui/SafeArea.gd")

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
var _sasaran: Node = null
var _jenis: String = ""
var _cache_ikon: Dictionary = {}

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_butang = Button.new()
	_butang.name = "ButangInteraksiPerabot"
	_butang.anchor_left = 1.0
	_butang.anchor_right = 1.0
	_butang.anchor_top = 0.0
	_butang.anchor_bottom = 0.0
	var inset: float = SafeArea.inset_atas()
	_butang.offset_left = OFFSET_KIRI
	_butang.offset_right = OFFSET_KANAN
	_butang.offset_top = JIDAR_ATAS + inset
	_butang.offset_bottom = JIDAR_ATAS + SAIZ_BUTANG + inset
	_butang.expand_icon = true
	_butang.flat = true
	_butang.focus_mode = Control.FOCUS_NONE
	_butang.custom_minimum_size = Vector2(SAIZ_BUTANG, SAIZ_BUTANG)
	_butang.visible = false
	_butang.disabled = true
	_butang.pressed.connect(_tekan)
	_letak_gaya(_butang)
	add_child(_butang)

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
	if LapisanPanelUI.ui_dikunci(self) or KetukanDunia.ada_ui_terbuka(self):
		_sembunyi()
		return
	var pemain := pemain_tempatan(self)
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
