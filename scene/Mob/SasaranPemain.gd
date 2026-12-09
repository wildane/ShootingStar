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
