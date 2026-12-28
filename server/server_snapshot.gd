extends "res://server/server_upgrade_station.gd"

## Modul snapshot server: snapshot binaan lengkap untuk klien lewat join.

func _hantar_snapshot_binaan(id: int) -> void:
	if not _klien.has(id) or not bool(_klien[id].get("siap", false)):
		return
	var inv := []
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("PowerInverter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if not bool(n.get_meta("server_spawned", false)):
				continue
			if n.is_queued_for_deletion():
				continue
			inv.append({"x": (n as Node2D).global_position.x, "y": (n as Node2D).global_position.y})
	var solar := []
	for s in _solar:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		solar.append({"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "hp": int(s.get("hp", 2))})
	var plan_inv := []
	for p in _plan_inverter:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		plan_inv.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))})
	var plan_sol := []
	for p in _plan_solar:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		plan_sol.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))})
	var smelter_pemain := []
	for s in _smelter_pemain:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		_smelter_pemain_bersihkan(s)
		smelter_pemain.append({"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "hp": int(s.get("hp", RepairStrukturRef.HP_LALAI)), "craft": s.get("craft", _smelter_pemain_default()).duplicate(true)})
	var plan_smelter := []
	for p in _plan_smelter:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		plan_smelter.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))})
	var charging_station := []
	for s in _charging_station:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		charging_station.append({"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "hp": int(s.get("hp", RepairStrukturRef.HP_LALAI))})
	var plan_charging_station := []
	for p in _plan_charging_station:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		plan_charging_station.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))})
	var fabricator_pemain := []
	for s in _fabricator_pemain:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		_fabricator_pemain_bersihkan(s)
		fabricator_pemain.append({"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "hp": int(s.get("hp", RepairStrukturRef.HP_LALAI)), "craft": s.get("craft", _fabricator_pemain_default()).duplicate(true)})
	var plan_fabricator := []
	for p in _plan_fabricator:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		plan_fabricator.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))})
	var kitchen_pemain := []
	for s in _kitchen_pemain:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		_kitchen_pemain_bersihkan(s)
		kitchen_pemain.append({"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "hp": int(s.get("hp", RepairStrukturRef.HP_LALAI)), "craft": s.get("craft", _kitchen_pemain_default()).duplicate(true)})
	var plan_kitchen := []
	for p in _plan_kitchen:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		plan_kitchen.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))})
	var fabricator_neutral := []
	for s in _fabricator_neutral:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		var data_fn := _fabricator_pemain_data(s)
		fabricator_neutral.append({"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "keadaan": data_fn.get("keadaan", {})})
	var kitchen_neutral := []
	for s in _kitchen_neutral:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		var data_kn := _kitchen_pemain_data(s)
		kitchen_neutral.append({"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "keadaan": data_kn.get("keadaan", {})})
	var storage := []
	for s in _storage:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		storage.append({
			"x": float(s.get("x", 0.0)),
			"y": float(s.get("y", 0.0)),
			"hp": int(s.get("hp", RepairStrukturRef.HP_LALAI)),
			"simpanan": _storage_bersih_simpanan(s.get("simpanan", [])),
		})
	var plan_storage := []
	for p in _plan_storage:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		plan_storage.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))})
	var turret := []
	for s in _turret:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		turret.append({"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "hp": int(s.get("hp", 15))})
	var plan_turret := []
	for p in _plan_turret:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		plan_turret.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))})
	var research := _research_snapshot_meja()
	var plan_research := _research_snapshot_plan()
	var penyelidikan := _research_payload()
	penyelidikan.erase("type")
	penyelidikan.erase("kesan")
	var factory := _factory_snapshot()
	var plan_factory := _factory_snapshot_plan()
	var upgrade_station := []
	for s in _upgrade_station:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		upgrade_station.append({"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "hp": int(s.get("hp", RepairStrukturRef.HP_LALAI))})
	var plan_upgrade_station := []
	for p in _plan_upgrade_station:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		plan_upgrade_station.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))})
	_hantar(id, _snap_berikut({"type": "snapshot_binaan", "inverter": inv, "solar": solar, "plan_inverter": plan_inv, "plan_solar": plan_sol, "smelter_pemain": smelter_pemain, "plan_smelter": plan_smelter, "charging_station": charging_station, "plan_charging_station": plan_charging_station, "fabricator_pemain": fabricator_pemain, "plan_fabricator": plan_fabricator, "fabricator_neutral": fabricator_neutral, "kitchen_pemain": kitchen_pemain, "plan_kitchen": plan_kitchen, "kitchen_neutral": kitchen_neutral, "storage": storage, "plan_storage": plan_storage, "turret": turret, "plan_turret": plan_turret, "research": research, "plan_research": plan_research, "penyelidikan": penyelidikan, "factory": factory, "plan_factory": plan_factory, "upgrade_station": upgrade_station, "plan_upgrade_station": plan_upgrade_station}))

