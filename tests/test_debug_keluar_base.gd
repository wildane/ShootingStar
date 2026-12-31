extends Node2D

## Ujian aliran keluar base bot tanpa laluan debug lama:
## - Bot dalam base berpintu keluar ikut pintu binaan melalui BotGateStorage
##   (enjin nav kongsi), bukan state debug "keluar_base".
## - Bot dalam base tanpa pintu tidak crash/tersangkut; modul mine kekal.
## - Bot dalam base asteroid keluar semula ikut titik/gate masuk yang disimpan
##   dan sampai ke meteorit; sasaran dipegang sampai meteorit hilang/pecah.

const ASTEROID_SCENE := preload("res://scene/asteroid/Asteroid.tscn")
const BUILD_GRID_SCRIPT := preload("res://scene/level_3/build_system/BuildGrid.gd")
const BOT_MAIN_SCRIPT := preload("res://bot/bot_main.gd")

class PemainUjian extends CharacterBody2D:
	const LAJU := 60.0
	var _kunci: Array = []

	func _ready() -> void:
		add_to_group("Player")
		set_meta("local", true)
		collision_layer = 1
		collision_mask = 154
		motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
		var cs := CollisionShape2D.new()
		var bentuk := CapsuleShape2D.new()
		bentuk.radius = 4.0735
		bentuk.height = 9.2332
		cs.shape = bentuk
		add_child(cs)

	func set_kunci(k: Array) -> void:
		_kunci = k.duplicate()

	func _physics_process(_delta: float) -> void:
		var arah := Vector2.ZERO
		if _kunci.has(KEY_W):
			arah.y -= 1.0
		if _kunci.has(KEY_S):
			arah.y += 1.0
		if _kunci.has(KEY_A):
			arah.x -= 1.0
		if _kunci.has(KEY_D):
			arah.x += 1.0
		if arah.length() > 0.01:
			arah = arah.normalized()
		velocity = arah * LAJU
		move_and_slide()

class MeteorUji extends Node2D:
	var hp := 10

class HostUji extends Node:
	var _level: Node = null
	var _pemain: PemainUjian = null
	var _state := "base"
	var _debug_path: Array = []
	var meteor_kamus: Dictionary = {}

	func level() -> Node:
		return _level

	func pemain_npc() -> CharacterBody2D:
		return _pemain

	func npc_nama_state() -> String:
		return "BaseState" if _state == "base" else "AngkasaState"

	func npc_tenaga() -> float:
		return 100.0

	func npc_tenaga_maks() -> float:
		return 100.0

	func npc_tekan_wasd(kunci: Array) -> void:
		if _pemain != null and is_instance_valid(_pemain):
			_pemain.set_kunci(kunci)

	func npc_klik_skrin(_pos: Vector2) -> void:
		await get_tree().process_frame

	func npc_klik_dunia(_pos: Vector2) -> void:
		await get_tree().process_frame

	func npc_kamus_meteorit() -> Dictionary:
		return meteor_kamus

	func hantar_debug_path(data: Dictionary) -> void:
		_debug_path.append(data.duplicate(true))

	func debug_set_state(state: String) -> void:
		if state == "base" or state == "angkasa":
			_state = state

	func _log(_teks: String) -> void:
		pass

	func _tunggu(saat: float) -> void:
		await get_tree().create_timer(saat).timeout

var lulus: bool = true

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

func _fizik(n: int = 2) -> void:
	for i in n:
		await get_tree().physics_frame

func _ruang_floor() -> Array:
	var out: Array = []
	for x in range(-2, 3):
		for y in range(-2, 3):
			out.append(Vector2i(x, y))
	return out

func _ruang_dinding() -> Array:
	var floor_cells := _ruang_floor()
	var out: Array = []
	for x in range(-3, 4):
		for y in range(-3, 4):
			var c := Vector2i(x, y)
			if not floor_cells.has(c):
				out.append(c)
	return out

func _straight_layout() -> Dictionary:
	var floor_cells := _ruang_floor()
	floor_cells.append(Vector2i(0, -4))
	floor_cells.append(Vector2i(0, -3))
	var walls := _ruang_dinding()
	walls.erase(Vector2i(0, -3))
	for c in [Vector2i(-1, -4), Vector2i(1, -4), Vector2i(-1, -5), Vector2i(1, -5)]:
		walls.append(c)
	return {"floor": floor_cells, "walls": walls, "doors": [Vector2i(0, -5)]}

func _tertutup_layout() -> Dictionary:
	var floor_cells := _ruang_floor()
	return {"floor": floor_cells, "walls": _ruang_dinding(), "doors": []}

