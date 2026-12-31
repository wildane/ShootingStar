extends Node2D

## Ujian bot tersekat dalam base asteroid:
## A1/A2: bot di (-248, 392) dalam asteroid dikesan dan dapat laluan ke meteorit
##        serta smelter melalui grid asteroid 16 px (mod=asteroid).
## B1: ruang sempit dengan laluan memutar > 1600 petak berjaya dengan had baharu
##     walaupun bot HAD_GRID masih 1600 (enjin guna minimum 20000).
## C1: bot betul-betul tertutup pulangkan tiada_laluan dengan log sebab.
## D1: nearest_walkable_fizik cari radius lebih besar (12 sel, bukan 9).

const BOT_NAV_SCRIPT := preload("res://bot/nav/BotNav.gd")
const NAV_ASTEROID_SCRIPT := preload("res://bot/asteroid/BotNavAsteroid.gd")
const NAV_LOMBONG_SCRIPT := preload("res://bot/lombong/BotNavLombong.gd")
const NAV_PILIH_SCRIPT := preload("res://bot/asteroid/BotNavPilih.gd")

class InputUji extends RefCounted:
	var bot: Node
	var _ditekan: Dictionary = {}

	func _init(b: Node) -> void:
		bot = b

	func tekan_wasd(kunci: Array) -> void:
		for k in bot.KUNCI_WASD:
			var mahu: bool = kunci.has(k)
			if mahu == bool(_ditekan.get(k, false)):
				continue
			_ditekan[k] = mahu
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			ev.keycode = k
			ev.pressed = mahu
			Input.parse_input_event(ev)

	func lepas_semua_wasd() -> void:
		tekan_wasd([])

	func kunci_arah_lapan(arah: Vector2) -> Array:
		if arah.length() < 0.01:
			return []
		var n := arah.normalized()
		var k: Array = []
		if n.x > 0.35:
			k.append(KEY_D)
		elif n.x < -0.35:
			k.append(KEY_A)
		if n.y > 0.35:
			k.append(KEY_S)
		elif n.y < -0.35:
			k.append(KEY_W)
		return k

	func kunci_untuk_arah(arah: Vector2) -> Array:
		if arah.length() < 0.01:
			return []
		var n := arah.normalized()
		var k: Array = []
		if absf(n.x) >= absf(n.y):
			k.append(KEY_D if n.x > 0.0 else KEY_A)
		else:
			k.append(KEY_S if n.y > 0.0 else KEY_W)
		return k

class PlayerLaju extends CharacterBody2D:
	const LAJU := 240.0

	func _ready() -> void:
		add_to_group("Player")
		set_meta("local", true)
		collision_layer = 1
		collision_mask = 0

	func _physics_process(delta: float) -> void:
		var arah := Vector2.ZERO
		if Input.is_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_W):
			arah.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_S):
			arah.y += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_A):
			arah.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_D):
			arah.x += 1.0
		if arah.length() > 0.01:
			global_position += arah.normalized() * LAJU * delta

class BotUji extends Node:
	const JEJARI_LALUAN := 18.0
	const MASK_HALANGAN := 2 | 4 | 8 | 16 | 128
	const MASK_GRID := 2 | 4 | 16
	const HAD_GRID := 1600
	const GRID_SIZES := [16, 8, 4]
	const JARAK_SAMPAI := 3.0
	const KUNCI_WASD := [KEY_W, KEY_A, KEY_S, KEY_D]

	var mod_npc := false
	var npc_host = null
	var _pemain: Node2D = null
	var _level: Node = null
	var _gate = null
	var bot_input_lombong = null
	var bot_input_storage = null
	var bot_input_asteroid = null
	var bot_nav_lombong = null
	var bot_nav_storage = null
	var bot_nav_asteroid = null
	var bot_nav_pilih = null
	var bot_pulih = null
	var log: Array = []

	func _di_base() -> bool:
		return false

	func tenaga() -> float:
		return 100.0

	func kamus_meteorit() -> Dictionary:
		return {}

	func _log(teks: String) -> void:
		log.append(teks)
		print("  [TersekatUji] ", teks)

