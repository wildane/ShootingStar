extends "res://server/server_cas.gd"

## Modul turret server (Part 6): state, plan, bina, baiki, hancur, roboh, sasaran
## dan peluru turret yang disimulasikan server. Klien hanya hantar input;
## TurretActual server menjalankan logik sasaran/cooldown yang sama dengan
## singleplayer, manakala modul ini mengurus state, kos dan peluru.

const FAIL_TURRET := "user://turret_state.json"
const FAIL_TURRET_PLAN := "user://turret_plan_state.json"
const TURRET_SCENE := "res://scene/level_3/build_system/turret/TurretActual.tscn"
const PELURU_TURRET_SPEED := 200.0
const PELURU_TURRET_MASK := 138
const JARAK_HIT_TURRET := 4.0
const KOS_TURRET := [
	{"id": "item_0001", "nama": "Basic Iron Ore", "ikon_path": "res://scene/Item/0001BasicIronOre/Image_959.png", "scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn", "jumlah": 6},
	{"id": "item_0003", "nama": "Raw Silica", "ikon_path": "res://scene/Item/0003RawSilica/Image_495.png", "scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn", "jumlah": 3},
	{"id": "item_0009", "nama": "Steel", "ikon_path": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn", "jumlah": 2},
	{"id": "item_0007", "nama": "Cosmic Scale", "ikon_path": "res://scene/Item/0007CosmicScale/Image_176.png", "scene_path": "res://scene/Item/0007CosmicScale/0007CosmicScale.tscn", "jumlah": 1},
]

var _turret: Array = [] # Array of {x, y, hp}
var _plan_turret: Array = [] # Array of {x, y}
var _turret_peluru: Array = []
var _id_peluru_turret := 1
var _masa_turret_state := 0.0

# ----------------------------------------------------------
# Cari / state
# ----------------------------------------------------------
func _cari_turret_server(pos: Vector2, radius: float = 8.0) -> Node:
	if _dunia == null or not is_instance_valid(_dunia):
		return null
	for n in _dunia.get_tree().get_nodes_in_group("Turret"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if (n as Node2D).global_position.distance_to(pos) <= radius:
			return n
	return null

func _muat_turret() -> void:
	_turret.clear()
	if not FileAccess.file_exists(FAIL_TURRET):
		return
	var f := FileAccess.open(FAIL_TURRET, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var scene := load(TURRET_SCENE) as PackedScene
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		var hp_val := maxi(1, int(e.get("hp", 15)))
		var rot_val := int(e.get("rot", 0))
		_turret.append({"x": pos.x, "y": pos.y, "hp": hp_val, "rot": rot_val})
		if scene == null or induk == null:
			continue
		var turret := scene.instantiate() as Node2D
		induk.add_child(turret)
		turret.global_position = pos
		turret.rotation = deg_to_rad(float(rot_val))
		JADUAL.sedia_actual(turret)
		turret.set_meta("server_spawned", true)
		var hpmax := RepairStrukturRef.hp_maks(turret)
		if hpmax < 1:
			hpmax = 15
		if hp_val > hpmax:
			hpmax = hp_val
		turret.set_meta(RepairStrukturRef.KUNCI_HP, hp_val)
		turret.set_meta(RepairStrukturRef.KUNCI_MAKS, hpmax)
	print("[Server] %d turret dimuatkan" % _turret.size())

func _simpan_turret() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var senarai: Array = []
	for n in _dunia.get_tree().get_nodes_in_group("Turret"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if n.is_queued_for_deletion():
			continue
		var hp_val := int(n.get_meta(RepairStrukturRef.KUNCI_HP, 15))
		senarai.append({"x": (n as Node2D).global_position.x, "y": (n as Node2D).global_position.y, "hp": hp_val, "rot": JADUAL.rotasi_nod(n)})
	_turret = senarai
	var f := FileAccess.open(FAIL_TURRET, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(senarai))
	f.close()

func _muat_turret_plan() -> void:
	_plan_turret.clear()
	if not FileAccess.file_exists(FAIL_TURRET_PLAN):
		return
	var f := FileAccess.open(FAIL_TURRET_PLAN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		_plan_turret.append({"x": float(e.get("x", 0.0)), "y": float(e.get("y", 0.0))})
	print("[Server] %d plan turret dimuatkan" % _plan_turret.size())

func _simpan_turret_plan() -> void:
	var f := FileAccess.open(FAIL_TURRET_PLAN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_plan_turret))
	f.close()

func _turret_set_hp(pos: Vector2, hp: int) -> void:
	var turret := _cari_turret_server(pos)
	var hp_maks := 15
	if turret != null:
		turret.set_meta(RepairStrukturRef.KUNCI_HP, hp)
		hp_maks = RepairStrukturRef.hp_maks(turret)
	else:
		for t in _turret:
			if Vector2(float(t.get("x", 0.0)), float(t.get("y", 0.0))).distance_to(pos) <= 8.0:
				hp_maks = maxi(1, int(t.get("hp", 15)))
				break
	for t in _turret:
		if Vector2(float(t.get("x", 0.0)), float(t.get("y", 0.0))).distance_to(pos) <= 8.0:
			t["hp"] = hp
	_simpan_turret()
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "turret_hp", "x": pos.x, "y": pos.y, "hp": hp, "hp_maks": hp_maks})

func _turret_hancur_server(pos: Vector2) -> void:
	var turret := _cari_turret_server(pos)
	if turret != null:
		PowerGrid.nyahdaftar_perabot(turret)
		if not turret.is_queued_for_deletion():
			turret.queue_free()
	var i := 0
	while i < _turret.size():
		if Vector2(float(_turret[i].get("x", 0.0)), float(_turret[i].get("y", 0.0))).distance_to(pos) <= 8.0:
			_turret.remove_at(i)
		else:
			i += 1
	_simpan_turret()
	PowerGrid.tanda_kotor_semua("turret_hancur")
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "turret_hapus", "x": pos.x, "y": pos.y, "rosak": true})
	_hantar_power()

