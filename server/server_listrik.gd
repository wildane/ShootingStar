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