class GridAsteroidStub extends Node:
	const PUSAT := Vector2(-260.0, 380.0)
	const JEJARI := 140.0
	var panggilan: Array = []

	func _dalam_asteroid(p: Vector2) -> bool:
		return p.distance_to(PUSAT) <= JEJARI

	func cari_laluan(mula: Vector2, sasaran: Vector2) -> PackedVector2Array:
		panggilan.append([mula, sasaran])
		return PackedVector2Array([mula, sasaran])

	func sel_untuk(p: Vector2) -> Vector2i:
		return Vector2i(int(floor(p.x / 16.0)), int(floor(p.y / 16.0)))

	func tengah_sel(sel: Vector2i) -> Vector2:
		return Vector2(float(sel.x) * 16.0 + 8.0, float(sel.y) * 16.0 + 8.0)

	func semak_sel(sel: Vector2i) -> Dictionary:
		var c := tengah_sel(sel)
		var dalam := _dalam_asteroid(c)
		return {
			"sebab": "ok" if dalam else "luar_asteroid", "dalam_asteroid": dalam,
			"ada_floor": dalam, "boleh_dilalui": dalam, "tersekat": false,
		}

	func tersekat_titik(_p: Vector2) -> bool:
		return false

	func versi_dinamik() -> int:
		return 0

class NavHadUji extends "res://bot/nav/BotNav.gd":
	var permintaan := 0

	func _walkable_fizik_ketat(t: Vector2i, size: int, _use_dynamic: bool) -> bool:
		permintaan += 1
		var gx := int(t.x / size)
		var gy := int(t.y / size)
		if gx < -46 or gx > 40 or gy < -32 or gy > 38:
			return false
		# Dinding menegak di tengah dengan bukaan jauh di atas.
		if gx >= -1 and gx <= 1 and gy >= -24:
			return false
		return true

	func _walkable_fizik(t: Vector2i, size: int, use_dynamic: bool) -> bool:
		return _walkable_fizik_ketat(t, size, use_dynamic)

class NavTertutupUji extends "res://bot/nav/BotNav.gd":
	func _dalam_bilik_a(c: Vector2) -> bool:
		return Rect2(-80.0, -80.0, 32.0, 32.0).has_point(c)

	func _dalam_bilik_b(c: Vector2) -> bool:
		return Rect2(96.0, -80.0, 32.0, 32.0).has_point(c)

	func _walkable_fizik_ketat(t: Vector2i, size: int, _use_dynamic: bool) -> bool:
		var c := grid_to_world(t, size)
		return _dalam_bilik_a(c) or _dalam_bilik_b(c)

	func _walkable_fizik(t: Vector2i, size: int, use_dynamic: bool) -> bool:
		return _walkable_fizik_ketat(t, size, use_dynamic)

class NavRadiusUji extends "res://bot/nav/BotNav.gd":
	var sel_benar := Vector2i.ZERO

	func _walkable_fizik_ketat(t: Vector2i, _size: int, _use_dynamic: bool) -> bool:
		return t == sel_benar

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

var lulus := true

func _fizik(n: int = 2) -> void:
	for i in n:
		await get_tree().physics_frame

func _sedia_bot(akar: Node2D, mula: Vector2) -> Dictionary:
	var pemain := PlayerLaju.new()
	pemain.name = "Pemain"
	akar.add_child(pemain)
	pemain.global_position = mula
	var bot := BotUji.new()
	bot.name = "BotUji"
	bot._pemain = pemain
	bot._level = akar
	bot.bot_nav_lombong = bot
	bot.bot_nav_storage = bot
	bot.bot_nav_asteroid = bot
	bot.bot_nav_pilih = bot
	var inp := InputUji.new(bot)
	bot.bot_input_lombong = inp
	bot.bot_input_storage = inp
	bot.bot_input_asteroid = inp
	akar.add_child(bot)
	await _fizik(2)
	return {"bot": bot, "pemain": pemain, "inp": inp}

