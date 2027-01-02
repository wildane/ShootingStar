extends Control # 💡 KAWALAN PANEL MENU UI SAHAJA!

# ==========================================================
# 🔌 RUTUAN NOD UI (LOCAL UI REFERENCES)
# ==========================================================
@onready var build_button = $HBoxContainer/BuildButton
@onready var items_panel = $HBoxContainer/ItemsPanel

# Mencari inventory menggunakan Unique Name (%)
@onready var inventory_ui: Control = get_node_or_null("%Inventory")

# ==========================================================
# 📊 PEMBOLEH UBAH SISTEM (SYSTEM VARIABLES)
# ==========================================================
const IKON_ROTATE: Texture2D = preload("res://scene/level_3/build_system/icons/icon_build_rotate.png")
const IKON_CANCEL: Texture2D = preload("res://scene/level_3/build_system/icons/icon_build_cancel.png")
const IKON_BEE_HIVE: Texture2D = preload("res://scene/level_3/build_system/BeeHive/BeeHive.svg")
const SKRIP_BUTANG_BINA := preload("res://scene/level_3/build_system/BuildButton.gd")
const ResearchStorageRef := preload("res://scene/level_3/build_system/research_table/ResearchStorage.gd")
const BEE_HIVE_PREVIEW: String = "res://scene/level_3/build_system/BeeHive/BeeHive_Preview.tscn"
const BEE_HIVE_ACTUAL: String = "res://scene/level_3/build_system/BeeHive/BeeHive_Actual.tscn"

var menu_terbuka: bool = false
var _tween_menu: Tween = null
var _sedang_slide: bool = false
var _bekas_bee_hive: VBoxContainer = null

# ==========================================================
# 🚀 PROSES AWALAN (READY FUNCTION)
# ==========================================================
func _ready():
	add_to_group("BuildSystem")
	build_button.pressed.connect(_on_build_button_pressed)

	# Set keadaan awal panel (sembunyi/kosong)
	items_panel.visible = false
	items_panel.modulate.a = 0.0
	items_panel.scale.x = 0.0

	# Nama ringkas di bawah setiap ikon bangunan
	_tambah_label_ikon()
	_kemas_butang_bee_hive()

	# Panel ikon dijadikan overlay (top_level) supaya ia TIDAK memberi
	# tekanan saiz pada baris butang. Tanpa ini, HBoxContainer membesar
	# bila panel dibuka dan butang tukul nampak "turun ke bawah".
	items_panel.top_level = true
	items_panel.pivot_offset = Vector2.ZERO

	# Ikon Rotate dan Cancel duduk sebelah butang bina (tukul).
	_bina_ikon_penempatan()

## Dua ikon placement (Rotate dan Cancel) dalam baris butang bina yang sama.
## Ikon kekal di tempat; PanelPenempatan hanya tunjuk/sembunyi ikon ini.
func _bina_ikon_penempatan() -> void:
	var hbox: Node = build_button.get_parent()
	if hbox == null or hbox.get_node_or_null("ButtonRotate") != null:
		return
	var rotate := _buat_butang_ikon("ButtonRotate", IKON_ROTATE, "Rotate 90 degrees (R)")
	var cancel := _buat_butang_ikon("ButtonCancel", IKON_CANCEL, "Cancel")
	hbox.add_child(rotate)
	hbox.move_child(rotate, build_button.get_index() + 1)
	hbox.add_child(cancel)
	hbox.move_child(cancel, build_button.get_index() + 2)
	rotate.visible = false
	cancel.visible = false

func _buat_butang_ikon(nama: String, ikon: Texture2D, tooltip: String) -> Button:
	var butang := Button.new()
	butang.name = nama
	butang.text = ""
	butang.icon = ikon
	butang.expand_icon = true
	butang.flat = true
	butang.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	butang.tooltip_text = tooltip
	butang.focus_mode = Control.FOCUS_NONE
	butang.custom_minimum_size = Vector2(32, 32)
	return butang

