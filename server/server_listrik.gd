extends "res://server/server_grid.gd"

## Modul listrik server: state/const inverter, solar dan power.
## Simpan/muat state serta siaran data kuasa.

const FAIL_INVERTER := "user://inverter_state.json"
const FAIL_PLAN := "user://inverter_plan_state.json"
const FAIL_SOLAR := "user://solar_state.json"
const FAIL_SOLAR_PLAN := "user://solar_plan_state.json"
var _plan_inverter: Array = [] # Array of {x, y}
var _solar: Array = [] # Array of {x, y}
var _plan_solar: Array = [] # Array of {x, y}
var _masa_power := 0.0
const FAIL_DIFFUSER := "user://oxygen_diffuser_state.json"
const FAIL_DIFFUSER_PLAN := "user://oxygen_diffuser_plan_state.json"
var _diffuser: Array = []
var _plan_diffuser: Array = []

func _data_power() -> Dictionary:
	var senarai: Array = []
	if _dunia != null and is_instance_valid(_dunia):
		for nod in _dunia.get_tree().get_nodes_in_group("PowerInverter"):
			if not is_instance_valid(nod):
				continue
			if not (nod is Node2D):
				continue
			senarai.append({
				"x": (nod as Node2D).global_position.x,
				"y": (nod as Node2D).global_position.y,
				"supply": float(nod.get("total_power_supply")) if "total_power_supply" in nod else 0.0,
				"req": float(nod.get("total_power_requirement")) if "total_power_requirement" in nod else 0.0,
				"baki": float(nod.get("baki_tenaga")) if "baki_tenaga" in nod else 0.0,
			})
	return {"type": "power", "data": {"inverters": senarai}}

func _hantar_power() -> void:
	_hantar_snapshot_semua(_data_power())

func _muat_inverter() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	if not FileAccess.file_exists(FAIL_INVERTER):
		return
	var f := FileAccess.open(FAIL_INVERTER, FileAccess.READ)
	if f == null:
		return
	var teks := f.get_as_text()
	f.close()
	var data = JSON.parse_string(teks)
	if typeof(data) != TYPE_ARRAY:
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var scene := load("res://scene/level_3/build_system/PowerInverter/PowerInverterActual.tscn") as PackedScene
	if scene == null:
		return
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var inv := scene.instantiate() as Node2D
		induk.add_child(inv)
		inv.global_position = Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		inv.rotation = deg_to_rad(float(int(e.get("rot", 0))))
		JADUAL.sedia_actual(inv)
		inv.set_meta("server_spawned", true)

