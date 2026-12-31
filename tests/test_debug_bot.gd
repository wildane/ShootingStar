extends Node

## Ujian ciri debug paparan: DebugPanel default Bot Path on, toggle off/on,
## BotPathOverlay simpan/bersih data ikut toggle, dan BotDebug default off.
## Tiada sambungan rangkaian sebenar digunakan.

const DebugPanelRef := preload("res://scene/ui/DebugPanel.gd")
const OverlayRef := preload("res://scene/level_3/BotPathOverlay.gd")
const NpcPesaRef := preload("res://npc/NpcPesa.gd")

var lulus := true

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _ready() -> void:
	call_deferred("_jalan")

func _jalan() -> void:
	await get_tree().process_frame
	NetworkManager.bot_path_aktif = true
	NetworkManager.bot_debug_aktif = false
	NetworkManager.bot_path_terakhir = {}

	var panel := DebugPanelRef.new()
	add_child(panel)
	await get_tree().process_frame
	_semak(NetworkManager.bot_path_aktif, "D1: Bot Path default on")
	_semak(panel.butang_path.text == "On", "D2: butang Bot Path papar On")
	_semak(not NetworkManager.bot_debug_aktif and panel.butang_debug_bot.text == "Off",
		"D3: Bot Debug default off")

	var overlay := OverlayRef.new()
	add_child(overlay)
	await get_tree().process_frame
	var contoh := {
		"fasa": "CROSS", "fasa_bot": "storage",
		"waypoint": [[0.0, 0.0], [16.0, 0.0]],
		"sel": [[0.0, 0.0], [16.0, 0.0]],
		"pintu": {"luar": [0.0, 0.0], "tengah": [16.0, 0.0], "dalam": [32.0, 0.0]},
	}
	NetworkManager.bot_path_terakhir = contoh
	NetworkManager.bot_path_update.emit(contoh)
	await get_tree().process_frame
	_semak(not overlay._data.is_empty(), "D4: overlay terima data Bot Path bila on")

	panel._tekan_bot_path()
	await get_tree().process_frame
	_semak(not NetworkManager.bot_path_aktif and panel.butang_path.text == "Off",
		"D5: toggle Bot Path off")
	_semak(NetworkManager.bot_path_terakhir.is_empty() and overlay._data.is_empty(),
		"D6: bila off tiada data disimpan/dilukis")
	NetworkManager.bot_path_update.emit(contoh)
	await get_tree().process_frame
	_semak(overlay._data.is_empty(), "D7: data masuk diabaikan bila off")

	panel._tekan_bot_path()
	await get_tree().process_frame
	_semak(NetworkManager.bot_path_aktif and panel.butang_path.text == "On",
		"D8: toggle Bot Path on semula")
	NetworkManager.bot_path_update.emit(contoh)
	await get_tree().process_frame
	_semak((overlay._data.get("fasa", "") as String) == "CROSS"
		and (overlay._data.get("waypoint", []) as Array).size() == 2,
		"D9: data dilukis semula bila on")

	panel._tekan_bot_debug()
	await get_tree().process_frame
	_semak(NetworkManager.bot_debug_aktif and panel.butang_debug_bot.text == "On",
		"D10: toggle Bot Debug on")
	panel._tekan_bot_debug()
	await get_tree().process_frame
	_semak(not NetworkManager.bot_debug_aktif and panel.butang_debug_bot.text == "Off",
		"D11: toggle Bot Debug off semula")
	_semak(NetworkManager.has_method("hantar_teleport_bot")
		and NetworkManager.has_method("set_bot_path")
		and NetworkManager.has_method("set_bot_debug"),
		"D12: API debug NetworkManager lengkap")

	# Mod debug bot pada NPC tempatan (Health/Energy/StatusPemain + teleport).
	var dunia := Node2D.new()
	add_child(dunia)
	var npc = NpcPesaRef.new()
	npc.name = "NpcUji"
	dunia.add_child(npc)
	var bot_node = npc.get_node_or_null("BotPesa")
	if bot_node != null:
		bot_node.queue_free()
	await get_tree().process_frame
	var pemain = npc.pemain_npc()
	_semak(pemain != null and is_instance_valid(pemain), "D13: NPC tempatan ada pemain astro")
	if pemain != null:
		var hc = pemain.get_node_or_null("HealthComponent")
		var ec = pemain.get_node_or_null("EnergyComponent")
		var sp = pemain.get_node_or_null("StatusPemain")
		var hp0 := int(hc.get("hp")) if hc != null else 0
		var mask0 := int(pemain.collision_mask)
		npc.set_debug_bot(true)
		_semak(hc != null and bool(hc.get("kebal")), "D14: debug bot on buat NPC kebal")
		_semak(ec != null and bool(ec.get("tenaga_beku")), "D15: debug bot on bekukan tenaga")
		_semak(sp != null and not sp.is_processing(), "D16: debug bot on hentikan simpanan hunger/thirsty/oxygen")
		if hc != null:
			hc.call("take_damage", 50.0)
			_semak(int(hc.get("hp")) == hp0, "D17: NPC kebal tiada HP turun")
		_semak(int(pemain.collision_mask) == mask0 and mask0 != 0,
			"D18: collision dinding NPC kekal semasa debug")
		npc.debug_teleport(Vector2(123.0, 45.0), "base")
		_semak(pemain.global_position.distance_to(Vector2(123.0, 45.0)) <= 0.01
			and npc.npc_nama_state() == "BaseState",
			"D19: teleport NPC ke titik ujian dan state base")
		npc.set_debug_bot(false)
		_semak(hc != null and not bool(hc.get("kebal"))
			and ec != null and not bool(ec.get("tenaga_beku"))
			and sp != null and sp.is_processing(),
			"D20: debug bot off pulangkan NPC jadi pemain biasa")
	dunia.queue_free()
	await get_tree().process_frame
	panel.queue_free()
	overlay.queue_free()
	await get_tree().process_frame
	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
