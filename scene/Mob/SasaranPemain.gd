class_name SasaranPemain
extends RefCounted

const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")

## Pembantu carian sasaran untuk musuh.
## Nod pemain tidak dibuang dari scene selepas mati: ia hanya dimatikan dan
## menunggu butang respawn. Jadi pemain yang sudah mati mesti diabaikan,
## kalau tidak musuh terus menyerang tempat kosong.

static var _cache_frame: int = -1
static var _cache_pokok: int = 0
static var _cache_spaceship: Array = []
static var _cache_player: Array = []

static func _sedia_cache(pokok: SceneTree) -> void:
	var f: int = Engine.get_physics_frames()
	var pid: int = pokok.get_instance_id()
	if f == _cache_frame and pid == _cache_pokok:
		return
	_cache_frame = f
	_cache_pokok = pid
	_cache_spaceship = pokok.get_nodes_in_group("Spaceship")
	_cache_player = pokok.get_nodes_in_group("Player")

static func _kumpulan(pokok: SceneTree, nama: String) -> Array:
	if not Engine.is_in_physics_frame():
		return pokok.get_nodes_in_group(nama)
	_sedia_cache(pokok)
	if nama == "Spaceship":
		return _cache_spaceship
	return _cache_player

## Nod pemain pertama (sama seperti get_first_node_in_group("Player")).
static func pemain_pertama(pokok: SceneTree) -> Node2D:
	if pokok == null:
		return null
	var senarai: Array = _kumpulan(pokok, "Player")
	if senarai.is_empty():
		return null
	return senarai[0] as Node2D

## Pemain ini masih hidup (atau bukan pemain langsung)?
static func hidup(nod: Node) -> bool:
	if not is_instance_valid(nod):
		return false
	# Semasa transisi tangga/lapisan pemain tidak boleh disasarkan.
	if bool(nod.get_meta("sedang_transisi", false)):
		return false
	var hc: Node = nod.get_node_or_null("HealthComponent")
	if hc != null and ("is_dead" in hc) and bool(hc.is_dead):
		return false
	return true

## Sasaran semasa musuh. Bila pemain sedang memandu kapal, kapal itu jadi
## sasaran: pemain bersembunyi di dalamnya dan badannya dimatikan, jadi musuh
## mesti menyerang kapal, bukan tempat kosong.
## `dari` (pilihan) memilih sasaran terdekat bila ada lebih satu pemain
## (multiplayer); singleplayer hanya ada satu sasaran jadi hasilnya sama.
static func cari(pokok: SceneTree, dari: Node2D = null) -> Node2D:
	if pokok == null:
		return null
	if dari == null:
		for nod in _kumpulan(pokok, "Spaceship"):
			if nod is Node2D and is_instance_valid(nod) \
					and nod.has_method("dipandu") and bool(nod.call("dipandu")):
				return nod as Node2D
		var pemain := pemain_pertama(pokok)
		if not hidup(pemain):
			return null
		return pemain
	var terdekat: Node2D = null
	var jarak_terdekat := INF
	for kapal in _kumpulan(pokok, "Spaceship"):
		if kapal is Node2D and is_instance_valid(kapal) \
				and kapal.has_method("dipandu") and bool(kapal.call("dipandu")):
			if not LapisanRef.sama_lapisan(dari, kapal):
				continue
			var dk: float = dari.global_position.distance_to((kapal as Node2D).global_position)
			if dk < jarak_terdekat:
				jarak_terdekat = dk
				terdekat = kapal as Node2D
	if terdekat != null:
		return terdekat
	for p in _kumpulan(pokok, "Player"):
		if not (p is Node2D) or not hidup(p) or p.is_queued_for_deletion():
			continue
		# Mob hanya sasarkan pemain dengan ID lapisan kawasan yang sama.
		if not LapisanRef.sama_lapisan(dari, p):
			continue
		var d: float = dari.global_position.distance_to((p as Node2D).global_position)
		if d < jarak_terdekat:
			jarak_terdekat = d
			terdekat = p as Node2D
	return terdekat

## Ada dinding antara dua nod? Badan fizik sasaran sendiri tidak dikira
## halangan, kalau tidak kapal dianggap dinding dan musuh tak nampak sasarannya.
static func ada_halangan(dari: Node2D, sasaran: Node2D, layer: int) -> bool:
	if not is_instance_valid(dari) or not is_instance_valid(sasaran):
		return false
	var dunia := dari.get_world_2d()
	if dunia == null:
		return false
	var kecuali: Array[RID] = []
	if dari is CollisionObject2D:
		kecuali.append((dari as CollisionObject2D).get_rid())
	if sasaran.has_method("rid_badan"):
		var rid: RID = sasaran.call("rid_badan")
		if rid.is_valid():
			kecuali.append(rid)
	var query := PhysicsRayQueryParameters2D.create(
		dari.global_position, sasaran.global_position, layer, kecuali)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	return not dunia.direct_space_state.intersect_ray(query).is_empty()
