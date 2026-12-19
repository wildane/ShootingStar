extends Node2D

## Ujian integrasi Part 9: klien sebenar (level_3 + MultiplayerWorld) dan klien
## mentah kedua ke server ujian port 8899. Sahkan biome lebah hanya di server,
## state sarang/ratu/respawn disiarkan, serangan lebah/ratu sampai ke klien,
## dan (dengan --tunggu-respawn) koloni lahir semula selepas 5 minit.
## Mod --mod=restart: semak join selepas server dimulakan semula.

var URL := "ws://127.0.0.1:8899"
var lulus: bool = true
var _init: bool = false
var _mod_restart: bool = false
var _mod_respawn: bool = false
var _tunggu_respawn: bool = false
var _vital_terakhir: Dictionary = {}
var _hp_min: int = 999
var _ws_b: WebSocketPeer = null
var _simpan_b: Dictionary = {}
var _kesan_a: Array = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			URL = arg.trim_prefix("--url=")
		elif arg == "--mod=restart":
			_mod_restart = true
		elif arg == "--mod=respawn":
			_mod_respawn = true
		elif arg == "--tunggu-respawn":
			_tunggu_respawn = true
	NetworkManager.vital_update.connect(_on_vital)
	NetworkManager.kesan_update.connect(_on_kesan_a)
	call_deferred("_jalan")


func _on_vital(v: Dictionary) -> void:
	_vital_terakhir = v.duplicate(true)
	if v.has("hp"):
		_hp_min = mini(_hp_min, int(v.get("hp", 999)))

func _on_kesan_a(d: Dictionary) -> void:
	_kesan_a.append(str(d.get("kesan", "")))
	if _kesan_a.size() > 200:
		_kesan_a.pop_front()


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if _ws_b != null:
			_proses_ws(_ws_b, _simpan_b)
		await get_tree().process_frame


func _proses_ws(ws: WebSocketPeer, simpan: Dictionary) -> void:
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	ws.poll()
	while ws.get_available_packet_count() > 0:
		var d = JSON.parse_string(ws.get_packet().get_string_from_utf8())
		if typeof(d) != TYPE_DICTIONARY:
			continue
		var jenis := str(d.get("type", ""))
		if jenis == "ping":
			ws.send_text(JSON.stringify({"type": "pong"}))
			continue
		if jenis == "kesan":
			if not simpan.has("kesan"):
				simpan["kesan"] = {}
			(simpan["kesan"] as Dictionary)[str(d.get("kesan", ""))] = d
			if not simpan.has("kesan_senarai"):
				simpan["kesan_senarai"] = []
			(simpan["kesan_senarai"] as Array).append(d)
		else:
			simpan[jenis] = d


