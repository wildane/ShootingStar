extends Node2D

## Ujian headless hujung ke hujung: klien pemandu Mining Ship tanpa Mining Tool
## di tangan -> mesej WebSocket ke server sebenar -> kesan balik ke klien.
## Server guna fixture sementara (XDG_DATA_HOME=/tmp), kapal lombong id 1 dengan
## upgrade gerudi 1, dan mob ujian id 900001 (HP 20) dekat hujung gerudi.
## Setiap ketukan mesti turunkan HP sebenar mob 3, kesan yang dihantar mesti
## bawa HP/damage yang sama, dan mob mati selepas 7 ketukan.

const DATA_DIR := "/tmp/ss_kapal_gerudi_mp_test"
const PORT := 8897
const PORT_ENET := 8896
const EMAIL := "pemandu@shootingstar.test"
const ID_MOB := 900001
const ID_KAPAL := 1
## Mob ujian server di-papar di POSISI_SPAWN + (0, 15). Kapal di bawahnya
## dengan putaran 0 supaya hujung gerudi (0, -15) menyentuh mob.
const POSISI_KAPAL := Vector2(141.0, 284.0)

var lulus: bool = true
var _pid: int = -1
var _ws: WebSocketPeer = null
var _id_klien: String = ""
var _kesan_mob: Array = []
var _mati_mob: bool = false
var _hp_snapshot: Dictionary = {}
var _kapal_terakhir: Dictionary = {}
var _musuh_dihantar: bool = false


class MobCermin extends Node2D:
	var hp: int = 20
	var max_hp: int = 20

	func _ready() -> void:
		var sprite := Sprite2D.new()
		sprite.name = "Sprite2D"
		var tex := PlaceholderTexture2D.new()
		tex.size = Vector2(24.0, 24.0)
		sprite.texture = tex
		add_child(sprite)


func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tulis_json(nama: String, data: Dictionary) -> void:
	var dir := DATA_DIR + "/godot/app_userdata/ShootingStar"
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir + "/" + nama, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()


func _tulis_fixture() -> void:
	_tulis_json("pemain_lokasi.json", {})
	_tulis_json("pemain_vital.json", {})
	_tulis_json("pemain_inventori.json", {EMAIL: []})
	_tulis_json("kapal_server.json", {
		"id_seterusnya": 2,
		"kapal": {
			"1": {
				"id": ID_KAPAL, "jenis": "kapal_lombong", "nama": "UjiLombong",
				"pemilik": EMAIL,
				"x": POSISI_KAPAL.x, "y": POSISI_KAPAL.y, "rot": 0.0,
				"hp": 225.0, "hp_maks": 225.0,
				"tenaga": 100.0, "tenaga_maks": 100.0,
				"rosak": false, "railgun_aktif": false, "alat_aktif": false,
				"penunggang": 0,
				"upgrade": {"gerudi": 1, "harvest_module": 0,
					"reinforced_hull": 7, "power_drill": 0},
			},
		},
	})


func _mula_server() -> void:
	var exe := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://")
	_pid = OS.create_process("env", PackedStringArray([
		"XDG_DATA_HOME=" + DATA_DIR, exe, "--headless", "--path", proj,
		"res://server/server.tscn", "--", "--port=%d" % PORT,
		"--enet-port=%d" % PORT_ENET, "--seed=12345", "--grace-putus=1.0",
		"--uji-mob-gun",
	]), false)


func _henti_server() -> void:
	if _pid > 0:
		OS.kill(_pid)
		_pid = -1


func _proses_mesej(m: Dictionary) -> void:
	var jenis := str(m.get("type", ""))
	if jenis == "init":
		_id_klien = str(m.get("id", ""))
	elif jenis == "kapal":
		for item in m.get("kapal", []):
			if typeof(item) == TYPE_DICTIONARY and int(item.get("id", 0)) == ID_KAPAL:
				_kapal_terakhir = item
	elif jenis == "musuh":
		for item in m.get("musuh", []):
			if typeof(item) == TYPE_DICTIONARY and int(item.get("id", 0)) == ID_MOB:
				_hp_snapshot[int(item.get("hp", -1))] = true
	elif jenis == "kesan":
		var kesan := str(m.get("kesan", ""))
		if kesan == "kapal_lombong_mob" and int(m.get("musuh", 0)) == ID_MOB:
			_kesan_mob.append(m.duplicate(true))
		elif kesan == "musuh_mati" and int(m.get("id", 0)) == ID_MOB:
			_mati_mob = true


