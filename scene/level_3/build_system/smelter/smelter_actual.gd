extends StaticBody2D

## Relau pelebur: 2 Basic Iron Ore + 1 Meteorite Ice -> 1 Steel,
## atau 5 Meteorite Ice -> 1 Bottle of Water + 1 Oxygen Can.
## Semasa melebur, sprite berdenyut warna relau dan ada cahaya api di mulut.
## Menu ada ikon bahan, pilihan kuantiti (batch), butang Max dan inventori hasil.

@onready var sprite = get_node_or_null("Sprite2D")
@onready var area_penderia = get_node_or_null("Area2D")
const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")
const DialogSahkan := preload("res://scene/ui/DialogSahkan.gd")
const BulatanCraft := preload("res://scene/level_3/build_system/smelter/bulatan_craft.gd")
const PowerGridRef := preload("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
const REPAIR := preload("res://scene/level_3/build_system/RepairStruktur.gd")
const PANEL_REPAIR := preload("res://scene/level_3/build_system/PanelRepair.gd")
const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")
const SusunRef := preload("res://scene/Inventory/InventoriSusun.gd")
const DurabilityRef := preload("res://scene/Item/Durability.gd")
const SkillRef := preload("res://scene/Skill/Skill.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")

@onready var menu_ui = get_node_or_null("CanvasLayer/Pusat/MenuUI")
@onready var butang_tutup = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/HBoxContainer/ButtonTutup")
@onready var butang_demolish = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/HBoxContainer/ButtonDemolish")
@onready var label_status = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/Header/LabelStatus")
# Kawalan kuantiti dan butang Craft ada di dalam setiap kad resipi, jadi ia
# dirujuk melalui kad_ui (lihat _rujuk_kad), bukan sebagai nod tetap.


const MASA_LEBUR: float = 3.0

const ID_STEEL := "item_0009"
const LALUAN_STEEL := "res://scene/Item/0009Steel/Steel.tscn"
const IKON_STEEL := "res://scene/Item/0009Steel/Image_steel.png"
const ID_AIR := "item_0010"
const LALUAN_AIR := "res://scene/Item/0010BottleOfWater/BottleOfWater.tscn"
const IKON_AIR := "res://scene/Item/0010BottleOfWater/Image_water_bottle.png"
const ID_OKSIGEN := "item_0011"
const LALUAN_OKSIGEN := "res://scene/Item/0011OxygenCan/OxygenCan.tscn"
const IKON_OKSIGEN := "res://scene/Item/0011OxygenCan/Image_oxygen_can.png"
const LALUAN_BESI := "res://scene/Item/0001BasicIronOre/Image_959.png"
const LALUAN_AIS := "res://scene/Item/0002MeteoriteIce/Image_393.png"
const ID_BIO_OIL := "item_0006"
const IKON_BIO_OIL := "res://scene/Item/0006BioluminescentOil/Image_32.png"
const LALUAN_BIO_OIL := "res://scene/Item/0006BioluminescentOil/0006BioluminescentOil.tscn"
const ID_OXYFUEL := "item_0046"
const IKON_OXYFUEL := "res://scene/Item/0046Oxyfuel/Image_oxyfuel.png"
const LALUAN_OXYFUEL := "res://scene/Item/0046Oxyfuel/Oxyfuel.tscn"
const ID_SHIELD := "item_0014"
const IKON_SHIELD := "res://scene/Item/0014MagneticShield/Image_shield.png"
const LALUAN_SHIELD := "res://scene/Item/0014MagneticShield/MagneticShield.tscn"
const IKON_SKALA := "res://scene/Item/0007CosmicScale/Image_176.png"
const LALUAN_SKALA := "res://scene/Item/0007CosmicScale/0007CosmicScale.tscn"
const ID_PIL := "item_0013"
const IKON_PIL := "res://scene/Item/0013HPPill/Image_hp_pill.png"
const LALUAN_PIL := "res://scene/Item/0013HPPill/HPPill.tscn"
const IKON_MADU := "res://scene/Item/0015StarlightHoney/Image_starlight_honey.png"
const LALUAN_MADU := "res://scene/Item/0015StarlightHoney/0015StarlightHoney.tscn"

const WARNA_CUKUP := Color(0.5, 0.95, 0.62, 1.0)
const WARNA_KURANG := Color(1.0, 0.44, 0.44, 1.0)
const WARNA_SEDANG := Color(0.72, 0.86, 0.95, 1.0)
const WARNA_MAKLUMAT := Color(0.72, 0.86, 0.95, 1.0)

# Warna label status relau. Satu status untuk seluruh relau, bukan satu kad.
const WARNA_STATUS := {
	"READY": Color(0.44, 0.86, 0.52, 1.0),
	"CRAFTING": Color(0.37, 0.83, 1.0, 1.0),
	"CANCELLING": Color(0.37, 0.83, 1.0, 1.0),
	"NO POWER": Color(1.0, 0.69, 0.35, 1.0),
	"NEED MATERIALS": Color(1.0, 0.44, 0.44, 1.0),
	"OUTPUT FULL": Color(1.0, 0.44, 0.44, 1.0),
}

# Senarai resipi relau. Setiap resipi ada bahan (yang ditolak dari beg untuk
# satu unit) dan keluaran (item yang dimasukkan ke beg setiap unit siap).
var senarai_resipi: Array[Dictionary] = [
	{
		"nama": "Steel",
		"bahan": [
			{"id": "item_0001", "nama": "Basic Iron Ore", "kuantiti": 3, "ikon": LALUAN_BESI},
			{"id": "item_0002", "nama": "Meteorite Ice", "kuantiti": 1, "ikon": LALUAN_AIS},
		],
		"keluaran": [
			{"id": ID_STEEL, "nama": "Steel", "kuantiti": 1, "ikon": IKON_STEEL, "scene_path": LALUAN_STEEL},
		],
	},
	{
		"nama": "Water + Oxygen",
		"bahan": [
			{"id": "item_0002", "nama": "Meteorite Ice", "kuantiti": 2, "ikon": LALUAN_AIS},
		],
		"keluaran": [
			{"id": ID_AIR, "nama": "Bottle of Water", "kuantiti": 1, "ikon": IKON_AIR, "scene_path": LALUAN_AIR},
			{"id": ID_OKSIGEN, "nama": "Oxygen Can", "kuantiti": 1, "ikon": IKON_OKSIGEN, "scene_path": LALUAN_OKSIGEN},
		],
	},
	{
		"nama": "Oxyfuel",
		"bahan": [
			{"id": ID_BIO_OIL, "nama": "Bioluminescent Oil", "kuantiti": 1, "ikon": IKON_BIO_OIL},
			{"id": "item_0002", "nama": "Meteorite Ice", "kuantiti": 1, "ikon": LALUAN_AIS},
			{"id": ID_OKSIGEN, "nama": "Oxygen Can", "kuantiti": 1, "ikon": IKON_OKSIGEN},
		],
		"keluaran": [
			{"id": ID_OXYFUEL, "nama": "Oxyfuel", "kuantiti": 1, "ikon": IKON_OXYFUEL, "scene_path": LALUAN_OXYFUEL},
		],
	},
	{
		"nama": "Magnetic Shield",
		"bahan": [
			{"id": ID_STEEL, "nama": "Steel", "kuantiti": 3, "ikon": IKON_STEEL},
			{"id": "item_0007", "nama": "Cosmic Scale", "kuantiti": 1, "ikon": IKON_SKALA},
		],
		"keluaran": [
			{"id": ID_SHIELD, "nama": "Magnetic Shield", "kuantiti": 1, "ikon": IKON_SHIELD, "scene_path": LALUAN_SHIELD},
		],
	},
	{
		"nama": "HP Pill",
		"bahan": [
			{"id": ID_OKSIGEN, "nama": "Oxygen Can", "kuantiti": 2, "ikon": IKON_OKSIGEN},
			{"id": "item_0015", "nama": "Starlight Honey", "kuantiti": 1, "ikon": IKON_MADU},
		],
		"keluaran": [
			{"id": ID_PIL, "nama": "HP Pill", "kuantiti": 1, "ikon": IKON_PIL, "scene_path": LALUAN_PIL},
		],
	},
]
var resipi_semasa: int = 0
# Nama stesen untuk dialog. Kitchen dan Fabricator guna skrip ini sebagai asas,
# jadi setiap stesen boleh tukar nama tanpa ubah kod lain.
var nama_stesen: String = "Smelter"
# Panel baiki di atas senarai resipi (kelihatan hanya bila relau rosak).
var _panel_repair = null
# Ikon dimuatkan sekali sahaja (laluan -> tekstur) dan diguna semula oleh menu,
# iklan terapung dan cincin kemajuan.
var _cache_ikon: Dictionary = {}
var kad_ui: Array[Dictionary] = []
# Kad yang bingkainya terakhir dicat semula (elak bina StyleBox setiap kemas kini).
var _bingkai_resipi: int = -1
# Keadaan relau daripada server (multiplayer). Klien hanya hantar tindakan.
var _rangkaian_tersedia := false
var _keadaan_server: Dictionary = {}
var _resipi_server: int = 0
var _kuantiti_server: int = 1
var _nombor_unit_server: int = 0
var _niat_server: Dictionary = {}

@export_category("Sistem Kuasa")
@export var power_required: float = 200.0
var has_power: bool = false
var inverter_pembekal: Node2D = null

var player_dekat: bool = false
var masa_ketikan_terakhir: float = 0.0
const SELA_MASA_MINIMUM: float = 0.2

# UI tidak perlu dikemas kini setiap frame: teks Label/Button memaksa shaping
# fon + susun atur semula setiap kali. 20 Hz sudah cukup licin.
const SELA_UI: float = 0.05
var _ui_tick: float = 0.0

# Keadaan peleburan
var sedang_lebur: bool = false
# Pemain tekan Stop: unit yang sedang dilebur dihabiskan dahulu, kemudian batch
# berhenti. Kuasa terputus tidak guna flag ini (terus berhenti).
var _berhenti_selepas_unit: bool = false
var masa_berlalu: float = 0.0
var masa_hiasan: float = 0.0
var _cahaya: Sprite2D = null
var _skala_asal: Vector2 = Vector2(0.05, 0.05)

# Kelompok (batch) peleburan
var kuantiti_pilihan: int = 1
var _baki_batch: int = 0
var _jumlah_batch: int = 0
var _unit_selesai: int = 0

# Hasil craft disimpan di inventori perabot ini dahulu, bukan terus ke beg.
# Pemain sentuh ikon hasil untuk ambil ke dalam beg.
var inventori_perabot: Array[Dictionary] = []
var _hasil_slot: Array[Dictionary] = []
## Saiz satu kotak output dan jarak antara kotak (tidak berubah).
# Kotak output: nilai TETAP. 10 kotak (2 baris x 5), saiz 48 x 40 px, jarak
# 3 px. Tiada kod yang mengira semula saiz atau bilangan pada masa jalan.
const SAIZ_SLOT_OUTPUT := Vector2(48.0, 40.0)
const JARAK_SLOT_OUTPUT: int = 3
const JUMLAH_BARIS_OUTPUT: int = 2
const KOTAK_SEBARIS: int = 5
## Bekas VBox yang memegang baris kotak output.
var _bekas_output: VBoxContainer = null
## Setiap baris ialah satu HBoxContainer berisi kotak output.
var _baris_output: Array = []
const BARIS_DUR_PER_HALAMAN_REPAIR: int = 4
const BARIS_DUR_PER_HALAMAN_SCRAP: int = 3
const MAKS_BAHAN_DUR: int = 3
# Kawalan halaman kad resipi (kiri/kanan + penanda halaman).
var _butang_sebelum: Button = null
var _butang_seterusnya: Button = null
var _label_halaman: Label = null
var _halaman_resipi: int = 0
var _jarak_output: Control = null
var _halaman_dur: int = 0
# Mod menu perabot: "craft" (lalai), "repair" atau "scrap".
var _mod_perabot: String = "craft"
var _butang_repair: Button = null
var _butang_scrap: Button = null
var _panel_durasi: PanelContainer = null
var _kotak_durasi: VBoxContainer = null
var _label_durasi: Label = null
var _baris_durasi: Array[Dictionary] = []
var _senarai_dur: Array[Dictionary] = []
var _dur_proses: Dictionary = {}
# Cincin kemajuan di atas relau (ikon item + "1/7")
var _bulatan: Node2D = null
var _tekstur_steel: Texture2D = null

func _ready() -> void:
	add_to_group("Furniture")
	add_to_group("Smelter")

	if area_penderia:
		area_penderia.input_pickable = true
		area_penderia.body_entered.connect(_on_body_entered)
		area_penderia.body_exited.connect(_on_body_exited)
		# Laluan input_event Area2D tidak disambung: _input sahaja (satu laluan).

	if menu_ui:
		menu_ui.hide()
		TemaPerabot.pasang(menu_ui)


	if butang_tutup: butang_tutup.pressed.connect(_on_butang_tutup_pressed)
	if butang_demolish: butang_demolish.pressed.connect(_on_butang_demolish_pressed)

	if sprite:
		_skala_asal = sprite.scale

	if nama_stesen == "Smelter":
		_sediakan_kad_oxyfuel()
	_sedia_kad()
	_pasang_ikon()
	_pasang_gaya_kad()
	_pasang_gaya_tajuk()
	_bina_cahaya()
	_bina_bulatan()
	_bina_panel_repair()
	_bina_kotak_output()
	if menu_ui:
		Sfx.pasang_klik_craft(menu_ui)
	_kemas_kini_ui()
	_kemas_kini_warna_visual()

	var inv = get_node_or_null("/root/InventoryManager")
	if inv and inv.has_signal("inventory_dikemaskini"):
		if not inv.inventory_dikemaskini.is_connected(_kemas_kini_ui):
			inv.inventory_dikemaskini.connect(_kemas_kini_ui)
	var _mp_smelter := bool(get_meta("server_spawned", false)) or nama_stesen != "Smelter"
	if _mp_smelter:
		# Player-built smelter atau stesen bukan Smelter (Fabricator/Kitchen):
		# state datang melalui laluan MultiplayerWorld masing-masing.
		pass
	else:
		if NetworkManager.has_signal("smelter_update"):
			if not NetworkManager.smelter_update.is_connected(_on_smelter_update):
				NetworkManager.smelter_update.connect(_on_smelter_update)
			if NetworkManager.aktif and not NetworkManager.mod_server and not NetworkManager.smelter_tersimpan.is_empty():
				call_deferred("_pakai_keadaan", NetworkManager.smelter_tersimpan)
	PowerGridRef.daftar_perabot(self)

# Kad resipi gelap + butang Craft yang menonjol (gaya senarai kad).
func _pasang_gaya_kad() -> void:
	# Panel menu ini lebih kecil: kurangkan padding bingkai supaya ruang lega.
	if menu_ui:
		var bingkai := (menu_ui.theme.get_stylebox("panel", "PanelContainer") as StyleBox).duplicate()
		if bingkai:
			bingkai.set_content_margin_all(4.0)
			menu_ui.add_theme_stylebox_override("panel", bingkai)

	_bingkai_resipi = -1
	_kemas_bingkai_kad()

	for kad in kad_ui:
		var b: Button = kad["butang_craft"]
		if b:
			_gaya_craft(b)
		for kecil in [kad["butang_kurang"], kad["butang_tambah"]]:
			_gaya_butang_kecil(kecil)

# Butang - dan + dalam baris kad: gaya padat (margin kecil) supaya saiz kekal
# 18 x 18 px dan baris tidak meninggi.
func _gaya_butang_kecil(b: Button) -> void:
	if b == null:
		return
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.054, 0.145, 0.211, 0.92)
	normal.border_color = Color(0.36, 0.9, 1, 0.7)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(3)
	normal.set_content_margin_all(1.0)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.098, 0.278, 0.38, 0.96)
	hover.border_color = Color(0.5, 0.97, 1, 1)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.2, 0.55, 0.68, 1)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.05, 0.09, 0.13, 0.7)
	disabled.border_color = Color(0.25, 0.42, 0.5, 0.5)
	var fokus := normal.duplicate() as StyleBoxFlat
	fokus.draw_center = false
	fokus.bg_color = Color(0, 0, 0, 0)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_stylebox_override("focus", fokus)

