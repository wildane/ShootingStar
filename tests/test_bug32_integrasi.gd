extends Node2D

## Ujian integrasi BUG 32: klien sebenar (level_3 + MultiplayerWorld) dan klien
## mentah kedua ke server ujian port 8899. Sahkan sync objek penting, culling
## jauh, dedupe state, teleport, reconnect, dan ukur pengurangan apply/objek.
## Jalankan dengan XDG_DATA_HOME=/tmp/bug32_client.

var URL := "ws://127.0.0.1:8899"
var lulus: bool = true
var _init: bool = false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			URL = arg.trim_prefix("--url=")
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame


func _pump(ws: WebSocketPeer, simpan: Dictionary, ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			ws.poll()
			while ws.get_available_packet_count() > 0:
				var d = JSON.parse_string(ws.get_packet().get_string_from_utf8())
				if typeof(d) == TYPE_DICTIONARY:
					var jenis := str(d.get("type", ""))
					if jenis == "kesan":
						var kj := str(d.get("kesan", ""))
						if not simpan.has("kesan"):
							simpan["kesan"] = {}
						(simpan["kesan"] as Dictionary)[kj] = d
					else:
						simpan[jenis] = d
		await get_tree().process_frame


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
	NetworkManager.connect_server(URL, email, "Bug32A")
	var akhir := Time.get_ticks_msec() + 7000
	while Time.get_ticks_msec() < akhir and not _init:
		await get_tree().process_frame
	if not _init:
		return false
	NetworkManager.aktif = true
	return NetworkManager.user_id != ""


func _cari_storage(pos: Vector2) -> Node:
	for s in get_tree().get_nodes_in_group("Storage"):
		if not is_instance_valid(s) or not (s is Node2D):
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) <= 8.0:
			return s
	return null


