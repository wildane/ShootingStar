extends "res://server/server.gd"

## Ujian logik server untuk ciri debug bot (tanpa socket/rangkaian):
## - pengenalan bot ikut rekod NPC / email npc.pesa@shootingstar.test
## - mod debug bot: kebal, vital penuh, durability tidak turun
## - pemain biasa tidak terjejas; debug off kembali normal
## - semakan jarak sentuh server untuk mining NPC (anti ghost mine)
## - sanitasi & penghantaran Bot Path ke klien pemain, default off dan toggle on/off

const BentukRef := preload("res://scene/meteorite/bentuk_lombong.gd")

class WS_Palsu extends RefCounted:
	var dihantar: Array = []
	func get_ready_state() -> int:
		return WebSocketPeer.STATE_OPEN
	func send_text(teks: String) -> int:
		dihantar.append(teks)
		return OK
	func close(_kod: int = 1000, _sebab: String = "") -> void:
		pass

var lulus := true
var _ws_player: WS_Palsu = WS_Palsu.new()

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _ready() -> void:
	call_deferred("_jalan")

func _process(_delta: float) -> void:
	pass

func _physics_process(_delta: float) -> void:
	pass

func _exit_tree() -> void:
	pass

func _mesej_terakhir(jenis: String) -> Dictionary:
	for i in range(_ws_player.dihantar.size() - 1, -1, -1):
		var d = JSON.parse_string(str(_ws_player.dihantar[i]))
		if typeof(d) == TYPE_DICTIONARY and str((d as Dictionary).get("type", "")) == jenis:
			return d as Dictionary
	return {}

