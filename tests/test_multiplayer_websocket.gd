extends Node

## Ujian headless: butang Multiplayer dalam menu dan relay server WebSocket.
## Jalankan server dahulu: godot --headless --path . res://server/server.tscn

var URL := "ws://127.0.0.1:8765"

var _lulus := true
var _init_diterima := false

func _semak(syarat: bool, mesej: String) -> void:
	if not syarat:
		_lulus = false
		print("[GAGAL] ", mesej)
	else:
		print("[OK] ", mesej)

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			URL = arg.trim_prefix("--url=")
	await _uji_menu()
	await _uji_dua_klien()
	await _uji_network_manager()
	await _uji_dunia_level3()
	print("LULUS=%s" % _lulus)
	get_tree().quit(0 if _lulus else 1)

func _uji_menu() -> void:
	var menu = load("res://scene/main_menu/main_menu.tscn").instantiate()
	add_child(menu)
	await get_tree().process_frame
	var butang = menu.get_node_or_null("UIRoot/HalamanMenu/PanelLatar/Kotak/Multiplayer")
	_semak(butang != null, "butang Multiplayer ada dalam menu utama")
	var halaman = menu.get_node_or_null("UIRoot/HalamanMultiplayer")
	_semak(halaman != null and not halaman.visible, "halaman Multiplayer tersembunyi pada mulanya")
	_semak(menu.get_node_or_null("UIRoot/HalamanMuat") != null, "halaman save single player masih ada")
	if butang != null:
		butang.emit_signal("pressed")
		await get_tree().process_frame
		_semak(halaman.visible and not menu.halaman_menu.visible, "tekan Multiplayer buka halaman berasingan")
		var label_protokol = menu.get_node_or_null("UIRoot/HalamanMultiplayer/Panel/Isi/LabelProtokol")
		var input_alamat = menu.get_node_or_null("UIRoot/HalamanMultiplayer/Panel/Isi/InputAlamat")
		_semak(label_protokol != null and label_protokol.text == NetworkManager.label_os_protokol(),
			"label OS/protokol ikut OS automatik (%s)" % (label_protokol.text if label_protokol != null else "tiada"))
		_semak(input_alamat == null, "tiada medan alamat ENet/WSS pada skrin pemain")
		menu.get_node("UIRoot/HalamanMultiplayer/Panel/Isi/Kembali").emit_signal("pressed")
		await get_tree().process_frame
		_semak(menu.halaman_menu.visible and not halaman.visible, "tekan Back balik ke menu utama")
	menu.queue_free()
	await get_tree().process_frame

func _klien_baru() -> WebSocketPeer:
	var ws := WebSocketPeer.new()
	ws.connect_to_url(URL)
	return ws

func _hantar_join(ws: WebSocketPeer, email: String) -> void:
	ws.send_text(JSON.stringify({"type": "join", "email": email, "name": email.split("@")[0]}))

