extends RefCounted

const SkillRef := preload("res://scene/Skill/Skill.gd")
const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")
const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")

## Logik bersama tembakan auto Gun (SP & MP).
## Stat, carian sasaran dan penciptaan peluru dikongsi oleh pemain tempatan
## dalam kedua-dua mod; server hanya mengesahkan dan menyiarkan kesan MP.

const ID_PISTOL: String = "item_0043"
const JARAK_SASARAN: float = 150.0
## Separuh sudut hadapan: hadapan + sisi (±90°), bukan belakang.
const SUDUT_HADAPAN_DEG: float = 90.0
const KEROSAKAN: float = 1.0
const COOLDOWN: float = 0.25
const PELURU_SEBELUM_RELOAD: int = 2
const MASA_RELOAD: float = 3.0
const KELAJUAN_PELURU: float = 600.0
const JARAK_PELURU: float = 150.0
## Serakan asas pistol (darjah); skill Marksman mengecilkan mengikut marksman_spread.
const SERAKAN_ASAS_DEG: float = 5.0
## Dinding/bangunan/The Gate (2), meteorit/batu (8), perabot/penghalang (16),
## dan badan musuh (128). Untuk semakan line of sight sasaran sahaja; peluru
## kekal guna collision lama.
const MASK_SOLID: int = 2 | 8 | 16 | 32 | 128
const SCENE_PELURU: PackedScene = preload("res://scene/WeaponAttachment/Drone/DroneBullet.tscn")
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


## Semak line of sight dari muncung pistol ke pusat musuh dengan raycast solid.
## Musuh di belakang dinding, bangunan, The Gate, batu atau meteorit tidak nampak.
static func ada_garis_pandang(pemain: Node2D, calon: Node2D, asal_tembak: Variant = null) -> bool:
	if pemain == null or not is_instance_valid(pemain) or not pemain.is_inside_tree():
		return false
	if calon == null or not is_instance_valid(calon) or not calon.is_inside_tree():
		return false
	var asal: Vector2 = posisi_tembak(pemain)
	if asal_tembak is Vector2:
		asal = asal_tembak as Vector2
	var sasaran := calon.global_position
	var jarak_ke := asal.distance_to(sasaran)
	if jarak_ke <= 0.01:
		return true
	var ruang := pemain.get_world_2d().direct_space_state
	if ruang == null:
		return true
	var q := PhysicsRayQueryParameters2D.create(asal, sasaran)
	q.collision_mask = MASK_SOLID
	q.collide_with_bodies = true
	q.collide_with_areas = false
	var kena: Dictionary = ruang.intersect_ray(q)
	if kena.is_empty():
		return true
	var collider = kena.get("collider", null)
	var pemilik := musuh_dari_collider(collider)
	if pemilik == calon:
		return true
	var titik: Vector2 = kena.get("position", sasaran)
	return asal.distance_to(titik) >= jarak_ke - 1.0


## Mob terdekat dalam julat dan sudut hadapan player yang sah untuk ditembak.
static func cari_sasaran(pemain: Node, jarak: float = JARAK_SASARAN,
		separuh_sudut_deg: float = SUDUT_HADAPAN_DEG, asal_tembak: Variant = null,
		kecuali: Array = [], tangan_gun: String = "") -> Node2D:
	if pemain == null or not is_instance_valid(pemain) or not (pemain is Node2D):
		return null
	var pemain2d := pemain as Node2D
	if not pemain2d.is_inside_tree():
		return null
	var arah: Vector2 = arah_hadap(pemain2d)
	var kos_min: float = cos(deg_to_rad(separuh_sudut_deg)) - 0.001
	var terbaik: Node2D = null
	var jarak_terbaik: float = INF
	var jarak_muncung_terbaik: float = INF
	var ukur_dari: Vector2 = posisi_tembak(pemain2d)
	if asal_tembak is Vector2:
		ukur_dari = asal_tembak as Vector2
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
			if not SuluhanRef.tembakan_boleh_mengenai(pemain2d, calon, tangan_gun):
				continue
			if kecuali.has(calon):
				continue
			var ke: Vector2 = calon.global_position - pemain2d.global_position
			var jarak_ke: float = ke.length()
			if jarak_ke <= 0.01 or jarak_ke > jarak:
				continue
			if arah.dot(ke / jarak_ke) < kos_min:
				continue
			if not ada_garis_pandang(pemain2d, calon, asal_tembak):
				continue
			var jarak_muncung: float = ukur_dari.distance_to(calon.global_position)
			if jarak_ke < jarak_terbaik - 0.001 or (absf(jarak_ke - jarak_terbaik) <= 0.001 and jarak_muncung < jarak_muncung_terbaik):
				jarak_terbaik = jarak_ke
				jarak_muncung_terbaik = jarak_muncung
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


static func sudut_serakan_skill(efek: float, roll: float) -> float:
	return SkillRef.sudut_serakan_deg(efek, SERAKAN_ASAS_DEG, roll)

static func arah_serakan_skill(arah: Vector2, efek: float, roll: float) -> Vector2:
	return SkillRef.arah_serakan(arah, efek, SERAKAN_ASAS_DEG, roll)

