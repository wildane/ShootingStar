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
# Gun auto-fire (sama dengan scene/astro/GunAutoFire.gd).
const GUN_ITEM_ID := "item_0043"
const GUN_DAMAGE := 1.0
const GUN_COOLDOWN := 0.25
const GUN_KITAR_SEBELUM_RELOAD := 2
const GUN_MASA_RELOAD := 1.0
const GUN_SPEED := 600.0
const GUN_JARAK := 200.0
const GUN_JEJARI_POSISI := 80.0
## Dinding/bangunan/The Gate (2), meteorit/batu (8), perabot/penghalang (16),
## dan badan musuh (128). Sama dengan raycast SP (GunAutoFire.MASK_SOLID).
const GUN_MASK_SOLID := 2 | 8 | 16 | 128
var _drone_cache: Dictionary = {}
var _drone_peluru: Array = []
var _id_peluru_dron := 1

## Reset cooldown/reload Gun bila senjata aktif bertukar atau diunequip.
func _reset_stat_gun(id: int) -> void:
	if not _klien.has(id):
		return
	var klien: Dictionary = _klien[id]
	klien.erase("gun_cooldown")
	klien.erase("gun_reload_sampai")
	klien.erase("gun_kitar")

func _set_senjata_aktif_klien(id: int, sa_lama: String, sa_baru: String) -> void:
	if not _klien.has(id):
		return
	var lama: String = str(_klien[id].get("senjata_aktif", sa_lama))
	if lama != sa_baru or sa_baru != GUN_ITEM_ID:
		_reset_stat_gun(id)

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
	# Sahkan dron sedang di-equip dalam slot Drone pemain.
	var email := _email_klien(id)
	var tw = klien.get("tool_weapon", {})
	var di_drone: bool = typeof(tw) == TYPE_DICTIONARY \
		and str((tw as Dictionary).get("drone", "")) == str(d["id_item"])
	if email == "" or not di_drone:
		_hantar(id, {"type": "ralat", "mesej": "Drone must be equipped in the Drone slot"})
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

## Musuh pemilik collider raycast (badan atau anak seperti Penghalang).
func _gun_musuh_collider(collider: Variant) -> Node2D:
	if collider == null or not (collider is Node) or not is_instance_valid(collider):
		return null
	var n: Node = collider as Node
	while n != null:
		if n.is_in_group("enemy") or n.is_in_group("enemy_mp"):
			return n as Node2D if n is Node2D else null
		n = n.get_parent()
	return null

## Raycast server dari titik tembak ke arah sasaran; pulangkan titik hentam
## pertama, collider dan musuh (jika collider ialah badan musuh).
func _gun_raycast(asal: Vector2, arah: Vector2, jarak: float) -> Dictionary:
	var hujung := asal + arah * jarak
	var hasil := {"pos": hujung, "collider": null, "musuh": null}
	if _dunia == null or not is_instance_valid(_dunia) or not _dunia.is_inside_tree():
		return hasil
	var ruang: PhysicsDirectSpaceState2D = _dunia.get_world_2d().direct_space_state
	if ruang == null:
		return hasil
	var q := PhysicsRayQueryParameters2D.create(asal, hujung)
	q.collision_mask = GUN_MASK_SOLID
	q.collide_with_bodies = true
	q.collide_with_areas = false
	var kena: Dictionary = ruang.intersect_ray(q)
	if kena.is_empty():
		return hasil
	var collider = kena.get("collider", null)
	hasil["pos"] = kena.get("position", hujung)
	hasil["collider"] = collider
	hasil["musuh"] = _gun_musuh_collider(collider)
	return hasil