func _simpan_inverter() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var senarai: Array = []
	for n in _dunia.get_tree().get_nodes_in_group("PowerInverter"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if n.is_queued_for_deletion():
			continue
		senarai.append({"x": (n as Node2D).global_position.x, "y": (n as Node2D).global_position.y, "rot": JADUAL.rotasi_nod(n)})
	var f := FileAccess.open(FAIL_INVERTER, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(senarai))
	f.close()

func _muat_plan() -> void:
	_plan_inverter.clear()
	if not FileAccess.file_exists(FAIL_PLAN):
		return
	var f := FileAccess.open(FAIL_PLAN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		_plan_inverter.append({"x": float(e.get("x", 0.0)), "y": float(e.get("y", 0.0))})
	print("[Server] %d plan inverter dimuatkan" % _plan_inverter.size())

func _simpan_plan() -> void:
	var f := FileAccess.open(FAIL_PLAN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_plan_inverter))
	f.close()

func _muat_solar() -> void:
	_solar.clear()
	if not FileAccess.file_exists(FAIL_SOLAR):
		return
	var f := FileAccess.open(FAIL_SOLAR, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var scene := load("res://scene/level_3/build_system/SolarModule/SolarModuleActual.tscn") as PackedScene
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		var hp_val := int(e.get("hp", 2))
		var rot_val := int(e.get("rot", 0))
		_solar.append({"x": pos.x, "y": pos.y, "hp": hp_val, "rot": rot_val})
		if scene == null or induk == null:
			continue
		var solar := scene.instantiate() as Node2D
		induk.add_child(solar)
		solar.global_position = pos
		solar.rotation = deg_to_rad(float(rot_val))
		JADUAL.sedia_actual(solar)
		solar.set_meta("server_spawned", true)
		solar.set_meta("hp_serangan", hp_val)
		var hpmax := hp_val
		if hpmax < 1:
			hpmax = 2
		solar.set_meta("hp_sasaran_maks", hpmax)
	print("[Server] %d solar dimuatkan" % _solar.size())

func _simpan_solar() -> void:
	var f := FileAccess.open(FAIL_SOLAR, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_solar))
	f.close()

func _muat_solar_plan() -> void:
	_plan_solar.clear()
	if not FileAccess.file_exists(FAIL_SOLAR_PLAN):
		return
	var f := FileAccess.open(FAIL_SOLAR_PLAN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		_plan_solar.append({"x": float(e.get("x", 0.0)), "y": float(e.get("y", 0.0))})

func _simpan_solar_plan() -> void:
	var f := FileAccess.open(FAIL_SOLAR_PLAN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_plan_solar))
	f.close()

func _hantar_power_kepada(id: int, penuh: bool = false) -> void:
	_hantar_snapshot_kepada(id, _data_power(), penuh)

func _muat_diffuser() -> void:
	_diffuser.clear()
	if not FileAccess.file_exists(FAIL_DIFFUSER):
		return
	var f := FileAccess.open(FAIL_DIFFUSER, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container") if _dunia != null else null
	if induk == null:
		induk = _dunia
	var scene := load("res://scene/level_3/build_system/OxygenDiffuser/OxygenDiffuserActual.tscn") as PackedScene
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		var rot_val := int(e.get("rot", 0))
		_diffuser.append({"x": pos.x, "y": pos.y, "rot": rot_val})
		if scene == null or induk == null:
			continue
		var d := scene.instantiate() as Node2D
		induk.add_child(d)
		d.global_position = pos
		d.rotation = deg_to_rad(float(rot_val))
		JADUAL.sedia_actual(d)
		d.set_meta("server_spawned", true)
		PowerGrid.daftar_diffuser(d)
	PowerGrid.tanda_kotor_semua("muat_diffuser")

func _simpan_diffuser() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var senarai: Array = []
	for n in _dunia.get_tree().get_nodes_in_group("OxygenDiffuser"):
		if not is_instance_valid(n) or not (n is Node2D) or n.is_queued_for_deletion():
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		senarai.append({"x": (n as Node2D).global_position.x, "y": (n as Node2D).global_position.y, "rot": JADUAL.rotasi_nod(n)})
	var f := FileAccess.open(FAIL_DIFFUSER, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(senarai)); f.close()

func _muat_diffuser_plan() -> void:
	_plan_diffuser.clear()
	if not FileAccess.file_exists(FAIL_DIFFUSER_PLAN):
		return
	var f := FileAccess.open(FAIL_DIFFUSER_PLAN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	for e in data:
		if typeof(e) == TYPE_DICTIONARY:
			_plan_diffuser.append({"x": float(e.get("x", 0.0)), "y": float(e.get("y", 0.0)), "rot": int(e.get("rot", 0))})

func _simpan_diffuser_plan() -> void:
	var f := FileAccess.open(FAIL_DIFFUSER_PLAN, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_plan_diffuser)); f.close()

func _oxygen_diffuser_plan(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var rotasi := int(data.get("rot", 0))
	for p in _plan_diffuser:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			return
	_plan_diffuser.append({"x": pos.x, "y": pos.y, "rot": rotasi})
	_simpan_diffuser_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "oxygen_diffuser_plan", "x": pos.x, "y": pos.y, "rot": rotasi})
	siar_bunyi("rancang_ok", pos, -7.0, 1.0, true, id)

func _oxygen_diffuser_plan_hapus(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var i := 0
	while i < _plan_diffuser.size():
		if Vector2(float(_plan_diffuser[i]["x"]), float(_plan_diffuser[i]["y"])).distance_to(pos) <= 8.0:
			_plan_diffuser.remove_at(i)
		else:
			i += 1
	_simpan_diffuser_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "oxygen_diffuser_plan_hapus", "x": pos.x, "y": pos.y})