func _buka_layout() -> Dictionary:
	return {"floor": _ruang_floor(), "walls": [], "doors": []}

func _tiles_dari(layout: Dictionary) -> Dictionary:
	var tiles: Array = []
	for c in layout.get("floor", []):
		var v: Vector2i = c
		tiles.append({"x": v.x, "y": v.y, "jenis": 0, "hp": 1})
	for c in layout.get("walls", []):
		var v2: Vector2i = c
		tiles.append({"x": v2.x, "y": v2.y, "jenis": 1, "hp": 3})
	for c in layout.get("doors", []):
		var v3: Vector2i = c
		tiles.append({"x": v3.x, "y": v3.y, "jenis": 2, "hp": 3})
	return {"tiles": tiles, "rancang": [], "padam_tanda": [], "baiki_tanda": []}

func _bina_fixture(layout: Dictionary, mula_pemain: Vector2, bot_debug: bool, pintu_awal: Dictionary = {}, meteor: Node2D = null) -> Dictionary:
	var akar := Node2D.new()
	akar.name = "LevelUji"
	add_child(akar)
	var bg = BUILD_GRID_SCRIPT.new()
	bg.name = "BuildGrid"
	akar.add_child(bg)
	var ast := ASTEROID_SCENE.instantiate() as Node2D
	ast.name = "Asteroid"
	akar.add_child(ast)
	var pemain := PemainUjian.new()
	pemain.name = "Pemain"
	akar.add_child(pemain)
	pemain.global_position = mula_pemain
	await _tunggu(50)
	await _fizik(2)
	bg.muat_data_save(_tiles_dari(layout))
	var grid: Node = ast.call("grid_navigasi")
	if grid != null:
		grid.tanda_kotor()
	await _tunggu(40)
	await _fizik(3)
	var host := HostUji.new()
	host.name = "HostUji"
	host._level = akar
	host._pemain = pemain
	host._state = "base"
	if meteor != null:
		host.meteor_kamus = {"1": meteor}
	add_child(host)
	var bot = BOT_MAIN_SCRIPT.new()
	bot.name = "BotDebugUji"
	bot.set("mod_npc", true)
	bot.set("npc_host", host)
	bot.set("debug_bot", bot_debug)
	bot.set("debug_path_on", true)
	add_child(bot)
	# Simpan gate/pintu terakhir sebelum kitara mula tick modul.
	if not pintu_awal.is_empty() and bot.bot_gate_storage != null:
		bot.bot_gate_storage.simpan_pintu(pintu_awal)
	await _tunggu(80)
	await _fizik(2)
	return {"akar": akar, "bg": bg, "ast": ast, "grid": grid, "pemain": pemain, "host": host, "bot": bot}

func _tutup_fixture(fx: Dictionary) -> void:
	var bot = fx.get("bot")
	if bot != null and is_instance_valid(bot):
		if bot.bot_input_lombong != null:
			bot.bot_input_lombong.lepas_semua_wasd()
		if bot.bot_input_storage != null:
			bot.bot_input_storage.lepas_semua_wasd()
		bot.set_process(false)
		bot.queue_free()
	var akar = fx.get("akar")
	if akar != null and is_instance_valid(akar):
		akar.queue_free()
	await _tunggu(80)
	await _fizik(2)

func _uji_keluar_pintu() -> void:
	var mula := Vector2(-24.0, -8.0)
	var fx := await _bina_fixture(_straight_layout(), mula, true)
	var bot = fx["bot"]
	var nav = bot.bot_nav_storage
	var pemain: PemainUjian = fx["pemain"]
	_semak(nav != null and nav.dalam_base_fizikal(pemain.global_position),
		"K1: bot mula dalam base fizikal tertutup")
	# Tunggu bot keluar base ikut pintu melalui modul mine (maks 12 saat).
	var t0 := Time.get_ticks_msec()
	var keluar := false
	while Time.get_ticks_msec() - t0 < 12000:
		if not nav.dalam_base_fizikal(pemain.global_position) and pemain.global_position.y <= -75.0:
			keluar = true
			break
		await get_tree().physics_frame
	_semak(keluar, "K2: bot keluar dari base tertutup ikut satu pintu binaan")
	_semak(pemain.global_position.distance_to(mula) >= 50.0,
		"K3: bot bergerak keluar dari posisi asal (gerak %.1f px)" % pemain.global_position.distance_to(mula))
	_semak(pemain.global_position.y <= -75.0,
		"K4: bot berada di luar pintu base (%.1f, %.1f)" % [pemain.global_position.x, pemain.global_position.y])
	_semak(str(bot.get("_state_bot")) == "mine",
		"K5: modul mine kekal selepas keluar base (%s)" % str(bot.get("_state_bot")))
	var t_tunggu := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_tunggu < 2000:
		if str(bot.bot_gate_storage.pintu_terakhir().get("jenis", "")) == "pintu":
			break
		await get_tree().physics_frame
	var terakhir: Dictionary = bot.bot_gate_storage.pintu_terakhir()
	_semak(str(terakhir.get("jenis", "")) == "pintu"
			and (terakhir.get("pusat", Vector2.ZERO) as Vector2).distance_to(Vector2(8.0, -72.0)) <= 8.0,
		"K6: pintu binaan terakhir yang berjaya disimpan untuk guna semula (%s)" % str(terakhir.get("pusat", Vector2.ZERO)))
	_semak(not bot.has_method("_debug_keluar_base_tick") and not bot.has_method("_debug_selesai_keluar_base"),
		"K7: laluan debug keluar_base dibuang sepenuhnya")
	await _tutup_fixture(fx)

