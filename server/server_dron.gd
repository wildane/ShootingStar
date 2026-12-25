extends "res://server/server_dunia.gd"

# ==========================================================
# DRONE (server-authoritative)
# ==========================================================
# Index ikut DroneDeployer: 0=Light,1=Medium,2=Heavy.
# Nilai (cooldown, kos tenaga, jarak, damage) dibaca daripada scene dron dan
# peluru sebenar yang sama dengan single player.
const DRONE_SCENES := [
	"res://scene/WeaponAttachment/Drone/DroneRingan.tscn",
	"res://scene/WeaponAttachment/Drone/DroneSederhana.tscn",
	"res://scene/WeaponAttachment/Drone/DroneBerat.tscn",
]
const DRONE_ITEM_IDS := ["drone_ringan", "drone_sederhana", "drone_berat"]
## Jarak sentuh peluru dron dengan badan ikan (sama seperti peluru Area2D).
const JARAK_HIT_DRON := 12.0
var _drone_cache: Dictionary = {}
var _drone_peluru: Array = []
var _id_peluru_dron := 1

func _drone_data(index: int) -> Dictionary:
	if index < 0 or index >= DRONE_SCENES.size():
		return {}
	if _drone_cache.has(index):
		return _drone_cache[index]
	var packed := load(DRONE_SCENES[index]) as PackedScene
	if packed == null:
		return {}
	var dron = packed.instantiate()
	if dron == null:
		return {}
	var hasil := {
		"id_item": DRONE_ITEM_IDS[index],
		"cooldown": float(dron.get("shoot_cooldown")),
		"kos_tenaga": float(dron.get("kos_tenaga_tembakan")),
		"jarak": float(dron.get("detection_range")),
		"damage": 10.0,
		"speed": 600.0,
	}
	var peluru_packed = dron.get("bullet_scene") as PackedScene
	if peluru_packed != null:
		var peluru = peluru_packed.instantiate()
		if peluru != null:
			if "damage" in peluru:
				hasil["damage"] = float(peluru.damage)
			if "speed" in peluru:
				hasil["speed"] = float(peluru.speed)
			peluru.free()
	dron.free()
	_drone_cache[index] = hasil
	return hasil

func _hantar_drone_state(id_pemain: int, index: int) -> void:
	var data := {"type": "drone_state", "id": str(id_pemain), "index": index}
	for id_lain in _klien.keys():
		if _klien[id_lain]["siap"]:
			_hantar(id_lain, data)

func _hantar_semua_drone_state(id_penerima: int) -> void:
	for id_lain in _klien.keys():
		if not _klien[id_lain]["siap"]:
			continue
		var idx := int(_klien[id_lain].get("drone", -1))
		if idx < 0:
			continue
		_hantar(id_penerima, {"type": "drone_state", "id": str(id_lain), "index": idx})

func _drone_toggle(id: int, index: int) -> void:
	if not _klien.has(id):
		return
	var klien: Dictionary = _klien[id]
	# Toggle off bila index sama atau -1.
	if index < 0 or int(klien.get("drone", -1)) == index:
		klien["drone"] = -1
		_hantar_drone_state(id, -1)
		return
	# Semasa dalam kapal: dron terkunci OFF. Tolak sebarang cubaan hidupkan.
	if _kapal_klien_dalam_kapal(id):
		klien["drone"] = -1
		_hantar(id, {"type": "ralat", "mesej": "Dron tidak dibenarkan dalam kapal"})
		_hantar_drone_state(id, -1)
		return
	var d := _drone_data(index)
	if d.is_empty():
		_hantar(id, {"type": "ralat", "mesej": "Drone tidak sah"})
		return
	# Sahkan dron sedang di-equip dalam slot Weapon pemain.
	var email := _email_klien(id)
	var tw = klien.get("tool_weapon", {})
	var di_weapon: bool = typeof(tw) == TYPE_DICTIONARY \
		and str((tw as Dictionary).get("weapon", "")) == str(d["id_item"])
	if email == "" or not di_weapon:
		_hantar(id, {"type": "ralat", "mesej": "Drone must be equipped in the Weapon slot"})
		_hantar_drone_state(id, -1)
		return
	# Tidak boleh aktif semasa pemain mati.
	var v := _vital_email(email)
	if bool(v.get("mati", false)):
		_hantar_drone_state(id, -1)
		return
	klien["drone"] = index
	_hantar_drone_state(id, index)

