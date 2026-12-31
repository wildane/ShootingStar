extends RefCounted

## Navigasi modul storage: guna GridNavigasi asteroid sedia ada (group
## GridNavigasi, sel 16 px). Tiada grid sendiri; semua semakan sel melalui API
## grid. Pergerakan hanya 4 arah menggunakan WASD satu paksi, tiada pepenjuru.
## Aliran lintas pintu: DISCOVER -> APPROACH -> ALIGN -> CROSS -> INSIDE.

const SEL := 16.0
const JENIS_PINTU := 2
const ARAH4: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const TOL_PUSAT := 1.0
const TOL_KUNCI := 1.2
const MASA_SEKAT_MS := 300
const BIL_CUBA_MAKS := 2
const MASA_UNDUR := 0.14
const JEJARI_AKTOR := 8.0
const MASK_AKTOR := 1 | 128

var bot: Node

var _ruang: PhysicsDirectSpaceState2D = null
var _bentuk_grid := CircleShape2D.new()
var _debug_grid := false
var _grid: Node = null
var _fasa := "IDLE"
var _storage_pos: Dictionary = {}
var _perlu_pintu: Dictionary = {}
var _pintu_semasa: Dictionary = {}
var _cache_aktor: Dictionary = {}
var _cache_aktor_frame: int = -1
var _cache_semak: Dictionary = {}
var _cache_semak_grid_id: int = 0
var _cache_semak_frame: int = -1
var _cache_semak_versi: int = -1
var _debug_waypoint: Array = []
var _debug_sel: Array = []
var _debug_pintu: Dictionary = {}
var _debug_pintu_arah := ""

func _gen_bot() -> int:
	if bot != null and is_instance_valid(bot) and "_generasi_teleport" in bot:
		return int(bot.get("_generasi_teleport"))
	return 0

func _dibatalkan(gen: int) -> bool:
	if bot != null and is_instance_valid(bot) and "_generasi_teleport" in bot:
		return gen != int(bot.get("_generasi_teleport"))
	return false

func reset_selepas_teleport() -> void:
	_debug_waypoint.clear()
	_debug_sel.clear()
	_debug_pintu = {}
	_debug_pintu_arah = ""
	_fasa = "IDLE"
	_pintu_semasa = {}
	_perlu_pintu.clear()
	_cache_aktor.clear()
	_cache_semak.clear()
	_cache_semak_grid_id = 0
	_cache_semak_frame = -1
	_cache_semak_versi = -1

func _init(b: Node) -> void:
	bot = b
	_bentuk_grid.radius = bot.JEJARI_LALUAN

# ---- GRID ASTEROID SEDIA ADA ----
func _cari_grid() -> Node:
	if _grid != null and is_instance_valid(_grid) and _grid.is_inside_tree():
		return _grid
	_grid = null
	if bot == null or not is_instance_valid(bot) or not bot.is_inside_tree():
		return null
	var calon: Node = null
	for g in bot.get_tree().get_nodes_in_group("GridNavigasi"):
		if not is_instance_valid(g) or not g.has_method("semak_sel"):
			continue
		var ibu := g.get_parent()
		if ibu != null and ibu.is_in_group("Asteroid"):
			_grid = g
			return _grid
		if calon == null:
			calon = g
	_grid = calon
	return _grid

func grid() -> Node:
	return _cari_grid()

func ada_grid() -> bool:
	return _cari_grid() != null

func fasa_semasa() -> String:
	return _fasa

func pintu_semasa() -> Dictionary:
	return _pintu_semasa

func grid_ready() -> void:
	var g := _cari_grid()
	if _debug_grid:
		bot._log("Nav storage: grid=%s" % ("ada" if g != null else "tiada"))

func _set_fasa(f: String) -> void:
	if _fasa == f:
		return
	_fasa = f
	_lapor_debug()

func _lapor_debug() -> void:
	if bot != null and is_instance_valid(bot) and bot.has_method("lapor_debug_path"):
		bot.call("lapor_debug_path", "storage")

func debug_snapshot() -> Dictionary:
	var wp: Array = []
	for p in _debug_waypoint:
		if p is Vector2:
			wp.append([float((p as Vector2).x), float((p as Vector2).y)])
	var sel_pts: Array = []
	for c in _debug_sel:
		if c is Vector2:
			sel_pts.append([float((c as Vector2).x), float((c as Vector2).y)])
	var pintu := {}
	if bool(_debug_pintu.get("ok", false)):
		for k in ["luar", "tengah", "dalam"]:
			var v = _debug_pintu.get(k, null)
			if v is Vector2:
				pintu[k] = [float((v as Vector2).x), float((v as Vector2).y)]
	return {"fasa": _fasa, "waypoint": wp, "sel": sel_pts, "pintu": pintu, "pintu_arah": _debug_pintu_arah}

func debug_bersih() -> void:
	_debug_waypoint.clear()
	_debug_sel.clear()
	_debug_pintu = {}
	_debug_pintu_arah = ""
	_fasa = "IDLE"
	_lapor_debug()

func debug_selesai_pintu() -> void:
	_debug_waypoint.clear()
	_debug_sel.clear()
	_debug_pintu = {}
	_debug_pintu_arah = ""
	_pintu_semasa = {}
	_fasa = "IDLE"
	_lapor_debug()

func _kunci_titik(pos: Vector2) -> String:
	return "%d,%d" % [int(round(pos.x)), int(round(pos.y))]

func discover_storage() -> Array:
	_storage_pos.clear()
	var hasil: Array = []
	if bot == null or not is_instance_valid(bot) or not bot.is_inside_tree():
		return hasil
	for s in bot.get_tree().get_nodes_in_group("Storage"):
		if not (s is Node2D) or not is_instance_valid(s) or s.is_queued_for_deletion():
			continue
		var n := s as Node2D
		var pos := n.global_position
		var kunci := _kunci_titik(pos)
		var entri := {"pos": pos, "kunci": kunci, "node": n}
		_storage_pos[kunci] = entri
		hasil.append(entri)
	return hasil

func storage_ditemui() -> Dictionary:
	return _storage_pos

func perlu_pintu_untuk(sasaran: Vector2) -> bool:
	return bool(_perlu_pintu.get(_kunci_titik(sasaran), false))

func sasaran_storage_dalam() -> Vector2:
	discover_storage()
	var pos_bot: Vector2 = bot._pemain.global_position if bot._pemain != null and is_instance_valid(bot._pemain) else Vector2.ZERO
	var terbaik := Vector2.INF
	var jarak_terbaik := INF
	for k in _storage_pos:
		var e: Dictionary = _storage_pos[k]
		var p: Vector2 = e.get("pos", Vector2.ZERO)
		if not dalam_base_fizikal(p):
			continue
		var d: float = pos_bot.distance_to(p)
		if d < jarak_terbaik:
			jarak_terbaik = d
			terbaik = p
	return terbaik

# ---- FIZIK & RUANG ----
func ruang_fizik() -> PhysicsDirectSpaceState2D:
	var w: World2D = null
	if bot._pemain != null and is_instance_valid(bot._pemain) and bot._pemain.is_inside_tree():
		w = bot._pemain.get_world_2d()
	if w == null and bot._level != null and bot._level.is_inside_tree():
		w = bot._level.get_world_2d()
	if w != null:
		_ruang = w.direct_space_state
	return _ruang

func raycast_halangan(pos: Vector2, arah: Vector2, jarak: float) -> bool:
	var ruang := ruang_fizik()
	if ruang == null or arah.length() < 0.001:
		return false
	var n := arah.normalized()
	var query := PhysicsRayQueryParameters2D.create(pos + n * 2.0, pos + n * (jarak + bot.JEJARI_LALUAN), bot.MASK_HALANGAN)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	if bot._pemain is CollisionObject2D:
		query.exclude = [(bot._pemain as CollisionObject2D).get_rid()]
	return not ruang.intersect_ray(query).is_empty()

func ada_halangan_di(pos: Vector2, mask: int = bot.MASK_GRID, radius: float = -1.0) -> bool:
	var ruang := ruang_fizik()
	if ruang == null:
		return false
	var guna_radius: float = bot.JEJARI_LALUAN if radius < 0.0 else radius
	var bentuk: Shape2D = _bentuk_grid
	if absf(guna_radius - _bentuk_grid.radius) > 0.01:
		var b := CircleShape2D.new()
		b.radius = guna_radius
		bentuk = b
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = bentuk
	query.transform = Transform2D(0.0, pos)
	query.collision_mask = mask
	query.collide_with_areas = false
	query.collide_with_bodies = true
	if bot._pemain is CollisionObject2D:
		query.exclude = [(bot._pemain as CollisionObject2D).get_rid()]
	return not ruang.intersect_shape(query, 1).is_empty()

