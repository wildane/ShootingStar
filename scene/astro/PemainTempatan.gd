extends RefCounted

## Helper kongsi SP/MP: cari pemain tempatan dalam kumpulan "Player".

static func cari(pokok: SceneTree) -> Node:
	if pokok == null:
		return null
	var mp: bool = NetworkManager.aktif and not NetworkManager.mod_server
	for p in pokok.get_nodes_in_group("Player"):
		if p == null or not is_instance_valid(p) or p.is_queued_for_deletion():
			continue
		if bool(p.get_meta("local", false)) or not mp:
			return p
	return null
