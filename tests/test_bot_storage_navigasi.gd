extends Node2D

## Ujian navigasi modul storage bot guna GridNavigasi asteroid sedia ada:
## - Bot di luar base masuk ikut pintu (APPROACH->ALIGN->CROSS->INSIDE),
##   ikut lorong 1 tile lurus/bengkok, sampai dekat storage.
## - Pintu dipindah/dibina semula: bot cari paksi dan titik pintu baharu.
## - Bot yang sudah dalam base boleh keluar ikut pintu dan laluan luar.
## - 4 arah sahaja (tiada pepenjuru), tengah lorong/pintu dikunci.
## SP: default; MP: --mod=mp

const ASTEROID_SCENE := preload("res://scene/asteroid/Asteroid.tscn")
const BUILD_GRID_SCRIPT := preload("res://scene/level_3/build_system/BuildGrid.gd")
const NAV_SCRIPT := preload("res://bot/storage/BotNavStorage.gd")
const GATE_SCRIPT := preload("res://bot/storage/BotGateStorage.gd")
const INPUT_SCRIPT := preload("res://bot/storage/BotInputStorage.gd")
const STORAGE_SCRIPT := preload("res://bot/storage/BotStorage.gd")

const POS_STORAGE := Vector2(8.0, 8.0)
const JARAK_GUNA_UJIAN := 36.0

class PemainUjian extends CharacterBody2D:
	const LAJU := 60.0
	var jejak: Array = []
	var kira_diagonal: int = 0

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
		if absf(arah.x) > 0.01 and absf(arah.y) > 0.01:
			kira_diagonal += 1
		velocity = arah * LAJU
		move_and_slide()
		jejak.append(global_position)

class StorageUjian extends StaticBody2D:
	var simpanan: Array = [
		{"id": "item_0001", "nama": "Iron", "kuantiti": 0},
		{"id": "item_0002", "nama": "Ice", "kuantiti": 0},
		{"id": "item_0003", "nama": "Silica", "kuantiti": 0},
	]

	func _ready() -> void:
		add_to_group("Storage")
		collision_layer = 3
		collision_mask = 0
		var cs := CollisionShape2D.new()
		var segi := RectangleShape2D.new()
		segi.size = Vector2(30.0, 30.0)
		cs.shape = segi
		add_child(cs)

	func bilangan_storan(id_barang: String) -> int:
		for e in simpanan:
			if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_barang:
				return int(e.get("kuantiti", 0))
		return 0

class StorageRakam extends "res://bot/storage/BotStorage.gd":
	var hantar: Array = []
	func _hantar_storage_aksi(data: Dictionary) -> void:
		hantar.append(data.duplicate(true))
	func _tunggu_kemas_kini_storage(_s: Node2D, _id_item: String, _sebelum: int, _pindah: int) -> void:
		await bot.get_tree().physics_frame

class BotUjian extends Node:
	const JEJARI_LALUAN := 18.0
	const MASK_HALANGAN := 2 | 4 | 8 | 16 | 128
	const MASK_GRID := 2 | 4 | 16
	const JARAK_SAMPAI := 3.0
	const KOTAK_BASE_MIN := Vector2(36.0, 116.0)
	const KOTAK_BASE_MAKS := Vector2(252.0, 332.0)
	const KUNCI_AWAL := Vector2(144.0, 20.0)
	const KUNCI_WASD := [KEY_W, KEY_A, KEY_S, KEY_D]

	var mod_npc := false
	var npc_host = null
	var _pemain: Node2D = null
	var _level: Node = null
	var _gate: Node2D = null
	var _asteroid: Node2D = null
	var bot_input_storage
	var bot_nav_storage
	var bot_gate_storage
	var bot_storage = null
	var bot_pulih = null
	var bot_gate = null

	func _ready() -> void:
		add_to_group("BotPemain")

	func _di_base() -> bool:
		if _asteroid != null and is_instance_valid(_asteroid) and _pemain != null \
				and _asteroid.has_method("dalam_asteroid"):
			return bool(_asteroid.call("dalam_asteroid", _pemain.global_position))
		return false

	func _nama_state() -> String:
		return "BaseState" if _di_base() else "AngkasaState"

	func tenaga() -> float:
		return 100.0

	func _log(teks: String) -> void:
		print("  [BotUji] ", teks)

	func _tunggu(saat: float) -> void:
		await get_tree().create_timer(saat).timeout

	func kamus_meteorit() -> Dictionary:
		return {}