# Nama pendek supaya muat dalam sel 32 px
const NAMA_IKON: Dictionary = {
	"ResearchTableButton": "Research",
	"FabricatorButton": "Fabricator",
	"UpgradeStationButton": "Upgrade",
	"SmelterButton": "Smelter",
	"KitchenTableButton": "Kitchen",
	"SolarModuleButton": "Solar",
	"PowerInverterButton": "Inverter",
	"OxygenDiffuserButton": "Oxygen",
	"ChargingStationButton": "Charger",
	"TurretButton": "Turret",
	"StorageButton": "Storage",
	"SpaceFactoryButton": "Factory",
}

func _tambah_label_ikon() -> void:
	var grid: Node = items_panel.get_node_or_null("MarginContainer/HBoxContainer")
	if grid == null:
		return
	# Setiap butang dibalut dalam VBox + label nama di bawahnya.
	for kanak in grid.get_children():
		if not (kanak is Control):
			continue
		var bekas := VBoxContainer.new()
		bekas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bekas.add_theme_constant_override("separation", 0)
		var idx: int = kanak.get_index()
		grid.add_child(bekas)
		grid.move_child(bekas, idx)
		kanak.reparent(bekas, false)

		var label := Label.new()
		label.text = NAMA_IKON.get(str(kanak.name), "")
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.clip_text = true
		label.custom_minimum_size = Vector2(32, 8)
		label.add_theme_font_size_override("font_size", 5)
		label.add_theme_color_override("font_color", Color(0.86, 0.95, 1.0))
		label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06))
		label.add_theme_constant_override("outline_size", 2)
		bekas.add_child(label)

# ==========================================================
# 📱 KAWALAN PANEL MENU UI (EXPAND / COLLAPSE)
# ==========================================================
## Pemain dalam kapal tidak boleh buka/tutup menu bina (SP dan MP).
func _dalam_kapal_bina() -> bool:
	return KetukanDunia.pemain_dalam_kapal(self)

func _process(_delta: float) -> void:
	_kemas_butang_bee_hive()
	if menu_terbuka and _dalam_kapal_bina():
		tutup_menu_cepat()

## Butang Bee Hive hanya muncul selepas research Bee Hive siap (SP/MP).
func _kemas_butang_bee_hive() -> void:
	var unlocked: bool = ResearchStorageRef.ada_unlock_sesi(ResearchStorageRef.ID_BEE_HIVE)
	if unlocked and not is_instance_valid(_bekas_bee_hive):
		var grid: Node = items_panel.get_node_or_null("MarginContainer/HBoxContainer")
		if grid == null:
			return
		var bekas := VBoxContainer.new()
		bekas.name = "BeeHiveButtonBekas"
		bekas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bekas.add_theme_constant_override("separation", 0)
		var btn := Button.new()
		btn.name = "BeeHiveButton"
		btn.set_script(SKRIP_BUTANG_BINA)
		btn.text = ""
		btn.icon = IKON_BEE_HIVE
		btn.expand_icon = true
		btn.flat = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(32, 32)
		btn.set("PREVIEW", BEE_HIVE_PREVIEW)
		btn.set("ACTUAL", BEE_HIVE_ACTUAL)
		bekas.add_child(btn)
		var label := Label.new()
		label.text = "Bee Hive"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.clip_text = true
		label.custom_minimum_size = Vector2(32, 8)
		label.add_theme_font_size_override("font_size", 5)
		label.add_theme_color_override("font_color", Color(0.86, 0.95, 1.0))
		label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06))
		label.add_theme_constant_override("outline_size", 2)
		bekas.add_child(label)
		grid.add_child(bekas)
		_bekas_bee_hive = bekas
		if menu_terbuka:
			_posisi_panel()
	elif not unlocked and is_instance_valid(_bekas_bee_hive):
		_bekas_bee_hive.queue_free()
		_bekas_bee_hive = null
		if menu_terbuka:
			_posisi_panel()

