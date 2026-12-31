extends Node2D

## Ujian laluan penuh BotNav:
## W1: sasaran di sebalik dinding tanpa LOS -> A* grid, tidak langgar dinding,
##     waypoint dalam collider ditolak.
## D1: pintu binaan BuildGrid auto-buka jadi laluan biasa tanpa klik.
## P1: doorway permanen (group Pintu) pergi zon interaksi, klik sekali,
##     tunggu posisi berubah, sampai sisi lain. P2: cuba sekali lagi jika
##     klik pertama tidak mengubah posisi. P3: dua klik gagal -> false + log.

const BUILD_GRID_SCRIPT := preload("res://scene/level_3/build_system/BuildGrid.gd")
const NAV_SCRIPT := preload("res://bot/lombong/BotNavLombong.gd")

class PlayerUji extends CharacterBody2D:
	const LAJU := 90.0
	var jejak: Array = []
	var beku := false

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
		if beku:
			velocity = Vector2.ZERO
			move_and_slide()
			jejak.append(global_position)
			return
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
		jejak.append(global_position)

class InputUji extends RefCounted:
	var bot: Node
	var _ditekan: Dictionary = {}
	var klik_bil: int = 0
	var klik_akhir := Vector2.ZERO
	var pintu_klik = null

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

	func kunci_untuk_arah(arah: Vector2) -> Array:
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

	func kunci_arah_lapan(arah: Vector2) -> Array:
		if arah.length() < 0.01:
			return []
		var terbaik: Array = []
		var dot_terbaik := -2.0
		for i in 8:
			var sudut := float(i) * PI / 4.0
			var calon := Vector2.RIGHT.rotated(sudut)
			var d := arah.normalized().dot(calon)
			if d > dot_terbaik + 0.0001:
				dot_terbaik = d
				var k: Array = []
				var c: Vector2 = calon
				if c.x > 0.35:
					k.append(KEY_D)
				elif c.x < -0.35:
					k.append(KEY_A)
				if c.y > 0.35:
					k.append(KEY_S)
				elif c.y < -0.35:
					k.append(KEY_W)
				terbaik = k
		return terbaik

	func klik_dunia(pos_dunia: Vector2) -> void:
		klik_bil += 1
		klik_akhir = pos_dunia
		if pintu_klik != null and is_instance_valid(pintu_klik):
			pintu_klik.klik_oleh_bot(pos_dunia, bot._pemain)
		await bot.get_tree().physics_frame

class BotUji extends Node:
	const JEJARI_LALUAN := 18.0
	const MASK_HALANGAN := 2 | 4 | 8 | 16 | 128
	const MASK_GRID := 2 | 4 | 16
	const HAD_GRID := 1600
	const GRID_SIZES := [16, 8, 4]
	const JARAK_SAMPAI := 3.0
	const KOTAK_BASE_MIN := Vector2(36.0, 116.0)
	const KOTAK_BASE_MAKS := Vector2(252.0, 332.0)
	const KUNCI_WASD := [KEY_W, KEY_A, KEY_S, KEY_D]

	var mod_npc := false
	var npc_host = null
	var _pemain: Node2D = null
	var _level: Node = null
	var _gate = null
	var _asteroid: Node2D = null
	var bot_input_lombong = null
	var bot_input_storage = null
	var bot_nav_lombong = null
	var bot_nav_storage = null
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
		print("  [NavUji] ", teks)

class GridStubUji extends Node:
	func sel_untuk(p: Vector2) -> Vector2i:
		return Vector2i(int(floor(p.x / 16.0)), int(floor(p.y / 16.0)))

	func tengah_sel(sel: Vector2i) -> Vector2:
		return Vector2(float(sel.x) * 16.0 + 8.0, float(sel.y) * 16.0 + 8.0)

	func semak_sel(_sel: Vector2i) -> Dictionary:
		return {
			"sebab": "luar_asteroid", "dalam_asteroid": false,
			"ada_floor": false, "boleh_dilalui": true, "tersekat": false,
		}

	func versi_dinamik() -> int:
		return 0

	func tersekat_titik(_p: Vector2) -> bool:
		return false

class GridAsteroidUji extends Node:
	var laluan: PackedVector2Array = PackedVector2Array()
	func cari_laluan(_mula: Vector2, _sasaran: Vector2) -> PackedVector2Array:
		return laluan
	func versi_dinamik() -> int:
		return 0