func _uji_asteroid() -> void:
	var akar := Node2D.new()
	akar.name = "FxAsteroid"
	add_child(akar)
	var ast := Node2D.new()
	ast.name = "Asteroid"
	ast.add_to_group("Asteroid")
	ast.global_position = Vector2(-260.0, 380.0)
	akar.add_child(ast)
	var grid := GridAsteroidStub.new()
	grid.name = "GridNavigasi"
	grid.add_to_group("GridNavigasi")
	ast.add_child(grid)
	var fx := await _sedia_bot(akar, Vector2(-248.0, 392.0))
	var bot: BotUji = fx["bot"]
	var pemain: PlayerLaju = fx["pemain"]
	var inp: InputUji = fx["inp"]
	var enjin = BOT_NAV_SCRIPT.new(bot)
	var nav_ast = NAV_ASTEROID_SCRIPT.new(bot, enjin)
	var nav_lombong = NAV_PILIH_SCRIPT.new(bot, NAV_LOMBONG_SCRIPT.new(bot, enjin), nav_ast)
	bot.bot_nav_lombong = nav_lombong
	var meteor := Vector2(-140.0, 240.0)
	var smelter := Vector2(106.0, 212.0)
	await _fizik(2)
	_semak(enjin.dalam_asteroid_fizik(Vector2(-248.0, 392.0)),
		"A0: posisi (-248, 392) dikesan dalam asteroid base")
	_semak(nav_lombong._nav() == nav_ast,
		"A1: BotNavPilih guna nav asteroid untuk bot di (-248, 392)")
	_semak(nav_lombong.boleh_capai(meteor) and nav_lombong.boleh_capai(smelter),
		"A1b: meteorit dan smelter boleh dicapai dari asteroid")
	var ok_meteor: bool = await nav_lombong.pergi_ke(meteor, {"mod": "fizik", "maks": 5.0})
	await _fizik(2)
	var pos_meteor: Vector2 = pemain.global_position
	inp.lepas_semua_wasd()
	_semak(ok_meteor and pos_meteor.distance_to(meteor) <= 10.0,
		"A2: bot sampai ke meteorit melalui grid asteroid (pos %.1f, %.1f)" % [pos_meteor.x, pos_meteor.y])
	pemain.global_position = Vector2(-248.0, 392.0)
	enjin.reset_selepas_teleport()
	await _fizik(2)
	var ok_smelter: bool = await nav_lombong.pergi_ke(smelter, {"mod": "fizik", "maks": 5.0})
	await _fizik(2)
	inp.lepas_semua_wasd()
	var pos_smelter: Vector2 = pemain.global_position
	_semak(ok_smelter and pos_smelter.distance_to(smelter) <= 10.0,
		"A3: bot sampai ke smelter melalui grid asteroid (pos %.1f, %.1f)" % [pos_smelter.x, pos_smelter.y])
	var guna_grid := false
	for p in grid.panggilan:
		var mula: Vector2 = p[0]
		var tuju: Vector2 = p[1]
		if mula.distance_to(Vector2(-248.0, 392.0)) <= 1.0 and (tuju.distance_to(meteor) <= 1.0 or tuju.distance_to(smelter) <= 1.0):
			guna_grid = true
	_semak(guna_grid and grid.panggilan.size() >= 2,
		"A4: laluan ke meteorit dan smelter direka melalui grid asteroid (%d panggilan)" % grid.panggilan.size())
	var ada_mod_asteroid := false
	for l in bot.log:
		if str(l).find("mod=asteroid") >= 0:
			ada_mod_asteroid = true
			break
	_semak(ada_mod_asteroid, "A5: log menunjukkan laluan guna mod=asteroid (grid asteroid)")
	bot.queue_free()
	akar.queue_free()
	await _fizik(2)

