extends Node2D

## Ujian highlight satu slot tepat dalam panel Character, Storage, Ship dan BAG:
## hanya slot yang diklik bertanda walaupun item jenis sama di slot lain.

const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const STORAGE_SCENE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const ID_STEEL := "item_0009"
const ID_PISTOL := "item_0043"

class KapalPalsu extends Node2D:
	var simpanan: Array[Dictionary] = []
	func boleh_simpan(_id: String) -> bool: return true
	func bilangan_simpanan(_id: String) -> int: return 0
	func tambah_simpanan(_d: Dictionary, _b: int = 1) -> int: return _b
	func tolak_simpanan(_id: String, _b: int) -> int: return 0

var lulus: bool = true

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _item(id: String, nama: String, kuantiti: int = 1) -> Dictionary:
	return {"id": id, "nama": nama, "ikon": null, "ikon_path": "",
		"scene_path": "", "kuantiti": kuantiti}

func _typed(senarai: Array) -> Array[Dictionary]:
	var hasil: Array[Dictionary] = []
	for e in senarai:
		hasil.append((e as Dictionary).duplicate(true))
	return hasil

func _set_inv(senarai: Array) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)

func _slot_berisi(grid: GridContainer, id: String) -> Array:
	var hasil: Array = []
	for anak in grid.get_children():
		var data = anak.get("data")
		if typeof(data) == TYPE_DICTIONARY and str((data as Dictionary).get("id", "")) == id:
			hasil.append(anak)
	return hasil

func _terpilih_semua(panel) -> Array:
	var hasil: Array = []
	for nama in ["grid_kapal", "grid_beg", "grid_simpanan"]:
		var grid = panel.get(nama)
		if not is_instance_valid(grid):
			continue
		for anak in (grid as GridContainer).get_children():
			if bool(anak.get("terpilih")):
				hasil.append(anak)
	for nama in ["slot_equip"]:
		var s = panel.get(nama)
		if is_instance_valid(s) and bool(s.get("terpilih")):
			hasil.append(s)
	var ganti = panel.get("_slot_ganti")
	if typeof(ganti) == TYPE_DICTIONARY:
		for id in (ganti as Dictionary).keys():
			var s = ((ganti as Dictionary)[id] as Dictionary).get("slot")
			if is_instance_valid(s) and bool(s.get("terpilih")):
				hasil.append(s)
	return hasil

func _tekan_slot_ganti(panel: Control, slot: Control) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	panel.call("_on_slot_ganti_gui_input", ev, slot)
	await get_tree().process_frame

func _tap(panel, slot: Control) -> void:
	panel.call("_lepas_seret_slot", slot, slot.get_global_rect().get_center(), false)
	await get_tree().process_frame

func _uji_dua_pistol() -> void:
	_set_inv([_item(ID_PISTOL, "Basic EVA Blaster"), _item(ID_PISTOL, "Basic EVA Blaster")])
	var panel: Control = SHIP_PANEL.new()
	add_child(panel)
	panel.call("sediakan", null, "pemain_tools_weapon")
	panel.set("visible", true)
	await _tunggu(120)
	var ganti: Dictionary = panel.get("_slot_ganti")
	var kiri = (ganti["left_hand"] as Dictionary).get("slot")
	var kanan = (ganti["right_hand"] as Dictionary).get("slot")
	panel.call("_pasang_tool_weapon", _item(ID_PISTOL, "Basic EVA Blaster"), "right_hand")
	await _tunggu(40)
	panel.call("_pasang_tool_weapon", _item(ID_PISTOL, "Basic EVA Blaster"), "left_hand")
	await _tunggu(80)
	_semak(str(kiri.get("data").get("id", "")) == ID_PISTOL
		and str(kanan.get("data").get("id", "")) == ID_PISTOL,
		"S1: dua pistol jenis sama berada di Left Hand dan Right Hand")
	await _tekan_slot_ganti(panel, kiri)
	var aktif: Array = _terpilih_semua(panel)
	_semak(aktif.size() == 1 and aktif[0] == kiri and bool(kiri.get("terpilih"))
		and not bool(kanan.get("terpilih")),
		"S2: klik Left Hand hanya highlight Left Hand (Right Hand tidak bertanda)")
	await _tekan_slot_ganti(panel, kanan)
	aktif = _terpilih_semua(panel)
	_semak(aktif.size() == 1 and aktif[0] == kanan and bool(kanan.get("terpilih"))
		and not bool(kiri.get("terpilih")),
		"S3: klik Right Hand memindah highlight ke Right Hand sahaja")
	panel.queue_free()
	await _tunggu(60)

