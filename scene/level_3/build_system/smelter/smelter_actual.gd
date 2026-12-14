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

@onready var menu_ui = get_node_or_null("CanvasLayer/Pusat/MenuUI")
@onready var butang_tutup = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/HBoxContainer/ButtonTutup")
@onready var butang_demolish = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/HBoxContainer/ButtonDemolish")
@onready var label_status = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/Header/LabelStatus")
@onready var butang_lebur = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/ButangCraft")
# Rujukan nod bagi setiap kad resipi (KadSteel, KadAir). Kad yang diklik jadi
# resipi aktif; kad lain hanya tunjuk bahan + kiraan keluaran.
@onready var label_kuantiti = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/BarisKuantiti/LabelKuantiti")
@onready var label_maks = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/BarisKuantiti/LabelMaks")
@onready var butang_kurang = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/BarisKuantiti/ButangKurang")
@onready var butang_tambah = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/BarisKuantiti/ButangTambah")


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

const WARNA_CUKUP := Color(0.5, 0.95, 0.62, 1.0)
const WARNA_KURANG := Color(1.0, 0.44, 0.44, 1.0)
const WARNA_SEDANG := Color(0.72, 0.86, 0.95, 1.0)
const WARNA_MAKLUMAT := Color(0.72, 0.86, 0.95, 1.0)

# Senarai resipi relau. Setiap resipi ada bahan (yang ditolak dari beg untuk
# satu unit) dan keluaran (item yang dimasukkan ke beg setiap unit siap).
var senarai_resipi: Array[Dictionary] = [
	{
		"nama": "Steel",
		"bahan": [
			{"id": "item_0001", "nama": "Basic Iron Ore", "kuantiti": 2, "ikon": LALUAN_BESI},
			{"id": "item_0002", "nama": "Meteorite Ice", "kuantiti": 1, "ikon": LALUAN_AIS},
		],
		"keluaran": [
			{"id": ID_STEEL, "nama": "Steel", "kuantiti": 1, "ikon": IKON_STEEL, "scene_path": LALUAN_STEEL},
		],
	},
	{
		"nama": "Water + Oxygen",
		"bahan": [
			{"id": "item_0002", "nama": "Meteorite Ice", "kuantiti": 5, "ikon": LALUAN_AIS},
		],
		"keluaran": [
			{"id": ID_AIR, "nama": "Bottle of Water", "kuantiti": 1, "ikon": IKON_AIR, "scene_path": LALUAN_AIR},
			{"id": ID_OKSIGEN, "nama": "Oxygen Can", "kuantiti": 1, "ikon": IKON_OKSIGEN, "scene_path": LALUAN_OKSIGEN},
		],
	},
]
var resipi_semasa: int = 0
# Panel baiki di atas senarai resipi (kelihatan hanya bila relau rosak).
var _panel_repair = null
# Ikon dimuatkan sekali sahaja (laluan -> tekstur) dan diguna semula oleh menu,
# iklan terapung dan cincin kemajuan.
var _cache_ikon: Dictionary = {}
var kad_ui: Array[Dictionary] = []
# Kad yang bingkainya terakhir dicat semula (elak bina StyleBox setiap kemas kini).
var _bingkai_resipi: int = -1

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
# Mesej ringkas sementara pada baris status (contoh "Output full").
var _pesan_sementara: String = ""
var _gen_pesan: int = 0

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
# Kotak output besar: satu baris, kira-kira 5 kotak. Saiz kotak dikira
# daripada lebar baris sebenar supaya baris penuh sampai hujung kanan.
const SAIZ_SLOT_MAKS := Vector2(48.0, 40.0)
const SAIZ_SLOT_MIN := Vector2(30.0, 30.0)
const JARAK_SLOT_OUTPUT: int = 3
## Bekas VBox yang memegang baris kotak output.
var _bekas_output: VBoxContainer = null
## Setiap baris ialah satu HBoxContainer berisi kotak output.
var _baris_output: Array = []
var butang_maks: Button = null
# Kawalan halaman kad resipi (kiri/kanan + penanda halaman).
var _butang_sebelum: Button = null
var _butang_seterusnya: Button = null
var _label_halaman: Label = null
# Saiz kotak output yang sedang dipakai, untuk kesan perubahan lebar panel.
var _saiz_slot_semasa: Vector2 = Vector2.ZERO
var _halaman_resipi: int = 0
# Cincin kemajuan di atas relau (ikon item + "1/7")
var _bulatan: Node2D = null
var _tekstur_steel: Texture2D = null

