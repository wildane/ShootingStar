class_name SasaranPemain
extends RefCounted

## Pembantu carian sasaran untuk musuh.
## Nod pemain tidak dibuang dari scene selepas mati: ia hanya dimatikan dan
## menunggu butang respawn. Jadi pemain yang sudah mati mesti diabaikan,
## kalau tidak musuh terus menyerang tempat kosong.

## Pemain ini masih hidup (atau bukan pemain langsung)?
static func hidup(nod: Node) -> bool:
	if not is_instance_valid(nod):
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
		for nod in pokok.get_nodes_in_group("Spaceship"):
			if nod is Node2D and is_instance_valid(nod) \
					and nod.has_method("dipandu") and bool(nod.call("dipandu")):
				return nod as Node2D
		var pemain := pokok.get_first_node_in_group("Player") as Node2D
		if not hidup(pemain):
			return null
		return pemain
	var terdekat: Node2D = null
	var jarak_terdekat := INF
	for kapal in pokok.get_nodes_in_group("Spaceship"):
		if kapal is Node2D and is_instance_valid(kapal) \
				and kapal.has_method("dipandu") and bool(kapal.call("dipandu")):
			var dk: float = dari.global_position.distance_to((kapal as Node2D).global_position)
			if dk < jarak_terdekat:
				jarak_terdekat = dk
				terdekat = kapal as Node2D
	if terdekat != null:
		return terdekat
	for p in pokok.get_nodes_in_group("Player"):
		if not (p is Node2D) or not hidup(p) or p.is_queued_for_deletion():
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