class PintuPermanenUji extends StaticBody2D:
	var player_in_range := false
	var jumlah_digunakan := 0
	var pemain: Node2D = null
	var klik_sebenar := 0
	var gagal_klik := 0
	var teleport_ke := Vector2(0.0, -60.0)
	var zon_offset := Vector2(-11.0, -41.0)
	var zon_saiz := Vector2(22.0, 77.0)

	func _ready() -> void:
		add_to_group("Pintu")
		collision_layer = 2
		collision_mask = 0
		var cs := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(20.0, 12.5)
		cs.shape = r
		cs.position = Vector2(0.0, -8.0)
		add_child(cs)

	func _physics_process(_delta: float) -> void:
		if pemain != null and is_instance_valid(pemain):
			player_in_range = Rect2(global_position + zon_offset, zon_saiz).has_point(pemain.global_position)

	func klik_oleh_bot(pos: Vector2, pel: Node2D) -> void:
		if not player_in_range:
			return
		if not Rect2(global_position + zon_offset, zon_saiz).has_point(pos):
			return
		klik_sebenar += 1
		if gagal_klik > 0:
			gagal_klik -= 1
			return
		jumlah_digunakan += 1
		if pel != null and is_instance_valid(pel):
			pel.global_position = teleport_ke

var lulus := true

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _fizik(n: int = 2) -> void:
	for i in n:
		await get_tree().physics_frame

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _badan(ibu: Node, pos: Vector2, saiz: Vector2, lapisan: int = 2) -> StaticBody2D:
	var b := StaticBody2D.new()
	b.collision_layer = lapisan
	b.collision_mask = 0
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = saiz
	cs.shape = r
	b.add_child(cs)
	ibu.add_child(b)
	b.global_position = pos
	return b

func _sedia_bot(akar: Node, mula: Vector2) -> Dictionary:
	var bot := BotUji.new()
	bot.name = "BotUji"
	akar.add_child(bot)
	var pemain := PlayerUji.new()
	pemain.name = "Pemain"
	akar.add_child(pemain)
	pemain.global_position = mula
	var inp := InputUji.new(bot)
	bot.bot_input_lombong = inp
	bot.bot_input_storage = inp
	bot._pemain = pemain
	bot._level = akar
	bot.bot_nav_lombong = NAV_SCRIPT.new(bot)
	await _fizik(2)
	return {"bot": bot, "pemain": pemain, "nav": bot.bot_nav_lombong, "inp": inp, "akar": akar}

func _tutup_fx(fx: Dictionary) -> void:
	var bot = fx.get("bot")
	if bot != null and bot.bot_input_lombong != null:
		bot.bot_input_lombong.lepas_semua_wasd()
	var akar = fx.get("akar")
	if akar != null and is_instance_valid(akar):
		akar.queue_free()
	await _tunggu(120)
	await _fizik(2)

func _uji_dinding_tanpa_los() -> void:
	var akar := Node2D.new()
	akar.name = "FxDinding"
	add_child(akar)
	var dinding := _badan(akar, Vector2(60.0, 8.0), Vector2(16.0, 160.0))
	var fx := await _sedia_bot(akar, Vector2(0.0, 8.0))
	var bot = fx["bot"]
	var pemain: PlayerUji = fx["pemain"]
	var nav = fx["nav"]
	var e = nav._e()
	var sasaran := Vector2(120.0, 8.0)
	var rect_dinding := Rect2(52.0, -72.0, 16.0, 160.0)
	await _tunggu(100)
	_semak(not e._titik_terbang_bebas(Vector2(60.0, 8.0)),
		"W1: titik dalam collider dinding ditolak")
	var cari: Dictionary = e._cari_astar_fizik(sasaran)
	var path: Array = cari.get("path", [])
	var semua_selamat := not path.is_empty()
	var ada_lencong := false
	for p in path:
		var v: Vector2 = p
		if rect_dinding.has_point(v) or not e._titik_terbang_bebas(v):
			semua_selamat = false
		if absf(v.y - 8.0) > 40.0:
			ada_lencong = true
	_semak(semua_selamat and ada_lencong,
		"W2: A* dinding tanpa LOS guna laluan memutar, semua waypoint bebas collider (%d titik)" % path.size())
	var cari_dalam: Dictionary = e._cari_astar_fizik(Vector2(60.0, 8.0))
	var path_dalam: Array = cari_dalam.get("path", [])
	var dalam_selamat := true
	for p2 in path_dalam:
		if rect_dinding.has_point(p2 as Vector2):
			dalam_selamat = false
	_semak(not path_dalam.is_empty() and dalam_selamat,
		"W3: sasaran dalam dinding tidak diterima sebagai waypoint (%d titik)" % path_dalam.size())
	var ok: bool = await nav.pergi_ke(sasaran, {"mod": "fizik", "julat": 4.0, "maks": 12.0, "label": "dinding"})
	var langgar := false
	for p3 in pemain.jejak:
		if rect_dinding.has_point(p3 as Vector2):
			langgar = true
			break
	_semak(ok and not langgar and pemain.global_position.distance_to(sasaran) <= 4.5,
		"W4: bot sampai sasaran ikut A* tanpa langgar dinding (pos %.0f,%.0f langgar=%s)" % [
			pemain.global_position.x, pemain.global_position.y, str(langgar)])
	_semak(bot.bot_input_lombong.klik_bil == 0, "W5: tiada klik digunakan untuk laluan dinding")
	dinding.queue_free()
	await _tutup_fx(fx)

