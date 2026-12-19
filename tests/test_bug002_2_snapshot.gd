extends Node

## Ujian headless BUG 002-2: latest-wins snapshot connection.
## - Klien buang snapshot lama dan ambil yang terbaru dalam satu bingkai.
## - Server simpan satu pending terbaru bagi setiap klien/jenis.
## - Integrasi WS (--url=ws://127.0.0.1:8899): setiap snapshot ada seq
##   menaik, kadar dihadkan 10-20 Hz, dan klien sebenar terus berfungsi.

var lulus: bool = true
var _url := ""

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			_url = arg.trim_prefix("--url=")
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _uji_klien_latest_wins() -> void:
	NetworkManager._reset_penanda_sesi()
	var diterima: Array = []
	var cb := func(players: Dictionary) -> void:
		diterima.append(str(players.get("tag", "")))
	NetworkManager.world_update.connect(cb)
	NetworkManager._masuk_snapshot({"type": "world", "seq": 5, "players": {"tag": "seq5"}})
	NetworkManager._sedut_snapshot_klien()
	# Snapshot lebih lama (seq 4, 3) mesti dibuang.
	NetworkManager._masuk_snapshot({"type": "world", "seq": 4, "players": {"tag": "seq4"}})
	NetworkManager._masuk_snapshot({"type": "world", "seq": 3, "players": {"tag": "seq3"}})
	NetworkManager._sedut_snapshot_klien()
	# Banyak snapshot dalam satu bingkai: hanya yang terbaru (seq 7) dipakai.
	NetworkManager._masuk_snapshot({"type": "world", "seq": 6, "players": {"tag": "seq6"}})
	NetworkManager._masuk_snapshot({"type": "world", "seq": 7, "players": {"tag": "seq7"}})
	NetworkManager._sedut_snapshot_klien()
	_semak(diterima == ["seq5", "seq7"], "klien pakai snapshot terbaru sahaja (%s)" % str(diterima))
	_semak(NetworkManager.snapshot_dibuang == 2,
		"snapshot lebih lama dibuang (%d)" % NetworkManager.snapshot_dibuang)
	_semak(NetworkManager.snapshot_diterapkan == 2,
		"snapshot dipakai dikira (%d)" % NetworkManager.snapshot_diterapkan)
	# Jenis berbeza diurus berasingan dan semua snapshot dipakai dalam bingkai sama.
	var status := {"dunia": false, "power": false}
	var cb_dunia := func(_d: Dictionary) -> void:
		status["dunia"] = true
	var cb_power := func(_d: Dictionary) -> void:
		status["power"] = true
	NetworkManager.dunia_update.connect(cb_dunia)
	NetworkManager.power_update.connect(cb_power)
	NetworkManager._masuk_snapshot({"type": "dunia", "seq": 1, "meteorit": []})
	NetworkManager._masuk_snapshot({"type": "power", "seq": 1, "data": {"inverters": []}})
	NetworkManager._sedut_snapshot_klien()
	_semak(bool(status["dunia"]) and bool(status["power"]), "snapshot dunia dan power dipakai pada bingkai sama")
	_semak(not NetworkManager._masuk_snapshot({"type": "init"}), "mesej bukan snapshot tidak dihalang")
	NetworkManager.world_update.disconnect(cb)
	NetworkManager.dunia_update.disconnect(cb_dunia)
	NetworkManager.power_update.disconnect(cb_power)
	NetworkManager._reset_penanda_sesi()

func _uji_server_pending() -> void:
	var srv = load("res://server/server.gd").new()
	srv._klien = {1: {"siap": true, "jenis_sambungan": "ws", "ws": null}}
	srv._hantar_snapshot_semua({"type": "world", "players": {"a": 1}})
	var seq1 := int(srv._seq_snapshot)
	srv._hantar_snapshot_semua({"type": "world", "players": {"a": 2}})
	var seq2 := int(srv._seq_snapshot)
	_semak(seq2 > seq1 and seq1 > 0, "server beri seq menaik (%d -> %d)" % [seq1, seq2])
	var p: Dictionary = srv._snap_pending[1]
	_semak(p.size() == 1 and p.has("world"), "server simpan satu pending per jenis (%d)" % p.size())
	var isi = JSON.parse_string(str(p["world"]["teks"]))
	_semak(typeof(isi) == TYPE_DICTIONARY and int(isi.get("seq", 0)) == seq2
		and int((isi.get("players", {}) as Dictionary).get("a", 0)) == 2,
		"pending diganti dengan snapshot terbaru (seq %s)" % str(isi.get("seq", -1) if typeof(isi) == TYPE_DICTIONARY else -1))
	_semak(int(srv._snap_diganti) == 1, "snapshot lama diganti dikira (%d)" % int(srv._snap_diganti))
	# Klien kedua (tidak siap) tidak menerima pending.
	srv._klien[2] = {"siap": false, "jenis_sambungan": "ws", "ws": null}
	srv._hantar_snapshot_semua({"type": "world", "players": {}})
	_semak(not srv._snap_pending.has(2), "klien belum siap tiada snapshot pending")
	# Kadar: panggilan sedut dalam tempoh sama tidak menghantar dua kali.
	srv._sedut_snapshot()
	_semak((srv._snap_pending[1] as Dictionary).is_empty(), "sedut kosongkan pending selepas hantar")
	srv._hantar_snapshot_semua({"type": "world", "players": {"a": 3}})
	var dihantar_sebelum := int(srv._snap_dihantar)
	srv._sedut_snapshot()
	_semak(int(srv._snap_dihantar) == dihantar_sebelum,
		"kadar had: snapshot baharu tunggu giliran seterusnya")
	srv._klien[1]["jenis_sambungan"] = "enet"
	srv._enet = null
	srv._hantar_snapshot_semua({"type": "kapal", "kapal": []})
	_semak((srv._snap_pending[1] as Dictionary).has("kapal"), "snapshot kapal masuk pending")
	srv.free()

