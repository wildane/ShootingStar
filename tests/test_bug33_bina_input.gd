extends Node2D

## Ujian Bug 33: klik mouse dan tap sentuhan di dunia mesti meletak/tanda tile
## BuildGrid (Floor/Wall/Door, hijau/bina/demolish/repair) dalam SP dan MP.
## Jalankan:
##   --mod=sp
##   --mod=mp --url=ws://127.0.0.1:8899

const FLOOR_MOUSE: Vector2i = Vector2i(-17, 23)
const WALL_MOUSE: Vector2i = Vector2i(-17, 24)
const DOOR_MOUSE: Vector2i = Vector2i(-16, 24)
const REPAIR_WALL_MOUSE: Vector2i = Vector2i(-17, 22)
const REPAIR_DOOR_MOUSE: Vector2i = Vector2i(-16, 22)

const FLOOR_TOUCH: Vector2i = Vector2i(-14, 23)
const WALL_TOUCH: Vector2i = Vector2i(-15, 24)
const DOOR_TOUCH: Vector2i = Vector2i(-13, 24)
const REPAIR_WALL_TOUCH: Vector2i = Vector2i(-15, 22)
const REPAIR_DOOR_TOUCH: Vector2i = Vector2i(-14, 22)

const FIXTURE_TILES: Array = [
	{"x": -17, "y": 24, "jenis": 0, "hp": 1},
	{"x": -16, "y": 24, "jenis": 0, "hp": 1},
	{"x": -15, "y": 24, "jenis": 0, "hp": 1},
	{"x": -13, "y": 24, "jenis": 0, "hp": 1},
	{"x": -17, "y": 22, "jenis": 1, "hp": 2},
	{"x": -16, "y": 22, "jenis": 2, "hp": 2},
	{"x": -15, "y": 22, "jenis": 1, "hp": 2},
	{"x": -14, "y": 22, "jenis": 2, "hp": 2},
]

const DOORWAY := preload("res://scene/level_3/build_system/doorway/Doorway_Actual.tscn")

var URL := "ws://127.0.0.1:8899"
var MODE := "sp"
var lulus: bool = true
var _init: bool = false
var _level: Node = null
var _grid: Node2D = null
var _pemain: Node2D = null


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			URL = arg.trim_prefix("--url=")
		elif arg.begins_with("--mod="):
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


func _tunggu_syarat(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())


func _on_init(_d) -> void:
	_init = true


func _sambung_klien(email: String) -> bool:
	_init = false
	if not NetworkManager.init_received.is_connected(_on_init):
		NetworkManager.init_received.connect(_on_init)
	var ralat := NetworkManager.connect_server(URL, email, "Bug33")
	if ralat != OK:
		return false
	var akhir := Time.get_ticks_msec() + 7000
	while Time.get_ticks_msec() < akhir and not _init:
		await get_tree().process_frame
	if not _init:
		return false
	NetworkManager.aktif = true
	return NetworkManager.user_id != ""


func _set_steel(banyak: int) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", [{
		"id": "item_0009",
		"nama": "Steel",
		"ikon": null,
		"ikon_path": "res://scene/Item/0009Steel/Image_steel.png",
		"scene_path": "res://scene/Item/0009Steel/Steel.tscn",
		"kuantiti": banyak,
	}])


func _pemain_tempatan() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and bool(p.get_meta("local", false)):
			return p
	return null


func _tunggu_level_siap() -> bool:
	var akhir := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < akhir:
		if _level != null and is_instance_valid(_level):
			_grid = _level.get_node_or_null("BuildGrid") as Node2D
			_pemain = _pemain_tempatan()
			if _grid != null and _pemain != null:
				return true
		await get_tree().process_frame
	return false


func _sedia_grid(mp: bool) -> void:
	if not mp:
		_grid.call("muat_data_save", {
			"tiles": FIXTURE_TILES, "rancang": [], "padam_tanda": [], "baiki_tanda": [],
		}, true)
		_set_steel(99)
	else:
		var tiles_ok: bool = await _tunggu_syarat(5000, func():
			var t = _grid.get("_tile")
			return typeof(t) == TYPE_DICTIONARY and (t as Dictionary).size() >= FIXTURE_TILES.size())
		_semak(tiles_ok, "MP: fixture grid daripada server dimuatkan ke klien (%d tile)" % int((_grid.get("_tile") as Dictionary).size()))
		var steel_ok: bool = await _tunggu_syarat(3000, func():
			return int(InventoryManager.call("bilangan_item", "item_0009")) >= 50)
		_semak(steel_ok, "MP: klien terima Steel daripada server (%d)" % int(InventoryManager.call("bilangan_item", "item_0009")))
	# Jangan biar StateMachine menggerakkan pemain semasa ujian.
	var sm := _pemain.get_node_or_null("StateMachine")
	if sm != null:
		sm.set_physics_process(false)
	_pemain.set_physics_process(false)
	_pemain.set_meta("dalam_kapal", false)
	var asteroid := _level.get_node_or_null("Asteroid")
	if asteroid != null:
		asteroid.set("tukar_state_pemain", false)
	await get_tree().process_frame