# Butang Craft dalam setiap baris: gaya emas seperti reference.
func _gaya_craft(b: Button) -> void:
	if b == null:
		return
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.12, 0.38, 0.72, 1.0)
	normal.border_color = Color(0.45, 0.78, 1.0, 1.0)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(4)
	normal.set_content_margin_all(2.0)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.18, 0.5, 0.88, 1.0)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.08, 0.28, 0.55, 1.0)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.12, 0.15, 0.19, 1.0)
	disabled.border_color = Color(0.34, 0.4, 0.46, 0.7)
	var fokus := normal.duplicate() as StyleBoxFlat
	fokus.draw_center = false
	fokus.bg_color = Color(0, 0, 0, 0)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_stylebox_override("focus", fokus)
	b.add_theme_color_override("font_color", Color(0.94, 0.98, 1.0, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1.0))
	b.add_theme_color_override("font_pressed_color", Color(0.86, 0.95, 1.0, 1.0))
	b.add_theme_color_override("font_disabled_color", Color(0.42, 0.48, 0.54, 1.0))

# Panel baiki: bahan repair + butang Repair di atas senarai resipi.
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
	_panel_repair.selesai_baiki.connect(_kemas_kini_ui)

# Cincin kemajuan kecil di atas relau, hanya nampak semasa melebur.
func _bina_bulatan() -> void:
	_bulatan = BulatanCraft.new()
	_bulatan.name = "BulatanCraft"
	_bulatan.position = Vector2(0, -34)
	_bulatan.tekstur = _tekstur_steel
	_bulatan.visible = false
	add_child(_bulatan)

# Ikon bahan/keluaran dimuatkan awal supaya menu nampak jelas (bukan teks kosong).
func _pasang_ikon() -> void:
	for resipi in senarai_resipi:
		for bahan in resipi["bahan"]:
			_muat_ikon(str(bahan["ikon"]))
		for produk in resipi["keluaran"]:
			_muat_ikon(str(produk["ikon"]))
	_tekstur_steel = _muat_ikon(IKON_STEEL)

func _muat_ikon(laluan: String) -> Texture2D:
	if _cache_ikon.has(laluan):
		return _cache_ikon[laluan]
	if not ResourceLoader.exists(laluan):
		return null
	var tekstur: Texture2D = load(laluan)
	_cache_ikon[laluan] = tekstur
	return tekstur

# Ikon barang daripada data server/penyimpanan: ikon_path (PNG) dahulu, kemudian
# scene item (ikon_barang) - sama seperti inventori papar ikon. Teks JSON tidak
# menyimpan tekstur; hanya laluan.
func _tekstur_ikon_barang(barang: Dictionary) -> Texture2D:
	var laluan: String = str(barang.get("ikon", ""))
	if laluan == "":
		laluan = str(barang.get("ikon_path", ""))
	if laluan != "" and ResourceLoader.exists(laluan):
		var t: Texture2D = _muat_ikon(laluan)
		if t != null:
			return t
	var scene_path: String = str(barang.get("scene_path", ""))
	if scene_path != "":
		var t2: Texture2D = NetworkManager.ikon_dari_scene(scene_path)
		if t2 != null:
			return t2
	# Simpanan terakhir: cari ikon ikut id barang dalam senarai resipi
	# (keluaran dan bahan).
	var id: String = str(barang.get("id", ""))
	if id != "":
		var data_resipi: Dictionary = _data_ikon_item(id)
		if not data_resipi.is_empty():
			var laluan_resipi: String = str(data_resipi.get("ikon", ""))
			if laluan_resipi != "" and ResourceLoader.exists(laluan_resipi):
				var t3: Texture2D = _muat_ikon(laluan_resipi)
				if t3 != null:
					return t3
			var scene_resipi: String = str(data_resipi.get("scene_path", ""))
			if scene_resipi != "":
				var t4: Texture2D = NetworkManager.ikon_dari_scene(scene_resipi)
				if t4 != null:
					return t4
		# Akhir sekali: id item dikenali terus sebagai laluan scene item.
		var scene_id: String = _scene_item_ikut_id(id)
		if scene_id != "":
			return NetworkManager.ikon_dari_scene(scene_id)
	return null

# Peta id item -> scene item, cth. item_0001 -> res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn.
func _scene_item_ikut_id(id: String) -> String:
	var digit: String = id.trim_prefix("item_")
	if digit.length() != 4 or not digit.is_valid_int():
		return ""
	var akses: DirAccess = DirAccess.open("res://scene/Item")
	if akses == null:
		return ""
	for nama in akses.get_directories():
		if nama.begins_with(digit):
			var calon: String = "res://scene/Item/%s/%s.tscn" % [nama, nama]
			if ResourceLoader.exists(calon):
				return calon
	return ""

# Data item (nama, ikon, scene_path) ikut id: cari dalam keluaran dan bahan
# semua resipi (kotak output juga menyimpan bahan yang dihantar untuk craft).
func _data_ikon_item(id: String) -> Dictionary:
	if id == "":
		return {}
	for r in senarai_resipi:
		for senarai in [r.get("keluaran", []), r.get("bahan", [])]:
			for k in senarai:
				if str(k.get("id", "")) == id:
					return k
	return {}

# Resipi yang sedang dipilih.
func _resipi() -> Dictionary:
	return senarai_resipi[clampi(resipi_semasa, 0, senarai_resipi.size() - 1)]

func _bahan_resipi() -> Array:
	return _resipi()["bahan"]

func _keluaran_resipi() -> Array:
	return _resipi()["keluaran"]

func _nama_keluaran() -> String:
	return str(_keluaran_resipi()[0]["nama"])

# Tajuk panel: fon biasa, tanpa tebal dan tanpa glow, saiz 12, di tengah.
# Label glow lama dibuang jika ada, jadi tajuk hanya satu label bersih.
func _pasang_gaya_tajuk() -> void:
	var tajuk := menu_ui.get_node_or_null("VBoxContainer/Header/Tajuk") as Label
	if tajuk == null:
		return
	var induk: Control = tajuk.get_parent()
	var glow := induk.get_node_or_null("TajukGlow")
	if glow:
		induk.remove_child(glow)
		glow.queue_free()
	# Fon biasa: buang sebarang FontVariation tebal dan outline.
	tajuk.remove_theme_font_override("font")
	tajuk.remove_theme_color_override("font_outline_color")
	tajuk.add_theme_font_size_override("font_size", 12)
	tajuk.add_theme_color_override("font_color", Color(0.9, 0.98, 1, 1))
	tajuk.add_theme_constant_override("outline_size", 0)
	tajuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tajuk.clip_text = true
	tajuk.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

# Tukar resipi hanya bila relau menganggur; perubahan ini juga mengemas kini
# ikon bahan/keluaran pada menu.
func _pilih_resipi(indeks: int) -> void:
	if _rangkaian_klien():
		_klien_pilih_resipi(indeks)
		return
	if sedang_lebur:
		return
	indeks = clampi(indeks, 0, senarai_resipi.size() - 1)
	if indeks == resipi_semasa:
		return
	resipi_semasa = indeks
	kuantiti_pilihan = 1
	_reset_paparan_batch()
	_kemas_kini_ui()

# Nama nod kad resipi dalam scene. KadOxyfuel dicipta sebelum menu dibina;
# Kitchen/Fabricator menindih senarai ini ikut kad masing-masing.
func _senarai_nama_kad() -> Array:
	return ["KadSteel", "KadAir", "KadOxyfuel", "KadShield", "KadPil"]

# Kad Oxyfuel ada 3 bahan; klon kad sedia ada dan tambah baris Bahan3.
func _sediakan_kad_oxyfuel() -> void:
	var bekas := get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi") as Control
	if bekas == null or bekas.get_node_or_null("KadOxyfuel") != null:
		return
	var contoh := bekas.get_node_or_null("KadPil") as Control
	if contoh == null:
		return
	var kad := contoh.duplicate() as Control
	if kad == null:
		return
	kad.name = "KadOxyfuel"
	kad.owner = null
	kad.visible = true
	var lajur_bahan := kad.get_node_or_null("Baris/Kiri/Bawah/Bahan")
	var contoh_bahan := kad.get_node_or_null("Baris/Kiri/Bawah/Bahan/Bahan2") as Control
	if lajur_bahan != null and contoh_bahan != null:
		var b3 := contoh_bahan.duplicate() as Control
		if b3 != null:
			b3.name = "Bahan3"
			b3.visible = true
			var ikon := b3.get_node_or_null("IkonBahan2")
			if ikon != null:
				ikon.name = "IkonBahan3"
			var label := b3.get_node_or_null("BilBahan2")
			if label != null:
				label.name = "BilBahan3"
			lajur_bahan.add_child(b3)
	bekas.add_child(kad)
	bekas.move_child(kad, mini(2, bekas.get_child_count() - 1))

# Cari nod dalam setiap kad resipi sekali sahaja (kad Steel dan kad Water +
# Oxygen dibina dalam scene, bukan dicipta semula setiap kemas kini).
func _sedia_kad() -> void:
	var semua_kad: Array[Dictionary] = []
	for nama_kad in _senarai_nama_kad():
		semua_kad.append(_rujuk_kad(str(nama_kad)))
	kad_ui = []
	for i in semua_kad.size():
		if i < senarai_resipi.size():
			kad_ui.append(semua_kad[i])
		else:
			# Kad tanpa resipi (cth. relau neutral hanya ada Steel): sembunyikan.
			var panel: Control = semua_kad[i]["panel"]
			if panel:
				panel.visible = false
	for i in kad_ui.size():
		var panel: Control = kad_ui[i]["panel"]
		if panel:
			panel.gui_input.connect(_on_kad_input.bind(i))
		var butang: Button = kad_ui[i]["butang_craft"]
		if butang:
			butang.pressed.connect(_on_craft_baris.bind(i))
		var kurang: Button = kad_ui[i]["butang_kurang"]
		if kurang:
			kurang.pressed.connect(_on_kurang_kad.bind(i))
		var tambah: Button = kad_ui[i]["butang_tambah"]
		if tambah:
			tambah.pressed.connect(_on_tambah_kad.bind(i))
		var maks: Button = kad_ui[i]["butang_maks"]
		if maks:
			maks.pressed.connect(_on_maks_kad.bind(i))
		var batal: Button = kad_ui[i]["butang_cancel"]
		if batal:
			batal.pressed.connect(_on_cancel_kad.bind(i))
	_bina_kawalan_halaman()
	_kemas_halaman_resipi()

# ==========================================================
# HALAMAN KAD RESIPI
# ==========================================================
# Empat kad setiap halaman. Senarai resipi 262 px tinggi: 4 x 60 px + 3 x 6 px
# jarak = 258 px, jadi empat kad muat tanpa memotong kad.
const KAD_SEHALAMAN: int = 4

func _jumlah_halaman() -> int:
	return maxi(1, int(ceil(float(kad_ui.size()) / float(KAD_SEHALAMAN))))

func _bina_kawalan_halaman() -> void:
	if menu_ui == null or _label_halaman != null:
		return
	var vbox := menu_ui.get_node_or_null("VBoxContainer") as VBoxContainer
	var halaman := menu_ui.get_node_or_null("VBoxContainer/HalamanResipi") as HBoxContainer
	if halaman == null and vbox != null:
		# Fabricator tiada nod pager dalam scene: bina dengan saiz tetap sama.
		halaman = HBoxContainer.new()
		halaman.name = "HalamanResipi"
		halaman.custom_minimum_size = Vector2(0, 16)
		halaman.alignment = BoxContainer.ALIGNMENT_CENTER
		halaman.add_theme_constant_override("separation", 4)
		halaman.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var b_prev := Button.new()
		b_prev.name = "ButangSebelum"
		b_prev.custom_minimum_size = Vector2(20, 16)
		b_prev.text = "<"
		b_prev.add_theme_font_size_override("font_size", 8)
		halaman.add_child(b_prev)
		var lbl := Label.new()
		lbl.name = "LabelHalaman"
		lbl.text = "1/1"
		lbl.add_theme_font_size_override("font_size", 7)
		lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		halaman.add_child(lbl)
		var b_next := Button.new()
		b_next.name = "ButangSeterusnya"
		b_next.custom_minimum_size = Vector2(20, 16)
		b_next.text = ">"
		b_next.add_theme_font_size_override("font_size", 8)
		halaman.add_child(b_next)
		vbox.add_child(halaman)
		vbox.move_child(halaman, 1)
	_label_halaman = menu_ui.get_node_or_null("VBoxContainer/HalamanResipi/LabelHalaman") as Label
	_butang_sebelum = menu_ui.get_node_or_null("VBoxContainer/HalamanResipi/ButangSebelum") as Button
	_butang_seterusnya = menu_ui.get_node_or_null("VBoxContainer/HalamanResipi/ButangSeterusnya") as Button
	if _butang_sebelum:
		_butang_sebelum.tooltip_text = "Previous page"
		_butang_sebelum.pressed.connect(_on_halaman_sebelum)
	if _butang_seterusnya:
		_butang_seterusnya.tooltip_text = "Next page"
		_butang_seterusnya.pressed.connect(_on_halaman_seterusnya)
	if halaman != null and _boleh_repair_scrap():
		_butang_scrap = Button.new()
		_butang_scrap.name = "ButangScrap"
		_butang_scrap.text = "Scrap"
		_butang_scrap.custom_minimum_size = Vector2(44, 16)
		_butang_scrap.add_theme_font_size_override("font_size", 8)
		_butang_scrap.tooltip_text = "Scrap items"
		_gaya_butang_kecil(_butang_scrap)
		_butang_scrap.pressed.connect(_tukar_mod_perabot.bind("scrap"))
		halaman.add_child(_butang_scrap)
		halaman.move_child(_butang_scrap, 0)
		_butang_repair = Button.new()
		_butang_repair.name = "ButangRepair"
		_butang_repair.text = "Repair"
		_butang_repair.custom_minimum_size = Vector2(44, 16)
		_butang_repair.add_theme_font_size_override("font_size", 8)
		_butang_repair.tooltip_text = "Repair items"
		_gaya_butang_kecil(_butang_repair)
		_butang_repair.pressed.connect(_tukar_mod_perabot.bind("repair"))
		halaman.add_child(_butang_repair)
		_kemas_gaya_mod_perabot()
	if _boleh_repair_scrap():
		_bina_panel_durasi()

## Repair/Scrap item hanya untuk Fabricator; perabot lain kekal menu asal.
func _boleh_repair_scrap() -> bool:
	return nama_stesen == "Fabricator"

func _kemas_gaya_mod_perabot() -> void:
	for pasangan in [[_butang_scrap, "scrap"], [_butang_repair, "repair"]]:
		var b: Button = pasangan[0]
		if b == null:
			continue
		if _mod_perabot == str(pasangan[1]):
			b.add_theme_color_override("font_color", Color(1.0, 0.9, 0.45, 1.0))
		else:
			b.remove_theme_color_override("font_color")

