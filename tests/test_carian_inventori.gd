extends Node2D

## Ujian task 9c9: kotak search hanya dalam panel Storage.
## - Player, Ship dan BAG tiada kotak search dan susun atur rapat tanpa ruang kosong.
## - Storage masih ada kotak Carian dan menapis kedua-dua grid (simpanan + beg).
## SP: default
## MP: --mod=mp (mod MP menggunakan panel/logik yang sama)

const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const STORAGE_SCENE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const ITEM_STEEL := {"id": "item_0009", "nama": "Steel", "ikon": null, "ikon_path": "", "scene_path": "", "kuantiti": 3}
const ITEM_SILICA := {"id": "item_0003", "nama": "Raw Silica", "ikon": null, "ikon_path": "", "scene_path": "", "kuantiti": 2}

class KapalPalsu extends Node2D:
	var simpanan: Array[Dictionary] = []
	func boleh_simpan(_id: String) -> bool: return true
	func bilangan_simpanan(_id: String) -> int: return 0
	func tambah_simpanan(_d: Dictionary, _b: int = 1) -> int: return _b
	func tolak_simpanan(_id: String, _b: int) -> int: return 0

var MODE := "sp"
var lulus: bool = true

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mod="):
			MODE = arg.trim_prefix("--mod=")
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _typed(senarai: Array) -> Array[Dictionary]:
	var hasil: Array[Dictionary] = []
	for e in senarai:
		hasil.append(e)
	return hasil

func _bil_berisi(grid: GridContainer) -> int:
	var n: int = 0
	if grid == null:
		return 0
	for anak in grid.get_children():
		var data = anak.get("data")
		if typeof(data) == TYPE_DICTIONARY and not (data as Dictionary).is_empty():
			n += 1
	return n

func _nama_berisi(grid: GridContainer) -> Array:
	var hasil: Array = []
	for anak in grid.get_children():
		var data = anak.get("data")
		if typeof(data) == TYPE_DICTIONARY and not (data as Dictionary).is_empty():
			hasil.append(str((data as Dictionary).get("nama", "")))
	return hasil

func _semak_tiada_search(panel: Control, tag: String) -> void:
	_semak(panel.get("search_line_edit") == null
		and panel.find_child("BarisCarian", true, false) == null
		and panel.find_child("Carian", true, false) == null
		and panel.find_child("Search", true, false) == null,
		"%s: tiada kotak search (BarisCarian/Carian/Search)" % tag)
	var ada_line_edit_visible: bool = false
	var ada_teks_search: bool = false
	for nod in panel.find_children("*", "LineEdit", true, false):
		if nod is LineEdit:
			var le := nod as LineEdit
			# InputNamaKapal untuk dialog rename kapal dibenarkan (bukan carian).
			if le.is_visible_in_tree() and le.name != "InputNamaKapal":
				ada_line_edit_visible = true
			if "search" in le.placeholder_text.to_lower() or "carian" in le.name.to_lower():
				ada_teks_search = true
	_semak(not ada_line_edit_visible and not ada_teks_search,
		"%s: tiada LineEdit carian kelihatan dalam panel" % tag)
	var pr: Rect2 = panel.get_global_rect()
	_semak(pr.size.is_equal_approx(Vector2(264.0, 472.0)),
		"%s: saiz panel kekal 264x472 (%s)" % [tag, str(pr.size)])

func _semak_kemas_atas(panel: Control, tag: String, jarak_maks: float) -> void:
	var tajuk := panel.find_child("LabelSimpanan", true, false) as Control
	if tajuk == null:
		tajuk = panel.find_child("TajukInventory", true, false) as Control
	var grid := panel.get("grid_kapal") as Control
	if grid == null:
		grid = panel.get("grid_beg") as Control
	if tajuk == null or grid == null:
		_semak(false, "%s: tajuk atau grid tidak dijumpai" % tag)
		return
	var jarak: float = grid.get_global_rect().position.y - tajuk.get_global_rect().end.y
	_semak(jarak >= -0.01 and jarak <= jarak_maks,
		"%s: tajuk dan grid rapat tanpa baris search (jarak %.1f px)" % [tag, jarak])