func _turret_repair(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var turret := _cari_turret_server(pos)
	if turret == null:
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((turret as Node2D).global_position) > 200.0:
			return
	if not RepairStrukturRef.rosak(turret):
		return
	var kos := RepairStrukturRef.kos_repair(turret, _faktor_repair_struktur_email(email))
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
	var hp_maks := RepairStrukturRef.hp_maks(turret)
	turret.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	if turret.has_meta(RepairStrukturRef.KUNCI_SEDANG):
		turret.remove_meta(RepairStrukturRef.KUNCI_SEDANG)
	for t in _turret:
		if Vector2(float(t.get("x", 0.0)), float(t.get("y", 0.0))).distance_to(pos) <= 8.0:
			t["hp"] = hp_maks
	_simpan_turret()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "turret_hp", "x": pos.x, "y": pos.y, "hp": hp_maks, "hp_maks": hp_maks})

func _turret_demolish(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var turret := _cari_turret_server(pos)
	if turret == null:
		_hantar(id, {"type": "ralat", "mesej": "nod tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((turret as Node2D).global_position) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var damaged := RepairStrukturRef.rosak(turret)
	if not damaged:
		for bahan in KOS_TURRET:
			var item := {
				"id": str(bahan.get("id", "")),
				"nama": str(bahan.get("nama", "")),
				"ikon_path": str(bahan.get("ikon_path", "")),
				"scene_path": str(bahan.get("scene_path", "")),
			}
			_inventori_tambah(email, item, int(bahan.get("jumlah", 0)))
	PowerGrid.nyahdaftar_perabot(turret)
	var spos := (turret as Node2D).global_position
	turret.queue_free()
	var i := 0
	while i < _turret.size():
		if Vector2(float(_turret[i].get("x", 0.0)), float(_turret[i].get("y", 0.0))).distance_to(spos) <= 8.0:
			_turret.remove_at(i)
		else:
			i += 1
	_simpan_turret()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "turret_hapus", "x": spos.x, "y": spos.y, "rosak": damaged})
	PowerGrid.tanda_kotor_semua("turret_demolish")
	_hantar_power()

func _turret_plan(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for p in _plan_turret:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			return
	_plan_turret.append({"x": pos.x, "y": pos.y})
	_simpan_turret_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "turret_plan", "x": pos.x, "y": pos.y})
	siar_bunyi("rancang_ok", pos, -7.0, 1.0, true, id)

