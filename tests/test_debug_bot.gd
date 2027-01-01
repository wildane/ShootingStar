extends Node

## Ujian ciri debug paparan: DebugPanel default Bot Path off, toggle on/off,
## BotPathOverlay simpan/bersih data ikut toggle, dan BotDebug default on.
## Tiada sambungan rangkaian sebenar digunakan.

const DebugPanelRef := preload("res://scene/ui/DebugPanel.gd")
const OverlayRef := preload("res://scene/level_3/BotPathOverlay.gd")
const NpcPesaRef := preload("res://npc/NpcPesa.gd")
const BotMainRef := preload("res://bot/bot_main.gd")
const BotNavLombongRef := preload("res://bot/lombong/BotNavLombong.gd")
const BotNavAsteroidRef := preload("res://bot/asteroid/BotNavAsteroid.gd")

class InputUji extends RefCounted:
	var kunci_terakhir: Array = []
	func tekan_wasd(k):
		kunci_terakhir = k
	func lepas_semua_wasd() -> void:
		pass
	func kunci_arah_lapan(_a: Vector2) -> Array:
		return []
	func kunci_untuk_arah(_a: Vector2) -> Array:
		return []

class BotNavUji extends Node:
	const JEJARI_LALUAN := 18.0
	const MASK_HALANGAN := 2 | 4 | 8 | 16 | 128
	const HAD_GRID := 1600
	const JARAK_SAMPAI := 3.0
	var _pemain: Node2D = null
	var _level: Node = null
	var _gate = null
	var bot_pulih = null
	var bot_input_lombong = InputUji.new()
	var bot_input_asteroid = InputUji.new()
	var nav_rujuk: Dictionary = {}
	var laporan: Array = []
	func _log(_teks: String) -> void:
		pass
	func _di_base() -> bool:
		return false
	func tenaga() -> float:
		return 100.0
	func kamus_meteorit() -> Dictionary:
		return {}
	func lapor_debug_path(sumber: String = "") -> void:
		var rekod := {"sumber": sumber, "wp": 0, "fasa": ""}
		var nav = nav_rujuk.get(sumber, null)
		if nav != null and nav.has_method("debug_snapshot"):
			var snap = nav.call("debug_snapshot")
			if snap is Dictionary:
				rekod["wp"] = (snap.get("waypoint", []) as Array).size()
				rekod["fasa"] = str(snap.get("fasa", ""))
		laporan.append(rekod)

class GridUji extends Node:
	var laluan: PackedVector2Array = PackedVector2Array()
	func versi_dinamik() -> int:
		return 1
	func cari_laluan(_a: Vector2, _b: Vector2) -> PackedVector2Array:
		return laluan
	func tersekat_titik(_p: Vector2) -> bool:
		return false
	func _dalam_asteroid(_p: Vector2) -> bool:
		return true

class HostUji extends Node:
	var dihantar: Array = []
	func hantar_debug_path(data: Dictionary) -> void:
		dihantar.append(data.duplicate(true))

var lulus := true

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _ready() -> void:
	call_deferred("_jalan")

