extends RefCounted

## Logik bersama tembakan auto Gun (SP & MP).
## Stat, carian sasaran dan penciptaan peluru dikongsi oleh pemain tempatan
## dalam kedua-dua mod; server hanya mengesahkan dan menyiarkan kesan MP.

const ID_PISTOL: String = "item_0043"
const JARAK_SASARAN: float = 200.0
## Separuh sudut hadapan: hadapan + sisi (±90°), bukan belakang.
const SUDUT_HADAPAN_DEG: float = 90.0
const KEROSAKAN: float = 1.0
const COOLDOWN: float = 0.25
const PELURU_SEBELUM_RELOAD: int = 2
const MASA_RELOAD: float = 1.0
const KELAJUAN_PELURU: float = 600.0
const JARAK_PELURU: float = 200.0
## Dinding/bangunan/The Gate (2), meteorit/batu (8), perabot/penghalang (16),
## dan badan musuh (128). Peluru berhenti pada collision solid pertama.
const MASK_SOLID: int = 2 | 8 | 16 | 128
const SCENE_PELURU: PackedScene = preload("res://scene/WeaponAttachment/Drone/DroneBullet.tscn")
const TEKSTUR_HENTAMAN: Texture2D = preload("res://scene/WeaponAttachment/Drone/DroneBullet.png")
const IKON_RELOAD_RING: Texture2D = preload("res://scene/astro/reload/icon_reload_ring.png")
const IKON_RELOAD_BULLET: Texture2D = preload("res://scene/astro/reload/icon_reload_bullet.png")
const SKRIP_RELOAD := preload("res://scene/astro/reload/ReloadVisual.gd")


static func di_angkasa(pemain: Node) -> bool:
	if pemain == null or not is_instance_valid(pemain):
		return false
	var sm := pemain.get_node_or_null("StateMachine")
	if sm != null:
		var semasa = sm.get("state_sekarang")
		if semasa is Node:
			return str((semasa as Node).name).to_lower().contains("angkasa")
	return false


## Arah hadap player di dunia berdasarkan putaran sprite badan semasa.
static func arah_hadap(pemain: Node) -> Vector2:
	if pemain == null or not is_instance_valid(pemain):
		return Vector2.DOWN
	var angkasa: bool = di_angkasa(pemain)
	var sumber := pemain.get_node_or_null("SpriteAngkasa" if angkasa else "SpriteBase") as Node2D
	if sumber == null:
		sumber = pemain as Node2D
	if sumber == null:
		return Vector2.DOWN
	var offset: float = deg_to_rad(90.0 if angkasa else -90.0)
	var arah: Vector2 = Vector2.RIGHT.rotated(sumber.global_rotation - offset)
	if arah.length() <= 0.001:
		return Vector2.DOWN
	return arah.normalized()


static func _calon_sah(mob: Node2D, pemain: Node2D) -> bool:
	if mob == null or not is_instance_valid(mob) or not mob.is_inside_tree():
		return false
	if mob == pemain or mob.is_queued_for_deletion():
		return false
	if mob.get("is_dying") == true or mob.get("sedang_mati") == true:
		return false
	if mob.has_meta("senjata_bukan_sasaran"):
		return false
	if not JenisMob.boleh_tembak_auto(mob):
		return false
	return true


## Mob terdekat dalam julat dan sudut hadapan player yang sah untuk ditembak.
static func cari_sasaran(pemain: Node, jarak: float = JARAK_SASARAN,
		separuh_sudut_deg: float = SUDUT_HADAPAN_DEG) -> Node2D:
	if pemain == null or not is_instance_valid(pemain) or not (pemain is Node2D):
		return null
	var pemain2d := pemain as Node2D
	if not pemain2d.is_inside_tree():
		return null
	var arah: Vector2 = arah_hadap(pemain2d)
	var kos_min: float = cos(deg_to_rad(separuh_sudut_deg)) - 0.001
	var terbaik: Node2D = null
	var jarak_terbaik: float = INF
	var sudah: Dictionary = {}
	for nama_kumpulan in ["enemy", "enemy_mp"]:
		for nod in pemain2d.get_tree().get_nodes_in_group(nama_kumpulan):
			if not (nod is Node2D):
				continue
			var calon := nod as Node2D
			var id_inst: int = calon.get_instance_id()
			if sudah.has(id_inst):
				continue
			sudah[id_inst] = true
			if not _calon_sah(calon, pemain2d):
				continue
			var ke: Vector2 = calon.global_position - pemain2d.global_position
			var jarak_ke: float = ke.length()
			if jarak_ke <= 0.01 or jarak_ke > jarak:
				continue
			if arah.dot(ke / jarak_ke) < kos_min:
				continue
			if jarak_ke < jarak_terbaik:
				jarak_terbaik = jarak_ke
				terbaik = calon
	return terbaik