func _uji_pintu_bina_auto() -> void:
	var akar := Node2D.new()
	akar.name = "FxPintuBina"
	add_child(akar)
	var bg = BUILD_GRID_SCRIPT.new()
	bg.name = "BuildGrid"
	akar.add_child(bg)
	var pemain := PlayerUji.new()
	pemain.name = "Pemain"
	akar.add_child(pemain)
	pemain.global_position = Vector2(-300.0, 8.0)
	await _tunggu(400)
	await _fizik(3)
	var tiles: Array = []
	for x in range(-3, 4):
		tiles.append({"x": x, "y": 0, "jenis": 0, "hp": 1})
	for y in range(-5, 6):
		if y != 0:
			tiles.append({"x": 0, "y": y, "jenis": 1, "hp": 3})
	tiles.append({"x": 0, "y": 0, "jenis": 2, "hp": 3})
	bg.muat_data_save({"tiles": tiles, "rancang": [], "padam_tanda": [], "baiki_tanda": []})
	await _tunggu(250)
	await _fizik(3)
	var bot := BotUji.new()
	bot.name = "BotUji"
	akar.add_child(bot)
	var inp := InputUji.new(bot)
	bot.bot_input_lombong = inp
	bot.bot_input_storage = inp
	bot._pemain = pemain
	bot._level = akar
	bot.bot_nav_lombong = NAV_SCRIPT.new(bot)
	var nav = bot.bot_nav_lombong
	await _fizik(2)
	var e = nav._e()
	var pusat_pintu := Vector2(8.0, 8.0)
	e._grid_static.clear()
	_semak(e._pintu_bina_boleh(pusat_pintu),
		"D1: tile jenis 2 dikesan sebagai pintu binaan")
	_semak(not e._pintu_bina_terbuka(pusat_pintu),
		"D2: pintu binaan mula tertutup sebelum bot dekat")
	var sasaran := Vector2(300.0, 8.0)
	var cari: Dictionary = e._cari_astar_fizik(sasaran)
	var path: Array = cari.get("path", [])
	var lalu_pintu := false
	for p in path:
		if (p as Vector2).distance_to(pusat_pintu) <= 3.0:
			lalu_pintu = true
	_semak(not path.is_empty() and lalu_pintu,
		"D3: laluan A* melalui tile pintu binaan (%d titik, saiz %d)" % [path.size(), int(cari.get("size", 0))])
	var ok: bool = await nav.pergi_ke(sasaran, {"mod": "fizik", "julat": 4.0, "maks": 14.0, "label": "pintu binaan"})
	var dekat_pintu := INF
	for q in pemain.jejak:
		dekat_pintu = minf(dekat_pintu, (q as Vector2).distance_to(pusat_pintu))
	var langgar_dinding := false
	for w in [Rect2(0.0, -80.0, 16.0, 80.0), Rect2(0.0, 16.0, 16.0, 64.0)]:
		for q2 in pemain.jejak:
			if (w as Rect2).has_point(q2 as Vector2):
				langgar_dinding = true
				break
		if langgar_dinding:
			break
	_semak(ok and pemain.global_position.distance_to(sasaran) <= 4.5
			and dekat_pintu <= 2.5 and not langgar_dinding,
		"D4: bot lalu pintu binaan auto-buka tanpa klik (pos %.0f,%.0f dekat=%.1f)" % [
			pemain.global_position.x, pemain.global_position.y, dekat_pintu])
	_semak(inp.klik_bil == 0, "D5: pintu binaan dibuka automatik, tiada klik bot")
	await _tutup_fx({"bot": bot, "akar": akar})