var MODE := "sp"
var lulus: bool = true

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mod="):
			MODE = arg.trim_prefix("--mod=")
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
	var floor := _ruang_floor()
	var out: Array = []
	for x in range(-3, 4):
		for y in range(-3, 4):
			var c := Vector2i(x, y)
			if not floor.has(c):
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

func _bent_layout() -> Dictionary:
	var floor_cells := _ruang_floor()
	for c in [Vector2i(-4, -3), Vector2i(-4, -2), Vector2i(-4, -1), Vector2i(-3, -1)]:
		floor_cells.append(c)
	var walls := _ruang_dinding()
	walls.erase(Vector2i(-3, -1))
	for c in [Vector2i(-5, -3), Vector2i(-5, -2), Vector2i(-5, -1),
			Vector2i(-4, 0), Vector2i(-5, -4), Vector2i(-3, -4)]:
		walls.append(c)
	return {"floor": floor_cells, "walls": walls, "doors": [Vector2i(-4, -4)]}

func _moved_layout() -> Dictionary:
	var floor_cells := _ruang_floor()
	floor_cells.append(Vector2i(0, -4))
	floor_cells.append(Vector2i(0, -3))
	var walls := _ruang_dinding()
	walls.erase(Vector2i(0, -3))
	walls.erase(Vector2i(3, 0))
	for c in [Vector2i(-1, -4), Vector2i(1, -4), Vector2i(-1, -5), Vector2i(1, -5),
			Vector2i(0, -5)]:
		walls.append(c)
	return {"floor": floor_cells, "walls": walls, "doors": [Vector2i(3, 0)]}

func _gap_tanpa_pintu_layout() -> Dictionary:
	var floor_cells := _ruang_floor()
	floor_cells.append(Vector2i(0, -4))
	var walls := _ruang_dinding()
	# Celah kosong 1 tile: tiada tile floor, tiada tile Door, tiada wall.
	walls.erase(Vector2i(0, -3))
	for c in [Vector2i(-1, -4), Vector2i(1, -4), Vector2i(-1, -5), Vector2i(1, -5)]:
		walls.append(c)
	return {"floor": floor_cells, "walls": walls, "doors": []}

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

func _bina_fixture(layout: Dictionary, mula_pemain: Vector2, ada_storage: bool = true) -> Dictionary:
	var akar := Node2D.new()
	akar.name = "LevelUji"
	add_child(akar)
	var bot := BotUjian.new()
	bot.name = "BotUji"
	akar.add_child(bot)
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
	var storage: Node2D = null
	if ada_storage:
		storage = StorageUjian.new()
		storage.name = "Storage"
		akar.add_child(storage)
		storage.global_position = POS_STORAGE
	await _tunggu(50)
	await _fizik(2)
	bg.muat_data_save(_tiles_dari(layout))
	var grid: Node = ast.call("grid_navigasi")
	if grid != null:
		grid.tanda_kotor()
	await _tunggu(40)
	await _fizik(3)
	bot._level = akar
	bot._asteroid = ast
	bot._pemain = pemain
	bot.bot_input_storage = INPUT_SCRIPT.new(bot)
	bot.bot_nav_storage = NAV_SCRIPT.new(bot)
	bot.bot_gate_storage = GATE_SCRIPT.new(bot)
	bot.bot_storage = STORAGE_SCRIPT.new(bot)
	bot.bot_nav_storage.grid_ready()
	return {
		"akar": akar, "bot": bot, "bg": bg, "ast": ast, "grid": grid,
		"pemain": pemain, "storage": storage,
	}

