extends Node2D

## Klien ujian MP dua pemain (dijalankan sebagai proses berasingan).
## - penembak: equip Gun, tembak mob ujian, jejak peluru visual sendiri.
## - pemerhati: tunggu tembakan pemain jauh, jejak peluru visual & kesan hit.
## Tulis laporan JSON ke fail `--lapor=...` untuk diorakestra oleh ujian induk.

const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const PistolVisualRef := preload("res://scene/astro/PistolVisual.gd")
const ID_GUN := "item_0043"
const ID_MOB_UJI := 900001
var url: String = "ws://127.0.0.1:8899"

var peranan: String = "penembak"
var email: String = ""
var lapor_path: String = ""
var dir_koordinasi: String = ""
var _init: bool = false
var _kesan: Array = []
var _level: Node = null


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--peranan="):
			peranan = arg.trim_prefix("--peranan=")
		elif arg.begins_with("--email="):
			email = arg.trim_prefix("--email=")
		elif arg.begins_with("--lapor="):
			lapor_path = arg.trim_prefix("--lapor=")
		elif arg.begins_with("--dir="):
			dir_koordinasi = arg.trim_prefix("--dir=")
		elif arg.begins_with("--url="):
			url = arg.trim_prefix("--url=")
	call_deferred("_jalan")


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame


func _tunggu_syarat(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())


func _on_init(_d: Dictionary) -> void:
	_init = true


func _on_kesan(data: Dictionary) -> void:
	_kesan.append(data.duplicate(true))


func _pemain_mp() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and is_instance_valid(p) and bool(p.get_meta("local", false)):
			return p as Node2D
	return null


func _cari_musuh_mp(id: int) -> Node2D:
	for m in get_tree().get_nodes_in_group("enemy_mp"):
		if m is Node2D and is_instance_valid(m) and int(m.get_meta("id_server", 0)) == id:
			return m as Node2D
	return null


func _sambung_dan_muat_level() -> bool:
	if not NetworkManager.init_received.is_connected(_on_init):
		NetworkManager.init_received.connect(_on_init)
	if not NetworkManager.kesan_update.is_connected(_on_kesan):
		NetworkManager.kesan_update.connect(_on_kesan)
	for cubaan in 3:
		_init = false
		NetworkManager.aktif = false
		var ralat := NetworkManager.connect_server(url, email, "Gun")
		if ralat == OK:
			var akhir := Time.get_ticks_msec() + 15000
			while Time.get_ticks_msec() < akhir and not _init:
				await get_tree().process_frame
		if _init:
			break
		NetworkManager.putuskan()
		await _tunggu(800)
	if not _init:
		return false
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	_level = LEVEL_SCENE.instantiate()
	add_child(_level)
	return await _tunggu_syarat(12000, func():
		return _pemain_mp() != null and _level.get_node_or_null("MultiplayerWorld") != null)


func _tulis_laporan(laporan: Dictionary) -> void:
	if lapor_path == "":
		return
	var f := FileAccess.open(lapor_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(laporan))
		f.close()


func _cari_pemain_jauh(mw) -> Node2D:
	if mw == null:
		return null
	var d = mw.get("_pemain_jauh")
	if typeof(d) != TYPE_DICTIONARY:
		return null
	for id in (d as Dictionary).keys():
		if str(id) == str(NetworkManager.user_id):
			continue
		var p = (d as Dictionary)[id]
		if p is Node2D and is_instance_valid(p):
			return p as Node2D
	return null


func _hitung_kesan(jenis: String) -> int:
	var n := 0
	for k in _kesan:
		if str(k.get("kesan", "")) != jenis:
			continue
		if peranan == "pemerhati" and str(k.get("owner", "")) == str(NetworkManager.user_id):
			continue
		n += 1
	return n