## Posisi muncung pistol (anak pemain "Pistol") atau posisi pemain.
static func posisi_tembak(pemain: Node2D) -> Vector2:
	if pemain == null or not is_instance_valid(pemain):
		return Vector2.ZERO
	var pistol := pemain.get_node_or_null("Pistol") as Node2D
	if pistol != null and is_instance_valid(pistol):
		return pistol.global_position
	return pemain.global_position


## Musuh pemilik collider raycast (badan atau anak seperti Penghalang).
static func musuh_dari_collider(collider: Variant) -> Node2D:
	if collider == null or not (collider is Node) or not is_instance_valid(collider):
		return null
	var n: Node = collider as Node
	while n != null:
		if n.is_in_group("enemy") or n.is_in_group("enemy_mp"):
			return n as Node2D if n is Node2D else null
		n = n.get_parent()
	return null


## Raycast dari muncung ke arah sasaran dalam julat. Pulangkan titik hentam
## pertama, collider dan musuh yang kena (jika collider itu badan musuh).
static func raycast_tembakan(pemain: Node2D, asal: Vector2, sasaran: Node2D,
		jarak: float = JARAK_PELURU) -> Dictionary:
	var arah := Vector2.RIGHT
	if sasaran != null and is_instance_valid(sasaran):
		var ke := sasaran.global_position - asal
		if ke.length() > 0.001:
			arah = ke.normalized()
	var hujung := asal + arah * jarak
	var hasil := {"pos": hujung, "collider": null, "musuh": null,
			"jarak": jarak, "arah": arah}
	if pemain == null or not is_instance_valid(pemain) or not pemain.is_inside_tree():
		return hasil
	var ruang := pemain.get_world_2d().direct_space_state
	if ruang == null:
		return hasil
	var q := PhysicsRayQueryParameters2D.create(asal, hujung)
	q.collision_mask = MASK_SOLID
	q.collide_with_bodies = true
	q.collide_with_areas = false
	var kena: Dictionary = ruang.intersect_ray(q)
	if kena.is_empty():
		return hasil
	var titik: Vector2 = kena.get("position", hujung)
	var collider = kena.get("collider", null)
	hasil["pos"] = titik
	hasil["collider"] = collider
	hasil["musuh"] = musuh_dari_collider(collider)
	hasil["jarak"] = asal.distance_to(titik)
	return hasil


## Kesan hentaman kecil pada titik collision pertama (SP & MP).
static func papar_kesan_hentaman(titik: Vector2, adegan: Node = null) -> Node2D:
	if adegan == null or not is_instance_valid(adegan) or not adegan.is_inside_tree():
		return null
	var p := CPUParticles2D.new()
	p.name = "KesanHentamanGun"
	p.add_to_group("KesanHentamanGun")
	p.texture = TEKSTUR_HENTAMAN
	p.amount = 7
	p.lifetime = 0.22
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector2.UP
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 35.0
	p.initial_velocity_max = 90.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.1
	p.color = Color(1.0, 0.86, 0.45, 0.95)
	p.z_index = 5
	adegan.add_child(p)
	p.global_position = titik
	p.emitting = true
	var id_node: int = p.get_instance_id()
	var timer := adegan.get_tree().create_timer(0.35)
	timer.timeout.connect(func():
		var n = instance_from_id(id_node)
		if n != null and is_instance_valid(n):
			(n as Node).queue_free())
	return p


