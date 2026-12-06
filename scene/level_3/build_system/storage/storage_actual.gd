extends StaticBody2D

## Storage: perabot simpanan bersaiz 2x2 jubin lantai (4 tile).
##
## Pemain berdiri dekat dan tap peti untuk buka menu simpanan: barang dari beg
## boleh dimasukkan (Store) dan diambil balik (Take). Kandungan disimpan di
## dalam nod ini, jadi bila peti dimusnahkan raider atau dirobohkan pemain,
## semua barang di dalamnya hilang terus - ia bukan peti selamat.

const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")
const DialogSahkan := preload("res://scene/ui/DialogSahkan.gd")
const REPAIR := preload("res://scene/level_3/build_system/RepairStruktur.gd")
const PANEL_REPAIR := preload("res://scene/level_3/build_system/PanelRepair.gd")

## Maksimum jenis barang yang boleh disimpan. Satu slot = satu jenis, bukan
## satu keping: 200 Steel dalam satu slot tetap dikira satu slot.
const SLOT_MAKS: int = 8
## Sela minimum antara dua tap pada perabot (saat).
const SELA_MASA_MINIMUM: float = 0.2
const WARNA_TEKS_REDUP: Color = Color(0.62, 0.78, 0.88, 1.0)
const WARNA_AMARAN: Color = Color(1.0, 0.55, 0.5, 1.0)

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")
@onready var area_penderia: Area2D = get_node_or_null("Area2D")

@onready var menu_ui = get_node_or_null("CanvasLayer/MenuUI")
@onready var label_status = get_node_or_null("CanvasLayer/MenuUI/VBoxContainer/LabelStatus")
@onready var baris_simpanan: VBoxContainer = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/ScrollSimpanan/BarisSimpanan")
@onready var baris_beg: VBoxContainer = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/ScrollBeg/BarisBeg")
@onready var butang_tutup = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/HBoxContainer/ButtonTutup")
@onready var butang_demolish = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/HBoxContainer/ButtonDemolish")

## Kandungan peti: setiap entri {id, nama, ikon, ikon_path, scene_path, kuantiti}.
var simpanan: Array[Dictionary] = []
var player_dekat: bool = false
var masa_ketikan_terakhir: float = 0.0
var _panel_repair = null

func _ready() -> void:
	add_to_group("Furniture")

	if area_penderia:
		area_penderia.input_pickable = true
		area_penderia.body_entered.connect(_on_body_entered)
		area_penderia.body_exited.connect(_on_body_exited)
		area_penderia.input_event.connect(_on_area_input_event)

	if menu_ui:
		menu_ui.hide()
		TemaPerabot.pasang(menu_ui)
	if butang_tutup: butang_tutup.pressed.connect(_on_butang_tutup_pressed)
	if butang_demolish: butang_demolish.pressed.connect(_on_butang_demolish_pressed)

	var inv = get_node_or_null("/root/InventoryManager")
	if inv and inv.has_signal("inventory_dikemaskini"):
		if not inv.inventory_dikemaskini.is_connected(_on_inventori_berubah):
			inv.inventory_dikemaskini.connect(_on_inventori_berubah)

	_bina_panel_repair()
	_kemas_kini_senarai()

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
# 📋 SENARAI SIMPANAN / BEG
# ==========================================================
# Bina semula dua senarai: barang dalam peti (butang Take) dan barang dalam
# beg pemain (butang Store). Hanya dipanggil bila kandungan berubah, bukan
# setiap frame.
func _kemas_kini_senarai() -> void:
	if is_instance_valid(baris_simpanan):
		for anak in baris_simpanan.get_children():
			anak.queue_free()
	if is_instance_valid(baris_beg):
		for anak in baris_beg.get_children():
			anak.queue_free()

	if is_instance_valid(baris_simpanan):
		if simpanan.is_empty():
			baris_simpanan.add_child(_label_kosong("Nothing stored"))
		for entri in simpanan:
			baris_simpanan.add_child(
				_bina_baris(entri, "Take", _ambil.bind(str(entri.get("id", "")))))

	if is_instance_valid(baris_beg):
		var inv = get_node_or_null("/root/InventoryManager")
		var ada_barang: bool = false
		if inv != null:
			for barang in inv.senarai_barang:
				if typeof(barang) != TYPE_DICTIONARY:
					continue
				if int(barang.get("kuantiti", 0)) <= 0:
					continue
				ada_barang = true
				baris_beg.add_child(
					_bina_baris(barang, "Store", _simpan.bind(str(barang.get("id", "")))))
		if not ada_barang:
			baris_beg.add_child(_label_kosong("Backpack is empty"))

	_papar_status()

func _label_kosong(teks: String) -> Label:
	var label := Label.new()
	label.text = teks
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_color", WARNA_TEKS_REDUP)
	return label

