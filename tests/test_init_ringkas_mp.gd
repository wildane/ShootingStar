extends Node

## Ujian headless: mesej init ringkas + data berasingan untuk akaun besar dan kecil.
## Server dijalankan sebagai anak proses dengan XDG_DATA_HOME sementara.
## Diuji: init hanya medan kecil, posisi/inventori/vital/grid tiba selepas init,
## grid kecil satu mesej, grid besar berkeping, radar berkeping, dan laluan
## NetworkManager (WebSocket + ENet) memakai data yang sama.

const DATA_DIR := "/tmp/ss_init_ringkas_test"
const PORT := 8879
const PORT_ENET := 8878
const URL := "ws://127.0.0.1:8879"
const URL_ENET := "udp://127.0.0.1:8878"
const EMAIL_BESAR := "besar.ringkas@shootingstar.test"
const EMAIL_KECIL := "kecil.ringkas@shootingstar.test"
const EMAIL_ENET := "enet.ringkas@shootingstar.test"
const JUMLAH_TILE_BESAR := 800
const JUMLAH_RADAR_BESAR := 6000
const MEDAN_INIT_DIBENARKAN := ["type", "id", "seed", "masa_grace", "nama_server"]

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


func _tulis_fixture(grid_besar: bool) -> void:
	var radar_besar: Array = []
	for i in range(JUMLAH_RADAR_BESAR):
		radar_besar.append(i % 240)
		radar_besar.append(i / 240)
	_tulis_json("pemain_radar.json", {
		"Shooting Star|" + EMAIL_BESAR: radar_besar,
		"Shooting Star|" + EMAIL_KECIL: [1, 2, 3, 4],
	})
	_tulis_json("pemain_lokasi.json", {
		EMAIL_BESAR: {"x": 111.0, "y": 222.0, "state": "angkasa"},
	})
	var inv_besar: Array = []
	for i in range(20):
		inv_besar.append({
			"id": "item_0014", "nama": "Magnetic Shield",
			"ikon_path": "res://assets/ui/ikon/weight_icon.png",
			"scene_path": "", "kuantiti": 1,
		})
	_tulis_json("pemain_inventori.json", {EMAIL_BESAR: inv_besar})
	_tulis_json("pemain_vital.json", {
		EMAIL_BESAR: {
			"hp": 7, "max_hp": 10, "mati": false,
			"tenaga": 42.0, "max_energy": 100.0,
			"hunger": 80.0, "thirsty": 70.0,
		},
	})
	var tiles: Array = []
	var jumlah_tile := JUMLAH_TILE_BESAR if grid_besar else 2
	for i in range(jumlah_tile):
		tiles.append({"x": i % 40, "y": i / 40, "jenis": 0, "hp": 4})
	var grid_data := {
		"tiles": tiles,
		"rancang": [{"x": 0, "y": 0, "jenis": 1}, {"x": 1, "y": 0, "jenis": 2}],
		"padam_tanda": [{"x": 2, "y": 0, "kemajuan": 0.5}],
		"baiki_tanda": [{"x": 3, "y": 0, "kemajuan": 0.25}],
	}
	_tulis_json("grid_binaan.json", grid_data)


func _mula_server() -> void:
	var exe := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://")
	var args := PackedStringArray([
		"XDG_DATA_HOME=" + DATA_DIR, exe, "--headless", "--path", proj,
		"res://server/server.tscn", "--", "--port=%d" % PORT,
		"--enet-port=%d" % PORT_ENET, "--seed=12345",
	])
	_pid = OS.create_process("env", args, false)


func _henti_server() -> void:
	if _pid > 0:
		OS.kill(_pid)
		_pid = -1


func _klien_buka() -> WebSocketPeer:
	var akhir := Time.get_ticks_msec() + 40000
	var ws := WebSocketPeer.new()
	while Time.get_ticks_msec() < akhir:
		ws = WebSocketPeer.new()
		ws.outbound_buffer_size = 4 * 1024 * 1024
		ws.inbound_buffer_size = 4 * 1024 * 1024
		if ws.connect_to_url(URL) == OK:
			var cuba_akhir := mini(akhir, Time.get_ticks_msec() + 2500)
			while Time.get_ticks_msec() < cuba_akhir:
				ws.poll()
				if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
					return ws
				if ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
					break
				await get_tree().process_frame
		await _tunggu(250)
	return ws