func _pump(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if _ws != null:
			_ws.poll()
			while _ws.get_available_packet_count() > 0:
				var data = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
				if typeof(data) == TYPE_DICTIONARY:
					_proses_mesej(data)
		await get_tree().process_frame


func _tunggu_syarat(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await _pump(16)
	return bool(syarat.call())


func _sambung() -> bool:
	var akhir := Time.get_ticks_msec() + 25000
	while Time.get_ticks_msec() < akhir:
		var ws := WebSocketPeer.new()
		var ralat := ws.connect_to_url("ws://127.0.0.1:%d" % PORT)
		if ralat == OK:
			var akhir_tunggu := Time.get_ticks_msec() + 800
			while Time.get_ticks_msec() < akhir_tunggu \
					and ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
				ws.poll()
				await get_tree().process_frame
			if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
				_ws = ws
				return true
		await get_tree().create_timer(0.3).timeout
	return false


func _hantar(data: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(data))


func _kapal_penunggang() -> String:
	return str(_kapal_terakhir.get("penunggang", ""))


func _uji_hujung_ke_hujung() -> bool:
	if not await _sambung():
		_semak(false, "E1: klien ujian bersambung ke server MP")
		return false
	_hantar({"type": "join", "email": EMAIL, "name": "Pemandu"})
	var dapat_init: bool = await _tunggu_syarat(5000, func(): return _id_klien != "")
	_semak(dapat_init, "E1: klien join dan terima init (id=%s)" % _id_klien)
	if not dapat_init:
		return false
	# Pemandu berjalan ke kapal, tangan kosong (tiada Mining Tool).
	_hantar({"type": "pos", "x": POSISI_KAPAL.x, "y": POSISI_KAPAL.y,
		"state": "base", "rot": 0.0, "rot_visual": 0.0, "bergerak": false,
		"dalam_kapal": false, "tool_weapon": {}})
	await _pump(400)
	_hantar({"type": "kapal_naik", "id": ID_KAPAL})
	var naik: bool = await _tunggu_syarat(4000, func(): return _kapal_penunggang() == _id_klien)
	_semak(naik, "E2: klien pemandu menaiki Mining Ship id 1 tanpa alat tangan")
	if not naik:
		return false
	_hantar({"type": "kapal_pos", "id": ID_KAPAL, "x": POSISI_KAPAL.x,
		"y": POSISI_KAPAL.y, "rot": 0.0, "vx": 0.0, "vy": 0.0, "rv": 0.0,
		"bergerak": false})
	await _pump(200)
	_hantar({"type": "kapal_alat", "id": ID_KAPAL, "aktif": true})
	var hidup: bool = await _tunggu_syarat(4000,
		func(): return bool(_kapal_terakhir.get("alat_hidup", false)))
	_semak(hidup, "E3: server hidupkan Mining Tool untuk kapal yang dipandu")
	if not hidup:
		return false

	# Tunggu ketukan gerudi sehingga mob mati. Hantar juga mesej "musuh" seperti
	# klien lama pada ketukan ke-2: pemandu tiada alat tangan, jadi server mesti
	# tolak mesej itu dan HP tidak boleh turun berganda.
	var selesai: bool = await _tunggu_syarat(15000, func():
		if _kesan_mob.size() >= 2 and not _musuh_dihantar:
			_musuh_dihantar = true
			_hantar({"type": "musuh", "id": ID_MOB, "damage": 3.0})
		return _mati_mob and _kesan_mob.size() >= 7)
	await _pump(1200)
	_semak(selesai, "E4: mob mati selepas beberapa ketukan gerudi kapal")
	_semak(_kesan_mob.size() == 7,
		"E5: tepat 7 ketukan direkodkan, tiada ketukan berganda selepas mob mati (%d)" % _kesan_mob.size())
	var jangkaan := [17, 14, 11, 8, 5, 2, 0]
	var urutan_ok: bool = _kesan_mob.size() == 7
	var semua_damage_3: bool = true
	var semua_max_20: bool = true
	var hp_ikut_snapshot: bool = true
	if _kesan_mob.size() != 7:
		urutan_ok = false
	for i in mini(_kesan_mob.size(), 7):
		var e: Dictionary = _kesan_mob[i]
		if int(e.get("hp", -1)) != int(jangkaan[i]):
			urutan_ok = false
		if int(e.get("damage", 0)) != 3:
			semua_damage_3 = false
		if int(e.get("max_hp", 0)) != 20:
			semua_max_20 = false
		if int(jangkaan[i]) > 0 and not _hp_snapshot.has(int(e.get("hp", -1))):
			hp_ikut_snapshot = false
	_semak(urutan_ok, "E6: HP mob turun 3 setiap ketukan ikut HP sebenar server (20 -> %s)"
		% str(_kesan_mob.map(func(e): return int(e.get("hp", -1)))))
	_semak(semua_damage_3 and semua_max_20,
		"E7: kesan server bawa damage 3 dan max_hp 20 yang betul")
	_semak(_musuh_dihantar and urutan_ok,
		"E8: mesej musuh klien tanpa alat tangan ditolak, tiada damage berganda")
	_semak(hp_ikut_snapshot,
		"E9: HP dalam kesan sama dengan HP snapshot rasmi server untuk setiap ketukan")
	_semak(_mati_mob and int((_kesan_mob[-1] if not _kesan_mob.is_empty() else {}).get("hp", -1)) == 0,
		"E10: HP 0 dihantar ke klien dan kesan musuh_mati disiarkan")
	return true


func _teks_damage() -> Array:
	var hasil: Array = []
	var cs := get_tree().current_scene
	if cs == null:
		return hasil
	for anak in cs.get_children():
		if not (anak is DamageNumber):
			continue
		for cucu in anak.get_children():
			if cucu is Label:
				hasil.append((cucu as Label).text)
	return hasil


func _uji_kesan_klien() -> void:
	if _kesan_mob.size() < 7:
		_semak(false, "K0: tiada kesan server untuk diuji pada klien")
		return
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	NetworkManager.user_id = "1"
	var ibu := Node2D.new()
	ibu.name = "IbuUji"
	add_child(ibu)
	var ysort := Node2D.new()
	ysort.name = "Y_Sort_Container"
	ibu.add_child(ysort)
	var mw := Node.new()
	mw.name = "MultiplayerWorld"
	mw.set_script(load("res://scene/level_3/MultiplayerWorld.gd"))
	ibu.add_child(mw)
	await get_tree().process_frame
	await get_tree().process_frame
	var mob := MobCermin.new()
	mob.hp = 20
	mob.max_hp = 20
	add_child(mob)
	mob.global_position = Vector2(100.0, 100.0)
	mw.set("_musuh", {str(ID_MOB): mob})
	mw.set("_musuh_sasaran", {str(ID_MOB): {
		"pos": Vector2(100.0, 100.0), "rot": 0.0, "hp": 20,
		"masa": 0.0, "halaju": Vector2.ZERO, "seq": -1,
		"lari": false, "jenis": "husk",
	}})
	await get_tree().process_frame

	# Ketukan kedua daripada server: HP 14/20 dan nombor damage 3.
	var awal_teks_3 := _teks_damage().count("3")
	mw.call("_on_kesan_update", _kesan_mob[1])
	await get_tree().process_frame
	var penunjuk: Node = mob.get_node_or_null(DamageNumber.NAMA_NODE_HP)
	var bar: HpBar = penunjuk.get_node_or_null("BarHp") if penunjuk != null else null
	_semak(mob.hp == 14 and int((mw.get("_musuh_sasaran") as Dictionary)[str(ID_MOB)].get("hp", -1)) == 14,
		"K1: kesan server kemas kini HP mob cermin kepada 14")
	_semak(bar != null and bar._teks.text == "14/20" and absf(bar._nisbah_semasa - 0.7) <= 0.01,
		"K2: bar HP klien tunjuk 14/20 ikut HP sebenar dari server")
	_semak(_teks_damage().count("3") >= awal_teks_3 + 1,
		"K3: nombor damage 3 dipaparkan daripada nilai kesan server")

	# Ketukan maut: bar tunjuk 0/20 dahulu.
	mw.call("_on_kesan_update", _kesan_mob[6])
	await get_tree().process_frame
	var penunjuk0: Node = mob.get_node_or_null(DamageNumber.NAMA_NODE_HP)
	var bar0: HpBar = penunjuk0.get_node_or_null("BarHp") if penunjuk0 != null else null
	_semak(mob.hp == 0 and bar0 != null and bar0._teks.text == "0/20",
		"K4: ketukan maut kemas kini bar HP klien kepada 0/20")
	NetworkManager.aktif = false
	ibu.queue_free()
	mob.queue_free()
	await get_tree().process_frame


func _jalan() -> void:
	OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	_tulis_fixture()
	_mula_server()
	var e2e_ok: bool = await _uji_hujung_ke_hujung()
	if _ws != null:
		_ws.close()
	await _pump(100)
	_henti_server()
	if e2e_ok:
		await _uji_kesan_klien()
	OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	print("MOD=E2E LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
