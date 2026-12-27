extends Node2D

## Ujian regresi MP: status pemain dalam kapal kekal selepas relog/restart.
## Server ujian guna port 8899 dan salinan JSON dalam /tmp.
## Meliputi:
## - Naik kapal kecil: fail pemain_lokasi.json simpan dalam_kapal + kapal_id.
## - Posisi kapal berubah: rekod lokasi dikemas kini berkala.
## - Relog dalam grace, relog selepas grace tamat, dan server restart.
## - Kapal rosak / kapal tiada: pemain spawn normal di platform selamat.
## - Turun kapal: status dalam_kapal dibersihkan dan kekal selepas relog.
## - Kapal lombong: pemulihan penunggang juga berfungsi.
## - Klien penuh: selepas relog pemain kembali dalam kapal (_dipandu).

const DATA_DIR := "/tmp/ss_relog_kapal_mp_test"
const PORT := 8899
const PORT_ENET := 8898
const URL := "ws://127.0.0.1:8899"
const EMAIL := "relog.kapal@shootingstar.test"
const EMAIL_KELUAR := "keluar.kapal@shootingstar.test"
const EMAIL_LOMBONG := "lombong.kapal@shootingstar.test"
const EMAIL_MISSING := "missing.kapal@shootingstar.test"
const EMAIL_MUSNAH := "musnah.kapal@shootingstar.test"
const EMAIL_KLIEN := "klien.kapal@shootingstar.test"
const POS_SELAMAT := Vector2(141.0, 250.0)
const POS_SHIP1 := Vector2(300.0, 250.0)
const POS_SHIP2 := Vector2(420.0, 320.0)

var lulus: bool = true
var _pid: int = -1
var _ws: WebSocketPeer = null
var _simpan: Dictionary = {}
var _init: bool = false
var _pos_tersimpan: Dictionary = {}
var _init_nm: bool = false
var _level: Node = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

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

func _dir_data() -> String:
	return DATA_DIR + "/godot/app_userdata/ShootingStar"

