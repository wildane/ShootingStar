extends Node

## Ujian headless laluan bot ke storage asteroid:
## A1-A3: Bot di angkasa terbang masuk ke asteroid (poligon dalam) dan data
## debug path direkod dengan betul.
## B1-B3: pergi_dan_guna_gate(false) dari angkasa memilih laluan asteroid
## (bukan gate utama botbase) bila storage sasaran berada dalam asteroid.
## C1: pergi_dan_guna_gate(false) jika sudah dalam asteroid pulangkan true.

const ASTEROID_SCENE := preload("res://scene/asteroid/Asteroid.tscn")
const BUILD_GRID_SCRIPT := preload("res://scene/level_3/build_system/BuildGrid.gd")
const NAV_SCRIPT := preload("res://bot/storage/BotNavStorage.gd")
const GATE_SCRIPT := preload("res://bot/storage/BotGateStorage.gd")
const INPUT_SCRIPT := preload("res://bot/storage/BotInputStorage.gd")
const STORAGE_SCRIPT := preload("res://bot/storage/BotStorage.gd")

class PemainUjian extends CharacterBody2D:
	const LAJU := 120.0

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

class StorageUjian extends Node2D:
	var simpanan: Array = [
		{"id": "item_0001", "nama": "Iron", "kuantiti": 0},
		{"id": "item_0002", "nama": "Ice", "kuantiti": 0},
		{"id": "item_0003", "nama": "Silica", "kuantiti": 0},
	]

	func _ready() -> void:
		add_to_group("Storage")

	func bilangan_storan(id_barang: String) -> int:
		for e in simpanan:
			if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_barang:
				return int(e.get("kuantiti", 0))
		return 0

class BotUjian extends Node:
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

	var _pemain: Node2D = null
	var _level: Node = null
	var _gate: Node2D = null
	var bot_input_storage
	var bot_nav_storage
	var bot_gate_storage
	var bot_storage = null
	var bot_gate = null
	var bot_pulih = null
	var mod_npc := false
	var npc_host = null
	var _asteroid: Node2D = null
	var _generasi_teleport := 0

	func _ready() -> void:
		add_to_group("BotPemain")

	func _di_base() -> bool:
		if _asteroid != null and is_instance_valid(_asteroid) and _pemain != null:
			return bool(_asteroid.call("dalam_asteroid", _pemain.global_position))
		return false

	func _nama_state() -> String:
		return "AngkasaState"

	func tenaga() -> float:
		return 100.0

	func kamus_meteorit() -> Dictionary:
		return {}

	func _log(teks: String) -> void:
		print("  [BotUji] ", teks)

	func _tunggu(saat: float) -> void:
		await get_tree().create_timer(saat).timeout

	func lapor_debug_path(_sumber: String = "") -> void:
		pass

class FakeNavAsteroid extends RefCounted:
	var dipanggil := false
	var pos_akhir := Vector2(-256.0, 368.0)
	var bot = null
	func dalam_asteroid_fizik(c: Vector2) -> bool:
		return c.distance_to(pos_akhir) <= 120.0
	func sasaran_storage_dalam() -> Vector2:
		return pos_akhir
	func jalan_masuk_asteroid(_sasaran: Vector2 = Vector2.INF, _maks: float = 45.0) -> bool:
		dipanggil = true
		if bot != null and bot._pemain != null:
			bot._pemain.global_position = pos_akhir
			bot._in_base = true
		return true

class FakeGateNode extends Node2D:
	var player_in_range := false
	var klik := 0

class FakeBotGate extends RefCounted:
	func adalah_botbase() -> bool:
		return true
	func cari_gate() -> void:
		pass

class FakeBotGateStorage extends Node:
	var bot = null
	var _in_base := false
	var bot_gate = FakeBotGate.new()
	var bot_nav_storage = null
	var bot_nav_lombong = null
	var bot_pulih = null
	var bot_input_storage = null
	var bot_input_lombong = null
	var _pemain: Node2D = null
	var _gate: Node2D = null
	var bot_gate_storage = null
	var KUNCI_WASD := [KEY_W, KEY_A, KEY_S, KEY_D]
	func _di_base() -> bool:
		return _in_base
	func _nama_state() -> String:
		return "BaseState" if _in_base else "AngkasaState"
	func _log(teks: String) -> void:
		print("  [BotGateUji] ", teks)
	func tenaga() -> float:
		return 100.0

var lulus := true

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