func _jalan() -> void:
	_klien.clear()
	_vital_klien.clear()
	_klien[1] = {
		"jenis_sambungan": "ws", "ws": _ws_player, "enet_id": 0,
		"siap": true, "putus": false, "pos_dihantar": true,
		"email": "pemain@shootingstar.test", "nama": "Pemain",
		"bot_path": true, "debug_bot": false, "pos": Vector2.ZERO,
		"dalam_kapal": false, "state": "base",
		"tool_weapon": {"left_hand": "item_0045"},
		"tool_weapon_dura": {"left_hand": 50},
		"peralatan": {"body": "item_0032"}, "peralatan_dura": {"body": 40},
	}
	_klien[900001] = {
		"jenis_sambungan": "npc", "ws": null, "enet_id": 0,
		"siap": true, "putus": false, "pos_dihantar": true,
		"email": "npc.pesa@shootingstar.test", "nama": "PesaTheBot",
		"bot_path": true, "debug_bot": false, "pos": Vector2.ZERO,
		"dalam_kapal": false, "state": "angkasa",
		"tool_weapon": {"left_hand": "item_0045"},
		"tool_weapon_dura": {"left_hand": 50},
		"peralatan": {"body": "item_0032"}, "peralatan_dura": {"body": 40},
	}
	_semak(_klien_ialah_bot(900001) and not _klien_ialah_bot(1),
		"S1: bot dikenal pasti dari rekod NPC, pemain sebenar tidak")
	_klien[2] = _klien[1].duplicate(true)
	_klien[2]["jenis_sambungan"] = "ws"
	_klien[2]["email"] = "npc.pesa@shootingstar.test"
	_semak(_klien_ialah_bot(2), "S2: pengenalan bot ikut email npc.pesa@shootingstar.test")
	_klien.erase(2)
	_semak(not _debug_bot_path_global, "S2a: Bot Path global default off")
	var id_seterusnya_asal := _id_seterusnya
	_id_seterusnya = 5000
	var id_baharu := _cipta_klien("ws", null, 0)
	_semak(_klien.has(id_baharu) and not bool(_klien[id_baharu].get("bot_path", true))
		and bool(_klien[id_baharu].get("debug_bot", false)),
		"S2c: rekod klien baharu Bot Path off, Bot Debug kekal on")
	_klien.erase(id_baharu)
	var ws_minta := WS_Palsu.new()
	var id_minta := _cipta_klien("ws", ws_minta, 0)
	_klien[id_minta].erase("bot_path")
	_mesej_masuk(id_minta, JSON.stringify({"type": "debug_minta"}))
	var d_minta = JSON.parse_string(str(ws_minta.dihantar[ws_minta.dihantar.size() - 1])) if not ws_minta.dihantar.is_empty() else {}
	_semak(typeof(d_minta) == TYPE_DICTIONARY
		and not bool((d_minta as Dictionary).get("bot_path", true)),
		"S2d: debug_minta tanpa bot_path kekal off")
	_klien.erase(id_minta)
	_id_seterusnya = id_seterusnya_asal

	# Mod debug bot default on, kemudian toggle on kekal menghantar state.
	_semak(_debug_bot_aktif and _klien_debug_bot(900001),
		"S2b: debug bot default on di server untuk bot")
	_ws_player.dihantar.clear()
	_debug_set_bot_aktif(true)
	_semak(_klien_debug_bot(900001) and not _klien_debug_bot(1),
		"S3: debug bot on hanya untuk NPC")
	var st := _mesej_terakhir("debug_state")
	_semak(bool(st.get("bot_debug", false)), "S4: klien pemain dapat debug_state bot_debug on")

	var em_bot := "npc.pesa@shootingstar.test"
	var v: Dictionary = _vital_email(em_bot)
	v["hp"] = 10
	v["hunger"] = 5.0
	v["thirsty"] = 5.0
	v["oxygen"] = 5.0
	v["tenaga"] = 5.0
	v["max_hp"] = 100
	v["max_energy"] = 100.0
	var hasil: Dictionary = _vital_terapkan_kerosakan(900001, em_bot, v, {"jumlah": 50.0})
	_semak(hasil.is_empty() and int(v["hp"]) == 10,
		"S5: bot debug kebal (tiada damage/HP turun)")
	var alat_awal := int((_klien[900001]["tool_weapon_dura"] as Dictionary)["left_hand"])
	var aurora_awal := int((_klien[900001]["peralatan_dura"] as Dictionary)["body"])
	var d_alat: int = _dur_turun_alat_klien(900001, "left_hand", 5)
	var d_aurora: int = _dur_turun_aurora_klien(900001, "body", 5)
	_semak(d_alat == alat_awal and int((_klien[900001]["tool_weapon_dura"] as Dictionary)["left_hand"]) == alat_awal,
		"S6: durability alat bot debug tidak turun")
	_semak(d_aurora == aurora_awal and int((_klien[900001]["peralatan_dura"] as Dictionary)["body"]) == aurora_awal,
		"S7: durability aurora bot debug tidak turun")
	_masa_vital = 0.0
	_tick_vital(1.0)
	v = _vital_email(em_bot)
	_semak(int(v["hp"]) == int(v["max_hp"]) and is_equal_approx(float(v["hunger"]), 100.0)
		and is_equal_approx(float(v["thirsty"]), 100.0) and is_equal_approx(float(v["oxygen"]), 100.0)
		and is_equal_approx(float(v["tenaga"]), float(v["max_energy"])),
		"S8: vital bot debug kekal penuh (hunger/thirsty/oxygen/tenaga)")

	# Pemain biasa tidak terjejas.
	var em_p := _email_klien(1)
	var vp: Dictionary = _vital_email(em_p)
	vp["hp"] = int(vp.get("max_hp", 100))
	var hp0 := int(vp["hp"])
	var hp_p: int = int(vp["max_hp"])
	var hasil_p: Dictionary = _vital_terapkan_kerosakan(1, em_p, vp, {"jumlah": 5.0})
	_semak(not hasil_p.is_empty() and int(vp["hp"]) < hp_p,
		"S9: pemain biasa masih menerima damage seperti biasa")
	var dp0 := int((_klien[1]["tool_weapon_dura"] as Dictionary)["left_hand"])
	_dur_turun_alat_klien(1, "left_hand", 2)
	_semak(int((_klien[1]["tool_weapon_dura"] as Dictionary)["left_hand"]) < dp0,
		"S10: durability alat pemain biasa masih turun")

	# Debug bot off -> NPC kembali normal.
	_debug_set_bot_aktif(false)
	_semak(not _klien_debug_bot(900001), "S11: debug bot off")
	v = _vital_email(em_bot)
	v["hp"] = int(v.get("max_hp", 100))
	var hasil_off: Dictionary = _vital_terapkan_kerosakan(900001, em_bot, v, {"jumlah": 5.0})
	_semak(not hasil_off.is_empty() and int(v["hp"]) < int(v["max_hp"]),
		"S12: selepas debug off bot kembali jadi pemain biasa (boleh damage)")
	var alat_sebelum := int((_klien[900001]["tool_weapon_dura"] as Dictionary)["left_hand"])
	_dur_turun_alat_klien(900001, "left_hand", 2)
	_semak(int((_klien[900001]["tool_weapon_dura"] as Dictionary)["left_hand"]) < alat_sebelum,
		"S13: selepas debug off durability bot kembali turun")

	# Semakan jarak sentuh server untuk mining NPC.
	var met := Node2D.new()
	var poly := CollisionPolygon2D.new()
	poly.polygon = PackedVector2Array([Vector2(-10, -10), Vector2(10, -10), Vector2(10, 10), Vector2(-10, 10)])
	met.add_child(poly)
	add_child(met)
	_klien[900001]["pos"] = Vector2(100.0, 0.0)
	_semak(not _bot_dalam_jidar_lombong(900001, met), "S14: NPC jauh ditolak (anti ghost mine)")
	_klien[900001]["pos"] = Vector2(12.0, 0.0)
	_semak(_bot_dalam_jidar_lombong(900001, met), "S15: NPC dalam jarak sentuh diterima")
	_klien[1]["pos"] = Vector2(500.0, 0.0)
	_semak(_bot_dalam_jidar_lombong(1, met), "S16: pemain biasa tidak disekat semakan NPC")
	met.queue_free()

	# Bot Path: default off kekal sehingga klien pemain hidupkan.
	_klien[900001]["pos"] = Vector2.ZERO
	_ws_player.dihantar.clear()
	_semak(not _debug_bot_path_global, "S16b: Bot Path kekal off sebelum ditogol klien")
	_debug_kemas_path_aktif()
	_semak(_debug_bot_path_global, "S16c: Bot Path on bila klien hidupkan")
	var data_path := {
		"fasa": "CROSS", "fasa_bot": "storage",
		"waypoint": [[1.0, 2.0], [3.0, 4.0]],
		"sel": [[1.0, 2.0]],
		"pintu": {"luar": [0.0, 0.0], "tengah": [1.0, 1.0], "dalam": [2.0, 2.0]},
	}
	_debug_terima_bot_path(900001, data_path)
	var bp := _mesej_terakhir("bot_path")
	var bp_data: Dictionary = bp.get("data", {})
	_semak(not bp.is_empty() and str(bp_data.get("fasa", "")) == "CROSS"
		and (bp_data.get("waypoint", []) as Array).size() == 2
		and (bp_data.get("pintu", {}) as Dictionary).has("tengah"),
		"S17: server teruskan Bot Path NPC ke klien pemain")
	# Pemain biasa bukan bot tidak boleh menghantar bot_path.
	_ws_player.dihantar.clear()
	_debug_terima_bot_path(1, data_path)
	_semak(_mesej_terakhir("bot_path").is_empty(), "S18: bukan bot tidak boleh hantar Bot Path")
	# Sanitasi nilai tidak sah / had saiz.
	var kotor := {"fasa": "A".repeat(80), "waypoint": [], "sel": [], "pintu": {}}
	for i in 200:
		kotor["waypoint"].append([float(i), float(i)])
	kotor["waypoint"].append([INF, 0.0])
	kotor["waypoint"].append(["x", 1.0])
	kotor["pintu"]["luar"] = [NAN, 1.0]
	var bersih: Dictionary = _debug_sanit_bot_path(kotor)
	_semak((bersih.get("waypoint", []) as Array).size() <= 96
		and str(bersih.get("fasa", "")).length() <= 32
		and not (bersih.get("pintu", {}) as Dictionary).has("luar"),
		"S19: sanitasi Bot Path had saiz dan nilai sah")
	# Toggle Bot Path off: tiada forwarding.
	_klien[1]["bot_path"] = false
	_debug_kemas_path_aktif()
	_semak(not _debug_bot_path_global, "S20: Bot Path off menghentikan hantaran bot")
	_ws_player.dihantar.clear()
	_debug_terima_bot_path(900001, data_path)
	_semak(_mesej_terakhir("bot_path").is_empty(), "S21: bila off tiada data Bot Path dihantar")
	_klien[1]["bot_path"] = true
	_debug_kemas_path_aktif()
	_semak(_debug_bot_path_global, "S22: Bot Path on semula")

	# Teleport bot.
	_klien[900001]["pos"] = Vector2.ZERO
	_semak(_debug_teleport_bot(Vector2(12.0, 34.0), "base")
		and (_klien[900001]["pos"] as Vector2).distance_to(Vector2(12.0, 34.0)) <= 0.01
		and str(_klien[900001].get("state", "")) == "base",
		"S23: teleport bot kemas kini posisi ujian di server")

	# Bot WS sebenar (email bot@shootingstar.test): dikenal pasti, menerima teleport.
	_klien.erase(900001)
	_npc_id = 0
	var ws_bot := WS_Palsu.new()
	_klien[555] = {
		"jenis_sambungan": "ws", "ws": ws_bot, "enet_id": 0,
		"siap": true, "putus": false, "pos_dihantar": true,
		"email": "bot@shootingstar.test", "nama": "PesaTheBot",
		"bot_path": true, "debug_bot": false, "pos": Vector2.ZERO,
		"dalam_kapal": false, "state": "angkasa", "lokasi": Vector2.ZERO,
	}
	_semak(_klien_ialah_bot(555) and _debug_id_bot() == 555,
		"S24: bot WS PesaTheBot dikenal pasti walaupun tiada NPC host")
	ws_bot.dihantar.clear()
	var tp_ok: bool = _debug_teleport_bot(Vector2(77.0, 88.0), "angkasa")
	var mesej_tp := {}
	for i in range(ws_bot.dihantar.size() - 1, -1, -1):
		var md = JSON.parse_string(str(ws_bot.dihantar[i]))
		if typeof(md) == TYPE_DICTIONARY and str((md as Dictionary).get("type", "")) == "debug_teleport_bot":
			mesej_tp = md as Dictionary
			break
	_semak(tp_ok and (_klien[555]["pos"] as Vector2).distance_to(Vector2(77.0, 88.0)) <= 0.01
		and not mesej_tp.is_empty()
		and absf(float(mesej_tp.get("x", 0.0)) - 77.0) <= 0.01
		and absf(float(mesej_tp.get("y", 0.0)) - 88.0) <= 0.01,
		"S25: bot WS dapat mesej teleport dan rekod klien dikemas kini")
	# NPC dengan id bukan 900001 dan dihidupkan kemudian tetap dijumpai.
	_klien.erase(555)
	var npc_lambat := WS_Palsu.new()
	_klien[777] = {
		"jenis_sambungan": "ws", "ws": null, "enet_id": 0,
		"siap": true, "putus": false, "pos_dihantar": true,
		"email": "pemain2@shootingstar.test", "nama": "Pemain2",
		"bot_path": true, "debug_bot": false, "pos": Vector2.ZERO,
		"dalam_kapal": false, "state": "angkasa",
	}
	_klien[31002] = {
		"jenis_sambungan": "npc", "ws": null, "enet_id": 0,
		"siap": true, "putus": false, "pos_dihantar": true,
		"email": "npc.pesa@shootingstar.test", "nama": "PesaTheBot",
		"bot_path": true, "debug_bot": false, "pos": Vector2.ZERO,
		"dalam_kapal": false, "state": "angkasa",
	}
	_semak(_debug_id_bot() == 31002,
		"S26: _debug_id_bot jumpa NPC id 31002 (bukan 900001) yang dihidupkan kemudian")
	_klien.erase(777)
	_klien.erase(31002)

	# S27-S29: modul paksa debug + sanitasi lanjutan panel/grid.
	var kotor2 := {
		"fasa": "GRID",
		"fasa_bot": "mine",
		"modul": "mine",
		"modul_paksa": "auto",
		"target": "Meteorit #12",
		"bot": "PesaTheBot",
		"pintu_arah": "DALAM > TENGAH > LUAR",
		"pos": [12.5, 34.5],
		"vital": {"hp": 80, "max_hp": 100, "energy": 50.0, "max_energy": 100.0, "hunger": 70.0, "max_hunger": 100.0, "thirsty": 60.0, "max_thirsty": 100.0, "oxygen": 90.0, "max_oxygen": 100.0, "tool": 40, "tool_max": 100, "tool_nama": "item_0045"},
		"grid": {"cx": 10, "cy": -20, "r": 99, "tile": 999.0, "rows": ["0123456.!x" + "0".repeat(100)]},
		"waypoint": [[1.0, 2.0]],
	}
	var bersih2: Dictionary = _debug_sanit_bot_path(kotor2)
	var g2: Dictionary = bersih2.get("grid", {})
	var rows2: Array = g2.get("rows", [])
	var saiz_row_ok := rows2.size() <= 49
	for rw in rows2:
		if str(rw).length() > 49:
			saiz_row_ok = false
		for ch in str(rw):
			if not "0123456.".contains(ch):
				saiz_row_ok = false
	_semak(int(g2.get("r", -1)) <= 24 and saiz_row_ok
		and str(bersih2.get("modul", "")) == "mine"
		and str(bersih2.get("target", "")) == "Meteorit #12"
		and (bersih2.get("vital", {}) as Dictionary).get("hp", -1) == 80
		and float(g2.get("tile", 999.0)) <= 64.0,
		"S27: sanitasi panel, vital dan grid saiz terhad (r<=24, baris<=49)")
	var ws_bot2 := WS_Palsu.new()
	_klien[556] = {
		"jenis_sambungan": "ws", "ws": ws_bot2, "enet_id": 0,
		"siap": true, "putus": false, "pos_dihantar": true,
		"email": "bot@shootingstar.test", "nama": "PesaTheBot",
		"bot_path": true, "debug_bot": false, "pos": Vector2.ZERO,
		"dalam_kapal": false, "state": "angkasa", "lokasi": Vector2.ZERO,
	}
	_ws_player.dihantar.clear()
	ws_bot2.dihantar.clear()
	_mesej_masuk(1, JSON.stringify({"type": "debug_set", "bot_debug": true}))
	_mesej_masuk(1, JSON.stringify({"type": "debug_set", "bot_modul": "energi"}))
	var st_m := _mesej_terakhir("debug_state")
	var modul_bot := {}
	for i in range(ws_bot2.dihantar.size() - 1, -1, -1):
		var md = JSON.parse_string(str(ws_bot2.dihantar[i]))
		if typeof(md) == TYPE_DICTIONARY and str((md as Dictionary).get("type", "")) == "debug_modul_set":
			modul_bot = md
			break
	_mesej_masuk(1, JSON.stringify({"type": "debug_minta"}))
	var st_minta := _mesej_terakhir("debug_state")
	_semak(str(modul_bot.get("modul", "")) == "energi"
		and str(st_minta.get("bot_modul", "")) == "energi",
		"S28: pilihan modul debug dihantar ke bot WS dan debug_minta")
	ws_bot2.dihantar.clear()
	_ws_player.dihantar.clear()
	_mesej_masuk(1, JSON.stringify({"type": "debug_set", "bot_debug": false}))
	var auto_bot := false
	for i in range(ws_bot2.dihantar.size() - 1, -1, -1):
		var md2 = JSON.parse_string(str(ws_bot2.dihantar[i]))
		if typeof(md2) == TYPE_DICTIONARY and str((md2 as Dictionary).get("type", "")) == "debug_modul_set" and str((md2 as Dictionary).get("modul", "")) == "auto":
			auto_bot = true
			break
	var st_off := _mesej_terakhir("debug_state")
	_semak(auto_bot and _debug_modul_aktif == "auto" and str(st_off.get("bot_modul", "")) == "auto",
		"S29: Bot Debug OFF pulihkan modul Auto")
	_klien.erase(556)
	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