func _tukar_mod_perabot(mod: String) -> void:
	if not _boleh_repair_scrap():
		return
	if not _dur_proses.is_empty() or sedang_lebur:
		return
	var baru: String = mod if mod in ["repair", "scrap"] else "craft"
	if baru != _mod_perabot:
		_mod_perabot = baru
		_halaman_dur = 0
	_kemas_gaya_mod_perabot()
	_kemas_kini_ui()

func _bina_panel_durasi() -> void:
	if _panel_durasi != null:
		return
	var vbox := menu_ui.get_node_or_null("VBoxContainer") as VBoxContainer if menu_ui != null else null
	if vbox == null:
		return
	_panel_durasi = PanelContainer.new()
	_panel_durasi.name = "PanelDurability"
	_panel_durasi.custom_minimum_size = Vector2(0, 262)
	_panel_durasi.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel_durasi.visible = false
	var gaya := StyleBoxFlat.new()
	gaya.bg_color = Color(0.035, 0.075, 0.11, 0.92)
	gaya.border_color = Color(0.24, 0.5, 0.64, 0.7)
	gaya.set_border_width_all(1)
	gaya.set_corner_radius_all(4)
	gaya.set_content_margin_all(4)
	_panel_durasi.add_theme_stylebox_override("panel", gaya)
	vbox.add_child(_panel_durasi)
	var halaman := menu_ui.get_node_or_null("VBoxContainer/HalamanResipi")
	if halaman != null:
		vbox.move_child(_panel_durasi, halaman.get_index() + 1)
	_kotak_durasi = VBoxContainer.new()
	_kotak_durasi.add_theme_constant_override("separation", 4)
	_panel_durasi.add_child(_kotak_durasi)
	_label_durasi = Label.new()
	_label_durasi.text = "Repair"
	_label_durasi.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_durasi.add_theme_font_size_override("font_size", 9)
	_kotak_durasi.add_child(_label_durasi)
	for i in BARIS_DUR_PER_HALAMAN_REPAIR:
		var baris := HBoxContainer.new()
		baris.name = "BarisDurability%d" % i
		baris.custom_minimum_size = Vector2(0, 74)
		baris.add_theme_constant_override("separation", 4)
		_kotak_durasi.add_child(baris)
		var ikon := TextureRect.new()
		ikon.name = "Ikon"
		ikon.custom_minimum_size = Vector2(32, 32)
		ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ikon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		baris.add_child(ikon)
		var tengah := VBoxContainer.new()
		tengah.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tengah.add_theme_constant_override("separation", 2)
		baris.add_child(tengah)
		var lbl_nama := Label.new()
		lbl_nama.name = "Nama"
		lbl_nama.add_theme_font_size_override("font_size", 8)
		lbl_nama.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tengah.add_child(lbl_nama)
		var lbl_dur := Label.new()
		lbl_dur.name = "Durability"
		lbl_dur.add_theme_font_size_override("font_size", 7)
		lbl_dur.add_theme_color_override("font_color", Color(0.75, 0.88, 0.95, 1.0))
		tengah.add_child(lbl_dur)
		var lbl_bahan := Label.new()
		lbl_bahan.name = "Materials"
		lbl_bahan.add_theme_font_size_override("font_size", 7)
		lbl_bahan.add_theme_color_override("font_color", Color(0.95, 0.82, 0.45, 1.0))
		lbl_bahan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tengah.add_child(lbl_bahan)
		var bahan_repair := VBoxContainer.new()
		bahan_repair.name = "BahanRepair"
		bahan_repair.add_theme_constant_override("separation", 2)
		bahan_repair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bahan_repair.visible = false
		tengah.add_child(bahan_repair)
		var slot_bahan: Array[Dictionary] = []
		for j in MAKS_BAHAN_DUR:
			var sb: Dictionary = _bina_baris_bahan_ui()
			var baris_bahan: HBoxContainer = sb["baris"] as HBoxContainer
			baris_bahan.name = "Bahan%d" % (j + 1)
			var ikon_bahan: TextureRect = sb["ikon"] as TextureRect
			ikon_bahan.name = "IkonBahan%d" % (j + 1)
			var label_bahan: Label = sb["label"] as Label
			label_bahan.name = "BilBahan%d" % (j + 1)
			bahan_repair.add_child(baris_bahan)
			slot_bahan.append(sb)
		var kanan := VBoxContainer.new()
		kanan.custom_minimum_size = Vector2(62, 0)
		kanan.add_theme_constant_override("separation", 2)
		baris.add_child(kanan)
		var butang := Button.new()
		butang.name = "ButangAksi"
		butang.custom_minimum_size = Vector2(62, 24)
		butang.add_theme_font_size_override("font_size", 8)
		_gaya_craft(butang)
		butang.pressed.connect(_mula_dur.bind(i))
		kanan.add_child(butang)
		var bar := ProgressBar.new()
		bar.name = "Progress"
		bar.custom_minimum_size = Vector2(62, 8)
		bar.show_percentage = false
		bar.min_value = 0.0
		bar.max_value = 1.0
		bar.value = 0.0
		bar.visible = false
		kanan.add_child(bar)
		_baris_durasi.append({"baris": baris, "ikon": ikon, "nama": lbl_nama, "dura": lbl_dur, "bahan": lbl_bahan, "bahan_repair": bahan_repair, "slot_bahan": slot_bahan, "butang": butang, "bar": bar})

func _kemas_mod_perabot() -> void:
	var senarai := menu_ui.get_node_or_null("VBoxContainer/SenaraiResipi") as Control if menu_ui != null else null
	if senarai != null:
		senarai.visible = _mod_perabot == "craft"
	if _panel_durasi != null:
		_panel_durasi.visible = _mod_perabot != "craft"
	# Panel Repair tiada grid output: ruang grid dipakai senarai repair.
	if _bekas_output != null:
		_bekas_output.visible = _mod_perabot != "repair"
	if _jarak_output != null:
		_jarak_output.visible = _mod_perabot != "repair"
	if butang_demolish != null:
		butang_demolish.text = "Back" if _mod_perabot != "craft" else "Demolish"

func _pemain_dur() -> Node:
	if not is_inside_tree():
		return null
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node and p.get_meta("local", false) and not p.has_meta("id_jauh"):
			return p
	return null

func _senarai_simpanan_berdekatan() -> Array:
	var hasil: Array = []
	for peti in BahanBinaan.storan_zona_sama(self, Vector2.INF, true):
		if is_instance_valid(peti) and typeof(peti.get("simpanan")) == TYPE_ARRAY:
			hasil.append(peti)
	return hasil

## Senarai resipi untuk Repair/Scrap. Fabricator neutral boleh guna senarai
## penuh Fabricator walaupun menu Craft-nya dihadkan.
func _resipi_dur() -> Array:
	return senarai_resipi

func _entri_repair(data: Dictionary, sumber: String, slot: String = "", jenis: String = "") -> Dictionary:
	var id := str(data.get("id", ""))
	if id.is_empty() or not DurabilityRef.ada(id):
		return {}
	var resipi: Dictionary = DurabilityRef.cari_resipi(_resipi_dur(), id)
	if resipi.is_empty():
		return {}
	var dur: int = DurabilityRef.nilai(data)
	if dur >= DurabilityRef.maks(data):
		return {}
	var f_repair: float = clampf(SkillRef.darab_tempatan("salvage_efficiency") / maxf(1.0, SkillRef.darab_tempatan("mechanic_repair")), 0.1, 1.0)
	var kos: Array = DurabilityRef.kos_repair(resipi, dur, f_repair)
	var nama_repair: String = str(data.get("nama", "Item"))
	if sumber == "dipakai":
		nama_repair += " (equipped)"
	return {
		"mod": "repair", "data": data, "id": id, "nama": nama_repair,
		"resipi": resipi, "durability": dur, "kos": kos, "hasil": [],
		"sumber": sumber, "slot": slot, "jenis": jenis,
		"equipped": sumber == "dipakai",
	}

func _kunci_identiti_repair(data: Dictionary) -> String:
	var u: String = DurabilityRef.uid(data)
	if u != "":
		return "uid:" + u
	return "id:%s|%d" % [str(data.get("id", "")), DurabilityRef.nilai(data)]

func _senarai_repair() -> Array[Dictionary]:
	var hasil: Array[Dictionary] = []
	# Kumpul item equipped dahulu untuk elak duplicate dengan entri beg/storage
	# bagi salinan yang sama (padanan uid).
	var kunci_dipakai: Dictionary = {}
	var entri_dipakai: Array[Dictionary] = []
	var pemain: Node = _pemain_dur()
	for pakai in DurabilityRef.senarai_dipakai(pemain):
		if typeof(pakai) != TYPE_DICTIONARY:
			continue
		var data_p: Dictionary = pakai.get("data", {})
		var en3: Dictionary = _entri_repair(data_p, "dipakai", str(pakai.get("slot", "")), str(pakai.get("jenis", "")))
		if en3.is_empty():
			continue
		var k_id: String = _kunci_identiti_repair(data_p)
		if kunci_dipakai.has(k_id):
			continue
		kunci_dipakai[k_id] = true
		entri_dipakai.append(en3)
	var inv = get_node_or_null("/root/InventoryManager")
	if inv != null and typeof(inv.get("senarai_barang")) == TYPE_ARRAY:
		DurabilityRef.pastikan_uid_senarai(inv.get("senarai_barang"))
		for e in inv.get("senarai_barang"):
			if typeof(e) == TYPE_DICTIONARY:
				if kunci_dipakai.has(_kunci_identiti_repair(e)):
					continue
				var en: Dictionary = _entri_repair(e, "pemain")
				if not en.is_empty():
					hasil.append(en)
	for peti in _senarai_simpanan_berdekatan():
		var simpanan_peti = peti.get("simpanan")
		if typeof(simpanan_peti) == TYPE_ARRAY:
			DurabilityRef.pastikan_uid_senarai(simpanan_peti)
		for e in simpanan_peti:
			if typeof(e) == TYPE_DICTIONARY:
				if kunci_dipakai.has(_kunci_identiti_repair(e)):
					continue
				var en2: Dictionary = _entri_repair(e, "storan")
				if not en2.is_empty():
					en2["peti"] = peti
					hasil.append(en2)
	hasil.append_array(entri_dipakai)
	for i in hasil.size():
		var e_h: Dictionary = hasil[i]
		e_h["kunci"] = "repair|%d|%s|%d|%s|%s" % [i, str(e_h.get("id", "")), int(e_h.get("durability", 0)), str(e_h.get("sumber", "")), str(e_h.get("slot", ""))]
	return hasil

func _senarai_scrap() -> Array[Dictionary]:
	var hasil: Array[Dictionary] = []
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null or typeof(inv.get("senarai_barang")) != TYPE_ARRAY:
		return hasil
	var i: int = 0
	DurabilityRef.pastikan_uid_senarai(inv.get("senarai_barang"))
	for e in inv.get("senarai_barang"):
		if typeof(e) != TYPE_DICTIONARY:
			i += 1
			continue
		var data: Dictionary = e
		var id := str(data.get("id", ""))
		var resipi: Dictionary = DurabilityRef.cari_resipi(_resipi_dur(), id)
		if resipi.is_empty():
			i += 1
			continue
		var dur: int = DurabilityRef.nilai(data)
		var scrap: Array = DurabilityRef.hasil_scrap(resipi, dur,
			SkillRef.darab_tempatan("salvage_efficiency"),
			SkillRef.nilai_tempatan("salvage_recovery"), randf())
		hasil.append({
			"mod": "scrap", "data": data, "id": id, "nama": str(data.get("nama", "Item")),
			"resipi": resipi, "durability": dur,
			"kos": scrap, "hasil": scrap.duplicate(true),
			"sumber": "pemain", "slot": "", "jenis": "",
			"kunci": "scrap|%d|%s|%d" % [i, id, dur],
		})
		i += 1
	return hasil

func _teks_bahan_dur(list_bahan: Array) -> String:
	var bahagian: Array = []
	for b in list_bahan:
		if typeof(b) == TYPE_DICTIONARY:
			bahagian.append("%d %s" % [int(b.get("kuantiti", 1)), str(b.get("nama", b.get("id", "Item")))])
	return ", ".join(bahagian)

func _tekstur_dur(data: Dictionary) -> Texture2D:
	var ikon = data.get("ikon")
	if ikon is Texture2D:
		return ikon
	return _tekstur_ikon_barang(data)

func _bilangan_sedia_dur(id_item: String) -> int:
	if id_item == "":
		return 0
	if _rangkaian_klien():
		var inv = get_node_or_null("/root/InventoryManager")
		return int(inv.bilangan_item(id_item)) if inv != null else 0
	return BahanBinaan.bilangan_tersedia(self, id_item)

func _boleh_bayar_dur(kos: Array) -> bool:
	if _rangkaian_klien() and get_node_or_null("/root/InventoryManager") == null:
		return false
	for b in kos:
		if typeof(b) != TYPE_DICTIONARY:
			continue
		if _bilangan_sedia_dur(str(b.get("id", ""))) < int(b.get("kuantiti", 1)):
			return false
	return true

func _baris_dur_sehalaman() -> int:
	return BARIS_DUR_PER_HALAMAN_REPAIR if _mod_perabot == "repair" else BARIS_DUR_PER_HALAMAN_SCRAP

func _jumlah_halaman_dur() -> int:
	return maxi(1, int(ceil(float(_senarai_dur.size()) / float(_baris_dur_sehalaman()))))

func _kemas_halaman_durasi() -> void:
	var jumlah: int = _jumlah_halaman_dur()
	_halaman_dur = clampi(_halaman_dur, 0, jumlah - 1)
	if _label_halaman != null:
		_label_halaman.text = "%d/%d" % [_halaman_dur + 1, jumlah]
	if _butang_sebelum != null:
		_butang_sebelum.disabled = not _dur_proses.is_empty() or _halaman_dur <= 0
	if _butang_seterusnya != null:
		_butang_seterusnya.disabled = not _dur_proses.is_empty() or _halaman_dur >= jumlah - 1

func _kemas_kini_durasi() -> void:
	if _panel_durasi == null:
		return
	_senarai_dur = _senarai_repair() if _mod_perabot == "repair" else _senarai_scrap()
	if _label_durasi != null:
		_label_durasi.text = "Repair" if _mod_perabot == "repair" else "Scrap"
	var per_halaman: int = _baris_dur_sehalaman()
	_halaman_dur = clampi(_halaman_dur, 0, _jumlah_halaman_dur() - 1)
	var mula: int = _halaman_dur * per_halaman
	for i in _baris_durasi.size():
		var r: Dictionary = _baris_durasi[i]
		var baris: Control = r["baris"]
		var ikon: TextureRect = r["ikon"]
		var lbl_nama: Label = r["nama"]
		var lbl_dur: Label = r["dura"]
		var lbl_bahan: Label = r["bahan"]
		var bahan_repair: VBoxContainer = r["bahan_repair"]
		var slot_bahan: Array = r["slot_bahan"]
		var butang: Button = r["butang"]
		var bar: ProgressBar = r["bar"]
		if i >= per_halaman or mula + i >= _senarai_dur.size():
			baris.visible = false
			continue
		baris.visible = true
		var e: Dictionary = _senarai_dur[mula + i]
		var data: Dictionary = e.get("data", {})
		ikon.texture = _tekstur_dur(data)
		lbl_nama.text = str(e.get("nama", "Item"))
		lbl_dur.text = "Durability %d/%d" % [int(e.get("durability", 100)), DurabilityRef.maks(data)]
		if _mod_perabot == "repair":
			lbl_bahan.visible = false
			bahan_repair.visible = true
			var kos: Array = e.get("kos", [])
			for j in slot_bahan.size():
				var sb: Dictionary = slot_bahan[j]
				var baris_bahan: HBoxContainer = sb["baris"] as HBoxContainer
				if j >= kos.size() or typeof(kos[j]) != TYPE_DICTIONARY:
					baris_bahan.visible = false
					continue
				baris_bahan.visible = true
				baris_bahan.alignment = BoxContainer.ALIGNMENT_CENTER if kos.size() == 1 else BoxContainer.ALIGNMENT_BEGIN
				var data_bahan: Dictionary = kos[j]
				var ada_bahan: int = _bilangan_sedia_dur(str(data_bahan.get("id", "")))
				var perlu_bahan: int = int(data_bahan.get("kuantiti", 1))
				_pasang_bahan_ui(sb["ikon"] as TextureRect, sb["label"] as Label, data_bahan, ada_bahan, perlu_bahan)
			butang.text = "Repair"
			butang.disabled = not _dur_proses.is_empty() or not _boleh_bayar_dur(kos)
		else:
			bahan_repair.visible = false
			lbl_bahan.visible = true
			lbl_bahan.text = "Yield: " + _teks_bahan_dur(e.get("hasil", []))
			butang.text = "Scrap"
			butang.disabled = not _dur_proses.is_empty() or not _ada_ruang_untuk(e.get("hasil", []))
		var kunci: String = str(e.get("kunci", ""))
		bar.visible = not _dur_proses.is_empty() and str(_dur_proses.get("kunci", "")) == kunci
		bar.value = clampf(float(_dur_proses.get("masa", 0.0)) / MASA_LEBUR, 0.0, 1.0) if bar.visible else 0.0
	_kemas_halaman_durasi()
	if _mod_perabot == "scrap":
		_kemas_kini_hasil()