func _tutup_fixture(fx: Dictionary) -> void:
	var bot = fx.get("bot")
	if bot != null and bot.bot_input_storage != null:
		bot.bot_input_storage.lepas_semua_wasd()
	var akar = fx.get("akar")
	if akar != null and is_instance_valid(akar):
		akar.queue_free()
	await _tunggu(60)
	await _fizik(2)

func _jarak_terdekat_jejak(pemain: PemainUjian, titik: Vector2) -> float:
	var terbaik := INF
	for p in pemain.jejak:
		terbaik = minf(terbaik, (p as Vector2).distance_to(titik))
	return terbaik

func _semak_tengah_lorong(pemain: PemainUjian, x_tengah: float, y_min: float, y_maks: float, mesej: String) -> void:
	var maks_sisih := 0.0
	for p in pemain.jejak:
		var pos: Vector2 = p
		if pos.y >= y_min and pos.y <= y_maks and absf(pos.x - x_tengah) < 24.0:
			maks_sisih = maxf(maks_sisih, absf(pos.x - x_tengah))
	_semak(maks_sisih <= 2.0, "%s (sisihan maks %.2f px)" % [mesej, maks_sisih])

func _uji_lurus(tag: String) -> void:
	var fx := await _bina_fixture(_straight_layout(), Vector2(-24.0, -72.0))
	var bot = fx["bot"]
	var nav = bot.bot_nav_storage
	var gate = bot.bot_gate_storage
	var pemain: PemainUjian = fx["pemain"]
	var grid: Node = fx["grid"]
	await _tunggu(40)
	_semak(grid != null and grid.is_in_group("GridNavigasi"), "%s1: guna GridNavigasi asteroid sedia ada" % tag)
	var ditemui: Array = nav.discover_storage()
	_semak(ditemui.size() >= 1 and nav.storage_ditemui().has("8,8"),
		"%s2: DISCOVER simpan posisi dan kunci Storage (%d)" % [tag, ditemui.size()])
	_semak(nav.boleh_capai(POS_STORAGE),
		"%s3: boleh_capai tidak tolak sasaran dalam base masa bot di luar" % tag)
	var info: Dictionary = nav.cari_pintu(POS_STORAGE, true)
	_semak(bool(info.get("ok", false))
		and (info.get("dalam", Vector2.ZERO) as Vector2).distance_to(Vector2(8.0, -56.0)) <= 1.0
		and (info.get("luar", Vector2.ZERO) as Vector2).distance_to(Vector2(8.0, -88.0)) <= 1.0
		and absf((info.get("normal", Vector2.ZERO) as Vector2).y) > 0.9,
		"%s4: titik luar/tengah/dalam ikut paksi pintu sebenar (%s)" % [tag, str(info.get("normal", Vector2.ZERO))])
	var titik_luar: Vector2 = gate.titik_luar_pintu()
	var titik_dalam: Vector2 = gate.titik_dalam_pintu()
	_semak(titik_luar.distance_to(Vector2(8.0, -88.0)) <= 1.0
		and titik_dalam.distance_to(Vector2(8.0, -56.0)) <= 1.0,
		"%s5: API gate beri titik luar/dalam semasa" % tag)
	var tiba: bool = await nav.jalan_grid(POS_STORAGE, JARAK_GUNA_UJIAN, 18.0, "storage lurus")
	_semak(tiba, "%s6: bot mula luar base masuk pintu dan sampai dekat storage (%s)" % [tag, nav.fasa_semasa()])
	_semak(nav.dalam_base_fizikal(pemain.global_position),
		"%s7: bot kini di lantai dalam base" % tag)
	_semak(pemain.global_position.distance_to(POS_STORAGE) <= JARAK_GUNA_UJIAN,
		"%s8: berhenti dalam jarak guna storage (%.1f px)" % [tag, pemain.global_position.distance_to(POS_STORAGE)])
	_semak(nav.perlu_pintu_untuk(POS_STORAGE),
		"%s9: DISCOVER tandakan perlu lalu pintu" % tag)
	_semak(pemain.kira_diagonal == 0, "%s10: tiada gerakan pepenjuru (4 arah sahaja)" % tag)
	_semak_tengah_lorong(pemain, 8.0, -60.0, -34.0, "%s11: posisi dikunci ke tengah lorong 1 tile lurus" % tag)
	await _tutup_fixture(fx)