func _uji_integrasi_ws() -> void:
	var ws := WebSocketPeer.new()
	ws.connect_to_url(_url)
	var akhir := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < akhir and ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		ws.poll()
		await get_tree().process_frame
	_semak(ws.get_ready_state() == WebSocketPeer.STATE_OPEN, "klien mentah WS bersambung ke %s" % _url)
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	ws.send_text(JSON.stringify({"type": "join", "email": "bug0022.raw@shootingstar.test", "name": "Raw"}))
	var dapat_init := false
	var seq_terakhir: Dictionary = {}
	var seq_ok := true
	var ada_seq: Dictionary = {}
	var jenis_berkala := ["world", "dunia", "musuh", "kapal", "smelter", "power"]
	var kiraan_world := 0
	var ukur := false
	var akhir_ukur := 0
	akhir = Time.get_ticks_msec() + 2500
	while Time.get_ticks_msec() < akhir:
		ws.poll()
		while ws.get_available_packet_count() > 0:
			var d = JSON.parse_string(ws.get_packet().get_string_from_utf8())
			if typeof(d) != TYPE_DICTIONARY:
				continue
			var jenis := str(d.get("type", ""))
			if jenis == "init":
				dapat_init = true
				akhir_ukur = Time.get_ticks_msec() + 300
			elif NetworkManager.JENIS_SNAPSHOT.has(jenis):
				ada_seq[jenis] = true
				if not d.has("seq") or int(d.get("seq", -1)) <= 0:
					seq_ok = false
				else:
					var s := int(d["seq"])
					if seq_terakhir.has(jenis) and s <= int(seq_terakhir[jenis]):
						seq_ok = false
					seq_terakhir[jenis] = s
				if jenis == "world":
					if ukur:
						kiraan_world += 1
		if akhir_ukur > 0 and not ukur and Time.get_ticks_msec() >= akhir_ukur:
			ukur = true
			kiraan_world = 0
		if ukur and akhir_ukur > 0 and Time.get_ticks_msec() >= akhir_ukur + 1000:
			akhir_ukur = 0
			break
		await get_tree().process_frame
	ws.close()
	_semak(dapat_init, "klien mentah terima init")
	_semak(seq_ok, "semua snapshot ada seq menaik")
	var semua_ada := true
	for j in jenis_berkala:
		if not ada_seq.has(j):
			semua_ada = false
	_semak(semua_ada, "snapshot berkala ada seq (%s)" % str(ada_seq.keys()))
	_semak(kiraan_world >= 4 and kiraan_world <= 25,
		"kadar world snapshot dikawal 10-20 Hz (%d dalam 1 s)" % kiraan_world)

	# Klien NetworkManager sebenar: terima snapshot dan laluan latest-wins aktif.
	var status := {"init": false}
	var cb := func(_d: Dictionary) -> void:
		status["init"] = true
	if not NetworkManager.init_received.is_connected(cb):
		NetworkManager.init_received.connect(cb)
	NetworkManager.connect_server(_url, "bug0022.nm@shootingstar.test", "Nm")
	akhir = Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < akhir and not bool(status["init"]):
		await get_tree().process_frame
	_semak(bool(status["init"]), "NetworkManager terima init daripada server ujian")
	if bool(status["init"]):
		NetworkManager.aktif = true
		await _tunggu(700)
		_semak(NetworkManager.snapshot_diterapkan > 0,
			"NetworkManager pakai snapshot (%d)" % NetworkManager.snapshot_diterapkan)
		_semak(NetworkManager.snapshot_dibuang == 0,
			"tiada snapshot sah dibuang dalam urutan WS (%d)" % NetworkManager.snapshot_dibuang)
	NetworkManager.putuskan()
	if NetworkManager.init_received.is_connected(cb):
		NetworkManager.init_received.disconnect(cb)

func _jalan() -> void:
	_uji_klien_latest_wins()
	_uji_server_pending()
	if _url != "":
		await _uji_integrasi_ws()
	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