func _ready() -> void:
	add_to_group("Furniture")

	if area_penderia:
		area_penderia.input_pickable = true
		area_penderia.body_entered.connect(_on_body_entered)
		area_penderia.body_exited.connect(_on_body_exited)
		# Laluan input_event Area2D tidak disambung: _input sahaja (satu laluan).

	if menu_ui:
		menu_ui.hide()
		TemaPerabot.pasang(menu_ui)
		# Lebar sebenar baris output hanya diketahui selepas susun atur, jadi
		# bilangan kotak dikira semula setiap kali menu dibuka.
		menu_ui.visibility_changed.connect(_on_menu_keterlihatan)
		# Lebar panel boleh berubah selepas susun atur: kira semula saiz kotak.
		menu_ui.resized.connect(_on_menu_saiz_berubah)

	if butang_tutup: butang_tutup.pressed.connect(_on_butang_tutup_pressed)
	if butang_demolish: butang_demolish.pressed.connect(_on_butang_demolish_pressed)
	if butang_lebur: butang_lebur.pressed.connect(_on_butang_lebur_pressed)
	if butang_kurang: butang_kurang.pressed.connect(_on_kurang_pressed)
	if butang_tambah: butang_tambah.pressed.connect(_on_tambah_pressed)

	if sprite:
		_skala_asal = sprite.scale

	_sedia_kad()
	_pasang_ikon()
	_pasang_gaya_kad()
	_bina_cahaya()
	_bina_bulatan()
	_bina_panel_repair()
	_bina_hasil_perabot()
	_bina_butang_maks()
	_kemas_kini_ui()
	_kemas_kini_warna_visual()

	var inv = get_node_or_null("/root/InventoryManager")
	if inv and inv.has_signal("inventory_dikemaskini"):
		if not inv.inventory_dikemaskini.is_connected(_kemas_kini_ui):
			inv.inventory_dikemaskini.connect(_kemas_kini_ui)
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

	if butang_lebur:
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color(0.24, 0.64, 0.8, 1.0)
		normal.border_color = Color(0.72, 0.98, 1, 1)
		normal.set_border_width_all(1)
		normal.set_corner_radius_all(5)
		normal.set_content_margin_all(4.0)
		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = Color(0.33, 0.78, 0.95, 1.0)
		var pressed := normal.duplicate() as StyleBoxFlat
		pressed.bg_color = Color(0.16, 0.5, 0.65, 1.0)
		var disabled := normal.duplicate() as StyleBoxFlat
		disabled.bg_color = Color(0.09, 0.17, 0.22, 1.0)
		disabled.border_color = Color(0.28, 0.45, 0.53, 0.6)
		var fokus := normal.duplicate() as StyleBoxFlat
		fokus.draw_center = false
		fokus.bg_color = Color(0, 0, 0, 0)
		butang_lebur.add_theme_stylebox_override("normal", normal)
		butang_lebur.add_theme_stylebox_override("hover", hover)
		butang_lebur.add_theme_stylebox_override("pressed", pressed)
		butang_lebur.add_theme_stylebox_override("disabled", disabled)
		butang_lebur.add_theme_stylebox_override("focus", fokus)
		butang_lebur.add_theme_color_override("font_color", Color(0.02, 0.09, 0.13, 1))
		butang_lebur.add_theme_color_override("font_hover_color", Color(0.01, 0.05, 0.08, 1))
		butang_lebur.add_theme_color_override("font_pressed_color", Color(0.75, 0.95, 1, 1))
		butang_lebur.add_theme_color_override("font_disabled_color", Color(0.4, 0.52, 0.6, 1))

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

# Resipi yang sedang dipilih.
func _resipi() -> Dictionary:
	return senarai_resipi[clampi(resipi_semasa, 0, senarai_resipi.size() - 1)]

func _bahan_resipi() -> Array:
	return _resipi()["bahan"]

func _keluaran_resipi() -> Array:
	return _resipi()["keluaran"]

func _nama_keluaran() -> String:
	return str(_keluaran_resipi()[0]["nama"])

# Tukar resipi hanya bila relau menganggur; perubahan ini juga mengemas kini
# ikon bahan/keluaran pada menu.
func _pilih_resipi(indeks: int) -> void:
	if sedang_lebur:
		return
	indeks = clampi(indeks, 0, senarai_resipi.size() - 1)
	_halaman_resipi = indeks
	_kemas_halaman_resipi()
	if indeks == resipi_semasa:
		return
	resipi_semasa = indeks
	kuantiti_pilihan = 1
	_reset_paparan_batch()
	_kemas_kini_ui()

# Cari nod dalam setiap kad resipi sekali sahaja (kad Steel dan kad Water +
# Oxygen dibina dalam scene, bukan dicipta semula setiap kemas kini).
func _sedia_kad() -> void:
	kad_ui = [
		_rujuk_kad("KadSteel"),
		_rujuk_kad("KadAir"),
	]
	for i in kad_ui.size():
		var panel: Control = kad_ui[i]["panel"]
		if panel:
			panel.gui_input.connect(_on_kad_input.bind(i))
	_bina_kawalan_halaman()
	_kemas_halaman_resipi()

