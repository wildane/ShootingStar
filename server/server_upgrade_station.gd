extends "res://server/server_factory.gd"

## Modul Upgrade Station server: plan, bina, baiki, roboh dan aksi upgrade Gun.
## Aksi guna GunUpgrade.gd yang sama dengan SP (kos, syarat, mutasi data).

const UpgradeStationActualRef := preload("res://scene/level_3/build_system/upgrade_station/upgrade_station_actual.gd")
const FAIL_UPGRADE_PEMAIN := "user://upgrade_station_pemain_state.json"
const FAIL_UPGRADE_PLAN := "user://upgrade_station_plan_state.json"
const SCENE_UPGRADE_STATION := "res://scene/level_3/build_system/upgrade_station/UpgradeStation_Actual.tscn"

var _upgrade_station: Array = [] # Array of {x, y, hp}
var _plan_upgrade_station: Array = [] # Array of {x, y}

func _muat_upgrade_station_pemain() -> void:
	_upgrade_station.clear()
	if not FileAccess.file_exists(FAIL_UPGRADE_PEMAIN):
		return
	var f := FileAccess.open(FAIL_UPGRADE_PEMAIN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	var induk: Node = _dunia.get_node_or_null("Y_Sort_Container") if _dunia != null else null
	if induk == null:
		induk = _dunia
	var scene := load(SCENE_UPGRADE_STATION) as PackedScene
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		var hp_val := int(e.get("hp", RepairStrukturRef.HP_LALAI))
		var rot_val := int(e.get("rot", 0))
		_upgrade_station.append({"x": pos.x, "y": pos.y, "hp": hp_val, "rot": rot_val})
		if scene == null or induk == null:
			continue
		var nod := scene.instantiate() as Node2D
		induk.add_child(nod)
		nod.global_position = pos
		nod.rotation = deg_to_rad(float(rot_val))
		JADUAL.sedia_actual(nod)
		nod.set_meta("server_spawned", true)
		nod.set_meta(RepairStrukturRef.KUNCI_HP, hp_val)
		var hpmax := RepairStrukturRef.hp_maks(nod)
		if hpmax < 1:
			hpmax = RepairStrukturRef.HP_LALAI
		if hp_val > hpmax:
			hpmax = hp_val
		nod.set_meta(RepairStrukturRef.KUNCI_MAKS, hpmax)
	print("[Server] %d upgrade station dimuatkan" % _upgrade_station.size())

func _simpan_upgrade_station_pemain() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var senarai: Array = []
	for n in _dunia.get_tree().get_nodes_in_group("UpgradeStation"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if n.is_queued_for_deletion():
			continue
		var hp_val := int(n.get_meta(RepairStrukturRef.KUNCI_HP, RepairStrukturRef.HP_LALAI))
		senarai.append({"x": (n as Node2D).global_position.x, "y": (n as Node2D).global_position.y, "hp": hp_val, "rot": JADUAL.rotasi_nod(n)})
	var f := FileAccess.open(FAIL_UPGRADE_PEMAIN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(senarai))
	f.close()

func _muat_upgrade_station_plan() -> void:
	_plan_upgrade_station.clear()
	if not FileAccess.file_exists(FAIL_UPGRADE_PLAN):
		return
	var f := FileAccess.open(FAIL_UPGRADE_PLAN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		_plan_upgrade_station.append({"x": float(e.get("x", 0.0)), "y": float(e.get("y", 0.0))})

func _simpan_upgrade_station_plan() -> void:
	var f := FileAccess.open(FAIL_UPGRADE_PLAN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_plan_upgrade_station))
	f.close()

func _upgrade_station_plan(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for p in _plan_upgrade_station:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			return
	_plan_upgrade_station.append({"x": pos.x, "y": pos.y})
	_simpan_upgrade_station_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "upgrade_station_plan", "x": pos.x, "y": pos.y})
	siar_bunyi("rancang_ok", pos, -7.0, 1.0, true, id)

func _upgrade_station_plan_hapus(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var i := 0
	while i < _plan_upgrade_station.size():
		if Vector2(float(_plan_upgrade_station[i]["x"]), float(_plan_upgrade_station[i]["y"])).distance_to(pos) <= 8.0:
			_plan_upgrade_station.remove_at(i)
		else:
			i += 1
	_simpan_upgrade_station_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "upgrade_station_plan_hapus", "x": pos.x, "y": pos.y})