func _uji_tiada_pintu() -> void:
	var mula := Vector2(-24.0, -8.0)
	var fx := await _bina_fixture(_tertutup_layout(), mula, true)
	var bot = fx["bot"]
	var pemain: PemainUjian = fx["pemain"]
	await _tunggu(600)
	_semak(is_instance_valid(bot), "K8: bot tidak crash dalam base tanpa pintu/celah")
	_semak(pemain.global_position.distance_to(mula) <= 3.0,
		"K9: bot kekal di posisi (gerak %.1f px)" % pemain.global_position.distance_to(mula))
	_semak(str(bot.get("_state_bot")) == "mine",
		"K10: state modul kekal mine, bukan keluar_base (%s)" % str(bot.get("_state_bot")))
	var snap: Dictionary = bot.bot_nav_storage.debug_snapshot()
	_semak((snap.get("waypoint", []) as Array).is_empty()
		and (snap.get("pintu", {}) as Dictionary).is_empty(),
		"K11: tiada data debug path basi bila tiada laluan")
	await _tutup_fixture(fx)

func _uji_asteroid_ke_meteor() -> void:
	var meteor := MeteorUji.new()
	meteor.name = "MeteorUji"
	add_child(meteor)
	meteor.global_position = Vector2(240.0, 80.0)
	var entry := Vector2(96.0, 0.0)
	var fx := await _bina_fixture(_buka_layout(), Vector2(0.0, 0.0), true,
		{"jenis": "asteroid", "pos": entry, "pusat": entry}, meteor)
	var bot = fx["bot"]
	var host: HostUji = fx["host"]
	var nav = bot.bot_nav_storage
	var pemain: PemainUjian = fx["pemain"]
	_semak(nav.dalam_asteroid_fizik(pemain.global_position)
			and nav.dalam_base_fizikal(pemain.global_position),
		"A1: bot mula dalam base asteroid")
	var t0 := Time.get_ticks_msec()
	var keluar := false
	while Time.get_ticks_msec() - t0 < 15000:
		if not nav.dalam_asteroid_fizik(pemain.global_position):
			keluar = true
			break
		await get_tree().physics_frame
	_semak(keluar, "A2: bot keluar base asteroid ikut titik/gate masuk (%.0f, %.0f) (pos %.0f, %.0f)" % [
		entry.x, entry.y, pemain.global_position.x, pemain.global_position.y])
	var t1 := Time.get_ticks_msec()
	var sampai := false
	while Time.get_ticks_msec() - t1 < 25000:
		if str(bot.bot_mine.get("_sasaran_kunci_id")) == "1" \
				and pemain.global_position.distance_to(meteor.global_position) <= bot.JARAK_SENTUH + 2.0:
			sampai = true
			break
		await get_tree().physics_frame
	_semak(sampai, "A3: bot sampai ke meteorit selepas keluar base asteroid (jarak %.0f, fasa=%s)" % [
		pemain.global_position.distance_to(meteor.global_position), str(bot.bot_mine.get("_fasa"))])
	_semak(str(bot.bot_mine.get("_sasaran_kunci_id")) == "1",
		"A4: sasaran meteorit dipegang semasa dilombong")
	host.meteor_kamus = {}
	await _tunggu(400)
	_semak(str(bot.bot_mine.get("_sasaran_kunci_id")) == "",
		"A5: kunci sasaran dilepas selepas meteorit hilang/pecah")
	meteor.queue_free()
	await _tutup_fixture(fx)

func _jalan() -> void:
	get_window().size = Vector2i(1280, 720)
	await _tunggu(40)
	await _uji_keluar_pintu()
	await _uji_tiada_pintu()
	await _uji_asteroid_ke_meteor()
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
