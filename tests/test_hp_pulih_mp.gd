extends Node2D

## Ujian regresi HP: HP mesti turun bila diserang dan tidak pulih sendiri
## tanpa syarat. Auto-pulih ikut peraturan sama SP/MP:
## - Toughness Rest Regen level 1 = 0 HP/s (nilai, bukan darab 1.0).
## - 30 Hunger -> 1 HP dalam 5 saat; Hunger < 30 tanpa progres berhenti.
## - Tiada HP Pill/Protein Drink dalam beg = tiada auto-pulih segera.

const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")
const SkillRef := preload("res://scene/Skill/Skill.gd")

class WsUji extends RefCounted:
	var mesej: Array = []
	func get_ready_state() -> int:
		return WebSocketPeer.STATE_OPEN
	func send_text(teks: String) -> int:
		var data = JSON.parse_string(teks)
		if typeof(data) == TYPE_DICTIONARY:
			mesej.append(data)
		return OK

var lulus: bool = true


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


func _uji_sp() -> void:
	SkillManager.reset()
	var inv = get_node_or_null("/root/InventoryManager")
	var simpan_inv: Array = inv.senarai_barang.duplicate(true) if inv != null else []
	if inv != null:
		inv.senarai_barang = []
	var pemain: Node = load("res://scene/astro/astro2.tscn").instantiate()
	add_child(pemain)
	await _tunggu(100)
	var hc = pemain.get_node_or_null("HealthComponent")
	var sp = pemain.get_node_or_null("StatusPemain")
	_semak(hc != null and sp != null, "SP0: HealthComponent dan StatusPemain wujud")
	if hc == null or sp == null:
		return
	sp.set("rangkaian", false)
	hc.set("rangkaian", false)
	hc.set("is_dead", false)
	hc.set("hp", 8)
	sp.set("hunger", 20.0)
	sp.set("thirsty", 80.0)
	sp.set("_progres_hp", 0.0)
	sp.set("_progres_regen_skill", 0.0)
	hc.set("_baki_cooldown_pulih", 0.0)
	await _tunggu(60)
	hc.call("take_damage", 2.0, true)
	_semak(int(hc.get("hp")) == 6, "SP1: serangan tolak HP 8->6")
	await _tunggu(1200)
	_semak(int(hc.get("hp")) == 6,
		"SP2: HP kekal 6 selepas 1.2 s (Hunger 20, tiada item, Toughness L1)")
	# 30 Hunger -> 1 HP dalam 5 saat (kadar 6 Hunger/s).
	hc.set("hp", 8)
	sp.set("hunger", 30.0)
	sp.set("thirsty", 80.0)
	sp.set("_progres_hp", 0.0)
	sp.set("_progres_regen_skill", 0.0)
	await _tunggu(5200)
	_semak(int(hc.get("hp")) == 9,
		"SP3: Hunger 30 tukar 1 HP dalam 5 s (hp=%d)" % int(hc.get("hp")))
	# Hunger bawah 30 tanpa progres tidak memulihkan HP.
	hc.set("hp", 8)
	sp.set("hunger", 29.0)
	sp.set("_progres_hp", 0.0)
	await _tunggu(1200)
	_semak(int(hc.get("hp")) == 8,
		"SP4: Hunger 29 tidak memulihkan HP (hp=%d)" % int(hc.get("hp")))
	if inv != null:
		inv.senarai_barang = simpan_inv
	pemain.queue_free()
	await get_tree().process_frame


func _uji_mp() -> void:
	var srv = load("res://server/server.gd").new()
	var email := "hp.mp@shootingstar.test"
	var ws := WsUji.new()
	var klien := {
		"jenis_sambungan": "ws", "ws": ws, "enet_id": 0,
		"pos": Vector2.ZERO, "pos_dihantar": false, "lokasi": Vector2.ZERO,
		"nama": "HpMp", "state": "base", "rot": 0.0, "rot_visual": 0.0,
		"bergerak": false, "siap": true, "putus": false, "putus_masa": 0,
		"email": email, "masa_mula": Time.get_ticks_msec(),
		"masa_aktiviti": Time.get_ticks_msec(), "menunggu_pong": false,
		"lombong": {}, "vital_masa": 0, "drone": -1, "drone_cooldown": 0.0,
		"dalam_kapal": false, "jantina": "lelaki", "kepala": 87,
		"aurora": 0, "peralatan": {}, "peralatan_dura": {},
		"tool_weapon": {}, "tool_weapon_dura": {}, "equip_rev": 0,
		"mayat_id": 0, "mayat_masa": 0.0, "sarang_id": 0, "sarang_masa": 0.0,
		"ship_cooldown": 0.0, "kapal_id": 0,
	}
	srv._klien = {1: klien}
	srv._inventori_klien = {email: []}
	srv._vital_klien = {email: srv.call("_vital_lalai")}
	srv._lokasi_klien = {}
	srv._karakter_klien = {email: {"skill": SkillRef.lalai()}}
	var v: Dictionary = srv._vital_klien[email]
	v["hunger"] = 20.0
	v["thirsty"] = 80.0
	srv.call("_on_proksi_kerosakan", 2.0, 1)
	_semak(int(v.get("hp", -1)) == 8, "MP1: serangan mob tolak HP 10->8 di server")
	srv.call("_tick_vital", 1.2)
	_semak(int(v.get("hp", -1)) == 8,
		"MP2: HP kekal 8 selepas tick 1.2 s (Hunger 20, tiada item, Toughness L1)")
	# 30 Hunger -> 1 HP dalam 5 saat.
	v["hp"] = 8
	v["hunger"] = 30.0
	v["progres_hp"] = 0.0
	v["progres_regen_skill"] = 0.0
	srv.call("_tick_vital", 5.1)
	_semak(int(v.get("hp", -1)) == 9,
		"MP3: Hunger 30 tukar 1 HP dalam 5 s (hp=%d)" % int(v.get("hp", -1)))
	# Hunger bawah 30 tanpa progres berhenti.
	v["hp"] = 8
	v["hunger"] = 29.0
	v["progres_hp"] = 0.0
	srv.call("_tick_vital", 1.2)
	_semak(int(v.get("hp", -1)) == 8,
		"MP4: Hunger 29 tidak memulihkan HP (hp=%d)" % int(v.get("hp", -1)))
	# Skill Rest Regen level 2 = 0.05 HP/s, bukan 1.05 HP/s.
	var skill2: Dictionary = SkillRef.lalai()
	(skill2["skills"]["toughness"] as Dictionary)["level"] = 2
	srv._karakter_klien = {email: {"skill": skill2}}
	v["max_hp"] = 12
	v["hp"] = 8
	v["hunger"] = 20.0
	v["progres_hp"] = 0.0
	v["progres_regen_skill"] = 0.0
	srv.call("_tick_vital", 1.2)
	_semak(int(v.get("hp", -1)) == 8,
		"MP5: Toughness L2 regen 0.05 HP/s tidak naik dalam 1.2 s (hp=%d)" % int(v.get("hp", -1)))
	srv.free()


func _jalan() -> void:
	await _uji_sp()
	await _uji_mp()
	print("HASIL: " + ("LULUS" if lulus else "GAGAL"))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
