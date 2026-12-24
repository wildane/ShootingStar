extends Node

## Ujian integrasi headless snapshot MP server (server sebenar + klien WS mentah):
## - Registry kumpulan masih menghantar semua 26 lebah + 3 sarang bila dekat.
## - Culling jarak: pemain jauh tidak menerima lebah/sarang biome.
## - Kadar musuh_laju diturunkan ke ~30 Hz (bukan 60 Hz).
## Server dijalankan pada port ujian 8895 dengan data dir berasingan.

const DATA_DIR := "/tmp/ss_opt_snapshot_test"
const PORT := 8895
const PORT_ENET := 8894
const URL := "ws://127.0.0.1:8895"

var lulus: bool = true
var _pid: int = -1

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _mula_server() -> void:
	var exe := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://")
	_pid = OS.create_process("env", PackedStringArray([
		"XDG_DATA_HOME=" + DATA_DIR, exe, "--headless", "--path", proj,
		"res://server/server.tscn", "--", "--port=%d" % PORT,
		"--enet-port=%d" % PORT_ENET, "--seed=12345",
	]), false)

func _henti_server() -> void:
	if _pid > 0:
		OS.kill(_pid)
		_pid = -1

func _pump(ws: WebSocketPeer, simpan: Dictionary, ms: int, kira_laju: bool = false) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			ws.poll()
			while ws.get_available_packet_count() > 0:
				var d = JSON.parse_string(ws.get_packet().get_string_from_utf8())
				if typeof(d) != TYPE_DICTIONARY:
					continue
				var jenis := str(d.get("type", ""))
				if jenis == "ping":
					ws.send_text(JSON.stringify({"type": "pong"}))
					continue
				if kira_laju and jenis == "musuh_laju":
					simpan["bil_laju"] = int(simpan.get("bil_laju", 0)) + 1
				if jenis == "musuh" or jenis == "musuh_laju" or jenis == "world":
					simpan[jenis] = d
		await get_tree().process_frame

func _join(ws: WebSocketPeer) -> String:
	ws.connect_to_url(URL)
	var akhir := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < akhir and ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		ws.poll()
		await get_tree().process_frame
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return ""
	ws.send_text(JSON.stringify({"type": "join", "email": "opt.snap@shootingstar.test", "name": "OptSnap"}))
	akhir = Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < akhir:
		ws.poll()
		while ws.get_available_packet_count() > 0:
			var d = JSON.parse_string(ws.get_packet().get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and str(d.get("type", "")) == "init":
				return str(d.get("id", ""))
		await get_tree().process_frame
	return ""

func _kirim_pos(ws: WebSocketPeer, pos: Vector2) -> void:
	ws.send_text(JSON.stringify({"type": "pos", "x": pos.x, "y": pos.y, "state": "base", "rot_visual": 0.0}))

func _bil_lebah(d: Dictionary) -> int:
	var bil := 0
	for item in (d.get("musuh", []) as Array):
		if typeof(item) == TYPE_DICTIONARY and str(item.get("jenis", "")).begins_with("lebah:"):
			bil += 1
	return bil

func _jalan() -> void:
	DirAccess.remove_absolute(DATA_DIR)
	_mula_server()
	var siap := false
	for cubaan in 40:
		await _tunggu(200)
		var tcp := StreamPeerTCP.new()
		if tcp.connect_to_host("127.0.0.1", PORT) == OK:
			for i in 20:
				await _tunggu(50)
				tcp.poll()
				if tcp.get_status() == StreamPeerTCP.STATUS_CONNECTED:
					siap = true
					break
				tcp.disconnect_from_host()
			if siap:
				break
		else:
			tcp.disconnect_from_host()
	await _tunggu(300)
	var ws := WebSocketPeer.new()
	var id := await _join(ws)
	_semak(id != "", "1: klien mentah join server ujian (id %s)" % id)
	if id == "":
		_henti_server()
		print("LULUS=", lulus)
		get_tree().quit(1)
		return

	# Dekat biome (980,-1240): semua lebah (musuh_laju) dan sarang (musuh) mesti disiarkan.
	_kirim_pos(ws, Vector2(980.0, -1240.0))
	var simpan := {}
	await _pump(ws, simpan, 1200)
	# NPC PesaTheBot tidak lagi dihidupkan lalai dalam server MP.
	var world_snap: Dictionary = simpan.get("world", {})
	var players = world_snap.get("players", {})
	var ada_npc := false
	if typeof(players) == TYPE_DICTIONARY:
		for k in players.keys():
			if typeof(players[k]) == TYPE_DICTIONARY and str(players[k].get("nama", "")) == "PesaTheBot":
				ada_npc = true
	_semak(not ada_npc, "1b: NPC PesaTheBot tidak dihidupkan lalai dalam MP")
	var snap: Dictionary = simpan.get("musuh", {})
	var snap_laju: Dictionary = simpan.get("musuh_laju", {})
	_semak(_bil_lebah(snap_laju) == 26, "2: snapshot laju dekat biome ada 26 lebah (%d)" % _bil_lebah(snap_laju))
	_semak(_bil_lebah(snap) == 0, "2b: snapshot penuh tidak mengulang lebah (%d)" % _bil_lebah(snap))
	_semak((snap.get("sarang", []) as Array).size() == 3,
		"3: snapshot dekat biome ada 3 sarang (%d)" % (snap.get("sarang", []) as Array).size())

	# Kadar musuh_laju ~30 Hz dalam tempoh 600 ms.
	simpan.erase("bil_laju")
	await _pump(ws, simpan, 600, true)
	var bil_laju := int(simpan.get("bil_laju", 0))
	_semak(bil_laju >= 8 and bil_laju <= 26,
		"4: musuh_laju dihantar ~30 Hz dalam 0.6 s (%d paket, bukan ~36 pada 60 Hz)" % bil_laju)

	# Jauh dari biome: culling jarak buang lebah dan sarang.
	_kirim_pos(ws, Vector2(5000.0, 5000.0))
	await _pump(ws, simpan, 700)
	simpan.erase("musuh")
	await _pump(ws, simpan, 500)
	snap = simpan.get("musuh", {})
	var snap_laju_jauh: Dictionary = simpan.get("musuh_laju", {})
	_semak(_bil_lebah(snap_laju_jauh) == 0, "5: culling jarak buang lebah biome untuk pemain jauh (%d)" % _bil_lebah(snap_laju_jauh))
	_semak(_bil_lebah(snap) == 0, "5b: snapshot penuh jauh tiada lebah (%d)" % _bil_lebah(snap))
	_semak((snap.get("sarang", []) as Array).is_empty(), "6: culling jarak buang sarang untuk pemain jauh")

	# Dekat semula: lebah kembali dalam snapshot laju.
	_kirim_pos(ws, Vector2(980.0, -1240.0))
	await _pump(ws, simpan, 800)
	snap_laju = simpan.get("musuh_laju", {})
	_semak(_bil_lebah(snap_laju) == 26, "7: lebah kembali bila pemain dekat semula (%d)" % _bil_lebah(snap_laju))
	ws.close()
	await _tunggu(200)
	_henti_server()
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
