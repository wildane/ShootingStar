extends "res://server/server_solar.gd"

## Modul charging station server: state, plan, bina, baiki, hancur dan roboh.

const FAIL_CHARGER := "user://charging_station_state.json"
const FAIL_CHARGER_PLAN := "user://charging_station_plan_state.json"
var _charging_station: Array = [] # Array of {x, y, hp}
var _plan_charging_station: Array = [] # Array of {x, y}

func _muat_charging_station() -> void:
	_charging_station.clear()
	if not FileAccess.file_exists(FAIL_CHARGER):
		return
	var f := FileAccess.open(FAIL_CHARGER, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var scene := load("res://scene/level_3/build_system/ChargingStation/ChargingStationActual.tscn") as PackedScene
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		var hp_val := int(e.get("hp", RepairStrukturRef.HP_LALAI))
		var rot_val := int(e.get("rot", 0))
		_charging_station.append({"x": pos.x, "y": pos.y, "hp": hp_val, "rot": rot_val})
		if scene == null or induk == null:
			continue
		var charger := scene.instantiate() as Node2D
		induk.add_child(charger)
		charger.global_position = pos
		charger.rotation = deg_to_rad(float(rot_val))
		JADUAL.sedia_actual(charger)
		charger.set_meta("server_spawned", true)
		charger.set_meta(RepairStrukturRef.KUNCI_HP, hp_val)
		var hpmax := RepairStrukturRef.hp_maks(charger)
		if hpmax < 1:
			hpmax = RepairStrukturRef.HP_LALAI
		if hp_val > hpmax:
			hpmax = hp_val
		charger.set_meta(RepairStrukturRef.KUNCI_MAKS, hpmax)
	print("[Server] %d charging station dimuatkan" % _charging_station.size())

func _simpan_charging_station() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var senarai: Array = []
	for n in _dunia.get_tree().get_nodes_in_group("StesenCas"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if n.is_queued_for_deletion():
			continue
		var hp_val := int(n.get_meta("hp_serangan", RepairStrukturRef.HP_LALAI))
		senarai.append({"x": (n as Node2D).global_position.x, "y": (n as Node2D).global_position.y, "hp": hp_val, "rot": JADUAL.rotasi_nod(n)})
	var f := FileAccess.open(FAIL_CHARGER, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(senarai))
	f.close()

func _muat_charging_station_plan() -> void:
	_plan_charging_station.clear()
	if not FileAccess.file_exists(FAIL_CHARGER_PLAN):
		return
	var f := FileAccess.open(FAIL_CHARGER_PLAN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		_plan_charging_station.append({"x": float(e.get("x", 0.0)), "y": float(e.get("y", 0.0))})

func _simpan_charging_station_plan() -> void:
	var f := FileAccess.open(FAIL_CHARGER_PLAN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_plan_charging_station))
	f.close()

func _charging_station_repair(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var charger: Node = null
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("StesenCas"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if not bool(n.get_meta("server_spawned", false)):
				continue
			if (n as Node2D).global_position.distance_to(pos) <= 8.0:
				charger = n
				break
	if charger == null:
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((charger as Node2D).global_position) > 200.0:
			return
	if not RepairStrukturRef.rosak(charger):
		return
	var kos := RepairStrukturRef.kos_repair(charger, _faktor_repair_struktur_email(email))
	for d in kos:
		if _inventori_bilangan(email, str(d.get("id", ""))) < int(d.get("diperlukan", 0)):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup"})
			return
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d.get("id", "")), int(d.get("diperlukan", 0))):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik.get("diperlukan", 0)))
			_hantar_inventori(id)
			return
	var hp_maks := RepairStrukturRef.hp_maks(charger)
	charger.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	for s in _charging_station:
		if Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to(pos) <= 8.0:
			s["hp"] = hp_maks
	_simpan_charging_station()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid]["siap"]:
			_hantar(cid, {"type": "kesan", "kesan": "charging_station_hp", "x": pos.x, "y": pos.y, "hp": hp_maks})

func _charging_station_hancur_server(pos: Vector2) -> void:
	var charger: Node = null
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("StesenCas"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if not bool(n.get_meta("server_spawned", false)):
				continue
			if (n as Node2D).global_position.distance_to(pos) <= 8.0:
				charger = n
				break
	if charger != null:
		PowerGrid.nyahdaftar_perabot(charger)
		if not charger.is_queued_for_deletion():
			charger.queue_free()
	var i := 0
	while i < _charging_station.size():
		if Vector2(float(_charging_station[i]["x"]), float(_charging_station[i]["y"])).distance_to(pos) <= 8.0:
			_charging_station.remove_at(i)
		else:
			i += 1
	_simpan_charging_station()
	PowerGrid.tanda_kotor_semua("charging_station_hancur")
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "charging_station_hapus", "x": pos.x, "y": pos.y, "rosak": true})