func _uji_panel(tag: String) -> void:
	var kapal := KapalPalsu.new()
	kapal.simpanan = _typed([ITEM_STEEL, ITEM_SILICA])
	add_child(kapal)
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", [ITEM_STEEL, ITEM_SILICA])
	inv.set("_memulihkan", false)

	# --- Ship Inventory (mod kapal) ---
	var ship = SHIP_PANEL.new()
	add_child(ship)
	ship.sediakan(kapal, "kapal")
	ship.visible = true
	await _tunggu(120)
	_semak_tiada_search(ship, tag + " Ship")
	_semak_kemas_atas(ship, tag + " Ship", 30.0)
	_semak(ship.get("grid_kapal") != null and _bil_berisi(ship.grid_kapal) == 2,
		tag + " Ship: grid kapal masih memaparkan semua item")

	# --- BAG (mod beg) ---
	var bag = SHIP_PANEL.new()
	add_child(bag)
	bag.sediakan(kapal, "beg")
	bag.visible = true
	await _tunggu(120)
	_semak_tiada_search(bag, tag + " BAG")
	_semak_kemas_atas(bag, tag + " BAG", 8.0)
	var lbl_bag := bag.find_child("LabelSimpanan", true, false) as Label
	_semak(lbl_bag != null and lbl_bag.text == "BAG INVENTORY",
		"%s BAG: tajuk BAG INVENTORY kekal" % tag)

	# --- Player Inventory (mod pemain) ---
	var player = SHIP_PANEL.new()
	add_child(player)
	player.sediakan(null, "pemain")
	player.visible = true
	await _tunggu(120)
	_semak_tiada_search(player, tag + " Player")
	_semak_kemas_atas(player, tag + " Player", 8.0)

	ship.queue_free()
	bag.queue_free()
	player.queue_free()
	await _tunggu(60)
	kapal.queue_free()
	await _tunggu(60)

func _uji_storage(tag: String) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", [ITEM_STEEL, ITEM_SILICA])
	inv.set("_memulihkan", false)
	var storage = STORAGE_SCENE.instantiate()
	storage.simpanan = _typed([ITEM_STEEL, ITEM_SILICA])
	add_child(storage)
	await _tunggu(100)
	storage.menu_ui.show()
	await _tunggu(100)

	var carian := storage.get("carian") as LineEdit
	_semak(carian != null and carian.is_visible_in_tree()
		and "search" in carian.placeholder_text.to_lower(),
		tag + " Storage: kotak Carian masih wujud dan kelihatan")
	if carian == null:
		storage.queue_free()
		return
	_semak(_bil_berisi(storage.get("grid_simpanan")) == 2
		and _bil_berisi(storage.get("grid_beg")) == 2,
		tag + " Storage: tanpa carian kedua-dua grid papar 2 item")

	carian.text = "steel"
	carian.text_changed.emit("steel")
	await _tunggu(80)
	_semak(_bil_berisi(storage.get("grid_simpanan")) == 1
		and _bil_berisi(storage.get("grid_beg")) == 1
		and _nama_berisi(storage.get("grid_simpanan")) == ["Steel"]
		and _nama_berisi(storage.get("grid_beg")) == ["Steel"],
		tag + " Storage: 'steel' menapis kedua-dua grid kepada Steel sahaja")

	carian.text = "  SILICA "
	carian.text_changed.emit("  SILICA ")
	await _tunggu(80)
	_semak(_bil_berisi(storage.get("grid_simpanan")) == 1
		and _bil_berisi(storage.get("grid_beg")) == 1
		and _nama_berisi(storage.get("grid_simpanan")) == ["Raw Silica"]
		and _nama_berisi(storage.get("grid_beg")) == ["Raw Silica"],
		tag + " Storage: carian huruf besar/ruang menapis Raw Silica")

	carian.text = "tiada_item"
	carian.text_changed.emit("tiada_item")
	await _tunggu(80)
	_semak(_bil_berisi(storage.get("grid_simpanan")) == 0
		and _bil_berisi(storage.get("grid_beg")) == 0,
		tag + " Storage: carian tiada padanan kosongkan kedua-dua grid")

	carian.text = ""
	carian.text_changed.emit("")
	await _tunggu(80)
	_semak(_bil_berisi(storage.get("grid_simpanan")) == 2
		and _bil_berisi(storage.get("grid_beg")) == 2,
		tag + " Storage: kosongkan carian pulihkan semua item")
	storage.queue_free()
	await _tunggu(60)

func _jalan() -> void:
	get_window().size = Vector2i(1280, 720)
	await _tunggu(60)
	if MODE == "mp":
		NetworkManager.aktif = true
		NetworkManager.nama = "Tester"
	await _uji_panel("MP" if MODE == "mp" else "SP")
	await _uji_storage("MP" if MODE == "mp" else "SP")
	if MODE == "mp":
		NetworkManager.aktif = false
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