# ==========================================================
# HALAMAN KAD RESIPI
# ==========================================================
# Satu kad setiap halaman. Dengan dua resipi, ada dua halaman: 1/2 dan 2/2.
# Resipi yang dipaparkan ialah resipi yang dipilih untuk craft.
func _jumlah_halaman() -> int:
	return maxi(1, kad_ui.size())

func _bina_kawalan_halaman() -> void:
	if menu_ui == null or _label_halaman != null:
		return
	var vbox := menu_ui.get_node_or_null("VBoxContainer")
	var senarai := menu_ui.get_node_or_null("VBoxContainer/SenaraiResipi")
	if vbox == null or senarai == null:
		return
	var baris := HBoxContainer.new()
	baris.name = "HalamanResipi"
	baris.add_theme_constant_override("separation", 3)

	_label_halaman = Label.new()
	_label_halaman.name = "LabelHalaman"
	_label_halaman.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label_halaman.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label_halaman.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label_halaman.add_theme_font_size_override("font_size", 7)
	_label_halaman.text = "1/1"
	baris.add_child(_label_halaman)

	_butang_sebelum = Button.new()
	_butang_sebelum.name = "ButangSebelum"
	_butang_sebelum.custom_minimum_size = Vector2(20, 16)
	_butang_sebelum.add_theme_font_size_override("font_size", 8)
	_butang_sebelum.text = "<"
	_butang_sebelum.tooltip_text = "Previous recipe"
	_butang_sebelum.pressed.connect(_on_halaman_sebelum)
	baris.add_child(_butang_sebelum)

	_butang_seterusnya = Button.new()
	_butang_seterusnya.name = "ButangSeterusnya"
	_butang_seterusnya.custom_minimum_size = Vector2(20, 16)
	_butang_seterusnya.add_theme_font_size_override("font_size", 8)
	_butang_seterusnya.text = ">"
	_butang_seterusnya.tooltip_text = "Next recipe"
	_butang_seterusnya.pressed.connect(_on_halaman_seterusnya)
	baris.add_child(_butang_seterusnya)

	vbox.add_child(baris)
	vbox.move_child(baris, senarai.get_index())

func _on_halaman_sebelum() -> void:
	_tukar_halaman(-1)

func _on_halaman_seterusnya() -> void:
	_tukar_halaman(1)

# Tukar halaman: kad yang dipaparkan terus jadi resipi pilihan.
func _tukar_halaman(langkah: int) -> void:
	if sedang_lebur:
		return
	_halaman_resipi = clampi(_halaman_resipi + langkah, 0, _jumlah_halaman() - 1)
	if _halaman_resipi != resipi_semasa:
		resipi_semasa = _halaman_resipi
		kuantiti_pilihan = 1
		_reset_paparan_batch()
		_bingkai_resipi = -1
	_kemas_halaman_resipi()
	_kemas_kini_ui()

# Hanya kad pada halaman semasa dipaparkan; anak panah dimatikan di hujung.
func _kemas_halaman_resipi() -> void:
	if kad_ui.is_empty():
		return
	_halaman_resipi = clampi(_halaman_resipi, 0, _jumlah_halaman() - 1)
	for i in kad_ui.size():
		var panel: Control = kad_ui[i]["panel"]
		if panel:
			panel.visible = i == _halaman_resipi
	if _label_halaman:
		_label_halaman.text = "%d/%d" % [_halaman_resipi + 1, _jumlah_halaman()]
	if _butang_sebelum:
		_butang_sebelum.disabled = _halaman_resipi <= 0
	if _butang_seterusnya:
		_butang_seterusnya.disabled = _halaman_resipi >= _jumlah_halaman() - 1

func _rujuk_kad(nama_kad: String) -> Dictionary:
	var akar: String = "CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/%s" % nama_kad
	return {
		"panel": get_node_or_null(akar),
		"nama": get_node_or_null(akar + "/HBox/Maklumat/NamaResipi"),
		"slot_bahan": [
			get_node_or_null(akar + "/HBox/Maklumat/Bahan/Bahan1"),
			get_node_or_null(akar + "/HBox/Maklumat/Bahan/Bahan2"),
		],
		"ikon_bahan": [
			get_node_or_null(akar + "/HBox/Maklumat/Bahan/Bahan1/IkonBahan1"),
			get_node_or_null(akar + "/HBox/Maklumat/Bahan/Bahan2/IkonBahan2"),
		],
		"label_bahan": [
			get_node_or_null(akar + "/HBox/Maklumat/Bahan/Bahan1/BilBahan1"),
			get_node_or_null(akar + "/HBox/Maklumat/Bahan/Bahan2/BilBahan2"),
		],
		"slot_keluaran": [
			get_node_or_null(akar + "/HBox/Kiri/IkonBekas/Slot1"),
			get_node_or_null(akar + "/HBox/Kiri/IkonBekas/Slot2"),
		],
		"ikon_keluaran": [
			get_node_or_null(akar + "/HBox/Kiri/IkonBekas/Slot1/IkonKeluaran"),
			get_node_or_null(akar + "/HBox/Kiri/IkonBekas/Slot2/IkonKeluaran2"),
		],
		"label_keluaran": [
			get_node_or_null(akar + "/HBox/Kiri/IkonBekas/Slot1/BilanganDimiliki"),
			get_node_or_null(akar + "/HBox/Kiri/IkonBekas/Slot2/BilanganDimiliki2"),
		],
		"kemajuan": get_node_or_null(akar + "/HBox/Kemajuan"),
	}