func _jalan() -> void:
	# 1) Klien sebenar + klien mentah kedua.
	var ok := await _sambung_klien("bug32.a@shootingstar.test")
	_semak(ok, "klien sebenar A bersambung dan terima init (id %s)" % NetworkManager.user_id)
	if not ok:
		_selesai()
		return
	seed(NetworkManager.seed_dunia)
	var level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(level)
	await _tunggu(1200)
	var mw = level.get_node_or_null("MultiplayerWorld")
	_semak(mw != null, "MultiplayerWorld wujud")
	var local: Node2D = null
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and p.get_meta("local", false):
			local = p
			break
	_semak(local != null, "pemain tempatan wujud")
	if mw == null or local == null:
		_selesai()
		return
	var pusat: Vector2 = local.global_position
	var ws_b := WebSocketPeer.new()
	var simpan_b := {}
	var id_b := await _join_mentah(ws_b, "bug32.b@shootingstar.test")
	_semak(id_b != "", "klien mentah B join awal (id %s)" % id_b)
	var pos_dekat: Vector2 = pusat + Vector2(70.0, 30.0)
	ws_b.send_text(JSON.stringify({"type": "pos", "x": pos_dekat.x, "y": pos_dekat.y,
		"state": "base", "rot_visual": 0.4}))
	await _pump(ws_b, simpan_b, 900)
	_semak(mw.get("_pemain_jauh").has(id_b), "join awal: pemain B di-spawn dalam klien A")
	var pemain_b = mw.get("_pemain_jauh").get(id_b)
	if pemain_b != null and is_instance_valid(pemain_b):
		_semak((pemain_b as Node2D).global_position.distance_to(pos_dekat) < 12.0,
			"join awal: posisi B dekat ikut server (%.1f)" % (pemain_b as Node2D).global_position.distance_to(pos_dekat))
		_semak(pemain_b.get_node_or_null("Camera2D") == null, "pemain jauh tiada kamera")
	# Snapshot awal: semua jenis objek penting sampai.
	var m_musuh = simpan_b.get("musuh", {})
	var senarai_musuh: Array = m_musuh.get("musuh", []) if typeof(m_musuh) == TYPE_DICTIONARY else []
	var semua_musuh := senarai_musuh.size() > 0
	for item in senarai_musuh:
		if typeof(item) != TYPE_DICTIONARY or not (mw.get("_musuh") as Dictionary).has(str(int(item.get("id", 0)))):
			semua_musuh = false
			break
	_semak(semua_musuh, "join awal: semua %d musuh server di-spawn dalam klien A" % senarai_musuh.size())
	var m_dunia = simpan_b.get("dunia", {})
	var senarai_met: Array = m_dunia.get("meteorit", []) if typeof(m_dunia) == TYPE_DICTIONARY else []
	var semua_met := senarai_met.size() > 0
	for item in senarai_met:
		if typeof(item) != TYPE_DICTIONARY or not (mw.get("_meteorit") as Dictionary).has(str(int(item.get("id", 0)))):
			semua_met = false
			break
	_semak(semua_met, "join awal: semua %d meteorit server di-spawn dalam klien A" % senarai_met.size())
	var m_kapal = simpan_b.get("kapal", {})
	var senarai_kapal: Array = m_kapal.get("kapal", []) if typeof(m_kapal) == TYPE_DICTIONARY else []
	var semua_kapal := senarai_kapal.size() > 0
	for item in senarai_kapal:
		if typeof(item) != TYPE_DICTIONARY:
			semua_kapal = false
			continue
		var kid := str(int(item.get("id", 0)))
		var k = (mw.get("_kapal_server") as Dictionary).get(kid)
		if k == null or not is_instance_valid(k) or not (mw.get("_kapal_item_terakhir") as Dictionary).has(kid):
			semua_kapal = false
	_semak(semua_kapal, "join awal: semua %d kapal server wujud dalam klien A" % senarai_kapal.size())
	# Mesin/storage: klien A minta state storage sebenar melalui server, kemudian
	# bandingkan kandungan nod storage dengan state yang diterima. Klien mentah B
	# juga minta state yang sama untuk pastikan format server.
	var stor_lokal: Node2D = null
	for s in get_tree().get_nodes_in_group("Storage"):
		if s is Node2D and bool(s.get_meta("server_spawned", false)):
			stor_lokal = s
			break
	_semak(stor_lokal != null, "join awal: nod storage server wujud dalam klien A")
	if stor_lokal != null:
		var pos_st: Vector2 = stor_lokal.global_position
		ws_b.send_text(JSON.stringify({"type": "storage_aksi", "x": pos_st.x, "y": pos_st.y}))
		NetworkManager.send({"type": "storage_aksi", "x": pos_st.x, "y": pos_st.y})
		await _pump(ws_b, simpan_b, 600)
		var kesan_b: Dictionary = simpan_b.get("kesan", {})
		var st_b = kesan_b.get("storage_state", null)
		_semak(typeof(st_b) == TYPE_DICTIONARY, "join awal: state mesin storage diterima")
		var kunci_st: String = "storage_state|" + str(mw.call("_kunci_pos", pos_st))
		var st_a = (mw.get("_kesan_state_terakhir") as Dictionary).get(kunci_st, null)
		_semak(typeof(st_a) == TYPE_DICTIONARY, "join awal: klien A terima storage_state sebenar")
		if typeof(st_a) == TYPE_DICTIONARY:
			var simpanan_lokal = stor_lokal.get("simpanan")
			var simpanan_srv: Array = st_a.get("simpanan", [])
			_semak(typeof(simpanan_lokal) == TYPE_ARRAY and (simpanan_lokal as Array).size() == simpanan_srv.size(),
				"join awal: kandungan storage sepadan server (%s/%s)" % [(simpanan_lokal as Array).size() if typeof(simpanan_lokal) == TYPE_ARRAY else -1, simpanan_srv.size()])
	# State berkala turret dan kuasa diterima serta di-dedupe oleh klien A.
	_semak(simpan_b.get("kesan", {}).has("turret_state"), "join awal: turret_state berkala diterima")
	_semak(mw.call("metrik_klien")["snapshot"] > 0, "snapshot dunia diterima melalui klien sebenar")

	# 2) Tukar state base <-> angkasa pemain jauh.
	ws_b.send_text(JSON.stringify({"type": "pos", "x": pos_dekat.x, "y": pos_dekat.y,
		"state": "angkasa", "rot_visual": -0.75}))
	await _pump(ws_b, simpan_b, 500)
	var sm_b = pemain_b.get_node_or_null("StateMachine") if pemain_b != null else null
	var semasa = sm_b.get("state_sekarang") if sm_b != null else null
	_semak(semasa != null and str(semasa.name) == "AngkasaState", "tukar state base->angkasa sampai")
	ws_b.send_text(JSON.stringify({"type": "pos", "x": pos_dekat.x, "y": pos_dekat.y,
		"state": "base", "rot_visual": 0.0}))
	await _pump(ws_b, simpan_b, 400)
	semasa = sm_b.get("state_sekarang") if sm_b != null else null
	_semak(semasa != null and str(semasa.name) == "BaseState", "tukar state angkasa->base sampai")

	# 3) Teleport gate + posisi baharu pemain jauh sampai.
	var pos_gate: Vector2 = pusat + Vector2(-50.0, 40.0)
	ws_b.send_text(JSON.stringify({"type": "kesan", "kesan": "gate",
		"x": pos_dekat.x, "y": pos_dekat.y, "nx": pos_gate.x, "ny": pos_gate.y}))
	ws_b.send_text(JSON.stringify({"type": "pos", "x": pos_gate.x, "y": pos_gate.y,
		"state": "base", "rot_visual": 0.4}))
	await _pump(ws_b, simpan_b, 500)
	_semak(pemain_b != null and (pemain_b as Node2D).global_position.distance_to(pos_gate) < 15.0,
		"teleport gate: pemain jauh sampai posisi baharu")

	# 4) Ukur culling/dedupe: pemain B jauh; snapshot statik berulang.
	var pos_jauh: Vector2 = pusat + Vector2(3500.0, 3500.0)
	ws_b.send_text(JSON.stringify({"type": "pos", "x": pos_jauh.x, "y": pos_jauh.y,
		"state": "base", "rot_visual": 0.4}))
	await _pump(ws_b, simpan_b, 800)
	mw.call("reset_metrik_klien")
	var akhir_ukur := Time.get_ticks_msec() + 1500
	var seterusnya := 0
	while Time.get_ticks_msec() < akhir_ukur:
		if Time.get_ticks_msec() >= seterusnya:
			seterusnya = Time.get_ticks_msec() + 50
			ws_b.send_text(JSON.stringify({"type": "pos", "x": pos_jauh.x, "y": pos_jauh.y,
				"state": "base", "rot_visual": 0.4}))
		await _pump(ws_b, simpan_b, 40)
	var metrik: Dictionary = mw.call("metrik_klien")
	print("METRIK ", JSON.stringify(metrik))
	var nisbah_apply := float(metrik["apply"]) / maxf(1.0, float(metrik["item"]))
	var nisbah_langkau := 1.0 - nisbah_apply
	var nisbah_frame := float(metrik["frame_langkau"]) / maxf(1.0, float(metrik["frame"]))
	_semak(int(metrik["snapshot"]) >= 20, "1.5 s snapshot berulang diterima (%d)" % int(metrik["snapshot"]))
	_semak(int(metrik["item"]) >= 200, "item snapshot diproses/%s dikira (%d)" % ["dilangkau", int(metrik["item"])])
	_semak(nisbah_langkau > 0.60, "kerja apply objek dikurangkan %.1f%% (langkau %d / item %d, apply %d)" % [nisbah_langkau * 100.0, int(metrik["langkau"]), int(metrik["item"]), int(metrik["apply"])])
	_semak(int(metrik["langkau_sama"]) > 0 and int(metrik["langkau_jauh"]) > 0,
		"skip nilai sama (%d) dan skip paparan jauh (%d)" % [int(metrik["langkau_sama"]), int(metrik["langkau_jauh"])])
	_semak(float(metrik["frame"]) > 0.0 and nisbah_frame > 0.60,
		"kerja paparan bingkai jauh dilangkau %.1f%% (%d/%d)" % [nisbah_frame * 100.0, int(metrik["frame_langkau"]), int(metrik["frame"])])
	_semak(bool((mw.get("_state_jauh") as Dictionary).get(id_b, "") == "base"), "state jauh terkini disimpan")

	# 5) Dekat semula: pemain jauh yang ditangguh sampai ke posisi terkini.
	var pos_dekat2: Vector2 = pusat + Vector2(90.0, -20.0)
	ws_b.send_text(JSON.stringify({"type": "pos", "x": pos_dekat2.x, "y": pos_dekat2.y,
		"state": "base", "rot_visual": 0.4}))
	await _pump(ws_b, simpan_b, 700)
	_semak(pemain_b != null and (pemain_b as Node2D).global_position.distance_to(pos_dekat2) < 15.0,
		"hampir semula: pemain jauh yang ditangguh sampai ke posisi terkini")

	# 6) Putus klien B: entiti B dibuang, tiada state tersangkut.
	ws_b.close()
	await _tunggu(500)
	_semak(not (mw.get("_pemain_jauh") as Dictionary).has(id_b), "putus: pemain B dibuang")
	_semak(not (mw.get("_kapal_jauh") as Dictionary).has(id_b), "putus: kapal cermin B tiada")

	# 7) Reconnect klien sebenar A: entiti dibersihkan dan sync semula.
	var sebelum: int = (mw.get("_musuh") as Dictionary).size()
	# Paksa putus (laluan isyarat terputus) untuk uji pembersihan cache.
	NetworkManager.call("_putus_paksa", "uji reconnect")
	await _tunggu(500)
	_semak((mw.get("_musuh") as Dictionary).is_empty() and (mw.get("_pemain_jauh") as Dictionary).is_empty(),
		"putus klien A: cache/entiti server dibersihkan (sebelum %d musuh)" % sebelum)
	var ok2 := await _sambung_klien("bug32.a@shootingstar.test")
	_semak(ok2, "klien A reconnect dan terima init")
	if ok2:
		await _tunggu(1200)
		_semak((mw.get("_musuh") as Dictionary).size() == sebelum,
			"reconnect: semua musuh kembali (%d/%d)" % [(mw.get("_musuh") as Dictionary).size(), sebelum])
		var ws_c := WebSocketPeer.new()
		var simpan_c := {}
		var id_c := await _join_mentah(ws_c, "bug32.c@shootingstar.test")
		ws_c.send_text(JSON.stringify({"type": "pos", "x": pusat.x + 60.0, "y": pusat.y + 60.0,
			"state": "base", "rot_visual": 0.2}))
		await _pump(ws_c, simpan_c, 700)
		_semak(id_c != "" and (mw.get("_pemain_jauh") as Dictionary).has(id_c),
			"reconnect: klien baharu C di-spawn selepas reconnect")
		ws_c.close()
	NetworkManager.putuskan()
	_selesai()


func _selesai() -> void:
	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
