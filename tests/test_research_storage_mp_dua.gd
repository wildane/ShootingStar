extends Node

## Ujian dua klien ringkas Research Storage MP (server sebenar + dua WS mentah):
## - Research Table pada grid PowerGrid; satu klien mula guna bahan inventorinya.
## - Kedua-dua klien nampak state sama (kunci grid, aktif, bahan, progres).
## - State kekal dalam fail save dan snapshot selepas reconnect.

const DATA_DIR := "/tmp/ss_research_mp2_test"
const PORT := 8893
const PORT_ENET := 8892
const URL := "ws://127.0.0.1:8893"
const POS_MEJA := Vector2(184.0, 8.0)
const EMAIL_A := "research.a@shootingstar.test"
const EMAIL_B := "research.b@shootingstar.test"
const EMAIL_C := "research.c@shootingstar.test"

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

func _dir_data() -> String:
	return DATA_DIR + "/godot/app_userdata/ShootingStar"

func _tulis_json(nama: String, data) -> void:
	DirAccess.make_dir_recursive_absolute(_dir_data())
	var f := FileAccess.open(_dir_data() + "/" + nama, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()

func _tulis_fixture() -> void:
	var tiles: Array = []
	for x in range(10, 14):
		tiles.append({"x": x, "y": 0, "jenis": 0, "hp": 1})
	_tulis_json("grid_binaan.json", {"tiles": tiles, "rancang": [], "padam_tanda": [], "baiki_tanda": []})
	_tulis_json("inverter_state.json", [{"x": 168.0, "y": 8.0, "rot": 0}])
	_tulis_json("solar_state.json", [{"x": 200.0, "y": 8.0, "hp": 2, "rot": 0}])
	_tulis_json("research_state.json", {"meja": [{"x": POS_MEJA.x, "y": POS_MEJA.y, "hp": 100, "rot": 0}], "penyelidikan": {}})
	_tulis_json("storage_state.json", [{
		"x": 216.0, "y": 8.0, "hp": 3, "rot": 0,
		"simpanan": [
			{"id": "item_0009", "nama": "Steel", "ikon_path": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn", "kuantiti": 10},
			{"id": "item_0003", "nama": "Raw Silica", "ikon_path": "res://scene/Item/0003RawSilica/Image_495.png", "scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn", "kuantiti": 10},
		],
	}])
	# Inventori pemain kosong: bahan mesti datang dari Storage, bukan pemain.
	var peta: Dictionary = {}
	for email in [EMAIL_A, EMAIL_B, EMAIL_C]:
		peta[email] = []
	_tulis_json("pemain_inventori.json", peta)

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

func _pump_dua(ws_a: WebSocketPeer, ws_b: WebSocketPeer, simpan_a: Dictionary, simpan_b: Dictionary, ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		for pasangan in [[ws_a, simpan_a], [ws_b, simpan_b]]:
			var ws: WebSocketPeer = pasangan[0]
			if ws == null:
				continue
			var simpan: Dictionary = pasangan[1]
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
					if jenis == "kesan" and str(d.get("kesan", "")) == "research_storage_state":
						simpan["state"] = d.get("senarai", [])
					if jenis == "snapshot_binaan":
						simpan["snapshot"] = d
					if jenis == "init":
						simpan["init"] = d
			else:
				ws.poll()
		await get_tree().process_frame

func _join(email: String, nama: String) -> WebSocketPeer:
	var ws := WebSocketPeer.new()
	ws.connect_to_url(URL)
	var akhir := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < akhir and ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		ws.poll()
		await get_tree().process_frame
	if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify({"type": "join", "email": email, "name": nama}))
	return ws

func _cari_state(senarai: Array) -> Dictionary:
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and bool(e.get("berjalan", false)):
			return e
	if not senarai.is_empty() and typeof(senarai[0]) == TYPE_DICTIONARY:
		return senarai[0]
	return {}

func _jalan() -> void:
	OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	_tulis_fixture()
	_mula_server()
	var siap := false
	for cubaan in 50:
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
	var ws_a := await _join(EMAIL_A, "ResA")
	var ws_b := await _join(EMAIL_B, "ResB")
	var sa := {"state": [], "snapshot": {}, "init": {}}
	var sb := {"state": [], "snapshot": {}, "init": {}}
	await _pump_dua(ws_a, ws_b, sa, sb, 2200)
	_semak(not (sa.get("init", {}) as Dictionary).is_empty() and not (sb.get("init", {}) as Dictionary).is_empty(),
		"MP1: dua klien join dan terima init")
	# Klien A dan B hantar mula serentak: bahan dari Storage, ditolak sekali sahaja.
	ws_a.send_text(JSON.stringify({"type": "research_storage_mula", "x": POS_MEJA.x, "y": POS_MEJA.y}))
	ws_b.send_text(JSON.stringify({"type": "research_storage_mula", "x": POS_MEJA.x, "y": POS_MEJA.y}))
	await _pump_dua(ws_a, ws_b, sa, sb, 3500)
	var st_a := _cari_state(sa.get("state", []))
	var st_b := _cari_state(sb.get("state", []))
	_semak(not st_a.is_empty() and not st_b.is_empty(),
		"MP2: kedua-dua klien terima research_storage_state")
	_semak(str(st_a.get("kunci", "")) == str(st_b.get("kunci", "")) and str(st_a.get("kunci", "")) != "",
		"MP3: kedua-dua klien guna kunci grid PowerGrid sama")
	_semak(bool(st_b.get("research_aktif", false)) and bool(st_b.get("berjalan", false)),
		"MP4: research aktif disiarkan oleh server")
	_semak((st_b.get("bahan", []) as Array).size() == 2,
		"MP5: bahan yang dimasukkan direkod dalam state server")
	var stok: Dictionary = st_b.get("stok", {})
	_semak(typeof(stok) == TYPE_DICTIONARY and int(stok.get("item_0009", -1)) == 6
		and int(stok.get("item_0003", -1)) == 8,
		"MP5b: bahan diambil dari Storage (10/10 -> 6/8), bukan inventori pemain")
	_semak(float(st_b.get("progres", 0.0)) > 0.0 and float(st_a.get("progres", 0.0)) > 0.0,
		"MP6: progres berjalan untuk semua pemain atas grid sama")
	_semak(bool(st_b.get("research_aktif", false)) and not bool(st_b.get("unlock", false)),
		"MP7: unlock belum selesai pada awal research")
	# Simpan fail state server.
	await _tunggu(1400)
	var fail_json = JSON.parse_string(FileAccess.get_file_as_string(_dir_data() + "/research_storage_state.json"))
	var fail_ok := typeof(fail_json) == TYPE_DICTIONARY and not (fail_json as Dictionary).is_empty()
	if fail_ok:
		var se: Dictionary = (fail_json as Dictionary).values()[0]
		fail_ok = bool(se.get("research_aktif", false)) and float(se.get("research_masa", 0.0)) > 0.0
	_semak(fail_ok, "MP8: research_storage_state.json simpan research aktif")
	var fail_storan = JSON.parse_string(FileAccess.get_file_as_string(_dir_data() + "/storage_state.json"))
	var simpanan_set: Dictionary = {}
	if typeof(fail_storan) == TYPE_ARRAY and not (fail_storan as Array).is_empty():
		for e in (fail_storan as Array)[0].get("simpanan", []):
			simpanan_set[str(e.get("id", ""))] = int(e.get("kuantiti", 0))
	_semak(int(simpanan_set.get("item_0009", -1)) == 6 and int(simpanan_set.get("item_0003", -1)) == 8,
		"MP8b: storage_state.json tolak bahan sekali sahaja (6 Steel, 8 Raw Silica)")
	var fail_inv = JSON.parse_string(FileAccess.get_file_as_string(_dir_data() + "/pemain_inventori.json"))
	var inv_ok := typeof(fail_inv) == TYPE_DICTIONARY
	if inv_ok:
		for email in [EMAIL_A, EMAIL_B]:
			inv_ok = inv_ok and ((fail_inv as Dictionary).get(email, []) as Array).is_empty()
	_semak(inv_ok, "MP8c: inventori pemain tidak ditolak dalam MP")
	# Reconnect: klien C terima state melalui snapshot.
	ws_a.close()
	var ws_c := await _join(EMAIL_C, "ResC")
	var sc := {"state": [], "snapshot": {}, "init": {}}
	await _pump_dua(ws_c, ws_b, sc, sb, 2800)
	var snap: Dictionary = sc.get("snapshot", {})
	var senarai_snap = snap.get("penyelidikan_storan", [])
	var st_c := _cari_state(senarai_snap if senarai_snap is Array else [])
	_semak(not st_c.is_empty() and bool(st_c.get("research_aktif", false))
		and float(st_c.get("research_masa", 0.0)) > 0.0,
		"MP9: reconnect klien baharu dapat state aktif melalui snapshot")
	# State tidak bertukar grid/klien lain tidak ubah state bila research sudah aktif.
	ws_b.send_text(JSON.stringify({"type": "research_storage_mula", "x": POS_MEJA.x, "y": POS_MEJA.y}))
	await _pump_dua(ws_b, ws_c, sb, sc, 900)
	var st_b2 := _cari_state(sb.get("state", []))
	_semak(bool(st_b2.get("research_aktif", false)) and float(st_b2.get("masa_mula", 0.0)) > 0.0,
		"MP10: permintaan kedua tidak merosakkan research aktif")
	ws_b.close()
	ws_c.close()
	_henti_server()
	await _tunggu(200)
	OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	print("UJIAN RESEARCH STORAGE MP DUA KLIEN: " + ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)