func _uji_grid_panel(tag: String, panel, grid_a: GridContainer, grid_b: GridContainer) -> void:
	var a: Array = _slot_berisi(grid_a, ID_STEEL)
	var b: Array = _slot_berisi(grid_b, ID_STEEL)
	_semak(a.size() == 2 and b.size() == 2,
		tag + "1: dua slot Steel jenis sama dalam kedua-dua grid")
	if a.size() < 2 or b.size() < 2:
		return
	await _tap(panel, a[0])
	var aktif: Array = _terpilih_semua(panel)
	_semak(aktif.size() == 1 and aktif[0] == a[0] and not bool(a[1].get("terpilih")),
		tag + "2: klik slot Steel pertama hanya sorot slot itu sahaja")
	await _tap(panel, a[1])
	aktif = _terpilih_semua(panel)
	_semak(aktif.size() == 1 and aktif[0] == a[1] and not bool(a[0].get("terpilih")),
		tag + "3: klik slot Steel kedua pindah highlight ke slot kedua sahaja")
	await _tap(panel, b[0])
	aktif = _terpilih_semua(panel)
	_semak(aktif.size() == 1 and aktif[0] == b[0]
		and not bool(a[0].get("terpilih")) and not bool(a[1].get("terpilih"))
		and not bool(b[1].get("terpilih")),
		tag + "4: klik slot Steel grid BAG hanya sorot slot BAG itu sahaja")

func _uji_ship_dan_bag() -> void:
	var kapal := KapalPalsu.new()
	kapal.simpanan = _typed([_item(ID_STEEL, "Steel"), _item(ID_STEEL, "Steel")])
	add_child(kapal)
	_set_inv([_item(ID_STEEL, "Steel"), _item(ID_STEEL, "Steel")])
	var ship: Control = SHIP_PANEL.new()
	add_child(ship)
	ship.call("sediakan", kapal, "kapal")
	ship.set("visible", true)
	await _tunggu(120)
	await _uji_grid_panel("SHIP", ship, ship.get("grid_kapal"), ship.get("grid_beg"))
	ship.queue_free()
	await _tunggu(60)
	var bag: Control = SHIP_PANEL.new()
	add_child(bag)
	bag.call("sediakan", kapal, "beg")
	bag.set("visible", true)
	await _tunggu(120)
	await _uji_grid_panel("BAG", bag, bag.get("grid_beg"), bag.get("grid_kapal"))
	bag.queue_free()
	await _tunggu(60)
	kapal.queue_free()
	await _tunggu(60)

func _uji_storage() -> void:
	_set_inv([_item(ID_STEEL, "Steel"), _item(ID_STEEL, "Steel")])
	var storage = STORAGE_SCENE.instantiate()
	storage.set("simpanan", _typed([_item(ID_STEEL, "Steel"), _item(ID_STEEL, "Steel")]))
	add_child(storage)
	await _tunggu(100)
	var menu: Control = storage.get("menu_ui")
	menu.show()
	await _tunggu(100)
	await _uji_grid_panel("STORAGE", storage, storage.get("grid_simpanan"), storage.get("grid_beg"))
	storage.queue_free()
	await _tunggu(60)

func _jalan() -> void:
	await _tunggu(60)
	await _uji_dua_pistol()
	await _uji_ship_dan_bag()
	await _uji_storage()
	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
