extends Node

## Ujian regresi: grid binaan (floor/wall/door), perabot, posisi, inventori,
## vital dan radar mesti kekal selepas logout/login MP. Tile/perabot juga
## mesti boleh dirobohkan selepas login (tiada ghost). Bahagian SP menguji
## simpan/muat BuildGrid masih sama.

const DATA_DIR := "/tmp/ss_rejoin_bina_test"
const PORT := 8897
const PORT_ENET := 8896
const URL := "ws://127.0.0.1:8897"
const EMAIL := "rejoin@shootingstar.test"
const SEL_FLOOR := Vector2i(-18, 23)
const SEL_WALL := Vector2i(-19, 23)
const SEL_DOOR := Vector2i(-17, 23)
const SEL_SMELTER := Vector2i(-18, 22)

var lulus: bool = true
var _pid: int = -1
var _init: bool = false
var _level: Node = null

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _dir_data() -> String:
	return DATA_DIR + "/godot/app_userdata/ShootingStar"

func _tulis_json(nama: String, data) -> void:
	DirAccess.make_dir_recursive_absolute(_dir_data())
	var f := FileAccess.open(_dir_data() + "/" + nama, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()

func _tulis_fixture() -> void:
	_tulis_json("pemain_lokasi.json", {EMAIL: {"x": 1234.0, "y": 567.0, "state": "base"}})
	var inv: Array = [
		{"id": "item_0009", "nama": "Steel", "ikon_path": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn", "kuantiti": 500},
		{"id": "item_0001", "nama": "Basic Iron Ore", "ikon_path": "res://scene/Item/0001BasicIronOre/Image_959.png", "scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn", "kuantiti": 100},
		{"id": "item_0003", "nama": "Raw Silica", "ikon_path": "res://scene/Item/0003RawSilica/Image_495.png", "scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn", "kuantiti": 100},
	]
	_tulis_json("pemain_inventori.json", {EMAIL: inv})
	_tulis_json("pemain_vital.json", {
		EMAIL: {"hp": 7, "max_hp": 10, "mati": false, "tenaga": 42.0, "max_energy": 100.0, "hunger": 80.0, "thirsty": 70.0},
	})
	var radar: Array = []
	for i in range(60):
		radar.append(i % 10)
		radar.append(i / 10)
	_tulis_json("pemain_radar.json", {"Shooting Star|" + EMAIL: radar})
	_tulis_json("grid_binaan.json", {"tiles": [], "rancang": [], "padam_tanda": [], "baiki_tanda": []})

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

func _pemain() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and bool(p.get_meta("local", false)):
			return p
	return null

func _mula_server() -> void:
	var exe := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://")
	_pid = OS.create_process("env", PackedStringArray([
		"XDG_DATA_HOME=" + DATA_DIR, exe, "--headless", "--path", proj,
		"res://server/server.tscn", "--", "--port=%d" % PORT,
		"--enet-port=%d" % PORT_ENET, "--seed=12345",
	]), false)

func _henti_server() -> void:
	if _pid > 0:
		OS.kill(_pid)
		_pid = -1

func _sambung_dan_muat_level() -> bool:
	_init = false
	if not NetworkManager.init_received.is_connected(_on_init):
		NetworkManager.init_received.connect(_on_init)
	var ralat := NetworkManager.connect_server(URL, EMAIL, "RejoinTest")
	if ralat != OK:
		return false
	var akhir := Time.get_ticks_msec() + 12000
	while Time.get_ticks_msec() < akhir and not _init:
		await get_tree().process_frame
	if not _init:
		return false
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	_level = (load("res://scene/level_3/level_3.tscn") as PackedScene).instantiate()
	add_child(_level)
	var siap: bool = await _tunggu_syarat(8000, func():
		return _level != null and _level.get_node_or_null("BuildGrid") != null and _pemain() != null)
	return siap

func _grid() -> Node2D:
	return _level.get_node_or_null("BuildGrid") as Node2D if is_instance_valid(_level) else null

func _tile(g: Vector2i) -> int:
	var grid := _grid()
	if grid == null:
		return -1
	var t = grid.get("_tile")
	return int((t as Dictionary).get(g, -1)) if typeof(t) == TYPE_DICTIONARY else -1

func _pos_sel(g: Vector2i) -> Vector2:
	var grid := _grid()
	return grid.to_global(grid.call("_tengah_sel", g))

func _smelter_di(pos: Vector2) -> Node2D:
	for s in get_tree().get_nodes_in_group("Smelter"):
		if s is Node2D and is_instance_valid(s) and not s.is_queued_for_deletion():
			if (s as Node2D).global_position.distance_to(pos) <= 8.0:
				return s as Node2D
	return null

func _letak_player(g: Vector2i) -> void:
	var pemain := _pemain()
	if pemain == null:
		return
	pemain.global_position = _pos_sel(g)
	await _tunggu(250)

func _bina_tile(g: Vector2i, jenis: int) -> bool:
	NetworkManager.send({"type": "build_tap", "x": g.x, "y": g.y, "jenis": jenis})
	var nak := 0 if (jenis == 0 or jenis == 3) else jenis
	return await _tunggu_syarat(7000, func(): return _tile(g) == nak)

func _uji_mp() -> void:
	_semak(await _sambung_dan_muat_level(), "MP1: level, BuildGrid dan pemain tempatan sedia")
	if _grid() == null or _pemain() == null:
		return
	var pemain := _pemain()
	var sm := pemain.get_node_or_null("StateMachine")
	if sm != null:
		sm.set_physics_process(false)
	pemain.set_physics_process(false)
	var asteroid := _level.get_node_or_null("Asteroid")
	if asteroid != null:
		asteroid.set("tukar_state_pemain", false)
	# Tunggu data split-init (pos, inventori, vital, radar, grid awal).
	var data_ok: bool = await _tunggu_syarat(6000, func():
		return bool(NetworkManager.get("pos_tersimpan_diterima")) \
			and NetworkManager.inventori_tersimpan.size() >= 3 \
			and int(NetworkManager.vital_tersimpan.get("hp", -1)) > 0 \
			and NetworkManager.radar_tersimpan.size() >= 120 \
			and NetworkManager.grid_tersimpan.has("tiles") \
			and _grid().get("_tile") != null)
	_semak(data_ok, "MP2: pos/inventori/vital/radar/grid split-init tiba")
	var peta = _level.get("peta")
	var peta_ringan: bool = peta != null and peta.get("_dilalui") == null \
		and not peta.has_method("paksa_scan") and not peta.has_method("muat_data_radar")
	_semak(peta_ringan, "MP3: MapOverlay client-side tanpa data radar/scan")
	_semak(int(_pemain().get_node("HealthComponent").get("hp")) == int(NetworkManager.vital_tersimpan.get("hp", -1)), "MP4: vital HP=%d dipakai" % int(NetworkManager.vital_tersimpan.get("hp", -1)))

	# Bina floor, wall, door dan smelter.
	await _letak_player(SEL_FLOOR)
	_semak(await _bina_tile(SEL_FLOOR, 0), "MP5: floor dibina")
	await _letak_player(SEL_WALL)
	_semak(await _bina_tile(SEL_WALL, 0), "MP6: floor asas untuk wall dibina")
	_semak(await _bina_tile(SEL_WALL, 1), "MP7: wall dibina")
	await _letak_player(SEL_DOOR)
	_semak(await _bina_tile(SEL_DOOR, 0), "MP8: floor asas untuk door dibina")
	_semak(await _bina_tile(SEL_DOOR, 2), "MP9: door dibina")
	var smelter_pos := _pos_sel(SEL_SMELTER)
	await _letak_player(SEL_SMELTER)
	NetworkManager.send({"type": "smelter_plan", "x": smelter_pos.x, "y": smelter_pos.y})
	await _tunggu(150)
	NetworkManager.send({"type": "smelter_bina", "x": smelter_pos.x, "y": smelter_pos.y})
	var smelter_ada: bool = await _tunggu_syarat(5000, func(): return _smelter_di(smelter_pos) != null)
	_semak(smelter_ada, "MP10: perabot smelter dibina")

	# Posisi terakhir (BaseState) sebelum logout.
	await _letak_player(SEL_FLOOR)
	var pos_simpan := _pemain().global_position
	await _tunggu(350)
	var state_simpan := str((NetworkManager.get("pos_tersimpan") as Dictionary).get("x", -999.0))
	# Pastikan server sudah terima pos terkini dengan menunggu pos_tersimpan tidak berubah;
	# mesej pos dihantar setiap 0.05s, jadi 350ms cukup.
	NetworkManager.putuskan()
	NetworkManager.aktif = false
	await _tunggu(250)
	if is_instance_valid(_level):
		_level.queue_free()
	_level = null
	await _tunggu(250)

	_semak(await _sambung_dan_muat_level(), "MP11: login semula berjaya")
	if _grid() == null or _pemain() == null:
		return
	var sm2 := _pemain().get_node_or_null("StateMachine")
	if sm2 != null:
		sm2.set_physics_process(false)
	_pemain().set_physics_process(false)
	var asteroid2 := _level.get_node_or_null("Asteroid")
	if asteroid2 != null:
		asteroid2.set("tukar_state_pemain", false)
	var grid_siap: bool = await _tunggu_syarat(7000, func():
		return _tile(SEL_FLOOR) == 0 and _tile(SEL_WALL) == 1 and _tile(SEL_DOOR) == 2 \
			and _smelter_di(smelter_pos) != null)
	_semak(_tile(SEL_FLOOR) == 0, "MP12: floor kekal selepas login semula")
	_semak(_tile(SEL_WALL) == 1, "MP13: wall kekal selepas login semula")
	_semak(_tile(SEL_DOOR) == 2, "MP14: door kekal selepas login semula")
	_semak(_smelter_di(smelter_pos) != null, "MP15: perabot smelter kekal selepas login semula")
	_semak(grid_siap, "MP16: semua grid/perabot pulih")
	var pos_ok: bool = await _tunggu_syarat(4000, func(): return _pemain().global_position.distance_to(pos_simpan) <= 4.0)
	_semak(pos_ok, "MP17: posisi terakhir dipakai selepas state aktif (%s -> %s)" % [str(pos_simpan), str(_pemain().global_position)])
	_semak(str((NetworkManager.get("pos_tersimpan") as Dictionary).get("state", "")) == "base", "MP18: state tersimpan base")
	_semak(int(_pemain().get_node("HealthComponent").get("hp")) == int(NetworkManager.vital_tersimpan.get("hp", -1)), "MP19: vital terkini dipakai selepas login semula (hp=%s)" % str(NetworkManager.vital_tersimpan.get("hp")))
	_semak(NetworkManager.inventori_tersimpan.size() >= 3, "MP20: inventori kekal selepas login semula")
	_semak(NetworkManager.radar_tersimpan.size() >= 120, "MP21: radar kekal selepas login semula")

	# Robohkan tile dan perabot selepas login (tiada ghost).
	await _letak_player(SEL_FLOOR)
	NetworkManager.send({"type": "build_tap", "x": SEL_FLOOR.x, "y": SEL_FLOOR.y, "jenis": 3})
	_semak(await _tunggu_syarat(7000, func(): return _tile(SEL_FLOOR) == -1), "MP22: floor boleh diroboh selepas login")
	await _letak_player(SEL_WALL)
	NetworkManager.send({"type": "build_tap", "x": SEL_WALL.x, "y": SEL_WALL.y, "jenis": 3})
	_semak(await _tunggu_syarat(7000, func(): return _tile(SEL_WALL) == 0), "MP23: wall boleh diroboh, lantai bawah pulih (tiada ghost)")
	await _letak_player(SEL_DOOR)
	NetworkManager.send({"type": "build_tap", "x": SEL_DOOR.x, "y": SEL_DOOR.y, "jenis": 3})
	_semak(await _tunggu_syarat(7000, func(): return _tile(SEL_DOOR) == 0), "MP24: door boleh diroboh, lantai bawah pulih (tiada ghost)")
	await _letak_player(SEL_SMELTER)
	NetworkManager.send({"type": "smelter_demolish", "x": smelter_pos.x, "y": smelter_pos.y})
	_semak(await _tunggu_syarat(5000, func(): return _smelter_di(smelter_pos) == null), "MP25: perabot smelter boleh diroboh selepas login")
	var grid := _grid()
	if grid != null:
		var badan_pintu = grid.get("_badan_pintu")
		_semak(typeof(badan_pintu) != TYPE_DICTIONARY or not (badan_pintu as Dictionary).has(SEL_DOOR), "MP26: tiada kolider pintu ghost")
	NetworkManager.putuskan()
	NetworkManager.aktif = false
	await _tunggu(250)
	if is_instance_valid(_level):
		_level.queue_free()
	_level = null
	await _tunggu(150)

func _uji_sp() -> void:
	# Simpan/muat BuildGrid SP (fail simpanan SaveManager guna fungsi ini).
	var akar := Node2D.new()
	add_child(akar)
	var grid = load("res://scene/level_3/build_system/BuildGrid.gd").new()
	grid.name = "BuildGrid"
	akar.add_child(grid)
	await get_tree().process_frame
	var data := {
		"tiles": [
			{"x": 1, "y": 1, "jenis": 0, "hp": 1},
			{"x": 2, "y": 1, "jenis": 1, "hp": 3, "lantai": true},
			{"x": 3, "y": 1, "jenis": 2, "hp": 3, "lantai": true},
		],
		"rancang": [], "padam_tanda": [], "baiki_tanda": [],
	}
	grid.call("muat_data_save", data)
	var disimpan: Dictionary = grid.call("dapatkan_data_save")
	akar.queue_free()
	await get_tree().process_frame
	var akar2 := Node2D.new()
	add_child(akar2)
	var grid2 = load("res://scene/level_3/build_system/BuildGrid.gd").new()
	grid2.name = "BuildGrid"
	akar2.add_child(grid2)
	await get_tree().process_frame
	grid2.call("muat_data_save", disimpan)
	var t = grid2.get("_tile")
	_semak(typeof(t) == TYPE_DICTIONARY and (t as Dictionary).size() == 3 and int(t.get(Vector2i(1, 1), -1)) == 0 \
		and int(t.get(Vector2i(2, 1), -1)) == 1 and int(t.get(Vector2i(3, 1), -1)) == 2,
		"SP1: floor/wall/door kekal selepas simpan/muat BuildGrid")
	_semak(bool(grid2.call("padam", Vector2i(1, 1))), "SP2: floor SP boleh diroboh")
	var pos_sel: Vector2 = grid2.to_global(grid2.call("_tengah_sel", Vector2i(1, 1)))
	for _i in range(40):
		grid2.call("_kemas_kini_nyahbina", 0.1, pos_sel)
	await get_tree().process_frame
	_semak(not (grid2.get("_tile") as Dictionary).has(Vector2i(1, 1)), "SP3: tile SP hilang selepas demolish (tiada ghost)")
	akar2.queue_free()
	await get_tree().process_frame

func _jalan() -> void:
	_tulis_fixture()
	_mula_server()
	await _tunggu(7000)
	await _uji_mp()
	_henti_server()
	await _tunggu(300)
	await _uji_sp()
	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