func _jalan_asteroid_belakang(e, sasaran: Vector2, out: Dictionary) -> void:
	out["hasil"] = await e.jalan_grid_asteroid(sasaran, 4.0, 5.0, "ringkas asteroid")
	out["selesai"] = true

func _jalan_fizik_belakang(nav, sasaran: Vector2, label: String, out: Dictionary) -> void:
	out["hasil"] = await nav.pergi_ke(sasaran, {"mod": "fizik", "julat": 4.0, "tanpa_had": true, "label": label})
	out["selesai"] = true

func _uji_jauh_tanpa_had() -> void:
	var akar := Node2D.new()
	akar.name = "FxJauh"
	add_child(akar)
	var fx := await _sedia_bot(akar, Vector2(0.0, 8.0))
	var pemain: PlayerUji = fx["pemain"]
	var nav = fx["nav"]
	var e = nav._e()
	var bot = fx["bot"]
	await _tunggu(80)
	var sasaran := Vector2(600.0, 200.0)
	var out := {"selesai": false, "hasil": false, "wp_maks": 0}
	var t0 := Time.get_ticks_msec()
	_jalan_fizik_belakang(nav, sasaran, "jauh 600", out)
	while not bool(out.get("selesai", false)):
		var snap: Dictionary = e.debug_snapshot()
		var wp = snap.get("waypoint", [])
		if wp is Array and (wp as Array).size() > 0:
			out["wp_maks"] = maxi(int(out.get("wp_maks", 0)), (wp as Array).size())
		await get_tree().physics_frame
	var masa := float(Time.get_ticks_msec() - t0) / 1000.0
	_semak(bool(out.get("hasil", false)) and pemain.global_position.distance_to(sasaran) <= 4.5,
		"J1: perjalanan 600 px berjaya tanpa had masa (masa=%.1fs pos=%.0f,%.0f)" % [
			masa, pemain.global_position.x, pemain.global_position.y])
	_semak(masa >= 5.5,
		"J2: perjalanan jauh melangkaui had lama 5 saat (masa=%.1fs)" % masa)
	_semak(int(out.get("wp_maks", 0)) >= 1 and int(out.get("wp_maks", 0)) <= 2,
		"J3: debug path guna laluan ringkas, bukan A* penuh (maks %d waypoint)" % int(out.get("wp_maks", 0)))
	await _tutup_fx(fx)

func _uji_tersekat_fizik() -> void:
	var akar := Node2D.new()
	akar.name = "FxTersekat"
	add_child(akar)
	var fx := await _sedia_bot(akar, Vector2(0.0, 8.0))
	var pemain: PlayerUji = fx["pemain"]
	var nav = fx["nav"]
	var bot = fx["bot"]
	pemain.beku = true
	await _fizik(2)
	var pos0: Vector2 = pemain.global_position
	var t0 := Time.get_ticks_msec()
	var ok: bool = await nav.pergi_ke(Vector2(600.0, 8.0), {
		"mod": "fizik", "julat": 4.0, "tanpa_had": true, "label": "tersekat 600"})
	var masa := float(Time.get_ticks_msec() - t0) / 1000.0
	var ada_log := false
	for l in bot.log:
		if str(l).find("Tersekat") >= 0:
			ada_log = true
			break
	_semak(not ok and masa >= 2.0 and masa <= 12.0
			and pemain.global_position.distance_to(pos0) <= 2.0 and ada_log,
		"S1: bot tersekat betul gagal selepas tempoh stuck (masa=%.1fs ok=%s pos=%.1f,%.1f log=%s)" % [
			masa, str(ok), pemain.global_position.x, pemain.global_position.y, str(ada_log)])
	await _tutup_fx(fx)