func halangan_di(pos: Vector2) -> bool:
	return ada_halangan_di(pos, bot.MASK_HALANGAN, 8.0)

func _ada_aktor_dinamik(pos: Vector2) -> bool:
	var ruang := ruang_fizik()
	if ruang == null:
		return false
	var query := PhysicsShapeQueryParameters2D.new()
	var bentuk := CircleShape2D.new()
	bentuk.radius = JEJARI_AKTOR
	query.shape = bentuk
	query.transform = Transform2D(0.0, pos)
	query.collision_mask = MASK_AKTOR
	query.collide_with_areas = false
	query.collide_with_bodies = true
	if bot._pemain is CollisionObject2D:
		query.exclude = [(bot._pemain as CollisionObject2D).get_rid()]
	return not ruang.intersect_shape(query, 1).is_empty()

func _semak_sel_grid(g: Node, sel: Vector2i) -> Dictionary:
	# Cache ikut grid + versi + bingkai fizik. Kemas grid (berat) hanya dipanggil
	# sekali setiap bingkai/versi, bukan untuk setiap sel dalam carian A*.
	var gid: int = g.get_instance_id()
	var frame: int = Engine.get_physics_frames()
	if gid != _cache_semak_grid_id:
		_cache_semak.clear()
		_cache_semak_grid_id = gid
		_cache_semak_versi = -1
		_cache_semak_frame = -1
	if frame != _cache_semak_frame:
		_cache_semak_frame = frame
		var versi: int = int(g.call("versi_dinamik")) if g.has_method("versi_dinamik") else 0
		if versi != _cache_semak_versi:
			_cache_semak.clear()
			_cache_semak_versi = versi
	if not _cache_semak.has(sel):
		var sem = g.call("semak_sel", sel)
		if typeof(sem) != TYPE_DICTIONARY:
			return {}
		_cache_semak[sel] = sem
	return _cache_semak.get(sel, {}) as Dictionary

func _sel_ada_floor(g: Node, sel: Vector2i) -> bool:
	var sem := _semak_sel_grid(g, sel)
	return bool(sem.get("ada_floor", false))

func _sel_boleh_lalu(g: Node, sel: Vector2i, guna_door: bool = false) -> bool:
	var sem := _semak_sel_grid(g, sel)
	var sebab := str(sem.get("sebab", ""))
	if sebab == "":
		return true
	if sebab == "pintu":
		return guna_door
	if sebab == "batu_asteroid" or sebab == "dinding" or sebab == "perabot" or sebab == "halangan":
		# Batu asteroid pejal dan penghalang statik tidak boleh dilalui A*.
		return false
	if sebab == "luar_asteroid":
		# Ruang luar asteroid dibenarkan untuk bergerak di luar; batu asteroid
		# kekal dihalang oleh cabang "batu_asteroid" di atas.
		return true
	if sebab == "tiada_floor":
		# Tanpa tile lantai tetapi tiada collider pejal sebenar di pusat sel
		# (contoh celah kosong 1 tile tanpa Door) boleh dilalui secara fizik.
		if not bool(sem.get("dalam_asteroid", false)):
			return true
		var pusat: Vector2 = g.call("tengah_sel", sel)
		return not ada_halangan_di(pusat, bot.MASK_HALANGAN, 2.0)
	if sebab == "dinamik":
		# Grid menandakan sel lantai berhampiran dinding statik sebagai "dinamik"
		# kerana ruang lega JEJARI_AGEN. Sel itu tetap boleh dilalui jika tiada
		# badan pemain/mob sebenar di pusat sel.
		if bool(sem.get("ada_floor", false)):
			var frame := Engine.get_physics_frames()
			if frame != _cache_aktor_frame:
				_cache_aktor.clear()
				_cache_aktor_frame = frame
			if not _cache_aktor.has(sel):
				_cache_aktor[sel] = _ada_aktor_dinamik(g.call("tengah_sel", sel))
			return not bool(_cache_aktor[sel])
		return false
	return false

func _dalam_base_raycast(c: Vector2, jarak: float = 300.0) -> bool:
	# Sandaran untuk base utama yang tiada lantai BuildGrid di atas asteroid.
	var ruang := ruang_fizik()
	if ruang == null:
		return di_base()
	var exclude: Array = []
	if bot._pemain is CollisionObject2D:
		exclude.append((bot._pemain as CollisionObject2D).get_rid())
	if bot._gate is CollisionObject2D:
		exclude.append((bot._gate as CollisionObject2D).get_rid())
	var arah8: Array = [
		Vector2.UP, Vector2(1, -1).normalized(), Vector2.RIGHT, Vector2(1, 1).normalized(),
		Vector2.DOWN, Vector2(-1, 1).normalized(), Vector2.LEFT, Vector2(-1, -1).normalized(),
	]
	for arah in arah8:
		var q := PhysicsRayQueryParameters2D.create(c, c + (arah as Vector2) * jarak, 2)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		q.exclude = exclude
		if ruang.intersect_ray(q).is_empty():
			return false
	return true

func dalam_base_fizikal(c: Vector2) -> bool:
	var g := _cari_grid()
	if g != null:
		var sem := _semak_sel_grid(g, g.call("sel_untuk", c))
		if bool(sem.get("dalam_asteroid", false)):
			# Dalam base asteroid = berada di sel lantai sebenar, bukan kotak
			# kasar atau lubang pintu. Sel perabot yang berlantai dikira dalam.
			return bool(sem.get("ada_floor", false))
	return _dalam_base_raycast(c)

## Adakah titik ini di dalam kawasan asteroid (poligon dalam batu)?
func dalam_asteroid_fizik(c: Vector2) -> bool:
	var g := _cari_grid()
	if g != null and g.has_method("_dalam_asteroid"):
		return bool(g.call("_dalam_asteroid", c))
	return false

func ada_asteroid() -> bool:
	var g := _cari_grid()
	return g != null and g.has_method("_dalam_asteroid")

func _pusat_asteroid() -> Vector2:
	var g := _cari_grid()
	if g == null:
		return Vector2.ZERO
	var p = g.get("_poligon_dalam_dunia")
	if p is PackedVector2Array and (p as PackedVector2Array).size() >= 3:
		var jumlah := Vector2.ZERO
		for pt in (p as PackedVector2Array):
			jumlah += pt
		return jumlah / float((p as PackedVector2Array).size())
	var ibu = g.get_parent()
	if ibu is Node2D:
		return (ibu as Node2D).global_position
	return Vector2.ZERO

func _jejari_asteroid() -> float:
	var g := _cari_grid()
	if g == null:
		return 120.0
	var pusat := _pusat_asteroid()
	var p = g.get("_poligon_dalam_dunia")
	if p is PackedVector2Array:
		var r := 0.0
		for pt in (p as PackedVector2Array):
			r = maxf(r, pusat.distance_to(pt))
		if r > 0.0:
			return r
	return 120.0

func _dekat_kotak_base_utama(c: Vector2) -> bool:
	return c.x >= bot.KOTAK_BASE_MIN.x - 60.0 and c.x <= bot.KOTAK_BASE_MAKS.x + 60.0 \
		and c.y >= bot.KOTAK_BASE_MIN.y - 80.0 and c.y <= bot.KOTAK_BASE_MAKS.y + 80.0

