extends Node2D

## Ujian MP Skill (raw WebSocket ke server di ws://127.0.0.1:8899):
## - karakter lama tanpa skill dapat default dan fail dimigrasi dengan skill
## - karakter baharu dapat skill_sync default 24 skill
## - aksi MP di server (bina_mula) beri XP melalui fungsi Skill.catat yang sama
## - skill disimpan dalam pemain_karakter.json dan kekal selepas sambung semula

const SkillRef := preload("res://scene/Skill/Skill.gd")
const FAIL_KARAKTER := "user://pemain_karakter.json"
const URL := "ws://127.0.0.1:8899"
const EMAIL_LAMA := "lama.skill@shootingstar.test"

var lulus: bool = true
var _gagal: int = 0
var _suffix: String = ""
var _ws_email: String = ""


func _ready() -> void:
	_suffix = str(Time.get_ticks_msec())
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false
		_gagal += 1


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame


func _ws_buka() -> WebSocketPeer:
	var ws := WebSocketPeer.new()
	var err := ws.connect_to_url(URL)
	if err != OK:
		return ws
	var akhir := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < akhir:
		ws.poll()
		var st := ws.get_ready_state()
		if st == WebSocketPeer.STATE_OPEN:
			return ws
		if st == WebSocketPeer.STATE_CLOSED:
			break
		await get_tree().process_frame
	return ws


func _ws_hantar(ws: WebSocketPeer, data: Dictionary) -> void:
	ws.send_text(JSON.stringify(data))


