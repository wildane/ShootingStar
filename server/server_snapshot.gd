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
			inv.append({"x": (n as Node2D).global_position.x, "y": (n as Node2D).global_position.y, "rot": JADUAL.rotasi_nod(n)})
	var solar := []
	for s in _solar:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		solar.append({"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "hp": int(s.get("hp", 2)), "rot": int(s.get("rot", 0))})
	var plan_inv := []
	for p in _plan_inverter:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		plan_inv.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))})
	var oxygen_diffuser := []
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("OxygenDiffuser"):
			if not is_instance_valid(n) or not (n is Node2D) or n.is_queued_for_deletion():
				continue
			if not bool(n.get_meta("server_spawned", false)):
				continue
			oxygen_diffuser.append({"x": (n as Node2D).global_position.x, "y": (n as Node2D).global_position.y, "rot": JADUAL.rotasi_nod(n)})
	var plan_oxygen_diffuser := []
	for p in _plan_diffuser:
		if typeof(p) == TYPE_DICTIONARY:
			plan_oxygen_diffuser.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0)), "rot": int(p.get("rot", 0))})

	var bee_hive := []
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("BeeHive"):
			if not is_instance_valid(n) or not (n is Node2D) or n.is_queued_for_deletion():
				continue
			if not bool(n.get_meta("server_spawned", false)):
				continue

			var tugs: Dictionary = {}
			if n.has_method("get_data_simpanan_tambahan"):
				var tamb = n.call("get_data_simpanan_tambahan")
				if typeof(tamb) == TYPE_DICTIONARY and typeof(tamb.get("bee_hive_tugasan", {})) == TYPE_DICTIONARY:
					tugs = (tamb.get("bee_hive_tugasan", {}) as Dictionary).duplicate(true)
			bee_hive.append({"x": (n as Node2D).global_position.x, "y": (n as Node2D).global_position.y, "rot": JADUAL.rotasi_nod(n), "tugasan": tugs})
	var plan_bee_hive := []
	for p in _plan_bee_hive:
		if typeof(p) == TYPE_DICTIONARY:
			plan_bee_hive.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0)), "rot": int(p.get("rot", 0))})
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
		smelter_pemain.append({"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "hp": int(s.get("hp", RepairStrukturRef.HP_LALAI)), "craft": s.get("craft", _smelter_pemain_default()).duplicate(true), "rot": int(s.get("rot", 0))})
	var plan_smelter := []
	for p in _plan_smelter:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		plan_smelter.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))})
	var charging_station := []
	for s in _charging_station:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		charging_station.append({"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "hp": int(s.get("hp", RepairStrukturRef.HP_LALAI)), "rot": int(s.get("rot", 0))})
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
		fabricator_pemain.append({"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "hp": int(s.get("hp", RepairStrukturRef.HP_LALAI)), "craft": s.get("craft", _fabricator_pemain_default()).duplicate(true), "rot": int(s.get("rot", 0))})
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
		kitchen_pemain.append({"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "hp": int(s.get("hp", RepairStrukturRef.HP_LALAI)), "craft": s.get("craft", _kitchen_pemain_default()).duplicate(true), "rot": int(s.get("rot", 0))})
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
			"rot": int(s.get("rot", 0)),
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
		turret.append({"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "hp": int(s.get("hp", 15)), "rot": int(s.get("rot", 0))})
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
	var penyelidikan_storan := _research_storage_payload()
	var factory := _factory_snapshot()
	var plan_factory := _factory_snapshot_plan()
	var upgrade_station := []
	for s in _upgrade_station:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		upgrade_station.append({"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "hp": int(s.get("hp", RepairStrukturRef.HP_LALAI)), "rot": int(s.get("rot", 0))})
	var plan_upgrade_station := []
	for p in _plan_upgrade_station:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		plan_upgrade_station.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))})
	_hantar(id, _snap_berikut({"type": "snapshot_binaan", "inverter": inv, "solar": solar, "plan_inverter": plan_inv, "plan_solar": plan_sol, "oxygen_diffuser": oxygen_diffuser, "plan_oxygen_diffuser": plan_oxygen_diffuser, "bee_hive": bee_hive, "plan_bee_hive": plan_bee_hive, "smelter_pemain": smelter_pemain, "plan_smelter": plan_smelter, "charging_station": charging_station, "plan_charging_station": plan_charging_station, "fabricator_pemain": fabricator_pemain, "plan_fabricator": plan_fabricator, "fabricator_neutral": fabricator_neutral, "kitchen_pemain": kitchen_pemain, "plan_kitchen": plan_kitchen, "kitchen_neutral": kitchen_neutral, "storage": storage, "plan_storage": plan_storage, "turret": turret, "plan_turret": plan_turret, "research": research, "plan_research": plan_research, "penyelidikan": penyelidikan, "penyelidikan_storan": penyelidikan_storan, "factory": factory, "plan_factory": plan_factory, "upgrade_station": upgrade_station, "plan_upgrade_station": plan_upgrade_station}))



# ----------------------------------------------------------
# Putar perabot siap (rotation 0/90/180/270)
# ----------------------------------------------------------
const KUMPULAN_PERABOT_PUTAR := ["Furniture", "PowerInverter", "StesenCas", "Smelter", "Storage", "Turret", "ResearchTable", "SpaceFactory", "UpgradeStation", "BeeHive"]

func _cari_perabot_putar(pos: Vector2) -> Node2D:
	var terbaik: Node2D = null
	var jarak_terbaik := 9.0
	if _dunia == null or not is_instance_valid(_dunia):
		return null
	var dilihat := {}
	for kumpulan in KUMPULAN_PERABOT_PUTAR:
		for n in _dunia.get_tree().get_nodes_in_group(kumpulan):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if n.is_queued_for_deletion():
				continue
			if dilihat.has(n.get_instance_id()):
				continue
			dilihat[n.get_instance_id()] = true
			var jarak := (n as Node2D).global_position.distance_to(pos)
			if jarak <= jarak_terbaik:
				jarak_terbaik = jarak
				terbaik = n as Node2D
	return terbaik

func _kemas_keadaan_putar(pos_lama: Vector2, pos_baru: Vector2, rot: int) -> void:
	var senarai := [
		["_solar", "_simpan_solar"],
		["_smelter_pemain", "_simpan_smelter_pemain"],
		["_charging_station", "_simpan_charging_station"],
		["_fabricator_pemain", "_simpan_fabricator_pemain"],
		["_kitchen_pemain", "_simpan_kitchen_pemain"],
		["_storage", "_simpan_storage"],
		["_turret", "_simpan_turret"],
		["_research_meja", "_simpan_research"],
		["_bee_hive", "_simpan_bee_hive"],
		["_factory", "_simpan_factory"],
		["_upgrade_station", "_simpan_upgrade_station_pemain"],
	]
	for pasangan in senarai:
		var nama_array := str(pasangan[0])
		var nama_simpan := str(pasangan[1])
		var arr = get(nama_array)
		var berubah := false
		if typeof(arr) == TYPE_ARRAY:
			for e in arr:
				if typeof(e) != TYPE_DICTIONARY:
					continue
				var ep := Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
				if ep.distance_to(pos_lama) <= 8.0:
					e["x"] = pos_baru.x
					e["y"] = pos_baru.y
					e["rot"] = rot
					berubah = true
		if berubah:
			if has_method(nama_simpan):
				call(nama_simpan)

func _perabot_putar(_id: int, _data: Dictionary) -> void:
	# Rotation hanya disimpan semasa placement; perabot siap tidak boleh diputar.
	return

