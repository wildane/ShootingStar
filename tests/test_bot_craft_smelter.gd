extends Node

## Ujian carian dan laluan SmelterNeutral untuk modul Craft:
## - Dari luar base: pilih neutral terdekat yang boleh dicapai, bukan smelter pemain,
##   masuk base ikut gate/doorway kemudian jalan mod fizik ke smelter.
## - Dari dalam asteroid: pilih neutral terdekat, lalu mod storage.
## - Tiada smelter neutral: lapor dan kekal posisi tanpa bergerak.
## - Dari dalam base ke smelter luar: keluar base dahulu, lalu mod storage.

const CRAFT_SCRIPT := preload("res://bot/smelter/BotCraft.gd")
const ASTEROID_SCENE := preload("res://scene/asteroid/Asteroid.tscn")
const BUILD_GRID_SCRIPT := preload("res://scene/level_3/build_system/BuildGrid.gd")
const NAV_ENGINE_SCRIPT := preload("res://bot/nav/BotNav.gd")
const NAV_STORAGE_SCRIPT := preload("res://bot/storage/BotNavStorage.gd")
const NAV_SMELTER_SCRIPT := preload("res://bot/smelter/BotNavSmelter.gd")
const GATE_STORAGE_SCRIPT := preload("res://bot/storage/BotGateStorage.gd")
const INPUT_STORAGE_SCRIPT := preload("res://bot/storage/BotInputStorage.gd")
const INPUT_SMELTER_SCRIPT := preload("res://bot/smelter/BotInputSmelter.gd")

class SmelterUji extends Node2D:
	var neutral := true
	var nama_stesen := "Smelter"
	var milik_pemain := false

	func _ready() -> void:
		if milik_pemain:
			add_to_group("Furniture")
			add_to_group("Smelter")
		elif neutral:
			add_to_group("PerabotNeutral")
			if nama_stesen == "Smelter":
				add_to_group("Relau")
				add_to_group("Smelter")

class FakeInput extends RefCounted:
	var lepas_kali := 0
	func lepas_semua_wasd() -> void:
		lepas_kali += 1

class FakeNavStorage extends RefCounted:
	var ada_grid_aktif := true
	var boleh_map: Dictionary = {}

	func ada_grid() -> bool:
		return ada_grid_aktif

	func dalam_base_fizikal(c: Vector2) -> bool:
		return Rect2(-50.0, -50.0, 100.0, 100.0).has_point(c)

	func dalam_asteroid_fizik(c: Vector2) -> bool:
		return c.x < -150.0

	func boleh_capai(titik: Vector2) -> bool:
		return bool(boleh_map.get(_kunci(titik), true))

	func _kunci(v: Vector2) -> String:
		return "%d,%d" % [int(round(v.x)), int(round(v.y))]

class FakeNavSmelter extends RefCounted:
	var bot = null
	var panggilan: Array = []
	var boleh_map: Dictionary = {}
	var paksa_gagal := false

	func boleh_capai(titik: Vector2) -> bool:
		return bool(boleh_map.get(_kunci(titik), true))

	func pergi_ke(sasaran: Vector2, opsyen: Dictionary = {}) -> bool:
		panggilan.append({"sasaran": sasaran, "mod": str(opsyen.get("mod", ""))})
		if paksa_gagal:
			return false
		if bot != null and bot._pemain != null:
			bot._pemain.global_position = sasaran
		return true

	func _kunci(v: Vector2) -> String:
		return "%d,%d" % [int(round(v.x)), int(round(v.y))]

class FakeGateStorage extends RefCounted:
	var bot = null
	var panggilan: Array = []

	func pergi_dan_guna_gate(ke_angkasa: bool) -> bool:
		panggilan.append(ke_angkasa)
		if bot != null and bot._pemain != null:
			bot._pemain.global_position = Vector2(200.0, 0.0) if ke_angkasa else Vector2(10.0, 10.0)
		return true

