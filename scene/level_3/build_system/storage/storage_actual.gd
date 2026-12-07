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
## Kandungan disimpan di dalam nod ini, jadi bila peti dimusnahkan raider atau
## dirobohkan pemain, semua barang di dalamnya hilang terus - ia bukan peti
## selamat.

const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")
const DialogSahkan := preload("res://scene/ui/DialogSahkan.gd")
const REPAIR := preload("res://scene/level_3/build_system/RepairStruktur.gd")
const PANEL_REPAIR := preload("res://scene/level_3/build_system/PanelRepair.gd")

## Grid slot: saiz satu slot, jarak ikon dari tepi slot dan bilangan kolum.
const UKURAN_SLOT: Vector2 = Vector2(30, 30)
const JIDAR_IKON: int = 6
const KOLUM_GRID: int = 4
## Bilangan slot minimum supaya grid nampak penuh walaupun peti kosong.
const SLOT_MINIMUM: int = 8
## Sela masa maksimum antara dua tap pada slot yang sama (saat).
const SELA_DOUBLE_TAP: float = 0.35
## Jarak jari/tetikus mesti bergerak sebelum ia dikira seretan (piksel).
const JARAK_SERET: float = 12.0
## Sela minimum antara dua tap pada perabot (saat).
const SELA_MASA_MINIMUM: float = 0.2
const WARNA_SLOT: Color = Color(0.054, 0.145, 0.211, 0.8)
const WARNA_BINGKAI_SLOT: Color = Color(0.36, 0.9, 1, 0.35)
const TEKS_KETERANGAN_KOSONG: String = "Tap a slot for details."

## Satu slot grid yang berisi barang. Tiada butang: semua tindakan melalui tap
## dan seretan yang dikesan oleh storage_actual.gd.
class SlotGrid extends PanelContainer:
	var data: Dictionary = {}
	var dari_simpanan: bool = false


@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")
@onready var area_penderia: Area2D = get_node_or_null("Area2D")

@onready var menu_ui = get_node_or_null("CanvasLayer/MenuUI")
@onready var label_status = get_node_or_null("CanvasLayer/MenuUI/VBoxContainer/LabelStatus")
@onready var label_keterangan = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/LabelKeterangan")
@onready var center_simpanan: HBoxContainer = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/ScrollSimpanan/CenterSimpanan")
@onready var center_beg: HBoxContainer = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/ScrollBeg/CenterBeg")
@onready var butang_tutup = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/HBoxContainer/ButtonTutup")
@onready var butang_demolish = get_node_or_null(
	"CanvasLayer/MenuUI/VBoxContainer/HBoxContainer/ButtonDemolish")

## Grid dibina dalam kod supaya isinya mudah dibina semula.
var grid_simpanan: GridContainer = null
var grid_beg: GridContainer = null
## Kandungan peti: setiap entri {id, nama, ikon, ikon_path, scene_path, kuantiti}.
var simpanan: Array[Dictionary] = []
var player_dekat: bool = false
var masa_ketikan_terakhir: float = 0.0
var _panel_repair = null
## Keadaan tap/seret semasa pada slot.
var _slot_ditekan = null
var _titik_mula: Vector2 = Vector2.ZERO
var _seret_aktif: bool = false
var _slot_tap_terakhir = null
var _masa_tap_terakhir: float = 0.0
## Elak grid dibina semula berulang kali semasa satu pemindahan barang.
var _dalam_pindah: bool = false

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

	_bina_grid()
	_bina_panel_repair()
	_kemas_kini_senarai()

# Grid slot dibina sekali di sini; isinya dibina semula bila kandungan berubah.
func _bina_grid() -> void:
	if center_simpanan != null and grid_simpanan == null:
		grid_simpanan = _cipta_grid()
		center_simpanan.add_child(grid_simpanan)
	if center_beg != null and grid_beg == null:
		grid_beg = _cipta_grid()
		center_beg.add_child(grid_beg)

func _cipta_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = KOLUM_GRID
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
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
# Slot kosong pelengkap ditambah supaya setiap baris grid penuh.
func _kemas_kini_senarai() -> void:
	# Slot lama dibuang serta-merta: objeknya tidak sah selepas ini, jadi
	# keadaan tap/seret perlu direset.
	_slot_ditekan = null
	_slot_tap_terakhir = null
	_seret_aktif = false
	for grid in [grid_simpanan, grid_beg]:
		if is_instance_valid(grid):
			for anak in grid.get_children():
				grid.remove_child(anak)
				anak.queue_free()

	if is_instance_valid(grid_simpanan):
		for entri in simpanan:
			grid_simpanan.add_child(_bina_slot(entri, true))
		for _i in _bilangan_slot_kosong(simpanan.size()):
			grid_simpanan.add_child(_bina_slot_kosong())

	if is_instance_valid(grid_beg):
		var inv = get_node_or_null("/root/InventoryManager")
		var bilangan: int = 0
		if inv != null:
			for barang in inv.senarai_barang:
				if typeof(barang) != TYPE_DICTIONARY:
					continue
				if int(barang.get("kuantiti", 0)) <= 0:
					continue
				grid_beg.add_child(_bina_slot(barang, false))
				bilangan += 1
		for _i in _bilangan_slot_kosong(bilangan):
			grid_beg.add_child(_bina_slot_kosong())

	_papar_status()