func _uji_akaun(email: String, grid_besar: bool, jangka_tile: int) -> void:
	var ws := await _klien_buka()
	_semak(ws.get_ready_state() == WebSocketPeer.STATE_OPEN, "%s: klien WS bersambung" % email)
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var mula_ms := Time.get_ticks_msec()
	ws.send_text(JSON.stringify({"type": "join", "email": email, "name": "Ujian"}))
	var init_ada := false
	var init_ms := -1
	var init_bait := 0
	var init_medan: Array = []
	var init_sebelum_data := true
	var dapat_pos := false
	var pos: Dictionary = {}
	var dapat_inv := false
	var inv: Array = []
	var dapat_vital := false
	var vital: Dictionary = {}
	var grid_chunks: Dictionary = {}
	var grid_total := -1
	var grid_chunk_maks := 0
	var grid_satu_bait := 0
	var grid_satu_ada := false
	var grid_salah := false
	var radar_chunks: Dictionary = {}
	var radar_total := -1
	var radar_maks := 0
	var radar_salah := false
	var semua_data_ada := false
	var minta_grid_dihantar := false
	var akhir := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < akhir and not semua_data_ada:
		ws.poll()
		while ws.get_available_packet_count() > 0:
			var mentah := ws.get_packet().get_string_from_utf8()
			var bait := mentah.to_utf8_buffer().size()
			var d = JSON.parse_string(mentah)
			if typeof(d) != TYPE_DICTIONARY:
				continue
			match str(d.get("type", "")):
				"init":
					init_ada = true
					init_ms = Time.get_ticks_msec() - mula_ms
					init_bait = bait
					init_medan = d.keys()
					if not minta_grid_dihantar:
						minta_grid_dihantar = true
						ws.send_text(JSON.stringify({"type": "minta_grid_awal"}))
				"pos_tersimpan":
					if init_ada:
						dapat_pos = true
						pos = d.get("pos_tersimpan", {})
					else:
						init_sebelum_data = false
				"inventori":
					if init_ada:
						dapat_inv = true
						var items = d.get("items", [])
						inv = items if typeof(items) == TYPE_ARRAY else []
					else:
						init_sebelum_data = false
				"vital":
					if init_ada:
						dapat_vital = true
						var v = d.get("vital", d)
						vital = v if typeof(v) == TYPE_DICTIONARY else {}
					else:
						init_sebelum_data = false
				"grid":
					if init_ada:
						grid_satu_ada = true
						grid_satu_bait = bait
						var gd = d.get("data", {})
						if typeof(gd) == TYPE_DICTIONARY:
							grid_total = (gd.get("tiles", []) as Array).size()
							grid_chunks[0] = gd
					else:
						init_sebelum_data = false
				"grid_chunk":
					if init_ada:
						grid_chunk_maks = maxi(grid_chunk_maks, bait)
						if bait > 65535:
							grid_salah = true
						var n := int(d.get("n", 0))
						var i := int(d.get("i", -1))
						if n <= 0 or i < 0 or i >= n:
							grid_salah = true
						else:
							if grid_total < 0:
								grid_total = n
							elif grid_total != n:
								grid_salah = true
							if not grid_chunks.has(i):
								grid_chunks[i] = str(d.get("d", ""))
					else:
						init_sebelum_data = false
				"radar_chunk":
					if init_ada:
						radar_maks = maxi(radar_maks, bait)
						if bait > 65535:
							radar_salah = true
						var nr := int(d.get("n", 0))
						var ir := int(d.get("i", -1))
						if nr <= 0 or ir < 0 or ir >= nr or typeof(d.get("d", null)) != TYPE_ARRAY:
							radar_salah = true
						else:
							if radar_total < 0:
								radar_total = nr
							elif radar_total != nr:
								radar_salah = true
							if not radar_chunks.has(ir):
								radar_chunks[ir] = d.get("d", [])
					else:
						init_sebelum_data = false
		var grid_siap := false
		if grid_satu_ada:
			grid_siap = true
		elif grid_total > 0 and grid_chunks.size() == grid_total:
			grid_siap = true
		var radar_siap := radar_total > 0 and radar_chunks.size() == radar_total
		if init_ada and dapat_pos and dapat_inv and dapat_vital and grid_siap and radar_siap:
			semua_data_ada = true
		if not semua_data_ada:
			await get_tree().process_frame
	_semak(init_ada, "%s: terima init" % email)
	_semak(init_sebelum_data, "%s: init tiba sebelum pos/inventori/vital/grid/radar" % email)
	_semak(init_ada and init_ms >= 0 and init_ms < 4000,
		"%s: init cepat (%d ms)" % [email, init_ms])
	_semak(init_ada and init_bait < 1024, "%s: init kecil (%d bait)" % [email, init_bait])
	var medan_bersih := true
	if init_ada:
		for k in init_medan:
			if not MEDAN_INIT_DIBENARKAN.has(str(k)):
				medan_bersih = false
	else:
		medan_bersih = false
	_semak(medan_bersih, "%s: init hanya medan kecil %s" % [email, str(init_medan)])
	_semak(semua_data_ada, "%s: semua data berasingan tiba" % email)
	if not semua_data_ada:
		ws.close()
		return
	# Posisi
	if email == EMAIL_BESAR:
		_semak(absf(float(pos.get("x", 0.0)) - 111.0) <= 0.1
			and absf(float(pos.get("y", 0.0)) - 222.0) <= 0.1
			and str(pos.get("state", "")) == "angkasa",
			"%s: posisi tersimpan sepadan (%s)" % [email, str(pos)])
	else:
		_semak(absf(float(pos.get("x", 0.0)) - 141.0) <= 0.5
			and absf(float(pos.get("y", 0.0)) - 250.0) <= 0.5
			and str(pos.get("state", "")) == "base",
			"%s: posisi akaun baharu di platform (%s)" % [email, str(pos)])
	# Inventori
	if email == EMAIL_BESAR:
		_semak(inv.size() == 20, "%s: inventori besar diterima (%d entri)" % [email, inv.size()])
	else:
		_semak(inv.is_empty(), "%s: inventori kosong tetap dihantar" % email)
	# Vital
	if email == EMAIL_BESAR:
		_semak(int(vital.get("hp", -1)) == 7 and absf(float(vital.get("tenaga", -1.0)) - 42.0) <= 0.1,
			"%s: vital tersimpan sepadan (hp=%s tenaga=%s)" % [email, str(vital.get("hp")), str(vital.get("tenaga"))])
	else:
		_semak(vital.has("hp") and vital.has("tenaga"), "%s: vital akaun kecil diterima" % email)
	# Grid
	if grid_besar:
		_semak(not grid_satu_ada and grid_total > 1 and not grid_salah,
			"%s: grid besar dihantar berkeping (%d keping)" % [email, grid_total])
		_semak(grid_chunk_maks > 0 and grid_chunk_maks <= 65535,
			"%s: setiap keping grid <= had WS (%d bait)" % [email, grid_chunk_maks])
		var teks := ""
		for idx in range(grid_total):
			teks += str(grid_chunks.get(idx, ""))
		var g = JSON.parse_string(teks)
		var data_g = g.get("data", {}) if typeof(g) == TYPE_DICTIONARY else {}
		var tiles = data_g.get("tiles", []) if typeof(data_g) == TYPE_DICTIONARY else []
		_semak(typeof(tiles) == TYPE_ARRAY and (tiles as Array).size() == jangka_tile,
			"%s: semua tile grid besar dicantum (%d/%d)" % [email, (tiles as Array).size() if typeof(tiles) == TYPE_ARRAY else -1, jangka_tile])
		_semak(typeof(data_g) == TYPE_DICTIONARY and data_g.has("rancang")
			and data_g.has("padam_tanda") and data_g.has("baiki_tanda"),
			"%s: grid bawa tiles/rancang/padam_tanda/baiki_tanda" % email)
	else:
		_semak(grid_satu_ada and grid_total == jangka_tile,
			"%s: grid kecil satu mesej (%d bait, %d tile)" % [email, grid_satu_bait, jangka_tile])
		_semak(grid_chunks.size() == 1 and typeof(grid_chunks.get(0)) == TYPE_DICTIONARY
			and ((grid_chunks[0] as Dictionary).get("tiles", []) as Array).size() == jangka_tile,
			"%s: isi grid kecil sepadan" % email)
		_semak(not grid_salah, "%s: tiada keping grid rosak" % email)
	# Radar
	_semak(not radar_salah and radar_total > 0 and radar_chunks.size() == radar_total,
		"%s: semua keping radar tiba (%d/%d)" % [email, radar_chunks.size(), radar_total])
	_semak(radar_maks > 0 and radar_maks <= 65535,
		"%s: setiap keping radar <= had WS (%d bait)" % [email, radar_maks])
	var radar_hasil: Array = []
	for idx in range(radar_total):
		if radar_chunks.has(idx) and typeof(radar_chunks[idx]) == TYPE_ARRAY:
			radar_hasil.append_array(radar_chunks[idx])
	if email == EMAIL_BESAR:
		_semak(radar_hasil.size() == JUMLAH_RADAR_BESAR * 2,
			"%s: radar besar penuh (%d sel)" % [email, radar_hasil.size() / 2])
	else:
		_semak(radar_hasil.size() == 4, "%s: radar kecil sepadan" % email)
	ws.close()


