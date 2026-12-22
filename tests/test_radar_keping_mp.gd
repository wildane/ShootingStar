extends Node

## Ujian headless: server hantar init kecil + radar berkeping selepas init.
## Akaun besar (peta 28,728 sel) dan akaun kecil kedua-duanya dapat radar penuh.
## Test ini jalankan server anak dengan XDG_DATA_HOME sementara.

const DATA_DIR := "/tmp/ss_radar_keping_test"
const PORT := 8899
const PORT_ENET := 8898
const URL := "ws://127.0.0.1:8899"
const EMAIL_BESAR := "besar@shootingstar.test"
const EMAIL_KECIL := "kecil@shootingstar.test"
const JUMLAH_SEL_BESAR := 28728

var lulus: bool = true
var _pid: int = -1
var _nm_init: bool = false
var _nm_radar: bool = false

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

func _data_besar() -> Array:
	var hasil: Array = []
	for i in range(JUMLAH_SEL_BESAR):
		hasil.append(i % 240)
		hasil.append(i / 240)
	return hasil

func _data_kecil() -> Array:
	return [1, 2, 3, 4, -7, 9, -7, 9] # ada pendua untuk uji dedup

func _tulis_data_radar() -> void:
	var dir := DATA_DIR + "/godot/app_userdata/ShootingStar"
	DirAccess.make_dir_recursive_absolute(dir)
	var data := {
		"Shooting Star|" + EMAIL_BESAR: _data_besar(),
		"Shooting Star|" + EMAIL_KECIL: _data_kecil(),
	}
	var f := FileAccess.open(dir + "/pemain_radar.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()

func _mula_server() -> void:
	if DirAccess.dir_exists_absolute(DATA_DIR):
		# Bersihkan data ujian lama supaya server mula dari fail yang ditulis.
		DirAccess.remove_absolute(DATA_DIR + "/godot/app_userdata/ShootingStar/pemain_radar.json")
	_tulis_data_radar()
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

func _uji_akaun(email: String, jangka_sel: int) -> void:
	var ws := await _klien_buka()
	_semak(ws.get_ready_state() == WebSocketPeer.STATE_OPEN, "%s: klien WS bersambung" % email)
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	ws.send_text(JSON.stringify({"type": "join", "email": email, "name": "Ujian"}))
	var init_ada := false
	var init_kecil := false
	var init_tanpa_radar := false
	var init_bait := 0
	var keping: Dictionary = {}
	var jumlah_keping := -1
	var keping_maks_bait := 0
	var keping_salah := false
	var selesai := false
	var hasil: Array = []
	var akhir := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < akhir and not selesai:
		ws.poll()
		while ws.get_available_packet_count() > 0:
			var mentah := ws.get_packet().get_string_from_utf8()
			var d = JSON.parse_string(mentah)
			if typeof(d) != TYPE_DICTIONARY:
				continue
			match str(d.get("type", "")):
				"init":
					init_ada = true
					init_bait = mentah.to_utf8_buffer().size()
					init_tanpa_radar = not d.has("radar_dilalui")
					init_kecil = init_bait < 65535
				"radar_chunk":
					var bait := mentah.to_utf8_buffer().size()
					keping_maks_bait = maxi(keping_maks_bait, bait)
					if bait > 65535:
						keping_salah = true
					var n := int(d.get("n", 0))
					var i := int(d.get("i", -1))
					if n <= 0 or i < 0 or i >= n:
						keping_salah = true
						continue
					if jumlah_keping < 0:
						jumlah_keping = n
					elif jumlah_keping != n:
						keping_salah = true
					if not keping.has(i):
						keping[i] = d.get("d", [])
			if jumlah_keping > 0 and keping.size() == jumlah_keping:
				selesai = true
		if not selesai:
			await get_tree().process_frame
	_semak(init_ada, "%s: klien terima init" % email)
	_semak(init_tanpa_radar, "%s: init tiada radar_dilalui" % email)
	_semak(init_kecil, "%s: init kecil (%d bait)" % [email, init_bait])
	_semak(selesai and not keping_salah, "%s: semua keping radar tiba (%d/%d)" % [email, keping.size(), jumlah_keping])
	_semak(keping_maks_bait > 0 and keping_maks_bait <= 65535,
		"%s: setiap keping <= had WS (%d bait)" % [email, keping_maks_bait])
	for idx in range(jumlah_keping):
		if keping.has(idx) and typeof(keping[idx]) == TYPE_ARRAY:
			hasil.append_array(keping[idx])
	_semak(hasil.size() == jangka_sel * 2,
		"%s: radar penuh diterima (%d sel, jangka %d)" % [email, hasil.size() / 2, jangka_sel])
	if email == EMAIL_BESAR:
		_semak(hasil.size() == _data_besar().size() and hasil[0] == 0 and hasil[1] == 0,
			"%s: isi radar besar sepadan" % email)
	else:
		var jangka := [1, 2, 3, 4, -7, 9]
		var sama := hasil.size() == jangka.size()
		if sama:
			for i in range(jangka.size()):
				if int(hasil[i]) != int(jangka[i]):
					sama = false
		_semak(sama, "%s: radar kecil sepadan dan pendua dibuang (%d sel)" % [email, hasil.size() / 2])
	ws.close()

func _uji_network_manager() -> void:
	await _tunggu(100)
	NetworkManager._reset_penanda_sesi()
	_nm_init = false
	_nm_radar = false
	var cb_init := func(_d) -> void:
		_nm_init = true
	var cb_radar := func(_s) -> void:
		_nm_radar = true
	NetworkManager.init_received.connect(cb_init)
	NetworkManager.radar_update.connect(cb_radar)
	var ralat := NetworkManager.connect_server(URL, EMAIL_BESAR, "Besar")
	_semak(ralat == OK, "NetworkManager mula sambungan")
	var akhir := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < akhir and not _nm_init:
		await get_tree().process_frame
	_semak(_nm_init, "NetworkManager terima init")
	NetworkManager.aktif = true
	var peta = load("res://scene/ui/MapOverlay.gd").new()
	add_child(peta)
	akhir = Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < akhir and not _nm_radar:
		await get_tree().process_frame
	await _tunggu(100)
	_semak(_nm_radar, "NetworkManager terima semua keping radar")
	_semak(NetworkManager.radar_tersimpan.size() == _data_besar().size(),
		"radar_tersimpan berisi penuh (%d sel)" % (NetworkManager.radar_tersimpan.size() / 2))
	_semak(peta.bilangan_sel_diterokai() == JUMLAH_SEL_BESAR,
		"MapOverlay isi peta selepas semua keping tiba (%d sel)" % peta.bilangan_sel_diterokai())
	NetworkManager.init_received.disconnect(cb_init)
	NetworkManager.radar_update.disconnect(cb_radar)
	NetworkManager.putuskan()
	NetworkManager.aktif = false
	peta.queue_free()
	await _tunggu(100)

func _jalan() -> void:
	_mula_server()
	await _uji_akaun(EMAIL_BESAR, JUMLAH_SEL_BESAR)
	await _uji_akaun(EMAIL_KECIL, 3)
	await _uji_network_manager()
	_henti_server()
	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