func _uji_dua_klien() -> void:
	var a := _klien_baru()
	var b := _klien_baru()
	var akhir := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < akhir:
		a.poll()
		b.poll()
		if a.get_ready_state() == WebSocketPeer.STATE_OPEN and b.get_ready_state() == WebSocketPeer.STATE_OPEN:
			break
		await get_tree().process_frame
	_semak(a.get_ready_state() == WebSocketPeer.STATE_OPEN and b.get_ready_state() == WebSocketPeer.STATE_OPEN, "dua klien bersambung ke server")
	if a.get_ready_state() != WebSocketPeer.STATE_OPEN or b.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	_hantar_join(a, "klien.a@shootingstar.test")
	_hantar_join(b, "klien.b@shootingstar.test")
	var id_a := ""
	var id_b := ""
	akhir = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < akhir and (id_a == "" or id_b == ""):
		a.poll()
		b.poll()
		while a.get_available_packet_count() > 0:
			var d = JSON.parse_string(a.get_packet().get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and str(d.get("type", "")) == "init":
				id_a = str(d.get("id", ""))
		while b.get_available_packet_count() > 0:
			var d = JSON.parse_string(b.get_packet().get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and str(d.get("type", "")) == "init":
				id_b = str(d.get("id", ""))
		await get_tree().process_frame
	_semak(id_a != "" and id_b != "" and id_a != id_b, "server hantar init id berbeza (%s, %s)" % [id_a, id_b])
	# Klien baru belum hantar posisi: server tidak siarkan dia di (0,0).
	b.poll()
	var ada_sifar := false
	while b.get_available_packet_count() > 0:
		var d = JSON.parse_string(b.get_packet().get_string_from_utf8())
		if typeof(d) == TYPE_DICTIONARY and str(d.get("type", "")) == "world":
			var pl: Dictionary = d.get("players", {})
			if pl.has(id_a) or pl.has(id_b):
				ada_sifar = true
	_semak(not ada_sifar, "server tidak siarkan pemain baru di (0,0) sebelum posisi dihantar")
	a.send_text(JSON.stringify({"type": "pos", "x": 111.0, "y": 222.0}))
	b.send_text(JSON.stringify({"type": "pos", "x": 333.0, "y": 444.0}))
	var jumpa := false
	akhir = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < akhir and not jumpa:
		a.poll()
		b.poll()
		while b.get_available_packet_count() > 0:
			var d = JSON.parse_string(b.get_packet().get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and str(d.get("type", "")) == "world":
				var players: Dictionary = d.get("players", {})
				if players.has(id_a) and players.has(id_b):
					var pa: Dictionary = players[id_a]
					var pb: Dictionary = players[id_b]
					if is_equal_approx(float(pa.get("x", 0.0)), 111.0) and is_equal_approx(float(pb.get("y", 0.0)), 444.0):
						jumpa = true
		await get_tree().process_frame
	_semak(jumpa, "server siarkan posisi kedua-dua klien")
	a.close()
	b.close()

func _on_init_diterima(_d) -> void:
	_init_diterima = true

func _uji_network_manager() -> void:
	await _tunggu(100)
	_init_diterima = false
	NetworkManager.init_received.connect(_on_init_diterima, CONNECT_ONE_SHOT)
	var ralat := NetworkManager.connect_server(URL, "pemain@shootingstar.test", "Pemain")
	_semak(ralat == OK, "NetworkManager.connect_server mula sambungan")
	var akhir := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < akhir and not _init_diterima:
		await get_tree().process_frame
	_semak(_init_diterima and NetworkManager.user_id != "", "NetworkManager terima init dan simpan user_id")
	NetworkManager.putuskan()
	await _tunggu(100)

func _uji_dunia_level3() -> void:
	await _tunggu(100)
	_init_diterima = false
	NetworkManager.init_received.connect(_on_init_diterima, CONNECT_ONE_SHOT)
	NetworkManager.connect_server(URL, "dunia@shootingstar.test", "Dunia")
	var akhir := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < akhir and not _init_diterima:
		await get_tree().process_frame
	_semak(_init_diterima, "klien dunia multiplayer bersambung")
	if not _init_diterima:
		return
	_semak(NetworkManager.seed_dunia != 0, "klien terima benih dunia daripada server (%d)" % NetworkManager.seed_dunia)
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	var level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(level)
	await _tunggu(500)
	_semak(level.has_node("MultiplayerWorld"), "MultiplayerWorld dibina dalam level_3")
	var local = null
	for p in get_tree().get_nodes_in_group("Player"):
		if p.get_meta("local", false):
			local = p
	_semak(local != null, "pemain tempatan wujud dalam multiplayer")
	var lain := WebSocketPeer.new()
	lain.connect_to_url(URL)
	akhir = Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < akhir and lain.get_ready_state() != WebSocketPeer.STATE_OPEN:
		lain.poll()
		await get_tree().process_frame
	_semak(lain.get_ready_state() == WebSocketPeer.STATE_OPEN, "klien kedua bersambung")
	_hantar_join(lain, "klien.lain@shootingstar.test")
	# Dapatkan id klien kedua daripada mesej init.
	var id_lain := ""
	akhir = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < akhir and id_lain == "":
		lain.poll()
		while lain.get_available_packet_count() > 0:
			var d = JSON.parse_string(lain.get_packet().get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and str(d.get("type", "")) == "init":
				id_lain = str(d.get("id", ""))
		await get_tree().process_frame
	_semak(id_lain != "", "klien kedua dapat id (%s)" % id_lain)
	lain.send_text(JSON.stringify({"type": "pos", "x": 300.0, "y": 320.0}))
	var jauh: Node2D = null
	akhir = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < akhir and jauh == null:
		lain.poll()
		await get_tree().process_frame
		for anak in level.get_node("Y_Sort_Container").get_children():
			if str(anak.name) == "PemainJauh_%s" % id_lain:
				jauh = anak
	if jauh != null:
		await _tunggu(400)
	_semak(jauh != null, "pemain jauh di-spawn dalam level_3")
	if jauh != null:
		var jarak := jauh.global_position.distance_to(Vector2(300.0, 320.0))
		_semak(jarak < 5.0, "posisi pemain jauh ikut server (jarak %.1f)" % jarak)
		_semak(jauh.get_node_or_null("Camera2D") == null, "pemain jauh tiada kamera")
		_semak(not jauh.is_in_group("Player"), "pemain jauh bukan dalam kumpulan Player")
	# Uji orientasi pemain jauh jangan kaku satu arah. Tunggu sehingga server
	# siarkan rot_visual yang dihantar (mesej world berkala).
	var rot_ok := false
	akhir = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < akhir and not rot_ok:
		lain.send_text(JSON.stringify({"type": "pos", "x": 300.0, "y": 320.0, "rot_visual": 1.25}))
		lain.poll()
		while lain.get_available_packet_count() > 0:
			var d = JSON.parse_string(lain.get_packet().get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and str(d.get("type", "")) == "world":
				var pl: Dictionary = d.get("players", {})
				if pl.has(id_lain) and absf(float((pl[id_lain] as Dictionary).get("rot_visual", 0.0)) - 1.25) < 0.01:
					rot_ok = true
		await _tunggu(60)
	_semak(rot_ok, "server siarkan rot_visual pemain")
	await _tunggu(300)
	var sprite_base_jauh = jauh.get_node_or_null("SpriteBase") if jauh != null else null
	_semak(sprite_base_jauh != null and absf(sprite_base_jauh.rotation - 1.25) < 0.05, "orientasi SpriteBase pemain jauh ikut pemain asal (%.2f)" % (sprite_base_jauh.rotation if sprite_base_jauh != null else -99.0))
	# Uji state Angkasa pemain jauh.
	for _i in 3:
		lain.send_text(JSON.stringify({"type": "pos", "x": 360.0, "y": 280.0, "state": "angkasa", "rot_visual": -0.75}))
		await _tunggu(120)
	var sm_jauh = jauh.get_node_or_null("StateMachine") if jauh != null else null
	var sprite_angkasa = jauh.get_node_or_null("SpriteAngkasa") if jauh != null else null
	var sprite_base = jauh.get_node_or_null("SpriteBase") if jauh != null else null
	var state_ok := false
	akhir = Time.get_ticks_msec() + 2500
	while Time.get_ticks_msec() < akhir and not state_ok:
		lain.poll()
		await get_tree().process_frame
		if sm_jauh != null and sprite_angkasa != null and sprite_base != null:
			var semasa = sm_jauh.get("state_sekarang")
			if semasa != null and str(semasa.name) == "AngkasaState" and sprite_angkasa.visible and not sprite_base.visible:
				state_ok = true
	_semak(state_ok, "state pemain jauh bertukar ke AngkasaState (sprite angkasa)")
	_semak(sprite_angkasa != null and absf(sprite_angkasa.rotation - (-0.75)) < 0.05, "orientasi SpriteAngkasa pemain jauh ikut pemain asal")
	# Uji kesan gate: dua hujung animasi dan pemain jauh melompat ke posisi baharu.
	await _tunggu(150)
	var mesej_gate := JSON.stringify({"type": "kesan", "kesan": "gate", "x": 360.0, "y": 280.0, "nx": 144.0, "ny": 128.0})
	var kesan_ok := false
	akhir = Time.get_ticks_msec() + 3000
	var bingkai_gate := 0
	while Time.get_ticks_msec() < akhir and not kesan_ok:
		lain.send_text(mesej_gate)
		await get_tree().process_frame
		bingkai_gate += 1
		if bingkai_gate > 3:
			break
		var ada_lama := false
		var ada_baru := false
		for anak in level.get_node("Y_Sort_Container").get_children():
			var skrip := anak.get_script() as Script
			if skrip != null and str(skrip.resource_path).ends_with("KesanTeleport.gd"):
				var pos_kesan: Vector2 = (anak as Node2D).global_position
				if pos_kesan.distance_to(Vector2(360.0, 280.0)) < 2.0:
					ada_lama = true
				if pos_kesan.distance_to(Vector2(144.0, 128.0)) < 2.0:
					ada_baru = true
		if ada_lama and ada_baru and jauh != null and jauh.global_position.distance_to(Vector2(144.0, 128.0)) < 2.0:
			kesan_ok = true
	_semak(kesan_ok, "kesan teleport gate dipaparkan di kedua-dua hujung dan pemain jauh berpindah")
	# Uji state pemain tempatan dihantar ke server.
	if local != null:
		var sm_lokal = local.get_node_or_null("StateMachine")
		if sm_lokal != null:
			var state_angkasa_lokal = sm_lokal.get_node_or_null("AngkasaState")
			if state_angkasa_lokal != null:
				sm_lokal.call("tukar_state", state_angkasa_lokal)
	var state_server_ok := false
	akhir = Time.get_ticks_msec() + 2000
	while Time.get_ticks_msec() < akhir and not state_server_ok:
		lain.poll()
		while lain.get_available_packet_count() > 0:
			var d = JSON.parse_string(lain.get_packet().get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and str(d.get("type", "")) == "world":
				var players: Dictionary = d.get("players", {})
				if players.has(NetworkManager.user_id):
					var me: Dictionary = players[NetworkManager.user_id]
					if str(me.get("state", "")) == "angkasa":
						state_server_ok = true
		await get_tree().process_frame
	_semak(state_server_ok, "state Angkasa pemain tempatan dihantar ke server")
	if local != null:
		var sm_lokal2 = local.get_node_or_null("StateMachine")
		if sm_lokal2 != null:
			var state_base_lokal = sm_lokal2.get_node_or_null("BaseState")
			if state_base_lokal != null:
				sm_lokal2.call("tukar_state", state_base_lokal)
	# Uji sync musuh: server siarkan musuh, klien spawn cermin, HP ikut server,
	# dan musuh hilang di klien selepas server mematikannya.
	var senarai_musuh: Array = []
	akhir = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < akhir and senarai_musuh.is_empty():
		lain.poll()
		while lain.get_available_packet_count() > 0:
			var d = JSON.parse_string(lain.get_packet().get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and str(d.get("type", "")) == "musuh":
				var m = d.get("musuh", [])
				if typeof(m) == TYPE_ARRAY and m.size() > 0:
					senarai_musuh = m
		await get_tree().process_frame
	_semak(senarai_musuh.size() > 0, "server siarkan musuh (%d)" % senarai_musuh.size())
	await _tunggu(500)
	var bekas_musuh = level.get_node_or_null("MusuhServer")
	var jumlah_musuh: int = bekas_musuh.get_child_count() if bekas_musuh != null else 0
	_semak(jumlah_musuh == senarai_musuh.size(), "klien spawn musuh sama bilangan (%d/%d)" % [jumlah_musuh, senarai_musuh.size()])
	var musuh_ikut := true
	for item in senarai_musuh:
		var id_m := str(int(item.get("id", 0)))
		var nod_m = bekas_musuh.get_node_or_null("MusuhServer_%s" % id_m) if bekas_musuh != null else null
		if nod_m == null:
			musuh_ikut = false
			continue
		var pos_m := Vector2(float(item.get("x", 0.0)), float(item.get("y", 0.0)))
		if (nod_m as Node2D).global_position.distance_to(pos_m) > 120.0:
			musuh_ikut = false
		if nod_m.is_in_group("enemy") or nod_m.is_in_group("Lebah"):
			musuh_ikut = false
	_semak(musuh_ikut, "musuh klien ikut posisi server dan tiada AI tempatan")
	# HP dan kematian ikut server.
	var calon_m: Dictionary = {}
	var jarak_maks := -1.0
	for item in senarai_musuh:
		var p_m := Vector2(float(item.get("x", 0.0)), float(item.get("y", 0.0)))
		var j_m: float = p_m.distance_to(Vector2(144.0, 200.0))
		if j_m > jarak_maks:
			jarak_maks = j_m
			calon_m = item
	var id_uji_m := str(int(calon_m.get("id", 0)))
	var hp_awal_m := int(calon_m.get("hp", 0))
	var nod_uji_m = bekas_musuh.get_node_or_null("MusuhServer_%s" % id_uji_m) if bekas_musuh != null else null
	_semak(nod_uji_m != null and hp_awal_m > 0, "musuh ujian ada (id %s, hp %d)" % [id_uji_m, hp_awal_m])
	if nod_uji_m != null and hp_awal_m > 0:
		for _i in hp_awal_m:
			lain.send_text(JSON.stringify({"type": "musuh", "id": int(id_uji_m)}))
			await _tunggu(40)
		await _tunggu(500)
		var masih_m := true
		akhir = Time.get_ticks_msec() + 2500
		while Time.get_ticks_msec() < akhir and masih_m:
			lain.poll()
			while lain.get_available_packet_count() > 0:
				var d = JSON.parse_string(lain.get_packet().get_string_from_utf8())
				if typeof(d) == TYPE_DICTIONARY and str(d.get("type", "")) == "musuh":
					masih_m = false
					for item in d.get("musuh", []):
						if str(int(item.get("id", 0))) == id_uji_m:
							masih_m = true
			await get_tree().process_frame
		_semak(not masih_m, "server buang musuh selepas HP habis")
		await _tunggu(400)
		var masih_di_klien := bekas_musuh != null and bekas_musuh.get_node_or_null("MusuhServer_%s" % id_uji_m) != null
		_semak(not masih_di_klien, "klien buang musuh yang mati di server")
	# Uji sync animasi mine: klien lain nampak kapal lombong pemain jauh hidup,
	# kemudian hilang bila pemain berhenti melombong.
	var mw = level.get_node_or_null("MultiplayerWorld")
	var id_lombong := id_lain
	var kapal_ada := func() -> bool:
		var k = mw.get("_kapal_jauh").get(id_lombong) if mw != null else null
		return k != null and is_instance_valid(k)
	lain.send_text(JSON.stringify({"type": "pos", "x": 300.0, "y": 320.0,
		"lombong": {"hidup": true, "menyentuh": true, "warna": "5ed4ff", "warna_alur": "9ef0ff"}}))
	var mine_ok := false
	akhir = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < akhir and not mine_ok:
		lain.poll()
		await get_tree().process_frame
		if kapal_ada.call():
			var k = mw.get("_kapal_jauh")[id_lombong]
			var gerudi = k.get_node_or_null("Badan/Gerudi")
			if gerudi != null and bool(gerudi.get("hidup")) and bool(gerudi.get("menyentuh")):
				mine_ok = true
	_semak(mine_ok, "klien nampak animasi mine pemain jauh (gerudi hidup + menyentuh)")
	if kapal_ada.call():
		var k2 = mw.get("_kapal_jauh")[id_lombong]
		_semak(k2.global_position.distance_to(Vector2(300.0, 320.0)) < 120.0, "kapal lombong pemain jauh ikut posisi pemain")
		_semak(not k2.is_in_group("Spaceship"), "kapal pemain jauh tidak masuk kumpulan Spaceship tempatan")
	lain.send_text(JSON.stringify({"type": "pos", "x": 300.0, "y": 320.0,
		"lombong": {"hidup": false, "menyentuh": false, "warna": "", "warna_alur": ""}}))
	var berhenti_ok := false
	akhir = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < akhir and not berhenti_ok:
		lain.poll()
		await get_tree().process_frame
		if not kapal_ada.call():
			berhenti_ok = true
	_semak(berhenti_ok, "animasi mine berhenti bila pemain jauh berhenti melombong")
	# Pemain putus semasa mine: tiada kesan tersangkut.
	lain.send_text(JSON.stringify({"type": "pos", "x": 300.0, "y": 320.0,
		"lombong": {"hidup": true, "menyentuh": true, "warna": "5ed4ff", "warna_alur": "9ef0ff"}}))
	akhir = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < akhir and not kapal_ada.call():
		lain.poll()
		await get_tree().process_frame
	_semak(kapal_ada.call(), "kapal lombong muncul semula sebelum putus")
	lain.close()
	var putus_ok := false
	akhir = Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < akhir and not putus_ok:
		await get_tree().process_frame
		if not kapal_ada.call() and not mw.get("_pemain_jauh").has(id_lombong):
			putus_ok = true
	_semak(putus_ok, "tiada kesan mine tersangkut selepas pemain putus")
	# Benih biome sama dengan server.
	var biome = level.get_node_or_null("BiomeLebah")
	_semak(biome != null and int(biome.rng.seed) == NetworkManager.seed_dunia, "biome guna benih dunia yang sama dengan server")
	# Spawner meteorit tempatan tidak spawn dalam multiplayer.
	var ada_tempatan := false
	for sp in level.get_node("MeteoriteSpawnerContainer").get_children():
		var c = sp.get_node_or_null("Container")
		if c != null and c.get_child_count() > 0:
			ada_tempatan = true
	_semak(not ada_tempatan, "spawner meteorit tempatan diam dalam multiplayer")
	# Ambil snapshot meteorit daripada server melalui klien kedua. Klien kedua
	# sudah ditutup, jadi sambung klien baharu untuk ujian meteorit.
	var met := WebSocketPeer.new()
	met.connect_to_url(URL)
	akhir = Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < akhir and met.get_ready_state() != WebSocketPeer.STATE_OPEN:
		met.poll()
		await get_tree().process_frame
	_hantar_join(met, "klien.met@shootingstar.test")
	var senarai_server: Array = []
	akhir = Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < akhir and senarai_server.is_empty():
		met.poll()
		while met.get_available_packet_count() > 0:
			var d = JSON.parse_string(met.get_packet().get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and str(d.get("type", "")) == "dunia":
				var m = d.get("meteorit", [])
				if typeof(m) == TYPE_ARRAY and m.size() > 0:
					senarai_server = m
		await get_tree().process_frame
	_semak(senarai_server.size() > 0, "server siarkan meteorit (%d)" % senarai_server.size())
	await _tunggu(600)
	var bekas_met = level.get_node_or_null("MeteoritServer")
	var jumlah_met: int = bekas_met.get_child_count() if bekas_met != null else 0
	# Meteorit boleh respawn di server antara snapshot dan semakan, jadi bandingkan
	# dengan snapshot terbaharu daripada server.
	var senarai_terbaru: Array = senarai_server
	akhir = Time.get_ticks_msec() + 1500
	while Time.get_ticks_msec() < akhir:
		met.poll()
		while met.get_available_packet_count() > 0:
			var d = JSON.parse_string(met.get_packet().get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and str(d.get("type", "")) == "dunia":
				var m = d.get("meteorit", [])
				if typeof(m) == TYPE_ARRAY:
					senarai_terbaru = m
		await get_tree().process_frame
	await _tunggu(300)
	jumlah_met = bekas_met.get_child_count() if bekas_met != null else 0
	_semak(jumlah_met == senarai_terbaru.size(), "klien spawn meteorit sama bilangan (%d/%d)" % [jumlah_met, senarai_terbaru.size()])
	var semua_ikut := true
	for item in senarai_terbaru:
		var id := str(int(item.get("id", 0)))
		var nod = bekas_met.get_node_or_null("MeteoritServer_%s" % id) if bekas_met != null else null
		if nod == null:
			_semak(false, "meteorit %s tiada dalam klien" % id)
			semua_ikut = false
			continue
		var pos_srv := Vector2(float(item.get("x", 0.0)), float(item.get("y", 0.0)))
		var pos_klien: Vector2 = (nod as Node2D).global_position
		var jarak_met := pos_klien.distance_to(pos_srv)
		if jarak_met > 40.0:
			print("[DEBUG] meteorit %s jarak %.1f srv=%s klien=%s" % [id, jarak_met, pos_srv, pos_klien])
			semua_ikut = false
	_semak(semua_ikut, "semua meteorit klien ikut posisi server")
	# Uji perlombongan disahkan server: HP turun, pecah dan hilang di klien.
	var id_uji := str(int(senarai_server[0].get("id", 0))) if senarai_server.size() > 0 else "0"
	var hp_awal := -1
	for item in senarai_server:
		if str(int(item.get("id", 0))) == id_uji:
			hp_awal = int(item.get("hp", 10))
	var nod_uji = bekas_met.get_node_or_null("MeteoritServer_%s" % id_uji) if bekas_met != null else null
	_semak(nod_uji != null and hp_awal > 0, "meteorit ujian ada (id %s, hp %d)" % [id_uji, hp_awal])
	if nod_uji != null and hp_awal > 0:
		(nod_uji as Node).call("take_damage")
		await _tunggu(350)
		var hp_server := -1
		akhir = Time.get_ticks_msec() + 2000
		while Time.get_ticks_msec() < akhir and hp_server < 0:
			met.poll()
			while met.get_available_packet_count() > 0:
				var d = JSON.parse_string(met.get_packet().get_string_from_utf8())
				if typeof(d) == TYPE_DICTIONARY and str(d.get("type", "")) == "dunia":
					for item in d.get("meteorit", []):
						if str(int(item.get("id", 0))) == id_uji:
							hp_server = int(item.get("hp", -1))
			await get_tree().process_frame
		_semak(hp_server == hp_awal - 2, "server turunkan HP meteorit (%d -> %d)" % [hp_awal, hp_server])
		for i in 10:
			if not is_instance_valid(nod_uji):
				break
			(nod_uji as Node).call("take_damage")
			await _tunggu(60)
		await _tunggu(400)
		var masih_ada := true
		akhir = Time.get_ticks_msec() + 2000
		while Time.get_ticks_msec() < akhir and masih_ada:
			met.poll()
			while met.get_available_packet_count() > 0:
				var d = JSON.parse_string(met.get_packet().get_string_from_utf8())
				if typeof(d) == TYPE_DICTIONARY and str(d.get("type", "")) == "dunia":
					masih_ada = false
					for item in d.get("meteorit", []):
						if str(int(item.get("id", 0))) == id_uji:
							masih_ada = true
			await get_tree().process_frame
		_semak(not masih_ada, "server buang meteorit selepas HP habis")
		await _tunggu(350)
		var masih_di_klien := bekas_met != null and bekas_met.get_node_or_null("MeteoritServer_%s" % id_uji) != null
		_semak(not masih_di_klien, "klien buang meteorit yang dimusnahkan server")
	# Uji kesan mine meteorit berjalan kaki: klien lain hantar medan meteorit
	# dalam "lombong" -> meteorit cermin bercahaya api (SparkVFX) dan bergegar,
	# kemudian berhenti bila pemain berhenti.
	# Guna snapshot terbaharu (senarai_terbaru) dan nod yang benar-benar wujud
	# dalam klien; meteorit boleh respawn/pecah antara ujian.
	var met_mine_id := ""
	for item_met in senarai_terbaru:
		var id_calon := str(int(item_met.get("id", 0)))
		if int(item_met.get("hp", 0)) > 0 and bekas_met != null and bekas_met.get_node_or_null("MeteoritServer_%s" % id_calon) != null:
			met_mine_id = id_calon
			break
	if met_mine_id != "":
		var nod_mm = bekas_met.get_node_or_null("MeteoritServer_%s" % met_mine_id)
		_semak(nod_mm != null, "meteorit ujian mine ada (id %s)" % met_mine_id)
		if nod_mm != null:
			# Hantar melalui klien tempatan (NetworkManager diproses setiap
			# bingkai); klien lain nampak pemain tempatan sedang melombong.
			# Pilih meteorit hidup terkini daripada kamus klien (boleh berubah
			# bila meteorit respawn di server).
			var api_ok := false
			var gegar_ok := false
			akhir = Time.get_ticks_msec() + 6000
			while Time.get_ticks_msec() < akhir and not (api_ok and gegar_ok):
				var met_id_kini := ""
				for id_m in mw.get("_meteorit").keys():
					var nod_m2 = mw.get("_meteorit")[id_m]
					if nod_m2 != null and is_instance_valid(nod_m2) and int(nod_m2.get("hp")) > 0:
						met_id_kini = str(id_m)
						nod_mm = nod_m2
						break
				if met_id_kini == "":
					await get_tree().process_frame
					continue
				NetworkManager.send({"type": "pos", "x": 300.0, "y": 320.0, "state": "angkasa",
					"lombong": {"hidup": true, "menyentuh": true, "warna": "", "warna_alur": "", "meteorit": int(met_id_kini), "x": 300.0, "y": 320.0}})
				await get_tree().process_frame
				# Semak juga laluan world_update klien terus (tanpa menunggu
				# server): memastikan pengendalian kesan berfungsi.
				if not api_ok:
					# Ujian ini guna klien tempatan sendiri sebagai "pemain
					# jauh" (id tempatan diabaikan oleh world_update), jadi
					# panggil pengendali kesan dengan id lain.
					mw.call("_on_world_update", {"9999": {"x": 300.0, "y": 320.0, "state": "angkasa",
						"lombong": {"hidup": true, "menyentuh": true, "warna": "", "warna_alur": "", "meteorit": int(met_id_kini), "x": 300.0, "y": 320.0}}})
				if nod_mm == null or not is_instance_valid(nod_mm):
					continue
				var sp = nod_mm.get_node_or_null("SparkVFX")
				if sp != null and bool(sp.emitting) and sp.visible:
					api_ok = true
				var spr = nod_mm.get_node_or_null("Sprite2D")
				if spr != null and spr.position.length() > 0.05:
					gegar_ok = true
			_semak(api_ok, "meteorit cermin mainkan partikel api (SparkVFX emitting) semasa pemain jauh melombong")
			_semak(gegar_ok, "meteorit cermin bergegar semasa pemain jauh melombong")
			# Kapal cermin tidak muncul untuk pemain berjalan kaki.
			await _tunggu(200)
			_semak(not kapal_ada.call(), "pemain berjalan kaki mine tidak menampakkan kapal cermin")
			NetworkManager.send({"type": "pos", "x": 300.0, "y": 320.0, "state": "angkasa",
				"lombong": {"hidup": false, "menyentuh": false, "warna": "", "warna_alur": "", "meteorit": 0, "x": 300.0, "y": 320.0}})
			var api_berhenti := false
			akhir = Time.get_ticks_msec() + 3000
			while Time.get_ticks_msec() < akhir and not api_berhenti:
				NetworkManager.send({"type": "pos", "x": 300.0, "y": 320.0, "state": "angkasa",
					"lombong": {"hidup": false, "menyentuh": false, "warna": "", "warna_alur": "", "meteorit": 0, "x": 300.0, "y": 320.0}})
				await get_tree().process_frame
				var nod_semasa = mw.get("_meteorit").get(met_mine_id)
				if nod_semasa == null or not is_instance_valid(nod_semasa):
					api_berhenti = true
				else:
					var sp2 = nod_semasa.get_node_or_null("SparkVFX")
					if sp2 == null or not bool(sp2.emitting):
						api_berhenti = true
			_semak(api_berhenti, "kesan api meteorit berhenti bila pemain jauh berhenti melombong")
	lain.close()
	met.close()
	level.queue_free()
	await _tunggu(100)
	NetworkManager.putuskan()
	await _tunggu(100)