## Pilih titik masuk di dalam asteroid yang bebas halangan fizikal dan ada
## laluan grid ke sasaran. Asteroid tiada kolider batu, jadi bot boleh terbang
## terus menembusi batu dari angkasa untuk masuk ke kawasan dalamnya.
func _calon_titik_asteroid(sasaran: Vector2) -> Vector2:
	if bot == null or bot._pemain == null or not is_instance_valid(bot._pemain):
		return Vector2.INF
	var g := _cari_grid()
	if g == null or not g.has_method("_dalam_asteroid"):
		return Vector2.INF
	var pos_bot: Vector2 = bot._pemain.global_position
	var pusat := _pusat_asteroid()
	var jejari := _jejari_asteroid()
	var arah := pos_bot - pusat
	if arah.length() < 1.0:
		arah = Vector2.RIGHT
	var sudut_asas := arah.angle()
	var calon: Array = []
	for frac in [0.92, 0.78, 0.6, 0.4, 0.22]:
		for off in [0.0, 0.2, -0.2, 0.4, -0.4, 0.7, -0.7, 1.0, -1.0, 1.4, -1.4, 1.8, -1.8, 2.4, -2.4, PI]:
			var c: Vector2 = pusat + Vector2.RIGHT.rotated(sudut_asas + float(off)) * jejari * float(frac)
			if not bool(g.call("_dalam_asteroid", c)):
				continue
			if ada_halangan_di(c, bot.MASK_HALANGAN, 10.0):
				continue
			var sel = g.call("sel_untuk", c)
			if not _sel_boleh_lalu(g, sel, false):
				continue
			calon.append(c)
	if calon.is_empty():
		return Vector2.INF
	# Utamakan calon yang ada laluan grid terus ke sasaran.
	for c in calon:
		if sasaran != Vector2.INF and not _cari_laluan_grid(g, c, sasaran, false, false).is_empty():
			return c
	# Jika tiada laluan terus (perlu pintu), pilih yang paling dekat dengan bot.
	var terbaik: Vector2 = calon[0]
	var jarak_terbaik := pos_bot.distance_to(terbaik)
	for c in calon:
		var d: float = pos_bot.distance_to(c)
		if d < jarak_terbaik:
			jarak_terbaik = d
			terbaik = c
	return terbaik

## Terbang dalam angkasa (8 arah WASD) ke satu titik. Kelajuan jet lebih
## perlahan daripada jalan base, jadi masa diberi longgar oleh pemanggil.
func _terbang_ke(titik: Vector2, julat: float, maks_saat: float) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain) or bot.bot_input_storage == null:
		return false
	var gen := _gen_bot()
	var akhir := Time.get_ticks_msec() + int(maks_saat * 1000.0)
	var pos_semak: Vector2 = bot._pemain.global_position
	var masa_semak := Time.get_ticks_msec()
	var sisi := 1
	while Time.get_ticks_msec() < akhir:
		if _dibatalkan(gen):
			_lepas_semua()
			return false
		if not _boleh_terus(akhir):
			return false
		var pos: Vector2 = bot._pemain.global_position
		if pos.distance_to(titik) <= julat:
			_lepas_semua()
			return true
		var arah: Vector2 = (titik - pos).normalized()
		if arah.length() < 0.01:
			break
		bot.bot_input_storage.tekan_wasd(bot.bot_input_storage.kunci_untuk_arah(arah))
		await bot.get_tree().physics_frame
		if Time.get_ticks_msec() - masa_semak >= 320:
			var pos2: Vector2 = bot._pemain.global_position
			if pos2.distance_to(pos_semak) < 1.2:
				# Tersekat (cth dinding base utama): cuba arah pusing siku.
				_lepas_semua()
				var sudut := arah.angle()
				var jumpa := false
				for s in [sisi, -sisi]:
					for step in [0.6, 1.1, 1.57]:
						var a: Vector2 = Vector2.RIGHT.rotated(sudut + float(step) * float(s))
						bot.bot_input_storage.tekan_wasd(bot.bot_input_storage.kunci_untuk_arah(a))
						var p_awal: Vector2 = bot._pemain.global_position
						for f in 14:
							await bot.get_tree().physics_frame
							if _dibatalkan(gen) or not _boleh_terus(akhir):
								_lepas_semua()
								return false
						_lepas_semua()
						if bot._pemain.global_position.distance_to(p_awal) >= 2.0:
							jumpa = true
							break
					if jumpa:
						break
				if not jumpa:
					sisi = -sisi
				pos_semak = bot._pemain.global_position
				masa_semak = Time.get_ticks_msec()
			else:
				pos_semak = pos2
				masa_semak = Time.get_ticks_msec()
	_lepas_semua()
	return bot._pemain != null and is_instance_valid(bot._pemain) and bot._pemain.global_position.distance_to(titik) <= julat + 6.0

## Laluan dari angkasa/base utama ke base asteroid: keluar ke ruang lapang,
## terbang ke titik masuk asteroid, kemudian masuk kawasan asteroid. State
## pemain bertukar ke BaseState secara automatik oleh Asteroid.gd.
func jalan_masuk_asteroid(sasaran: Vector2 = Vector2.INF, maks_saat: float = 45.0) -> bool:
	if bot == null or bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	if dalam_asteroid_fizik(bot._pemain.global_position):
		return true
	if not ada_asteroid():
		return false
	if sasaran == Vector2.INF:
		sasaran = sasaran_storage_dalam()
	var titik := _calon_titik_asteroid(sasaran)
	if titik == Vector2.INF:
		bot._log("Nav storage: tiada titik masuk asteroid ditemui.")
		return false
	var pusat := _pusat_asteroid()
	var pos0: Vector2 = bot._pemain.global_position
	var laluan: Array = [pos0]
	# Jika bot berdekatan dinding base utama, naik ke atas dinding dahulu.
	if _dekat_kotak_base_utama(pos0):
		var atas := Vector2(clampf(pos0.x, bot.KOTAK_BASE_MIN.x, bot.KOTAK_BASE_MAKS.x), bot.KOTAK_BASE_MIN.y - 36.0)
		laluan.append(atas)
		if atas.distance_to(titik) > 40.0:
			var atas_ast := Vector2(pusat.x, atas.y)
			if atas_ast.distance_to(titik) > 24.0:
				laluan.append(atas_ast)
	laluan.append(titik)
	_debug_waypoint = laluan.duplicate()
	_debug_sel = []
	_debug_pintu = {}
	_debug_pintu_arah = ""
	_fasa = "MASUK_ASTEROID"
	_lapor_debug()
	bot._log("Nav storage: terbang ke asteroid laluan %d titik ke (%.0f, %.0f)." % [laluan.size(), titik.x, titik.y])
	var akhir := Time.get_ticks_msec() + int(maks_saat * 1000.0)
	for i in range(1, laluan.size()):
		if _dibatalkan(_gen_bot()):
			_lepas_semua()
			return false
		var t: Vector2 = laluan[i]
		var sisa := maxf(2.0, float(akhir - Time.get_ticks_msec()) / 1000.0)
		var jarak: float = bot._pemain.global_position.distance_to(t)
		# Kelajuan jet ~50 px/s di angkasa; beri masa longgar.
		var masa := minf(sisa, jarak / 30.0 + 6.0)
		var ok := await _terbang_ke(t, 8.0, masa)
		if not ok and i == laluan.size() - 1:
			var baki := maxf(2.0, float(akhir - Time.get_ticks_msec()) / 1000.0)
			ok = await _terbang_ke(t, 12.0, minf(baki, 10.0))
		if not ok:
			bot._log("Nav storage: gagal terbang ke titik %d (%.0f, %.0f) dari (%.0f, %.0f)." % [
				i, t.x, t.y, bot._pemain.global_position.x, bot._pemain.global_position.y])
			_lepas_semua()
			_fasa = "IDLE"
			return false
		await bot.get_tree().physics_frame
	await bot.get_tree().physics_frame
	await bot.get_tree().physics_frame
	var pos_akhir: Vector2 = bot._pemain.global_position
	var berjaya := dalam_asteroid_fizik(pos_akhir)
	if berjaya:
		_fasa = "ASTEROID"
	else:
		_fasa = "IDLE"
	_lapor_debug()
	bot._log("Nav storage: %s asteroid pos=(%.0f, %.0f)." % ["masuk" if berjaya else "GAGAL masuk", pos_akhir.x, pos_akhir.y])
	return berjaya

## Bot berada dalam ruang tertutup (dinding/struktur pejal di keliling).
func dalam_base_tertutup(c: Vector2) -> bool:
	return _dalam_base_raycast(c, 600.0)

## Laluan alternatif keluar base: benarkan sel pintu dilalui A* (pintu auto
## buka bila pemain hampir) atau celah kosong tanpa Door.
func laluan_keluar_alt(sasaran: Vector2, maks_saat: float = 8.0) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	var g := _cari_grid()
	if g == null:
		return false
	var akhir_ms: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	var path := _cari_laluan_grid(g, bot._pemain.global_position, sasaran, true)
	if path.is_empty():
		_lepas_semua()
		return false
	var res: Dictionary = await _ikuti_laluan_grid(g, path, sasaran, 24.0, akhir_ms, "keluar base alt", true, false)
	_lepas_semua()
	if not bool(res.get("ok", false)):
		return false
	return not dalam_base_fizikal(bot._pemain.global_position)

func dalam_lubang_gate_maya(c: Vector2) -> bool:
	var g := _cari_grid()
	if g == null:
		return false
	var sem := _semak_sel_grid(g, g.call("sel_untuk", c))
	return str(sem.get("sebab", "")) == "pintu"