func _on_kad_input(event: InputEvent, indeks: int) -> void:
	var klik := event as InputEventMouseButton
	if klik == null or not klik.pressed or klik.button_index != MOUSE_BUTTON_LEFT:
		return
	_pilih_resipi(indeks)

# Gaya kad resipi: kad aktif ada bingkai cyan terang, kad lain malap.
func _gaya_kad(dipilih: bool) -> StyleBoxFlat:
	var gaya := StyleBoxFlat.new()
	gaya.bg_color = Color(0.031, 0.082, 0.13, 0.95) if dipilih else Color(0.024, 0.062, 0.094, 0.9)
	gaya.border_color = Color(0.45, 0.92, 1, 0.95) if dipilih else Color(0.2, 0.4, 0.5, 0.55)
	gaya.set_border_width_all(1)
	gaya.set_corner_radius_all(3)
	gaya.set_content_margin_all(3.0)
	return gaya

func _kemas_bingkai_kad() -> void:
	if _bingkai_resipi == resipi_semasa:
		return
	_bingkai_resipi = resipi_semasa
	for i in kad_ui.size():
		var panel: PanelContainer = kad_ui[i]["panel"]
		if panel:
			panel.add_theme_stylebox_override("panel", _gaya_kad(i == resipi_semasa))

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
func _bilangan_bahan(id_item: String) -> int:
	return BahanBinaan.bilangan_tersedia(self, id_item)

func _bahan_cukup(banyak: int = 1) -> bool:
	for bahan in _bahan_resipi():
		if _bilangan_bahan(bahan["id"]) < int(bahan["kuantiti"]) * banyak:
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
	var maks: int = 99
	for bahan in _bahan_resipi():
		var perlu: int = maxi(1, int(bahan["kuantiti"]))
		maks = mini(maks, int(floor(float(_bilangan_bahan(bahan["id"])) / float(perlu))))
	return maxi(0, maks)

func _on_kurang_pressed() -> void:
	if sedang_lebur:
		return
	kuantiti_pilihan = maxi(1, kuantiti_pilihan - 1)
	_reset_paparan_batch()
	_kemas_kini_ui()

func _on_tambah_pressed() -> void:
	if sedang_lebur:
		return
	kuantiti_pilihan = mini(99, kuantiti_pilihan + 1)
	_reset_paparan_batch()
	_kemas_kini_ui()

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
			inventori_perabot.append(barang.duplicate(true))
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

func _on_butang_lebur_pressed() -> void:
	if sedang_lebur:
		# Butang bertukar jadi Stop semasa batch berjalan: unit yang sedang
		# dilebur dibiarkan siap dulu, batch berhenti selepas itu.
		if _berhenti_selepas_unit:
			return
		_berhenti_selepas_unit = true
		_kemas_kini_ui()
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
	var jenis: Array = []
	for barang in inventori_perabot:
		jenis.append(str(barang.get("id", "")))
	for data in senarai:
		var id: String = str(data["id"])
		if id in jenis:
			continue
		if jenis.size() >= _hasil_slot.size():
			return false
		jenis.append(id)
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
	return true

# Pindahkan bahan untuk `unit` kitaran ke slot output. Beg pemain dahulu,
# kemudian Storage dalam zon bina yang sama. Tiada bahan diambil selepas ini
# sehingga pemain tekan Craft lagi.
func _pindah_bahan_ke_output(unit: int) -> bool:
	if unit <= 0:
		return false
	if not _ada_ruang_untuk(_bahan_resipi()):
		_tunjuk_pesan("Output full")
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
	if not pesan.is_empty():
		_tunjuk_pesan(pesan)
	_kemas_kini_warna_visual()
	_kemas_kini_ui()

# Mesej ringkas pada baris status selama 2.5 saat.
func _tunjuk_pesan(teks: String) -> void:
	_pesan_sementara = teks
	_gen_pesan += 1
	var gen: int = _gen_pesan
	_kemas_kini_ui()
	await get_tree().create_timer(2.5).timeout
	if not is_instance_valid(self) or gen != _gen_pesan:
		return
	_pesan_sementara = ""
	_kemas_kini_ui()

