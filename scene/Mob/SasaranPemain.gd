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
static func cari(pokok: SceneTree) -> Node2D:
	if pokok == null:
		return null
	for nod in pokok.get_nodes_in_group("Spaceship"):
		if nod is Node2D and is_instance_valid(nod) \
				and nod.has_method("dipandu") and bool(nod.call("dipandu")):
			return nod as Node2D
	var pemain := pokok.get_first_node_in_group("Player") as Node2D
	if not hidup(pemain):
		return null
	return pemain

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