func _oxygen_diffuser_bina(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		_hantar(id, {"type": "ralat", "mesej": "email kosong"}); return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var rotasi := int(data.get("rot", 0))
	if _dunia == null or not is_instance_valid(_dunia):
		_hantar(id, {"type": "ralat", "mesej": "dunia tiada"}); return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(pos) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"}); return
	var ada_plan := false
	for p in _plan_diffuser:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			ada_plan = true; break
	if not ada_plan:
		_hantar(id, {"type": "ralat", "mesej": "plan tiada"}); return
	for n in _dunia.get_tree().get_nodes_in_group("OxygenDiffuser"):
		if is_instance_valid(n) and n is Node2D and (n as Node2D).global_position.distance_to(pos) <= 8.0:
			_hantar(id, {"type": "ralat", "mesej": "tempat diduduki"}); return
	var kos: Array = OxygenDiffuserActualRef.kos_bina_data()
	for d in kos:
		if _inventori_bilangan(email, str(d["id"])) < int(d["jumlah"]):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup: " + str(d["id"])}); return
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d["id"]), int(d["jumlah"])):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik["jumlah"]))
			_hantar_inventori(id); return
	var scene := load("res://scene/level_3/build_system/OxygenDiffuser/OxygenDiffuserActual.tscn") as PackedScene
	if scene == null:
		for d in kos:
			_inventori_tambah(email, d, int(d["jumlah"]))
		_hantar_inventori(id); return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var d := scene.instantiate() as Node2D
	induk.add_child(d)
	d.global_position = pos
	d.rotation = deg_to_rad(float(rotasi))
	JADUAL.sedia_actual(d)
	d.set_meta("server_spawned", true)
	PowerGrid.daftar_diffuser(d)
	var i := 0
	while i < _plan_diffuser.size():
		if Vector2(float(_plan_diffuser[i]["x"]), float(_plan_diffuser[i]["y"])).distance_to(pos) <= 8.0:
			_plan_diffuser.remove_at(i)
		else:
			i += 1
	_simpan_diffuser_plan()
	_diffuser.append({"x": pos.x, "y": pos.y, "rot": rotasi})
	_simpan_diffuser()
	PowerGrid.tanda_kotor_semua("oxygen_diffuser_bina")
	_hantar_inventori(id)
	for kid in _klien.keys():
		var cid := int(kid)
		if _klien[cid].get("siap", false):
			_hantar(cid, {"type": "kesan", "kesan": "oxygen_diffuser_bina", "x": pos.x, "y": pos.y, "rot": rotasi})
			_hantar(cid, {"type": "kesan", "kesan": "oxygen_diffuser_plan_hapus", "x": pos.x, "y": pos.y})

func _oxygen_diffuser_demolish(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var d: Node = null
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("OxygenDiffuser"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if bool(n.get_meta("server_spawned", false)) and (n as Node2D).global_position.distance_to(pos) <= 8.0:
				d = n; break
	if d == null:
		_hantar(id, {"type": "ralat", "mesej": "nod tiada"}); return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((d as Node2D).global_position) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"}); return
	var damaged := RepairStrukturRef.rosak(d)
	if not damaged:
		for bahan in OxygenDiffuserActualRef.kos_bina_data():
			_inventori_tambah(email, {"id": str(bahan.get("id", "")), "nama": str(bahan.get("nama", "")), "ikon_path": str(bahan.get("ikon_path", "")), "scene_path": str(bahan.get("scene_path", ""))}, int(bahan.get("jumlah", 0)))
	PowerGrid.nyahdaftar_diffuser(d)
	var dpos := (d as Node2D).global_position
	d.queue_free()
	var i := 0
	while i < _diffuser.size():
		if Vector2(float(_diffuser[i]["x"]), float(_diffuser[i]["y"])).distance_to(dpos) <= 8.0:
			_diffuser.remove_at(i)
		else:
			i += 1
	_simpan_diffuser()
	PowerGrid.tanda_kotor_semua("oxygen_diffuser_demolish")
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "oxygen_diffuser_hapus", "x": dpos.x, "y": dpos.y, "rosak": damaged})