# Bilangan slot kosong supaya grid ada sekurang-kurangnya SLOT_MINIMUM slot
# dan setiap baris penuh.
func _bilangan_slot_kosong(terisi: int) -> int:
	var jumlah: int = maxi(terisi, SLOT_MINIMUM)
	var baki: int = jumlah % KOLUM_GRID
	if baki != 0:
		jumlah += KOLUM_GRID - baki
	return jumlah - terisi

# Satu slot grid: ikon kecil di tengah dan jumlah di penjuru bawah kanan.
func _bina_slot(data: Dictionary, dari_simpanan: bool) -> SlotGrid:
	var slot := SlotGrid.new()
	slot.data = data
	slot.dari_simpanan = dari_simpanan
	_hiaskan_slot(slot)

	var jidar := MarginContainer.new()
	jidar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for sisi in ["left", "top", "right", "bottom"]:
		jidar.add_theme_constant_override("margin_" + sisi, JIDAR_IKON)
	var ikon := TextureRect.new()
	ikon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tekstur = data.get("ikon")
	if tekstur is Texture2D:
		ikon.texture = tekstur
	jidar.add_child(ikon)
	slot.add_child(jidar)

	var jumlah := Label.new()
	jumlah.text = str(int(data.get("kuantiti", 0)))
	jumlah.mouse_filter = Control.MOUSE_FILTER_IGNORE
	jumlah.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	jumlah.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	jumlah.add_theme_font_size_override("font_size", 8)
	jumlah.add_theme_color_override("font_outline_color", Color.BLACK)
	jumlah.add_theme_constant_override("outline_size", 4)
	slot.add_child(jumlah)

	slot.tooltip_text = str(data.get("nama", "Item"))
	slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slot.gui_input.connect(_on_slot_gui_input.bind(slot))
	return slot

# Slot kosong: kotak gelap berbempel cyan, tiada tindakan.
func _bina_slot_kosong() -> SlotGrid:
	var slot := SlotGrid.new()
	_hiaskan_slot(slot)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return slot

func _hiaskan_slot(slot: SlotGrid) -> void:
	slot.custom_minimum_size = UKURAN_SLOT
	var gaya := StyleBoxFlat.new()
	gaya.bg_color = WARNA_SLOT
	gaya.border_color = WARNA_BINGKAI_SLOT
	gaya.set_border_width_all(1)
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
	_slot_ditekan = slot
	_titik_mula = slot.get_global_transform() * event.position
	_seret_aktif = false

# Tap didaftar pada lepas: tap kedua cepat pada slot sama = pindah 1 keping.
func _selesai_tekan(pos: Vector2) -> void:
	var slot = _slot_ditekan
	var seret: bool = _seret_aktif
	_slot_ditekan = null
	_seret_aktif = false
	if not is_instance_valid(slot):
		return

	if seret:
		if grid_simpanan.get_global_rect().has_point(pos):
			if not slot.dari_simpanan:
				_simpan(str(slot.data.get("id", "")))
		elif grid_beg.get_global_rect().has_point(pos):
			if slot.dari_simpanan:
				_ambil(str(slot.data.get("id", "")))
		return

	var masa := Time.get_ticks_msec() / 1000.0
	if _slot_tap_terakhir == slot and masa - _masa_tap_terakhir <= SELA_DOUBLE_TAP:
		_slot_tap_terakhir = null
		_masa_tap_terakhir = 0.0
		_pindah_satu(slot.data, slot.dari_simpanan)
		return
	_slot_tap_terakhir = slot
	_masa_tap_terakhir = masa
	_papar_keterangan(slot.data, slot.dari_simpanan)

func _papar_keterangan(data: Dictionary, dari_simpanan: bool) -> void:
	if not is_instance_valid(label_keterangan):
		return
	label_keterangan.text = "Name: %s\nID: %s\nAmount: %d units\nLocation: %s" % [
		str(data.get("nama", "Item")),
		str(data.get("id", "-")),
		int(data.get("kuantiti", 0)),
		"Storage" if dari_simpanan else "Backpack",
	]