func _turret_plan_hapus(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var i := 0
	while i < _plan_turret.size():
		if Vector2(float(_plan_turret[i]["x"]), float(_plan_turret[i]["y"])).distance_to(pos) <= 8.0:
			_plan_turret.remove_at(i)
		else:
			i += 1
	_simpan_turret_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "turret_plan_hapus", "x": pos.x, "y": pos.y})

func _turret_bina(id: int, data: Dictionary) -> void:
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
	for p in _plan_turret:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			ada_plan = true
			break
	if not ada_plan:
		_hantar(id, {"type": "ralat", "mesej": "plan tiada"})
		return
	if _cari_turret_server(pos) != null:
		_hantar(id, {"type": "ralat", "mesej": "tempat diduduki"})
		return
	for d in KOS_TURRET:
		if _inventori_bilangan(email, str(d["id"])) < int(d["jumlah"]):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup: " + str(d["id"])})
			return
	var ditolak: Array = []
	for d in KOS_TURRET:
		if _tolak_bahan_inventori(email, str(d["id"]), int(d["jumlah"])):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik["jumlah"]))
			_hantar_inventori(id)
			return
	var scene := load(TURRET_SCENE) as PackedScene
	if scene == null:
		for d in KOS_TURRET:
			_inventori_tambah(email, d, int(d["jumlah"]))
		_hantar_inventori(id)
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var turret := scene.instantiate() as Node2D
	induk.add_child(turret)
	turret.global_position = pos
	turret.rotation = deg_to_rad(float(rotasi))
	JADUAL.sedia_actual(turret)
	turret.set_meta("server_spawned", true)
	var hp_maks := RepairStrukturRef.hp_maks(turret)
	if hp_maks < 1:
		hp_maks = 15
	turret.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	turret.set_meta(RepairStrukturRef.KUNCI_MAKS, hp_maks)
	var i := 0
	while i < _plan_turret.size():
		if Vector2(float(_plan_turret[i]["x"]), float(_plan_turret[i]["y"])).distance_to(pos) <= 8.0:
			_plan_turret.remove_at(i)
		else:
			i += 1
	_simpan_turret_plan()
	_turret.append({"x": pos.x, "y": pos.y, "hp": hp_maks, "rot": rotasi})
	_simpan_turret()
	_hantar_inventori(id)
	var rot := 0.0
	var sprite = turret.get("sprite")
	if sprite is Node2D:
		rot = (sprite as Node2D).global_rotation
	for kid in _klien.keys():
		var cid := int(kid)
		if _klien[cid].get("siap", false):
			_hantar(cid, {"type": "kesan", "kesan": "turret_bina", "x": pos.x, "y": pos.y, "hp": hp_maks, "hp_maks": hp_maks, "rot": rot, "rotasi": rotasi})
			_hantar(cid, {"type": "kesan", "kesan": "turret_plan_hapus", "x": pos.x, "y": pos.y, "rot": rotasi})
	PowerGrid.tanda_kotor_semua("turret_bina")
	_hantar_power()