func _upgrade_station_bina(id: int, data: Dictionary) -> void:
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
	var ada_plan := false
	for p in _plan_upgrade_station:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			ada_plan = true
			break
	if not ada_plan:
		_hantar(id, {"type": "ralat", "mesej": "plan tiada"})
		return
	for s in _upgrade_station:
		if typeof(s) == TYPE_DICTIONARY and Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			_hantar(id, {"type": "ralat", "mesej": "tempat diduduki"})
			return
	var kos: Array = UpgradeStationActualRef.kos_bina_data()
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
	var scene := load(SCENE_UPGRADE_STATION) as PackedScene
	if scene == null:
		for d in kos:
			_inventori_tambah(email, d, int(d["jumlah"]))
		_hantar_inventori(id)
		return
	var induk: Node = _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var nod := scene.instantiate() as Node2D
	induk.add_child(nod)
	nod.global_position = pos
	nod.rotation = deg_to_rad(float(rotasi))
	JADUAL.sedia_actual(nod)
	nod.set_meta("server_spawned", true)
	var hp_maks := RepairStrukturRef.hp_maks(nod)
	nod.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	nod.set_meta(RepairStrukturRef.KUNCI_MAKS, hp_maks)
	var i := 0
	while i < _plan_upgrade_station.size():
		if Vector2(float(_plan_upgrade_station[i]["x"]), float(_plan_upgrade_station[i]["y"])).distance_to(pos) <= 8.0:
			_plan_upgrade_station.remove_at(i)
		else:
			i += 1
	_simpan_upgrade_station_plan()
	_upgrade_station.append({"x": pos.x, "y": pos.y, "hp": hp_maks, "rot": rotasi})
	_simpan_upgrade_station_pemain()
	_hantar_inventori(id)
	for kid in _klien.keys():
		var cid := int(kid)
		if _klien[cid].get("siap", false):
			_hantar(cid, {"type": "kesan", "kesan": "upgrade_station_bina", "x": pos.x, "y": pos.y, "hp": hp_maks, "rot": rotasi})
			_hantar(cid, {"type": "kesan", "kesan": "upgrade_station_plan_hapus", "x": pos.x, "y": pos.y, "rot": rotasi})

func _upgrade_station_repair(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var nod: Node = null
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("UpgradeStation"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if not bool(n.get_meta("server_spawned", false)):
				continue
			if (n as Node2D).global_position.distance_to(pos) <= 8.0:
				nod = n
				break
	if nod == null:
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((nod as Node2D).global_position) > 200.0:
			return
	if not RepairStrukturRef.rosak(nod):
		return
	var kos := RepairStrukturRef.kos_repair(nod, _faktor_repair_struktur_email(email))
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
	var hp_maks := RepairStrukturRef.hp_maks(nod)
	nod.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	for s in _upgrade_station:
		if typeof(s) == TYPE_DICTIONARY and Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to(pos) <= 8.0:
			s["hp"] = hp_maks
	_simpan_upgrade_station_pemain()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "upgrade_station_hp", "x": pos.x, "y": pos.y, "hp": hp_maks})

