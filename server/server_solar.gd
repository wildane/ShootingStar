extends "res://server/server_inverter.gd"

## Modul solar server: plan, bina, baiki, HP, hancur dan roboh solar.

func _solar_plan(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for p in _plan_solar:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			return
	_plan_solar.append({"x": pos.x, "y": pos.y})
	_simpan_solar_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "solar_plan", "x": pos.x, "y": pos.y})
	siar_bunyi("rancang_ok", pos, -7.0, 1.0, true, id)

func _solar_set_hp(pos: Vector2, hp: int) -> void:
	for s in _solar:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			s["hp"] = hp
	_simpan_solar()
	for cid in _klien.keys():
		if _klien[cid]["siap"]:
			_hantar(cid, {"type": "kesan", "kesan": "solar_hp", "x": pos.x, "y": pos.y, "hp": hp})

func _solar_hancur_server(pos: Vector2) -> void:
	# Buang dari state.
	var i := 0
	while i < _solar.size():
		if Vector2(float(_solar[i]["x"]), float(_solar[i]["y"])).distance_to(pos) <= 8.0:
			_solar.remove_at(i)
		else:
			i += 1
	_simpan_solar()
	PowerGrid.tanda_kotor_semua("solar_hancur")
	_hantar_power()
	for cid in _klien.keys():
		if _klien[cid]["siap"]:
			_hantar(cid, {"type": "kesan", "kesan": "solar_hapus", "x": pos.x, "y": pos.y, "rosak": true})

func _solar_repair(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var solar: Node = null
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("SolarModule"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if (n as Node2D).global_position.distance_to(pos) <= 8.0:
				solar = n
				break
	if solar == null:
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((solar as Node2D).global_position) > 200.0:
			return
	if not RepairStrukturRef.rosak(solar):
		return
	var kos := RepairStrukturRef.kos_repair(solar, _faktor_repair_struktur_email(email))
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
	var hp_maks := RepairStrukturRef.hp_maks(solar)
	solar.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	# Simpan HP ke state.
	for s in _solar:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			s["hp"] = hp_maks
	_simpan_solar()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid]["siap"]:
			_hantar(cid, {"type": "kesan", "kesan": "solar_hp", "x": pos.x, "y": pos.y, "hp": hp_maks})

func _solar_demolish(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var solar: Node = null
	var tanpa_meta := false
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("SolarModule"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if (n as Node2D).global_position.distance_to(pos) > 8.0:
				continue
			if not bool(n.get_meta("server_spawned", false)):
				tanpa_meta = true
				continue
			solar = n
			break
	if solar == null:
		_hantar(id, {"type": "ralat", "mesej": "bukan struktur server" if tanpa_meta else "nod tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((solar as Node2D).global_position) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var damaged := RepairStrukturRef.rosak(solar)
	if not damaged:
		var kos := BahanBinaan.bahan_binaan(solar)
		for bahan in kos:
			if typeof(bahan) != TYPE_DICTIONARY:
				continue
			var item := {
				"id": str(bahan.get("id", "")),
				"nama": str(bahan.get("nama", "")),
				"ikon_path": "",
				"scene_path": str(bahan.get("scene_path", "")),
			}
			var d2 := {}
			for kd in SolarActualRef.kos_bina_data():
				if str(kd.get("id", "")) == str(bahan.get("id", "")):
					d2 = kd
					break
			if not d2.is_empty():
				item["ikon_path"] = str(d2.get("ikon_path", ""))
			_inventori_tambah(email, item, int(bahan.get("diperlukan", 0)))
	PowerGrid.nyahdaftar_solar(solar)
	var spos := (solar as Node2D).global_position
	solar.queue_free()
	# Buang dari state.
	var i := 0
	while i < _solar.size():
		if Vector2(float(_solar[i]["x"]), float(_solar[i]["y"])).distance_to(spos) <= 8.0:
			_solar.remove_at(i)
		else:
			i += 1
	_simpan_solar()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid]["siap"]:
			_hantar(cid, {"type": "kesan", "kesan": "solar_hapus", "x": spos.x, "y": spos.y, "rosak": damaged})
	PowerGrid.tanda_kotor_semua("solar_demolish")
	_hantar_power()

func _solar_plan_hapus(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var i := 0
	while i < _plan_solar.size():
		if Vector2(float(_plan_solar[i]["x"]), float(_plan_solar[i]["y"])).distance_to(pos) <= 8.0:
			_plan_solar.remove_at(i)
		else:
			i += 1
	_simpan_solar_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "solar_plan_hapus", "x": pos.x, "y": pos.y})

func _solar_bina(id: int, data: Dictionary) -> void:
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
	for s in _solar:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			_hantar(id, {"type": "ralat", "mesej": "tempat diduduki"})
			return
	var kos: Array = SolarActualRef.kos_bina_data()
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
	var scene := load("res://scene/level_3/build_system/SolarModule/SolarModuleActual.tscn") as PackedScene
	if scene == null:
		for d in kos:
			_inventori_tambah(email, d, int(d["jumlah"]))
		_hantar_inventori(id)
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var solar := scene.instantiate() as Node2D
	induk.add_child(solar)
	solar.global_position = pos
	solar.rotation = deg_to_rad(float(rotasi))
	JADUAL.sedia_actual(solar)
	solar.set_meta("server_spawned", true)
	var hp_maks := 2
	if RepairStrukturRef != null:
		hp_maks = RepairStrukturRef.hp_maks(solar)
	solar.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	solar.set_meta(RepairStrukturRef.KUNCI_MAKS, hp_maks)
	for cid in _klien.keys():
		if _klien[cid]["siap"]:
			_hantar(cid, {"type": "kesan", "kesan": "solar_bina", "x": pos.x, "y": pos.y, "hp": hp_maks, "rot": rotasi})
	_hantar_inventori(id)
	_solar.append({"x": pos.x, "y": pos.y, "hp": hp_maks, "rot": rotasi})
	_simpan_solar()
	# Buang plan solar jika ada pada posisi ini.
	var i := 0
	while i < _plan_solar.size():
		if Vector2(float(_plan_solar[i]["x"]), float(_plan_solar[i]["y"])).distance_to(pos) <= 8.0:
			_plan_solar.remove_at(i)
		else:
			i += 1
	_simpan_solar_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "solar_plan_hapus", "x": pos.x, "y": pos.y, "rot": rotasi})
	PowerGrid.tanda_kotor_semua("solar_bina")
	_hantar_power()