## Naik kapal / keluar kapal: server paksa dron OFF dan siarkan drone_state
## OFF kepada semua klien. Semasa dalam kapal, dron kekal terkunci OFF.
func _dron_off_untuk_kapal(id: int) -> void:
	if not _klien.has(id):
		return
	_klien[id]["drone"] = -1
	_hantar_drone_state(id, -1)

func _drone_line_of_sight(jarak_asal: Vector2, musuh: Node2D) -> bool:
	if _dunia == null or not is_instance_valid(_dunia):
		return false
	var space: PhysicsDirectSpaceState2D = _dunia.get_world_2d().direct_space_state
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(jarak_asal, musuh.global_position)
	q.collision_mask = 2 | 8 | 1
	q.collide_with_bodies = true
	q.collide_with_areas = false
	var hasil: Dictionary = space.intersect_ray(q)
	if hasil.is_empty():
		return true
	var collider = hasil.get("collider", null)
	if collider == musuh:
		return true
	if collider is Node and musuh.is_ancestor_of(collider):
		return true
	return false

func _drone_shot(id: int, data: Dictionary) -> void:
	if not _klien.has(id):
		return
	# Dron terkunci OFF semasa dalam kapal.
	if _kapal_klien_dalam_kapal(id):
		return
	var klien: Dictionary = _klien[id]
	var index := int(klien.get("drone", -1))
	var d := _drone_data(index)
	if d.is_empty():
		return
	var email := _email_klien(id)
	if email == "":
		return
	var v := _vital_email(email)
	if bool(v.get("mati", false)):
		return
	# Cooldown server (sama seperti Drone.gd shoot_cooldown).
	var kini := Time.get_ticks_msec() / 1000.0
	var sedia := float(klien.get("drone_cooldown", 0.0))
	if kini < sedia:
		return
	var id_musuh := int(data.get("id_musuh", data.get("id", 0)))
	var musuh := _cari_musuh_node(id_musuh)
	if musuh == null or not (musuh is Node2D):
		return
	var musuh2d := musuh as Node2D
	var pos_pemain: Vector2 = klien.get("pos", Vector2.ZERO)
	if pos_pemain.distance_to(musuh2d.global_position) > float(d["jarak"]):
		return
	# Tenaga server (sama seperti guna_tembakan).
	if float(v.get("tenaga", 0.0)) < float(d["kos_tenaga"]):
		return
	if not _drone_line_of_sight(pos_pemain, musuh2d):
		return
	# Lulus: set cooldown dan mula peluru yang disimulasikan server.
	# HP TIDAK diturunkan sekarang; ia diturunkan bila peluru sampai ke ikan.
	klien["drone_cooldown"] = kini + float(d["cooldown"])
	var pos_dron := Vector2(float(data.get("dx", pos_pemain.x)), float(data.get("dy", pos_pemain.y)))
	var arah := musuh2d.global_position - pos_dron
	if arah.length() <= 0.001:
		arah = Vector2.RIGHT
	arah = arah.normalized()
	var pid := _id_peluru_dron
	_id_peluru_dron += 1
	_drone_peluru.append({
		"pid": pid, "owner": str(id), "musuh": id_musuh, "index": index,
		"pos": pos_dron, "mula": pos_dron, "speed": float(d.get("speed", 600.0)),
		"max_range": float(d["jarak"]), "jarak": 0.0,
		"damage": float(d["damage"]), "arah": arah,
	})
	# Siar peluru visual permulaan ke semua klien pada masa yang sama.
	var tembak := {
		"type": "kesan", "kesan": "drone_shot",
		"pid": pid, "owner": str(id), "musuh": id_musuh,
		"dx": pos_dron.x, "dy": pos_dron.y,
		"mx": musuh2d.global_position.x, "my": musuh2d.global_position.y,
		"index": index, "speed": float(d.get("speed", 600.0)),
		"range": float(d["jarak"]),
	}
	for id_lain in _klien.keys():
		if _klien[id_lain]["siap"]:
			_hantar(id_lain, tembak)