func _uji_terbang_asteroid() -> void:
	var akar := Node2D.new()
	akar.name = "LevelUji"
	add_child(akar)
	var ast := ASTEROID_SCENE.instantiate() as Node2D
	ast.name = "Asteroid"
	akar.add_child(ast)
	ast.global_position = Vector2.ZERO
	var storage := StorageUjian.new()
	storage.name = "Storage"
	akar.add_child(storage)
	storage.global_position = Vector2(8.0, 8.0)
	var pemain := PemainUjian.new()
	pemain.name = "Pemain"
	akar.add_child(pemain)
	pemain.global_position = Vector2(260.0, 0.0)
	await _tunggu(60)
	await _fizik(3)
	var bot := BotUjian.new()
	bot.name = "BotUji"
	akar.add_child(bot)
	bot._level = akar
	bot._pemain = pemain
	bot.bot_input_storage = INPUT_SCRIPT.new(bot)
	bot.bot_nav_storage = NAV_SCRIPT.new(bot)
	bot.bot_gate_storage = GATE_SCRIPT.new(bot)
	var nav = bot.bot_nav_storage
	await _tunggu(40)
	_semak(nav.ada_asteroid() and not nav.dalam_asteroid_fizik(pemain.global_position),
		"A1: bot mula di angkasa luar asteroid")
	var tiba: bool = await nav.jalan_masuk_asteroid(Vector2(8.0, 8.0), 15.0)
	_semak(tiba and nav.dalam_asteroid_fizik(pemain.global_position),
		"A2: bot terbang masuk kawasan asteroid (pos %.0f,%.0f)" % [pemain.global_position.x, pemain.global_position.y])
	var snap: Dictionary = nav.debug_snapshot()
	var wp = snap.get("waypoint", [])
	_semak(wp is Array and (wp as Array).size() >= 2 and str(snap.get("fasa", "")) == "ASTEROID",
		"A3: data debug path ada waypoint dan fasa ASTEROID (%s, %d waypoint)" % [str(snap.get("fasa", "")), (wp as Array).size() if wp is Array else -1])
	bot.bot_input_storage.lepas_semua_wasd()
	akar.queue_free()
	await _tunggu(80)
	await _fizik(2)

func _uji_waypoint_dinding() -> void:
	var akar := Node2D.new()
	akar.name = "LevelUjiDinding"
	add_child(akar)
	var ast := ASTEROID_SCENE.instantiate() as Node2D
	ast.name = "Asteroid"
	akar.add_child(ast)
	ast.global_position = Vector2.ZERO
	var storage := StorageUjian.new()
	storage.name = "Storage"
	akar.add_child(storage)
	storage.global_position = Vector2(8.0, 8.0)
	var pemain := PemainUjian.new()
	pemain.name = "Pemain"
	akar.add_child(pemain)
	pemain.global_position = Vector2(260.0, 0.0)
	# Dinding pejal di antara pemerhati dan sasaran dalam asteroid.
	var dinding := StaticBody2D.new()
	dinding.name = "DindingUji"
	dinding.collision_layer = 2
	dinding.collision_mask = 0
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16.0, 120.0)
	cs.shape = rect
	dinding.add_child(cs)
	akar.add_child(dinding)
	dinding.global_position = Vector2(120.0, 0.0)
	await _tunggu(60)
	await _fizik(3)
	var bot := BotUjian.new()
	bot.name = "BotUjiDinding"
	akar.add_child(bot)
	bot._level = akar
	bot._asteroid = ast
	bot._pemain = pemain
	bot.bot_input_storage = INPUT_SCRIPT.new(bot)
	bot.bot_nav_storage = NAV_SCRIPT.new(bot)
	bot.bot_gate_storage = GATE_SCRIPT.new(bot)
	var nav = bot.bot_nav_storage
	await _tunggu(40)
	var e = nav._e()
	var titik_dalam: Vector2 = Vector2(120.0, 0.0)
	_semak(not e._titik_terbang_bebas(titik_dalam),
		"D1: waypoint dalam collider dinding ditolak")
	var dari: Vector2 = Vector2(220.0, 0.0)
	var ganti: Vector2 = e._cari_titik_ganti_terbang(dari, titik_dalam)
	_semak(ganti != Vector2.INF and e._titik_terbang_bebas(ganti) and e._los_terbang_bebas(dari, ganti),
		"D2: waypoint dalam dinding diganti dengan titik selamat + LOS (%.0f,%.0f)" % [ganti.x, ganti.y])
	var laluan: Array = e._laluan_terbang_asteroid(Vector2(8.0, 8.0), Vector2(260.0, 0.0))
	var semasa := Vector2(260.0, 0.0)
	var semua_selamat := not laluan.is_empty()
	var potong := false
	for p in laluan:
		var w: Vector2 = p
		if not e._titik_terbang_bebas(w):
			semua_selamat = false
		if not e._los_terbang_bebas(semasa, w):
			potong = true
		semasa = w
	_semak(semua_selamat and not potong,
		"D3: laluan masuk asteroid bebas collider dan tidak potong dinding (%d waypoint)" % laluan.size())
	bot.bot_input_storage.lepas_semua_wasd()
	akar.queue_free()
	await _tunggu(80)
	await _fizik(2)