## Tembakan auto Gun (server-authoritative, logik sama SP): sahkan Gun di
## Left/Right Hand (pistol automatik aktif), cooldown 0.25 s, reload 1 s tiap
## 2 peluru, julat 200, raycast halangan pertama, kemudian simulasikan peluru
## dan turunkan HP mob hanya jika musuh ialah collision pertama.
func _gun_shot(id: int, data: Dictionary) -> void:
	if not _klien.has(id):
		return
	if _kapal_klien_dalam_kapal(id):
		return
	var klien: Dictionary = _klien[id]
	var tw = klien.get("tool_weapon", {})
	if typeof(tw) != TYPE_DICTIONARY:
		return
	var di_tangan: bool = str((tw as Dictionary).get("left_hand", "")) == GUN_ITEM_ID \
			or str((tw as Dictionary).get("right_hand", "")) == GUN_ITEM_ID
	if not di_tangan:
		return
	var email := _email_klien(id)
	if email == "":
		return
	var v := _vital_email(email)
	if bool(v.get("mati", false)):
		return
	var kini := Time.get_ticks_msec() / 1000.0
	# Toleransi kecil untuk jitter rangkaian; permintaan terlalu awal ditolak.
	if kini + 0.06 < float(klien.get("gun_reload_sampai", 0.0)):
		return
	if kini + 0.03 < float(klien.get("gun_cooldown", 0.0)):
		return
	var id_musuh := int(data.get("id_musuh", data.get("id", 0)))
	var musuh := _cari_musuh_node(id_musuh)
	if musuh == null or not (musuh is Node2D):
		return
	if not JenisMob.boleh_tembak_auto(musuh):
		return
	var musuh2d := musuh as Node2D
	var pos_pemain: Vector2 = klien.get("pos", Vector2.ZERO)
	if pos_pemain.distance_to(musuh2d.global_position) > GUN_JARAK:
		return
	var pos_tembak := Vector2(float(data.get("dx", pos_pemain.x)), float(data.get("dy", pos_pemain.y)))
	if pos_tembak.distance_to(pos_pemain) > GUN_JEJARI_POSISI:
		pos_tembak = pos_pemain
	var arah := musuh2d.global_position - pos_tembak
	if arah.length() <= 0.001:
		arah = Vector2.RIGHT
	arah = arah.normalized()
	var ray := _gun_raycast(pos_tembak, arah, GUN_JARAK)
	var pos_hentam: Vector2 = ray.get("pos", pos_tembak + arah * GUN_JARAK)
	var musuh_kena := ray.get("musuh", null) as Node2D
	var kena_sasaran: bool = musuh_kena != null and musuh_kena == musuh2d
	var jarak_hentam: float = maxf(pos_tembak.distance_to(pos_hentam), 0.01)
	# Stat cooldown + reload (2 peluru kemudian rehat 1 s).
	klien["gun_cooldown"] = kini + GUN_COOLDOWN
	var kitar := int(klien.get("gun_kitar", 0)) + 1
	var reload := false
	if kitar >= GUN_KITAR_SEBELUM_RELOAD:
		kitar = 0
		reload = true
		klien["gun_reload_sampai"] = kini + GUN_MASA_RELOAD
	klien["gun_kitar"] = kitar
	var pid := _id_peluru_dron
	_id_peluru_dron += 1
	_drone_peluru.append({
		"pid": pid, "owner": str(id), "musuh": id_musuh, "index": 0,
		"jenis": "gun", "pos": pos_tembak, "mula": pos_tembak,
		"speed": GUN_SPEED, "max_range": jarak_hentam, "jarak": 0.0,
		"pos_hentam": pos_hentam, "kena_musuh": kena_sasaran,
		"damage": GUN_DAMAGE, "arah": arah,
	})
	var tembak := {
		"type": "kesan", "kesan": "gun_shot",
		"pid": pid, "owner": str(id), "musuh": id_musuh,
		"dx": pos_tembak.x, "dy": pos_tembak.y,
		"mx": pos_hentam.x, "my": pos_hentam.y,
		"index": 0, "speed": GUN_SPEED, "range": GUN_JARAK,
		"damage": GUN_DAMAGE, "reload": reload,
	}
	for id_lain in _klien.keys():
		if _klien[id_lain]["siap"]:
			_hantar(id_lain, tembak)