# ----------------------------------------------------------
# Peluru turret (server-authoritative)
# ----------------------------------------------------------
func _turret_tembak(turret: Node2D, musuh: Node2D) -> void:
	if turret == null or not is_instance_valid(turret):
		return
	if musuh == null or not is_instance_valid(musuh):
		return
	var arah: Vector2 = (musuh.global_position - turret.global_position).normalized()
	if arah.length() <= 0.001:
		var sprite = turret.get("sprite")
		var rot := 0.0
		if sprite is Node2D:
			rot = (sprite as Node2D).global_rotation
		arah = Vector2.RIGHT.rotated(rot)
	var jarak := 200.0
	if "jarak_tembak" in turret:
		jarak = float(turret.get("jarak_tembak"))
	var damage := 2.0
	if "kerosakan" in turret:
		damage = float(turret.get("kerosakan"))
	var pos_mula: Vector2 = turret.global_position + arah * 12.0
	var pid := _id_peluru_turret
	_id_peluru_turret += 1
	var rid: RID = turret.get_rid()
	if rid.is_valid():
		pass
	_turret_peluru.append({
		"pid": pid, "pos": pos_mula, "mula": pos_mula,
		"speed": PELURU_TURRET_SPEED, "max_range": jarak, "jarak": 0.0,
		"damage": damage, "arah": arah, "rot": arah.angle(),
		"rid": rid, "tx": turret.global_position.x, "ty": turret.global_position.y,
	})
	_siar_kesan({
		"type": "kesan", "kesan": "turret_shot", "pid": pid,
		"x": pos_mula.x, "y": pos_mula.y, "rot": arah.angle(),
		"tx": turret.global_position.x, "ty": turret.global_position.y,
		"speed": PELURU_TURRET_SPEED, "range": jarak,
	})

func _hantar_turret_peluru_pos(p: Dictionary) -> void:
	var pos: Vector2 = p["pos"]
	_siar_kesan({"type": "kesan", "kesan": "turret_peluru", "pid": int(p["pid"]), "x": pos.x, "y": pos.y, "rot": float(p.get("rot", 0.0))})

func _hantar_turret_luput(p: Dictionary) -> void:
	_siar_kesan({"type": "kesan", "kesan": "turret_luput", "pid": int(p["pid"])})

func _tick_turret_peluru(delta: float) -> void:
	if _turret_peluru.is_empty():
		return
	var i := 0
	while i < _turret_peluru.size():
		var p: Dictionary = _turret_peluru[i]
		var pos: Vector2 = p["pos"]
		var arah: Vector2 = p["arah"]
		var baki: float = float(p["max_range"]) - float(p["jarak"])
		if baki <= 0.001:
			_hantar_turret_luput(p)
			_turret_peluru.remove_at(i)
			continue
		var langkah: float = minf(float(p["speed"]) * delta, baki)
		if langkah <= 0.0:
			i += 1
			continue
		var next_pos: Vector2 = pos + arah * langkah
		var hasil: Dictionary = {}
		if _dunia != null and is_instance_valid(_dunia):
			var space: PhysicsDirectSpaceState2D = _dunia.get_world_2d().direct_space_state
			if space != null:
				var q := PhysicsRayQueryParameters2D.create(pos, next_pos)
				q.collision_mask = PELURU_TURRET_MASK
				q.collide_with_bodies = true
				q.collide_with_areas = false
				var rid: RID = p.get("rid", RID())
				if rid.is_valid():
					q.exclude = [rid]
				hasil = space.intersect_ray(q)
		if not hasil.is_empty():
			var hit_pos: Vector2 = hasil.get("position", next_pos)
			p["pos"] = hit_pos
			_hantar_turret_peluru_pos(p)
			_turret_peluru_hit(p, hit_pos, hasil.get("collider", null))
			_turret_peluru.remove_at(i)
			continue
		p["pos"] = next_pos
		p["jarak"] = float(p["jarak"]) + langkah
		if float(p["jarak"]) >= float(p["max_range"]) - 0.001:
			_hantar_turret_peluru_pos(p)
			_hantar_turret_luput(p)
			_turret_peluru.remove_at(i)
			continue
		_hantar_turret_peluru_pos(p)
		i += 1