class BotUji extends Node:
	const SASARAN_STEEL := 10
	const ID_BESI := "item_0001"
	const ID_AIS := "item_0002"
	const ID_STEEL := "item_0009"
	const RESIPI_STEEL := 0
	const BESI_PER_STEEL := 3
	const AIS_PER_STEEL := 1

	var _pemain: Node2D = null
	var _level: Node = null
	var _smelter: Node2D = null
	var _steel_diminta := 0
	var bot_nav_storage
	var bot_nav_smelter
	var bot_input_smelter
	var bot_gate_storage
	var log: Array = []

	func _ready() -> void:
		add_to_group("BotPemain")

	func _di_base() -> bool:
		if _pemain == null or bot_nav_storage == null:
			return false
		return bool(bot_nav_storage.dalam_base_fizikal(_pemain.global_position))

	func _log(teks: String) -> void:
		log.append(teks)

class PemainEnjinUji extends CharacterBody2D:
	const LAJU := 60.0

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

	func _physics_process(_delta: float) -> void:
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
			arah = arah.normalized()
		velocity = arah * LAJU
		move_and_slide()

class BotEnjinUji extends BotUji:
	const JEJARI_LALUAN := 18.0
	const MASK_HALANGAN := 2 | 4 | 8 | 16 | 128
	const MASK_GRID := 2 | 4 | 16
	const JARAK_SAMPAI := 3.0
	const KOTAK_BASE_MIN := Vector2(36.0, 116.0)
	const KOTAK_BASE_MAKS := Vector2(252.0, 332.0)
	const KUNCI_AWAL := Vector2(144.0, 20.0)
	const KUNCI_WASD := [KEY_W, KEY_A, KEY_S, KEY_D]
	const GRID_SIZES := [16, 8, 4]
	const HAD_GRID := 1600

	var _gate: Node2D = null
	var _generasi_teleport := 0
	var mod_npc := false
	var npc_host = null
	var bot_input_storage
	var bot_input_lombong
	var bot_nav_lombong
	var bot_gate = null
	var bot_pulih = null

	func _nama_state() -> String:
		return "BaseState" if _di_base() else "AngkasaState"

	func tenaga() -> float:
		return 100.0

	func kamus_meteorit() -> Dictionary:
		return {}

	func _tunggu(saat: float) -> void:
		await get_tree().create_timer(saat).timeout

var lulus := true
var _inventori_asal = []
var _smelter_asal = {}

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _ready() -> void:
	call_deferred("_jalan")