func _upgrade_station_demolish(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var nod: Node = null
	var tanpa_meta := false
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("UpgradeStation"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if (n as Node2D).global_position.distance_to(pos) > 8.0:
				continue
			if not bool(n.get_meta("server_spawned", false)):
				tanpa_meta = true
				continue
			nod = n
			break
	if nod == null:
		_hantar(id, {"type": "ralat", "mesej": "bukan struktur server" if tanpa_meta else "nod tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((nod as Node2D).global_position) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var damaged := RepairStrukturRef.rosak(nod)
	if not damaged:
		var kos: Array = UpgradeStationActualRef.kos_bina_data()
		for bahan in kos:
			var item := {
				"id": str(bahan.get("id", "")),
				"nama": str(bahan.get("nama", "")),
				"ikon_path": str(bahan.get("ikon_path", "")),
				"scene_path": str(bahan.get("scene_path", "")),
			}
			_inventori_tambah(email, item, int(bahan.get("jumlah", 0)))
	var spos := (nod as Node2D).global_position
	nod.queue_free()
	var i := 0
	while i < _upgrade_station.size():
		if typeof(_upgrade_station[i]) == TYPE_DICTIONARY and Vector2(float(_upgrade_station[i]["x"]), float(_upgrade_station[i]["y"])).distance_to(spos) <= 8.0:
			_upgrade_station.remove_at(i)
		else:
			i += 1
	_simpan_upgrade_station_pemain()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "upgrade_station_hapus", "x": spos.x, "y": spos.y, "rosak": damaged})

## Aksi upgrade Gun: guna logik kongsi GunUpgradeRef sama seperti SP.
func _upgrade_station_aksi(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "" or not _klien.has(id):
		return
	var aksi := str(data.get("aksi", ""))
	var hasil: Dictionary = {"ok": false, "sebab": "Unknown action"}
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
	if ppos.distance_to(pos) > 200.0:
		_hantar(id, {"type": "kesan", "kesan": "upgrade_station_hasil", "ok": false, "mesej": "Too far away"})
		return
	var sumber := str(data.get("sumber", "inv"))
	var klien: Dictionary = _klien[id]
	var berjaya := false
	if sumber == "inv":
		var senarai = _konteks_inventori_email(email)
		if typeof(senarai) == TYPE_ARRAY:
			hasil = GunUpgradeRef.cuba_inventori(senarai, str(data.get("uid", "")), aksi)
			if bool(hasil.get("ok", false)):
				_inventori_klien[email] = senarai
				_inventori_kotor = true
				_simpan_inventori()
				_hantar_inventori(id)
				berjaya = true
	else:
		var slot := str(data.get("slot", ""))
		if slot == "left_hand" or slot == "right_hand":
			var tw = klien.get("tool_weapon", {})
			var id_item: String = str((tw as Dictionary).get(slot, "")) if typeof(tw) == TYPE_DICTIONARY else ""
			if id_item == GunUpgradeRef.ID_GUN:
				var peta_dura = klien.get("tool_weapon_dura", {})
				if typeof(peta_dura) != TYPE_DICTIONARY:
					peta_dura = {}
				var peta_upg = klien.get("tool_weapon_upgrade", {})
				if typeof(peta_upg) != TYPE_DICTIONARY:
					peta_upg = {}
				var upg_slot = (peta_upg as Dictionary).get(slot, {})
				var data_gun: Dictionary = _data_tool_weapon_server(id_item, upg_slot)
				DurabilityRef.set_nilai(data_gun, int((peta_dura as Dictionary).get(slot, DurabilityRef.MAX)))
				var senarai = _konteks_inventori_email(email)
				if typeof(senarai) == TYPE_ARRAY:
					hasil = GunUpgradeRef.cuba_aksi(data_gun, senarai, aksi)
					if bool(hasil.get("ok", false)):
						(peta_upg as Dictionary)[slot] = GunUpgradeRef.data_upgrade(data_gun)
						(peta_dura as Dictionary)[slot] = DurabilityRef.nilai(data_gun)
						klien["tool_weapon_upgrade"] = peta_upg
						klien["tool_weapon_dura"] = peta_dura
						_inventori_klien[email] = senarai
						_inventori_kotor = true
						_simpan_inventori()
						_hantar_inventori(id)
						_hantar_equip_dura(id)
						if has_method("_simpan_lokasi_klien"):
							call("_simpan_lokasi_klien", id)
						berjaya = true
	var mesej := ""
	if berjaya:
		mesej = "Lamp installed." if aksi == GunUpgradeRef.AKSI_LAMP else "Durability upgraded."
	else:
		mesej = str(hasil.get("sebab", "Cannot upgrade"))
	_hantar(id, {"type": "kesan", "kesan": "upgrade_station_hasil", "ok": berjaya, "mesej": mesej})