func _jejak_peluru(pemain: Node2D, musuh: Node2D, pistol: Node2D) -> Dictionary:
	var mw = _level.get_node_or_null("MultiplayerWorld")
	var dilacak: Dictionary = {}
	var damage_number_nampak := false
	var hp_label_nampak := false
	var mula := Time.get_ticks_msec()
	while Time.get_ticks_msec() - mula < 4500:
		var cs := get_tree().current_scene
		if cs != null:
			for anak in cs.get_children():
				var skrip = anak.get_script()
				if skrip != null and str(skrip.resource_path).ends_with("DamageNumber.gd"):
					damage_number_nampak = true
		if musuh.get_node_or_null("DamageHpLabel") != null:
			hp_label_nampak = true
		var gel = mw.get("_peluru_dron") if mw != null else {}
		if typeof(gel) == TYPE_DICTIONARY:
			for pid in (gel as Dictionary).keys():
				var n = gel[pid]
				if not is_instance_valid(n) or not (n is Node2D):
					continue
				var n2 := n as Node2D
				if not dilacak.has(pid):
					var s: Vector2 = n2.global_position
					var skrip_n = n2.get_script()
					var rec := {
						"start": s, "last": s, "max_move": 0.0, "removed": false,
						"visible_ok": bool(n2.visible and n2.is_visible_in_tree()),
						"script_ok": skrip_n != null and str(skrip_n.resource_path).ends_with("DroneBullet.gd"),
						"parent_ok": bool(cs != null and n2.get_parent() == cs),
					}
					dilacak[pid] = rec
				var rec2: Dictionary = dilacak[pid]
				var pos: Vector2 = n2.global_position
				rec2["last"] = pos
				rec2["max_move"] = maxf(float(rec2["max_move"]), pos.distance_to(rec2["start"]))
				rec2["visible_ok"] = bool(rec2["visible_ok"]) and n2.visible and n2.is_visible_in_tree()
			for pid in dilacak.keys():
				if not (gel as Dictionary).has(pid) and not bool((dilacak[pid] as Dictionary)["removed"]):
					(dilacak[pid] as Dictionary)["removed"] = true
		var shots := _hitung_kesan("gun_shot")
		var hits := _hitung_kesan("gun_hit")
		if shots >= 2 and hits >= 2 and int(musuh.get("hp")) <= 18:
			break
		await get_tree().process_frame

	var peluru: Array = []
	var semua_ok := true
	var muzzle: Vector2 = pistol.global_position if pistol != null and is_instance_valid(pistol) else pemain.global_position
	var pistol_kiri := pemain.get_node_or_null("PistolKiri") as Node2D
	var muzzle_kiri: Vector2 = pistol_kiri.global_position if pistol_kiri != null and is_instance_valid(pistol_kiri) else muzzle
	var dekat_kanan := false
	var dekat_kiri := false
	var titik_unik: Dictionary = {}
	for pid in dilacak.keys():
		var rec: Dictionary = dilacak[pid]
		var start: Vector2 = rec["start"]
		var last: Vector2 = rec["last"]
		var gerak: Vector2 = last - start
		var ke_musuh: Vector2 = musuh.global_position - start
		var arah_ok: bool = gerak.length() > 0.01 and gerak.dot(ke_musuh) > 0.0
		var dekat_muncung: bool = start.distance_to(muzzle) <= 100.0
		var item := {
			"pid": int(pid), "start": [start.x, start.y], "last": [last.x, last.y],
			"max_move": float(rec["max_move"]), "removed": bool(rec["removed"]),
			"visible_ok": bool(rec["visible_ok"]), "script_ok": bool(rec["script_ok"]),
			"parent_ok": bool(rec["parent_ok"]), "arah_ok": arah_ok,
			"dekat_muncung": dekat_muncung,
		}
		peluru.append(item)
		if start.distance_to(muzzle) <= 100.0:
			dekat_kanan = true
		if start.distance_to(muzzle_kiri) <= 100.0:
			dekat_kiri = true
		titik_unik[Vector2i(roundi(start.x), roundi(start.y))] = true
		semua_ok = semua_ok and bool(rec["visible_ok"]) and bool(rec["script_ok"]) \
			and bool(rec["parent_ok"]) and bool(rec["removed"]) \
			and float(rec["max_move"]) > 3.0 and arah_ok and dekat_muncung
	var dua_muncung: bool = peluru.size() >= 2 and dekat_kanan and dekat_kiri and titik_unik.size() >= 2
	return {
		"semua_ok": semua_ok,
		"dua_muncung": dua_muncung,
		"peluru": peluru,
		"bil_peluru": peluru.size(),
		"gun_shot": _hitung_kesan("gun_shot"),
		"gun_hit": _hitung_kesan("gun_hit"),
		"hp_musuh": int(musuh.get("hp")),
		"damage_number": damage_number_nampak,
		"hp_label": hp_label_nampak,
	}