func dekat_kotak_base(c: Vector2) -> bool:
	var ruang := 32.0
	return c.x >= bot.KOTAK_BASE_MIN.x - ruang and c.x <= bot.KOTAK_BASE_MAKS.x + ruang and c.y >= bot.KOTAK_BASE_MIN.y - ruang and c.y <= bot.KOTAK_BASE_MAKS.y + ruang

func dalam_kotak_base(c: Vector2) -> bool:
	return c.x >= bot.KOTAK_BASE_MIN.x and c.x <= bot.KOTAK_BASE_MAKS.x and c.y >= bot.KOTAK_BASE_MIN.y and c.y <= bot.KOTAK_BASE_MAKS.y

func di_base() -> bool:
	return bot._di_base()

# ---- LALUAN 4 ARAH ATAS GRID ----
func _cari_sel_bebas(g: Node, sel: Vector2i, maks: int = 8, guna_door: bool = false) -> Variant:
	# Pilih sel bebas yang paling dekat dengan titik sasaran supaya bot berhenti
	# sedekat mungkin dengan Storage, bukan di penjuru ring pertama yang kosong.
	# Titik mula di luar kekal pada sel terdekat (tidak dilompat ke lantai jauh).
	var pusat: Vector2 = g.call("tengah_sel", sel)
	var terbaik: Variant = null
	var skor_terbaik := INF
	for r in range(0, maks + 1):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if r > 0 and absi(dx) != r and absi(dy) != r:
					continue
				var nb := Vector2i(sel.x + dx, sel.y + dy)
				if not _sel_boleh_lalu(g, nb, guna_door):
					continue
				var jarak: float = pusat.distance_to(g.call("tengah_sel", nb))
				if jarak < skor_terbaik:
					skor_terbaik = jarak
					terbaik = nb
	return terbaik

func _cari_laluan_sel_grid(g: Node, mula_w: Vector2, tuju_w: Vector2, guna_door: bool = false, rekam_debug: bool = true) -> Array:
	var s0: Vector2i = g.call("sel_untuk", mula_w)
	var t0: Vector2i = g.call("sel_untuk", tuju_w)
	var mula = _cari_sel_bebas(g, s0, 8, guna_door)
	var tuju = _cari_sel_bebas(g, t0, 8, guna_door)
	if mula == null or tuju == null:
		return []
	var start: Vector2i = mula
	var goal: Vector2i = tuju
	if start == goal:
		var satu: Array = [g.call("tengah_sel", start)]
		if rekam_debug:
			_debug_waypoint = satu.duplicate()
			_debug_sel = satu.duplicate()
			_lapor_debug()
		return satu
	var margin := 28
	var xs: int = mini(start.x, goal.x) - margin
	var xe: int = maxi(start.x, goal.x) + margin
	var ys: int = mini(start.y, goal.y) - margin
	var ye: int = maxi(start.y, goal.y) + margin
	var max_sel := 6000
	var mahal: Dictionary = {}
	var datang: Dictionary = {}
	var giliran: Array[Vector2i] = [start]
	var kepala := 0
	mahal[start] = 0
	var jumpa := false
	while kepala < giliran.size() and mahal.size() <= max_sel:
		var cur: Vector2i = giliran[kepala]
		kepala += 1
		if cur == goal:
			jumpa = true
			break
		for d in ARAH4:
			var nb: Vector2i = cur + d
			if nb.x < xs or nb.x > xe or nb.y < ys or nb.y > ye:
				continue
			if mahal.has(nb):
				continue
			if nb != goal and not _sel_boleh_lalu(g, nb, guna_door):
				continue
			mahal[nb] = 0
			datang[nb] = cur
			giliran.append(nb)
			if nb == goal:
				jumpa = true
				break
		if jumpa:
			break
	if not jumpa:
		return []
	var sel_balik: Array = []
	var c := goal
	while c != start:
		sel_balik.push_front(c)
		c = datang[c]
	sel_balik.push_front(start)
	# Laluan sentiasa ikut pusat sel satu-satu, 4 arah bersebelahan.
	var laluan: Array = []
	var pusat_sel: Array = []
	for c2 in sel_balik:
		var cp: Vector2 = g.call("tengah_sel", c2)
		laluan.append(cp)
		pusat_sel.append(cp)
	if rekam_debug:
		_debug_waypoint = laluan.duplicate()
		_debug_sel = pusat_sel.duplicate()
		_lapor_debug()
	return laluan

func _cari_laluan_grid(g: Node, mula_w: Vector2, tuju_w: Vector2, guna_door: bool = false, rekam_debug: bool = true) -> Array:
	return _cari_laluan_sel_grid(g, mula_w, tuju_w, guna_door, rekam_debug)

# ---- PINTU: CARI & ANALISIS PAKSI SEBENAR ----
func _cari_build_grid() -> Node:
	if bot == null:
		return null
	if bot._level != null and is_instance_valid(bot._level):
		var bg: Node = bot._level.get_node_or_null("BuildGrid")
		if bg != null:
			return bg
	if bot.is_inside_tree():
		return bot.get_tree().get_first_node_in_group("BuildGrid")
	return null

func _calon_pintu(g: Node) -> Array:
	var hasil: Array = []
	var lihat: Dictionary = {}
	var bg := _cari_build_grid()
	if bg != null:
		var tiles = bg.get("_tile")
		if tiles is Dictionary:
			for gk in (tiles as Dictionary).keys():
				if not (gk is Vector2i):
					continue
				if int((tiles as Dictionary)[gk]) != JENIS_PINTU:
					continue
				var sel: Vector2i = gk
				var pusat: Vector2 = g.call("tengah_sel", sel)
				if bg.has_method("_tengah_sel"):
					pusat = bg.to_global(bg.call("_tengah_sel", sel))
					sel = g.call("sel_untuk", pusat)
				var kunci := _kunci_titik(pusat)
				if lihat.has(kunci):
					continue
				lihat[kunci] = hasil.size()
				hasil.append({"pusat": pusat, "sel": sel, "node": null, "jenis": "tile"})
	if bot != null and bot.is_inside_tree():
		for n in bot.get_tree().get_nodes_in_group("Pintu"):
			if not (n is Node2D) or not is_instance_valid(n) or n.is_queued_for_deletion():
				continue
			var pusat2: Vector2 = (n as Node2D).global_position
			var kunci2 := _kunci_titik(pusat2)
			if lihat.has(kunci2):
				var idx: int = int(lihat[kunci2])
				var e: Dictionary = hasil[idx]
				if e.get("node", null) == null:
					e["node"] = n
					hasil[idx] = e
				continue
			lihat[kunci2] = hasil.size()
			hasil.append({
				"pusat": pusat2, "sel": g.call("sel_untuk", pusat2),
				"node": n, "jenis": "node",
			})
	return hasil

func calon_pintu_semua() -> Array:
	var g := _cari_grid()
	if g == null:
		return []
	return _calon_pintu(g)