func _mula_dur(indeks_baris: int) -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	if not _dur_proses.is_empty() or sedang_lebur:
		return
	var indeks: int = _halaman_dur * _baris_dur_sehalaman() + indeks_baris
	if indeks < 0 or indeks >= _senarai_dur.size():
		return
	var e: Dictionary = _senarai_dur[indeks]
	if str(e.get("mod", "")) == "repair" and not _boleh_bayar_dur(e.get("kos", [])):
		return
	if str(e.get("mod", "")) == "scrap" and not _ada_ruang_untuk(e.get("hasil", [])):
		return
	_dur_proses = {"mod": str(e.get("mod", "")), "kunci": str(e.get("kunci", "")), "masa": 0.0, "entri": e.duplicate(false)}
	_kemas_kini_durasi()
	_kemas_bunyi_craft()

func _proses_dur(delta: float) -> void:
	if _dur_proses.is_empty():
		return
	_dur_proses["masa"] = float(_dur_proses.get("masa", 0.0)) + delta * _skill_kadar_masa()
	var kunci: String = str(_dur_proses.get("kunci", ""))
	var nisbah: float = clampf(float(_dur_proses.get("masa", 0.0)) / MASA_LEBUR, 0.0, 1.0)
	for r in _baris_durasi:
		var bar: ProgressBar = r["bar"]
		if bar.visible and not _senarai_dur.is_empty():
			bar.value = nisbah
	if nisbah >= 1.0:
		_selesai_dur()

func _cari_entri_kunci(kunci: String, mod: String) -> Dictionary:
	var senarai: Array[Dictionary] = _senarai_repair() if mod == "repair" else _senarai_scrap()
	for e in senarai:
		if str(e.get("kunci", "")) == kunci:
			return e
	return {}

func _selesai_dur() -> void:
	var proses: Dictionary = _dur_proses
	_dur_proses = {}
	_kemas_bunyi_craft()
	var mod: String = str(proses.get("mod", ""))
	var kunci: String = str(proses.get("kunci", ""))
	var e: Dictionary = _cari_entri_kunci(kunci, mod)
	if e.is_empty():
		_kemas_kini_ui()
		return
	if _rangkaian_klien():
		var aksi: String = "repair_item" if mod == "repair" else "scrap_item"
		var data_mesej: Dictionary = e.get("data", {})
		var mesej_dur: Dictionary = {
			"type": aksi, "id": str(e.get("id", "")),
			"durability": int(e.get("durability", 0)),
			"sumber": str(e.get("sumber", "pemain")),
			"slot": str(e.get("slot", "")), "jenis": str(e.get("jenis", "")),
			"x": global_position.x, "y": global_position.y,
		}
		var uid_m: String = DurabilityRef.uid(data_mesej)
		if uid_m != "":
			mesej_dur["uid"] = uid_m
		NetworkManager.send(mesej_dur)
		_kemas_kini_ui()
		return
	if mod == "repair":
		if not BahanBinaan.tolak_bahan(self, e.get("kos", [])):
			_kemas_kini_ui()
			return
		var sumber: String = str(e.get("sumber", ""))
		var data: Dictionary = e.get("data", {})
		var id: String = str(e.get("id", ""))
		if sumber == "dipakai":
			var pemain: Node = _pemain_dur()
			var jenis: String = str(e.get("jenis", ""))
			var slot: String = str(e.get("slot", ""))
			if jenis == "aurora":
				EquipAuroraRef.set_dura(pemain, slot, DurabilityRef.MAX)
			elif jenis == "senjata":
				var d: Dictionary = DurabilityRef.data_alat(pemain, slot)
				if not d.is_empty():
					DurabilityRef.set_nilai(d, DurabilityRef.maks(d))
					EquipSenjataRef.set_slot(pemain, slot, id, d)
			var inv_h = get_node_or_null("/root/InventoryManager")
			if inv_h != null and inv_h.has_signal("inventory_dikemaskini"):
				inv_h.emit_signal("inventory_dikemaskini")
		else:
			DurabilityRef.set_nilai(data, DurabilityRef.maks(data))
	else:
		var inv = get_node_or_null("/root/InventoryManager")
		if inv == null or typeof(inv.get("senarai_barang")) != TYPE_ARRAY:
			_kemas_kini_ui()
			return
		if not _ada_ruang_untuk(e.get("hasil", [])):
			_kemas_kini_ui()
			return
		var id_s: String = str(e.get("id", ""))
		var data_s: Dictionary = e.get("data", {})
		var arr: Array = inv.get("senarai_barang")
		var dibuang: bool = false
		if not SusunRef.boleh_stack(id_s):
			DurabilityRef.pastikan_uid_senarai(arr)
			var idx_scrap: int = DurabilityRef.cari_indeks_identiti(arr, data_s)
			if idx_scrap >= 0 and str(arr[idx_scrap].get("id", "")) == id_s:
				arr.remove_at(idx_scrap)
				dibuang = true
		if not dibuang:
			for i in range(arr.size() - 1, -1, -1):
				if typeof(arr[i]) == TYPE_DICTIONARY and is_same(arr[i], data_s):
					arr.remove_at(i)
					dibuang = true
					break
		if not dibuang:
			if arr.has(data_s):
				arr.erase(data_s)
				dibuang = true
			else:
				dibuang = bool(inv.tolak_item(id_s, 1))
		if not dibuang:
			_kemas_kini_ui()
			return
		for b in e.get("hasil", []):
			if typeof(b) != TYPE_DICTIONARY:
				continue
			_masukkan_hasil({
				"id": str(b.get("id", "")), "nama": str(b.get("nama", "Item")),
				"ikon": str(b.get("ikon", "")), "scene_path": "",
				"kuantiti": maxi(1, int(b.get("kuantiti", 1))),
			})
	var inv2 = get_node_or_null("/root/InventoryManager")
	if inv2 != null and inv2.has_method("kemas_kini_selepas_batch"):
		inv2.kemas_kini_selepas_batch()
	var sm_skill = get_node_or_null("/root/SkillManager")
	if sm_skill != null and not _rangkaian_klien():
		sm_skill.call("tambah_aksi", "salvage", 1)
		sm_skill.call("tambah_aksi", "machine", 1)
	_kemas_kini_ui()
	_bunyi_siap_kerja()

func _on_halaman_sebelum() -> void:
	if _mod_perabot != "craft":
		_tukar_halaman_dur(-1)
		return
	_tukar_halaman(-1)

func _on_halaman_seterusnya() -> void:
	if _mod_perabot != "craft":
		_tukar_halaman_dur(1)
		return
	_tukar_halaman(1)

func _tukar_halaman_dur(langkah: int) -> void:
	if not _boleh_repair_scrap() or not _dur_proses.is_empty() or sedang_lebur:
		return
	var jumlah: int = _jumlah_halaman_dur()
	var halaman: int = clampi(_halaman_dur + langkah, 0, jumlah - 1)
	if halaman == _halaman_dur:
		return
	_halaman_dur = halaman
	_kemas_kini_durasi()

# Tukar halaman: kad pertama pada halaman itu jadi resipi pilihan.
func _tukar_halaman(langkah: int) -> void:
	if sedang_lebur:
		return
	var halaman: int = clampi(_halaman_resipi + langkah, 0, _jumlah_halaman() - 1)
	if halaman == _halaman_resipi:
		return
	_halaman_resipi = halaman
	var indeks: int = clampi(_halaman_resipi * KAD_SEHALAMAN, 0, senarai_resipi.size() - 1)
	if indeks != resipi_semasa:
		resipi_semasa = indeks
		kuantiti_pilihan = 1
		_reset_paparan_batch()
		_bingkai_resipi = -1
	_kemas_halaman_resipi()
	_kemas_kini_ui()
	_bunyi_halaman_ditukar()

## Hook bunyi tukar halaman kad resipi. Lalai tiada bunyi; Kitchen meng-override.
func _bunyi_halaman_ditukar() -> void:
	pass

## Bunyi siap setiap unit Craft/Repair/Scrap (semua perabot, SP tempatan).
## Klien MP tidak memanggil ini untuk unit craft; pelayan siar kesan bunyi.
func _bunyi_siap_kerja() -> void:
	Sfx.mainkan_dapat_item_ui()

# Hanya kad pada halaman semasa dipaparkan; anak panah dimatikan di hujung.
func _kemas_halaman_resipi() -> void:
	if kad_ui.is_empty():
		return
	_halaman_resipi = clampi(_halaman_resipi, 0, _jumlah_halaman() - 1)
	for i in kad_ui.size():
		var panel: Control = kad_ui[i]["panel"]
		if panel:
			panel.visible = i < senarai_resipi.size() and int(i / KAD_SEHALAMAN) == _halaman_resipi
	if _label_halaman:
		_label_halaman.text = "%d/%d" % [_halaman_resipi + 1, _jumlah_halaman()]
	if _butang_sebelum:
		_butang_sebelum.disabled = _halaman_resipi <= 0
	if _butang_seterusnya:
		_butang_seterusnya.disabled = _halaman_resipi >= _jumlah_halaman() - 1

func _rujuk_kad(nama_kad: String) -> Dictionary:
	var akar: String = "CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/%s" % nama_kad
	var isi: String = akar + "/Baris"
	return {
		"panel": get_node_or_null(akar),
		"nama": get_node_or_null(isi + "/Kiri/NamaResipi"),
		"ikon_keluaran": get_node_or_null(isi + "/Kiri/Bawah/IkonHasil"),
		"slot_bahan": [
			get_node_or_null(isi + "/Kiri/Bawah/Bahan/Bahan1"),
			get_node_or_null(isi + "/Kiri/Bawah/Bahan/Bahan2"),
			get_node_or_null(isi + "/Kiri/Bawah/Bahan/Bahan3"),
		],
		"ikon_bahan": [
			get_node_or_null(isi + "/Kiri/Bawah/Bahan/Bahan1/IkonBahan1"),
			get_node_or_null(isi + "/Kiri/Bawah/Bahan/Bahan2/IkonBahan2"),
			get_node_or_null(isi + "/Kiri/Bawah/Bahan/Bahan3/IkonBahan3"),
		],
		"label_bahan": [
			get_node_or_null(isi + "/Kiri/Bawah/Bahan/Bahan1/BilBahan1"),
			get_node_or_null(isi + "/Kiri/Bawah/Bahan/Bahan2/BilBahan2"),
			get_node_or_null(isi + "/Kiri/Bawah/Bahan/Bahan3/BilBahan3"),
		],
		"wadah_bahan": get_node_or_null(isi + "/Kiri/Bawah/Bahan"),
		"butang_kurang": get_node_or_null(isi + "/Kuantiti/Stepper/ButangKurang"),
		"label_kuantiti": get_node_or_null(isi + "/Kuantiti/Stepper/LabelKuantiti"),
		"butang_tambah": get_node_or_null(isi + "/Kuantiti/Stepper/ButangTambah"),
		"label_maks": get_node_or_null(isi + "/Kuantiti/BarisMaks/LabelMaks"),
		"butang_maks": get_node_or_null(isi + "/Kuantiti/BarisMaks/ButangMaks"),
		"kuantiti": get_node_or_null(isi + "/Kuantiti"),
		"butang_craft": get_node_or_null(isi + "/ButangCraftBaris"),
		"baris_craft": get_node_or_null(isi + "/BarisCraft"),
		"label_unit": get_node_or_null(isi + "/BarisCraft/LabelUnit"),
		"bar_kemajuan": get_node_or_null(isi + "/BarisCraft/BarKemajuan"),
		"butang_cancel": get_node_or_null(isi + "/BarisCraft/ButangCancel"),
	}

func _on_kad_input(event: InputEvent, indeks: int) -> void:
	var klik := event as InputEventMouseButton
	if klik == null or not klik.pressed or klik.button_index != MOUSE_BUTTON_LEFT:
		return
	Sfx.mainkan_craft_tekan()
	_pilih_resipi(indeks)

# Gaya kad resipi: tiada kotak dan tiada latar. Kad telus, jadi latar panel
# kelihatan di belakangnya. Jarak dalam kad dikekalkan supaya susunan tidak
# berubah.
func _gaya_kad(_dipilih: bool) -> StyleBoxFlat:
	var gaya := StyleBoxFlat.new()
	gaya.bg_color = Color(0, 0, 0, 0)
	gaya.draw_center = false
	gaya.set_border_width_all(0)
	gaya.set_corner_radius_all(0)
	gaya.set_content_margin_all(3.0)
	return gaya

# Kad dipilih ditanda dengan warna nama yang terang, bukan dengan kotak.
func _kemas_bingkai_kad() -> void:
	if _bingkai_resipi == resipi_semasa:
		return
	_bingkai_resipi = resipi_semasa
	for i in kad_ui.size():
		var panel: PanelContainer = kad_ui[i]["panel"]
		if panel:
			panel.add_theme_stylebox_override("panel", _gaya_kad(i == resipi_semasa))
		var nama: Label = kad_ui[i]["nama"]
		if nama:
			var warna := Color(1, 1, 1, 1) if i == resipi_semasa else Color(1, 1, 1, 0.45)
			nama.add_theme_color_override("font_color", warna)

# Cahaya api di muncung relau (dibina dalam kod, tiada aset tambahan).
func _bina_cahaya() -> void:
	_cahaya = Sprite2D.new()
	_cahaya.name = "CahayaLebur"
	var gradien := Gradient.new()
	gradien.set_color(0, Color(1.0, 0.62, 0.22, 0.85))
	gradien.set_color(1, Color(1.0, 0.35, 0.05, 0.0))
	var tekstur := GradientTexture2D.new()
	tekstur.gradient = gradien
	tekstur.fill = GradientTexture2D.FILL_RADIAL
	tekstur.fill_from = Vector2(0.5, 0.5)
	tekstur.fill_to = Vector2(1.0, 0.5)
	tekstur.width = 64
	tekstur.height = 64
	_cahaya.texture = tekstur
	_cahaya.position = Vector2(0, -5)
	_cahaya.scale = Vector2(0.75, 0.75)
	_cahaya.visible = false
	add_child(_cahaya)
	move_child(_cahaya, 0)