func _uji_bengkok(tag: String) -> void:
	var fx := await _bina_fixture(_bent_layout(), Vector2(-24.0, -72.0))
	var bot = fx["bot"]
	var nav = bot.bot_nav_storage
	var pemain: PemainUjian = fx["pemain"]
	await _tunggu(40)
	var info: Dictionary = nav.cari_pintu(POS_STORAGE, true)
	_semak(bool(info.get("ok", false))
		and (info.get("pusat", Vector2.ZERO) as Vector2).distance_to(Vector2(-56.0, -56.0)) <= 1.0
		and (info.get("dalam", Vector2.ZERO) as Vector2).distance_to(Vector2(-56.0, -40.0)) <= 1.0
		and (info.get("luar", Vector2.ZERO) as Vector2).distance_to(Vector2(-56.0, -72.0)) <= 1.0,
		"%s1: pintu bengkok ikut paksi sebenar" % tag)
	var tiba: bool = await nav.jalan_grid(POS_STORAGE, JARAK_GUNA_UJIAN, 20.0, "storage bengkok")
	_semak(tiba, "%s2: bot ikut lorong 1 tile bengkok sampai storage (%s)" % [tag, nav.fasa_semasa()])
	_semak(nav.dalam_base_fizikal(pemain.global_position),
		"%s3: bot berhenti di lantai dalam base" % tag)
	_semak(pemain.global_position.distance_to(POS_STORAGE) <= JARAK_GUNA_UJIAN,
		"%s4: dekat storage (%.1f px)" % [tag, pemain.global_position.distance_to(POS_STORAGE)])
	_semak(pemain.kira_diagonal == 0, "%s5: tiada potong sudut/pepenjuru" % tag)
	var dekat_bengkok := _jarak_terdekat_jejak(pemain, Vector2(-56.0, -8.0))
	_semak(dekat_bengkok <= 1.6,
		"%s6: sampai dekat pusat sel bengkok sebelum pusing (%.2f px)" % [tag, dekat_bengkok])
	await _tutup_fixture(fx)

func _uji_pintu_dipindah(tag: String) -> void:
	var fx := await _bina_fixture(_straight_layout(), Vector2(-24.0, -72.0))
	var bot = fx["bot"]
	var nav = bot.bot_nav_storage
	var bg = fx["bg"]
	var grid: Node = fx["grid"]
	var pemain: PemainUjian = fx["pemain"]
	await _tunggu(40)
	var info_lama: Dictionary = nav.cari_pintu(POS_STORAGE, true)
	_semak(bool(info_lama.get("ok", false))
		and (info_lama.get("pusat", Vector2.ZERO) as Vector2).distance_to(Vector2(8.0, -72.0)) <= 1.0,
		"%s1: pintu lama dikesan di paksi menegak" % tag)
	# Pindah pintu: celah atas ditutup, pintu baharu di dinding kanan (paksi mendatar).
	bg.muat_data_save(_tiles_dari(_moved_layout()))
	grid.tanda_kotor()
	await _tunggu(60)
	await _fizik(3)
	var info_baru: Dictionary = nav.cari_pintu(POS_STORAGE, true)
	_semak(bool(info_baru.get("ok", false))
		and (info_baru.get("pusat", Vector2.ZERO) as Vector2).distance_to(Vector2(56.0, 8.0)) <= 1.0
		and (info_baru.get("dalam", Vector2.ZERO) as Vector2).distance_to(Vector2(40.0, 8.0)) <= 1.0
		and (info_baru.get("luar", Vector2.ZERO) as Vector2).distance_to(Vector2(72.0, 8.0)) <= 1.0
		and absf((info_baru.get("normal", Vector2.ZERO) as Vector2).x) > 0.9,
		"%s2: bot ikut pintu baharu selepas dipindah/dibina semula (%s)" % [tag, str(info_baru.get("pusat", Vector2.ZERO))])
	_semak(str(grid.semak_sel(Vector2i(0, -5)).get("sebab", "")) == "dinding"
		and str(grid.semak_sel(Vector2i(3, 0)).get("sebab", "")) == "pintu",
		"%s3: grid asteroid dikemas kini untuk pintu baharu" % tag)
	var tiba: bool = await nav.jalan_grid(POS_STORAGE, JARAK_GUNA_UJIAN, 20.0, "storage pintu dipindah")
	_semak(tiba, "%s4: bot lalu pintu baharu dan sampai storage (%s)" % [tag, nav.fasa_semasa()])
	_semak(nav.dalam_base_fizikal(pemain.global_position)
		and pemain.global_position.distance_to(POS_STORAGE) <= JARAK_GUNA_UJIAN,
		"%s5: bot berada dalam base dekat storage" % tag)
	_semak(pemain.kira_diagonal == 0, "%s6: lintas pintu 4 arah tanpa pepenjuru" % tag)
	await _tutup_fixture(fx)