func _skor_pintu(g: Node, calon: Dictionary, sasaran: Vector2, ke_dalam: bool) -> Dictionary:
	var guna_sel: bool = str(calon.get("jenis", "")) == "tile"
	var pusat: Vector2 = calon.get("pusat", Vector2.ZERO)
	var sel_pusat: Vector2i = calon.get("sel", g.call("sel_untuk", pusat))
	if guna_sel or pusat.distance_to(g.call("tengah_sel", sel_pusat)) <= 6.0:
		pusat = g.call("tengah_sel", sel_pusat)
		guna_sel = true
	var pos_bot: Vector2 = bot._pemain.global_position if bot._pemain != null and is_instance_valid(bot._pemain) else Vector2.ZERO
	var sasaran_sah: bool = sasaran != Vector2.INF
	var terbaik: Dictionary = {"ok": false}
	var skor_terbaik := -999999.0
	for d in ARAH4:
		var sel_a: Vector2i = sel_pusat + d
		var sel_b: Vector2i = sel_pusat - d
		if not _sel_boleh_lalu(g, sel_a) or not _sel_boleh_lalu(g, sel_b):
			continue
		var a: Vector2 = g.call("tengah_sel", sel_a) if guna_sel else pusat + Vector2(d) * SEL
		var b: Vector2 = g.call("tengah_sel", sel_b) if guna_sel else pusat - Vector2(d) * SEL
		var floor_a := _sel_ada_floor(g, sel_a)
		var floor_b := _sel_ada_floor(g, sel_b)
		# Cuba kedua-dua orientasi: (dalam=a, luar=b) dan (dalam=b, luar=a).
		for orient in [0, 1]:
			var sel_dalam: Vector2i = sel_a if orient == 0 else sel_b
			var sel_luar: Vector2i = sel_b if orient == 0 else sel_a
			var titik_dalam: Vector2 = a if orient == 0 else b
			var titik_luar: Vector2 = b if orient == 0 else a
			if not _sel_ada_floor(g, sel_dalam):
				continue
			var normal: Vector2 = Vector2(d) if orient == 0 else -Vector2(d)
			var bot_ke_luar: bool = not _cari_laluan_sel_grid(g, pos_bot, titik_luar, false, false).is_empty()
			var bot_ke_dalam: bool = not _cari_laluan_sel_grid(g, pos_bot, titik_dalam, false, false).is_empty()
			var dalam_ke_sasaran: bool = false
			var luar_ke_sasaran: bool = false
			if sasaran_sah:
				dalam_ke_sasaran = not _cari_laluan_sel_grid(g, titik_dalam, sasaran, false, false).is_empty()
				luar_ke_sasaran = not _cari_laluan_sel_grid(g, titik_luar, sasaran, false, false).is_empty()
			if ke_dalam:
				if not bot_ke_luar:
					continue
				if sasaran_sah and not dalam_ke_sasaran:
					continue
			else:
				if not bot_ke_dalam:
					continue
				if sasaran_sah and not luar_ke_sasaran:
					continue
			var skor := 0.0
			skor += 30.0 if bool(_sel_ada_floor(g, sel_dalam)) else 0.0
			if not bool(_sel_ada_floor(g, sel_luar)):
				skor += 15.0
			if sasaran_sah and dalam_ke_sasaran:
				skor += 60.0
			if bot_ke_luar:
				skor += 60.0
			# Paksi pintu sebenar: jiran tegak lurus biasanya dinding.
			var perp := Vector2i(-d.y, d.x)
			for s_perp in [sel_pusat + perp, sel_pusat - perp]:
				var sebab_p := str(_semak_sel_grid(g, s_perp).get("sebab", ""))
				if sebab_p == "dinding" or sebab_p == "pintu":
					skor += 18.0
			if str(calon.get("jenis", "")) == "tile":
				skor += 8.0
			if calon.get("node", null) != null:
				skor += 4.0
			var titik_mula_pintu: Vector2 = titik_luar if ke_dalam else titik_dalam
			skor -= pos_bot.distance_to(titik_mula_pintu) * 0.05
			if skor > skor_terbaik:
				skor_terbaik = skor
				terbaik = {
					"ok": true, "pusat": pusat, "dalam": titik_dalam, "luar": titik_luar,
					"tengah": pusat, "normal": normal, "sel": sel_pusat,
					"sel_dalam": sel_dalam, "sel_luar": sel_luar,
					"node": calon.get("node", null), "jenis": calon.get("jenis", ""),
					"skor": skor,
				}
	return terbaik

func cari_pintu(sasaran: Vector2 = Vector2.INF, ke_dalam: bool = true) -> Dictionary:
	var g := _cari_grid()
	if g == null:
		return {"ok": false}
	var calon := _calon_pintu(g)
	var terbaik: Dictionary = {"ok": false}
	var skor := -999999.0
	for c in calon:
		var info := _skor_pintu(g, c, sasaran, ke_dalam)
		if not bool(info.get("ok", false)):
			continue
		var s: float = float(info.get("skor", 0.0))
		if s > skor:
			skor = s
			terbaik = info
	if bool(terbaik.get("ok", false)):
		_pintu_semasa = terbaik
		_debug_pintu = terbaik
		_lapor_debug()
	return terbaik

func dua_sisi_pintu(pusat: Vector2, sasaran: Vector2 = Vector2.INF) -> Dictionary:
	var g := _cari_grid()
	if g != null:
		for c in _calon_pintu(g):
			if (c.get("pusat", Vector2.ZERO) as Vector2).distance_to(pusat) <= 8.0:
				var info := _skor_pintu(g, c, sasaran, true)
				if bool(info.get("ok", false)):
					return info
				info = _skor_pintu(g, c, sasaran, false)
				if bool(info.get("ok", false)):
					return info
		var calon_paksa := {
			"pusat": pusat, "sel": g.call("sel_untuk", pusat),
			"node": null, "jenis": "node",
		}
		var info2 := _skor_pintu(g, calon_paksa, sasaran, true)
		if bool(info2.get("ok", false)):
			return info2
		info2 = _skor_pintu(g, calon_paksa, sasaran, false)
		if bool(info2.get("ok", false)):
			return info2
	return {"ok": false, "pusat": pusat, "dalam": pusat, "luar": pusat, "tengah": pusat, "normal": Vector2.UP}

func titik_luar_pintu(sasaran: Vector2 = Vector2.INF) -> Vector2:
	var info := cari_pintu(sasaran, true)
	if bool(info.get("ok", false)):
		return info.get("luar", Vector2.ZERO)
	if bot._pemain != null and is_instance_valid(bot._pemain):
		return bot._pemain.global_position
	return Vector2.ZERO

func titik_dalam_pintu(sasaran: Vector2 = Vector2.INF) -> Vector2:
	var info := cari_pintu(sasaran, true)
	if bool(info.get("ok", false)):
		return info.get("dalam", Vector2.ZERO)
	if bot._pemain != null and is_instance_valid(bot._pemain):
		return bot._pemain.global_position
	return Vector2.ZERO

# ---- PERGERAKAN 4 ARAH & KUNCI TENGAH ----
func _kunci_kardinal(arah: Vector2) -> Array:
	if arah.length() < 0.001:
		return []
	if absf(arah.x) >= absf(arah.y):
		if arah.x > 0.001:
			return [KEY_D]
		if arah.x < -0.001:
			return [KEY_A]
	else:
		if arah.y > 0.001:
			return [KEY_S]
		if arah.y < -0.001:
			return [KEY_W]
	return []

func _tekan_kardinal(arah: Vector2) -> void:
	bot.bot_input_storage.tekan_wasd(_kunci_kardinal(arah))

func _lepas_semua() -> void:
	if bot.bot_input_storage != null:
		bot.bot_input_storage.lepas_semua_wasd()

func _boleh_terus(akhir_ms: int) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		_lepas_semua()
		return false
	var bp = bot.bot_pulih
	if bp != null and bp.has_method("_perlu_respawn") and bool(bp.call("_perlu_respawn")):
		_lepas_semua()
		return false
	if bot.tenaga() <= 0.0:
		_lepas_semua()
		return false
	if Time.get_ticks_msec() >= akhir_ms:
		_lepas_semua()
		return false
	return true

func gerak_arah(arah: Vector2, saat: float) -> float:
	if arah.length() < 0.01:
		return 0.0
	var mula: Vector2 = bot._pemain.global_position
	var akhir_t: int = Time.get_ticks_msec() + int(saat * 1000.0)
	var kunci: Array = _kunci_kardinal(arah.normalized())
	var gen := _gen_bot()
	while Time.get_ticks_msec() < akhir_t:
		if _dibatalkan(gen):
			_lepas_semua()
			return 0.0
		if bot.bot_pulih != null and bot.bot_pulih.has_method("_perlu_respawn") and bool(bot.bot_pulih.call("_perlu_respawn")):
			_lepas_semua()
			return 0.0
		bot.bot_input_storage.tekan_wasd(kunci)
		await bot.get_tree().physics_frame
	_lepas_semua()
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return 0.0
	return bot._pemain.global_position.distance_to(mula)

func jalan_ke(sasaran: Vector2, julat: float = bot.JARAK_SAMPAI, maks_saat: float = 12.0, label: String = "") -> bool:
	# Sandaran ruang tanpa grid: masih 4 arah satu paksi, tiada pepenjuru.
	if bot._pemain == null:
		return false
	var mula_debug: Vector2 = bot._pemain.global_position
	_debug_waypoint = [mula_debug, sasaran]
	_debug_sel = []
	_debug_pintu = {}
	_debug_pintu_arah = ""
	_fasa = "TERUS"
	_lapor_debug()
	var nama: String = label if label != "" else "(%.0f, %.0f)" % [sasaran.x, sasaran.y]
	var akhir: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	var gen := _gen_bot()
	while Time.get_ticks_msec() < akhir:
		if _dibatalkan(gen):
			_lepas_semua()
			return false
		if not _boleh_terus(akhir):
			return false
		var pos: Vector2 = bot._pemain.global_position
		if pos.distance_to(sasaran) <= julat:
			_lepas_semua()
			return true
		var d := sasaran - pos
		var arah := Vector2(signf(d.x), 0.0) if absf(d.x) >= absf(d.y) else Vector2(0.0, signf(d.y))
		if arah.length() < 0.01:
			_lepas_semua()
			return true
		var res := await _gerak_arah_sekejap(arah, 0.12, akhir)
		if not bool(res.get("ok", false)):
			return false
	_lepas_semua()
	return bot._pemain != null and is_instance_valid(bot._pemain) and bot._pemain.global_position.distance_to(sasaran) <= julat + 4.0