# ==========================================================
# CRAFT
# ==========================================================
func _bilangan_dalam_beg(id_item: String) -> int:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return 0
	return inv.bilangan_item(id_item)

# Bahan resipi boleh datang dari beg atau dari Storage dalam zon bina yang sama.
# Dalam multiplayer, server hanya guna beg pemain + slot output relau, jadi
# kiraan klien mesti ikut (elak Max lebih tinggi daripada yang server boleh).
func _bilangan_bahan(id_item: String) -> int:
	if _rangkaian_klien():
		var inv = get_node_or_null("/root/InventoryManager")
		if inv == null:
			return 0
		return int(inv.bilangan_item(id_item))
	return BahanBinaan.bilangan_tersedia(self, id_item)

# Jumlah bahan yang boleh dipakai untuk craft: beg + Storage + kotak output
# relau ini sendiri. Bahan dipindah ke kotak output sebelum kitaran bermula,
# jadi tanpa kotak output kiraan menjadi 0 walaupun bahan sudah ada di situ.
func _bilangan_sedia(id_item: String) -> int:
	return _bilangan_bahan(id_item) + _bilangan_output(id_item)

# Bahan cukup untuk satu resipi tertentu (dipakai oleh butang Craft baris).
func _bahan_cukup_resipi(indeks: int) -> bool:
	if indeks < 0 or indeks >= senarai_resipi.size():
		return false
	for bahan in senarai_resipi[indeks]["bahan"]:
		if _bilangan_sedia(str(bahan["id"])) < int(bahan["kuantiti"]):
			return false
	return true

func _bahan_cukup(banyak: int = 1) -> bool:
	for bahan in _bahan_resipi():
		if _bilangan_sedia(bahan["id"]) < int(bahan["kuantiti"]) * banyak:
			return false
	return true

# Berapa kitaran bahan dalam slot output masih benarkan (dipakai semasa craft).
func _unit_dari_output() -> int:
	var maks: int = 99
	for bahan in _bahan_resipi():
		var perlu: int = maxi(1, int(bahan["kuantiti"]))
		maks = mini(maks, int(floor(float(_bilangan_output(str(bahan["id"]))) / float(perlu))))
	return clampi(maks, 0, 99)

# Berapa unit boleh dilebur dengan bahan dalam beg + Storage sekarang. Nilai
# ini dipakai oleh label "max" dan butang Max.
func _maks_unit() -> int:
	return _maks_unit_resipi(resipi_semasa)

# Sama seperti _maks_unit, tetapi untuk kad tertentu (setiap kad ada butang Max).
# Had juga ikut kapasiti kotak output yang tinggal (slot yang belum dipakai).
func _maks_unit_resipi(indeks: int) -> int:
	if indeks < 0 or indeks >= senarai_resipi.size():
		return 0
	var maks: int = 99
	for bahan in senarai_resipi[indeks]["bahan"]:
		var perlu: int = maxi(1, int(bahan["kuantiti"]))
		maks = mini(maks, int(floor(float(_bilangan_sedia(bahan["id"])) / float(perlu))))
	maks = maxi(0, maks)
	return _maks_unit_ikut_ruang(indeks, maks)

## Had unit ikut ruang kotak output. Bahan dan hasil stack kongsi satu slot
## setiap jenis; hasil non-stack perlukan satu slot setiap unit.
func _maks_unit_ikut_ruang(indeks: int, maks_bahan: int) -> int:
	if maks_bahan <= 0 or indeks < 0 or indeks >= senarai_resipi.size():
		return 0
	var resipi: Dictionary = senarai_resipi[indeks]
	var kapasiti: int = maxi(1, _hasil_slot.size())
	var entri: int = inventori_perabot.size()
	var id_stack: Array = []
	for barang in inventori_perabot:
		var id_e: String = str(barang.get("id", ""))
		if SusunRef.boleh_stack(id_e) and not id_stack.has(id_e):
			id_stack.append(id_e)
	for bahan in resipi.get("bahan", []):
		var id_b: String = str(bahan.get("id", ""))
		var banyak_b: int = maxi(1, int(bahan.get("kuantiti", 1)))
		if SusunRef.boleh_stack(id_b):
			if not id_stack.has(id_b):
				id_stack.append(id_b)
				entri += 1
		else:
			entri += banyak_b
	var entri_hasil_nonstack: int = 0
	for produk in resipi.get("keluaran", []):
		var id_p: String = str(produk.get("id", ""))
		var banyak_p: int = maxi(1, int(produk.get("kuantiti", 1)))
		if SusunRef.boleh_stack(id_p):
			if not id_stack.has(id_p):
				id_stack.append(id_p)
				entri += 1
		else:
			entri_hasil_nonstack += banyak_p
	if entri > kapasiti:
		return 0
	if entri_hasil_nonstack > 0:
		return clampi((kapasiti - entri) / entri_hasil_nonstack, 0, maks_bahan)
	return maks_bahan

# Tukar kad yang dipilih tanpa resipi terpilih berubah diam-diam.
func _jadikan_aktif(indeks: int) -> bool:
	if _rangkaian_klien():
		return _klien_jadikan_aktif(indeks)
	if sedang_lebur:
		return indeks == resipi_semasa
	indeks = clampi(indeks, 0, senarai_resipi.size() - 1)
	if indeks != resipi_semasa:
		resipi_semasa = indeks
		kuantiti_pilihan = 1
		_reset_paparan_batch()
		_bingkai_resipi = -1
		_kemas_bingkai_kad()
	return true

func _on_kurang_kad(indeks: int) -> void:
	if _rangkaian_klien():
		_klien_ubah_kuantiti(indeks, -1)
		return
	if not _jadikan_aktif(indeks):
		return
	kuantiti_pilihan = maxi(1, kuantiti_pilihan - 1)
	_reset_paparan_batch()
	_kemas_kini_ui()

func _on_tambah_kad(indeks: int) -> void:
	if _rangkaian_klien():
		_klien_ubah_kuantiti(indeks, 1)
		return
	if not _jadikan_aktif(indeks):
		return
	kuantiti_pilihan = mini(99, kuantiti_pilihan + 1)
	_reset_paparan_batch()
	_kemas_kini_ui()

# Butang Max dalam kad: kuantiti = kitaran paling banyak yang bahan kad itu
# benarkan sekarang.
func _on_maks_kad(indeks: int) -> void:
	if _rangkaian_klien():
		_klien_maks(indeks)
		return
	if not _jadikan_aktif(indeks):
		return
	kuantiti_pilihan = clampi(_maks_unit_resipi(indeks), 1, 99)
	_reset_paparan_batch()
	_kemas_kini_ui()

# Butang Cancel dalam kad. Bahan untuk unit yang sedang diproses sudah ditolak
# dari kotak output, jadi unit itu disiapkan dahulu (hasil masuk kotak output)
# dan batch berhenti selepasnya. Unit seterusnya tidak bermula. Kalau tiada
# unit berjalan (tiada bahan ditolak lagi), batch berhenti serta-merta.
func _on_cancel_kad(indeks: int) -> void:
	if _rangkaian_klien():
		_klien_cancel(indeks)
		return
	if indeks != resipi_semasa:
		return
	if not sedang_lebur or _baki_batch <= 0:
		_batalkan_kitaran("Cancelled")
		return
	if _berhenti_selepas_unit:
		return
	_berhenti_selepas_unit = true
	_kemas_kini_ui()
	_kemas_bunyi_craft()

# ==========================================================
# SIMPAN / MUAT STATE LEBUR
# ==========================================================
# Bahan sudah ditolak dari beg semasa batch bermula, jadi batch yang belum
# siap perlu disimpan; tanpa ini steel yang masih tertunggak hilang selepas load.
func get_data_simpanan_tambahan() -> Dictionary:
	var data: Dictionary = {}
	# Hasil yang belum diambil mesti ikut tersimpan.
	if not inventori_perabot.is_empty():
		data["smelter_hasil"] = inventori_perabot.duplicate(true)
	if sedang_lebur and _baki_batch > 0:
		data["smelter_resipi"] = resipi_semasa
		data["smelter_baki_batch"] = _baki_batch
		data["smelter_jumlah_batch"] = _jumlah_batch
		data["smelter_unit_selesai"] = _unit_selesai
		data["smelter_masa_berlalu"] = masa_berlalu
	return data

func pakai_data_simpanan_tambahan(data: Dictionary) -> void:
	# Pulihkan hasil tersimpan dahulu, walaupun tiada batch tertunggak.
	inventori_perabot.clear()
	for barang in data.get("smelter_hasil", []):
		if barang is Dictionary and barang.has("id"):
			var entri_simpan: Dictionary = barang.duplicate(true)
			entri_simpan["nama"] = EquipAuroraRef.nama_kanonik(str(entri_simpan.get("id", "")), str(entri_simpan.get("nama", "Item")))
			StatusPemainRef.muat_tamat_berhenti(entri_simpan, entri_simpan)
			inventori_perabot.append(entri_simpan)
	_kemas_kini_hasil()
	var baki := int(data.get("smelter_baki_batch", 0))
	if baki <= 0:
		return
	# Resipi mesti dipulihkan dahulu: pengawal unit guna bahan/keluaran resipi ini.
	resipi_semasa = clampi(int(data.get("smelter_resipi", 0)), 0, senarai_resipi.size() - 1)
	_baki_batch = baki
	_jumlah_batch = maxi(baki, int(data.get("smelter_jumlah_batch", baki)))
	_unit_selesai = clampi(int(data.get("smelter_unit_selesai", 0)), 0, _jumlah_batch - baki)
	if not _mula_unit():
		_baki_batch = 0
		_jumlah_batch = 0
		_unit_selesai = 0
	# Sambung dari kemajuan tersimpan (tidak melebihi satu unit penuh).
	masa_berlalu = clampf(float(data.get("smelter_masa_berlalu", 0.0)), 0.0, MASA_LEBUR - 0.01)
	_kemas_progres(clampf(masa_berlalu / MASA_LEBUR, 0.0, 1.0))

# Pilihan kuantiti berubah: paparan kemajuan batch bermula semula.
func _reset_paparan_batch() -> void:
	if sedang_lebur:
		return
	_jumlah_batch = 0
	_unit_selesai = 0
	_kemas_progres()

# Butang Craft pada satu baris. Baris itu terus jadi resipi pilihan, kemudian
# craft bermula dengan kuantiti pada baris kuantiti. Semasa craft, butang pada
# baris yang memproses bertukar jadi Stop.
func _on_craft_baris(indeks: int) -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	if _rangkaian_klien():
		_klien_craft(indeks)
		return
	if indeks < 0 or indeks >= senarai_resipi.size():
		return
	if sedang_lebur:
		if indeks == resipi_semasa and not _berhenti_selepas_unit:
			_berhenti_selepas_unit = true
			_kemas_kini_ui()
			_kemas_bunyi_craft()
		return
	if indeks != resipi_semasa:
		resipi_semasa = indeks
		kuantiti_pilihan = 1
		_reset_paparan_batch()
		_bingkai_resipi = -1
		_kemas_bingkai_kad()
	_mula_craft()

func _mula_craft() -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	if REPAIR.rosak(self):
		return
	if not has_power:
		return
	var maks: int = _maks_unit()
	if maks <= 0:
		return
	# Jangan potong kuantiti yang diminta: craft ikut bahan yang ada dan
	# pemain diberitahu berapa kitaran sahaja yang dapat dibuat.
	kuantiti_pilihan = clampi(kuantiti_pilihan, 1, 99)
	# Simpan nilai dulu: tolak_item memancar isyarat inventori yang boleh
	# mengubah kuantiti_pilihan.
	var minta: int = kuantiti_pilihan
	var dapat: int = mini(minta, _maks_unit())
	if dapat <= 0:
		return
	# SEMUA bahan untuk semua kitaran dipindah ke slot output dahulu. Selepas
	# ini craft tidak menyentuh beg pemain atau Storage lagi.
	if not _pindah_bahan_ke_output(dapat):
		return
	_jumlah_batch = dapat
	_baki_batch = dapat
	_unit_selesai = 0
	if not _mula_unit():
		_baki_batch = 0
		_jumlah_batch = 0
		return

# Bilangan satu jenis barang dalam slot output (bahan atau hasil).
func _bilangan_output(id_barang: String) -> int:
	for barang in inventori_perabot:
		if str(barang.get("id", "")) == id_barang:
			return int(barang.get("kuantiti", 0))
	return 0

# Ada ruang untuk semua jenis dalam senarai? Jenis yang sudah ada dalam slot
# output tidak memerlukan slot baharu.
func _ada_ruang_untuk(senarai: Array) -> bool:
	var jenis_stack: Array = []
	for barang in inventori_perabot:
		var id_e: String = str(barang.get("id", ""))
		if SusunRef.boleh_stack(id_e):
			jenis_stack.append(id_e)
	var jumlah_entri: int = inventori_perabot.size()
	for data in senarai:
		var id: String = str(data["id"])
		var banyak: int = maxi(1, int(data.get("kuantiti", 1)))
		if not SusunRef.boleh_stack(id):
			jumlah_entri += banyak
			if jumlah_entri > _hasil_slot.size():
				return false
			continue
		if id in jenis_stack:
			continue
		if jumlah_entri >= _hasil_slot.size():
			return false
		jenis_stack.append(id)
		jumlah_entri += 1
	return true

# Semua bahan satu kitaran ada dalam slot output?
func _bahan_output_cukup() -> bool:
	for bahan in _bahan_resipi():
		if _bilangan_output(str(bahan["id"])) < int(bahan["kuantiti"]):
			return false
	return true

# Tolak SATU unit setiap bahan resipi daripada slot output. Craft hanya makan
# dari sini, bukan dari beg pemain atau Storage.
func _tolak_bahan_satu_unit() -> bool:
	if not _bahan_output_cukup():
		return false
	for bahan in _bahan_resipi():
		var id: String = str(bahan["id"])
		var perlu: int = int(bahan["kuantiti"])
		for i in range(inventori_perabot.size() - 1, -1, -1):
			var barang: Dictionary = inventori_perabot[i]
			if str(barang.get("id", "")) != id:
				continue
			var baki: int = int(barang.get("kuantiti", 0)) - perlu
			if baki > 0:
				barang["kuantiti"] = baki
			else:
				inventori_perabot.remove_at(i)
			break
	_kemas_kini_hasil()
	return true

# Ruang untuk hasil resipi? Dipakai sebelum bahan dimakan, jadi bahan tidak
# hilang bila slot output penuh.
func _boleh_muat_keluaran() -> bool:
	return _ada_ruang_untuk(_keluaran_resipi())

# Mula satu kitaran. Bahan untuk kitaran ini ditolak DAHULU daripada slot
# output, kemudian craft berjalan. Kalau bahan tidak cukup atau tiada ruang
# untuk hasil, kitaran tidak bermula dan tiada bahan ditolak.
func _mula_unit() -> bool:
	if _rangkaian_klien():
		return false
	if not _boleh_muat_keluaran():
		return false
	if not _tolak_bahan_satu_unit():
		return false
	sedang_lebur = true
	masa_berlalu = 0.0
	masa_hiasan = 0.0
	_ui_tick = SELA_UI
	if _cahaya:
		_cahaya.visible = true
	_kosongkan_bar_kad()
	_kemas_kini_ui()
	_kemas_bunyi_craft()
	return true