func _papar_status() -> void:
	if not is_instance_valid(label_status):
		return
	label_status.text = "%d kinds stored" % simpanan.size()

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
func _pindah_satu(data: Dictionary, dari_simpanan: bool) -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	var id := str(data.get("id", ""))
	if inv == null or id.is_empty():
		return

	_dalam_pindah = true
	if dari_simpanan:
		var entri = _cari_entri(id)
		if entri == null:
			_dalam_pindah = false
			return
		inv.tambah_item({
			"id": id,
			"nama": str(entri.get("nama", "Item")),
			"ikon": entri.get("ikon"),
			"scene_path": str(entri.get("scene_path", "")),
		}, true)
		entri.set("kuantiti", int(entri.get("kuantiti", 0)) - 1)
		if int(entri.get("kuantiti", 0)) <= 0:
			simpanan.erase(entri)
		inv.kemas_kini_selepas_batch()
	else:
		if not inv.tolak_item(id, 1):
			_dalam_pindah = false
			return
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
	_dalam_pindah = false

	if is_instance_valid(label_keterangan):
		label_keterangan.text = TEKS_KETERANGAN_KOSONG
	Sfx.mainkan("klik", -8.0)
	_kemas_kini_senarai()

# Masukkan SEMUA kepingan satu jenis barang dari beg ke dalam peti (seret
# stack). Barang dalam peti dianggap dipindahkan sepenuhnya: beg tidak
# menyimpan salinan.
func _simpan(id: String) -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null or id.is_empty():
		return
	var ada: int = int(inv.bilangan_item(id))
	if ada <= 0:
		return

	# Data barang diambil dari beg supaya ikon dan scene_path boleh disimpan.
	var sumber: Dictionary = {}
	for barang in inv.senarai_barang:
		if typeof(barang) == TYPE_DICTIONARY and str(barang.get("id", "")) == id:
			sumber = barang
			break
	if sumber.is_empty():
		return

	_dalam_pindah = true
	if not inv.tolak_item(id, ada):
		_dalam_pindah = false
		return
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
	entri.set("kuantiti", int(entri.get("kuantiti", 0)) + ada)
	_dalam_pindah = false
	Sfx.mainkan("klik", -8.0)
	_kemas_kini_senarai()

# Ambil semula SEMUA kepingan satu jenis barang dari peti ke beg (seret stack).
func _ambil(id: String) -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	var entri = _cari_entri(id)
	if entri == null:
		return
	var banyak: int = int(entri.get("kuantiti", 0))
	_dalam_pindah = true
	# tambah_item menambah 1 keping setiap panggilan, jadi diulang.
	for _i in banyak:
		inv.tambah_item({
			"id": id,
			"nama": str(entri.get("nama", "Item")),
			"ikon": entri.get("ikon"),
			"scene_path": str(entri.get("scene_path", "")),
		}, true)
	if banyak > 0:
		inv.kemas_kini_selepas_batch()
	simpanan.erase(entri)
	_dalam_pindah = false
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
		_slot_ditekan = null
		_seret_aktif = false
		if menu_ui: menu_ui.hide()

# ==========================================================
# 🖱️ INPUT: SERETAN SLOT DAN KLIK PERABOT
# ==========================================================
# _input berjalan sebelum GUI, jadi gerakan dan lepas jari boleh dikesan di
# sini untuk kedua-dua tetikus dan sentuhan.
func _input(event: InputEvent) -> void:
	if _slot_ditekan != null and _kendali_slot(event):
		return
	_klik_perabot(event)

# Kendalikan gerakan/lepas semasa jari atau tetikus masih menekan slot.
func _kendali_slot(event: InputEvent) -> bool:
	var pos := Vector2.ZERO
	var bergerak: bool = false
	var tamat: bool = false

	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		pos = event.position
		bergerak = true
	elif event is InputEventScreenDrag:
		pos = event.position
		bergerak = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and not event.pressed:
		pos = event.position
		tamat = true
	elif event is InputEventScreenTouch and not event.pressed:
		pos = event.position
		tamat = true
	else:
		return false

	if bergerak:
		if pos.distance_to(_titik_mula) > JARAK_SERET:
			_seret_aktif = true
		get_viewport().set_input_as_handled()
		return true

	_selesai_tekan(pos)
	get_viewport().set_input_as_handled()
	return true

# AstroStateMachine menandakan klik kiri sebagai "handled", jadi physics
# picking Area2D tidak pernah mencetus input_event perabot. _input berjalan
# lebih awal, jadi klik dihantar sebagai sentuhan maya (sama macam perabot lain).
func _klik_perabot(event: InputEvent) -> void:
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