# Satu baris barang: ikon, nama, kuantiti dan butang Store / Take.
func _bina_baris(data: Dictionary, teks_butang: String, tindakan: Callable) -> HBoxContainer:
	var baris := HBoxContainer.new()
	baris.add_theme_constant_override("separation", 3)

	var ikon := TextureRect.new()
	ikon.custom_minimum_size = Vector2(12, 12)
	ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tekstur = data.get("ikon")
	if tekstur is Texture2D:
		ikon.texture = tekstur
	baris.add_child(ikon)

	var nama := Label.new()
	nama.text = str(data.get("nama", "Item"))
	nama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nama.clip_text = true
	nama.add_theme_font_size_override("font_size", 8)
	baris.add_child(nama)

	var jumlah := Label.new()
	jumlah.text = "x%d" % int(data.get("kuantiti", 0))
	jumlah.custom_minimum_size = Vector2(30, 0)
	jumlah.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	jumlah.add_theme_font_size_override("font_size", 8)
	jumlah.add_theme_color_override("font_color", WARNA_TEKS_REDUP)
	baris.add_child(jumlah)

	var butang := Button.new()
	butang.text = teks_butang
	butang.focus_mode = Control.FOCUS_NONE
	butang.add_theme_font_size_override("font_size", 8)
	butang.pressed.connect(tindakan)
	baris.add_child(butang)
	return baris

func _papar_status() -> void:
	if not is_instance_valid(label_status):
		return
	label_status.text = "%d / %d slots used" % [simpanan.size(), SLOT_MAKS]
	label_status.modulate = Color(1.0, 1.0, 1.0, 1.0)

# Mesej sementara pada baris status (contoh: peti penuh).
func _status(teks: String, amaran: bool = false) -> void:
	if not is_instance_valid(label_status):
		return
	label_status.text = teks
	label_status.modulate = WARNA_AMARAN if amaran else Color(1.0, 1.0, 1.0, 1.0)

# Entri simpanan untuk satu id barang (null jika belum ada).
func _cari_entri(id: String):
	for entri in simpanan:
		if str(entri.get("id", "")) == id:
			return entri
	return null

# ==========================================================
# 📥 SIMPAN / AMBIL BARANG
# ==========================================================
# Masukkan SEMUA kepingan satu jenis barang dari beg ke dalam peti. Barang
# dalam peti dianggap dipindahkan sepenuhnya: beg tidak menyimpan salinan.
func _simpan(id: String) -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null or id.is_empty():
		return
	var ada: int = int(inv.bilangan_item(id))
	if ada <= 0:
		return

	var entri = _cari_entri(id)
	if entri == null and simpanan.size() >= SLOT_MAKS:
		_status("Storage is full (%d slots)" % SLOT_MAKS, true)
		Sfx.mainkan("rancang_gagal", -7.0)
		return

	# Data barang diambil dari beg supaya ikon dan scene_path boleh disimpan.
	var sumber: Dictionary = {}
	for barang in inv.senarai_barang:
		if typeof(barang) == TYPE_DICTIONARY and str(barang.get("id", "")) == id:
			sumber = barang
			break
	if sumber.is_empty():
		return

	if not inv.tolak_item(id, ada):
		return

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
	entri["kuantiti"] = int(entri.get("kuantiti", 0)) + ada
	Sfx.mainkan("klik", -8.0)
	_kemas_kini_senarai()

# Ambil semula semua kepingan satu jenis barang dari peti ke beg.
func _ambil(id: String) -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	var entri = _cari_entri(id)
	if entri == null:
		return
	var banyak: int = int(entri.get("kuantiti", 0))
	if banyak > 0:
		# tambah_item menambah 1 keping setiap panggilan, jadi diulang.
		for _i in banyak:
			inv.tambah_item({
				"id": id,
				"nama": str(entri.get("nama", "Item")),
				"ikon": entri.get("ikon"),
				"scene_path": str(entri.get("scene_path", "")),
			}, true)
		inv.kemas_kini_selepas_batch()
	simpanan.erase(entri)
	Sfx.mainkan("klik", -8.0)
	_kemas_kini_senarai()

func _laluan_ikon(ikon) -> String:
	if ikon is Texture2D and not ikon.resource_path.is_empty():
		return ikon.resource_path
	return ""

func _on_inventori_berubah() -> void:
	# Beg berubah semasa menu dibuka (item drop, craft): senarai perlu disegarkan.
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
		senarai.append({
			"id": str(entri.get("id", "")),
			"nama": str(entri.get("nama", "")),
			"ikon_path": str(entri.get("ikon_path", "")),
			"scene_path": str(entri.get("scene_path", "")),
			"kuantiti": int(entri.get("kuantiti", 0)),
		})
	return {"simpanan_storan": senarai}