# Pindahkan bahan untuk `unit` kitaran ke slot output. Beg pemain dahulu,
# kemudian Storage dalam zon bina yang sama. Tiada bahan diambil selepas ini
# sehingga pemain tekan Craft lagi.
func _pindah_bahan_ke_output(unit: int) -> bool:
	if _rangkaian_klien():
		return false
	if unit <= 0:
		return false
	# Status label sudah tunjuk "OUTPUT FULL" bila ini berlaku.
	if not _ada_ruang_untuk(_bahan_resipi()):
		return false
	var inv = get_node_or_null("/root/InventoryManager")
	var peti_senarai: Array = BahanBinaan.storan_zona_sama(self)
	for bahan in _bahan_resipi():
		var id: String = str(bahan["id"])
		var perlu: int = int(bahan["kuantiti"]) * unit
		var dipindah: int = 0
		if perlu > 0 and inv != null:
			var dari_beg: int = mini(perlu, int(inv.bilangan_item(id)))
			if dari_beg > 0 and inv.tolak_item(id, dari_beg):
				dipindah += dari_beg
				perlu -= dari_beg
		for peti in peti_senarai:
			if perlu <= 0:
				break
			var ambil: int = int(peti.ambil_storan(id, perlu))
			if ambil > 0:
				dipindah += ambil
				perlu -= ambil
		if dipindah > 0:
			_masukkan_hasil({
				"id": id,
				"nama": str(bahan.get("nama", "Item")),
				"ikon": str(bahan.get("ikon", "")),
				"scene_path": str(bahan.get("scene_path", "")),
				"kuantiti": dipindah,
			})
	if inv != null:
		inv.kemas_kini_selepas_batch()
	_kemas_kini_hasil()
	return true

# Hentikan batch serta-merta tanpa memakan bahan. Bahan yang sudah ada dalam
# slot output kekal di situ untuk pemain ambil balik.
func _batalkan_kitaran(pesan: String) -> void:
	_baki_batch = 0
	_jumlah_batch = 0
	_unit_selesai = 0
	sedang_lebur = false
	masa_berlalu = 0.0
	_berhenti_selepas_unit = false
	kuantiti_pilihan = 1
	if sprite:
		sprite.modulate = Color.WHITE
		sprite.scale = _skala_asal
	if _cahaya:
		_cahaya.visible = false
	_kosongkan_bar_kad()
	if _bulatan:
		_bulatan.visible = false
		_bulatan.set_kemajuan(0.0, "0/1")
	_kemas_kini_warna_visual()
	_kemas_kini_ui()
	_kemas_bunyi_craft()

## Bunyi loop progres craft hanya semasa menu terbuka dan satu unit sedang
## diproses (bukan semasa menunggu unit siap selepas Cancel/Stop). Progres
## repair/scrap item Fabricator guna gelung bunyi craft yang sama.
func _kemas_bunyi_craft() -> void:
	var patut: bool = menu_ui != null and menu_ui.visible \
		and ((sedang_lebur and not _berhenti_selepas_unit) or not _dur_proses.is_empty())
	if patut:
		Sfx.mula_craft_progres(self)
	else:
		Sfx.henti_craft_progres(self)

# Animasi relau + kemajuan peleburan.
func _process(delta: float) -> void:
	_proses_dur(delta)
	_kemas_bunyi_craft()
	if _rangkaian_klien():
		# Multiplayer: server pegang masa sebenar; klien kongsi kadar masa
		# (MASA_LEBUR_SMELTER_KADAR) supaya bar bergerak licin antara mesej,
		# kemudian setiap mesej smelter.patok semula masa_berlalu ikut progres.
		if sedang_lebur:
			masa_berlalu = minf(masa_berlalu + delta * NetworkManager.MASA_LEBUR_SMELTER_KADAR, MASA_LEBUR)
			_ui_tick += delta
			if _ui_tick >= SELA_UI:
				_ui_tick = 0.0
				_kemas_progres(clampf(masa_berlalu / MASA_LEBUR, 0.0, 1.0))
		return
	if not sedang_lebur:
		# Sorotan hijau "player dekat" hanya untuk pemain berjalan kaki; bila
		# pemain menaiki kapal, sorotan padam serta-merta.
		if player_dekat:
			_kemas_kini_warna_visual()
		return
	masa_berlalu += delta * _skill_kadar_masa()
	masa_hiasan += delta
	var nisbah: float = clamp(masa_berlalu / MASA_LEBUR, 0.0, 1.0)
	_ui_tick += delta
	if _ui_tick >= SELA_UI:
		_ui_tick = 0.0
		_kemas_progres(nisbah)

	var denyut: float = (sin(masa_hiasan * 7.5) + 1.0) * 0.5
	if sprite:
		sprite.modulate = Color(1.0, 0.78 + 0.22 * denyut, 0.62 + 0.38 * denyut)
		sprite.scale = _skala_asal * (1.0 + 0.05 * denyut)
	if _cahaya:
		_cahaya.modulate.a = 0.55 + 0.45 * denyut
		_cahaya.scale = Vector2.ONE * (0.62 + 0.18 * denyut)

	if nisbah >= 1.0:
		_selesai_unit()

# Satu unit siap: masukkan semua keluaran resipi, iklan terapung, sambung unit
# seterusnya. Resipi air menghasilkan dua item serentak.
func _selesai_unit() -> void:
	if _rangkaian_klien():
		return
	# Bahan kitaran ini sudah ditolak semasa kitaran bermula (_mula_unit).
	# Hasil masuk slot output. Pemain ambilnya dengan sentuh slot.
	for produk in _keluaran_resipi():
		_masukkan_hasil(produk)
	_baki_batch -= 1
	_unit_selesai += 1
	_skill_beri_unit_selesai()
	_kosongkan_bar_kad()
	# Bunyi siap setiap unit, bukan sekali di hujung batch.
	_bunyi_siap_kerja()

	if _baki_batch > 0:
		# Stop diminta pemain: unit ini tetap dikira, batch tamat di sini.
		if _berhenti_selepas_unit:
			_baki_batch = 0
		elif _mula_unit():
			print("Smelter: 1 %s dihasilkan (%d/%d)" % [_nama_keluaran(), _unit_selesai, _jumlah_batch])
			_kemas_kini_ui()
			return
		else:
			# Bahan dalam slot output tidak cukup atau tiada ruang: berhenti.
			_baki_batch = 0

	sedang_lebur = false
	masa_berlalu = 0.0
	if sprite:
		sprite.modulate = Color.WHITE
		sprite.scale = _skala_asal
	if _cahaya:
		_cahaya.visible = false
	if _berhenti_selepas_unit:
		_berhenti_selepas_unit = false
	print("Smelter: %d %s dihasilkan" % [_unit_selesai, _nama_keluaran()])
	# Batch habis: kemajuan terus kosong (0/1) dan Amount kembali ke 1.
	_jumlah_batch = 0
	_unit_selesai = 0
	kuantiti_pilihan = 1
	_kosongkan_bar_kad()
	_kemas_kini_ui()
	_kemas_bunyi_craft()
	var inv = get_node_or_null("/root/InventoryManager")
	if inv:
		inv.kemas_kini_selepas_batch()

# Kemas kini menu: ikon + bilangan bahan, keluaran, status, pilihan kuantiti, butang.
# ==========================================================
# MULTIPLAYER (SMELTER DIKONGSI)
# ==========================================================
# Server pegang satu keadaan smelter base. Klien hanya hantar tindakan
# (mula craft, batal, ambil output); server semak inventori pemain, tolak
# bahan, jalankan masa dan hantar keadaan baharu kepada semua pemain.
# Single player: _rangkaian_klien() = false, laluan asal tidak berubah.
func _rangkaian_klien() -> bool:
	return NetworkManager.aktif and not NetworkManager.mod_server and NetworkManager.is_ready

func _tindakan_ui_dibenarkan() -> bool:
	if not _rangkaian_klien():
		return true
	# Mod server (autoload) tidak akses UI; hanya elak crash semasa muat.
	if NetworkManager.mod_server:
		return true
	return _rangkaian_tersedia

func _on_smelter_update(data: Dictionary) -> void:
	if not NetworkManager.aktif or NetworkManager.mod_server:
		return
	var keadaan = data.get("keadaan", {})
	if typeof(keadaan) != TYPE_DICTIONARY:
		return
	_pakai_keadaan(keadaan)

func _tanda_keadaan_server(k: Dictionary) -> Dictionary:
	var tanda: Dictionary = k.duplicate(false)
	tanda.erase("progres")
	tanda.erase("masa")
	return tanda

func _pakai_keadaan(keadaan: Dictionary) -> void:
	# Normalise: state snapshot boleh bawa "masa" tanpa "progres".
	var k: Dictionary = keadaan.duplicate(true)
	if not k.has("progres") and k.has("masa"):
		k["progres"] = clampf(float(k.get("masa", 0.0)) / MASA_LEBUR, 0.0, 1.0)
	if not k.has("has_power"):
		k["has_power"] = true
	# Snapshot berkala (0.1 s) selalunya hanya tukar progres semasa craft.
	# Jangan bina semula seluruh UI; cukup kemas kini bar/cincin kemajuan.
	var hanya_progres: bool = bool(k.get("sedang", false)) and not _keadaan_server.is_empty() \
		and _tanda_keadaan_server(_keadaan_server) == _tanda_keadaan_server(k)
	_keadaan_server = k
	_rangkaian_tersedia = true
	_pakai_keadaan_server(hanya_progres)

func _niat_tempahan() -> Dictionary:
	if _niat_server.is_empty():
		return {"resipi": _resipi_server, "kuantiti": _kuantiti_server}
	return _niat_server

func _hantar_tindakan(badan: Dictionary) -> void:
	var data := {"type": "smelter_aksi"}
	var niat: Dictionary = _niat_tempahan()
	data["resipi"] = int(niat.get("resipi", _resipi_server))
	data["kuantiti"] = int(niat.get("kuantiti", _kuantiti_server))
	if bool(get_meta("server_spawned", false)):
		data["x"] = global_position.x
		data["y"] = global_position.y
	for k in badan.keys():
		data[k] = badan[k]
	NetworkManager.send(data)

func _klien_pilih_resipi(indeks: int) -> void:
	if indeks < 0 or indeks >= senarai_resipi.size():
		return
	var k: int = indeks
	if bool(_keadaan_server.get("sedang", false)):
		return
	if _niat_tempahan().get("resipi", _resipi_server) == k:
		return
	_niat_server = {"resipi": k, "kuantiti": 1}
	_hantar_tindakan({"aksi": "pilih_resipi"})

func _klien_jadikan_aktif(indeks: int) -> bool:
	if indeks < 0 or indeks >= senarai_resipi.size():
		return false
	if bool(_keadaan_server.get("sedang", false)):
		return indeks == _resipi_server
	var k: int = indeks
	if _niat_tempahan().get("resipi", _resipi_server) != k:
		_niat_server = {"resipi": k, "kuantiti": 1}
		# Hantar dalam mesej sama (kuantiti/craft): kad yang ditekan dihantar
		# bersama, bukan diganti oleh jawapan status server yang lama.
	return true

func _klien_ubah_kuantiti(indeks: int, langkah: int) -> void:
	if bool(_keadaan_server.get("sedang", false)):
		return
	if not _klien_jadikan_aktif(indeks):
		return
	var niat: Dictionary = _niat_tempahan()
	var kuantiti: int = clampi(int(niat.get("kuantiti", _kuantiti_server)) + langkah, 1, 99)
	_niat_server = {"resipi": int(niat.get("resipi", _resipi_server)), "kuantiti": kuantiti}
	_hantar_tindakan({"aksi": "kuantiti"})

func _klien_maks(indeks: int) -> void:
	if bool(_keadaan_server.get("sedang", false)):
		return
	if not _klien_jadikan_aktif(indeks):
		return
	var niat: Dictionary = _niat_tempahan()
	var kuantiti: int = clampi(_maks_unit_resipi(indeks), 1, 99)
	_niat_server = {"resipi": int(niat.get("resipi", _resipi_server)), "kuantiti": kuantiti}
	_hantar_tindakan({"aksi": "kuantiti"})

func _klien_craft(indeks: int) -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	if indeks < 0 or indeks >= senarai_resipi.size():
		return
	if bool(_keadaan_server.get("sedang", false)):
		if indeks == _resipi_server and not bool(_keadaan_server.get("berhenti", false)):
			_hantar_tindakan({"aksi": "cancel"})
		return
	# Sentiasa hantar resipi kad yang ditekan, walaupun resipi itu sudah dipilih.
	# Sama seperti SP: kad lain yang ditekan jadi resipi baharu dengan kuantiti
	# 1; kad semasa mengekalkan kuantiti/Max yang dipilih.
	var kuantiti: int = 1
	var niat: Dictionary = _niat_tempahan()
	if int(niat.get("resipi", _resipi_server)) == indeks:
		kuantiti = clampi(int(niat.get("kuantiti", _kuantiti_server)), 1, 99)
	elif indeks == _resipi_server:
		kuantiti = clampi(kuantiti_pilihan, 1, 99)
	_niat_server = {"resipi": indeks, "kuantiti": kuantiti}
	_hantar_tindakan({"aksi": "craft"})

func _klien_cancel(indeks: int) -> void:
	if not bool(_keadaan_server.get("sedang", false)):
		return
	if indeks != _resipi_server:
		return
	if bool(_keadaan_server.get("berhenti", false)):
		return
	_hantar_tindakan({"aksi": "cancel"})

func _klien_ambil_hasil(indeks: int) -> void:
	if indeks < 0 or indeks >= _hasil_slot.size():
		return
	var slot: Control = _hasil_slot[indeks]["slot"]
	if slot == null:
		return
	var id: String = str(slot.get_meta("id_barang", ""))
	if id.is_empty():
		return
	Sfx.mainkan_dapat_item_ui()
	_hantar_tindakan({"aksi": "ambil", "id": id})

func _kosongkan_keadaan() -> void:
	_keadaan_server = {"resipi": 0, "kuantiti": 1, "sedang": false, "berhenti": false, "baki": 0, "jumlah": 0, "unit_selesai": 0, "progres": 0.0, "hasil": []}