func _uji_keluar(tag: String) -> void:
	var fx := await _bina_fixture(_straight_layout(), Vector2(-24.0, -8.0))
	var bot = fx["bot"]
	var nav = bot.bot_nav_storage
	var gate = bot.bot_gate_storage
	var pemain: PemainUjian = fx["pemain"]
	await _tunggu(40)
	_semak(nav.dalam_base_fizikal(pemain.global_position),
		"%s1: bot mula di lantai dalam base" % tag)
	var keluar: bool = await gate.pergi_dan_guna_gate(true)
	_semak(keluar and not nav.dalam_base_fizikal(pemain.global_position),
		"%s2: bot dalam base keluar ikut pintu (%s)" % [tag, nav.fasa_semasa()])
	_semak(pemain.global_position.distance_to(Vector2(8.0, -88.0)) <= 2.0,
		"%s3: bot berhenti di titik luar pintu (%.1f, %.1f)" % [tag, pemain.global_position.x, pemain.global_position.y])
	_semak(pemain.kira_diagonal == 0, "%s4: keluar 4 arah tanpa pepenjuru" % tag)
	# Cuba laluan jalan_grid ke sasaran luar selepas masuk semula ke corridor.
	pemain.global_position = Vector2(-24.0, -8.0)
	await _fizik(2)
	var sasaran_luar := Vector2(40.0, -88.0)
	var tiba: bool = await nav.jalan_grid(sasaran_luar, 8.0, 16.0, "keluar ke luar")
	_semak(tiba and not nav.dalam_base_fizikal(pemain.global_position)
		and pemain.global_position.distance_to(sasaran_luar) <= 8.5,
		"%s5: laluan keluar ikut pintu kemudian A* ke sasaran luar" % tag)
	_semak(pemain.kira_diagonal == 0, "%s6: tiada pepenjuru sepanjang laluan keluar" % tag)
	await _tutup_fixture(fx)

func _uji_storage_simpan(tag: String) -> void:
	var fx := await _bina_fixture(_straight_layout(), Vector2(-24.0, -72.0))
	var bot = fx["bot"]
	var nav = bot.bot_nav_storage
	var storage = bot.bot_storage
	var pemain: PemainUjian = fx["pemain"]
	await _tunggu(40)
	var inv_simpan := NetworkManager.inventori_tersimpan.duplicate(true)
	NetworkManager.inventori_tersimpan = [{"id": "item_0001", "nama": "Iron", "kuantiti": 1}]
	_semak(storage.perlu_storage(), "%s1: storage perlu top-up dikesan" % tag)
	var hasil: String = await storage.jalankan_state()
	_semak(hasil != "gagal_jalan" and hasil != "tiada_storage" and hasil != "storage_hilang",
		"%s2: BotStorage jalankan_state sampai storage lalu top-up macam biasa (hasil=%s)" % [tag, hasil])
	_semak(nav.dalam_base_fizikal(pemain.global_position)
		and pemain.global_position.distance_to(POS_STORAGE) <= 72.5,
		"%s3: bot berhenti dalam jarak guna storage selepas laluan" % tag)
	_semak(pemain.kira_diagonal == 0, "%s4: tiada pepenjuru" % tag)
	NetworkManager.inventori_tersimpan = inv_simpan
	await _tutup_fixture(fx)