func _hantar_drone_peluru_pos(p: Dictionary) -> void:
	var pos: Vector2 = p["pos"]
	var mesej := {"type": "kesan", "kesan": "drone_peluru", "pid": int(p["pid"]), "x": pos.x, "y": pos.y}
	for id_lain in _klien.keys():
		if _klien[id_lain]["siap"]:
			_hantar(id_lain, mesej)

func _hantar_drone_luput(p: Dictionary) -> void:
	var mesej := {"type": "kesan", "kesan": "drone_luput", "pid": int(p["pid"])}
	for id_lain in _klien.keys():
		if _klien[id_lain]["siap"]:
			_hantar(id_lain, mesej)

func _tick_drone_peluru(delta: float) -> void:
	if _drone_peluru.is_empty():
		return
	var i := 0
	while i < _drone_peluru.size():
		var p: Dictionary = _drone_peluru[i]
		var musuh := _cari_musuh_node(int(p["musuh"]))
		if musuh == null or not (musuh is Node2D):
			_hantar_drone_luput(p)
			_drone_peluru.remove_at(i)
			continue
		var musuh2d := musuh as Node2D
		var pos: Vector2 = p["pos"]
		var ke: Vector2 = musuh2d.global_position - pos
		var langkah := float(p["speed"]) * delta
		var jarak_ke := ke.length()
		if jarak_ke <= langkah + JARAK_HIT_DRON:
			p["pos"] = musuh2d.global_position
			_hantar_drone_peluru_pos(p)
			_drone_peluru_hit(p, musuh2d)
			_drone_peluru.remove_at(i)
			continue
		var gerak := minf(langkah, jarak_ke)
		if jarak_ke > 0.001:
			p["pos"] = pos + (ke / jarak_ke) * gerak
		else:
			var arah_simpan: Vector2 = p.get("arah", Vector2.RIGHT)
			p["pos"] = pos + arah_simpan * gerak
		p["jarak"] = float(p["jarak"]) + gerak
		if float(p["jarak"]) >= float(p["max_range"]):
			_hantar_drone_peluru_pos(p)
			_hantar_drone_luput(p)
			_drone_peluru.remove_at(i)
			continue
		_hantar_drone_peluru_pos(p)
		i += 1

func _drone_peluru_hit(p: Dictionary, musuh: Node2D) -> void:
	var damage := float(p["damage"])
	# Ikan Galaxy sudah main "letupan" klien melalui kesan ikan_mati_mula.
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
		_catat_drop_musuh(int(str(p.get("owner", "0"))), musuh)
	var sumber_hp: Node = musuh
	if not ("hp" in musuh) and musuh.get_node_or_null("HealthComponent") != null:
		sumber_hp = musuh.get_node("HealthComponent")
	var hp_sekarang: int = int(sumber_hp.get("hp")) if ("hp" in sumber_hp) else 0
	var hp_maks: int = int(sumber_hp.get("max_hp")) if ("max_hp" in sumber_hp) else 0
	var pos := musuh.global_position
	var kesan := {
		"type": "kesan", "kesan": "drone_hit",
		"pid": int(p["pid"]), "owner": str(p["owner"]), "musuh": int(p["musuh"]),
		"x": pos.x, "y": pos.y, "mx": pos.x, "my": pos.y,
		"index": int(p["index"]), "damage": damage,
		"hp": hp_sekarang, "max_hp": hp_maks,
	}
	for id_lain in _klien.keys():
		if _klien[id_lain]["siap"]:
			_hantar(id_lain, kesan)