func _pakai_keadaan_server(hanya_progres: bool = false) -> void:
	var k: Dictionary = _keadaan_server
	var resipi: int = clampi(int(k.get("resipi", 0)), 0, senarai_resipi.size() - 1)
	var sedang: bool = bool(k.get("sedang", false))
	var berhenti: bool = bool(k.get("berhenti", false))
	var baki: int = maxi(0, int(k.get("baki", 0)))
	var jumlah: int = maxi(0, int(k.get("jumlah", 0)))
	var selesai: int = maxi(0, int(k.get("unit_selesai", 0)))
	var progres: float = clampf(float(k.get("progres", 0.0)), 0.0, 1.0)
	if k.has("has_power") and "has_power" in self:
		has_power = bool(k.get("has_power", true))
	_resipi_server = resipi
	_kuantiti_server = clampi(int(k.get("kuantiti", 1)), 1, 99)
	_nombor_unit_server = int(k.get("nombor", 0))
	if not _niat_server.is_empty():
		if int(_niat_server.get("resipi", -1)) != resipi or not sedang:
			_niat_server = {}

	_rangkaian_tersedia = true
	resipi_semasa = resipi
	kuantiti_pilihan = _kuantiti_server
	if hanya_progres and sedang:
		sedang_lebur = true
		_berhenti_selepas_unit = berhenti
		masa_berlalu = progres * MASA_LEBUR
		_kemas_progres(progres)
		# Laluan progres sahaja tetap perlu mengemas bunyi supaya loop Kitchen
		# bermula semula selepas menu dibuka atau unit baharu bermula.
		_kemas_bunyi_craft()
		return
	var hasil: Array = k.get("hasil", [])
	inventori_perabot.clear()
	if typeof(hasil) == TYPE_ARRAY:
		for barang in hasil:
			if typeof(barang) != TYPE_DICTIONARY:
				continue
			var id: String = str(barang.get("id", ""))
			if id.is_empty():
				continue
			var ikon: String = str(barang.get("ikon", ""))
			var scene_path: String = str(barang.get("scene_path", ""))
			var nama_barang: String = EquipAuroraRef.nama_kanonik(id, str(barang.get("nama", "Item")))
			if ikon == "" or scene_path == "":
				var data_item: Dictionary = _data_ikon_item(id)
				if not data_item.is_empty():
					if ikon == "":
						ikon = str(data_item.get("ikon", ""))
					if scene_path == "":
						scene_path = str(data_item.get("scene_path", ""))
					if nama_barang == "Item":
						nama_barang = str(data_item.get("nama", nama_barang))
			inventori_perabot.append({
				"id": id,
				"nama": nama_barang,
				"ikon": ikon,
				"scene_path": scene_path,
				"kuantiti": maxi(1, int(barang.get("kuantiti", 1))),
			})
	if sedang:
		sedang_lebur = true
		_berhenti_selepas_unit = berhenti
		_baki_batch = baki
		_jumlah_batch = maxi(jumlah, baki)
		_unit_selesai = selesai
		masa_berlalu = progres * MASA_LEBUR
		_ui_tick = SELA_UI
		if _cahaya:
			_cahaya.visible = true
	else:
		sedang_lebur = false
		_berhenti_selepas_unit = false
		_baki_batch = 0
		_jumlah_batch = 0
		_unit_selesai = 0
		masa_berlalu = 0.0
		if _cahaya:
			_cahaya.visible = false
		if sprite:
			sprite.scale = _skala_asal
	_kemas_kini_ui()
	_kemas_kini_warna_visual()
	if _bulatan:
		_bulatan.tekstur = _muat_ikon(str(_keluaran_resipi()[0]["ikon"]))
	if sedang:
		_kemas_progres(progres)
	_kemas_bunyi_craft()

func _kemas_kini_ui() -> void:
	if is_instance_valid(_panel_repair):
		_panel_repair.segarkan()
	if not _tindakan_ui_dibenarkan():
		return
	_kemas_mod_perabot()
	if _mod_perabot != "craft":
		_kemas_kini_durasi()
		return
	# Semasa craft, bahan sudah dalam slot output: papar baki kitaran yang
	# bahan itu benarkan. Sebelum craft, kira dari beg + Storage.
	var maks: int = _unit_dari_output() if sedang_lebur else _maks_unit()
	if not sedang_lebur:
		# Kuantiti yang diminta TIDAK dipotong senyap kepada maksimum bahan.
		# Pemain boleh minta 99 walaupun bahan hanya cukup untuk 40; bila
		# Craft ditekan, sistem beritahu berapa kitaran yang dapat dibuat.
		kuantiti_pilihan = clampi(kuantiti_pilihan, 1, 99)
	# Semasa batch berjalan, papar bahan yang masih perlu dibayar untuk baki
	# batch. Unit yang sedang dilebur sudah dibayar, jadi tolak satu unit.
	var unit_paparan: int = maxi(0, _baki_batch - 1) if sedang_lebur else kuantiti_pilihan

	# Halaman kad ikut resipi terpilih (contoh 5 resipi = 2 halaman).
	if not kad_ui.is_empty():
		_halaman_resipi = clampi(int(resipi_semasa / KAD_SEHALAMAN), 0, _jumlah_halaman() - 1)
	# Semua kad dikemas kini; kad bukan terpilih papar keperluan satu unit.
	for i in kad_ui.size():
		_kemas_kini_kad(i, unit_paparan if i == resipi_semasa else 1)
	_kemas_bingkai_kad()
	_kemas_halaman_resipi()
	if _bulatan:
		# Cincin di atas relau ikut ikon keluaran resipi yang dipilih.
		_bulatan.tekstur = _muat_ikon(str(_keluaran_resipi()[0]["ikon"]))

	_kemas_kawalan_kad(maks)

	_kemas_status()
	_kemas_progres()
	_kemas_kini_hasil()

# Keadaan seluruh relau, satu status pada satu masa. Keutamaan: craft yang
# sedang berjalan didahulukan, kemudian kuasa, ruang output, bahan.
func _status_relau() -> String:
	if sedang_lebur and _berhenti_selepas_unit:
		return "CANCELLING"
	if sedang_lebur:
		return "CRAFTING"
	if not has_power:
		return "NO POWER"
	if _maks_unit() > 0 and not _ada_ruang_untuk(_bahan_resipi()):
		return "OUTPUT FULL"
	if not _bahan_cukup_resipi(resipi_semasa):
		return "NEED MATERIALS"
	return "READY"

func _kemas_status() -> void:
	if label_status == null:
		return
	var status: String = _status_relau()
	if label_status.text != status:
		label_status.text = status
	label_status.add_theme_color_override("font_color", WARNA_STATUS[status])

# Cincin kemajuan di kanan kad: penuh untuk SATU unit, kemudian mula semula.
# Cincin hanya wujud secara visual semasa relau melebur; kad menganggur tiada
# cincin (teks kosong = lukis tiada apa-apa).
func _kemas_progres(nisbah: float = 0.0) -> void:
	if _rangkaian_klien() and not _tindakan_ui_dibenarkan():
		return
	if nisbah <= 0.0 and sedang_lebur and masa_berlalu > 0.0:
		nisbah = clampf(masa_berlalu / MASA_LEBUR, 0.0, 1.0)
	var jumlah: int = maxi(1, _jumlah_batch if _jumlah_batch > 0 else kuantiti_pilihan)
	var nilai: float = 0.0
	var teks: String = ""
	if sedang_lebur:
		# Bar menunjukkan SATU unit sahaja: kosong -> penuh, kemudian mula
		# semula untuk unit seterusnya. Batch masih berjalan unit demi unit.
		nilai = clampf(nisbah, 0.0, 1.0) * 100.0
		teks = "%d/%d" % [mini(_unit_selesai + 1, jumlah), jumlah]

	for i in kad_ui.size():
		var bar: ProgressBar = kad_ui[i]["bar_kemajuan"]
		if bar:
			bar.value = nilai if i == resipi_semasa else 0.0
		var label_unit: Label = kad_ui[i]["label_unit"]
		if label_unit:
			label_unit.text = teks if i == resipi_semasa and sedang_lebur else ""
	if _bulatan:
		_bulatan.visible = sedang_lebur
		var teks_bulatan: String = teks if sedang_lebur else "0/%d" % kuantiti_pilihan
		_bulatan.set_kemajuan(clampf(nisbah, 0.0, 1.0) if sedang_lebur else 0.0, teks_bulatan)

# Kosongkan bar kemajuan semua kad (mula/henti unit).
func _kosongkan_bar_kad() -> void:
	for kad in kad_ui:
		var bar: ProgressBar = kad["bar_kemajuan"]
		if bar:
			bar.value = 0.0
		var label_unit: Label = kad["label_unit"]
		if label_unit:
			label_unit.text = ""

# Kawalan dalam setiap kad: baris - n +, teks max, butang Max, butang Craft.
# Kad yang sedang memproses tunjuk bar kemajuan + Cancel dalam tempat Craft.
func _kemas_kawalan_kad(maks_aktif: int) -> void:
	for i in kad_ui.size():
		var kad: Dictionary = kad_ui[i]
		var aktif: bool = i == resipi_semasa
		var kuantiti: int = kuantiti_pilihan if aktif else 1
		var maks_kad: int = _maks_unit_resipi(i) if not sedang_lebur else maks_aktif
		if kad["label_kuantiti"]:
			kad["label_kuantiti"].text = str(kuantiti)
		if kad["label_maks"]:
			kad["label_maks"].text = "max %d" % maks_kad
		if kad["butang_kurang"]:
			kad["butang_kurang"].disabled = sedang_lebur or kuantiti <= 1
		if kad["butang_tambah"]:
			kad["butang_tambah"].disabled = sedang_lebur or kuantiti >= 99
		if kad["butang_maks"]:
			kad["butang_maks"].disabled = sedang_lebur or maks_kad <= 1

		# Satu baris sahaja: semasa memproses, kawalan kuantiti + Max + Craft
		# diganti bar kemajuan + Cancel pada ruang yang sama. Kad tidak meninggi.
		var memproses: bool = sedang_lebur and aktif
		if kad["kuantiti"]:
			kad["kuantiti"].visible = not memproses
		if kad["butang_craft"]:
			kad["butang_craft"].visible = not memproses
			if sedang_lebur:
				kad["butang_craft"].disabled = true
			else:
				kad["butang_craft"].text = "Craft"
				kad["butang_craft"].disabled = (not has_power) or (_maks_unit_resipi(i) <= 0) or REPAIR.rosak(self)
		if kad["baris_craft"]:
			kad["baris_craft"].visible = memproses
		if kad["butang_cancel"]:
			# Semasa menunggu unit semasa siap, butang tunjuk "Cancelling" dan
			# tidak boleh ditekan lagi.
			var menunggu: bool = memproses and _berhenti_selepas_unit
			kad["butang_cancel"].text = "Cancelling" if menunggu else "Cancel"
			kad["butang_cancel"].disabled = menunggu

func _kemas_kini_kad(indeks: int, unit_paparan: int) -> void:
	if indeks < 0 or indeks >= kad_ui.size() or indeks >= senarai_resipi.size():
		return
	var kad: Dictionary = kad_ui[indeks]
	var resipi: Dictionary = senarai_resipi[indeks]
	var bahan: Array = resipi["bahan"]
	var keluaran: Array = resipi["keluaran"]

	# Resipi satu bahan: ikon dan teks di tengah lajur bahan, jadi tiada ruang
	# kosong di tempat bahan kedua. Dua bahan kekal rapat ke kiri.
	var lajur_bahan: BoxContainer = kad.get("wadah_bahan")
	if lajur_bahan != null and lajur_bahan.get_child_count() > 0:
		var baris_bahan: BoxContainer = lajur_bahan.get_child(0) as BoxContainer
		if baris_bahan != null:
			if bahan.size() == 1:
				baris_bahan.alignment = BoxContainer.ALIGNMENT_CENTER
			else:
				baris_bahan.alignment = BoxContainer.ALIGNMENT_BEGIN

	for i in kad["slot_bahan"].size():
		var wadah_bahan: Control = kad["slot_bahan"][i]
		if wadah_bahan == null:
			continue
		if i >= bahan.size():
			wadah_bahan.visible = false
			continue
		wadah_bahan.visible = true
		var data_bahan: Dictionary = bahan[i]
		var ada_bahan: int = _bilangan_sedia(str(data_bahan["id"]))
		var perlu_bahan: int = int(data_bahan["kuantiti"]) * unit_paparan
		_pasang_bahan_ui(kad["ikon_bahan"][i] as TextureRect, kad["label_bahan"][i] as Label,
			data_bahan, ada_bahan, perlu_bahan)

	if kad["ikon_keluaran"] and not keluaran.is_empty():
		var ikon_keluar: Texture2D = _muat_ikon(str(keluaran[0]["ikon"]))
		if ikon_keluar:
			kad["ikon_keluaran"].texture = ikon_keluar
	if kad["nama"]:
		kad["nama"].text = str(resipi["nama"])

# Bina satu baris bahan (ikon + kiraan) dengan saiz dan susunan sama seperti
# nod Bahan1..Bahan3 dalam kad Craft.
func _bina_baris_bahan_ui() -> Dictionary:
	var baris := HBoxContainer.new()
	baris.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris.add_theme_constant_override("separation", 2)
	var ikon := TextureRect.new()
	ikon.custom_minimum_size = Vector2(18, 18)
	ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ikon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ikon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ikon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris.add_child(ikon)
	var label := Label.new()
	label.custom_minimum_size = Vector2(14, 0)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.add_theme_font_size_override("font_size", 8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris.add_child(label)
	return {"baris": baris, "ikon": ikon, "label": label}

# Satu sumber paparan bahan untuk Craft dan Repair: ikon + kiraan perlu/ada,
# merah hanya bila bahan tidak cukup.
func _pasang_bahan_ui(ikon: TextureRect, label: Label, data_bahan: Dictionary,
		ada_bahan: int, perlu_bahan: int) -> void:
	if ikon != null:
		var ikon_data = data_bahan.get("ikon", "")
		var tekstur: Texture2D = null
		if ikon_data is Texture2D:
			tekstur = ikon_data
		elif str(ikon_data) != "":
			tekstur = _muat_ikon(str(ikon_data))
		if tekstur != null:
			ikon.texture = tekstur
	_tulis_bilangan(label, ada_bahan, perlu_bahan)

# Teks bahan tanpa kotak: "perlu/tersedia", cth. "2/1088". Merah bila kurang.
func _tulis_bilangan(label: Label, ada: int, perlu: int) -> void:
	if label == null:
		return
	label.text = "%d/%d" % [perlu, ada]
	label.add_theme_color_override("font_color", WARNA_KURANG if ada < perlu else WARNA_MAKLUMAT)

# ==========================================================
# INVENTORI PERABOT (HASIL CRAFT)
# ==========================================================
# Hasil craft disimpan dahulu di perabot ini, bukan terus ke beg pemain.
# Pemain sentuh ikon hasil untuk ambil barang. Bekas "BekasKotakOutput" sudah
# ada dalam scene dengan saiz tetap, jadi tiada susun atur semula.
func _bina_kotak_output() -> void:
	if menu_ui == null:
		return
	_bekas_output = menu_ui.get_node_or_null("VBoxContainer/BekasKotakOutput") as VBoxContainer
	if _bekas_output == null:
		return
	_jarak_output = menu_ui.get_node_or_null("VBoxContainer/JarakOutput") as Control
	_bina_slot_output()

# Bina baris kotak output ke dalam bekas. Bilangan baris dan bilangan kotak
# setiap baris dikira daripada ruang sebenar; saiz kotak dan jarak kekal.
func _bina_slot_output() -> void:
	if _bekas_output == null or not is_instance_valid(_bekas_output):
		return
	var per_baris: int = KOTAK_SEBARIS
	var jumlah_baris: int = JUMLAH_BARIS_OUTPUT
	for b in jumlah_baris:
		var baris := HBoxContainer.new()
		baris.name = "BarisOutput%d" % b
		baris.add_theme_constant_override("separation", JARAK_SLOT_OUTPUT)
		_bekas_output.add_child(baris)
		_baris_output.append(baris)
		for i in per_baris:
			var indeks: int = b * per_baris + i
			var slot := PanelContainer.new()
			slot.name = "SlotHasil%d" % indeks
			slot.custom_minimum_size = SAIZ_SLOT_OUTPUT
			slot.mouse_filter = Control.MOUSE_FILTER_STOP
			slot.tooltip_text = "Touch to take"
			slot.gui_input.connect(_on_slot_hasil_input.bind(indeks))
			var gaya := StyleBoxFlat.new()
			gaya.bg_color = Color(0.043, 0.10, 0.15, 0.92)
			gaya.border_color = Color(0.36, 0.9, 1, 0.45)
			gaya.set_border_width_all(1)
			gaya.set_corner_radius_all(2)
			slot.add_theme_stylebox_override("panel", gaya)

			var kandungan := Control.new()
			kandungan.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot.add_child(kandungan)

			var ikon := TextureRect.new()
			ikon.name = "IkonHasil"
			ikon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			ikon.offset_left = 1.0
			ikon.offset_top = 1.0
			ikon.offset_right = -1.0
			ikon.offset_bottom = -1.0
			ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ikon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ikon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			kandungan.add_child(ikon)

			var bil := Label.new()
			bil.name = "BilanganHasil"
			bil.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
			bil.offset_left = -20.0
			bil.offset_top = -13.0
			bil.offset_right = -2.0
			bil.offset_bottom = 1.0
			bil.add_theme_font_size_override("font_size", 8)
			bil.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.07, 1))
			bil.add_theme_constant_override("outline_size", 2)
			bil.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			bil.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			bil.mouse_filter = Control.MOUSE_FILTER_IGNORE
			kandungan.add_child(bil)

			# Slot kosong sentiasa kelihatan: ia bersedia menerima bahan atau hasil.
			slot.visible = true
			baris.add_child(slot)
			_hasil_slot.append({"slot": slot, "ikon": ikon, "bil": bil})