func _jalan() -> void:
	await get_tree().process_frame
	NetworkManager.bot_path_terakhir = {}

	var panel := DebugPanelRef.new()
	add_child(panel)
	await get_tree().process_frame
	_semak(not NetworkManager.bot_path_aktif, "D1: Bot Path default off")
	_semak(panel.butang_path.text == "Off", "D2: butang Bot Path papar Off")
	_semak(NetworkManager.bot_debug_aktif and panel.butang_debug_bot.text == "On",
		"D3: Bot Debug default on")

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
	_semak(overlay._data.is_empty() and not overlay.hud_panel.visible,
		"D4: overlay abaikan data Bot Path bila default off")

	panel._tekan_bot_path()
	await get_tree().process_frame
	_semak(NetworkManager.bot_path_aktif and panel.butang_path.text == "On",
		"D4b: toggle Bot Path on dari menu")
	NetworkManager.bot_path_update.emit(contoh)
	await get_tree().process_frame
	_semak(not overlay._data.is_empty(), "D4c: overlay terima data Bot Path bila on")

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
	await get_tree().process_frame
	_semak(NetworkManager.bot_path_aktif and panel.butang_path.text == "On",
		"D8b: Bot Path kekal on sehingga ditukar")
	NetworkManager.bot_path_update.emit(contoh)
	await get_tree().process_frame
	_semak((overlay._data.get("fasa", "") as String) == "CROSS"
		and (overlay._data.get("waypoint", []) as Array).size() == 2,
		"D9: data dilukis semula bila on")

	panel._tekan_bot_debug()
	await get_tree().process_frame
	_semak(not NetworkManager.bot_debug_aktif and panel.butang_debug_bot.text == "Off",
		"D10: toggle Bot Debug off")
	await get_tree().process_frame
	_semak(not NetworkManager.bot_debug_aktif and panel.butang_debug_bot.text == "Off",
		"D10b: Bot Debug kekal off sehingga ditukar semula")
	panel._tekan_bot_debug()
	await get_tree().process_frame
	_semak(NetworkManager.bot_debug_aktif and panel.butang_debug_bot.text == "On",
		"D11: toggle Bot Debug on semula")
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

	# D21-D26: debug path dari navigasi lombong dan asteroid (bukan storage).
	var bot_uji := BotNavUji.new()
	add_child(bot_uji)
	var nav_lombong = BotNavLombongRef.new(bot_uji)
	bot_uji.nav_rujuk["lombong"] = nav_lombong
	var path_l: Array = nav_lombong.astar_path(Vector2(8.0, 8.0), Vector2(72.0, 8.0), 16, false)
	var snap_l: Dictionary = nav_lombong.debug_snapshot()
	_semak(not path_l.is_empty() and (snap_l.get("waypoint", []) as Array).size() == path_l.size()
		and str(snap_l.get("fasa", "")) == "ASTAR",
		"D21: A* nav lombong rekod waypoint debug")
	var pemain_uji := Node2D.new()
	bot_uji.add_child(pemain_uji)
	bot_uji._pemain = pemain_uji
	pemain_uji.global_position = Vector2.ZERO
	var ok_l: bool = await nav_lombong.jalan_ke(Vector2.ZERO, 4.0, 0.5, "dekat")
	var ada_terus := false
	var ada_clear := false
	for r in bot_uji.laporan:
		if str(r.get("sumber", "")) == "lombong" and int(r.get("wp", 0)) == 2:
			ada_terus = true
	var lap_akhir: Dictionary = bot_uji.laporan[bot_uji.laporan.size() - 1] if not bot_uji.laporan.is_empty() else {}
	ada_clear = str(lap_akhir.get("sumber", "")) == "lombong" and int(lap_akhir.get("wp", 0)) == 0
	_semak(ok_l and ada_terus and ada_clear,
		"D22: jalan_ke lombong rekod waypoint dan clear bila sampai")
	bot_uji.laporan.clear()
	pemain_uji.global_position = Vector2.ZERO
	await nav_lombong.jalan_grid(Vector2(40.0, 0.0), 4.0, 0.05, "grid lombong")
	var ada_grid_l := false
	for r in bot_uji.laporan:
		if str(r.get("sumber", "")) == "lombong" and int(r.get("wp", 0)) >= 2 and str(r.get("fasa", "")) == "GRID":
			ada_grid_l = true
	var lap_akhir2: Dictionary = bot_uji.laporan[bot_uji.laporan.size() - 1] if not bot_uji.laporan.is_empty() else {}
	_semak(ada_grid_l and int(lap_akhir2.get("wp", -1)) == 0,
		"D23: jalan_grid lombong rekod laluan A* dan clear selepas tamat")
	# Nav asteroid: laluan dari GridNavigasi direkod sebagai sumber "asteroid".
	var grid_uji := GridUji.new()
	grid_uji.name = "GridUjiDebug"
	grid_uji.add_to_group("GridNavigasi")
	add_child(grid_uji)
	grid_uji.laluan = PackedVector2Array([Vector2(2.0, 0.0)])
	var nav_ast = BotNavAsteroidRef.new(bot_uji)
	bot_uji.nav_rujuk["asteroid"] = nav_ast
	bot_uji.laporan.clear()
	pemain_uji.global_position = Vector2.ZERO
	await nav_ast.jalan_grid(Vector2(100.0, 0.0), 5.0, 0.2, "asteroid uji")
	var ada_ast := false
	var clear_ast := false
	for r in bot_uji.laporan:
		if str(r.get("sumber", "")) == "asteroid" and int(r.get("wp", 0)) == 1 and str(r.get("fasa", "")) == "GRID":
			ada_ast = true
	var lap_ast: Dictionary = bot_uji.laporan[bot_uji.laporan.size() - 1] if not bot_uji.laporan.is_empty() else {}
	clear_ast = str(lap_ast.get("sumber", "")) == "asteroid" and int(lap_ast.get("wp", 0)) == 0
	_semak(ada_ast and clear_ast,
		"D24: jalan_grid asteroid rekod waypoint dari GridNavigasi dan clear")
	grid_uji.queue_free()
	await get_tree().process_frame
	# Bot main pilih snapshot nav terkini dan hantar clear (mod NPC).
	var host_uji := HostUji.new()
	add_child(host_uji)
	var bm = BotMainRef.new()
	bm.mod_npc = true
	bm.npc_host = host_uji
	bm.debug_path_on = true
	bm._debug_nav = {"lombong": nav_lombong, "asteroid": nav_ast, "storage": null}
	nav_ast._debug_waypoint = [Vector2(1.0, 1.0), Vector2(2.0, 2.0)]
	nav_ast._debug_fasa = "GRID"
	bm.lapor_debug_path("asteroid")
	bm._state_bot = "mine"
	bm._hantar_debug_path_jika_perlu()
	var d1: Dictionary = host_uji.dihantar[0] if host_uji.dihantar.size() > 0 else {}
	_semak(host_uji.dihantar.size() == 1 and (d1.get("waypoint", []) as Array).size() == 2
		and str(d1.get("fasa_bot", "")) == "mine",
		"D25: bot_main hantar snapshot nav asteroid terkini")
	nav_ast.debug_bersih()
	bm.lapor_debug_path("asteroid")
	await get_tree().create_timer(0.15).timeout
	bm._hantar_debug_path_jika_perlu()
	var d2: Dictionary = host_uji.dihantar[1] if host_uji.dihantar.size() > 1 else {}
	_semak(host_uji.dihantar.size() == 2
		and (d2.get("waypoint", []) as Array).is_empty()
		and (d2.get("pintu", {}) as Dictionary).is_empty(),
		"D26: bot_main hantar data kosong (clear) bila tiada waypoint/pintu")
	await get_tree().create_timer(0.15).timeout
	bm._hantar_debug_path_jika_perlu()
	_semak(host_uji.dihantar.size() == 2, "D27: clear tidak dihantar berulang bila sudah kosong")
	bm.free()
	host_uji.queue_free()
	bot_uji.queue_free()
	await get_tree().process_frame
	panel.queue_free()
	overlay.queue_free()
	await get_tree().process_frame
	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