func _ws_tunggu(ws: WebSocketPeer, jenis: String, ms: int = 6000) -> Dictionary:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		ws.poll()
		while ws.get_available_packet_count() > 0:
			var d = JSON.parse_string(ws.get_packet().get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and str((d as Dictionary).get("type", "")) == jenis:
				return d
		await get_tree().process_frame
	return {}


func _ws_tunggu_jenis(ws: WebSocketPeer, senarai_jenis: Array, ms: int = 6000) -> Dictionary:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		ws.poll()
		while ws.get_available_packet_count() > 0:
			var d = JSON.parse_string(ws.get_packet().get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and str((d as Dictionary).get("type", "")) in senarai_jenis:
				return d
		await get_tree().process_frame
	return {}


func _ws_join(email: String) -> Dictionary:
	var ws := await _ws_buka()
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return {"ws": ws, "init": {}}
	_ws_hantar(ws, {"type": "join", "email": email, "name": ""})
	var init := await _ws_tunggu(ws, "init", 5000)
	return {"ws": ws, "init": init}


func _baca_fail_karakter() -> Dictionary:
	if not FileAccess.file_exists(FAIL_KARAKTER):
		return {}
	var f := FileAccess.open(FAIL_KARAKTER, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	return data if typeof(data) == TYPE_DICTIONARY else {}


func _profil(nama: String) -> Dictionary:
	return {"nama_pemain": nama, "jantina": "lelaki", "warna_kulit": 1,
		"warna_rambut": 2, "gaya_rambut": 10}


func _semak_default_skill(sk, tag: String) -> void:
	var sah: bool = typeof(sk) == TYPE_DICTIONARY
	if sah:
		var st: Dictionary = SkillRef.normalis_data(sk)
		sah = (st["skills"] as Dictionary).size() == 24
		var semua_l1: bool = true
		for id in (st["skills"] as Dictionary).keys():
			var d: Dictionary = st["skills"][id]
			if int(d.get("level", 0)) != 1 or int(d.get("xp", 0)) != 0:
				semua_l1 = false
		sah = sah and semua_l1
	_semak(sah, tag)


func _jalan() -> void:
	await _tunggu(100)
	# 1) Karakter lama (tiada kunci skill dalam pemain_karakter.json) -> default.
	var lama := await _ws_join(EMAIL_LAMA)
	var ws_lama: WebSocketPeer = lama.get("ws")
	_semak(ws_lama != null and ws_lama.get_ready_state() == WebSocketPeer.STATE_OPEN and not (lama.get("init", {}) as Dictionary).is_empty(),
		"M1: sambungan WS ke server ujian")
	var sync_lama := await _ws_tunggu(ws_lama, "skill_sync", 5000)
	_semak(not sync_lama.is_empty(), "M2: server hantar skill_sync untuk karakter lama")
	_semak_default_skill(sync_lama.get("skill", null), "M3: karakter lama tanpa skill dapat default 24 skill level 1, XP 0")
	await _tunggu(250)
	var fail1 := _baca_fail_karakter()
	var profil_lama: Dictionary = fail1.get(EMAIL_LAMA, {}) if typeof(fail1.get(EMAIL_LAMA, {})) == TYPE_DICTIONARY else {}
	_semak(typeof(profil_lama.get("skill", null)) == TYPE_DICTIONARY,
		"M4: fail pemain_karakter.json dimigrasi dengan data skill default")
	ws_lama.close()

	# 2) Karakter baharu + aksi bina -> XP diberi server, sama seperti SP.
	var email := "skill.mp.%s@shootingstar.test" % _suffix
	var j := await _ws_join(email)
	var ws: WebSocketPeer = j.get("ws")
	var sync0 := await _ws_tunggu(ws, "skill_sync", 5000)
	_semak_default_skill(sync0.get("skill", null), "M5: karakter baharu dapat skill_sync default")
	var nama := "Skill" + _suffix
	_ws_hantar(ws, {"type": "cipta_karakter", "profil": _profil(nama)})
	var cipta := await _ws_tunggu_jenis(ws, ["karakter_dicipta", "karakter_ralat"], 5000)
	_semak(str(cipta.get("type", "")) == "karakter_dicipta", "M6: cipta karakter MP berjaya")
	# Aksi bina: 3 XP Construction, kaunter aksi 1.
	_ws_hantar(ws, {"type": "bina_mula", "x": 12.0, "y": 34.0, "id": 1})
	var sync1 := await _ws_tunggu(ws, "skill_sync", 5000)
	var sk1: Dictionary = SkillRef.normalis_data(sync1.get("skill", {}))
	var sp: Dictionary = SkillRef.lalai()
	SkillRef.catat(sp, "build", 1)
	_semak(not sync1.is_empty() and int(sk1["skills"]["construction"]["xp"]) == 3
		and int(sk1["skills"]["construction"]["counters"].get("aksi", 0)) == 1,
		"M7: aksi MP diberi XP server (Construction XP 3, kaunter 1)")
	_semak(SkillRef.tanda(sk1) == SkillRef.tanda(sp),
		"M8: SP dan MP beri XP, level dan efek sama untuk aksi sama")
	# Beberapa aksi lagi untuk pastikan kaunter dan XP bertambah.
	for i in 2:
		_ws_hantar(ws, {"type": "bina_mula", "x": 12.0, "y": 34.0, "id": 2 + i})
		await _ws_tunggu(ws, "skill_sync", 3000)
	await _tunggu(250)
	# Tunggu simpan berkala (2s) atau putuskan sambungan untuk trigger simpan.
	await _tunggu(2400)
	var fail2 := _baca_fail_karakter()
	var profil2: Dictionary = fail2.get(email, {}) if typeof(fail2.get(email, {})) == TYPE_DICTIONARY else {}
	var skill_fail: Dictionary = SkillRef.normalis_data(profil2.get("skill", {}))
	_semak(typeof(profil2.get("skill", null)) == TYPE_DICTIONARY
		and int(skill_fail["skills"]["construction"]["xp"]) == 9
		and int(skill_fail["skills"]["construction"]["counters"].get("aksi", 0)) == 3,
		"M9: skill disimpan dalam pemain_karakter.json (format {email: profil})")
	ws.close()
	await _tunggu(300)
	# 3) Sambung semula: skill kekal dan disegerakkan semula.
	var j2 := await _ws_join(email)
	var ws2: WebSocketPeer = j2.get("ws")
	var sync2 := await _ws_tunggu(ws2, "skill_sync", 5000)
	var sk2: Dictionary = SkillRef.normalis_data(sync2.get("skill", {}))
	_semak(int(sk2["skills"]["construction"]["xp"]) == 9
		and int(sk2["skills"]["construction"]["counters"].get("aksi", 0)) == 3,
		"M10: sambung semula -> skill kekal dan skill_sync sama")
	ws2.close()
	await _tunggu(150)
	print("SKILL_MP: %d gagal" % _gagal)
	print("LULUS SEMUA" if lulus else "GAGAL")
	get_tree().quit(0 if lulus else 1)