func _tulis_json(nama: String, data) -> void:
	DirAccess.make_dir_recursive_absolute(_dir_data())
	var f := FileAccess.open(_dir_data() + "/" + nama, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()

func _baca_json(nama: String) -> Dictionary:
	var laluan := _dir_data() + "/" + nama
	if not FileAccess.file_exists(laluan):
		return {}
	var f := FileAccess.open(laluan, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	return data if typeof(data) == TYPE_DICTIONARY else {}

func _tulis_fixture() -> void:
	var vital := {}
	for email in [EMAIL, EMAIL_KELUAR, EMAIL_LOMBONG, EMAIL_MISSING, EMAIL_MUSNAH, EMAIL_KLIEN]:
		vital[email] = {"hp": 10, "max_hp": 10, "mati": false, "tenaga": 100.0,
			"max_energy": 100.0, "hunger": 100.0, "thirsty": 100.0, "oxygen": 100.0}
	_tulis_json("pemain_vital.json", vital)
	_tulis_json("pemain_inventori.json", {})
	_tulis_json("pemain_lokasi.json", {
		EMAIL: {"x": POS_SHIP1.x - 20.0, "y": POS_SHIP1.y, "state": "base"},
		EMAIL_KELUAR: {"x": POS_SHIP2.x - 20.0, "y": POS_SHIP2.y, "state": "base"},
		EMAIL_LOMBONG: {"x": POS_SHIP2.x, "y": POS_SHIP2.y, "state": "base",
			"dalam_kapal": true, "kapal_id": 2},
		EMAIL_MISSING: {"x": 777.0, "y": 666.0, "state": "base",
			"dalam_kapal": true, "kapal_id": 99},
		EMAIL_MUSNAH: {"x": 888.0, "y": 666.0, "state": "base",
			"dalam_kapal": true, "kapal_id": 3},
		EMAIL_KLIEN: {"x": 440.0, "y": 410.0, "state": "base"},
	})
	_tulis_json("kapal_server.json", {
		"id_seterusnya": 4,
		"kapal": {
			"1": {"id": 1, "jenis": "kapal_kecil", "nama": "KapalRelog", "pemilik": EMAIL,
				"x": POS_SHIP1.x, "y": POS_SHIP1.y, "rot": 0.0, "penunggang": 0,
				"railgun_aktif": false, "alat_aktif": false},
			"2": {"id": 2, "jenis": "kapal_lombong", "nama": "KapalLombong", "pemilik": EMAIL_LOMBONG,
				"x": POS_SHIP2.x, "y": POS_SHIP2.y, "rot": 0.0, "penunggang": 0,
				"railgun_aktif": false, "alat_aktif": false},
			"3": {"id": 3, "jenis": "kapal_kecil", "nama": "KapalMusnah", "pemilik": EMAIL_MUSNAH,
				"x": 500.0, "y": 250.0, "rot": 0.0, "penunggang": 0, "rosak": true,
				"hp": 0.0, "railgun_aktif": false, "alat_aktif": false},
		},
	})

func _mulakan_server() -> void:
	var exe := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://")
	_pid = OS.create_process("env", PackedStringArray([
		"XDG_DATA_HOME=" + DATA_DIR, exe, "--headless", "--path", proj,
		"res://server/server.tscn", "--", "--port=%d" % PORT,
		"--enet-port=%d" % PORT_ENET, "--seed=12345", "--grace-putus=1.5",
	]), false)
	await _tunggu(9000)

func _henti_server() -> void:
	if _pid > 0:
		OS.kill(_pid)
		_pid = -1
	await _tunggu(800)

func _proses_ws() -> void:
	if _ws == null:
		return
	_ws.poll()
	while _ws.get_available_packet_count() > 0:
		var d = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
		if typeof(d) != TYPE_DICTIONARY:
			continue
		var jenis := str(d.get("type", ""))
		if jenis == "ping":
			_ws.send_text(JSON.stringify({"type": "pong"}))
			continue
		_simpan[jenis] = d
		if jenis == "init":
			_init = true
		elif jenis == "pos_tersimpan":
			_pos_tersimpan = d.get("pos_tersimpan", {}) if typeof(d.get("pos_tersimpan", {})) == TYPE_DICTIONARY else {}

func _pump(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		_proses_ws()
		await get_tree().process_frame

func _tunggu_mp(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		_proses_ws()
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())

func _hantar(d: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(d))

func _sambung(email: String) -> String:
	_init = false
	_pos_tersimpan = {}
	_simpan = {}
	_ws = WebSocketPeer.new()
	_ws.connect_to_url(URL)
	var akhir := Time.get_ticks_msec() + 6000
	while Time.get_ticks_msec() < akhir and _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		_proses_ws()
		await get_tree().process_frame
	if _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return ""
	_ws.send_text(JSON.stringify({"type": "join", "email": email, "name": "RelogTest"}))
	if not await _tunggu_mp(6000, func(): return _init and not _pos_tersimpan.is_empty()):
		return ""
	return str((_simpan.get("init", {}) as Dictionary).get("id", ""))

func _tutup_ws() -> void:
	if _ws != null:
		_ws.close()
		var akhir := Time.get_ticks_msec() + 1200
		while Time.get_ticks_msec() < akhir and _ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
			_proses_ws()
			await get_tree().process_frame
		_ws = null
	await _tunggu(150)

func _kapal(id: int) -> Dictionary:
	var d = _simpan.get("kapal", {})
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("kapal", null)) != TYPE_ARRAY:
		return {}
	for k in d["kapal"]:
		if typeof(k) == TYPE_DICTIONARY and int(k.get("id", 0)) == id:
			return k
	return {}

func _pemain_world(id: String) -> Dictionary:
	var w = _simpan.get("world", {})
	if typeof(w) != TYPE_DICTIONARY:
		return {}
	var players = w.get("players", {})
	if typeof(players) != TYPE_DICTIONARY:
		return {}
	var p = players.get(id, {})
	return p if typeof(p) == TYPE_DICTIONARY else {}

func _lokasi_email(email: String) -> Dictionary:
	var data := _baca_json("pemain_lokasi.json")
	var v = data.get(email, {})
	return v if typeof(v) == TYPE_DICTIONARY else {}

func _kapal_disk(id: int) -> Dictionary:
	var data := _baca_json("kapal_server.json")
	var senarai = data.get("kapal", {})
	if typeof(senarai) != TYPE_DICTIONARY:
		return {}
	var v = senarai.get(str(id), {})
	return v if typeof(v) == TYPE_DICTIONARY else {}

func _hampir(a: float, b: float, tol: float = 0.6) -> bool:
	return absf(a - b) <= tol

func _pos_hampir(d: Dictionary, pos: Vector2, tol: float = 0.6) -> bool:
	return _hampir(float(d.get("x", -9999.0)), pos.x, tol) and _hampir(float(d.get("y", -9999.0)), pos.y, tol)

func _tidak_ada_penunggang_id(id: String) -> bool:
	for kid in [1, 2, 3]:
		if str(_kapal(kid).get("penunggang", "")) == id:
			return false
	return true

func _on_init_nm(_d) -> void:
	_init_nm = true

func _sambung_klien(email: String) -> bool:
	_init_nm = false
	if not NetworkManager.init_received.is_connected(_on_init_nm):
		NetworkManager.init_received.connect(_on_init_nm)
	var ralat := NetworkManager.connect_server(URL, email, "RelogKlien")
	if ralat != OK:
		return false
	var ok: bool = await _tunggu_syarat(10000, func(): return _init_nm)
	if not ok:
		return false
	await _tunggu_syarat(3000, func(): return bool(NetworkManager.get("pos_tersimpan_diterima")))
	return true

func _muat_level_mp() -> Node2D:
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	_level = (load("res://scene/level_3/level_3.tscn") as PackedScene).instantiate()
	add_child(_level)
	await _tunggu_syarat(6000, func(): return _pemain_lokal() != null \
		and _level.get_node_or_null("MultiplayerWorld") != null)
	await _tunggu(400)
	return _pemain_lokal()

func _pemain_lokal() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if is_instance_valid(p) and p is Node2D and bool(p.get_meta("local", false)):
			return p as Node2D
	return null

func _kapal_klien() -> Node2D:
	if _level == null:
		return null
	var mw = _level.get_node_or_null("MultiplayerWorld")
	if mw == null:
		return null
	var d = mw.get("_kapal_server")
	if typeof(d) != TYPE_DICTIONARY:
		return null
	var k = (d as Dictionary).get("1", null)
	return k as Node2D if k != null and is_instance_valid(k) else null

func _putus_level() -> void:
	NetworkManager.putuskan()
	if _level != null and is_instance_valid(_level):
		_level.free()
	_level = null
	await get_tree().process_frame
	await get_tree().process_frame
	await _tunggu(400)

func _uji_klien_penuh() -> void:
	# Fasa klien penuh: naik kapal, putus, sambung semula, mesti auto-masuk kapal.
	var ok: bool = await _sambung_klien(EMAIL_KLIEN)
	_semak(ok, "C0: klien penuh bersambung dan terima init")
	if not ok:
		return
	var p: Node2D = await _muat_level_mp()
	var ada_kapal: bool = await _tunggu_syarat(5000, func(): return p != null and _kapal_klien() != null)
	var kapal: Node2D = _kapal_klien()
	_semak(ada_kapal and p != null and kapal != null, "C1: pemain dan kapal id 1 wujud pada klien")
	if p == null or kapal == null:
		await _putus_level()
		return
	# Beri masa klien siap fade dan hantar posisi pemain ke server sebelum naik.
	await _tunggu(1600)
	NetworkManager.send({"type": "pos", "x": 440.0, "y": 410.0})
	await _tunggu(200)
	NetworkManager.send({"type": "kapal_naik", "id": 1})
	var naik: bool = await _tunggu_syarat(4000, func():
		return kapal != null and is_instance_valid(kapal) and bool(kapal.call("dipandu")) \
			and p.is_in_group("DalamKapal") and not p.visible)
	_semak(naik, "C2: pemain menaiki kapal id 1 (dipandu, DalamKapal, tersembunyi)")
	if not naik:
		await _putus_level()
		return
	var pos_kapal: Vector2 = kapal.global_position
	# Putus dan sambung semula akaun yang sama.
	await _putus_level()
	ok = await _sambung_klien(EMAIL_KLIEN)
	_semak(ok, "C3: klien penuh relog dan terima init")
	if not ok:
		return
	p = await _muat_level_mp()
	await _tunggu_syarat(3000, func(): return p != null and _kapal_klien() != null)
	kapal = _kapal_klien()
	var kapal_semasa: Node2D = kapal
	var p_semasa: Node2D = p
	var pulih: bool = await _tunggu_syarat(6000, func():
		return p_semasa != null and kapal_semasa != null and is_instance_valid(kapal_semasa) \
			and bool(kapal_semasa.call("dipandu")) \
			and p_semasa.is_in_group("DalamKapal") and not p_semasa.visible)
	_semak(pulih and p != null and kapal != null,
		"C4: selepas relog klien penuh pemain kembali dalam kapal (dipandu, tersembunyi)")
	if pulih and p != null and kapal != null:
		var mw = _level.get_node_or_null("MultiplayerWorld")
		var item := {}
		if mw != null and typeof(mw.get("_kapal_item_terakhir")) == TYPE_DICTIONARY:
			var v = (mw.get("_kapal_item_terakhir") as Dictionary).get("1", {})
			item = v if typeof(v) == TYPE_DICTIONARY else {}
		_semak(str(item.get("penunggang", "")) == str(NetworkManager.user_id)
			and item.has("x") and item.has("y") and item.has("vx") and item.has("vy")
			and item.has("rv"),
			"C5: snapshot kapal selepas relog ada posisi, halaju dan pemandu (%s)" % str(item.get("penunggang", "")))
		await _tunggu(300)
		_semak(kapal.global_position.distance_to(pos_kapal) <= 25.0 \
			and p.global_position.distance_to(kapal.global_position) <= 2.0,
			"C6: kapal pada posisi tersimpan dan pemain ikut posisi kapal (%.1f px)" \
			% p.global_position.distance_to(kapal.global_position))
	await _putus_level()

func _uji_mp() -> void:
	OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	_tulis_fixture()
	await _mulakan_server()

	# --- 1) Naik kapal kecil, status & posisi disimpan.
	var id := await _sambung(EMAIL)
	_semak(id != "", "MP0: klien bersambung ke server ujian 8899 dan terima init")
	if id == "":
		return
	await _pump(200)
	_hantar({"type": "pos", "x": POS_SHIP1.x - 20.0, "y": POS_SHIP1.y})
	await _pump(150)
	_hantar({"type": "kapal_naik", "id": 1})
	var naik: bool = await _tunggu_mp(3000, func():
		return str(_kapal(1).get("penunggang", "")) == id \
			and bool(_pemain_world(id).get("dalam_kapal", false)))
	_semak(naik, "MP1: pemain naik kapal kecil id 1 (penunggang + world dalam_kapal)")
	var lok1 := _lokasi_email(EMAIL)
	_semak(bool(lok1.get("dalam_kapal", false)) and int(lok1.get("kapal_id", 0)) == 1
		and _pos_hampir(lok1, POS_SHIP1, 1.0),
		"MP2: pemain_lokasi.json simpan dalam_kapal=true, kapal_id=1, posisi kapal")

	# --- 2) Kapal bergerak: fail lokasi dikemas kini berkala + snapshot halaju.
	_hantar({"type": "kapal_pos", "id": 1, "x": 460.0, "y": 410.0, "rot": 0.5,
		"vx": 12.0, "vy": -3.0, "rv": 0.1, "bergerak": true})
	var gerak: bool = await _tunggu_mp(2000, func():
		var k := _kapal(1)
		return _pos_hampir(k, Vector2(460.0, 410.0), 0.5) and str(k.get("penunggang", "")) == id)
	var snap1 := _kapal(1)
	_semak(gerak and _hampir(float(snap1.get("vx", 0.0)), 12.0, 0.1) \
		and _hampir(float(snap1.get("vy", 0.0)), -3.0, 0.1) \
		and snap1.has("rv") and str(snap1.get("penunggang", "")) == id,
		"MP3: snapshot kapal ada posisi, halaju dan pemandu")
	await _pump(2400)
	var lok2 := _lokasi_email(EMAIL)
	_semak(bool(lok2.get("dalam_kapal", false)) and int(lok2.get("kapal_id", 0)) == 1 \
		and _pos_hampir(lok2, Vector2(460.0, 410.0), 1.0),
		"MP4: rekod lokasi dikemas kini berkala bila posisi kapal berubah")

	# --- 3) Relog dalam tempoh grace.
	await _tutup_ws()
	var id_r1 := await _sambung(EMAIL)
	_semak(id_r1 != "", "MP5: relog dalam grace berjaya join")
	if id_r1 == "":
		return
	var pulih_r1: bool = await _tunggu_mp(3000, func():
		return str(_kapal(1).get("penunggang", "")) == id_r1 \
			and bool(_pemain_world(id_r1).get("dalam_kapal", false)))
	_semak(pulih_r1 and _pos_hampir(_pos_tersimpan, Vector2(460.0, 410.0), 1.0) \
		and bool(_pos_tersimpan.get("dalam_kapal", false)) \
		and int(_pos_tersimpan.get("kapal_id", 0)) == 1,
		"MP6: relog dalam grace pulih dalam kapal id 1 di posisi tersimpan")
	_semak(_pos_hampir(_kapal(1), Vector2(460.0, 410.0), 1.0),
		"MP7: snapshot kapal selepas relog ada posisi tersimpan")

	# --- 4) Putus sampai grace tamat: rekod lokasi masih simpan status kapal.
	await _tutup_ws()
	await _pump(2300)
	var kapal_bebas := _kapal_disk(1)
	_semak(int(kapal_bebas.get("penunggang", -1)) == 0,
		"MP8: selepas grace tamat kapal dilepaskan penunggang di fail")
	var lok3 := _lokasi_email(EMAIL)
	_semak(bool(lok3.get("dalam_kapal", false)) and int(lok3.get("kapal_id", 0)) == 1 \
		and _pos_hampir(lok3, Vector2(460.0, 410.0), 1.0),
		"MP9: rekod lokasi masih simpan dalam_kapal + kapal_id selepas grace tamat")
	var id_r2 := await _sambung(EMAIL)
	_semak(id_r2 != "", "MP10: relog selepas grace tamat berjaya join")
	if id_r2 == "":
		return
	var pulih_r2: bool = await _tunggu_mp(3000, func():
		return str(_kapal(1).get("penunggang", "")) == id_r2 \
			and bool(_pemain_world(id_r2).get("dalam_kapal", false)) \
			and _pos_hampir(_kapal(1), Vector2(460.0, 410.0), 1.0))
	_semak(pulih_r2, "MP11: relog selepas grace tamat pulih dalam kapal id 1")
	await _tutup_ws()

	# --- 5) Turun kapal (kapal lombong): status dibersihkan dan kekal selepas relog.
	var id_k := await _sambung(EMAIL_KELUAR)
	_semak(id_k != "", "MP12: klien kapal lombong bersambung")
	if id_k == "":
		return
	await _pump(150)
	_hantar({"type": "pos", "x": POS_SHIP2.x - 20.0, "y": POS_SHIP2.y})
	await _pump(150)
	_hantar({"type": "kapal_naik", "id": 2})
	var naik2: bool = await _tunggu_mp(3000, func():
		return str(_kapal(2).get("penunggang", "")) == id_k)
	_semak(naik2 and bool(_lokasi_email(EMAIL_KELUAR).get("dalam_kapal", false)) \
		and int(_lokasi_email(EMAIL_KELUAR).get("kapal_id", 0)) == 2,
		"MP13: naik kapal lombong id 2 simpan status dalam_kapal + kapal_id")
	_hantar({"type": "kapal_keluar"})
	var turun: bool = await _tunggu_mp(3000, func():
		return str(_kapal(2).get("penunggang", "x")) == "")
	var lok_k := _lokasi_email(EMAIL_KELUAR)
	_semak(turun and not bool(lok_k.get("dalam_kapal", true)) \
		and int(lok_k.get("kapal_id", -1)) == 0,
		"MP14: turun kapal kosongkan dalam_kapal + kapal_id dalam fail")
	await _tutup_ws()
	var id_k2 := await _sambung(EMAIL_KELUAR)
	var bukan_dalam: bool = await _tunggu_mp(3000, func():
		return id_k2 != "" and not bool(_pemain_world(id_k2).get("dalam_kapal", true)) \
			and _tidak_ada_penunggang_id(id_k2))
	_semak(bukan_dalam and not bool(_pos_tersimpan.get("dalam_kapal", true)),
		"MP15: relog selepas turun tidak menaikkan kapal semula")
	await _tutup_ws()

	# --- 6) Server restart: status kapal dipulihkan dari fail.
	await _henti_server()
	await _mulakan_server()
	var id_s := await _sambung(EMAIL)
	_semak(id_s != "", "MP16: selepas server restart klien join")
	if id_s == "":
		return
	var pulih_s: bool = await _tunggu_mp(3000, func():
		return str(_kapal(1).get("penunggang", "")) == id_s \
			and bool(_pemain_world(id_s).get("dalam_kapal", false)) \
			and _pos_hampir(_kapal(1), Vector2(460.0, 410.0), 1.0))
	var snap_s := _kapal(1)
	_semak(pulih_s and snap_s.has("vx") and snap_s.has("vy") and snap_s.has("rv") \
		and _pos_hampir(_pos_tersimpan, Vector2(460.0, 410.0), 1.0),
		"MP17: restart server pulihkan pemain dalam kapal id 1 + snapshot posisi/halaju/pemandu")
	await _tutup_ws()
	# Kapal lombong dari fail juga dipulihkan.
	var id_l := await _sambung(EMAIL_LOMBONG)
	var pulih_l: bool = await _tunggu_mp(3000, func():
		return id_l != "" and str(_kapal(2).get("penunggang", "")) == id_l \
			and bool(_pemain_world(id_l).get("dalam_kapal", false)) \
			and _pos_hampir(_kapal(2), POS_SHIP2, 1.0))
	_semak(pulih_l, "MP18: restart server pulihkan penunggang kapal lombong id 2")
	await _tutup_ws()
	# Klien yang turun sebelum restart kekal tidak dalam kapal.
	var id_kj := await _sambung(EMAIL_KELUAR)
	_hantar({"type": "pos", "x": 420.0, "y": 346.0})
	await _tunggu_mp(1200, func(): return id_kj != "" and _pemain_world(id_kj).has("dalam_kapal"))
	var world_kj := _pemain_world(id_kj)
	_semak(id_kj != "" and not bool(world_kj.get("dalam_kapal", true)) \
		and _tidak_ada_penunggang_id(id_kj) \
		and not bool(_pos_tersimpan.get("dalam_kapal", true)),
		"MP19: restart server tidak menaikkan semula pemain yang sudah turun")
	await _tutup_ws()

	# --- 7) Kapal tiada / rosak: spawn normal di platform selamat.
	var id_m := await _sambung(EMAIL_MISSING)
	var selamat_m: bool = await _tunggu_mp(3000, func():
		return id_m != "" and not bool(_pemain_world(id_m).get("dalam_kapal", true)) \
			and _tidak_ada_penunggang_id(id_m))
	_semak(selamat_m and _pos_hampir(_pos_tersimpan, POS_SELAMAT, 0.6) \
		and not bool(_pos_tersimpan.get("dalam_kapal", true)),
		"MP20: kapal id tiada -> spawn normal di platform selamat (%s)" % str(_pos_tersimpan))
	var lok_m := _lokasi_email(EMAIL_MISSING)
	_semak(not bool(lok_m.get("dalam_kapal", true)) and int(lok_m.get("kapal_id", -1)) == 0 \
		and _pos_hampir(lok_m, POS_SELAMAT, 0.6),
		"MP21: rekod lokasi kapal tiada dibersihkan ke platform selamat")
	await _tutup_ws()
	var id_x := await _sambung(EMAIL_MUSNAH)
	var selamat_x: bool = await _tunggu_mp(3000, func():
		return id_x != "" and not bool(_pemain_world(id_x).get("dalam_kapal", true)) \
			and _tidak_ada_penunggang_id(id_x))
	_semak(selamat_x and _pos_hampir(_pos_tersimpan, POS_SELAMAT, 0.6) \
		and not bool(_pos_tersimpan.get("dalam_kapal", true)),
		"MP22: kapal rosak/musnah -> spawn normal di platform selamat")
	await _tutup_ws()

	# --- 8) Klien penuh: relog kembali dalam kapal (_dipandu).
	await _uji_klien_penuh()

func _jalan() -> void:
	await _uji_mp()
	await _henti_server()
	if _ws != null:
		_ws.close()
		_ws = null
	NetworkManager.putuskan()
	await get_tree().process_frame
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