func _on_build_button_pressed():
	if LapisanPanelUI.ui_dikunci(self):
		tutup_menu_cepat()
		return
	if _dalam_kapal_bina():
		if BuildManager.mod_pembinaan:
			BuildManager.batal_pembinaan()
		tutup_menu_cepat()
		return
	# Telefon tiada klik kanan: butang build ini jadi butang BATAL
	# bila mod pembinaan sedang aktif (semua jenis bangunan).
	if BuildManager.mod_pembinaan:
		BuildManager.batal_pembinaan()
		tutup_menu_cepat()
		return

	menu_terbuka = !menu_terbuka
	if _tween_menu != null and _tween_menu.is_valid():
		_tween_menu.kill()
	_sedang_slide = false
	var tween = create_tween().set_parallel(true)
	_tween_menu = tween
	
	if menu_terbuka:
		_tutup_menu_lain()
		_posisi_panel()
		items_panel.visible = true
		tween.tween_property(items_panel, "scale:x", 1.0, 0.2).set_trans(Tween.TRANS_CUBIC)
		tween.tween_property(items_panel, "modulate:a", 1.0, 0.2)
		build_button.text = ""
	else:
		tutup_menu_cepat()

## Letak panel ikon di kanan butang bina (sebelah ikon tukul). Butang HUD
## kiri sudah diturunkan bawah HUD atas dalam level_3.tscn, jadi panel tidak
## bertindih dengan ikon Weight/HP/tenaga.
func _posisi_panel() -> void:
	var saiz: Vector2 = items_panel.get_combined_minimum_size()
	items_panel.size = saiz if saiz != Vector2.ZERO else Vector2(64, 240)
	items_panel.global_position = build_button.global_position + Vector2(build_button.size.x, 0.0)

func tutup_menu_cepat():
	if _tween_menu != null and _tween_menu.is_valid():
		_tween_menu.kill()
	_sedang_slide = false
	var slide: bool = menu_terbuka and items_panel.visible and BuildManager.mod_pembinaan and not _dalam_kapal_bina()
	menu_terbuka = false
	build_button.text = ""
	if slide:
		# Senarai perabot slide ke kiri untuk tutup bila perabot dipilih.
		_sedang_slide = true
		var x_asal: float = items_panel.global_position.x
		_tween_menu = create_tween().set_parallel(true)
		_tween_menu.tween_property(items_panel, "position:x", x_asal - items_panel.size.x - 8.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_tween_menu.tween_property(items_panel, "modulate:a", 0.0, 0.18)
		_tween_menu.finished.connect(_selesai_slide_kiri)
		return
	items_panel.scale.x = 0.0
	items_panel.modulate.a = 0.0
	items_panel.visible = false

func _selesai_slide_kiri() -> void:
	_sedang_slide = false
	if not is_instance_valid(items_panel):
		return
	items_panel.visible = false
	items_panel.scale.x = 0.0
	items_panel.modulate.a = 0.0
	_posisi_panel()

## Buka semula senarai perabot (dipanggil butang Cancel panel placement).
func buka_semula_senarai() -> void:
	if _dalam_kapal_bina():
		return
	if _tween_menu != null and _tween_menu.is_valid():
		_tween_menu.kill()
	_sedang_slide = false
	menu_terbuka = true
	_tutup_menu_lain()
	_posisi_panel()
	items_panel.visible = true
	items_panel.scale.x = 1.0
	var x_sasaran: float = items_panel.global_position.x
	items_panel.modulate.a = 0.0
	items_panel.position.x = x_sasaran - items_panel.size.x - 8.0
	_tween_menu = create_tween().set_parallel(true)
	_tween_menu.tween_property(items_panel, "position:x", x_sasaran, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween_menu.tween_property(items_panel, "modulate:a", 1.0, 0.18)
	build_button.text = ""

# Tutup menu cepat lain (inventori, pilihan dron) supaya tidak bertindih.
# BuildSystem sendiri anak terus VBoxContainer, sama seperti butang lain.
func _tutup_menu_lain():
	var induk: Node = get_parent()
	if induk == null:
		return
	for nod in induk.get_children():
		if nod == self or not (nod is Node):
			continue
		if nod.has_method("tutup_menu_cepat"):
			nod.tutup_menu_cepat()
		elif nod.has_method("tutup_menu"):
			nod.tutup_menu()

func tutup_inventory_jika_terbuka():
	if inventory_ui and inventory_ui.visible:
		if inventory_ui.has_method("hide_inventory"):
			inventory_ui.hide_inventory()
		else:
			inventory_ui.hide()