func _hantar_drone_peluru_pos(p: Dictionary) -> void:
	var pos: Vector2 = p["pos"]
	var nama_kesan: String = "gun_peluru" if str(p.get("jenis", "drone")) == "gun" else "drone_peluru"
	var mesej := {"type": "kesan", "kesan": nama_kesan, "pid": int(p["pid"]), "x": pos.x, "y": pos.y}
	for id_lain in _klien.keys():
		if _klien[id_lain]["siap"]:
			_hantar(id_lain, mesej)

func _hantar_drone_luput(p: Dictionary) -> void:
	var nama_kesan: String = "gun_luput" if str(p.get("jenis", "drone")) == "gun" else "drone_luput"
	var mesej := {"type": "kesan", "kesan": nama_kesan, "pid": int(p["pid"])}
	for id_lain in _klien.keys():
		if _klien[id_lain]["siap"]:
			_hantar(id_lain, mesej)

## Siar kesan peluru Gun pada collision pertama (dinding/benda pejal).
func _hantar_gun_hentam(p: Dictionary) -> void:
	var pos: Vector2 = p.get("pos_hentam", p.get("pos", Vector2.ZERO))
	var mesej := {"type": "kesan", "kesan": "gun_hentam", "pid": int(p["pid"]),
		"owner": str(p.get("owner", "")), "x": pos.x, "y": pos.y}
	for id_lain in _klien.keys():
		if _klien[id_lain]["siap"]:
			_hantar(id_lain, mesej)

func _tick_drone_peluru(delta: float) -> void:
	if _drone_peluru.is_empty():
		return
	var i := 0
	while i < _drone_peluru.size():
		var p: Dictionary = _drone_peluru[i]
		# Peluru Gun bergerak lurus hingga titik raycast; damage hanya jika
		# musuh ialah collision pertama (bukan di belakang dinding).
		if str(p.get("jenis", "drone")) == "gun":
			var langkah: float = float(p["speed"]) * delta
			var baki: float = float(p["max_range"]) - float(p["jarak"])
			if baki <= langkah + 0.001:
				p["jarak"] = float(p["max_range"])
				p["pos"] = p.get("pos_hentam", p["pos"])
				_hantar_drone_peluru_pos(p)
				if bool(p.get("kena_musuh", false)):
					var m := _cari_musuh_node(int(p["musuh"]))
					if m != null and m is Node2D:
						_drone_peluru_hit(p, m as Node2D)
					else:
						_hantar_drone_luput(p)
				else:
					_hantar_gun_hentam(p)
					_hantar_drone_luput(p)
				_drone_peluru.remove_at(i)
				continue
			p["jarak"] = float(p["jarak"]) + langkah
			p["pos"] = (p["mula"] as Vector2) + (p["arah"] as Vector2) * float(p["jarak"])
			_hantar_drone_peluru_pos(p)
			i += 1
			continue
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
	var jenis: String = str(p.get("jenis", "drone"))
	var pos := musuh.global_position
	if jenis == "gun" and p.has("pos_hentam"):
		pos = p["pos_hentam"]
	var nama_kesan: String = "gun_hit" if jenis == "gun" else "drone_hit"
	var kesan := {
		"type": "kesan", "kesan": nama_kesan,
		"pid": int(p["pid"]), "owner": str(p["owner"]), "musuh": int(p["musuh"]),
		"x": pos.x, "y": pos.y, "mx": pos.x, "my": pos.y,
		"index": int(p["index"]), "damage": damage, "senjata": jenis,
		"hp": hp_sekarang, "max_hp": hp_maks,
	}
	for id_lain in _klien.keys():
		if _klien[id_lain]["siap"]:
			_hantar(id_lain, kesan)