static func _kenakan_musuh(actual_enemy: Node2D, damage: float) -> void:
	if actual_enemy == null or not is_instance_valid(actual_enemy):
		return
	var sumber_hp: Node = actual_enemy
	if actual_enemy.has_node("HealthComponent"):
		var hc = actual_enemy.get_node("HealthComponent")
		hc.take_damage(damage)
		sumber_hp = hc
	elif actual_enemy.has_method("take_damage"):
		actual_enemy.take_damage(damage)
	DamageNumber.tunjuk(actual_enemy, actual_enemy.global_position, damage)
	var hp_sekarang: int = -1
	var hp_maks: int = -1
	if "hp" in sumber_hp and "max_hp" in sumber_hp:
		hp_sekarang = int(sumber_hp.hp)
		hp_maks = int(sumber_hp.max_hp)
	elif "hp" in actual_enemy and "max_hp" in actual_enemy:
		hp_sekarang = int(actual_enemy.hp)
		hp_maks = int(actual_enemy.max_hp)
	if hp_maks > 0:
		DamageNumber.tunjuk_hp(actual_enemy, hp_sekarang, hp_maks)
	print("Peluru tepat mengenai musuh: ", actual_enemy.name)


static func _tembakan_sp_tiba(adegan: Node, musuh: Variant, titik: Vector2) -> void:
	if musuh != null and is_instance_valid(musuh) and musuh is Node2D:
		_kenakan_musuh(musuh as Node2D, KEROSAKAN)
	papar_kesan_hentaman(titik, adegan)


## Cipta peluru visual DroneBullet dengan stat Gun untuk SP. Raycast menentukan
## titik hentam, jarak perhentian dan musuh yang kena; peluru bergerak hingga
## titik itu dan tidak menembusi collision.
static func tembak_sp(pemain: Node2D, sasaran: Node2D) -> Node2D:
	if pemain == null or not is_instance_valid(pemain) or not pemain.is_inside_tree():
		return null
	if sasaran == null or not is_instance_valid(sasaran):
		return null
	if SCENE_PELURU == null:
		return null
	var peluru := SCENE_PELURU.instantiate() as Node2D
	if peluru == null:
		return null
	if "speed" in peluru:
		peluru.set("speed", KELAJUAN_PELURU)
	if "damage" in peluru:
		peluru.set("damage", KEROSAKAN)
	if "max_range" in peluru:
		peluru.set("max_range", JARAK_PELURU)
	var asal: Vector2 = posisi_tembak(pemain)
	var ray := raycast_tembakan(pemain, asal, sasaran)
	var jarak: float = maxf(float(ray.get("jarak", JARAK_PELURU)), 0.01)
	var arah: Vector2 = ray.get("arah", Vector2.RIGHT)
	if peluru is Area2D:
		var area := peluru as Area2D
		area.monitoring = false
		area.monitorable = false
		area.collision_layer = 0
		area.collision_mask = 0
	if "jarak_perhenti" in peluru:
		peluru.set("jarak_perhenti", jarak)
	var bekas: Node = pemain.get_tree().current_scene
	if bekas == null:
		bekas = pemain.get_parent()
	if bekas == null:
		peluru.free()
		return null
	bekas.add_child(peluru)
	peluru.global_position = asal
	peluru.global_rotation = arah.angle()
	var masa: float = jarak / KELAJUAN_PELURU
	bekas.get_tree().create_timer(maxf(masa, 0.0)).timeout.connect(
		_tembakan_sp_tiba.bind(bekas, ray.get("musuh", null), ray.get("pos", asal + arah * jarak)))
	return peluru


## Dapatkan atau cipta ikon reload sebagai anak terus pemain.
static func pastikan_ikon_reload(pemain: Node2D) -> Node2D:
	if pemain == null or not is_instance_valid(pemain):
		return null
	var sedia := pemain.get_node_or_null("ReloadIcon") as Node2D
	if sedia != null and is_instance_valid(sedia):
		return sedia
	var ikon = SKRIP_RELOAD.new() as Node2D
	if ikon == null:
		return null
	ikon.name = "ReloadIcon"
	ikon.set("z_index", 4)
	pemain.add_child(ikon)
	return ikon


## Mula animasi reload 360° selama `durasi` saat di atas pistol pemain.
static func mula_reload_visual(pemain: Node2D, durasi: float = MASA_RELOAD) -> Node2D:
	var ikon := pastikan_ikon_reload(pemain)
	if ikon != null and ikon.has_method("mula"):
		ikon.call("mula", durasi)
	return ikon