func _pump(ws: WebSocketPeer, simpan: Dictionary, ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		_proses_ws(ws, simpan)
		await get_tree().process_frame


func _pump_sehingga(ws: WebSocketPeer, simpan: Dictionary, ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		_proses_ws(ws, simpan)
		if syarat.call():
			return true
		await get_tree().process_frame
	return bool(syarat.call())


func _join_mentah(ws: WebSocketPeer, email: String) -> String:
	ws.connect_to_url(URL)
	var akhir := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < akhir and ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		ws.poll()
		await get_tree().process_frame
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return ""
	ws.send_text(JSON.stringify({"type": "join", "email": email, "name": email.split("@")[0]}))
	akhir = Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < akhir:
		ws.poll()
		while ws.get_available_packet_count() > 0:
			var d = JSON.parse_string(ws.get_packet().get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and str(d.get("type", "")) == "init":
				return str(d.get("id", ""))
		await get_tree().process_frame
	return ""


func _on_init(_d) -> void:
	_init = true


func _sambung_klien(email: String) -> bool:
	_init = false
	if not NetworkManager.init_received.is_connected(_on_init):
		NetworkManager.init_received.connect(_on_init)
	NetworkManager.connect_server(URL, email, "Bug9A")
	var akhir := Time.get_ticks_msec() + 7000
	while Time.get_ticks_msec() < akhir and not _init:
		await get_tree().process_frame
	if not _init:
		return false
	NetworkManager.aktif = true
	return NetworkManager.user_id != ""


func _senarai_musuh(simpan: Dictionary) -> Array:
	var m = simpan.get("musuh", {})
	if typeof(m) != TYPE_DICTIONARY:
		return []
	var s = m.get("musuh", [])
	return s if typeof(s) == TYPE_ARRAY else []


func _senarai_sarang(simpan: Dictionary) -> Array:
	var m = simpan.get("musuh", {})
	if typeof(m) != TYPE_DICTIONARY:
		return []
	var s = m.get("sarang", [])
	return s if typeof(s) == TYPE_ARRAY else []


func _lebah_sahaja(simpan: Dictionary) -> Array:
	var hasil: Array = []
	for item in _senarai_musuh(simpan):
		if typeof(item) == TYPE_DICTIONARY and str(item.get("jenis", "")).begins_with("lebah:"):
			hasil.append(item)
	return hasil


func _sarang_snapshot(simpan: Dictionary, id: int) -> Dictionary:
	for item in _senarai_sarang(simpan):
		if typeof(item) == TYPE_DICTIONARY and int(item.get("id", 0)) == id:
			return item
	return {}


func _ada_kesan(simpan: Dictionary, nama: String, syarat: Callable = Callable()) -> bool:
	var senarai = simpan.get("kesan_senarai", [])
	if typeof(senarai) != TYPE_ARRAY:
		return false
	for d in senarai:
		if typeof(d) != TYPE_DICTIONARY or str(d.get("kesan", "")) != nama:
			continue
		if not syarat.is_valid() or bool(syarat.call(d)):
			return true
	return false


func _kira_mirror_lebah(mw: Node) -> int:
	var bil := 0
	var musuh: Dictionary = mw.get("_musuh")
	for id in musuh.keys():
		var n = musuh[id]
		if n == null or not is_instance_valid(n):
			continue
		if n.get("spesies") != null:
			bil += 1
	return bil


func _kunci_sarang(mw: Node, id: int) -> Node2D:
	return (mw.get("_sarang_server") as Dictionary).get(str(id), null)


func _jalan() -> void:
	var ok := await _sambung_klien("bug9.a@shootingstar.test")
	_semak(ok, "klien sebenar A bersambung dan terima init (id %s)" % NetworkManager.user_id)
	if not ok:
		_selesai()
		return
	seed(NetworkManager.seed_dunia)
	var level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(level)
	await _tunggu(1500)
	var mw = level.get_node_or_null("MultiplayerWorld")
	var biome = level.get_node_or_null("BiomeLebah")
	_semak(mw != null and biome != null, "MultiplayerWorld dan BiomeLebah wujud")
	if mw == null or biome == null:
		_selesai()
		return
	var local: Node2D = null
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and p.get_meta("local", false):
			local = p
			break
	if local == null:
		_semak(false, "pemain tempatan wujud")
		_selesai()
		return
	local.set_physics_process(false)
	if _mod_respawn:
		# Semak klien yang join selepas koloni lahir semula (300s) dapat state baharu.
		await _tunggu(800)
		var mirror := _kira_mirror_lebah(mw)
		var ratu_m := 0
		for mir in (mw.get("_musuh") as Dictionary).values():
			if mir != null and is_instance_valid(mir) and str(mir.get("spesies")) == "ratu":
				ratu_m += 1
		var ada_pasif := false
		for k in (biome.get("_koloni") as Array):
			var s = k.get("sarang")
			if s != null and is_instance_valid(s) and bool(s.get("pasif")):
				ada_pasif = true
		_semak(mirror >= 26, "selepas respawn: cermin lebah baharu lengkap (%d)" % mirror)
		_semak(ratu_m == 3, "selepas respawn: 3 ratu baharu dipapar (%d)" % ratu_m)
		_semak(not ada_pasif, "selepas respawn: sarang tidak lagi pasif")
		NetworkManager.putuskan()
		_selesai()
		return
	var ws_b := WebSocketPeer.new()
	var simpan_b := {}
	_ws_b = ws_b
	_simpan_b = simpan_b
	var id_b := await _join_mentah(ws_b, "bug9.b@shootingstar.test")
	var pos_awal: Vector2 = local.global_position
	ws_b.send_text(JSON.stringify({"type": "pos", "x": pos_awal.x + 40.0, "y": pos_awal.y + 40.0,
		"state": "base", "rot_visual": 0.2}))
	await _pump(ws_b, simpan_b, 1200)
	_semak(id_b != "" and _senarai_musuh(simpan_b).size() > 0, "klien mentah B join dan terima snapshot musuh")

	# 1) 9.1: biome dan lebah di server sahaja; klien hanya cermin visual.
	var koloni: Array = biome.get("_koloni")
	_semak(koloni.size() == 3, "biome klien ada 3 koloni (%d)" % koloni.size())
	var sarang_a: Array = []
	for k in koloni:
		var s = k.get("sarang")
		if s != null and is_instance_valid(s):
			sarang_a.append(s)
	_semak(sarang_a.size() == 3, "klien ada 3 sarang visual")
	_semak(get_tree().get_nodes_in_group("Lebah").size() == 0,
		"klien: tiada lebah AI tempatan dalam kumpulan Lebah (%d)" % get_tree().get_nodes_in_group("Lebah").size())
	var lebah_b := _lebah_sahaja(simpan_b)
	_semak(lebah_b.size() == 26, "server: 26 lebah biome dalam snapshot (%d)" % lebah_b.size())
	await _pump_sehingga(ws_b, simpan_b, 3000, func(): return (mw.get("_sarang_server") as Dictionary).size() == 3)
	var sarang_srv: Dictionary = mw.get("_sarang_server")
	_semak(sarang_srv.size() == 3, "klien: 3 sarang dipadankan dengan id server (%d)" % sarang_srv.size())
	var sarang_b := _senarai_sarang(simpan_b)
	_semak(sarang_b.size() == 3, "snapshot musuh siar 3 state sarang (%d)" % sarang_b.size())
	var padan_semua: bool = true
	var medan_sah: bool = true
	for item in sarang_b:
		if typeof(item) != TYPE_DICTIONARY:
			medan_sah = false
			continue
		for m in ["madu", "marah", "ratu_keluar", "habis", "pasif", "masa_semua"]:
			if not item.has(m):
				medan_sah = false
		var id := int(item.get("id", 0))
		var nod = _kunci_sarang(mw, id)
		if nod == null or int(nod.get("madu")) != int(item.get("madu", -1)) \
				or bool(nod.get("ratu_keluar")) != bool(item.get("ratu_keluar", false)) \
				or bool(nod.get("habis")) != bool(item.get("habis", false)) \
				or bool(nod.get("pasif")) != bool(item.get("pasif", false)):
			padan_semua = false
	_semak(medan_sah, "state sarang mengandungi madu/marah/ratu_keluar/habis/pasif/masa_semua")
	_semak(padan_semua, "state sarang server sama dengan sarang cermin klien")
	var semua_mirror: bool = true
	for item in lebah_b:
		var id_s := str(int(item.get("id", 0)))
		var mir = (mw.get("_musuh") as Dictionary).get(id_s, null)
		if mir == null or not is_instance_valid(mir) or mir.get("spesies") == null \
				or not bool(mir.get_meta("dari_server", false)) \
				or mir.is_physics_processing() or mir.is_processing():
			semua_mirror = false
			break
	_semak(semua_mirror, "klien: semua 26 lebah server jadi cermin visual tanpa AI")
	if _mod_restart:
		# Semak join selepas restart: semua lebah/sarang wujud dan segerak.
		_semak(_kira_mirror_lebah(mw) >= 26, "selepas restart: cermin lebah lengkap (%d)" % _kira_mirror_lebah(mw))
		ws_b.close()
		NetworkManager.putuskan()
		_selesai()
		return

	# 2) 9.2: harvest sarang -> madu turun, marah, ratu keluar disiarkan.
	var hp_awal := int(_vital_terakhir.get("hp", 10))
	_semak(hp_awal > 0, "HP awal pemain tempatan daripada server (%d)" % hp_awal)
	var sarang_amber: Node2D = sarang_a[0]
	var id_amber: int = 0
	await _tunggu(100)
	id_amber = int(sarang_amber.get_meta("id_server", 0))
	_semak(id_amber > 0, "sarang Amber ada id server (%d)" % id_amber)
	var madu_awal := int(_sarang_snapshot(simpan_b, id_amber).get("madu", int(sarang_amber.get("madu"))))
	_semak(madu_awal >= 1, "madu awal sarang Amber daripada server (%d)" % madu_awal)
	local.global_position = sarang_amber.global_position + Vector2(8.0, 0.0)
	var dapat_harvest := await _pump_sehingga(ws_b, simpan_b, 4000, func():
		return _ada_kesan(simpan_b, "sarang_harvest", func(d): return int(d.get("id", 0)) == id_amber))
	_semak(dapat_harvest, "klien A harvest sarang; klien B terima kesan sarang_harvest")
	var ev_harvest: Dictionary = {}
	for d in simpan_b.get("kesan_senarai", []):
		if typeof(d) == TYPE_DICTIONARY and str(d.get("kesan", "")) == "sarang_harvest" \
				and int(d.get("id", 0)) == id_amber:
			ev_harvest = d
			break
	_semak(int(ev_harvest.get("madu", 999)) < madu_awal,
		"madu sarang turun disiarkan (%d -> %d)" % [madu_awal, int(ev_harvest.get("madu", -1))])
	_semak(float(ev_harvest.get("marah", 0.0)) > 0.0,
		"peringkat kemarahan koloni disiarkan (%.2f)" % float(ev_harvest.get("marah", 0.0)))
	await _pump(ws_b, simpan_b, 350)
	var sarang_b1 := _sarang_snapshot(simpan_b, id_amber)
	_semak(not sarang_b1.is_empty() and float(sarang_b1.get("marah", 0.0)) > 0.0,
		"snapshot musuh bawa marah sarang (%.2f)" % float(sarang_b1.get("marah", 0.0)))
	_semak(float(sarang_amber.get("marah")) > 0.0 and int(sarang_amber.get("madu")) == int(sarang_b1.get("madu", -1)),
		"klien A segerak dengan snapshot B (madu %s, marah %.1f)" % [sarang_b1.get("madu"), float(sarang_amber.get("marah"))])
	# Ratu keluar bila madu <= 2: harvest berulang ikut kadar server (1s).
	var id_ratu := 0
	var dapat_ratu := false
	for _cubaan in 26:
		NetworkManager.send({"type": "sarang_harvest", "id": id_amber})
		await _pump(ws_b, simpan_b, 1100)
		for item in _lebah_sahaja(simpan_b):
			if str(item.get("jenis", "")).contains("LebahRatu"):
				id_ratu = int(item.get("id", 0))
				dapat_ratu = true
				break
		if dapat_ratu:
			break
	_semak(dapat_ratu, "ratu muncul dalam snapshot selepas madu <= 2")
	_semak(bool(sarang_amber.get("ratu_keluar")) and bool(_sarang_snapshot(simpan_b, id_amber).get("ratu_keluar", false)),
		"ratu_keluar disiarkan ke sarang")
	await _pump(ws_b, simpan_b, 300)
	var mirror_ratu = (mw.get("_musuh") as Dictionary).get(str(id_ratu), null)
	_semak(id_ratu > 0 and mirror_ratu != null and is_instance_valid(mirror_ratu)
		and str(mirror_ratu.get("spesies")) == "ratu", "klien A papar cermin ratu (id %d)" % id_ratu)
	# Teruskan harvest sampai sarang habis; kesan habis disiarkan.
	var habis_ev := false
	for _cubaan in 20:
		if bool(sarang_amber.get("habis")):
			break
		NetworkManager.send({"type": "sarang_harvest", "id": id_amber})
		await _pump(ws_b, simpan_b, 1100)
		if bool(_sarang_snapshot(simpan_b, id_amber).get("habis", false)):
			break
	await _pump(ws_b, simpan_b, 300)
	for d in simpan_b.get("kesan_senarai", []):
		if typeof(d) == TYPE_DICTIONARY and str(d.get("kesan", "")) == "sarang_harvest" \
				and int(d.get("id", 0)) == id_amber and bool(d.get("habis_baru", false)):
			habis_ev = true
			break
	_semak(bool(sarang_amber.get("habis")) and bool(_sarang_snapshot(simpan_b, id_amber).get("habis", false))
		and habis_ev, "sarang habis disiarkan ke semua klien (habis_baru)")
	var spr_amber = sarang_amber.get_node_or_null("Sprite2D") as Sprite2D
	_semak(spr_amber != null and spr_amber.modulate != Color.WHITE, "klien A gelapkan sarang yang habis")

	# 3) Serangan klien ke ratu: HP turun, marah; ratu balas dengan sengat jauh.
	# Jauhkan pemain ~150px dari ratu supaya sengat jauh kelihatan bergerak.
	var mir_r_awal = (mw.get("_musuh") as Dictionary).get(str(id_ratu), null)
	if mir_r_awal != null and is_instance_valid(mir_r_awal):
		local.global_position = (mir_r_awal as Node2D).global_position + Vector2(150.0, 0.0)
	await _pump(ws_b, simpan_b, 500)
	var hp_ratu_awal := 0
	for item in _lebah_sahaja(simpan_b):
		if int(item.get("id", 0)) == id_ratu:
			hp_ratu_awal = int(item.get("hp", 0))
			break
	_hp_min = hp_awal
	NetworkManager.send({"type": "musuh", "id": id_ratu, "damage": 1.0})
	var hp_ratu_baru := -1
	var marah_server := 0.0
	var nampak_sengat_a := false
	var maks_sengat_a := 0
	var dapat_sengat_b := false
	var dapat_luput := false
	var kena_projektil := false
	var dapat_sengat_kena := false
	var akhir := Time.get_ticks_msec() + 13000
	while Time.get_ticks_msec() < akhir:
		_proses_ws(ws_b, simpan_b)
		var saiz_sengat_a := (mw.get("_sengat_ratu") as Dictionary).size()
		maks_sengat_a = maxi(maks_sengat_a, saiz_sengat_a)
		if saiz_sengat_a > 0:
			nampak_sengat_a = true
		if hp_ratu_baru < 0:
			for item in _lebah_sahaja(simpan_b):
				if int(item.get("id", 0)) == id_ratu and int(item.get("hp", 0)) == hp_ratu_awal - 1:
					hp_ratu_baru = int(item.get("hp", 0))
					marah_server = float(item.get("marah", 0.0))
					break
		if _ada_kesan(simpan_b, "ratu_sengat", func(d): return int(d.get("id", 0)) > 0):
			dapat_sengat_b = true
		if _ada_kesan(simpan_b, "ratu_sengat_luput", func(d): return bool(d.get("kena", false))):
			kena_projektil = true
			dapat_luput = true
		elif _ada_kesan(simpan_b, "ratu_sengat_luput"):
			dapat_luput = true
		if _ada_kesan(simpan_b, "lebah_sengat_kena"):
			dapat_sengat_kena = true
		if hp_ratu_baru >= 0 and marah_server > 0.0 and _hp_min < hp_awal \
				and nampak_sengat_a and dapat_sengat_b and dapat_luput and dapat_sengat_kena:
			break
		await get_tree().process_frame
	_semak(hp_ratu_baru == hp_ratu_awal - 1, "serangan klien kurangkan HP ratu (%d -> %d)" % [hp_ratu_awal, hp_ratu_baru])
	_semak(marah_server > 0.0, "ratu marah selepas ditembak (%.1f)" % marah_server)
	await _pump(ws_b, simpan_b, 300)
	var mirror_ratu2 = (mw.get("_musuh") as Dictionary).get(str(id_ratu), null)
	_semak(mirror_ratu2 != null and is_instance_valid(mirror_ratu2)
		and float(mirror_ratu2.get("_marah")) > 0.0, "klien A dapat state marah ratu daripada snapshot")
	_semak(dapat_sengat_b, "kesan ratu_sengat disiarkan ke klien lain")
	_semak(nampak_sengat_a, "klien A papar cermin sengat ratu yang bergerak (maks %d, kesan A ratu_sengat=%d)" % [maks_sengat_a, _kesan_a.count("ratu_sengat")])
	_semak(dapat_luput, "kesan ratu_sengat_luput disiarkan")
	_semak(kena_projektil or dapat_sengat_kena or _hp_min < hp_awal,
		"serangan ratu/lebah cedera pemain di server")
	_semak(_hp_min < hp_awal, "HP pemain tempatan turun akibat serangan lebah (%d -> %d)" % [hp_awal, _hp_min])
	_semak(dapat_sengat_kena, "kesan sengat melekat (lebah_sengat_kena) disiarkan")
	await _pump(ws_b, simpan_b, 300)

	# 4) Musnahkan semua lebah + ratu: sarang pasif dan timer respawn disiarkan.
	var semua_pasif := false
	for cubaan in 8:
		var ids: Array = []
		for item in _lebah_sahaja(simpan_b):
			ids.append(int(item.get("id", 0)))
		if ids.is_empty():
			var semua := true
			for item in _senarai_sarang(simpan_b):
				if typeof(item) == TYPE_DICTIONARY and not bool(item.get("pasif", false)):
					semua = false
			if semua:
				semua_pasif = true
				break
			await _pump(ws_b, simpan_b, 400)
			continue
		for id_m in ids:
			for _k in 4:
				NetworkManager.send({"type": "musuh", "id": int(id_m), "damage": 20.0})
		await _pump(ws_b, simpan_b, 700)
	await _pump(ws_b, simpan_b, 600)
	if not semua_pasif:
		semua_pasif = true
		for item in _senarai_sarang(simpan_b):
			if typeof(item) == TYPE_DICTIONARY and not bool(item.get("pasif", false)):
				semua_pasif = false
	_semak(_lebah_sahaja(simpan_b).is_empty(), "semua lebah/ratu musnah hilang dari snapshot")
	_semak(semua_pasif, "semua sarang jadi pasif selepas koloni musnah")
	var timer_ada := true
	var timer_turun := true
	for item in _senarai_sarang(simpan_b):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		if float(item.get("masa_semua", 0.0)) <= 0.0 or float(item.get("masa_semua", 0.0)) > 300.0:
			timer_ada = false
		if not bool(item.get("pasif", false)):
			timer_turun = false
	_semak(timer_ada and timer_turun, "timer respawn (masa_semua) disiarkan positif <= 300")
	for s in sarang_a:
		if is_instance_valid(s):
			var lbl = (s as Node).get_node_or_null("PemasaRespawn")
			if not bool(s.get("pasif")) or lbl == null or not (lbl as Label).visible:
				timer_turun = false
	_semak(timer_turun, "klien A papar label pemasa respawn pada semua sarang pasif")
	await _pump(ws_b, simpan_b, 1500)
	_semak(_kira_mirror_lebah(mw) == 0, "klien A buang semua cermin lebah yang mati (%d)" % _kira_mirror_lebah(mw))

	if _tunggu_respawn:
		# 5) Tunggu 5 minit (masa_respawn_semua) sampai koloni lahir semula.
		var masa_mula := Time.get_ticks_msec()
		var semula := false
		while Time.get_ticks_msec() - masa_mula < 335000:
			_proses_ws(ws_b, simpan_b)
			if _lebah_sahaja(simpan_b).size() >= 26:
				var pasif_lagi := false
				for item in _senarai_sarang(simpan_b):
					if typeof(item) == TYPE_DICTIONARY and bool(item.get("pasif", false)):
						pasif_lagi = true
				if not pasif_lagi:
					semula = true
					break
			await _tunggu(1000)
		_semak(semula, "koloni/lebah lahir semula selepas 5 minit (%d lebah, %.0f s)" % [
			_lebah_sahaja(simpan_b).size(), (Time.get_ticks_msec() - masa_mula) / 1000.0])
		await _pump(ws_b, simpan_b, 600)
		var ratu_baru := 0
		for item in _lebah_sahaja(simpan_b):
			if str(item.get("jenis", "")).contains("LebahRatu"):
				ratu_baru += 1
		_semak(ratu_baru == 3, "ratu baharu muncul untuk 3 koloni (%d)" % ratu_baru)
		_semak(_kira_mirror_lebah(mw) >= 26, "klien A papar semula lebah baharu (%d)" % _kira_mirror_lebah(mw))

	ws_b.close()
	NetworkManager.putuskan()
	_selesai()


func _selesai() -> void:
	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