# Animasi relau + kemajuan peleburan.
func _process(delta: float) -> void:
	if not sedang_lebur:
		return
	masa_berlalu += delta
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
	# Bahan kitaran ini sudah ditolak semasa kitaran bermula (_mula_unit).
	# Hasil masuk slot output. Pemain ambilnya dengan sentuh slot.
	for produk in _keluaran_resipi():
		_masukkan_hasil(produk)
	_baki_batch -= 1
	_unit_selesai += 1
	_kosongkan_bar_kad()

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
	var inv = get_node_or_null("/root/InventoryManager")
	if inv:
		inv.kemas_kini_selepas_batch()

# Kemas kini menu: ikon + bilangan bahan, keluaran, status, pilihan kuantiti, butang.
func _kemas_kini_ui() -> void:
	if is_instance_valid(_panel_repair):
		_panel_repair.segarkan()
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

	# Semua kad dikemas kini; kad bukan terpilih papar keperluan satu unit.
	for i in kad_ui.size():
		_kemas_kini_kad(i, unit_paparan if i == resipi_semasa else 1)
	_kemas_bingkai_kad()
	if _bulatan:
		# Cincin di atas relau ikut ikon keluaran resipi yang dipilih.
		_bulatan.tekstur = _muat_ikon(str(_keluaran_resipi()[0]["ikon"]))

	if label_kuantiti:
		# Sama asas dengan paparan bahan: semasa lebur ia bilangan unit yang
		# tinggal, supaya kuantiti × resipi sepadan dengan nombor keperluan.
		label_kuantiti.text = str(unit_paparan)
	if label_maks:
		# Nilai sebenar yang bahan benarkan, bukan 99 tetap.
		label_maks.text = "max %d" % maks
	if butang_kurang:
		butang_kurang.disabled = sedang_lebur or kuantiti_pilihan <= 1
	if butang_tambah:
		butang_tambah.disabled = sedang_lebur or kuantiti_pilihan >= 99
	if butang_maks:
		butang_maks.disabled = sedang_lebur or maks <= 1

	if label_status:
		if not _pesan_sementara.is_empty():
			label_status.text = _pesan_sementara
			label_status.add_theme_color_override("font_color", WARNA_KURANG)
		elif REPAIR.rosak(self):
			label_status.text = "Damaged"
			label_status.add_theme_color_override("font_color", WARNA_KURANG)
		elif not has_power:
			label_status.text = "No power"
			label_status.add_theme_color_override("font_color", WARNA_KURANG)
		elif sedang_lebur:
			label_status.text = "Smelting %d/%d" % [_unit_selesai + 1, maxi(1, _jumlah_batch)]
			label_status.add_theme_color_override("font_color", WARNA_SEDANG)
		elif _bahan_cukup():
			label_status.text = "Ready"
			label_status.add_theme_color_override("font_color", WARNA_CUKUP)
		else:
			# Jangan tunjuk mesej bahan tidak cukup di bahagian status.
			label_status.text = "Idle"
			label_status.add_theme_color_override("font_color", WARNA_MAKLUMAT)

	if butang_lebur:
		if sedang_lebur:
			butang_lebur.text = "Stopping" if _berhenti_selepas_unit else "Stop"
			butang_lebur.disabled = _berhenti_selepas_unit
		else:
			butang_lebur.text = "Craft"
			butang_lebur.disabled = (not has_power) or (not _bahan_cukup()) or REPAIR.rosak(self)

	_kemas_progres()
	_kemas_kini_hasil()

# Cincin kemajuan di kanan kad: penuh untuk SATU unit, kemudian mula semula.
# Cincin hanya wujud secara visual semasa relau melebur; kad menganggur tiada
# cincin (teks kosong = lukis tiada apa-apa).
func _kemas_progres(nisbah: float = 0.0) -> void:
	var jumlah: int = maxi(1, _jumlah_batch if _jumlah_batch > 0 else kuantiti_pilihan)
	var teks: String = ""
	var nilai: float = 0.0
	if sedang_lebur:
		teks = "%d/%d" % [mini(_unit_selesai + 1, jumlah), jumlah]
		nilai = clampf(nisbah, 0.0, 1.0)

	# Hanya kad aktif tunjuk cincin, dan hanya semasa melebur.
	for i in kad_ui.size():
		var cincin = kad_ui[i]["kemajuan"]
		if cincin:
			if i == resipi_semasa:
				cincin.set_kemajuan(nilai, teks)
			else:
				cincin.set_kemajuan(0.0, "")
	if _bulatan:
		_bulatan.visible = sedang_lebur
		var teks_bulatan: String = teks if sedang_lebur else "0/%d" % kuantiti_pilihan
		_bulatan.set_kemajuan(nilai, teks_bulatan)