func _uji_batu(tag: String) -> void:
	var fx := await _bina_fixture(_straight_layout(), Vector2(-24.0, -72.0))
	var bot = fx["bot"]
	var nav = bot.bot_nav_storage
	var grid: Node = fx["grid"]
	var pemain: PemainUjian = fx["pemain"]
	await _tunggu(40)
	var sel_batu := Vector2i(9999, 9999)
	for x in range(0, 160):
		for y in range(0, 160, 4):
			var sem = grid.semak_sel(Vector2i(x, y))
			if str(sem.get("sebab", "")) == "batu_asteroid":
				sel_batu = Vector2i(x, y)
				break
		if sel_batu.x != 9999:
			break
	_semak(sel_batu.x != 9999, "%s1: jumpa sel batu asteroid sebenar dalam grid" % tag)
	if sel_batu.x != 9999:
		_semak(not nav._sel_boleh_lalu(grid, sel_batu, false),
			"%s2: _sel_boleh_lalu tolak batu_asteroid (sel %s)" % [tag, str(sel_batu)])
		_semak(not nav.walkable(grid.sel_untuk(grid.tengah_sel(sel_batu)), 16, false),
			"%s3: walkable tolak batu_asteroid" % tag)
	# Laluan dari luar ke storage tidak boleh mengandungi sel batu asteroid.
	var tiba: bool = await nav.jalan_grid(POS_STORAGE, JARAK_GUNA_UJIAN, 20.0, "storage batu")
	_semak(tiba, "%s4: bot masih boleh cari laluan sah tanpa potong batu (%s)" % [tag, nav.fasa_semasa()])
	var snap: Dictionary = nav.debug_snapshot()
	var bilangan_batu := 0
	for raw in snap.get("sel", []):
		var p := Vector2(float(raw[0]), float(raw[1]))
		var sem_p = grid.semak_sel(grid.sel_untuk(p))
		if str(sem_p.get("sebab", "")) == "batu_asteroid":
			bilangan_batu += 1
	_semak(bilangan_batu == 0, "%s5: waypoint laluan tiada sel batu asteroid" % tag)
	_semak(pemain.kira_diagonal == 0, "%s6: tiada pepenjuru melalui batu" % tag)
	await _tutup_fixture(fx)