func _pos_dunia(g: Vector2i) -> Vector2:
	return _grid.to_global(_grid.call("_tengah_sel", g))


func _pos_skrin(pos_dunia: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * pos_dunia


func _gerak_pemain_ke(g: Vector2i) -> void:
	_pemain.global_position = _pos_dunia(g)
	# Kamera (process_callback = physics) perlu tick fizik sebelum transform
	# kanvas mengikut posisi baharu.
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().process_frame


func _tekan_world(g: Vector2i, guna_sentuh: bool) -> void:
	var pos := _pos_skrin(_pos_dunia(g))
	if guna_sentuh:
		var tekan := InputEventScreenTouch.new()
		tekan.index = 0
		tekan.position = pos
		tekan.pressed = true
		get_viewport().push_input(tekan, true)
		await get_tree().process_frame
		var lepas := InputEventScreenTouch.new()
		lepas.index = 0
		lepas.position = pos
		lepas.pressed = false
		get_viewport().push_input(lepas, true)
		await get_tree().process_frame
		return
	var klik := InputEventMouseButton.new()
	klik.button_index = MOUSE_BUTTON_LEFT
	klik.position = pos
	klik.global_position = pos
	klik.pressed = true
	klik.button_mask = MOUSE_BUTTON_MASK_LEFT
	klik.device = 0
	get_viewport().push_input(klik, true)
	await get_tree().process_frame
	var lepas_m := InputEventMouseButton.new()
	lepas_m.button_index = MOUSE_BUTTON_LEFT
	lepas_m.position = pos
	lepas_m.global_position = pos
	lepas_m.pressed = false
	lepas_m.button_mask = 0
	lepas_m.device = 0
	get_viewport().push_input(lepas_m, true)
	await get_tree().process_frame


func _pilih_jenis(jenis: int) -> void:
	if bool(_grid.get("_buka")):
		_grid.call("_batal")
	_grid.call("_tukar_buka")
	_grid.call("_pilih", jenis)
	await get_tree().process_frame


func _rancang_ada(g: Vector2i, jenis: int) -> bool:
	var r = _grid.get("_rancang")
	return typeof(r) == TYPE_DICTIONARY and int((r as Dictionary).get(g, -1)) == jenis


func _tile_jenis(g: Vector2i) -> int:
	var t = _grid.get("_tile")
	if typeof(t) != TYPE_DICTIONARY:
		return -1
	return int((t as Dictionary).get(g, -1))


func _tanda_ada(nama: String, g: Vector2i) -> bool:
	var d = _grid.get(nama)
	return typeof(d) == TYPE_DICTIONARY and (d as Dictionary).has(g)


func _tunggu_rancang(g: Vector2i, jenis: int, ms: int = 2500) -> bool:
	return await _tunggu_syarat(ms, func(): return _rancang_ada(g, jenis))


func _tunggu_tile(g: Vector2i, jenis: int, ms: int = 5000) -> bool:
	return await _tunggu_syarat(ms, func(): return _tile_jenis(g) == jenis)


func _tunggu_tiada_tile(g: Vector2i, ms: int = 5000) -> bool:
	return await _tunggu_syarat(ms, func(): return _tile_jenis(g) < 0)


func _buat_pintu_ujian(g: Vector2i) -> Node2D:
	# Pintu sebenar di sel yang sama: dalam mod plan, klik mesti pergi ke
	# BuildGrid, bukan membuka/menggunakan pintu.
	var pintu: Node2D = DOORWAY.instantiate()
	_level.add_child(pintu)
	pintu.global_position = _pos_dunia(g)
	pintu.set("player_in_range", true)
	pintu.set("cooldown", 0.0)
	await get_tree().process_frame
	return pintu


func _uji_satu_jenis(g: Vector2i, jenis: int, nama: String, guna_sentuh: bool) -> void:
	await _gerak_pemain_ke(g)
	await _pilih_jenis(jenis)
	await _tekan_world(g, guna_sentuh)
	var plan_ok: bool = await _tunggu_rancang(g, jenis)
	_semak(plan_ok, "%s: klik/tap dunia letak plan hijau" % nama)
	var bina_ok: bool = await _tunggu_tile(g, jenis)
	_semak(bina_ok, "%s: plan hijau dibina jadi tile" % nama)
	var pintu: Node2D = null
	if jenis == 2:
		pintu = await _buat_pintu_ujian(g)
	await _pilih_jenis(3) # JENIS_ERASE
	await _tekan_world(g, guna_sentuh)
	var tanda_ok: bool = await _tunggu_syarat(2500, func(): return _tanda_ada("_padam_tanda", g))
	_semak(tanda_ok, "%s: klik/tap dunia tanda demolish" % nama)
	if pintu != null:
		_semak(int(pintu.get("jumlah_digunakan")) == 0,
			"%s: klik demolish pada pintu tidak menggunakan pintu" % nama)
		pintu.queue_free()
		await get_tree().process_frame
	if jenis == 0:
		var hilang := await _tunggu_tiada_tile(g)
		_semak(hilang, "%s: demolish siap, tile hilang" % nama)
	else:
		var jadi_lantai := await _tunggu_tile(g, 0)
		_semak(jadi_lantai, "%s: demolish siap, lantai bawah dipulihkan" % nama)


func _uji_baiki(g: Vector2i, nama: String, guna_sentuh: bool) -> void:
	await _gerak_pemain_ke(g)
	var pintu: Node2D = null
	if nama.begins_with("Door"):
		pintu = await _buat_pintu_ujian(g)
	await _pilih_jenis(4) # JENIS_REPAIR
	var maks: int = int(_grid.call("hp_maks_tile", _tile_jenis(g)))
	var sebelum: int = int(_grid.call("hp_tile", g))
	await _tekan_world(g, guna_sentuh)
	var tanda_ok: bool = await _tunggu_syarat(2500, func(): return _tanda_ada("_baiki_tanda", g))
	_semak(tanda_ok, "%s: klik/tap dunia tanda repair (HP %d/%d)" % [nama, sebelum, maks])
	if pintu != null:
		_semak(int(pintu.get("jumlah_digunakan")) == 0,
			"%s: klik repair pada pintu tidak menggunakan pintu" % nama)
		pintu.queue_free()
		await get_tree().process_frame
	var pulih: bool = await _tunggu_syarat(5000, func(): return int(_grid.call("hp_tile", g)) >= maks)
	_semak(pulih, "%s: repair siap, HP pulih %d/%d" % [nama, int(_grid.call("hp_tile", g)), maks])


func _uji_semua() -> void:
	await _uji_satu_jenis(FLOOR_MOUSE, 0, "Floor mouse", false)
	await _uji_satu_jenis(WALL_MOUSE, 1, "Wall mouse", false)
	await _uji_satu_jenis(DOOR_MOUSE, 2, "Door mouse", false)
	await _uji_baiki(REPAIR_WALL_MOUSE, "Wall repair mouse", false)
	await _uji_baiki(REPAIR_DOOR_MOUSE, "Door repair mouse", false)

	await _uji_satu_jenis(FLOOR_TOUCH, 0, "Floor touch", true)
	await _uji_satu_jenis(WALL_TOUCH, 1, "Wall touch", true)
	await _uji_satu_jenis(DOOR_TOUCH, 2, "Door touch", true)
	await _uji_baiki(REPAIR_WALL_TOUCH, "Wall repair touch", true)
	await _uji_baiki(REPAIR_DOOR_TOUCH, "Door repair touch", true)


func _jalan() -> void:
	var mp := MODE == "mp"
	if mp:
		var ok: bool = await _sambung_klien("bug33@shootingstar.test")
		_semak(ok, "MP: klien bersambung dan terima init (id %s)" % NetworkManager.user_id)
		if not ok:
			_selesai()
			return
		InventoryManager.set("_memulihkan", true)
	_level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(_level)
	var siap: bool = await _tunggu_level_siap()
	_semak(siap, "%s: level_3, BuildGrid dan pemain tempatan wujud" % ("MP" if mp else "SP"))
	if not siap:
		_selesai()
		return
	await _tunggu(600 if mp else 100)
	await _sedia_grid(mp)
	await _uji_semua()
	_selesai()


func _selesai() -> void:
	if MODE == "mp":
		NetworkManager.putuskan()
	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
