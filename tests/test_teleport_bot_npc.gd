extends "res://server/server.gd"

## Ujian integrasi headless dengan NPC hidup (jalankan dengan --npc=1).
## Hantar mesej debug_teleport_bot melalui _mesej_masuk seperti klien pemain:
## sahkan pos NPC host, rekod klien dan snapshot world berubah serta-merta,
## bot mula bergerak dari pos baru, dan To Me ke posisi pemain berfungsi.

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
var _ws: WS_Palsu = WS_Palsu.new()

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _ready() -> void:
	super._ready()
	call_deferred("_jalan")

func _world_dengan_bot(pos_sasaran: Vector2) -> Dictionary:
	for i in range(_ws.dihantar.size() - 1, -1, -1):
		var d = JSON.parse_string(str(_ws.dihantar[i]))
		if typeof(d) != TYPE_DICTIONARY or str((d as Dictionary).get("type", "")) != "world":
			continue
		var pl = (d as Dictionary).get("players", {})
		if typeof(pl) != TYPE_DICTIONARY or not (pl as Dictionary).has(str(_npc_id)):
			continue
		var p = (pl as Dictionary)[str(_npc_id)]
		if typeof(p) != TYPE_DICTIONARY:
			continue
		var pp := Vector2(float(p.get("x", 0.0)), float(p.get("y", 0.0)))
		if pp.distance_to(pos_sasaran) <= 2.0:
			return p as Dictionary
	return {}

func _tunggu_world(pos_sasaran: Vector2, masa_ms: int = 1500) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < masa_ms:
		var p := _world_dengan_bot(pos_sasaran)
		if not p.is_empty():
			return p
		await get_tree().process_frame
	return {}

func _jalan() -> void:
	var t0 := Time.get_ticks_msec()
	while (_npc_host == null or not is_instance_valid(_npc_host) or _npc_id <= 0) and Time.get_ticks_msec() - t0 < 5000:
		await get_tree().process_frame
	if _npc_host == null or not is_instance_valid(_npc_host):
		_semak(false, "T0: NPC host hidup dengan --npc=1")
		print("LULUS=", lulus)
		get_tree().quit(1)
		return
	_semak(true, "T0: NPC host hidup dengan --npc=1 id=%d" % _npc_id)
	var bot_host = _npc_host.get_node_or_null("BotPesa")
	var pemain_npc: Node2D = _npc_host.call("pemain_npc")
	_semak(pemain_npc != null and bot_host != null, "T0b: NPC host ada pemain dan bot")
	if pemain_npc == null or bot_host == null:
		print("LULUS=", lulus)
		get_tree().quit(1)
		return

	# Klien pemain palsu (siap) untuk menerima snapshot world.
	var pid := _cipta_klien("uji", _ws, 0)
	_klien[pid]["siap"] = true
	_klien[pid]["email"] = "pemain_uji@shootingstar.test"
	_klien[pid]["nama"] = "PemainUji"
	_klien[pid]["bot_path"] = true
	_klien[pid]["pos"] = Vector2(144.0, 20.0)
	_klien[pid]["lokasi"] = Vector2(144.0, 20.0)
	_klien[pid]["pos_dihantar"] = true
	_klien[pid]["state"] = "angkasa"

	# Bot Debug ON melalui mesej sebenar.
	_mesej_masuk(pid, JSON.stringify({"type": "debug_set", "bot_debug": true}))
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(bool(_debug_bot_aktif) and bool(bot_host.get("debug_bot")),
		"T1: Bot Debug ON sampai ke NPC host")
	# Guard mine tidak boleh menyekat state mine dalam mod debug bot.
	var gs: Dictionary = bot_host.get("_guard_sekat")
	gs["mine"] = Time.get_ticks_msec() + 60000
	var pilih: String = str(bot_host.call("_pilih_state"))
	_semak(pilih == "mine", "T2: debug bot abaikan guard mine (_pilih_state=%s)" % pilih)

	# Teleport ke koordinat ujian.
	var pos1 := Vector2(144.0, 60.0)
	_ws.dihantar.clear()
	_mesej_masuk(pid, JSON.stringify({"type": "debug_teleport_bot", "x": pos1.x, "y": pos1.y, "state": "auto"}))
	_semak(pemain_npc.global_position.distance_to(pos1) <= 1.0,
		"T3: NPC host serta-merta di pos teleport (%.1f, %.1f)" % [pemain_npc.global_position.x, pemain_npc.global_position.y])
	var rekod: Dictionary = _klien[_npc_id]
	_semak((rekod.get("pos", Vector2.ZERO) as Vector2).distance_to(pos1) <= 1.0,
		"T4: rekod klien server pos baru")
	var wp := await _tunggu_world(pos1)
	_semak(not wp.is_empty() and bool(wp.get("snap", false)),
		"T5: snapshot world bawa pos baru + snap")
	var t_move := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_move < 3000 and pemain_npc.global_position.distance_to(pos1) < 8.0:
		await get_tree().physics_frame
	var gerak1 := pemain_npc.global_position.distance_to(pos1)
	_semak(gerak1 >= 8.0, "T6: bot bergerak dari pos baru (gerak %.1f px)" % gerak1)

	# To Me: hantar posisi pemain sebagai sasaran teleport.
	var pos_pemain := Vector2(120.0, 80.0)
	_klien[pid]["pos"] = pos_pemain
	_klien[pid]["lokasi"] = pos_pemain
	_klien[pid]["state"] = "angkasa"
	_klien[pid]["pos_dihantar"] = true
	_ws.dihantar.clear()
	_mesej_masuk(pid, JSON.stringify({"type": "debug_teleport_bot", "x": pos_pemain.x, "y": pos_pemain.y, "state": "auto"}))
	_semak(pemain_npc.global_position.distance_to(pos_pemain) <= 1.0,
		"T7: To Me pindah bot ke posisi pemain (%.1f, %.1f)" % [pemain_npc.global_position.x, pemain_npc.global_position.y])
	var rekod2: Dictionary = _klien[_npc_id]
	_semak((rekod2.get("pos", Vector2.ZERO) as Vector2).distance_to(pos_pemain) <= 1.0,
		"T8: To Me rekod klien pos pemain")
	var wp2 := await _tunggu_world(pos_pemain)
	_semak(not wp2.is_empty(), "T9: To Me snapshot world bawa pos pemain")
	var t_move2 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_move2 < 3000 and pemain_npc.global_position.distance_to(pos_pemain) < 8.0:
		await get_tree().physics_frame
	var gerak2 := pemain_npc.global_position.distance_to(pos_pemain)
	_semak(gerak2 >= 8.0, "T10: bot bergerak selepas To Me (gerak %.1f px)" % gerak2)

	_klien.erase(pid)
	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