func _uji_celah_tanpa_pintu(tag: String) -> void:
	var layout := _gap_tanpa_pintu_layout()
	var fx := await _bina_fixture(layout, Vector2(-24.0, -72.0))
	var bot = fx["bot"]
	var nav = bot.bot_nav_storage
	var bg = fx["bg"]
	var grid: Node = fx["grid"]
	var pemain: PemainUjian = fx["pemain"]
	await _tunggu(40)
	var ada_pintu := false
	var tiles = bg.get("_tile")
	if tiles is Dictionary:
		for gk in (tiles as Dictionary).keys():
			if int((tiles as Dictionary)[gk]) == 2:
				ada_pintu = true
	_semak(not ada_pintu and get_tree().get_nodes_in_group("Pintu").is_empty(),
		"%s1: tiada tile Door dan tiada node group Pintu" % tag)
	var sem_celah: Dictionary = grid.semak_sel(Vector2i(0, -3))
	_semak(str(sem_celah.get("sebab", "")) == "tiada_floor" and not bool(sem_celah.get("ada_floor", true)),
		"%s2: sel (0,-3) ialah celah kosong tiada floor (sebab=%s)" % [tag, str(sem_celah.get("sebab", ""))])
	_semak(nav._sel_boleh_lalu(grid, Vector2i(0, -3), false),
		"%s3: celah kosong 1 tile boleh dilalui tanpa Door" % tag)
	var tiba: bool = await nav.jalan_grid(POS_STORAGE, JARAK_GUNA_UJIAN, 20.0, "storage celah")
	_semak(tiba and nav.fasa_semasa() == "SELESAI",
		"%s4: jalan_grid berjaya ikut celah tanpa fasa pintu (fasa=%s)" % [tag, nav.fasa_semasa()])
	_semak(not nav.perlu_pintu_untuk(POS_STORAGE),
		"%s5: guna_door=false dan tiada keperluan pintu" % tag)
	_semak(nav.dalam_base_fizikal(pemain.global_position)
		and pemain.global_position.distance_to(POS_STORAGE) <= JARAK_GUNA_UJIAN,
		"%s6: bot sampai storage melalui celah 1 tile" % tag)
	var dekat_celah := _jarak_terdekat_jejak(pemain, Vector2(8.0, -40.0))
	_semak(dekat_celah <= 2.0,
		"%s7: laluan ikut pusat sel celah (sisihan %.2f px)" % [tag, dekat_celah])
	_semak(pemain.kira_diagonal == 0, "%s8: 4 arah tanpa pepenjuru" % tag)
	var snap: Dictionary = nav.debug_snapshot()
	_semak((snap.get("pintu", {}) as Dictionary).is_empty(),
		"%s9: data debug tiada titik pintu untuk laluan celah" % tag)
	await _tutup_fixture(fx)

func _uji_topup_tanpa_had(tag: String) -> void:
	var fx := await _bina_fixture(_straight_layout(), Vector2(8.0, -24.0))
	var bot = fx["bot"]
	var pemain: PemainUjian = fx["pemain"]
	var stor = fx["storage"]
	await _tunggu(40)
	var inv_simpan := NetworkManager.inventori_tersimpan.duplicate(true)
	NetworkManager.inventori_tersimpan = [
		{"id": "item_0001", "nama": "Iron", "kuantiti": 7},
		{"id": "item_0002", "nama": "Ice", "kuantiti": 3},
		{"id": "item_0003", "nama": "Silica", "kuantiti": 4},
	]
	stor.simpanan = [
		{"id": "item_0001", "nama": "Iron", "kuantiti": 150},
		{"id": "item_0002", "nama": "Ice", "kuantiti": 120},
		{"id": "item_0003", "nama": "Silica", "kuantiti": 100},
	]
	var st = StorageRakam.new(bot)
	bot.bot_storage = st
	await _tunggu(10)
	_semak(st.perlu_storage(),
		"%s1: storage >=100 masih perlu top-up bila bot ada item" % tag)
	var hasil: String = await st.jalankan_state()
	var jumlah_hantar := {}
	for m in st.hantar:
		if str(m.get("aksi", "")) == "simpan":
			jumlah_hantar[str(m.get("id", ""))] = int(m.get("jumlah", 0))
	_semak(st.hantar.size() == 3
			and int(jumlah_hantar.get("item_0001", 0)) == 7
			and int(jumlah_hantar.get("item_0002", 0)) == 3
			and int(jumlah_hantar.get("item_0003", 0)) == 4,
		"%s2: semua item bot dihantar penuh tanpa had 100 (hasil=%s hantar=%d %s)" % [
			tag, hasil, st.hantar.size(), str(jumlah_hantar)])
	_semak(hasil != "gagal_jalan" and hasil != "tiada_storage" and hasil != "storage_hilang",
		"%s3: aliran top-up tanpa had tidak gagal (hasil=%s)" % [tag, hasil])
	NetworkManager.inventori_tersimpan = inv_simpan
	await _tutup_fixture(fx)