func _uji_los_ringkas() -> void:
	var akar := Node2D.new()
	akar.name = "FxLos"
	add_child(akar)
	var fx := await _sedia_bot(akar, Vector2(0.0, 8.0))
	var bot = fx["bot"]
	var pemain: PlayerUji = fx["pemain"]
	var nav = fx["nav"]
	var e = nav._e()
	await _tunggu(80)
	# L1: laluan terbuka diringkaskan terus ke sasaran.
	var raw := [Vector2(20.0, 8.0), Vector2(40.0, 8.0), Vector2(60.0, 8.0), Vector2(80.0, 8.0)]
	var ringkas: Array = e._ringkaskan_laluan(raw, Vector2(120.0, 8.0))
	_semak(ringkas.size() == 1 and (ringkas.back() as Vector2).distance_to(Vector2(120.0, 8.0)) <= 0.5,
		"L1: laluan lurus terbuka diringkaskan terus ke sasaran (%d titik)" % ringkas.size())
	# L2: beberapa ray pada jejari bot mengesan halangan luar garisan tengah.
	var rintik := _badan(akar, Vector2(60.0, 14.0), Vector2(10.0, 8.0))
	await _fizik(2)
	_semak(not e._ada_los_lurus(Vector2(0.0, 8.0), Vector2(120.0, 8.0)),
		"L2: beberapa ray pada jejari bot mengesan halangan luar garisan tengah")
	rintik.queue_free()
	await _fizik(2)
	# L3: halangan mengekalkan bahagian A* yang memutar, ringkasan ikut LOS.
	var dinding := _badan(akar, Vector2(60.0, 0.0), Vector2(16.0, 160.0))
	await _fizik(2)
	var raw2 := [Vector2(20.0, 8.0), Vector2(40.0, 8.0), Vector2(40.0, -100.0), Vector2(80.0, -100.0), Vector2(120.0, 8.0)]
	var ringkas2: Array = e._ringkaskan_laluan(raw2, Vector2(120.0, 8.0))
	var semua_los := true
	var sebelum := Vector2(0.0, 8.0)
	for p in ringkas2:
		if not e._ada_los_lurus(sebelum, p as Vector2):
			semua_los = false
		sebelum = p as Vector2
	_semak(ringkas2.size() < raw2.size() and ringkas2.size() >= 2
			and (ringkas2.back() as Vector2).distance_to(Vector2(120.0, 8.0)) <= 0.5 and semua_los,
		"L3: halangan mengekalkan A* sebahagian dan ringkasan ikut LOS (%d -> %d titik)" % [raw2.size(), ringkas2.size()])
	dinding.queue_free()
	await _fizik(2)
	# L4: jalan_grid_asteroid guna laluan ringkas LOS.
	var ibu := Node2D.new()
	ibu.name = "AsteroidUji"
	ibu.add_to_group("Asteroid")
	akar.add_child(ibu)
	var grid := GridAsteroidUji.new()
	grid.name = "GridNavigasi"
	grid.add_to_group("GridNavigasi")
	ibu.add_child(grid)
	grid.laluan = PackedVector2Array([Vector2(20.0, 8.0), Vector2(40.0, 8.0), Vector2(60.0, 8.0), Vector2(80.0, 8.0), Vector2(100.0, 8.0)])
	await _fizik(2)
	pemain.global_position = Vector2(0.0, 8.0)
	var out := {"selesai": false, "hasil": false, "wp_maks": 0}
	_jalan_asteroid_belakang(e, Vector2(100.0, 8.0), out)
	while not bool(out.get("selesai", false)):
		var snap: Dictionary = e.debug_snapshot()
		var wp_ast = snap.get("waypoint", [])
		if wp_ast is Array and (wp_ast as Array).size() > 0:
			out["wp_maks"] = maxi(int(out.get("wp_maks", 0)), (wp_ast as Array).size())
		await get_tree().physics_frame
	_semak(bool(out.get("hasil", false)) and int(out.get("wp_maks", 0)) >= 1
			and int(out.get("wp_maks", 0)) <= 2,
		"L4: jalan_grid_asteroid guna laluan ringkas LOS (maks %d waypoint)" % int(out.get("wp_maks", 0)))
	grid.queue_free()
	ibu.queue_free()
	await _tutup_fx(fx)

func _bina_fx_pintu(nama: String, gagal_klik: int) -> Dictionary:
	var akar := Node2D.new()
	akar.name = nama
	add_child(akar)
	var grid_stub := GridStubUji.new()
	grid_stub.name = "GridNavigasiStub"
	grid_stub.add_to_group("GridNavigasi")
	akar.add_child(grid_stub)
	var fx := await _sedia_bot(akar, Vector2(0.0, 42.0))
	var bot = fx["bot"]
	var pemain: PlayerUji = fx["pemain"]
	var inp: InputUji = fx["inp"]
	var pintu := PintuPermanenUji.new()
	pintu.name = "Doorway"
	pintu.pemain = pemain
	pintu.gagal_klik = gagal_klik
	akar.add_child(pintu)
	pintu.global_position = Vector2(0.0, 0.0)
	bot._gate = pintu
	inp.pintu_klik = pintu
	await _fizik(3)
	return {"akar": akar, "bot": bot, "pemain": pemain, "nav": fx["nav"], "inp": inp, "pintu": pintu}