# Masukkan satu produk atau bahan ke slot output (stack ikut id). Pulangkan
# false bila semua slot penuh, supaya craft boleh berhenti tanpa kehilangan
# bahan.
func _masukkan_hasil(produk: Dictionary) -> bool:
	var id := str(produk["id"])
	if id.is_empty():
		return false
	var banyak: int = maxi(1, int(produk.get("kuantiti", 1)))
	var sekarang: float = Time.get_unix_time_from_system()
	if not SusunRef.boleh_stack(id):
		if inventori_perabot.size() + banyak > _hasil_slot.size():
			return false
		for i in banyak:
			var satu := {
				"id": id,
				"nama": str(produk["nama"]),
				"ikon": str(produk["ikon"]),
				"scene_path": str(produk.get("scene_path", "")),
				"kuantiti": 1,
			}
			DurabilityRef.siapkan(satu, produk)
			inventori_perabot.append(satu)
		_kemas_kini_hasil()
		return true
	for barang in inventori_perabot:
		if str(barang["id"]) == id:
			barang["kuantiti"] = int(barang["kuantiti"]) + banyak
			StatusPemainRef.tambah_tamat(barang, banyak, [], sekarang, true)
			_kemas_kini_hasil()
			return true
	if inventori_perabot.size() >= _hasil_slot.size():
		return false
	var entri := {
		"id": id,
		"nama": str(produk["nama"]),
		"ikon": str(produk["ikon"]),
		"scene_path": str(produk.get("scene_path", "")),
		"kuantiti": banyak,
	}
	DurabilityRef.siapkan(entri, produk)
	StatusPemainRef.tambah_tamat(entri, banyak, [], sekarang, true)
	inventori_perabot.append(entri)
	_kemas_kini_hasil()
	return true

func _kemas_kini_hasil() -> void:
	if _hasil_slot.is_empty():
		_kemas_status()
		return
	for i in _hasil_slot.size():
		var slot: Control = _hasil_slot[i]["slot"]
		var ikon: TextureRect = _hasil_slot[i]["ikon"]
		var bil: Label = _hasil_slot[i]["bil"]
		# Semua slot kekal kelihatan: kosong = kotak gelap tanpa ikon.
		slot.visible = true
		if i >= inventori_perabot.size():
			ikon.texture = null
			bil.text = ""
			slot.set_meta("id_barang", "")
			continue
		var barang: Dictionary = inventori_perabot[i]
		ikon.texture = _tekstur_ikon_barang(barang)
		bil.text = str(int(barang.get("kuantiti", 0)))
		slot.set_meta("id_barang", str(barang.get("id", "")))
	_kemas_status()

# Satu ketuk pada satu kotak memindahkan isi kotak ITU sahaja ke beg.
# PUNCA BUG: satu ketukan di telefon datang dua kali (sentuhan sebenar +
# tetikus tiruan), jadi kotak yang sama diambil dua kali dan kotak jiran
# turut kosong. Sekarang hanya ketukan sah (KetukanDunia) dan satu tindakan
# bagi setiap bingkai diterima.
func _on_slot_hasil_input(event: InputEvent, indeks: int) -> void:
	if _rangkaian_klien():
		if not KetukanDunia.ketukan_sah(event):
			return
		if not KetukanDunia.mula_tindakan():
			return
		_klien_ambil_hasil(indeks)
		return
	if not KetukanDunia.ketukan_sah(event):
		return
	if not KetukanDunia.mula_tindakan():
		return
	if indeks < 0 or indeks >= _hasil_slot.size():
		return
	# Ambil ikut id barang dalam kotak yang ditekan, bukan ikut nombor kotak:
	# senarai boleh berubah selepas kotak lain diambil.
	var slot: Control = _hasil_slot[indeks]["slot"]
	var id: String = str(slot.get_meta("id_barang", "")) if slot != null else ""
	if id.is_empty():
		return
	var lokasi: int = -1
	for i in inventori_perabot.size():
		if str(inventori_perabot[i].get("id", "")) == id:
			lokasi = i
			break
	if lokasi < 0:
		return
	_ambil_hasil(lokasi)

func _ambil_hasil(indeks: int) -> void:
	if _rangkaian_klien():
		return
	if indeks < 0 or indeks >= inventori_perabot.size():
		return
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	var barang: Dictionary = inventori_perabot[indeks]
	var ikon: Texture2D = _muat_ikon(str(barang.get("ikon", "")))
	var masa_salin: Array = StatusPemainRef.salin_tamat(barang, int(barang.get("kuantiti", 1)))
	for i in int(barang.get("kuantiti", 1)):
		var satu_masa: Array = []
		if i < masa_salin.size():
			satu_masa.append(masa_salin[i])
		inv.tambah_item(DurabilityRef.salin_dura(barang, {
			"id": str(barang["id"]),
			"nama": str(barang["nama"]),
			"ikon": ikon,
			"scene_path": str(barang.get("scene_path", "")),
			"masa_tamat": satu_masa,
		}), true)
	inventori_perabot.remove_at(indeks)
	inv.kemas_kini_selepas_batch()
	_kemas_kini_ui()
	Sfx.mainkan_dapat_item_ui()

# Butang Max: terus set kuantiti ke maksimum yang bahan benarkan.
# ==========================================================
# SISTEM KUASA
# ==========================================================
func set_power_status(status_elektrik: bool, pembekal: Node2D = null) -> void:
	if _rangkaian_klien():
		# Ikut kuasa sebenar dari PowerGrid klien (sama macam singleplayer),
		# bukan paksa true. Server tetap autoriti craft.
		pass
	var pembekal_baru: Node2D = inverter_pembekal
	if status_elektrik:
		pembekal_baru = pembekal
	else:
		if inverter_pembekal == pembekal or pembekal == null:
			pembekal_baru = null
	if has_power == status_elektrik and inverter_pembekal == pembekal_baru:
		return
	has_power = status_elektrik
	inverter_pembekal = pembekal_baru
	if not has_power and sedang_lebur:
		_henti_lebur_kerana_tiada_kuasa()
	_kemas_kini_warna_visual()
	_kemas_kini_ui()

func _henti_lebur_kerana_tiada_kuasa() -> void:
	_henti_batch()

# Hentikan batch semasa (kuasa terputus atau pemain tekan Stop). Bahan untuk
# unit yang sedang dilebur sudah dibayar dan tidak dikembalikan, sama seperti
# kehilangan kuasa.
func _henti_batch() -> void:
	if _rangkaian_klien():
		return
	sedang_lebur = false
	_berhenti_selepas_unit = false
	masa_berlalu = 0.0
	_baki_batch = 0
	_jumlah_batch = 0
	_unit_selesai = 0
	kuantiti_pilihan = 1
	_kosongkan_bar_kad()
	if _bulatan:
		_bulatan.visible = false
		_bulatan.set_kemajuan(0.0, "0/1")
	if sprite:
		sprite.scale = _skala_asal
	if _cahaya:
		_cahaya.visible = false
	_kemas_kini_warna_visual()
	_kemas_kini_ui()
	_kemas_bunyi_craft()

func _kemas_kini_warna_visual() -> void:
	if not sprite:
		return
	if sedang_lebur:
		return # animasi lebur kawal warna
	if player_dekat and KetukanDunia.pemain_berjalan_kaki(self):
		sprite.modulate = Color(0.3, 1.0, 0.3, 1.0)
	elif has_power:
		sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	else:
		sprite.modulate = Color(0.4, 0.4, 0.4, 1.0)

# ==========================================================
# PENDERIA & INPUT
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

func _on_body_entered(body: Node2D) -> void:
	if _pemain_tempatan(body):
		player_dekat = true
		_kemas_kini_warna_visual()

func _on_body_exited(body: Node2D) -> void:
	if _pemain_tempatan(body):
		player_dekat = false
		_kemas_kini_warna_visual()
		if menu_ui:
			var dibuka: bool = menu_ui.visible
			menu_ui.hide()
			if dibuka:
				_bunyi_menu_ditutup_tambahan()
			_kembali_ke_mod_craft()
		_kemas_bunyi_craft()

## Hook bunyi bila menu ditutup selain butang toggle/Close. Lalai tiada bunyi.
func _bunyi_menu_ditutup_tambahan() -> void:
	pass

## Hook bunyi menu dibuka/ditutup. Lalai ikut bunyi relau asal.
func _bunyi_menu_dibuka() -> void:
	Sfx.mainkan("menu_relau", -7.0)

func _bunyi_menu_ditutup() -> void:
	Sfx.mainkan("menu_tutup", -7.0)

func _input(event: InputEvent) -> void:
	# Satu laluan input sahaja: sentuhan sebenar atau tetikus sebenar. Tetikus
	# tiruan daripada sentuhan ditolak, jadi satu ketukan tidak menjadi dua.
	var pos := KetukanDunia.posisi_ketukan(event)
	if pos == Vector2.INF:
		return
	# Konsol hanya boleh diakses bila pemain berjalan kaki, bukan dari dalam kapal.
	if not KetukanDunia.pemain_berjalan_kaki(self):
		return
	if not player_dekat or area_penderia == null:
		return
	# Menu hanya untuk pemain tempatan: abaikan input bila bukan dia.
	if not _pemain_tempatan_ada():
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

## Ada pemain tempatan berdekatan relau ini (dan dia pemain tempatan sahaja).
func _pemain_tempatan_ada() -> bool:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is CharacterBody2D and p.get_meta("local", false) and not p.has_meta("id_jauh"):
			return true
	return NetworkManager.aktif == false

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
	return titik.length() < 24.0

func _on_area_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	var ada_sentuhan = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed)
	if not ada_sentuhan or not player_dekat or not KetukanDunia.pemain_berjalan_kaki(self):
		return
	if not _pemain_tempatan_ada():
		return
	# Satu tindakan bagi setiap bingkai: event kedua bagi ketukan yang sama ditelan.
	if not KetukanDunia.mula_tindakan():
		return
	if menu_ui:
		# Menu yang sedang terbuka akan ditutup: mainkan bunyi tutup generik.
		if menu_ui.visible:
			_bunyi_menu_ditutup()
		menu_ui.visible = not menu_ui.visible
		if not menu_ui.visible:
			_kembali_ke_mod_craft()
		if menu_ui.visible:
			KunciMenuSentuh.kunci(menu_ui)
			_bunyi_menu_dibuka()
			# Minta state terkini daripada server supaya paparan pertama betul.
			if _rangkaian_klien():
				_hantar_tindakan({"aksi": "sync"})
			_kemas_kini_ui()
		_kemas_bunyi_craft()
	get_viewport().set_input_as_handled()

func _kembali_ke_mod_craft() -> void:
	if not _boleh_repair_scrap() or _mod_perabot == "craft":
		return
	if not _dur_proses.is_empty() or sedang_lebur:
		return
	_mod_perabot = "craft"
	_halaman_dur = 0
	_kemas_gaya_mod_perabot()
	if menu_ui != null and menu_ui.visible:
		_kemas_kini_ui()
	else:
		_kemas_mod_perabot()

func _on_butang_tutup_pressed() -> void:
	if menu_ui:
		var dibuka: bool = menu_ui.visible
		menu_ui.hide()
		if dibuka:
			_bunyi_menu_ditutup_tambahan()
		_kembali_ke_mod_craft()
	_kemas_bunyi_craft()

# Kos bina ikut Smelter_Preview.tscn: 6 Basic Iron Ore + 2 Raw Silica.
# Sumber tunggal: server multiplayer juga guna fungsi statik ini.
static func kos_bina_data() -> Array:
	return [
		{"id": "item_0001", "nama": "Basic Iron Ore", "ikon_path": "res://scene/Item/0001BasicIronOre/Image_959.png", "scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn", "jumlah": 6},
		{"id": "item_0003", "nama": "Raw Silica", "ikon_path": "res://scene/Item/0003RawSilica/Image_495.png", "scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn", "jumlah": 2},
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
	# Dalam panel Repair/Scrap, butang yang sama jadi Back ke menu Craft.
	if _mod_perabot != "craft":
		_tukar_mod_perabot("craft")
		return
	# Tanya pengesahan dahulu; bahan baru dipulangkan selepas pemain sahkan.
	DialogSahkan.tanya(self, "DEMOLISH", "Demolish %s?" % nama_stesen, "Demolish", _roboh_sekarang, "Cancel", true)

func _roboh_sekarang() -> void:
	# Multiplayer: hantar permintaan ke server; server yang sahkan dan siar perubahan.
	if NetworkManager.aktif and not NetworkManager.mod_server and bool(get_meta("server_spawned", false)):
		NetworkManager.send({"type": "smelter_demolish", "x": global_position.x, "y": global_position.y})
		return
	# Relau yang rosak dirobohkan tanpa pulangan bahan langsung.
	if not REPAIR.rosak(self):
		BahanBinaan.pulangkan(self)
	# Part 14: barang siap yang tersimpan dalam perabot jatuh sebagai beg.
	if not inventori_perabot.is_empty():
		var _Beg = load("res://scene/level_3/build_system/beg/BegBarang.gd")
		if _Beg != null:
			var _ibu: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
			_Beg.spawn(_ibu, global_position, inventori_perabot.duplicate(true))
		inventori_perabot.clear()
	sedang_lebur = false
	player_dekat = false
	if sprite:
		sprite.modulate = Color.WHITE
		sprite.scale = _skala_asal
	PowerGridRef.nyahdaftar_perabot(self)
	# Bunyi roboh siap yang sama macam nyahbina tile: perabot runtuh berkecai.
	Sfx.mainkan_di("roboh_siap", global_position, -3.0)
	queue_free()

func _exit_tree() -> void:
	Sfx.henti_craft_progres(self)
	PowerGridRef.nyahdaftar_perabot(self)


# Skill: kesan masa dan XP untuk stesen (Smelter / Fabricator / Kitchen).
func _skill_kadar_masa() -> float:
	var sm = get_node_or_null("/root/SkillManager")
	if sm == null:
		return 1.0
	if nama_stesen == "Smelter":
		return float(sm.call("kadar_masa", "smelting_time"))
	if nama_stesen == "Fabricator":
		return float(sm.call("kadar_masa", "fabrication_time"))
	return 1.0

func _skill_beri_unit_selesai() -> void:
	if _rangkaian_klien():
		return
	var sm = get_node_or_null("/root/SkillManager")
	if sm == null:
		return
	var id_hasil: String = ""
	var keluaran: Array = _keluaran_resipi()
	if not keluaran.is_empty() and typeof(keluaran[0]) == TYPE_DICTIONARY:
		id_hasil = str(keluaran[0].get("id", ""))
	sm.call("tambah_aksi", "machine", 1)
	if nama_stesen == "Fabricator":
		sm.call("tambah_aksi", "craft", 1)
	elif nama_stesen == "Kitchen":
		sm.call("tambah_aksi", "cook", 1, "protein_drink" if id_hasil == "item_0012" else "")
	else:
		sm.call("tambah_aksi", "smelt", 1, "iron_ingot" if id_hasil == "item_0009" else "")