func _gerak_arah_sekejap(arah: Vector2, saat: float, akhir_ms: int) -> Dictionary:
	var kunci := _kunci_kardinal(arah)
	if kunci.is_empty():
		return {"ok": true, "sekat": false}
	var tamat: int = mini(akhir_ms, Time.get_ticks_msec() + int(saat * 1000.0))
	var gen := _gen_bot()
	while Time.get_ticks_msec() < tamat:
		if _dibatalkan(gen):
			_lepas_semua()
			return {"ok": false, "sekat": false, "arah": arah}
		if not _boleh_terus(akhir_ms):
			return {"ok": false, "sekat": false, "arah": arah}
		bot.bot_input_storage.tekan_wasd(kunci)
		await bot.get_tree().physics_frame
	_lepas_semua()
	return {"ok": true, "sekat": false}

func _gerak_ke_titik_4arah(titik: Vector2, toleransi: float, had_ms: int, label: String = "") -> Dictionary:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return {"ok": false, "sekat": false, "arah": Vector2.ZERO}
	var tamat: int = Time.get_ticks_msec() + had_ms
	var pos_semak: Vector2 = bot._pemain.global_position
	var masa_semak: int = Time.get_ticks_msec()
	var arah_akhir := Vector2.ZERO
	var gen := _gen_bot()
	while Time.get_ticks_msec() < tamat:
		if _dibatalkan(gen):
			_lepas_semua()
			return {"ok": false, "sekat": false, "arah": arah_akhir}
		if not _boleh_terus(tamat):
			return {"ok": false, "sekat": false, "arah": arah_akhir}
		var pos: Vector2 = bot._pemain.global_position
		var d := titik - pos
		if absf(d.x) <= toleransi and absf(d.y) <= toleransi:
			_lepas_semua()
			return {"ok": true, "sekat": false, "arah": arah_akhir}
		var arah: Vector2
		if absf(d.x) > toleransi and (absf(d.y) <= toleransi or absf(d.x) >= absf(d.y)):
			arah = Vector2(signf(d.x), 0.0)
		else:
			arah = Vector2(0.0, signf(d.y))
		if arah.length() < 0.01:
			_lepas_semua()
			return {"ok": true, "sekat": false, "arah": arah_akhir}
		arah_akhir = arah
		_tekan_kardinal(arah)
		await bot.get_tree().physics_frame
		var pos2: Vector2 = bot._pemain.global_position
		if pos2.distance_to(pos_semak) >= 0.35:
			pos_semak = pos2
			masa_semak = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - masa_semak >= MASA_SEKAT_MS:
			_lepas_semua()
			return {"ok": false, "sekat": true, "arah": arah_akhir}
	_lepas_semua()
	var pos_akhir: Vector2 = bot._pemain.global_position
	return {"ok": pos_akhir.distance_to(titik) <= toleransi + 0.5, "sekat": false, "arah": arah_akhir}

func _gerak_segmen_grid(mula_center: Vector2, akhir_center: Vector2, had_ms: int) -> Dictionary:
	# Bergerak lurus antara dua pusat sel bersebelahan. Paksi hadapan dan
	# pembetulan tengah guna satu kekunci WASD sahaja setiap frame.
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return {"ok": false, "sekat": false, "arah": Vector2.ZERO}
	var seg := akhir_center - mula_center
	if seg.length() < 0.1:
		return {"ok": true, "sekat": false, "arah": Vector2.ZERO}
	var d: Vector2
	if absf(seg.x) >= absf(seg.y):
		d = Vector2(signf(seg.x), 0.0)
	else:
		d = Vector2(0.0, signf(seg.y))
	var perp := Vector2(-d.y, d.x)
	var tamat: int = Time.get_ticks_msec() + had_ms
	var pos_semak: Vector2 = bot._pemain.global_position
	var masa_semak: int = Time.get_ticks_msec()
	var arah_akhir := Vector2.ZERO
	var gen := _gen_bot()
	while Time.get_ticks_msec() < tamat:
		if _dibatalkan(gen):
			_lepas_semua()
			return {"ok": false, "sekat": false, "arah": arah_akhir}
		if not _boleh_terus(tamat):
			return {"ok": false, "sekat": false, "arah": arah_akhir}
		var pos: Vector2 = bot._pemain.global_position
		if pos.distance_to(akhir_center) <= TOL_PUSAT:
			_lepas_semua()
			return {"ok": true, "sekat": false, "arah": arah_akhir}
		var baki_fwd: float = (akhir_center - pos).dot(d)
		var offset_p: float = (pos - akhir_center).dot(perp)
		var arah: Vector2
		if absf(offset_p) > TOL_KUNCI:
			arah = perp * (-signf(offset_p))
		elif baki_fwd > TOL_PUSAT:
			arah = d
		elif baki_fwd < -TOL_PUSAT:
			arah = -d
		else:
			_lepas_semua()
			return {"ok": true, "sekat": false, "arah": arah_akhir}
		arah_akhir = arah
		_tekan_kardinal(arah)
		await bot.get_tree().physics_frame
		var pos2: Vector2 = bot._pemain.global_position
		if pos2.distance_to(pos_semak) >= 0.35:
			pos_semak = pos2
			masa_semak = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - masa_semak >= MASA_SEKAT_MS:
			_lepas_semua()
			return {"ok": false, "sekat": true, "arah": arah_akhir}
	_lepas_semua()
	var pos_akhir: Vector2 = bot._pemain.global_position
	return {"ok": pos_akhir.distance_to(akhir_center) <= TOL_PUSAT + 0.5, "sekat": false, "arah": arah_akhir}

func _gerak_lurus_paksi(info: Dictionary, ke_dalam: bool, akhir: Vector2, akhir_ms: int) -> Dictionary:
	var pusat: Vector2 = info.get("pusat", Vector2.ZERO)
	var normal: Vector2 = info.get("normal", Vector2.UP)
	var perp := Vector2(-normal.y, normal.x)
	var s_target: float = (akhir - pusat).dot(normal)
	var tamat: int = mini(akhir_ms, Time.get_ticks_msec() + 6000)
	var pos_semak: Vector2 = bot._pemain.global_position
	var masa_semak: int = Time.get_ticks_msec()
	var arah_akhir := Vector2.ZERO
	var gen := _gen_bot()
	while Time.get_ticks_msec() < tamat:
		if _dibatalkan(gen):
			_lepas_semua()
			return {"ok": false, "sekat": false, "arah": arah_akhir}
		if not _boleh_terus(tamat):
			return {"ok": false, "sekat": false, "arah": arah_akhir}
		var pos: Vector2 = bot._pemain.global_position
		var v := pos - pusat
		var s: float = v.dot(normal)
		var o: float = v.dot(perp)
		if absf(s_target - s) <= TOL_PUSAT and absf(o) <= TOL_KUNCI:
			_lepas_semua()
			return {"ok": true, "sekat": false, "arah": arah_akhir}
		# Kunci tengah pintu setiap frame: betulkan paksi melintang dulu.
		var arah: Vector2
		if absf(o) > TOL_KUNCI:
			arah = perp * (-signf(o))
		else:
			var tanda: float = signf(s_target - s)
			arah = normal * tanda if absf(tanda) > 0.01 else Vector2.ZERO
		if arah.length() < 0.01:
			_lepas_semua()
			return {"ok": true, "sekat": false, "arah": arah_akhir}
		arah_akhir = arah
		_tekan_kardinal(arah)
		await bot.get_tree().physics_frame
		var pos2: Vector2 = bot._pemain.global_position
		if pos2.distance_to(pos_semak) >= 0.35:
			pos_semak = pos2
			masa_semak = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - masa_semak >= MASA_SEKAT_MS:
			_lepas_semua()
			return {"ok": false, "sekat": true, "arah": arah_akhir}
	_lepas_semua()
	var pos_akhir: Vector2 = bot._pemain.global_position
	var v2 := pos_akhir - pusat
	return {
		"ok": absf(s_target - v2.dot(normal)) <= TOL_PUSAT + 0.5 and absf(v2.dot(perp)) <= TOL_KUNCI + 0.5,
		"sekat": false, "arah": arah_akhir,
	}