func _uji_pintu_permanen() -> void:
	# P1: klik sekali -> posisi berubah ke sisi lain.
	var fx := await _bina_fx_pintu("FxPintuPerm1", 0)
	var bot = fx["bot"]
	var pemain: PlayerUji = fx["pemain"]
	var nav = fx["nav"]
	var inp: InputUji = fx["inp"]
	var pintu: PintuPermanenUji = fx["pintu"]
	var info: Dictionary = nav._e().cari_pintu(Vector2.INF, false)
	_semak(bool(info.get("ok", false)) and bool(info.get("permanen", false))
			and (info.get("klik", Vector2.ZERO) as Vector2).distance_to(Vector2(0.0, -8.0)) <= 1.0,
		"P1: doorway permanen dikesan dengan titik interaksi bebas collider")
	var ok: bool = await nav._e().lintas_pintu(Vector2.INF, false, 10.0)
	_semak(ok and pemain.global_position.y < -20.0,
		"P2: doorway permanen klik sekali dan bot sampai sisi lain (pos %.0f,%.0f klik=%d)" % [
			pemain.global_position.x, pemain.global_position.y, pintu.klik_sebenar])
	_semak(pintu.klik_sebenar == 1 and inp.klik_bil >= 1 and pintu.jumlah_digunakan == 1,
		"P3: hanya satu klik dihantar ke doorway permanen (klik=%d digunakan=%d)" % [
			pintu.klik_sebenar, pintu.jumlah_digunakan])
	await _tutup_fx({"bot": bot, "akar": fx["akar"]})

	# P2: klik pertama tidak ubah posisi -> tunggu, cuba sekali lagi, berjaya.
	var fx2 := await _bina_fx_pintu("FxPintuPerm2", 1)
	var pemain2: PlayerUji = fx2["pemain"]
	var nav2 = fx2["nav"]
	var pintu2: PintuPermanenUji = fx2["pintu"]
	var ok2: bool = await nav2._e().lintas_pintu(Vector2.INF, false, 10.0)
	_semak(ok2 and pemain2.global_position.y < -20.0 and pintu2.klik_sebenar == 2,
		"P4: klik pertama gagal ubah posisi -> cuba sekali lagi berjaya (klik=%d pos %.0f,%.0f)" % [
			pintu2.klik_sebenar, pemain2.global_position.x, pemain2.global_position.y])
	await _tutup_fx({"bot": fx2["bot"], "akar": fx2["akar"]})

	# P3: dua klik gagal -> pulangkan false dan log sebab, tiada lompat modul.
	var fx3 := await _bina_fx_pintu("FxPintuPerm3", 2)
	var bot3 = fx3["bot"]
	var pemain3: PlayerUji = fx3["pemain"]
	var nav3 = fx3["nav"]
	var pintu3: PintuPermanenUji = fx3["pintu"]
	var ok3: bool = await nav3._e().lintas_pintu(Vector2.INF, false, 10.0)
	var ada_log := false
	for l in bot3.log:
		var s := str(l)
		if s.find("Pintu permanen") >= 0 and s.find("posisi tidak berubah") >= 0:
			ada_log = true
	_semak(not ok3 and pemain3.global_position.y > 0.0 and pintu3.klik_sebenar == 2 and ada_log,
		"P5: dua klik gagal -> false, posisi kekal, log sebab (klik=%d log=%s)" % [
			pintu3.klik_sebenar, str(ada_log)])
	await _tutup_fx({"bot": bot3, "akar": fx3["akar"]})

func _ready() -> void:
	call_deferred("_jalan")

func _jalan() -> void:
	get_window().size = Vector2i(1280, 720)
	await _tunggu(40)
	await _uji_dinding_tanpa_los()
	await _uji_los_ringkas()
	await _uji_jauh_tanpa_had()
	await _uji_tersekat_fizik()
	await _uji_pintu_bina_auto()
	await _uji_pintu_permanen()
	print("LULUS=%s" % str(lulus))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