func _tunggu_frames(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func _bina_bot(pos: Vector2) -> Dictionary:
	var akar := Node2D.new()
	akar.name = "LevelUji"
	add_child(akar)
	var pemain := Node2D.new()
	pemain.name = "Pemain"
	akar.add_child(pemain)
	pemain.global_position = pos
	var bot := BotUji.new()
	bot.name = "BotUji"
	akar.add_child(bot)
	bot._level = akar
	bot._pemain = pemain
	var nav_st := FakeNavStorage.new()
	bot.bot_nav_storage = nav_st
	var nav_sm := FakeNavSmelter.new()
	nav_sm.bot = bot
	bot.bot_nav_smelter = nav_sm
	bot.bot_input_smelter = FakeInput.new()
	var gate := FakeGateStorage.new()
	gate.bot = bot
	bot.bot_gate_storage = gate
	return {
		"akar": akar, "bot": bot, "pemain": pemain,
		"nav_st": nav_st, "nav_sm": nav_sm, "inp": bot.bot_input_smelter,
		"gate": gate, "craft": CRAFT_SCRIPT.new(bot),
	}

func _tambah_smelter(akar: Node, nama: String, pos: Vector2, neutral: bool, nama_stesen: String = "Smelter", pemain: bool = false) -> Node2D:
	var s := SmelterUji.new()
	s.name = nama
	s.neutral = neutral
	s.nama_stesen = nama_stesen
	s.milik_pemain = pemain
	akar.add_child(s)
	s.global_position = pos
	return s

func _tutup_fx(fx: Dictionary) -> void:
	var akar = fx.get("akar")
	if akar != null and is_instance_valid(akar):
		akar.queue_free()
	await _tunggu_frames(3)

func _uji_luar_base() -> void:
	NetworkManager.inventori_tersimpan = [
		{"id": "item_0001", "kuantiti": 30},
		{"id": "item_0002", "kuantiti": 10},
	]
	NetworkManager.smelter_tersimpan = {}
	var fx := _bina_bot(Vector2(200.0, 0.0))
	var akar: Node = fx["akar"]
	var bot: BotUji = fx["bot"]
	var nav_sm: FakeNavSmelter = fx["nav_sm"]
	var gate: FakeGateStorage = fx["gate"]
	await _tunggu_frames()
	# Smelter pemain paling dekat mesti diabaikan.
	_tambah_smelter(akar, "SmelterPemain", Vector2(205.0, 0.0), false, "Smelter", true)
	# Neutral paling dekat tetapi tidak boleh dicapai mesti dilangkau.
	_tambah_smelter(akar, "SmelterNeutralJauh", Vector2(500.0, 0.0), true)
	_tambah_smelter(akar, "SmelterNeutralTakCapai", Vector2(210.0, 0.0), true)
	var sasaran := _tambah_smelter(akar, "SmelterNeutralBase", Vector2(20.0, 20.0), true)
	await _tunggu_frames()
	nav_sm.boleh_map["210,18"] = false
	nav_sm.boleh_map["20,38"] = true
	nav_sm.boleh_map["500,18"] = true
	var hasil: String = await fx["craft"].jalankan_state()
	_semak(hasil == "craft_dihantar", "L1: Craft dari luar base berjaya dihantar (hasil=%s)" % hasil)
	_semak(bot._smelter == sasaran,
		"L2: pilih neutral terdekat yang boleh dicapai, abaikan smelter pemain/tak capai")
	_semak(gate.panggilan.size() == 1 and gate.panggilan[0] == false,
		"L3: bot luar base masuk base ikut gate/doorway dahulu (%s)" % str(gate.panggilan))
	_semak(nav_sm.panggilan.size() == 1 and str(nav_sm.panggilan[0]["mod"]) == "fizik",
		"L4: laluan dalam base guna pergi_ke mod fizik (%s)" % str(nav_sm.panggilan))
	_semak(nav_sm.panggilan.size() == 1 and (nav_sm.panggilan[0]["sasaran"] as Vector2).is_equal_approx(Vector2(20.0, 38.0)),
		"L5: sasaran pergi_ke ialah titik smelter neutral")
	_semak(bot._steel_diminta == 10, "L6: craft Steel dihantar selepas sampai (diminta=%d)" % bot._steel_diminta)
	await _tutup_fx(fx)

func _uji_dalam_asteroid() -> void:
	NetworkManager.inventori_tersimpan = [
		{"id": "item_0001", "kuantiti": 30},
		{"id": "item_0002", "kuantiti": 10},
	]
	NetworkManager.smelter_tersimpan = {}
	var fx := _bina_bot(Vector2(-300.0, 0.0))
	var akar: Node = fx["akar"]
	var bot: BotUji = fx["bot"]
	var nav_st: FakeNavStorage = fx["nav_st"]
	var nav_sm: FakeNavSmelter = fx["nav_sm"]
	var gate: FakeGateStorage = fx["gate"]
	await _tunggu_frames()
	_tambah_smelter(akar, "SmelterPemain", Vector2(-295.0, 0.0), false, "Smelter", true)
	_tambah_smelter(akar, "SmelterNeutralJauh", Vector2(-420.0, 0.0), true)
	var sasaran := _tambah_smelter(akar, "SmelterNeutralAsteroid", Vector2(-280.0, 10.0), true)
	await _tunggu_frames()
	nav_st.boleh_map["-280,28"] = true
	nav_st.boleh_map["-420,18"] = true
	var hasil: String = await fx["craft"].jalankan_state()
	_semak(hasil == "craft_dihantar", "A1: Craft dari dalam asteroid berjaya dihantar (hasil=%s)" % hasil)
	_semak(bot._smelter == sasaran, "A2: pilih SmelterNeutral dalam asteroid yang paling dekat dan boleh dicapai")
	_semak(gate.panggilan.is_empty(), "A3: tiada gate digunakan kerana bot dan smelter di luar base yang sama")
	_semak(nav_sm.panggilan.size() == 1 and str(nav_sm.panggilan[0]["mod"]) == "storage",
		"A4: laluan asteroid guna pergi_ke mod storage (%s)" % str(nav_sm.panggilan))
	_semak(bot._steel_diminta == 10, "A5: craft Steel dihantar selepas sampai (diminta=%d)" % bot._steel_diminta)
	await _tutup_fx(fx)

func _uji_tiada_smelter() -> void:
	NetworkManager.inventori_tersimpan = [
		{"id": "item_0001", "kuantiti": 30},
		{"id": "item_0002", "kuantiti": 10},
	]
	NetworkManager.smelter_tersimpan = {}
	var fx := _bina_bot(Vector2(10.0, 10.0))
	var akar: Node = fx["akar"]
	var bot: BotUji = fx["bot"]
	var nav_sm: FakeNavSmelter = fx["nav_sm"]
	var gate: FakeGateStorage = fx["gate"]
	await _tunggu_frames()
	# Hanya smelter pemain dan perabot neutral bukan smelter: tidak sah.
	_tambah_smelter(akar, "SmelterPemain", Vector2(20.0, 20.0), false, "Smelter", true)
	_tambah_smelter(akar, "KitchenNeutral", Vector2(30.0, 20.0), true, "Kitchen")
	await _tunggu_frames()
	var pos_asal: Vector2 = bot._pemain.global_position
	var hasil: String = await fx["craft"].jalankan_state()
	_semak(hasil == "tiada_smelter", "N1: tiada SmelterNeutral pulangkan tiada_smelter (hasil=%s)" % hasil)
	_semak(bot._smelter == null, "N2: smelter pemain/kitchen tidak dipilih")
	_semak(bot._pemain.global_position.is_equal_approx(pos_asal),
		"N3: bot kekal pada posisi (%.0f, %.0f)" % [bot._pemain.global_position.x, bot._pemain.global_position.y])
	_semak(nav_sm.panggilan.is_empty() and gate.panggilan.is_empty(),
		"N4: tiada perjalanan atau gate dipanggil")
	_semak(bot._steel_diminta == 0, "N5: tiada craft dihantar")
	var ada_lapor := false
	for baris in bot.log:
		if str(baris).contains("tiada SmelterNeutral"):
			ada_lapor = true
			break
	_semak(ada_lapor, "N6: modul lapor tiada SmelterNeutral dalam log")
	await _tutup_fx(fx)

func _uji_keluar_base() -> void:
	NetworkManager.inventori_tersimpan = [
		{"id": "item_0001", "kuantiti": 30},
		{"id": "item_0002", "kuantiti": 10},
	]
	NetworkManager.smelter_tersimpan = {}
	var fx := _bina_bot(Vector2(10.0, 10.0))
	var akar: Node = fx["akar"]
	var bot: BotUji = fx["bot"]
	var nav_sm: FakeNavSmelter = fx["nav_sm"]
	var gate: FakeGateStorage = fx["gate"]
	await _tunggu_frames()
	var sasaran := _tambah_smelter(akar, "SmelterNeutralLuar", Vector2(220.0, 0.0), true)
	await _tunggu_frames()
	nav_sm.boleh_map["220,18"] = true
	var hasil: String = await fx["craft"].jalankan_state()
	_semak(hasil == "craft_dihantar" and bot._smelter == sasaran,
		"K1: Craft dari dalam base ke smelter luar sampai (hasil=%s)" % hasil)
	_semak(gate.panggilan.size() == 1 and gate.panggilan[0] == true,
		"K2: bot keluar base dahulu (%s)" % str(gate.panggilan))
	_semak(nav_sm.panggilan.size() == 1 and str(nav_sm.panggilan[0]["mod"]) == "storage",
		"K3: laluan luar base guna pergi_ke mod storage (%s)" % str(nav_sm.panggilan))
	await _tutup_fx(fx)

func _ruang_floor() -> Array:
	var out: Array = []
	for x in range(-2, 3):
		for y in range(-2, 3):
			out.append(Vector2i(x, y))
	return out

func _ruang_dinding() -> Array:
	var floor := _ruang_floor()
	var out: Array = []
	for x in range(-3, 4):
		for y in range(-3, 4):
			var c := Vector2i(x, y)
			if not floor.has(c):
				out.append(c)
	return out

func _tiles_lurus() -> Dictionary:
	var floor_cells := _ruang_floor()
	floor_cells.append(Vector2i(0, -4))
	floor_cells.append(Vector2i(0, -3))
	var walls := _ruang_dinding()
	walls.erase(Vector2i(0, -3))
	for c in [Vector2i(-1, -4), Vector2i(1, -4), Vector2i(-1, -5), Vector2i(1, -5)]:
		walls.append(c)
	var tiles: Array = []
	for c in floor_cells:
		var v: Vector2i = c
		tiles.append({"x": v.x, "y": v.y, "jenis": 0, "hp": 1})
	for c in walls:
		var v2: Vector2i = c
		tiles.append({"x": v2.x, "y": v2.y, "jenis": 1, "hp": 3})
	tiles.append({"x": 0, "y": -5, "jenis": 2, "hp": 3})
	return {"tiles": tiles, "rancang": [], "padam_tanda": [], "baiki_tanda": []}

func _uji_enjin_sebenar() -> void:
	NetworkManager.inventori_tersimpan = [
		{"id": "item_0001", "kuantiti": 30},
		{"id": "item_0002", "kuantiti": 10},
	]
	NetworkManager.smelter_tersimpan = {}
	var akar := Node2D.new()
	akar.name = "LevelEnjinUji"
	add_child(akar)
	var bot := BotEnjinUji.new()
	bot.name = "BotEnjin"
	akar.add_child(bot)
	var bg = BUILD_GRID_SCRIPT.new()
	bg.name = "BuildGrid"
	akar.add_child(bg)
	var ast := ASTEROID_SCENE.instantiate() as Node2D
	ast.name = "Asteroid"
	akar.add_child(ast)
	var pemain := PemainEnjinUji.new()
	pemain.name = "Pemain"
	akar.add_child(pemain)
	pemain.global_position = Vector2(-24.0, -72.0)
	var sasaran := _tambah_smelter(akar, "SmelterNeutral", Vector2(8.0, 8.0), true)
	await get_tree().create_timer(0.05).timeout
	await get_tree().physics_frame
	await get_tree().physics_frame
	bg.muat_data_save(_tiles_lurus())
	var grid: Node = ast.call("grid_navigasi")
	if grid != null:
		grid.tanda_kotor()
	await get_tree().create_timer(0.05).timeout
	for i in 3:
		await get_tree().physics_frame
	bot._level = akar
	bot._pemain = pemain
	bot.bot_input_storage = INPUT_STORAGE_SCRIPT.new(bot)
	bot.bot_input_smelter = INPUT_SMELTER_SCRIPT.new(bot)
	var enjin = NAV_ENGINE_SCRIPT.new(bot)
	bot.bot_nav_storage = NAV_STORAGE_SCRIPT.new(bot, enjin)
	bot.bot_nav_smelter = NAV_SMELTER_SCRIPT.new(bot, enjin)
	bot.bot_gate_storage = GATE_STORAGE_SCRIPT.new(bot)
	bot.bot_nav_storage.grid_ready()
	var craft = CRAFT_SCRIPT.new(bot)
	var hasil: String = await craft.jalankan_state()
	_semak(hasil == "craft_dihantar" and bot._smelter == sasaran,
		"E1: enjin nav kongsi sebenar bawa bot luar base masuk pintu binaan ke smelter (hasil=%s)" % hasil)
	_semak(bot._pemain.global_position.distance_to(Vector2(8.0, 26.0)) <= 12.0,
		"E2: bot tiba dekat titik smelter dalam base (pos %.0f, %.0f)" % [bot._pemain.global_position.x, bot._pemain.global_position.y])
	_semak(bot._steel_diminta == 10, "E3: craft dihantar selepas laluan sebenar (diminta=%d)" % bot._steel_diminta)
	if bot.bot_input_storage != null:
		bot.bot_input_storage.lepas_semua_wasd()
	if bot.bot_input_smelter != null:
		bot.bot_input_smelter.lepas_semua_wasd()
	akar.queue_free()
	await _tunggu_frames(4)

func _jalan() -> void:
	_inventori_asal = NetworkManager.inventori_tersimpan.duplicate(true)
	_smelter_asal = NetworkManager.smelter_tersimpan.duplicate(true)
	await _uji_luar_base()
	await _uji_dalam_asteroid()
	await _uji_tiada_smelter()
	await _uji_keluar_base()
	await _uji_enjin_sebenar()
	NetworkManager.inventori_tersimpan = _inventori_asal
	NetworkManager.smelter_tersimpan = _smelter_asal
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