func _jalan() -> void:
	var ok_sambung: bool = await _sambung_dan_muat_level()
	var laporan: Dictionary = {"peranan": peranan, "sambung": ok_sambung, "ok": false}
	if not ok_sambung:
		_tulis_laporan(laporan)
		await _tunggu(100)
		get_tree().quit(1)
		return
	var pemain := _pemain_mp()
	var mw = _level.get_node("MultiplayerWorld")
	var wadah_musuh := {"nod": null}
	var ada_musuh: bool = await _tunggu_syarat(12000, func():
		var m = _cari_musuh_mp(ID_MOB_UJI)
		wadah_musuh["nod"] = m
		return m != null)
	var musuh: Node2D = wadah_musuh["nod"] as Node2D
	laporan["musuh"] = ada_musuh
	if peranan == "penembak":
		var inv := get_node_or_null("/root/InventoryManager")
		await _tunggu_syarat(5000, func():
			if inv == null:
				return false
			var arr = inv.get("senarai_barang")
			if typeof(arr) != TYPE_ARRAY or (arr as Array).is_empty():
				return false
			return str(((arr as Array)[0] as Dictionary).get("id", "")) == ID_GUN)
		await _tunggu_syarat(3000, func(): return mw == null or bool(mw.get("_pos_tersimpan_dipaka")))
		await _tunggu(300)
		NetworkManager.equip_aksi(ID_GUN, "right_hand", true)
		await _tunggu(250)
		NetworkManager.equip_aksi(ID_GUN, "left_hand", true)
		await _tunggu(250)
		EquipSenjataRef.set_slot_items(pemain, {"right_hand": ID_GUN, "left_hand": ID_GUN})
		pemain.global_position = Vector2(141.0, 220.0)
		var pistol := pemain.get_node_or_null("Pistol") as Node2D
		if pistol != null:
			pistol.set_process(false)
		var sprite_base := pemain.get_node_or_null("SpriteBase") as Node2D
		if sprite_base != null:
			sprite_base.rotation = 0.0
		# Tunggu pemerhati sedia (melihat pemain jauh & pistol) sebelum menembak.
		var sedia_pemerhati := dir_koordinasi + "/pemerhati_sedia.flag"
		var akhir := Time.get_ticks_msec() + 12000
		while Time.get_ticks_msec() < akhir and not FileAccess.file_exists(sedia_pemerhati):
			await get_tree().process_frame
		await _tunggu(500)
		_kesan.clear()
		if pistol != null and is_instance_valid(pistol):
			pistol.set_process(true)
		var hasil := await _jejak_peluru(pemain, musuh, pistol)
		laporan["hasil"] = hasil
		laporan["ok"] = bool(hasil.get("semua_ok", false)) \
			and int(hasil.get("bil_peluru", 0)) >= 2 \
			and bool(hasil.get("dua_muncung", false)) \
			and int(hasil.get("gun_hit", 0)) >= 2 \
			and int(hasil.get("hp_musuh", 99)) <= 18 \
			and bool(hasil.get("damage_number", false)) \
			and bool(hasil.get("hp_label", false))
	else:
		# Pemerhati: tunggu pemain jauh (penembak) wujud dan pistolnya aktif.
		var wadah_jauh := {"nod": null}
		var siap = await _tunggu_syarat(15000, func():
			var p := _cari_pemain_jauh(mw)
			wadah_jauh["nod"] = p
			return p != null and is_instance_valid(p) \
				and EquipSenjataRef.senjata_aktif(p) == ID_GUN \
				and p.get_node_or_null("Pistol") != null \
				and p.get_node_or_null("PistolKiri") != null)
		var pemain_jauh: Node2D = wadah_jauh["nod"] as Node2D
		laporan["pemain_jauh_siap"] = siap
		if siap and pemain_jauh != null and is_instance_valid(pemain_jauh):
			var f := FileAccess.open(dir_koordinasi + "/pemerhati_sedia.flag", FileAccess.WRITE)
			if f != null:
				f.store_string("sedia")
				f.close()
			var pistol_jauh := pemain_jauh.get_node_or_null("Pistol") as Node2D
			var hasil := await _jejak_peluru(pemain_jauh, musuh, pistol_jauh)
			laporan["hasil"] = hasil
			laporan["ok"] = bool(hasil.get("semua_ok", false)) \
				and int(hasil.get("bil_peluru", 0)) >= 2 \
				and bool(hasil.get("dua_muncung", false)) \
				and int(hasil.get("gun_hit", 0)) >= 2 \
				and int(hasil.get("hp_musuh", 99)) <= 18 \
				and bool(hasil.get("damage_number", false)) \
				and bool(hasil.get("hp_label", false))
	_tulis_laporan(laporan)
	NetworkManager.putuskan()
	NetworkManager.aktif = false
	await _tunggu(200)
	get_tree().quit(0 if bool(laporan.get("ok", false)) else 1)