func _charging_station_demolish(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var charger: Node = null
	var tanpa_meta := false
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("StesenCas"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if (n as Node2D).global_position.distance_to(pos) > 8.0:
				continue
			if not bool(n.get_meta("server_spawned", false)):
				tanpa_meta = true
				continue
			charger = n
			break
	if charger == null:
		_hantar(id, {"type": "ralat", "mesej": "bukan struktur server" if tanpa_meta else "nod tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((charger as Node2D).global_position) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var damaged := RepairStrukturRef.rosak(charger)
	if not damaged:
		var kos := ChargingStationActualRef.kos_bina_data()
		for bahan in kos:
			var item := {
				"id": str(bahan.get("id", "")),
				"nama": str(bahan.get("nama", "")),
				"ikon_path": str(bahan.get("ikon_path", "")),
				"scene_path": str(bahan.get("scene_path", "")),
			}
			_inventori_tambah(email, item, int(bahan.get("jumlah", 0)))
	PowerGrid.nyahdaftar_perabot(charger)
	var spos := (charger as Node2D).global_position
	charger.queue_free()
	var i := 0
	while i < _charging_station.size():
		if Vector2(float(_charging_station[i]["x"]), float(_charging_station[i]["y"])).distance_to(spos) <= 8.0:
			_charging_station.remove_at(i)
		else:
			i += 1
	_simpan_charging_station()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid]["siap"]:
			_hantar(int(cid), {"type": "kesan", "kesan": "charging_station_hapus", "x": spos.x, "y": spos.y, "rosak": damaged})
	PowerGrid.tanda_kotor_semua("charging_station_demolish")

func _charging_station_plan(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for p in _plan_charging_station:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			return
	_plan_charging_station.append({"x": pos.x, "y": pos.y})
	_simpan_charging_station_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "charging_station_plan", "x": pos.x, "y": pos.y})
	siar_bunyi("rancang_ok", pos, -7.0, 1.0, true, id)

func _charging_station_plan_hapus(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var i := 0
	while i < _plan_charging_station.size():
		if Vector2(float(_plan_charging_station[i]["x"]), float(_plan_charging_station[i]["y"])).distance_to(pos) <= 8.0:
			_plan_charging_station.remove_at(i)
		else:
			i += 1
	_simpan_charging_station_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "charging_station_plan_hapus", "x": pos.x, "y": pos.y})

func _charging_station_bina(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		_hantar(id, {"type": "ralat", "mesej": "email kosong"})
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var rotasi := int(data.get("rot", 0))
	if _dunia == null or not is_instance_valid(_dunia):
		_hantar(id, {"type": "ralat", "mesej": "dunia tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(pos) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	# plan mesti wujud
	var ada_plan := false
	for p in _plan_charging_station:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			ada_plan = true
			break
	if not ada_plan:
		_hantar(id, {"type": "ralat", "mesej": "plan tiada"})
		return
	for s in _charging_station:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			_hantar(id, {"type": "ralat", "mesej": "tempat diduduki"})
			return
	var kos: Array = ChargingStationActualRef.kos_bina_data()
	for d in kos:
		if _inventori_bilangan(email, str(d["id"])) < int(d["jumlah"]):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup: " + str(d["id"])})
			return
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d["id"]), int(d["jumlah"])):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik["jumlah"]))
			_hantar_inventori(id)
			return
	var scene := load("res://scene/level_3/build_system/ChargingStation/ChargingStationActual.tscn") as PackedScene
	if scene == null:
		for d in kos:
			_inventori_tambah(email, d, int(d["jumlah"]))
		_hantar_inventori(id)
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var charger := scene.instantiate() as Node2D
	induk.add_child(charger)
	charger.global_position = pos
	charger.rotation = deg_to_rad(float(rotasi))
	JADUAL.sedia_actual(charger)
	charger.set_meta("server_spawned", true)
	var hp_maks := RepairStrukturRef.hp_maks(charger)
	charger.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	charger.set_meta(RepairStrukturRef.KUNCI_MAKS, hp_maks)
	# buang plan
	var i := 0
	while i < _plan_charging_station.size():
		if Vector2(float(_plan_charging_station[i]["x"]), float(_plan_charging_station[i]["y"])).distance_to(pos) <= 8.0:
			_plan_charging_station.remove_at(i)
		else:
			i += 1
	_simpan_charging_station_plan()
	_charging_station.append({"x": pos.x, "y": pos.y, "hp": hp_maks, "rot": rotasi})
	_simpan_charging_station()
	_hantar_inventori(id)
	for kid in _klien.keys():
		var cid := int(kid)
		if _klien[cid].get("siap", false):
			_hantar(cid, {"type": "kesan", "kesan": "charging_station_bina", "x": pos.x, "y": pos.y, "hp": hp_maks, "rot": rotasi})
			_hantar(cid, {"type": "kesan", "kesan": "charging_station_plan_hapus", "x": pos.x, "y": pos.y, "rot": rotasi})