func _turret_peluru_hit(p: Dictionary, hit_pos: Vector2, collider: Variant) -> void:
	var musuh: Node = null
	if collider != null and collider is Node:
		musuh = collider as Node
		if not musuh.is_in_group("enemy"):
			var induk := musuh.get_parent()
			if induk != null and induk.is_in_group("enemy"):
				musuh = induk
			else:
				musuh = null
	if musuh != null and is_instance_valid(musuh) and musuh is Node2D:
		var m2d := musuh as Node2D
		var damage := float(p.get("damage", 2.0))
		var bunyi_senyap: Array = ["letupan"] if _jenis_mati_sama(_jenis_musuh(musuh)) else []
		_dengan_bunyi_senyap(bunyi_senyap, func():
			if musuh.has_method("take_damage"):
				musuh.call("take_damage", damage)
			elif musuh.get_node_or_null("HealthComponent") != null:
				var hc: Node = musuh.get_node("HealthComponent")
				if hc.has_method("take_damage"):
					hc.call("take_damage", damage)
		)
		if is_instance_valid(musuh):
			var pemilik := _turret_klien_terdekat(Vector2(float(p.get("tx", 0.0)), float(p.get("ty", 0.0))))
			if pemilik > 0:
				_catat_drop_musuh(pemilik, musuh)
		var sumber_hp: Node = musuh
		if not ("hp" in musuh) and musuh.get_node_or_null("HealthComponent") != null:
			sumber_hp = musuh.get_node("HealthComponent")
		var hp_sekarang: int = int(sumber_hp.get("hp")) if ("hp" in sumber_hp) else 0
		var hp_maks: int = int(sumber_hp.get("max_hp")) if ("max_hp" in sumber_hp) else 0
		var id_musuh := int(musuh.get_meta("id_net", 0))
		_siar_kesan({
			"type": "kesan", "kesan": "turret_hit", "pid": int(p["pid"]),
			"musuh": id_musuh, "x": hit_pos.x, "y": hit_pos.y,
			"mx": m2d.global_position.x, "my": m2d.global_position.y,
			"damage": damage, "hp": hp_sekarang, "max_hp": hp_maks,
		})
		Sfx.mainkan_di("letupan", hit_pos, -13.0, 1.25)
		return
	var pos := hit_pos
	_siar_kesan({
		"type": "kesan", "kesan": "turret_hit", "pid": int(p["pid"]),
		"musuh": 0, "x": pos.x, "y": pos.y, "damage": 0.0,
	})
	Sfx.mainkan_di("letupan", pos, -15.0, 1.4)

func _turret_klien_terdekat(pos: Vector2) -> int:
	var terbaik := -1
	var jarak_terbaik := INF
	for id in _klien.keys():
		if not bool(_klien[id].get("siap", false)):
			continue
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		var jarak := pos.distance_to(ppos)
		if jarak < jarak_terbaik:
			jarak_terbaik = jarak
			terbaik = int(id)
	return terbaik

func _siar_turret_state() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var senarai: Array = []
	for n in _dunia.get_tree().get_nodes_in_group("Turret"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if n.is_queued_for_deletion():
			continue
		var rot := 0.0
		var sprite = n.get("sprite")
		if sprite is Node2D:
			rot = (sprite as Node2D).global_rotation
		var ada_sasaran := false
		if "sasaran" in n:
			var s = n.get("sasaran")
			ada_sasaran = s != null and is_instance_valid(s)
		senarai.append({
			"x": (n as Node2D).global_position.x,
			"y": (n as Node2D).global_position.y,
			"rot": rot,
			"power": bool(n.get("has_power")) if ("has_power" in n) else false,
			"sasaran": ada_sasaran,
			"hp": int(n.get_meta(RepairStrukturRef.KUNCI_HP, 15)),
		})
	if senarai.is_empty():
		return
	_siar_kesan({"type": "kesan", "kesan": "turret_state", "senarai": senarai})

func _tick_turret(delta: float) -> void:
	_tick_turret_peluru(delta)
	_masa_turret_state += delta
	if _masa_turret_state >= 0.1:
		_masa_turret_state = 0.0
		_siar_turret_state()