func _uji_storage_penuh() -> void:
	var akar := Node2D.new()
	akar.name = "LevelUjiPenuh"
	add_child(akar)
	var bg = BUILD_GRID_SCRIPT.new()
	bg.name = "BuildGrid"
	akar.add_child(bg)
	var ast := ASTEROID_SCENE.instantiate() as Node2D
	ast.name = "Asteroid"
	akar.add_child(ast)
	ast.global_position = Vector2.ZERO
	var storage := StorageUjian.new()
	storage.name = "Storage"
	akar.add_child(storage)
	storage.global_position = Vector2(8.0, 8.0)
	var pemain := PemainUjian.new()
	pemain.name = "Pemain"
	akar.add_child(pemain)
	pemain.global_position = Vector2(260.0, 0.0)
	await _tunggu(60)
	await _fizik(2)
	var tiles: Array = []
	for x in range(-2, 3):
		for y in range(-2, 3):
			tiles.append({"x": x, "y": y, "jenis": 0, "hp": 1})
	bg.muat_data_save({"tiles": tiles, "rancang": [], "padam_tanda": [], "baiki_tanda": []})
	var grid: Node = ast.call("grid_navigasi")
	if grid != null:
		grid.tanda_kotor()
	await _tunggu(60)
	await _fizik(3)
	var bot := BotUjian.new()
	bot.name = "BotUjiPenuh"
	akar.add_child(bot)
	bot._level = akar
	bot._asteroid = ast
	bot._pemain = pemain
	bot.bot_input_storage = INPUT_SCRIPT.new(bot)
	bot.bot_nav_storage = NAV_SCRIPT.new(bot)
	bot.bot_gate_storage = GATE_SCRIPT.new(bot)
	bot.bot_storage = STORAGE_SCRIPT.new(bot)
	var inv_simpan := NetworkManager.inventori_tersimpan.duplicate(true)
	NetworkManager.inventori_tersimpan = [{"id": "item_0001", "nama": "Iron", "kuantiti": 1}]
	await _tunggu(40)
	_semak(bot.bot_nav_storage.dalam_base_fizikal(Vector2(8.0, 8.0)),
		"C0: storage berada di lantai dalam base asteroid")
	var hasil: String = await bot.bot_storage.jalankan_state()
	_semak(hasil != "gagal_jalan" and bot.bot_nav_storage.dalam_asteroid_fizik(pemain.global_position)
			and pemain.global_position.distance_to(Vector2(8.0, 8.0)) <= 72.5,
		"C1: aliran Storage penuh dari angkasa masuk asteroid dan sampai storage (hasil=%s pos=%.0f,%.0f)" % [
			hasil, pemain.global_position.x, pemain.global_position.y])
	NetworkManager.inventori_tersimpan = inv_simpan
	bot.bot_input_storage.lepas_semua_wasd()
	akar.queue_free()
	await _tunggu(80)
	await _fizik(2)

func _uji_gate_asteroid() -> void:
	var bot = FakeBotGateStorage.new()
	bot.name = "BotGateUji"
	add_child(bot)
	var pemain := Node2D.new()
	pemain.name = "Pemain"
	bot.add_child(pemain)
	pemain.global_position = Vector2(144.0, 128.0)
	var gate := FakeGateNode.new()
	gate.name = "Doorway"
	bot.add_child(gate)
	gate.global_position = Vector2(141.0, 186.0)
	var fake_nav = FakeNavAsteroid.new()
	fake_nav.bot = bot
	bot._pemain = pemain
	bot._gate = gate
	bot.bot_nav_storage = fake_nav
	bot.bot_gate_storage = GATE_SCRIPT.new(bot)
	bot._in_base = false
	var ok: bool = await bot.bot_gate_storage.pergi_dan_guna_gate(false)
	_semak(ok and fake_nav.dipanggil and bot._in_base and gate.klik == 0,
		"B1: gate masuk dari angkasa pilih laluan asteroid, bukan gate utama (ok=%s dipanggil=%s)" % [str(ok), str(fake_nav.dipanggil)])
	_semak(pemain.global_position.distance_to(Vector2(-256.0, 368.0)) <= 1.0,
		"B2: bot sampai dalam asteroid (pos %.0f,%.0f)" % [pemain.global_position.x, pemain.global_position.y])
	var terakhir: Dictionary = bot.bot_gate_storage.pintu_terakhir()
	_semak(str(terakhir.get("jenis", "")) == "asteroid"
			and (terakhir.get("pos", Vector2.INF) as Vector2).distance_to(Vector2(-256.0, 368.0)) <= 1.0,
		"B4: titik/gate masuk asteroid disimpan untuk guna semula (%s)" % str(terakhir.get("pos", Vector2.INF)))
	var dipanggil_sebelum: bool = fake_nav.dipanggil
	fake_nav.dipanggil = false
	var ok2: bool = await bot.bot_gate_storage.pergi_dan_guna_gate(false)
	_semak(ok2 and not fake_nav.dipanggil and gate.klik == 0 and dipanggil_sebelum,
		"B3: jika sudah dalam asteroid, gate tidak bergerak semula")
	bot.queue_free()
	await _tunggu(60)
	await _fizik(2)

func _jalan() -> void:
	get_window().size = Vector2i(1280, 720)
	await _tunggu(40)
	await _uji_terbang_asteroid()
	await _uji_waypoint_dinding()
	await _uji_gate_asteroid()
	await _uji_storage_penuh()
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