func _uji_tiada_item_diam(tag: String) -> void:
	var fx := await _bina_fixture(_straight_layout(), Vector2(-24.0, -72.0))
	var bot = fx["bot"]
	var nav = bot.bot_nav_storage
	var pemain: PemainUjian = fx["pemain"]
	await _tunggu(40)
	var inv_simpan := NetworkManager.inventori_tersimpan.duplicate(true)
	NetworkManager.inventori_tersimpan = []
	var st = StorageRakam.new(bot)
	bot.bot_storage = st
	await _tunggu(10)
	var hasil: String = await st.jalankan_state()
	_semak(pemain.global_position.distance_to(POS_STORAGE) <= 74.0
			and pemain.global_position.distance_to(Vector2(-24.0, -72.0)) >= 25.0,
		"%s1: bot tanpa item tetap pergi sampai storage (pos=%.0f,%.0f gerak=%.0f)" % [
			tag, pemain.global_position.x, pemain.global_position.y,
			pemain.global_position.distance_to(Vector2(-24.0, -72.0))])
	_semak(st.hantar.is_empty() and hasil != "gagal_jalan" and hasil != "tiada_storage" and hasil != "storage_hilang",
		"%s2: tiada storage_aksi dihantar dan bukan gagal (hasil=%s hantar=%d)" % [
			tag, hasil, st.hantar.size()])
	var pos_1: Vector2 = pemain.global_position
	var hasil2: String = await st.jalankan_state()
	await _fizik(2)
	_semak(pemain.global_position.distance_to(pos_1) <= 1.0
			and st.hantar.is_empty() and hasil2 != "gagal_jalan" and hasil2 != "tiada_storage",
		"%s3: bot kekal diam dalam modul Storage (gerak=%.2f hasil=%s)" % [
			tag, pemain.global_position.distance_to(pos_1), hasil2])
	NetworkManager.inventori_tersimpan = inv_simpan
	await _tutup_fixture(fx)

func _uji_had_260(tag: String) -> void:
	var fx := await _bina_fixture(_straight_layout(), Vector2(8.0, -24.0))
	var bot = fx["bot"]
	var stor_dekat = fx["storage"]
	var stor_jauh := StorageUjian.new()
	stor_jauh.name = "StorageJauh"
	fx["akar"].add_child(stor_jauh)
	stor_jauh.global_position = Vector2(144.0 + 276.0, 20.0)
	await _tunggu(30)
	var st = StorageRakam.new(bot)
	bot.bot_storage = st
	var kunci: Vector2 = bot.KUNCI_AWAL
	_semak(st._dekat_asteroid(kunci + Vector2(260.0, 0.0), []),
		"%s1: had asteroid 260 px masih diterima di sempadan" % tag)
	_semak(not st._dekat_asteroid(kunci + Vector2(261.0, 0.0), []),
		"%s2: storage 261 px dari asteroid ditolak" % tag)
	var senarai: Array = st._cari_storage_asteroid()
	var ada_dekat := false
	var ada_jauh := false
	for s in senarai:
		if s == stor_dekat:
			ada_dekat = true
		if s == stor_jauh:
			ada_jauh = true
	_semak(ada_dekat and not ada_jauh,
		"%s3: senarai storage hanya ambil yang dalam 260 px (dekat=%s jauh=%s)" % [
			tag, str(ada_dekat), str(ada_jauh)])
	await _tutup_fixture(fx)

func _jalan() -> void:
	get_window().size = Vector2i(1280, 720)
	await _tunggu(40)
	if MODE == "mp":
		NetworkManager.aktif = true
	var tag := "MP" if MODE == "mp" else "SP"
	await _uji_lurus(tag)
	await _uji_bengkok(tag)
	await _uji_pintu_dipindah(tag)
	await _uji_keluar(tag)
	await _uji_storage_simpan(tag)
	await _uji_topup_tanpa_had(tag + "-TOP")
	await _uji_tiada_item_diam(tag + "-DIAM")
	await _uji_had_260(tag + "-J260")
	await _uji_batu(tag)
	await _uji_celah_tanpa_pintu(tag)
	if MODE == "mp":
		NetworkManager.aktif = false
		NetworkManager.inventori_tersimpan = []
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