# Kosongkan cincin kemajuan semua kad (mula/henti unit).
func _kosongkan_bar_kad() -> void:
	for kad in kad_ui:
		var cincin = kad["kemajuan"]
		if cincin:
			cincin.set_kemajuan(0.0, "")

func _kemas_kini_kad(indeks: int, unit_paparan: int) -> void:
	if indeks < 0 or indeks >= kad_ui.size() or indeks >= senarai_resipi.size():
		return
	var kad: Dictionary = kad_ui[indeks]
	var resipi: Dictionary = senarai_resipi[indeks]
	var bahan: Array = resipi["bahan"]
	var keluaran: Array = resipi["keluaran"]

	for i in kad["slot_bahan"].size():
		var wadah_bahan: Control = kad["slot_bahan"][i]
		if wadah_bahan == null:
			continue
		if i >= bahan.size():
			wadah_bahan.visible = false
			continue
		wadah_bahan.visible = true
		var data_bahan: Dictionary = bahan[i]
		var ikon: Texture2D = _muat_ikon(str(data_bahan["ikon"]))
		if ikon and kad["ikon_bahan"][i]:
			kad["ikon_bahan"][i].texture = ikon
		_tulis_bilangan(
			kad["label_bahan"][i],
			_bilangan_bahan(str(data_bahan["id"])) + _bilangan_output(str(data_bahan["id"])),
			int(data_bahan["kuantiti"]) * unit_paparan,
			indeks == resipi_semasa
		)

	for i in kad["slot_keluaran"].size():
		var wadah_keluar: Control = kad["slot_keluaran"][i]
		if wadah_keluar == null:
			continue
		if i >= keluaran.size():
			wadah_keluar.visible = false
			continue
		wadah_keluar.visible = true
		var data_keluaran: Dictionary = keluaran[i]
		var ikon_keluar: Texture2D = _muat_ikon(str(data_keluaran["ikon"]))
		if ikon_keluar and kad["ikon_keluaran"][i]:
			kad["ikon_keluaran"][i].texture = ikon_keluar
		if kad["label_keluaran"][i]:
			kad["label_keluaran"][i].text = str(_bilangan_dalam_beg(str(data_keluaran["id"])))

	if kad["nama"]:
		kad["nama"].text = str(resipi["nama"])

func _tulis_bilangan(label: Label, ada: int, perlu: int, aktif: bool = true) -> void:
	if label == null:
		return
	# Format "perlu/dimiliki", cth. "5/352": keperluan unit yang dipilih dan
	# jumlah bahan yang ada dalam beg.
	label.text = "%d/%d" % [perlu, ada]
	if aktif and sedang_lebur:
		label.add_theme_color_override("font_color", WARNA_SEDANG)
	elif ada >= perlu:
		label.add_theme_color_override("font_color", WARNA_CUKUP)
	else:
		label.add_theme_color_override("font_color", WARNA_KURANG)

# ==========================================================
# INVENTORI PERABOT (HASIL CRAFT)
# ==========================================================
# Bilangan kotak output yang muat dalam lebar baris. Saiz kotak dan jarak
# kekal; hanya bilangan kotak berubah supaya baris penuh sampai hujung kanan.
func _lebar_baris_output() -> float:
	var lebar: float = 0.0
	if menu_ui != null:
		var vbox := menu_ui.get_node_or_null("VBoxContainer")
		if vbox != null:
			lebar = vbox.size.x
	if lebar <= 0.0 and menu_ui != null:
		var bingkai := menu_ui.get_theme_stylebox("panel", "PanelContainer") as StyleBox
		var jidar: float = 8.0
		if bingkai != null:
			jidar = bingkai.get_content_margin(SIDE_LEFT) + bingkai.get_content_margin(SIDE_RIGHT)
		lebar = menu_ui.size.x - jidar
	if lebar <= 0.0:
		lebar = 256.0
	return lebar

# Lima kotak setiap baris, dua baris (10 kotak). Semua kotak sentiasa
# kelihatan, termasuk kotak kosong.
const JUMLAH_BARIS_OUTPUT: int = 2
const KOTAK_SEBARIS: int = 5

func _slot_sebaris() -> int:
	return KOTAK_SEBARIS

# Saiz satu kotak besar: lebar dibahagi sama rata dalam satu baris.
func _saiz_slot_output() -> Vector2:
	var bil: int = _slot_sebaris()
	var lebar: float = _lebar_baris_output() - float(JARAK_SLOT_OUTPUT) * float(bil - 1)
	var lebar_slot: float = floor(maxf(lebar, float(bil)) / float(bil))
	return Vector2(clampf(lebar_slot, SAIZ_SLOT_MIN.x, SAIZ_SLOT_MAKS.x), SAIZ_SLOT_MAKS.y)