## Cipta peluru DroneBullet dengan stat Gun untuk SP.
static func tembak_sp(pemain: Node2D, sasaran: Node2D, pistol: Node2D = null) -> Node2D:
	if pemain == null or not is_instance_valid(pemain) or not pemain.is_inside_tree():
		return null
	if sasaran == null or not is_instance_valid(sasaran):
		return null
	var tangan_gun: String = ""
	if pistol != null and is_instance_valid(pistol):
		var t_p: String = str(pistol.get("_tangan_tetap"))
		if t_p == "left_hand" or t_p == "right_hand":
			tangan_gun = t_p
	if not LapisanRef.sama_lapisan(pemain, sasaran):
		return null
	if not SuluhanRef.tembakan_boleh_mengenai(pemain, sasaran, tangan_gun):
		return null
	if SCENE_PELURU == null:
		return null
	var peluru := SCENE_PELURU.instantiate() as Node2D
	if peluru == null:
		return null
	if "speed" in peluru:
		peluru.set("speed", KELAJUAN_PELURU)
	var sm_skill = pemain.get_node_or_null("/root/SkillManager")
	var darab_dmg: float = float(sm_skill.call("darab", "firearm_damage")) if sm_skill != null else 1.0
	var darab_julat: float = float(sm_skill.call("darab", "marksman_range")) if sm_skill != null else 1.0
	if "damage" in peluru:
		peluru.set("damage", KEROSAKAN * darab_dmg)
	if "max_range" in peluru:
		peluru.set("max_range", JARAK_PELURU * darab_julat)
	peluru.set_meta("dari_pemain", true)
	peluru.set_meta("pemain_penembak", pemain)
	peluru.set_meta("tangan_gun", tangan_gun)
	var asal: Vector2 = posisi_tembak(pemain)
	if pistol != null and is_instance_valid(pistol):
		asal = pistol.global_position
	peluru.set_meta("pos_pemain", asal)
	var arah: Vector2 = sasaran.global_position - asal
	if arah.length() <= 0.001:
		arah = Vector2.RIGHT
	arah = arah_serakan_skill(arah, SkillRef.nilai_tempatan("marksman_spread"), randf())
	var bekas: Node = pemain.get_tree().current_scene
	if bekas == null:
		bekas = pemain.get_parent()
	if bekas == null:
		peluru.free()
		return null
	bekas.add_child(peluru)
	peluru.global_position = asal
	peluru.global_rotation = arah.angle()
	return peluru


## Nod pistol aktif untuk satu tangan (kanan: "Pistol", kiri: "PistolKiri"
## bila dua pistol; pistol tunggal kiri guna nod "Pistol").
static func node_pistol_tangan(pemain: Node, tangan: String) -> Node2D:
	if pemain == null or not is_instance_valid(pemain):
		return null
	for nama in ["Pistol", "PistolKiri"]:
		var nod := pemain.get_node_or_null(nama) as Node2D
		if nod == null or not is_instance_valid(nod):
			continue
		if bool(nod.get("_aktif")) and str(nod.get("_tangan_tetap")) == tangan:
			return nod
	return null


static func _nama_ikon_reload(pemain: Node, tangan: String) -> String:
	if tangan == "left_hand":
		var kiri := pemain.get_node_or_null("PistolKiri") as Node2D
		if kiri != null and bool(kiri.get("_aktif")):
			return "ReloadIconKiri"
	return "ReloadIcon"


## Dapatkan atau cipta ikon reload sebagai anak terus pemain.
static func pastikan_ikon_reload(pemain: Node2D, tangan: String = "right_hand") -> Node2D:
	if pemain == null or not is_instance_valid(pemain):
		return null
	var nama: String = _nama_ikon_reload(pemain, tangan)
	var sedia := pemain.get_node_or_null(nama) as Node2D
	if sedia != null and is_instance_valid(sedia):
		return sedia
	var ikon = SKRIP_RELOAD.new() as Node2D
	if ikon == null:
		return null
	ikon.name = nama
	ikon.set("z_index", 4)
	pemain.add_child(ikon)
	return ikon


## Mula animasi reload 360° selama `durasi` saat di atas pistol tangan itu.
static func mula_reload_visual(pemain: Node2D, durasi: float = MASA_RELOAD,
		tangan: String = "right_hand") -> Node2D:
	if pemain != null and is_instance_valid(pemain) and is_equal_approx(durasi, MASA_RELOAD):
		var sm_skill = pemain.get_node_or_null("/root/SkillManager")
		if sm_skill != null:
			durasi *= float(sm_skill.call("darab", "firearm_reload"))
	var ikon := pastikan_ikon_reload(pemain, tangan)
	if ikon != null and ikon.has_method("mula"):
		ikon.call("mula", durasi, tangan)
	return ikon


static func hentikan_ikon_reload(pemain: Node2D, tangan: String) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var ikon = pemain.get_node_or_null(_nama_ikon_reload(pemain, tangan))
	if ikon != null and ikon.has_method("henti"):
		ikon.call("henti")


static func hentikan_semua_ikon_reload(pemain: Node2D) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	for nama in ["ReloadIcon", "ReloadIconKiri"]:
		var ikon = pemain.get_node_or_null(nama)
		if ikon != null and ikon.has_method("henti"):
			ikon.call("henti")