func _uji_network_manager(grid_besar: bool, jangka_tile: int) -> void:
	await _tunggu(150)
	NetworkManager._reset_penanda_sesi()
	var kira := {"init": 0, "inv": 0, "vital": 0, "grid": 0}
	var cb_init := func(_d) -> void:
		kira["init"] += 1
	var cb_inv := func(_d) -> void:
		kira["inv"] += 1
	var cb_vital := func(_v) -> void:
		kira["vital"] += 1
	var cb_grid := func(_d) -> void:
		kira["grid"] += 1
	NetworkManager.init_received.connect(cb_init)
	NetworkManager.inventori_update.connect(cb_inv)
	NetworkManager.vital_update.connect(cb_vital)
	NetworkManager.grid_update.connect(cb_grid)
	var ralat := NetworkManager.connect_server(URL, EMAIL_BESAR, "Besar")
	_semak(ralat == OK, "NetworkManager mula sambungan WS")
	var akhir := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < akhir and int(kira["init"]) == 0:
		await get_tree().process_frame
	_semak(int(kira["init"]) > 0, "NetworkManager terima init")
	NetworkManager.aktif = true
	NetworkManager.send({"type": "minta_grid_awal"})
	akhir = Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < akhir:
		if not NetworkManager.pos_tersimpan.is_empty() and int(kira["inv"]) > 0 \
				and int(kira["vital"]) > 0 and int(kira["grid"]) > 0 \
				and NetworkManager.grid_tersimpan.has("tiles") \
				and (NetworkManager.grid_tersimpan.get("tiles", []) as Array).size() == jangka_tile:
			break
		await get_tree().process_frame
	_semak(not NetworkManager.pos_tersimpan.is_empty()
		and absf(float(NetworkManager.pos_tersimpan.get("x", 0.0)) - 111.0) <= 0.1,
		"NetworkManager simpan pos_tersimpan berasingan")
	_semak(NetworkManager.inventori_tersimpan.size() == 20 and int(kira["inv"]) > 0,
		"NetworkManager isi inventori melalui mesej inventori (%d entri)" % NetworkManager.inventori_tersimpan.size())
	_semak(int(NetworkManager.vital_tersimpan.get("hp", -1)) == 7 and int(kira["vital"]) > 0,
		"NetworkManager isi vital melalui mesej vital (hp=%s)" % str(NetworkManager.vital_tersimpan.get("hp")))
	_semak(int(kira["grid"]) > 0
		and (NetworkManager.grid_tersimpan.get("tiles", []) as Array).size() == jangka_tile,
		"NetworkManager cantum grid dan hantar grid_update (%d tile)" % (NetworkManager.grid_tersimpan.get("tiles", []) as Array).size())
	NetworkManager.init_received.disconnect(cb_init)
	NetworkManager.inventori_update.disconnect(cb_inv)
	NetworkManager.vital_update.disconnect(cb_vital)
	NetworkManager.grid_update.disconnect(cb_grid)
	NetworkManager.putuskan()
	NetworkManager.aktif = false
	await _tunggu(100)

	# Laluan desktop ENet guna mesej yang sama.
	NetworkManager._reset_penanda_sesi()
	var enet_kira := {"init": 0, "inv": 0, "vital": 0, "grid": 0}
	var eb_init := func(_d) -> void:
		enet_kira["init"] += 1
	var eb_inv := func(_d) -> void:
		enet_kira["inv"] += 1
	var eb_vital := func(_v) -> void:
		enet_kira["vital"] += 1
	var eb_grid := func(_d) -> void:
		enet_kira["grid"] += 1
	NetworkManager.init_received.connect(eb_init)
	NetworkManager.inventori_update.connect(eb_inv)
	NetworkManager.vital_update.connect(eb_vital)
	NetworkManager.grid_update.connect(eb_grid)
	var ralat_e := NetworkManager.connect_server(URL_ENET, EMAIL_ENET, "Enet")
	_semak(ralat_e == OK, "NetworkManager mula sambungan ENet")
	akhir = Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < akhir and int(enet_kira["init"]) == 0:
		await get_tree().process_frame
	_semak(int(enet_kira["init"]) > 0, "ENet terima init")
	NetworkManager.aktif = true
	NetworkManager.send({"type": "minta_grid_awal"})
	akhir = Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < akhir:
		if not NetworkManager.pos_tersimpan.is_empty() and int(enet_kira["inv"]) > 0 \
				and int(enet_kira["vital"]) > 0 and int(enet_kira["grid"]) > 0 \
				and (NetworkManager.grid_tersimpan.get("tiles", []) as Array).size() == jangka_tile:
			break
		await get_tree().process_frame
	_semak(not NetworkManager.pos_tersimpan.is_empty(), "ENet terima posisi berasingan")
	_semak(int(enet_kira["inv"]) > 0 and int(enet_kira["vital"]) > 0,
		"ENet terima inventori dan vital berasingan")
	_semak(int(enet_kira["grid"]) > 0
		and (NetworkManager.grid_tersimpan.get("tiles", []) as Array).size() == jangka_tile,
		"ENet terima grid penuh (%d tile)" % (NetworkManager.grid_tersimpan.get("tiles", []) as Array).size())
	NetworkManager.init_received.disconnect(eb_init)
	NetworkManager.inventori_update.disconnect(eb_inv)
	NetworkManager.vital_update.disconnect(eb_vital)
	NetworkManager.grid_update.disconnect(eb_grid)
	NetworkManager.putuskan()
	NetworkManager.aktif = false
	await _tunggu(100)


func _jalan() -> void:
	# Skenario A: grid besar; akaun besar dan kecil (data per-akaun berbeza).
	_tulis_fixture(true)
	_mula_server()
	await _uji_akaun(EMAIL_BESAR, true, JUMLAH_TILE_BESAR)
	await _uji_akaun(EMAIL_KECIL, true, JUMLAH_TILE_BESAR)
	await _uji_network_manager(true, JUMLAH_TILE_BESAR)
	_henti_server()
	await _tunggu(600)

	# Skenario B: grid kecil (satu mesej, bukan keping).
	_tulis_fixture(false)
	_mula_server()
	await _uji_akaun(EMAIL_KECIL, false, 2)
	await _uji_network_manager(false, 2)
	_henti_server()
	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