func _jumlah_slot_output() -> int:
	return JUMLAH_BARIS_OUTPUT * _slot_sebaris()

func _on_menu_saiz_berubah() -> void:
	call_deferred("_kemas_bilangan_slot_output")

# Menu dibuka atau ditutup: susun semula bilangan kotak output.
func _on_menu_keterlihatan() -> void:
	if menu_ui != null and menu_ui.visible:
		_kemas_slot_selepas_susun()

# Saiz sebenar panel hanya diketahui selepas susun atur selesai, jadi tunggu
# dua bingkai sebelum kira saiz kotak output.
func _kemas_slot_selepas_susun() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(self) or menu_ui == null or not menu_ui.visible:
		return
	_kemas_bilangan_slot_output()

# Semak semula bilangan kotak selepas susun atur (saiz panel boleh berubah).
func _kemas_bilangan_slot_output() -> void:
	if _bekas_output == null or not is_instance_valid(_bekas_output):
		return
	if not _bekas_output.is_inside_tree():
		return
	if _jumlah_slot_output() == _hasil_slot.size() \
		and _saiz_slot_output().is_equal_approx(_saiz_slot_semasa):
		return
	# Bina semula baris: data inventori_perabot kekal.
	for baris in _baris_output:
		if is_instance_valid(baris):
			_bekas_output.remove_child(baris)
			baris.queue_free()
	_baris_output.clear()
	_hasil_slot.clear()
	_bina_slot_output()

# Hasil craft disimpan dahulu di perabot ini, bukan terus ke beg pemain.
# Pemain sentuh ikon hasil untuk ambil barang.
func _bina_hasil_perabot() -> void:
	if menu_ui == null:
		return
	var vbox := menu_ui.get_node_or_null("VBoxContainer")
	if vbox == null:
		return
	# Bekas menegak: setiap baris ialah HBox kotak output. Ia mengisi ruang
	# yang tinggal dalam panel, jadi bilangan baris ikut ruang sebenar.
	var bekas := VBoxContainer.new()
	bekas.name = "HasilPerabot"
	bekas.add_theme_constant_override("separation", JARAK_SLOT_OUTPUT)
	# Ruang lebihan diberi kepada bekas ini, dan kotak disusun ke BAWAH:
	# kotak output duduk betul-betul di atas baris butang kuantiti/Max.
	bekas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bekas.alignment = BoxContainer.ALIGNMENT_END
	_bekas_output = bekas
	_bina_slot_output()
	vbox.add_child(bekas)
	var senarai := vbox.get_node_or_null("SenaraiResipi")
	if senarai:
		vbox.move_child(bekas, senarai.get_index() + 1)
	# Lebar dan tinggi sebenar hanya diketahui selepas susun atur: kira semula
	# bilangan kotak supaya ruang terisi penuh.
	call_deferred("_kemas_bilangan_slot_output")

# Bina baris kotak output ke dalam bekas. Bilangan baris dan bilangan kotak
# setiap baris dikira daripada ruang sebenar; saiz kotak dan jarak kekal.
func _bina_slot_output() -> void:
	if _bekas_output == null or not is_instance_valid(_bekas_output):
		return
	var per_baris: int = _slot_sebaris()
	var saiz_slot: Vector2 = _saiz_slot_output()
	_saiz_slot_semasa = saiz_slot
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
			slot.custom_minimum_size = saiz_slot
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
	for barang in inventori_perabot:
		if str(barang["id"]) == id:
			barang["kuantiti"] = int(barang["kuantiti"]) + banyak
			_kemas_kini_hasil()
			return true
	if inventori_perabot.size() >= _hasil_slot.size():
		return false
	inventori_perabot.append({
		"id": id,
		"nama": str(produk["nama"]),
		"ikon": str(produk["ikon"]),
		"scene_path": str(produk.get("scene_path", "")),
		"kuantiti": banyak,
	})
	_kemas_kini_hasil()
	return true

func _kemas_kini_hasil() -> void:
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
		ikon.texture = _muat_ikon(str(barang.get("ikon", "")))
		bil.text = str(int(barang.get("kuantiti", 0)))
		slot.set_meta("id_barang", str(barang.get("id", "")))