func _undur_sikit(arah_gerak: Vector2) -> void:
	if arah_gerak.length() < 0.01 or bot._pemain == null:
		return
	var arah := -arah_gerak.normalized()
	var kunci := _kunci_kardinal(arah)
	if kunci.is_empty():
		return
	var pos0: Vector2 = bot._pemain.global_position
	var tamat: int = Time.get_ticks_msec() + int(MASA_UNDUR * 1000.0)
	var gen := _gen_bot()
	while Time.get_ticks_msec() < tamat:
		if _dibatalkan(gen):
			break
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			break
		bot.bot_input_storage.tekan_wasd(kunci)
		await bot.get_tree().physics_frame
		var pos: Vector2 = bot._pemain.global_position
		if pos.distance_to(pos0) >= 6.0:
			break
	_lepas_semua()

func _ikuti_laluan_grid(g: Node, laluan: Array, sasaran: Vector2, julat: float, akhir_ms: int, nama: String, guna_jarak_sasaran: bool = true, berhenti_gate: bool = false) -> Dictionary:
	if laluan.is_empty():
		return {"ok": false, "sekat": false, "arah": Vector2.ZERO}
	var gen := _gen_bot()
	for i in range(laluan.size()):
		if _dibatalkan(gen):
			_lepas_semua()
			return {"ok": false, "sekat": false, "arah": Vector2.ZERO}
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			return {"ok": false, "sekat": false, "arah": Vector2.ZERO}
		if berhenti_gate and bot._gate != null and is_instance_valid(bot._gate) and bool(bot._gate.get("player_in_range")):
			_lepas_semua()
			return {"ok": true, "sekat": false, "arah": Vector2.ZERO}
		var pos: Vector2 = bot._pemain.global_position
		if guna_jarak_sasaran and pos.distance_to(sasaran) <= julat:
			_lepas_semua()
			return {"ok": true, "sekat": false, "arah": Vector2.ZERO}
		var center: Vector2 = laluan[i]
		var res: Dictionary
		if i == 0:
			if pos.distance_to(center) <= TOL_PUSAT:
				continue
			res = await _gerak_ke_titik_4arah(center, TOL_PUSAT, maxi(200, akhir_ms - Time.get_ticks_msec()), nama)
		else:
			var prev: Vector2 = laluan[i - 1]
			res = await _gerak_segmen_grid(prev, center, maxi(200, akhir_ms - Time.get_ticks_msec()))
		if not bool(res.get("ok", false)):
			return res
		if guna_jarak_sasaran and bot._pemain.global_position.distance_to(sasaran) <= julat:
			_lepas_semua()
			return {"ok": true, "sekat": false, "arah": Vector2.ZERO}
	if guna_jarak_sasaran:
		var pos2: Vector2 = bot._pemain.global_position
		return {"ok": pos2.distance_to(sasaran) <= julat + 0.5, "sekat": false, "arah": Vector2.ZERO}
	return {"ok": true, "sekat": false, "arah": Vector2.ZERO}

func _pergi_laluan_grid(g: Node, sasaran: Vector2, julat: float, akhir_ms: int, nama: String, guna_jarak_sasaran: bool = true, berhenti_gate: bool = false) -> bool:
	var cuba := 0
	var gen := _gen_bot()
	while cuba <= BIL_CUBA_MAKS:
		if _dibatalkan(gen):
			_lepas_semua()
			return false
		if not _boleh_terus(akhir_ms):
			return false
		var path := _cari_laluan_grid(g, bot._pemain.global_position, sasaran, false)
		if path.is_empty():
			if _debug_grid:
				bot._log("Grid tiada laluan ke %s." % nama)
			return false
		var res: Dictionary = await _ikuti_laluan_grid(g, path, sasaran, julat, akhir_ms, nama, guna_jarak_sasaran, berhenti_gate)
		if bool(res.get("ok", false)):
			return true
		if not bool(res.get("sekat", false)):
			return false
		if cuba >= BIL_CUBA_MAKS:
			break
		cuba += 1
		bot._log("Sekat di laluan %s; undur, align semula, kira path baru (%d/%d)." % [nama, cuba, BIL_CUBA_MAKS])
		await _undur_sikit(res.get("arah", Vector2.ZERO))
		# Align ke pusat sel semasa sebelum kira path baru.
		var g2 := _cari_grid()
		if g2 != null and bot._pemain != null:
			var c: Vector2 = g2.call("tengah_sel", g2.call("sel_untuk", bot._pemain.global_position))
			await _gerak_ke_titik_4arah(c, TOL_PUSAT, 1200, nama + " align")
	_lepas_semua()
	return false

func _buka_atau_tunggu_pintu(info: Dictionary, _mula: Vector2, akhir: Vector2) -> void:
	_lepas_semua()
	# Pintu binaan BuildGrid terbuka automatik bila pemain menghampiri pusat.
	# Pintu group Pintu yang ada kaedah buka juga dipanggil di sini.
	var node = info.get("node", null)
	if node != null and is_instance_valid(node) and node.has_method("buka"):
		node.call("buka")
	await bot.get_tree().physics_frame
	await bot.get_tree().physics_frame
	# Jika Doorway teleport digunakan (ada player_in_range), klik hanya apabila
	# pintu itu memang berada di antara titik mula dan akhir.
	if node != null and is_instance_valid(node) and node.get("player_in_range") != null:
		if bool(node.get("player_in_range")) and "jumlah_digunakan" in node:
			var pos0: Vector2 = bot._pemain.global_position
			if pos0.distance_to(akhir) > 4.0:
				await bot.bot_input_storage.klik_dunia((node as Node2D).global_position + Vector2(0.0, -8.0))
				await bot.get_tree().physics_frame
				await bot.get_tree().physics_frame

func _lalui_pintu_penuh(info_awal: Dictionary, ke_dalam: bool, sasaran: Vector2, akhir_ms: int, nama: String) -> bool:
	var info := info_awal
	var cuba := 0
	var gen := _gen_bot()
	while cuba <= BIL_CUBA_MAKS:
		if _dibatalkan(gen) or not _boleh_terus(akhir_ms):
			_lepas_semua()
			return false
		var g := _cari_grid()
		if g == null:
			return false
		var mula: Vector2 = info.get("luar", Vector2.ZERO) if ke_dalam else info.get("dalam", Vector2.ZERO)
		var akhir: Vector2 = info.get("dalam", Vector2.ZERO) if ke_dalam else info.get("luar", Vector2.ZERO)
		var normal: Vector2 = info.get("normal", Vector2.UP)
		var arah_lintas: Vector2 = normal if ke_dalam else -normal
		_set_fasa("APPROACH")
		var pos_mula: Vector2 = bot._pemain.global_position
		if pos_mula.distance_to(mula) > TOL_PUSAT:
			var path := _cari_laluan_grid(g, pos_mula, mula, false)
			if path.is_empty():
				_lepas_semua()
				return false
			var res_path: Dictionary = await _ikuti_laluan_grid(g, path, mula, TOL_PUSAT, akhir_ms, nama + " pendekatan", false)
			if not bool(res_path.get("ok", false)):
				if not bool(res_path.get("sekat", false)):
					_lepas_semua()
					return false
				if cuba >= BIL_CUBA_MAKS:
					break
				cuba += 1
				bot._log("Sekat pendekatan %s; undur, align semula, kira path baru (%d/%d)." % [nama, cuba, BIL_CUBA_MAKS])
				await _undur_sikit(res_path.get("arah", Vector2.ZERO))
				info = cari_pintu(sasaran, ke_dalam)
				if not bool(info.get("ok", false)):
					return false
				continue
		_set_fasa("ALIGN")
		var res_align := await _gerak_ke_titik_4arah(mula, TOL_PUSAT, 1500, nama + " align")
		if not bool(res_align.get("ok", false)):
			if not bool(res_align.get("sekat", false)):
				_lepas_semua()
				return false
			if cuba >= BIL_CUBA_MAKS:
				break
			cuba += 1
			bot._log("Sekat align %s; undur, align semula, kira path baru (%d/%d)." % [nama, cuba, BIL_CUBA_MAKS])
			await _undur_sikit(res_align.get("arah", Vector2.ZERO))
			info = cari_pintu(sasaran, ke_dalam)
			if not bool(info.get("ok", false)):
				return false
			continue
		_set_fasa("CROSS")
		await _buka_atau_tunggu_pintu(info, mula, akhir)
		# Jika Doorway teleport sudah memindahkan bot melepasi pintu.
		var pos_selepas_buka: Vector2 = bot._pemain.global_position
		if pos_selepas_buka.distance_to(mula) > 24.0:
			var di_sisi_akhir: bool = pos_selepas_buka.distance_to(akhir) <= 24.0
			if di_sisi_akhir:
				_lepas_semua()
				_set_fasa("INSIDE" if ke_dalam else "OUTSIDE")
				return true
		var res_cross := await _gerak_lurus_paksi(info, ke_dalam, akhir, akhir_ms)
		if bool(res_cross.get("ok", false)):
			_lepas_semua()
			_set_fasa("INSIDE" if ke_dalam else "OUTSIDE")
			return true
		if not bool(res_cross.get("sekat", false)):
			_lepas_semua()
			return false
		if cuba >= BIL_CUBA_MAKS:
			break
		cuba += 1
		bot._log("Sekat lintas %s; undur, align semula, kira path baru (%d/%d)." % [nama, cuba, BIL_CUBA_MAKS])
		await _undur_sikit(arah_lintas)
		# Pintu mungkin dipindah/dibina semula; cari semula setiap cubaan.
		info = cari_pintu(sasaran, ke_dalam)
		if not bool(info.get("ok", false)):
			return false
	_lepas_semua()
	return false

