extends "res://server/server_resipi.gd"

## Modul musuh server: senarai musuh, jenis mob, siaran kesan dan lombong.

## Nod mob hidup yang dimiliki server. Tapisan kumpulan penting kerana
## meteorit juga menyimpan meta "id_net" (ruang id berasingan); tanpa tapisan
## carian id boleh memulangkan meteorit, bukan musuh.
func _nod_musuh_hidup(nod) -> bool:
	if not is_instance_valid(nod) or nod.is_queued_for_deletion():
		return false
	if not (nod is Node2D):
		return false
	if not (nod.is_in_group("enemy") or nod.is_in_group("Lebah")):
		return false
	if _benar(nod.get("sedang_mati")) or _benar(nod.get("is_dying")):
		return false
	return true

func _cari_musuh_node(id_musuh: int) -> Node:
	if _dunia == null or not is_instance_valid(_dunia) or id_musuh <= 0:
		return null
	for nod in _dunia.find_children("*", "", true, false):
		if not _nod_musuh_hidup(nod):
			continue
		if int(nod.get_meta("id_net", 0)) == id_musuh:
			return nod
	return null

## Semua musuh hidup yang dimiliki server: husk, boss dan lebah biome.
func _senarai_musuh() -> Array:
	var senarai: Array = []
	if _dunia == null or not is_instance_valid(_dunia):
		return senarai
	for nod in _dunia.find_children("*", "", true, false):
		if not (nod is Node2D) or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if not (nod.is_in_group("enemy") or nod.is_in_group("Lebah")):
			continue
		var jenis := _jenis_musuh(nod)
		# Ikan Galaxy yang sedang mati kekal dalam snapshot sehingga animasi
		# mati habis supaya semua klien main animasi yang sama. Mob lain kekal
		# seperti sebelum ini (dibuang sebaik sedang mati).
		if (_benar(nod.get("sedang_mati")) or _benar(nod.get("is_dying"))) and jenis != "fish":
			continue
		var hp_nilai = nod.get("hp")
		if hp_nilai == null:
			var hc := nod.get_node_or_null("HealthComponent")
			if hc != null:
				hp_nilai = hc.get("hp")
		if hp_nilai == null:
			continue
		if not nod.has_meta("id_net"):
			nod.set_meta("id_net", _id_musuh)
			_id_musuh += 1
		var n: Node2D = nod
		senarai.append({
			"id": int(nod.get_meta("id_net")),
			"jenis": jenis,
			"x": n.global_position.x,
			"y": n.global_position.y,
			"rot": n.global_rotation,
			"hp": int(hp_nilai),
		})
	return senarai

## Jenis mob yang dihantar ke klien. Ikut scene sebenar mob (sama macam
## single player): fish (GalaxyFish), piranha, putter, husk, raider, boss,
## atau lebah:<laluan scene>. Klien memuat scene daripada nama jenis ini.
func _jenis_musuh(nod: Node) -> String:
	if nod.is_in_group("Lebah"):
		var laluan_lebah: String = str(nod.scene_file_path)
		if laluan_lebah != "":
			return "lebah:" + laluan_lebah
		return "lebah"
	var laluan: String = str(nod.scene_file_path)
	if laluan.contains("Piranha"):
		return "piranha"
	if laluan.contains("PutterFish"):
		return "putter"
	if laluan.contains("GalaxyFish"):
		return "fish"
	if laluan.contains("AquaHuskMiniBoss"):
		return "boss"
	var skrip = nod.get_script()
	if skrip != null and str(skrip.resource_path).contains("AquaHuskMiniBoss"):
		return "boss"
	if nod.is_in_group("Raider") or str(nod.get("mod_penyerang")) == "true" or laluan.contains("HuskLurkerRaider"):
		return "raider"
	return "husk"

func _hantar_musuh() -> void:
	var data := {"type": "musuh", "musuh": _senarai_musuh()}
	for id in _klien.keys():
		if _klien[id]["siap"]:
			_hantar(id, data)

## Siar satu mesej kesan kepada semua klien yang sudah siap.
func _siar_kesan(data: Dictionary) -> void:
	for id in _klien.keys():
		if _klien[id]["siap"]:
			_hantar(id, data)

## Klien menembak musuh: server yang tentukan HP dan kematian.
func _lombong_musuh(id_klien: int, id_musuh: int, damage: float = 1.0) -> void:
	if _dunia == null or not is_instance_valid(_dunia) or id_musuh <= 0:
		return
	damage = clampf(damage, 0.0, 20.0)
	if damage <= 0.0:
		damage = 1.0
	for nod in _dunia.find_children("*", "", true, false):
		if not _nod_musuh_hidup(nod):
			continue
		if int(nod.get_meta("id_net", 0)) != id_musuh:
			continue
		if nod.has_method("take_damage"):
			nod.call("take_damage", damage)
		elif nod.get_node_or_null("HealthComponent") != null:
			nod.get_node("HealthComponent").call("take_damage", damage)
		# Siar kesan lombong kepada klien lain supaya bunyi ketukan didengar.
		var kesan := {"type": "kesan", "kesan": "lombong", "musuh": id_musuh}
		for id_lain in _klien.keys():
			if id_lain == id_klien:
				continue
			if _klien[id_lain]["siap"]:
				_hantar(id_lain, kesan)
		return