func _uji_ruang_sempit() -> void:
	var akar := Node2D.new()
	akar.name = "FxSempit"
	add_child(akar)
	var fx := await _sedia_bot(akar, Vector2.ZERO)
	var bot: BotUji = fx["bot"]
	var enjin := NavHadUji.new(bot)
	var mula := Vector2(-46.0 * 16.0 + 8.0, 34.0 * 16.0 + 8.0)
	var tujuan := Vector2(40.0 * 16.0 + 8.0, 34.0 * 16.0 + 8.0)
	bot._pemain.global_position = mula
	var path: Array = enjin.astar_path(mula, tujuan, 16, false, false)
	_semak(not path.is_empty(),
		"B1: ruang sempit dapat laluan dengan had petak baharu (%d titik, permintaan=%d)" % [path.size(), enjin.permintaan])
	_semak(enjin._had_grid_fizik() == 20000,
		"B2: had A* fizikal baharu 20000 walaupun bot HAD_GRID=1600 (had=%d)" % enjin._had_grid_fizik())
	_semak(enjin.permintaan > 6400,
		"B3: carian melebihi 1600 petak ditutup (permintaan semakan=%d)" % enjin.permintaan)
	bot.queue_free()
	akar.queue_free()
	await _fizik(2)

func _uji_tertutup() -> void:
	var akar := Node2D.new()
	akar.name = "FxTertutup"
	add_child(akar)
	var fx := await _sedia_bot(akar, Vector2(-72.0, -72.0))
	var bot: BotUji = fx["bot"]
	var pemain: PlayerLaju = fx["pemain"]
	var enjin := NavTertutupUji.new(bot)
	var mula := Vector2(-72.0, -72.0)
	var tujuan := Vector2(120.0, -72.0)
	pemain.global_position = mula
	var cari: Dictionary = enjin._cari_astar_fizik(tujuan)
	_semak(not bool(cari.get("ok", false)) and str(cari.get("sebab", "")) == "tiada_laluan",
		"C1: bot tertutup pulangkan tiada_laluan (sebab=%s)" % str(cari.get("sebab", "")))
	bot.log.clear()
	var hasil: Dictionary = await enjin._jalan_fizik_ke_titik(tujuan, 4.0, Time.get_ticks_msec() + 1500, "tertutup")
	var ada_log := false
	for l in bot.log:
		var s := str(l)
		if s.find("tiada laluan") >= 0 and s.find("sebab=tiada_laluan") >= 0 and s.find("detail=tiada_laluan") >= 0:
			ada_log = true
			break
	_semak(not bool(hasil.get("ok", false)) and str(hasil.get("sebab", "")) == "tiada_laluan" and ada_log
			and pemain.global_position.distance_to(mula) <= 1.0,
		"C2: log sebab tiada_laluan direkod dan posisi kekal (log=%s)" % str(ada_log))
	bot.queue_free()
	akar.queue_free()
	await _fizik(2)

func _uji_radius() -> void:
	var akar := Node2D.new()
	akar.name = "FxRadius"
	add_child(akar)
	var fx := await _sedia_bot(akar, Vector2.ZERO)
	var bot: BotUji = fx["bot"]
	var enjin := NavRadiusUji.new(bot)
	var asal := enjin.world_to_grid(Vector2.ZERO, 16)
	enjin.sel_benar = Vector2i(12 * 16, 0)
	var jumpa = enjin.nearest_walkable_fizik(asal, 16, false)
	_semak(jumpa != null and jumpa == enjin.sel_benar,
		"D1: nearest_walkable_fizik cari 12 sel (bukan 9): %s" % str(jumpa))
	enjin.sel_benar = Vector2i(40 * 16, 0)
	var tiada = enjin.nearest_walkable_fizik(asal, 16, false)
	_semak(tiada == null, "D2: nearest_walkable_fizik pulangkan null jika tiada dalam radius 32 sel")
	bot.queue_free()
	akar.queue_free()
	await _fizik(2)

func _ready() -> void:
	call_deferred("_jalan")

func _jalan() -> void:
	get_window().size = Vector2i(1280, 720)
	await get_tree().process_frame
	await _uji_asteroid()
	await _uji_ruang_sempit()
	await _uji_tertutup()
	await _uji_radius()
	print("LULUS=%s" % str(lulus))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