func lintas_pintu(sasaran: Vector2 = Vector2.INF, ke_dalam: bool = true, maks_saat: float = 16.0) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	var g := _cari_grid()
	if g == null:
		return false
	var akhir_ms: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	_set_fasa("DISCOVER")
	discover_storage()
	var info := cari_pintu(sasaran, ke_dalam)
	if not bool(info.get("ok", false)):
		bot._log("Pintu base: tiada pintu sah ditemui.")
		_set_fasa("IDLE")
		return false
	_debug_pintu_arah = "LUAR > TENGAH > DALAM" if ke_dalam else "DALAM > TENGAH > LUAR"
	var label := "masuk base" if ke_dalam else "keluar base"
	bot._log("Pintu %s: pusat=(%.0f,%.0f) luar=(%.0f,%.0f) dalam=(%.0f,%.0f) paksi=%s" % [
		label, (info.get("pusat", Vector2.ZERO) as Vector2).x, (info.get("pusat", Vector2.ZERO) as Vector2).y,
		(info.get("luar", Vector2.ZERO) as Vector2).x, (info.get("luar", Vector2.ZERO) as Vector2).y,
		(info.get("dalam", Vector2.ZERO) as Vector2).x, (info.get("dalam", Vector2.ZERO) as Vector2).y,
		str(info.get("normal", Vector2.ZERO)),
	])
	var ok := await _lalui_pintu_penuh(info, ke_dalam, sasaran, akhir_ms, label)
	if not ok:
		_set_fasa("IDLE")
	return ok

func jalan_lurus_4arah(sasaran: Vector2, julat: float = 6.0, maks_saat: float = 4.0, label: String = "") -> bool:
	var res := await _gerak_ke_titik_4arah(sasaran, 1.0, int(maks_saat * 1000.0), label)
	if bool(res.get("ok", false)):
		return true
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	if bot._pemain.global_position.distance_to(sasaran) <= julat:
		return true
	if bool(res.get("sekat", false)):
		await _undur_sikit(res.get("arah", Vector2.ZERO))
	return false

# ---- LALUAN STORAGE PENUH ----
func jalan_grid(sasaran: Vector2, julat: float = 4.0, maks_saat: float = 20.0, label: String = "", berhenti_gate: bool = false) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	_debug_waypoint.clear()
	_debug_sel.clear()
	_debug_pintu = {}
	_debug_pintu_arah = ""
	var g := _cari_grid()
	if g == null:
		return await jalan_ke(sasaran, julat, maks_saat, label)
	var nama: String = label if label != "" else "(%.0f, %.0f)" % [sasaran.x, sasaran.y]
	var akhir_ms: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	_set_fasa("DISCOVER")
	discover_storage()
	var kunci := _kunci_titik(sasaran)
	var pos: Vector2 = bot._pemain.global_position
	var path_langsung := _cari_laluan_grid(g, pos, sasaran, false)
	if not path_langsung.is_empty():
		_perlu_pintu[kunci] = false
		_debug_pintu = {}
		_lapor_debug()
		if pos.distance_to(sasaran) <= julat:
			_lepas_semua()
			_set_fasa("SELESAI")
			return true
		var ok := await _pergi_laluan_grid(g, sasaran, julat, akhir_ms, nama, true, berhenti_gate)
		_set_fasa("SELESAI" if ok else "IDLE")
		return ok
	# Tidak capai terus: perlu lalu pintu jika sasaran dalam base dan bot di luar,
	# atau bot dalam base dan sasaran di luar.
	_perlu_pintu[kunci] = true
	var s_dalam := dalam_base_fizikal(sasaran)
	var bot_dalam := dalam_base_fizikal(pos)
	if (not bot_dalam) and s_dalam:
		var info := cari_pintu(sasaran, true)
		if not bool(info.get("ok", false)):
			bot._log("Storage: tiada pintu sah untuk masuk ke %s." % nama)
			_set_fasa("IDLE")
			return false
		bot._log("Storage: perlu lalu pintu untuk masuk ke %s." % nama)
		if not await _lalui_pintu_penuh(info, true, sasaran, akhir_ms, nama):
			_set_fasa("IDLE")
			return false
		if bot._pemain.global_position.distance_to(sasaran) <= julat:
			_lepas_semua()
			_set_fasa("INSIDE")
			return true
		_set_fasa("INSIDE")
		var ok2 := await _pergi_laluan_grid(g, sasaran, julat, akhir_ms, nama, true, berhenti_gate)
		if not ok2:
			_set_fasa("IDLE")
		else:
			_set_fasa("SELESAI")
		return ok2
	if bot_dalam and (not s_dalam):
		var info2 := cari_pintu(sasaran, false)
		if not bool(info2.get("ok", false)):
			bot._log("Storage: tiada pintu sah untuk keluar ke %s." % nama)
			_set_fasa("IDLE")
			return false
		if not await _lalui_pintu_penuh(info2, false, sasaran, akhir_ms, nama):
			_set_fasa("IDLE")
			return false
		if bot._pemain.global_position.distance_to(sasaran) <= julat:
			_lepas_semua()
			_set_fasa("OUTSIDE")
			return true
		_set_fasa("OUTSIDE")
		var ok3 := await _pergi_laluan_grid(g, sasaran, julat, akhir_ms, nama, true, berhenti_gate)
		if not ok3:
			_set_fasa("IDLE")
		else:
			_set_fasa("SELESAI")
		return ok3
	_set_fasa("IDLE")
	if _debug_grid:
		bot._log("Grid tiada laluan ke %s (bot_dalam=%s s_dalam=%s)." % [nama, str(bot_dalam), str(s_dalam)])
	return false

func boleh_capai(sasaran: Vector2) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return true
	var g := _cari_grid()
	if g == null:
		return true
	var pos: Vector2 = bot._pemain.global_position
	if not _cari_laluan_grid(g, pos, sasaran, false, false).is_empty():
		return true
	var s_dalam := dalam_base_fizikal(sasaran)
	var bot_dalam := dalam_base_fizikal(pos)
	if (not bot_dalam) and s_dalam:
		var info := cari_pintu(sasaran, true)
		if not bool(info.get("ok", false)):
			return false
		return not _cari_laluan_grid(g, info.get("dalam", pos), sasaran, false, false).is_empty()
	if bot_dalam and (not s_dalam):
		var info2 := cari_pintu(sasaran, false)
		if not bool(info2.get("ok", false)):
			return false
		return not _cari_laluan_grid(g, info2.get("luar", pos), sasaran, false, false).is_empty()
	return false

# ---- KESERASIAN API LAMA ----
func world_to_grid(w: Vector2, size: int) -> Vector2i:
	var gx := int(floor(w.x / float(size))) * size
	var gy := int(floor(w.y / float(size))) * size
	return Vector2i(gx, gy)

func grid_to_world(t: Vector2i, size: int) -> Vector2:
	return Vector2(t.x + size * 0.5, t.y + size * 0.5)

func walkable(t: Vector2i, size: int, _use_dynamic: bool) -> bool:
	var g := _cari_grid()
	var c := grid_to_world(t, size)
	if g == null:
		return not ada_halangan_di(c, bot.MASK_HALANGAN, 2.0)
	var sel: Vector2i = g.call("sel_untuk", c)
	return _sel_boleh_lalu(g, sel)
