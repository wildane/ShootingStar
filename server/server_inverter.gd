extends "res://server/server_listrik.gd"

## Modul inverter server: plan, bina, baiki, hancur dan roboh inverter.

func _inverter_plan(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	# Elak duplikat
	for p in _plan_inverter:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			return
	_plan_inverter.append({"x": pos.x, "y": pos.y})
	_simpan_plan()
	# Siar ke semua klien
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "inverter_plan", "x": pos.x, "y": pos.y})
	siar_bunyi("rancang_ok", pos, -7.0, 1.0, true, id)

func _hapus_plan_pada(pos: Vector2) -> void:
	var i := 0
	var buang := false
	while i < _plan_inverter.size():
		if Vector2(float(_plan_inverter[i]["x"]), float(_plan_inverter[i]["y"])).distance_to(pos) <= 8.0:
			_plan_inverter.remove_at(i)
			buang = true
		else:
			i += 1
	if buang:
		_simpan_plan()
		for cid in _klien.keys():
			if _klien[cid]["siap"]:
				_hantar(int(cid), {"type": "kesan", "kesan": "inverter_plan_hapus", "x": pos.x, "y": pos.y})

func _inverter_plan_hapus(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var i := 0
	while i < _plan_inverter.size():
		if Vector2(float(_plan_inverter[i]["x"]), float(_plan_inverter[i]["y"])).distance_to(pos) <= 8.0:
			_plan_inverter.remove_at(i)
		else:
			i += 1
	_simpan_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "inverter_plan_hapus", "x": pos.x, "y": pos.y})

func _inverter_bina(id: int, data: Dictionary) -> void:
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
	for n in _dunia.get_tree().get_nodes_in_group("PowerInverter"):
		if is_instance_valid(n) and n is Node2D and (n as Node2D).global_position.distance_to(pos) <= 8.0:
			_hantar(id, {"type": "ralat", "mesej": "tempat diduduki"})
			return
	var kos: Array = InverterActualRef.kos_bina_data()
	# Semak bahan dulu
	for d in kos:
		if _inventori_bilangan(email, str(d["id"])) < int(d["jumlah"]):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup: " + str(d["id"])})
			return
	# Tolak bahan (sumber kos sama dengan singleplayer)
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d["id"]), int(d["jumlah"])):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik["jumlah"]))
			_hantar_inventori(id)
			return
	var scene := load("res://scene/level_3/build_system/PowerInverter/PowerInverterActual.tscn") as PackedScene
	if scene == null:
		for d in kos:
			_inventori_tambah(email, d, int(d["jumlah"]))
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var inv := scene.instantiate() as Node2D
	induk.add_child(inv)
	inv.global_position = pos
	inv.rotation = deg_to_rad(float(rotasi))
	JADUAL.sedia_actual(inv)
	inv.set_meta("server_spawned", true)
	_skill_catat_klien(id, "power_use", 1)
	for cid in _klien.keys():
		if _klien[cid]["siap"]:
			_hantar(cid, {"type": "kesan", "kesan": "inverter_bina", "x": pos.x, "y": pos.y, "rot": rotasi})
	_hantar_inventori(id)
	_hapus_plan_pada(pos)
	_simpan_inverter()

func _inverter_repair(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var inv: Node = null
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("PowerInverter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if (n as Node2D).global_position.distance_to(pos) <= 8.0:
				inv = n
				break
	if inv == null:
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((inv as Node2D).global_position) > 200.0:
			return
	if not RepairStrukturRef.rosak(inv):
		return
	var kos := RepairStrukturRef.kos_repair(inv, _faktor_repair_struktur_email(email))
	for d in kos:
		if _inventori_bilangan(email, str(d.get("id", ""))) < int(d.get("diperlukan", 0)):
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
	var hp_maks := RepairStrukturRef.hp_maks(inv)
	inv.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	for cid in _klien.keys():
		if _klien[cid]["siap"]:
			_hantar(cid, {"type": "kesan", "kesan": "inverter_hp", "x": pos.x, "y": pos.y, "hp": hp_maks})

func _inverter_hancur_server(pos: Vector2) -> void:
	var inv: Node = null
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("PowerInverter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if not bool(n.get_meta("server_spawned", false)):
				continue
			if (n as Node2D).global_position.distance_to(pos) <= 8.0:
				inv = n
				break
	if inv != null:
		PowerGrid.nyahdaftar_inverter(inv)
		if not inv.is_queued_for_deletion():
			inv.queue_free()
	_simpan_inverter()
	PowerGrid.tanda_kotor_semua("inverter_hancur")
	_hantar_power()
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "inverter_hapus", "x": pos.x, "y": pos.y, "rosak": true})

func _inverter_demolish(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var inv: Node = null
	var tanpa_meta := false
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("PowerInverter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if (n as Node2D).global_position.distance_to(pos) > 8.0:
				continue
			if not bool(n.get_meta("server_spawned", false)):
				tanpa_meta = true
				continue
			inv = n
			break
	if inv == null:
		_hantar(id, {"type": "ralat", "mesej": "bukan struktur server" if tanpa_meta else "nod tiada"})
		return
	# Semak jarak pemain ke inverter.
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((inv as Node2D).global_position) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var damaged := RepairStrukturRef.rosak(inv)
	if not damaged:
		var kos := BahanBinaan.bahan_binaan(inv)
		for bahan in kos:
			if typeof(bahan) != TYPE_DICTIONARY:
				continue
			var item := {
				"id": str(bahan.get("id", "")),
				"nama": str(bahan.get("nama", "")),
				"ikon_path": "",
				"scene_path": str(bahan.get("scene_path", "")),
			}
			# ikon_path dari kos_bina_data jika ada
			var d2 := {}
			for kd in InverterActualRef.kos_bina_data():
				if str(kd.get("id", "")) == str(bahan.get("id", "")):
					d2 = kd
					break
			if not d2.is_empty():
				item["ikon_path"] = str(d2.get("ikon_path", ""))
			_inventori_tambah(email, item, int(bahan.get("diperlukan", 0)))
	PowerGrid.nyahdaftar_inverter(inv)
	var ipos := (inv as Node2D).global_position
	inv.queue_free()
	_simpan_inverter()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid]["siap"]:
			_hantar(cid, {"type": "kesan", "kesan": "inverter_hapus", "x": ipos.x, "y": ipos.y, "rosak": damaged})