# Satu ketuk pada satu kotak memindahkan isi kotak ITU sahaja ke beg.
# PUNCA BUG: satu ketukan di telefon datang dua kali (sentuhan sebenar +
# tetikus tiruan), jadi kotak yang sama diambil dua kali dan kotak jiran
# turut kosong. Sekarang hanya ketukan sah (KetukanDunia) dan satu tindakan
# bagi setiap bingkai diterima.
func _on_slot_hasil_input(event: InputEvent, indeks: int) -> void:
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
	if indeks < 0 or indeks >= inventori_perabot.size():
		return
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	var barang: Dictionary = inventori_perabot[indeks]
	var ikon: Texture2D = _muat_ikon(str(barang.get("ikon", "")))
	for _i in int(barang.get("kuantiti", 1)):
		inv.tambah_item({
			"id": str(barang["id"]),
			"nama": str(barang["nama"]),
			"ikon": ikon,
			"scene_path": str(barang.get("scene_path", "")),
		}, true)
	inventori_perabot.remove_at(indeks)
	inv.kemas_kini_selepas_batch()
	_kemas_kini_ui()

# Butang Max: terus set kuantiti ke maksimum yang bahan benarkan.
func _bina_butang_maks() -> void:
	if menu_ui == null:
		return
	var baris := menu_ui.get_node_or_null("VBoxContainer/BarisKuantiti")
	if baris == null:
		return
	butang_maks = Button.new()
	butang_maks.name = "ButangMaks"
	butang_maks.custom_minimum_size = Vector2(26, 18)
	butang_maks.add_theme_font_size_override("font_size", 7)
	butang_maks.text = "Max"
	butang_maks.pressed.connect(_on_maks_pressed)
	baris.add_child(butang_maks)

func _on_maks_pressed() -> void:
	if sedang_lebur:
		return
	# Max = kitaran paling banyak yang bahan benarkan ketika ini.
	kuantiti_pilihan = clampi(_maks_unit(), 1, 99)
	_reset_paparan_batch()
	_kemas_kini_ui()

# ==========================================================
# SISTEM KUASA
# ==========================================================
func set_power_status(status_elektrik: bool, pembekal: Node2D = null) -> void:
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

func _kemas_kini_warna_visual() -> void:
	if not sprite:
		return
	if sedang_lebur:
		return # animasi lebur kawal warna
	if player_dekat:
		sprite.modulate = Color(0.3, 1.0, 0.3, 1.0)
	elif has_power:
		sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	else:
		sprite.modulate = Color(0.4, 0.4, 0.4, 1.0)

# ==========================================================
# PENDERIA & INPUT
# ==========================================================
func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D:
		player_dekat = true
		_kemas_kini_warna_visual()

func _on_body_exited(body: Node2D) -> void:
	if body is CharacterBody2D:
		player_dekat = false
		_kemas_kini_warna_visual()
		if menu_ui:
			menu_ui.hide()

func _input(event: InputEvent) -> void:
	# Satu laluan input sahaja: sentuhan sebenar atau tetikus sebenar. Tetikus
	# tiruan daripada sentuhan ditolak, jadi satu ketukan tidak menjadi dua.
	var pos := KetukanDunia.posisi_ketukan(event)
	if pos == Vector2.INF:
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
	return titik.length() < 24.0

func _on_area_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	var ada_sentuhan = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed)
	if not ada_sentuhan or not player_dekat:
		return
	# Satu tindakan bagi setiap bingkai: event kedua bagi ketukan yang sama ditelan.
	if not KetukanDunia.mula_tindakan():
		return
	if menu_ui:
		# Menu yang sedang terbuka akan ditutup: mainkan bunyi tutup generik.
		if menu_ui.visible:
			Sfx.mainkan("menu_tutup", -7.0)
		menu_ui.visible = not menu_ui.visible
		if menu_ui.visible:
			KunciMenuSentuh.kunci(menu_ui)
			Sfx.mainkan("menu_relau", -7.0)
			_kemas_bilangan_slot_output()
			_kemas_kini_ui()
	get_viewport().set_input_as_handled()

func _on_butang_tutup_pressed() -> void:
	Sfx.mainkan("menu_tutup", -7.0)
	if menu_ui:
		menu_ui.hide()

# Kos bina ikut Smelter_Preview.tscn: 6 Basic Iron Ore + 2 Raw Silica.
func kos_bina() -> Array:
	return [
		{"id": "item_0001", "nama": "Basic Iron Ore", "ikon": load("res://scene/Item/0001BasicIronOre/Image_959.png"), "scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn", "diperlukan": 6},
		{"id": "item_0003", "nama": "Raw Silica", "ikon": load("res://scene/Item/0003RawSilica/Image_495.png"), "scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn", "diperlukan": 2},
	]

func _on_butang_demolish_pressed() -> void:
	# Tanya pengesahan dahulu; bahan baru dipulangkan selepas pemain sahkan.
	DialogSahkan.tanya(self, "DEMOLISH", "Demolish Smelter?", "Demolish", _roboh_sekarang)

func _roboh_sekarang() -> void:
	# Relau yang rosak dirobohkan tanpa pulangan bahan langsung.
	if not REPAIR.rosak(self):
		BahanBinaan.pulangkan(self)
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
	PowerGridRef.nyahdaftar_perabot(self)