func pakai_data_simpanan_tambahan(data: Dictionary) -> void:
	simpanan.clear()
	for entri in data.get("simpanan_storan", []):
		if typeof(entri) != TYPE_DICTIONARY:
			continue
		var banyak: int = int(entri.get("kuantiti", 0))
		if banyak <= 0:
			continue
		var ikon_path := str(entri.get("ikon_path", ""))
		var scene_path := str(entri.get("scene_path", ""))
		simpanan.append({
			"id": str(entri.get("id", "")),
			"nama": str(entri.get("nama", "")),
			"ikon": _muat_ikon(ikon_path, scene_path),
			"ikon_path": ikon_path,
			"scene_path": scene_path,
			"kuantiti": banyak,
		})
	_kemas_kini_senarai()

# Ikon dipulihkan dari laluan tekstur; kalau tiada, baca semula dari scene item.
func _muat_ikon(ikon_path: String, scene_path: String) -> Texture2D:
	if not ikon_path.is_empty() and ResourceLoader.exists(ikon_path):
		return load(ikon_path) as Texture2D
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return null
	var scene := load(scene_path) as PackedScene
	if scene == null:
		return null
	var item := scene.instantiate()
	if item == null:
		return null
	var ikon = null
	if "ikon_barang" in item:
		ikon = item.get("ikon_barang")
	item.free()
	return ikon as Texture2D

# ==========================================================
# 🧲 PENDERIA PEMAIN & MENU
# ==========================================================
func _on_body_entered(body: Node2D):
	if body is CharacterBody2D:
		player_dekat = true

func _on_body_exited(body: Node2D):
	if body is CharacterBody2D:
		player_dekat = false
		if menu_ui: menu_ui.hide()

# =========================
# Klik mouse pada PC
# =========================
# AstroStateMachine menandakan klik kiri sebagai "handled", jadi physics
# picking Area2D tidak pernah mencetus input_event perabot. _input berjalan
# lebih awal, jadi klik dihantar sebagai sentuhan maya (sama macam perabot lain).
func _input(event: InputEvent) -> void:
	var klik := event as InputEventMouseButton
	if klik == null or not klik.pressed or klik.button_index != MOUSE_BUTTON_LEFT:
		return
	if not player_dekat or area_penderia == null:
		return
	var kawalan := get_viewport().gui_get_hovered_control()
	if kawalan != null and kawalan.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return
	if not _klik_dalam_kawasan(klik.position):
		return
	var sentuhan := InputEventScreenTouch.new()
	sentuhan.index = 0
	sentuhan.position = klik.position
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
	if ada_sentuhan and player_dekat:
		var masa_sekarang = Time.get_ticks_msec() / 1000.0
		if masa_sekarang - masa_ketikan_terakhir < SELA_MASA_MINIMUM: return
		masa_ketikan_terakhir = masa_sekarang
		if menu_ui:
			if menu_ui.visible:
				Sfx.mainkan("menu_tutup", -7.0)
			menu_ui.visible = !menu_ui.visible
			if menu_ui.visible:
				Sfx.mainkan("menu_fabrikasi", -7.0)
				_segarkan_repair()
				_kemas_kini_senarai()
		get_viewport().set_input_as_handled()

func _on_butang_tutup_pressed():
	Sfx.mainkan("menu_tutup", -7.0)
	if menu_ui: menu_ui.hide()

# ==========================================================
# 🔨 ROBOOH
# ==========================================================
# Kos bina sebenar (dipaparkan dalam kad rancangan dan dipulangkan semasa
# Demolish): 4 Steel + 2 Basic Iron Ore.
func kos_bina() -> Array:
	return [
		{"id": "item_0009", "nama": "Steel", "ikon": load("res://scene/Item/0009Steel/Image_steel.png"), "scene_path": "res://scene/Item/0009Steel/Steel.tscn", "diperlukan": 4},
		{"id": "item_0001", "nama": "Basic Iron Ore", "ikon": load("res://scene/Item/0001BasicIronOre/Image_959.png"), "scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn", "diperlukan": 2},
	]

func _on_butang_demolish_pressed() -> void:
	# Amaran jelas: barang di dalam peti hilang bila peti dirobohkan.
	var mesej := "Demolish Storage?"
	if not simpanan.is_empty():
		mesej = "Demolish Storage? All stored items will be lost."
	DialogSahkan.tanya(self, "DEMOLISH", mesej, "Demolish", _roboh_sekarang)

func _roboh_sekarang() -> void:
	# Peti yang rosak dirobohkan tanpa pulangan bahan bina (sama macam
	# perabot lain). Kandungannya sengaja dibuang: ia hilang bersama peti.
	if not REPAIR.rosak(self):
		BahanBinaan.pulangkan(self)
	simpanan.clear()
	player_dekat = false
	if sprite:
		sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	Sfx.mainkan_di("roboh_siap", global_position, -3.0)
	queue_free()
