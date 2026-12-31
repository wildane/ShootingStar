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
## Bot fizikal gagal hanya bila tersekat betul: pos tidak berubah > 2 px
## selama beberapa saat berturut-turut.
const MASA_SEKAT_BOT_MS := 2500
const TOL_SEKAT_BOT := 2.0
## Had masa praktikal untuk perjalanan tanpa had masa (contoh navigasi Mine).
const MASA_TANPA_HAD_MS := 365 * 24 * 60 * 60 * 1000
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

## Enjin nav dikongsi: sumber = nama modul semasa (lombong/asteroid/storage/
## energi/smelter/pulih). Log dan debug ikut sumber ini.
var sumber := "nav"
var _debug_fasa := ""
var fasa_perjalanan := ""
var _wp_terakhir := 0
var _sebab_gagal := ""
var _debug_dalam_laluan := false
var _grid_static: Dictionary = {}
var _grid_meteors: Array = []
var _versi_grid_berkongsi: int = -1
var _path_cache: Dictionary = {}
var _versi_grid_cache: int = -1
const NAV_CUBAAN_MAKS := 2
const NAV_BLOK_MS := 60000
const NAV_BLOK_MAKS := 3
## Anggaran kelajuan minimum bot untuk beri masa cukup pada satu cubaan A*.
const KELAJUAN_LALUAN_MIN := 10.0
## Had sel A* fizikal yang selamat untuk kawasan luas; tidak lagi terhad 1600.
const HAD_GRID_FIZIK := 20000
## Had masa carian A* fizikal supaya CPU kekal terkawal pada peta besar.
const MASA_ASTAR_FIZIK_MS := 3000
## Radius carian sel terdekat (dalam sel grid) untuk snap titik mula/tujuan.
const CARI_SEL_FIZIK_MAKS := 32
## Radius fizikal untuk semak halangan grid (lebih kurang radius badan bot).
const JEJARI_FIZIK_GRID := 6.0
## Radius semakan waypoint terbang (lebih kurang radius badan bot).
const JEJARI_WAYPOINT := 6.0
var _blok_sasaran: Dictionary = {}
var _cubaan_sasaran: Dictionary = {}
var _adaptor_debug: Array = []
var _sebab_astar: String = ""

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
	_debug_dalam_laluan = false
	_grid_static.clear()
	_grid_meteors.clear()
	_versi_grid_berkongsi = -1
	_path_cache.clear()
	_versi_grid_cache = -1
	_blok_sasaran.clear()
	_cubaan_sasaran.clear()

func _init(b: Node) -> void:
	bot = b
	_bentuk_grid.radius = bot.JEJARI_LALUAN

func _inp():
	var peta := {"lombong": "bot_input_lombong", "asteroid": "bot_input_asteroid", "storage": "bot_input_storage", "energi": "bot_input_energi", "smelter": "bot_input_smelter", "pulih": "bot_input_pulih"}
	var nama: String = str(peta.get(sumber, ""))
	var inp = bot.get(nama) if nama != "" else null
	if inp != null:
		return inp
	for n in ["bot_input_lombong", "bot_input_storage", "bot_input_asteroid", "bot_input_energi", "bot_input_smelter", "bot_input_pulih"]:
		var q = bot.get(n)
		if q != null:
			return q
	return null

func _nav_log(mesej: String) -> void:
	if bot != null and is_instance_valid(bot) and bot.has_method("_log"):
		bot.call("_log", "Nav[%s]: %s" % [sumber, mesej])

func _debug_set(waypoint: Array, sel: Array, fasa: String) -> void:
	_debug_waypoint = waypoint.duplicate()
	_debug_sel = sel.duplicate()
	_debug_pintu = {}
	_debug_fasa = fasa
	_wp_terakhir = waypoint.size()
	_lapor_debug()

func _debug_selesai() -> void:
	if _debug_waypoint.is_empty() and _debug_sel.is_empty() and _debug_pintu.is_empty() and _debug_fasa == "":
		return
	_debug_waypoint.clear()
	_debug_sel.clear()
	_debug_pintu = {}
	_debug_pintu_arah = ""
	_debug_fasa = ""
	_lapor_debug()

func _kunci_sasaran(sasaran: Vector2) -> Vector2:
	return Vector2(roundf(sasaran.x / 16.0) * 16.0, roundf(sasaran.y / 16.0) * 16.0)

func sasaran_diblok(sasaran: Vector2) -> bool:
	var k := _kunci_sasaran(sasaran)
	if not _blok_sasaran.has(k):
		return false
	if Time.get_ticks_msec() >= int(_blok_sasaran[k]):
		_blok_sasaran.erase(k)
		_cubaan_sasaran.erase(k)
		return false
	return true

func kosongkan_blacklist() -> void:
	_blok_sasaran.clear()
	_cubaan_sasaran.clear()

func keluarkan_blok_sasaran(sasaran: Vector2) -> void:
	if sasaran == Vector2.INF:
		return
	var k := _kunci_sasaran(sasaran)
	_blok_sasaran.erase(k)
	_cubaan_sasaran.erase(k)

func _catat_gagal_sasaran(sasaran: Vector2, label: String) -> void:
	var k := _kunci_sasaran(sasaran)
	var n := int(_cubaan_sasaran.get(k, 0)) + 1
	_cubaan_sasaran[k] = n
	_nav_log("gagal ke %s (%.0f, %.0f) cubaan=%d/%d" % [label, sasaran.x, sasaran.y, n, NAV_CUBAAN_MAKS])
	if n >= NAV_CUBAAN_MAKS:
		var kini := Time.get_ticks_msec()
		for k_l in _blok_sasaran.keys():
			if kini >= int(_blok_sasaran[k_l]):
				_blok_sasaran.erase(k_l)
				_cubaan_sasaran.erase(k_l)
		if not _blok_sasaran.has(k):
			while _blok_sasaran.size() >= NAV_BLOK_MAKS:
				var k_lama = _blok_sasaran.keys()[0]
				_blok_sasaran.erase(k_lama)
				_cubaan_sasaran.erase(k_lama)
			_blok_sasaran[k] = kini + NAV_BLOK_MS
		else:
			_blok_sasaran[k] = kini + NAV_BLOK_MS
		_nav_log("blacklist sasaran %s (%.0f, %.0f) %.0fs" % [label, sasaran.x, sasaran.y, float(NAV_BLOK_MS) / 1000.0])

func pergi_ke(sasaran: Vector2, opsyen: Dictionary = {}) -> bool:
	if bot == null or bot.get("_pemain") == null:
		return false
	var mod: String = str(opsyen.get("mod", sumber))
	if mod == "nav":
		mod = "storage" if sumber == "storage" else "fizik"
	var julat: float = float(opsyen.get("julat", 4.0))
	var maks: float = float(opsyen.get("maks", 20.0))
	var tanpa_had: bool = bool(opsyen.get("tanpa_had", false))
	var label: String = str(opsyen.get("label", ""))
	if label == "":
		label = "(%.0f, %.0f)" % [sasaran.x, sasaran.y]
	var berhenti_gate: bool = bool(opsyen.get("berhenti_gate", false))
	var pos: Vector2 = bot.get("_pemain").global_position
	# Bot dalam mana-mana asteroid base mesti guna grid asteroid 16 px, termasuk
	# untuk sasaran di luar asteroid (kemudian fallback fizik jika perlu).
	if dalam_asteroid_fizik(pos) and mod != "asteroid" and (mod == "fizik" or not dalam_asteroid_fizik(sasaran)):
		mod = "asteroid"
	if sasaran_diblok(sasaran):
		_nav_log("lompat ke %s: sasaran dalam blacklist" % label)
		return false
	var ok := false
	_wp_terakhir = 0
	_sebab_gagal = ""
	fasa_perjalanan = "cari_laluan"
	_nav_log("pergi_ke dari (%.0f, %.0f) ke %s (%.0f, %.0f) mod=%s fasa=cari_laluan" % [pos.x, pos.y, label, sasaran.x, sasaran.y, mod])
	if mod == "storage":
		ok = await jalan_grid_storage(sasaran, julat, maks, label, berhenti_gate)
	elif mod == "asteroid":
		ok = await jalan_grid_asteroid(sasaran, julat, maks, label, berhenti_gate, tanpa_had)
	else:
		ok = await jalan_grid_fizik(sasaran, julat, maks, label, berhenti_gate, tanpa_had)
	if ok:
		fasa_perjalanan = "sampai"
		_cubaan_sasaran.erase(_kunci_sasaran(sasaran))
	else:
		fasa_perjalanan = "gagal"
		if _sebab_gagal == "":
			_sebab_gagal = "tidak_sampai"
		# Pintu yang belum selesai bukan destinasi gagal: jangan blacklist.
		if _sebab_gagal.begins_with("pintu"):
			_nav_log("sasaran %s (%s) tidak di-blacklist kerana pintu belum selesai (%s)" % [label, str(sasaran), _sebab_gagal])
		else:
			_catat_gagal_sasaran(sasaran, label)
	var pos_akhir: Vector2 = bot._pemain.global_position if bot._pemain != null and is_instance_valid(bot._pemain) else pos
	_nav_log("perjalanan dari (%.0f, %.0f) ke %s (%.0f, %.0f) waypoint=%d fasa=%s pos_akhir=(%.0f, %.0f) sebab=%s" % [pos.x, pos.y, label, sasaran.x, sasaran.y, _wp_terakhir, fasa_perjalanan, pos_akhir.x, pos_akhir.y, "-" if ok else _sebab_gagal])
	return ok

# ---- GRID ASTEROID SEDIA ADA ----
func _semua_grid_asteroid() -> Array:
	var hasil: Array = []
	if bot == null or not is_instance_valid(bot) or not bot.is_inside_tree():
		return hasil
	for g in bot.get_tree().get_nodes_in_group("GridNavigasi"):
		if not is_instance_valid(g) or (not g.has_method("semak_sel") and not g.has_method("cari_laluan")):
			continue
		var ibu := g.get_parent()
		if ibu != null and ibu.is_in_group("Asteroid"):
			hasil.append(g)
	return hasil

func _cari_grid() -> Node:
	if bot == null or not is_instance_valid(bot) or not bot.is_inside_tree():
		return null
	var pos := Vector2.INF
	if bot.get("_pemain") != null and is_instance_valid(bot._pemain):
		pos = (bot._pemain as Node2D).global_position
	if _grid != null and is_instance_valid(_grid) and _grid.is_inside_tree():
		var ibu_s := _grid.get_parent()
		if ibu_s == null or not ibu_s.is_in_group("Asteroid"):
			return _grid
		if pos == Vector2.INF or not _grid.has_method("_dalam_asteroid") or bool(_grid.call("_dalam_asteroid", pos)):
			return _grid
	_grid = null
	var calon: Node = null
	var calon_asteroid: Node = null
	for g in bot.get_tree().get_nodes_in_group("GridNavigasi"):
		if not is_instance_valid(g) or (not g.has_method("semak_sel") and not g.has_method("cari_laluan")):
			continue
		var ibu := g.get_parent()
		if ibu != null and ibu.is_in_group("Asteroid"):
			if pos != Vector2.INF and g.has_method("_dalam_asteroid") and bool(g.call("_dalam_asteroid", pos)):
				_grid = g
				return _grid
			if calon_asteroid == null:
				calon_asteroid = g
		elif calon == null:
			calon = g
	_grid = calon_asteroid if calon_asteroid != null else calon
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

func daftar_debug(a) -> void:
	if a != null and not _adaptor_debug.has(a):
		_adaptor_debug.append(a)

func _lapor_debug() -> void:
	for a in _adaptor_debug:
		if a != null and is_instance_valid(a) and a.has_method("_sumber_modul") and str(a._sumber_modul()) == sumber:
			a._debug_waypoint = _debug_waypoint.duplicate()
			a._debug_sel = _debug_sel.duplicate()
			a._debug_pintu = _debug_pintu.duplicate()
			a._debug_pintu_arah = _debug_pintu_arah
			a._debug_fasa = _debug_fasa if _debug_fasa != "" else _fasa
	if bot != null and is_instance_valid(bot) and bot.has_method("lapor_debug_path"):
		bot.call("lapor_debug_path", sumber)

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
	var fasa_guna: String = _debug_fasa if _debug_fasa != "" else _fasa
	return {"fasa": fasa_guna, "waypoint": wp, "sel": sel_pts, "pintu": pintu, "pintu_arah": _debug_pintu_arah, "fasa_perjalanan": fasa_perjalanan}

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

func _jejari_bot() -> float:
	var r = bot.get("JEJARI_LALUAN") if bot != null and is_instance_valid(bot) else null
	if r != null and float(r) > 0.0:
		return float(r)
	return 18.0

func _cari_nod_dinding_base() -> Node2D:
	if bot == null or not is_instance_valid(bot):
		return null
	var lvl = bot.get("_level")
	if lvl != null and is_instance_valid(lvl):
		var n: Node = lvl.get_node_or_null("Y_Sort_Container/GateWalls")
		if n == null:
			n = lvl.find_child("GateWalls", true, false)
		if n is Node2D and not (n as Node).is_queued_for_deletion():
			return n as Node2D
	if bot.is_inside_tree():
		for n2 in bot.get_tree().get_nodes_in_group("DindingBase"):
			if n2 is Node2D and is_instance_valid(n2) and not (n2 as Node).is_queued_for_deletion():
				return n2 as Node2D
	return null

func _nod_gate_base_utama() -> Node2D:
	if bot == null or not is_instance_valid(bot):
		return null
	var lvl = bot.get("_level")
	if lvl != null and is_instance_valid(lvl):
		var n: Node = lvl.get_node_or_null("Y_Sort_Container/Doorway")
		if n == null:
			n = lvl.find_child("Doorway", true, false)
		if n is Node2D and not (n as Node).is_queued_for_deletion():
			return n as Node2D
	var semasa = bot.get("_gate")
	if semasa is Node2D and is_instance_valid(semasa) and not (semasa as Node).is_queued_for_deletion():
		return semasa as Node2D
	if bot.is_inside_tree():
		for n2 in bot.get_tree().get_nodes_in_group("Pintu"):
			if n2 is Node2D and is_instance_valid(n2) and not (n2 as Node).is_queued_for_deletion():
				return n2 as Node2D
	return null

func _rect_bentuk_setempat(shape: Shape2D) -> Rect2:
	if shape is RectangleShape2D:
		var s: Vector2 = (shape as RectangleShape2D).size
		return Rect2(-s * 0.5, s)
	if shape is CircleShape2D:
		var r: float = (shape as CircleShape2D).radius
		return Rect2(-r, -r, r * 2.0, r * 2.0)
	if shape is CapsuleShape2D:
		var cap := shape as CapsuleShape2D
		return Rect2(-cap.radius, -cap.height * 0.5, cap.radius * 2.0, cap.height)
	if shape is SegmentShape2D:
		var seg := shape as SegmentShape2D
		var mn := Vector2(minf(seg.a.x, seg.b.x), minf(seg.a.y, seg.b.y))
		var mx := Vector2(maxf(seg.a.x, seg.b.x), maxf(seg.a.y, seg.b.y))
		return Rect2(mn, mx - mn)
	if shape is ConvexPolygonShape2D:
		var pts: PackedVector2Array = (shape as ConvexPolygonShape2D).points
		if pts.is_empty():
			return Rect2()
		var r2 := Rect2(pts[0], Vector2.ZERO)
		for pt in pts:
			r2 = r2.expand(pt)
		return r2
	if shape is ConcavePolygonShape2D:
		var segs: PackedVector2Array = (shape as ConcavePolygonShape2D).segments
		if segs.is_empty():
			return Rect2()
		var r3 := Rect2(segs[0], Vector2.ZERO)
		for pt2 in segs:
			r3 = r3.expand(pt2)
		return r3
	return Rect2()

func _rect_transform(rect: Rect2, xf: Transform2D) -> Rect2:
	var p0: Vector2 = xf * rect.position
	var p1: Vector2 = xf * Vector2(rect.end.x, rect.position.y)
	var p2: Vector2 = xf * rect.end
	var p3: Vector2 = xf * Vector2(rect.position.x, rect.end.y)
	var hasil := Rect2(p0, Vector2.ZERO)
	hasil = hasil.expand(p3)
	hasil = hasil.expand(p1)
	hasil = hasil.expand(p2)
	return hasil

## Baca saiz sebenar daripada CollisionPolygon2D/CollisionShape2D.
## hanya_area=true mengambil bentuk Area2D (zon interaksi doorway);
## hanya_area=false mengambil bentuk badan/dinding (GateWalls).
func _kumpul_bounds_fizik(node: Node, hanya_area: bool = false) -> Rect2:
	if node == null or not is_instance_valid(node):
		return Rect2()
	var hasil := Rect2()
	var ada := false
	var tindanan: Array = []
	if hanya_area:
		if node is Area2D:
			tindanan.append(node)
		for anak in node.get_children():
			if anak is Area2D:
				tindanan.append(anak)
	else:
		tindanan.append(node)
	while not tindanan.is_empty():
		var n = tindanan.pop_back()
		if n is CollisionPolygon2D:
			var cp := n as CollisionPolygon2D
			for pt in cp.polygon:
				var wp: Vector2 = cp.to_global(pt)
				if not ada:
					hasil = Rect2(wp, Vector2.ZERO)
					ada = true
				else:
					hasil = hasil.expand(wp)
		elif n is CollisionShape2D:
			var cs := n as CollisionShape2D
			if cs.shape != null:
				var tempatan := _rect_bentuk_setempat(cs.shape)
				if tempatan.size != Vector2.ZERO:
					var kotak_g := _rect_transform(tempatan, cs.global_transform)
					if not ada:
						hasil = kotak_g
						ada = true
					else:
						hasil = hasil.merge(kotak_g)
		for anak in n.get_children():
			if anak is Node:
				tindanan.append(anak)
	return hasil if ada else Rect2()

func _zon_pintu_node(node: Node) -> Rect2:
	if node == null or not is_instance_valid(node) or not (node is Node2D):
		return Rect2()
	var zon := _kumpul_bounds_fizik(node, true)
	if zon.size.x > 0.0 and zon.size.y > 0.0:
		return zon
	# Gate tanpa Area2D (contoh pintu ujian): guna bentuk badan jika ada,
	# digabung dengan zon interaksi nisbah radius bot.
	var r := _jejari_bot()
	var pusat: Vector2 = (node as Node2D).global_position
	var lalai := Rect2(pusat + Vector2(-r * 1.3333, -r * 4.5556), Vector2(r * 2.6667, r * 6.5556))
	var badan := _kumpul_bounds_fizik(node, false)
	if badan.size.x > 0.0 and badan.size.y > 0.0:
		return badan.merge(lalai)
	return lalai

func kotak_base_utama() -> Rect2:
	var nod := _cari_nod_dinding_base()
	if nod == null:
		return Rect2()
	var kotak := _kumpul_bounds_fizik(nod, false)
	if kotak.size.x <= 0.0 or kotak.size.y <= 0.0:
		return Rect2()
	return kotak

func _dalam_base_raycast(c: Vector2, jarak: float = 300.0) -> bool:
	# Sandaran untuk base utama yang tiada nod dinding bernama tetapi berpagar fizik.
	var ruang := ruang_fizik()
	if ruang == null:
		return false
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

## Base utama sahaja: bukan asteroid, dan berada dalam kawasan dinding/doorway
## sebenar atau ruang tertutup fizik.
func dalam_base_utama(c: Vector2) -> bool:
	if dalam_asteroid_fizik(c):
		return false
	var g := _cari_grid()
	if g != null:
		var sem := _semak_sel_grid(g, g.call("sel_untuk", c))
		if bool(sem.get("dalam_asteroid", false)):
			return false
	var kotak := kotak_base_utama()
	if kotak.size.x > 0.0 and kotak.size.y > 0.0:
		return kotak.has_point(c)
	return _dalam_base_raycast(c)

func dalam_base_fizikal(c: Vector2) -> bool:
	var g := _cari_grid()
	if g != null:
		var sem := _semak_sel_grid(g, g.call("sel_untuk", c))
		if bool(sem.get("dalam_asteroid", false)):
			# Dalam base asteroid = berada di sel lantai sebenar, bukan kotak
			# kasar atau lubang pintu. Sel perabot yang berlantai dikira dalam.
			return bool(sem.get("ada_floor", false))
	if dalam_asteroid_fizik(c):
		return true
	return dalam_base_utama(c)

## Adakah titik ini di dalam kawasan asteroid (poligon dalam batu)?
## Semak semua grid asteroid dan semua nod Asteroid, bukan grid pertama sahaja.
func dalam_asteroid_fizik(c: Vector2) -> bool:
	if bot != null and is_instance_valid(bot) and bot.is_inside_tree():
		for g in _semua_grid_asteroid():
			if g.has_method("_dalam_asteroid") and bool(g.call("_dalam_asteroid", c)):
				return true
		for g in bot.get_tree().get_nodes_in_group("GridNavigasi"):
			if is_instance_valid(g) and g.has_method("_dalam_asteroid") and bool(g.call("_dalam_asteroid", c)):
				return true
		for a in bot.get_tree().get_nodes_in_group("Asteroid"):
			if is_instance_valid(a) and a.has_method("dalam_asteroid") and bool(a.call("dalam_asteroid", c)):
				return true
	var g2 := _cari_grid()
	if g2 != null:
		if g2.has_method("_dalam_asteroid") and bool(g2.call("_dalam_asteroid", c)):
			return true
		var ibu = g2.get_parent()
		if ibu != null and ibu.has_method("dalam_asteroid") and bool(ibu.call("dalam_asteroid", c)):
			return true
	return false

func ada_asteroid() -> bool:
	if not _semua_grid_asteroid().is_empty():
		return true
	if bot != null and is_instance_valid(bot) and bot.is_inside_tree():
		for a in bot.get_tree().get_nodes_in_group("Asteroid"):
			if is_instance_valid(a):
				return true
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
	return dekat_kotak_base(c)

## Pilih titik masuk di dalam asteroid yang bebas halangan fizikal dan ada
## laluan grid ke sasaran. Jika `dari` diberi, utamakan calon yang ada LOS
## (garis pandang) dengan radius badan dari posisi itu.
func _calon_titik_asteroid(sasaran: Vector2, dari: Vector2 = Vector2.INF) -> Vector2:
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
			if not _titik_terbang_bebas(c):
				continue
			var sel = g.call("sel_untuk", c)
			if not _sel_boleh_lalu(g, sel, false):
				continue
			calon.append(c)
	if calon.is_empty():
		return Vector2.INF
	# Hanya calon yang ada laluan grid ke sasaran.
	var calon_laluan: Array = []
	for c in calon:
		if sasaran == Vector2.INF or not _cari_laluan_grid(g, c, sasaran, false, false).is_empty():
			calon_laluan.append(c)
	if calon_laluan.is_empty():
		return Vector2.INF
	if dari != Vector2.INF:
		for c in calon_laluan:
			if _los_terbang_bebas(dari, c):
				return c
	var terbaik: Vector2 = calon_laluan[0]
	var jarak_terbaik := pos_bot.distance_to(terbaik)
	for c in calon_laluan:
		var d: float = pos_bot.distance_to(c)
		if d < jarak_terbaik:
			jarak_terbaik = d
			terbaik = c
	return terbaik

## Semakan titik waypoint: bukan dalam collider wall/base/asteroid.
func _dekat_pintu_bina(c: Vector2, radius: float = 64.0) -> bool:
	var bg := _cari_build_grid()
	if bg == null:
		return false
	var tiles = bg.get("_tile")
	if not (tiles is Dictionary):
		return false
	for gk in (tiles as Dictionary).keys():
		if not (gk is Vector2i) or int((tiles as Dictionary)[gk]) != JENIS_PINTU:
			continue
		var p: Vector2
		if bg.has_method("_tengah_sel"):
			p = bg.to_global(bg.call("_tengah_sel", gk))
		else:
			p = Vector2(float(gk.x) * SEL + SEL * 0.5, float(gk.y) * SEL + SEL * 0.5)
		if p.distance_to(c) <= radius:
			return true
	return false

func _titik_terbang_bebas(c: Vector2, radius: float = JEJARI_WAYPOINT) -> bool:
	if bot == null or not is_instance_valid(bot):
		return false
	if ada_halangan_di(c, bot.MASK_HALANGAN, radius):
		return false
	var gn := _grid_berkongsi()
	if gn != null and gn.has_method("semak_sel") and gn.has_method("sel_untuk"):
		var sem = gn.call("semak_sel", gn.call("sel_untuk", c))
		if typeof(sem) == TYPE_DICTIONARY and str((sem as Dictionary).get("sebab", "")) == "batu_asteroid":
			# Batu asteroid pejal ditolak sebagai waypoint terbang, kecuali
			# titik pendekatan pintu binaan yang memang duduk di mulut pintu.
			if not _dekat_pintu_bina(c):
				return false
	return true

## Semakan LOS dengan bentuk bulat (radius badan), bukan hanya garis nipis.
func _los_terbang_bebas(dari: Vector2, ke: Vector2, radius: float = JEJARI_WAYPOINT) -> bool:
	if not _titik_terbang_bebas(ke, radius):
		return false
	if dari.distance_to(ke) <= 0.5:
		return true
	var ruang := ruang_fizik()
	if ruang == null:
		return false
	var bentuk := CircleShape2D.new()
	bentuk.radius = radius
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = bentuk
	q.collision_mask = bot.MASK_HALANGAN
	q.collide_with_bodies = true
	q.collide_with_areas = false
	if bot._pemain is CollisionObject2D:
		q.exclude = [(bot._pemain as CollisionObject2D).get_rid()]
	q.transform = Transform2D(0.0, dari)
	q.motion = ke - dari
	var hasil := ruang.cast_motion(q)
	return hasil.size() >= 1 and float(hasil[0]) >= 0.999

## Cari waypoint yang selamat dan ada LOS. Pulangkan Vector2.INF jika tiada.
func _cari_titik_ganti_terbang(dari: Vector2, titik: Vector2, radius: float = JEJARI_WAYPOINT) -> Vector2:
	if _titik_terbang_bebas(titik, radius) and _los_terbang_bebas(dari, titik, radius):
		return titik
	var g := _cari_grid()
	if g != null and g.has_method("sel_untuk") and g.has_method("tengah_sel"):
		var sel: Vector2i = g.call("sel_untuk", titik)
		for r in range(1, 12):
			for dy in range(-r, r + 1):
				for dx in range(-r, r + 1):
					if maxi(absi(dx), absi(dy)) != r:
						continue
					var calon: Vector2 = g.call("tengah_sel", Vector2i(sel.x + dx, sel.y + dy))
					if _titik_terbang_bebas(calon, radius) and _los_terbang_bebas(dari, calon, radius):
						return calon
	for ring in [8.0, 16.0, 24.0, 32.0, 48.0, 64.0, 88.0, 112.0, 144.0]:
		for i in 16:
			var c: Vector2 = titik + Vector2.RIGHT.rotated(TAU * float(i) / 16.0) * float(ring)
			if _titik_terbang_bebas(c, radius) and _los_terbang_bebas(dari, c, radius):
				return c
	return Vector2.INF

## Cari titik dalam kawasan asteroid yang selamat dan boleh dilihat dari `dari`.
## Digunakan sebagai titik masuk apabila sasaran asal terlindung dinding.
## Cari titik lencong di sisi halangan dengan LOS dua hala (dari -> calon -> ke).
## Digunakan sekali bila garis terbang tersentuh collider dinamik (meteorit).
func _cari_titik_lencong_terbang(dari: Vector2, ke: Vector2, radius: float = JEJARI_WAYPOINT) -> Vector2:
	var v := ke - dari
	var panjang := v.length()
	if panjang < 4.0:
		return Vector2.INF
	var perp := (v / panjang).orthogonal()
	var terbaik := Vector2.INF
	var skor := INF
	for frac in [0.8, 0.65, 0.5, 0.35, 0.2]:
		var asas := dari + v * float(frac)
		for side in [1.0, -1.0]:
			for off in [12.0, 20.0, 28.0, 40.0, 52.0, 68.0, 88.0, 112.0, 144.0, 180.0]:
				var c: Vector2 = asas + perp * float(side) * float(off)
				if c.distance_to(dari) <= 3.0 or c.distance_to(ke) <= 3.0:
					continue
				if not _titik_terbang_bebas(c, radius):
					continue
				if not _los_terbang_bebas(dari, c, radius):
					continue
				if not _los_terbang_bebas(c, ke, radius):
					continue
				var s: float = dari.distance_to(c) + c.distance_to(ke)
				if s < skor:
					skor = s
					terbaik = c
	return terbaik

func _titik_terlihat_dalam_asteroid(g: Node, dari: Vector2, dekat: Vector2, radius: float = JEJARI_WAYPOINT) -> Vector2:
	if g == null or not g.has_method("_dalam_asteroid") or not g.has_method("tengah_sel"):
		return Vector2.INF
	# Pastikan poligon dan grid sudah dimuatkan sebelum membaca data dalaman.
	if g.has_method("versi_dinamik"):
		g.call("versi_dinamik")
	var pol = g.get("_poligon_dalam_dunia")
	if not (pol is PackedVector2Array) or (pol as PackedVector2Array).size() < 3:
		return Vector2.INF
	var min_p := Vector2(INF, INF)
	var max_p := Vector2(-INF, -INF)
	for p in (pol as PackedVector2Array):
		min_p.x = minf(min_p.x, p.x)
		min_p.y = minf(min_p.y, p.y)
		max_p.x = maxf(max_p.x, p.x)
		max_p.y = maxf(max_p.y, p.y)
	var saiz := 16.0
	var x0 := int(floor(min_p.x / saiz))
	var x1 := int(floor(max_p.x / saiz))
	var y0 := int(floor(min_p.y / saiz))
	var y1 := int(floor(max_p.y / saiz))
	var terbaik := Vector2.INF
	var skor := INF
	for gy in range(y0, y1 + 1):
		for gx in range(x0, x1 + 1):
			var sel := Vector2i(gx, gy)
			var c: Vector2 = g.call("tengah_sel", sel)
			if not bool(g.call("_dalam_asteroid", c)):
				continue
			if not _titik_terbang_bebas(c, radius):
				continue
			if not _los_terbang_bebas(dari, c, radius):
				continue
			var d: float = c.distance_to(dekat)
			if g.has_method("semak_sel"):
				var sem = g.call("semak_sel", sel)
				if typeof(sem) == TYPE_DICTIONARY:
					var sebab := str(sem.get("sebab", ""))
					if sebab == "dinding" or sebab == "perabot" or sebab == "pintu" or sebab == "batu_asteroid":
						continue
					if not bool(sem.get("ada_floor", false)):
						d += 32.0
			if d < skor:
				skor = d
				terbaik = c
	return terbaik

## Laluan terbang melalui pintu asteroid: pendekatan di luar pintu, dekat
## luar pintu (pintu auto buka <22px), kemudian titik dalam yang ada laluan
## grid ke sasaran. Pulangkan [] jika tiada pintu sesuai.
func _cari_laluan_pintu_asteroid(sasaran: Vector2, dari: Vector2) -> Array:
	var g := _cari_grid()
	if g == null or not g.has_method("_dalam_asteroid"):
		return []
	for calon in _calon_pintu(g):
		var pusat: Vector2 = calon.get("pusat", Vector2.ZERO)
		if not bool(g.call("_dalam_asteroid", pusat)):
			continue
		for d in ARAH4:
			var titik_dalam: Vector2 = pusat + Vector2(d) * 20.0
			if not bool(g.call("_dalam_asteroid", titik_dalam)):
				continue
			var path_dalam: Array = _cari_laluan_grid(g, titik_dalam, sasaran, true, false)
			if path_dalam.is_empty():
				continue
			# Mendarat dekat sel boleh lalu terdekat pada laluan; pergerakan darat
			# selepas ini akan bawa bot ke sel lantai/storage sebenar.
			var dalam: Vector2 = path_dalam[0]
			if not bool(g.call("_dalam_asteroid", dalam)):
				continue
			var arah_keluar := -Vector2(d)
			var dekat_luar: Vector2 = pusat + arah_keluar * 20.0
			var approach: Vector2 = pusat + arah_keluar * 44.0
			if not (_titik_terbang_bebas(approach) and _titik_terbang_bebas(dekat_luar) and _titik_terbang_bebas(dalam)):
				continue
			if not _los_terbang_bebas(dari, approach):
				continue
			if not _los_terbang_bebas(approach, dekat_luar):
				continue
			return [approach, dekat_luar, dalam]
	return []

## Bina laluan terbang ke asteroid. Waypoint disahkan bebas collider dan
## mempunyai LOS. Jika sasaran terlindung dinding, cari titik masuk yang
## selamat dahulu, kemudian ikut laluan A* grid asteroid ke sasaran.
func _laluan_terbang_asteroid(sasaran: Vector2, dari: Vector2) -> Array:
	var g := _cari_grid()
	if g == null:
		return []
	var titik := _calon_titik_asteroid(sasaran, dari)
	if titik == Vector2.INF or not _titik_terbang_bebas(titik):
		titik = _titik_terlihat_dalam_asteroid(g, dari, _pusat_asteroid())
	if titik == Vector2.INF:
		return []
	if _titik_terbang_bebas(titik) and _los_terbang_bebas(dari, titik):
		return [titik]
	var masuk := _titik_terlihat_dalam_asteroid(g, dari, titik)
	if masuk == Vector2.INF:
		return []
	var hasil: Array = [masuk]
	var semasa := masuk
	if masuk.distance_to(titik) <= 8.0:
		return hasil
	var path_grid: Array = _cari_laluan_grid(g, masuk, titik, false, false)
	if path_grid.is_empty():
		return hasil
	var i := 0
	while i < path_grid.size():
		var jump := -1
		for j in range(path_grid.size() - 1, i, -1):
			var pj: Vector2 = path_grid[j]
			if _titik_terbang_bebas(pj) and _los_terbang_bebas(semasa, pj):
				jump = j
				break
		if jump >= 0:
			var pt: Vector2 = path_grid[jump]
			if pt.distance_to(semasa) > 1.0:
				hasil.append(pt)
				semasa = pt
			i = jump + 1
		else:
			var pnext: Vector2 = path_grid[i]
			if _titik_terbang_bebas(pnext) and _los_terbang_bebas(semasa, pnext) and pnext.distance_to(semasa) > 1.0:
				hasil.append(pnext)
				semasa = pnext
			i += 1
	return hasil

## Terbang dalam angkasa (8 arah WASD) ke satu titik. Kelajuan jet lebih
## perlahan daripada jalan base, jadi masa diberi longgar oleh pemanggil.
func _terbang_ke(titik: Vector2, julat: float, maks_saat: float, cuba_lencong: int = 1) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain) or _inp() == null:
		return false
	var pos_awal: Vector2 = bot._pemain.global_position
	if not _titik_terbang_bebas(titik) or not _los_terbang_bebas(pos_awal, titik):
		var ganti := _cari_titik_ganti_terbang(pos_awal, titik)
		if ganti == Vector2.INF:
			bot._log("Nav storage: waypoint (%.0f, %.0f) dalam halangan/LOS gagal; tidak terbang lurus." % [titik.x, titik.y])
			return false
		bot._log("Nav storage: waypoint (%.0f, %.0f) tidak selamat; ganti (%.0f, %.0f)." % [titik.x, titik.y, ganti.x, ganti.y])
		titik = ganti
	var gen := _gen_bot()
	var akhir := Time.get_ticks_msec() + int(maks_saat * 1000.0)
	var pos_semak: Vector2 = bot._pemain.global_position
	var masa_semak := Time.get_ticks_msec()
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
		# Jangan langgar dinding: semak LOS tepat ke sasaran dengan radius badan.
		if not _los_terbang_bebas(pos, titik):
			if cuba_lencong > 0:
				var lencong := _cari_titik_lencong_terbang(pos, titik)
				if lencong == Vector2.INF:
					lencong = _cari_titik_ganti_terbang(pos, titik)
				if lencong != Vector2.INF and lencong.distance_to(pos) > 2.0:
					_lepas_semua()
					var baki := maxf(1.0, float(akhir - Time.get_ticks_msec()) / 1000.0)
					if await _terbang_ke(lencong, 2.0, baki, cuba_lencong - 1):
						cuba_lencong -= 1
						continue
			bot._log("Nav storage: LOS gagal semasa terbang di (%.0f, %.0f) ke (%.0f, %.0f)." % [pos.x, pos.y, titik.x, titik.y])
			_lepas_semua()
			return false
		var n_arah := arah.normalized()
		var kunci_terbang: Array = []
		if n_arah.x > 0.04:
			kunci_terbang.append(KEY_D)
		elif n_arah.x < -0.04:
			kunci_terbang.append(KEY_A)
		if n_arah.y > 0.04:
			kunci_terbang.append(KEY_S)
		elif n_arah.y < -0.04:
			kunci_terbang.append(KEY_W)
		_inp().tekan_wasd(kunci_terbang)
		await bot.get_tree().physics_frame
		if Time.get_ticks_msec() - masa_semak >= 320:
			var pos2: Vector2 = bot._pemain.global_position
			if pos2.distance_to(pos_semak) < 1.2:
				if cuba_lencong > 0:
					var lencong_sk := _cari_titik_lencong_terbang(pos2, titik)
					if lencong_sk == Vector2.INF:
						lencong_sk = _cari_titik_ganti_terbang(pos2, titik)
					if lencong_sk != Vector2.INF and lencong_sk.distance_to(pos2) > 2.0:
						_lepas_semua()
						var baki_sk := maxf(1.0, float(akhir - Time.get_ticks_msec()) / 1000.0)
						if await _terbang_ke(lencong_sk, 2.0, baki_sk, cuba_lencong - 1):
							cuba_lencong -= 1
							pos_semak = bot._pemain.global_position
							masa_semak = Time.get_ticks_msec()
							continue
				bot._log("Nav storage: tersekat di (%.0f, %.0f) arah (%.0f, %.0f) ke (%.0f, %.0f)." % [pos2.x, pos2.y, arah.x, arah.y, titik.x, titik.y])
				_lepas_semua()
				return false
			pos_semak = pos2
			masa_semak = Time.get_ticks_msec()
	_lepas_semua()
	return bot._pemain != null and is_instance_valid(bot._pemain) and bot._pemain.global_position.distance_to(titik) <= julat + 6.0

## Cari laluan terbang sah dari `dari` ke asteroid: laluan terus, laluan
## melalui pintu asteroid, atau staging di keliling asteroid. Pulangkan
## {laluan: Array waypoint, pintu: bool}.
func _cari_laluan_ke_asteroid(sasaran: Vector2, dari: Vector2) -> Dictionary:
	var g := _cari_grid()
	if g == null:
		return {"laluan": [], "pintu": false}
	var pusat := _pusat_asteroid()
	var laluan_ast := _laluan_terbang_asteroid(sasaran, dari)
	var guna_pintu := false
	if not laluan_ast.is_empty() and sasaran != Vector2.INF:
		if _cari_laluan_grid(g, laluan_ast.back(), sasaran, true, false).is_empty():
			laluan_ast = []
	if laluan_ast.is_empty():
		var lp := _cari_laluan_pintu_asteroid(sasaran, dari)
		if not lp.is_empty():
			laluan_ast = lp
			guna_pintu = true
	if laluan_ast.is_empty():
		var jejari_ast := _jejari_asteroid()
		var arah_tuju := (sasaran - pusat).angle() if sasaran != Vector2.INF and sasaran.distance_to(pusat) > 1.0 else 0.0
		var arah_bot := (dari - pusat).angle() if dari.distance_to(pusat) > 1.0 else 0.0
		var sudut_calon: Array = []
		for asas in [arah_tuju, arah_bot]:
			for off in [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6, 2.0, -2.0, 2.4, -2.4, PI]:
				sudut_calon.append(asas + float(off))
		for jarak_tambah in [30.0, 70.0, 130.0, 220.0]:
			for ang in sudut_calon:
				var staging: Vector2 = pusat + Vector2.RIGHT.rotated(float(ang)) * (jejari_ast + float(jarak_tambah))
				if staging.distance_to(dari) <= 4.0:
					continue
				if not (_titik_terbang_bebas(staging) and _los_terbang_bebas(dari, staging)):
					continue
				var sub := _laluan_terbang_asteroid(sasaran, staging)
				if not sub.is_empty() and sasaran != Vector2.INF:
					if _cari_laluan_grid(g, sub.back(), sasaran, true, false).is_empty():
						sub = []
				if sub.is_empty():
					var lp_stg := _cari_laluan_pintu_asteroid(sasaran, staging)
					if lp_stg.is_empty():
						continue
					laluan_ast = [staging]
					laluan_ast.append_array(lp_stg)
					guna_pintu = true
					break
				laluan_ast = [staging]
				for ps in sub:
					if _titik_terbang_bebas(ps) and _los_terbang_bebas(staging, ps):
						laluan_ast.append(ps)
				break
			if not laluan_ast.is_empty():
				break
	var hasil: Array = []
	var semasa := dari
	for p in laluan_ast:
		var w: Vector2 = p
		if w.distance_to(semasa) <= 4.0:
			continue
		if not _titik_terbang_bebas(w):
			continue
		if not _los_terbang_bebas(semasa, w):
			if not (guna_pintu and w == laluan_ast.back()):
				continue
		hasil.append(w)
		semasa = w
	return {"laluan": hasil, "pintu": guna_pintu}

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
	var pusat := _pusat_asteroid()
	var pos0: Vector2 = bot._pemain.global_position
	var laluan_semasa: Array = []
	var pos_anggar := pos0
	var cuba_naik := _dekat_kotak_base_utama(pos0)
	if not cuba_naik:
		var res_terus := _cari_laluan_ke_asteroid(sasaran, pos_anggar)
		var arr_terus: Array = res_terus.get("laluan", [])
		if not arr_terus.is_empty():
			laluan_semasa.append_array(arr_terus)
		else:
			cuba_naik = true
	if cuba_naik:
		var kotak := kotak_base_utama()
		var gate_b := _nod_gate_base_utama()
		var zon_b := _zon_pintu_node(gate_b) if gate_b != null else Rect2()
		var atas: Vector2
		if kotak.size.x > 0.0 and kotak.size.y > 0.0:
			var atas_y: float = kotak.position.y
			if zon_b.size.y > 0.0:
				atas_y = minf(atas_y, zon_b.position.y)
			atas = Vector2(clampf(pos0.x, kotak.position.x, kotak.end.x), atas_y)
		elif zon_b.size.y > 0.0:
			atas = Vector2(clampf(pos0.x, zon_b.position.x, zon_b.end.x), zon_b.position.y)
		else:
			atas = Vector2(pos0.x, pos0.y - _jejari_bot() * 2.0)
		var w_atas := _cari_titik_ganti_terbang(pos_anggar, atas)
		if w_atas != Vector2.INF and w_atas.distance_to(pos_anggar) > 4.0:
			laluan_semasa.append(w_atas)
			pos_anggar = w_atas
		var atas_ast := Vector2(pusat.x, atas.y)
		if atas_ast.distance_to(pos_anggar) > 4.0:
			var w_ast := _cari_titik_ganti_terbang(pos_anggar, atas_ast)
			if w_ast != Vector2.INF and w_ast.distance_to(pos_anggar) > 4.0:
				laluan_semasa.append(w_ast)
				pos_anggar = w_ast
		var res_naik := _cari_laluan_ke_asteroid(sasaran, pos_anggar)
		var arr_naik: Array = res_naik.get("laluan", [])
		if arr_naik.is_empty():
			laluan_semasa.clear()
		else:
			laluan_semasa.append_array(arr_naik)
	if laluan_semasa.is_empty():
		bot._log("Nav storage: tiada waypoint selamat untuk masuk asteroid (pos0=%.0f,%.0f pos_anggar=%.0f,%.0f)." % [pos0.x, pos0.y, pos_anggar.x, pos_anggar.y])
		_fasa = "IDLE"
		_lapor_debug()
		return false
	var laluan: Array = [pos0]
	for p in laluan_semasa:
		laluan.append(p)
	_debug_waypoint = laluan.duplicate()
	_debug_sel = []
	_debug_pintu = {}
	_debug_pintu_arah = ""
	_fasa = "MASUK_ASTEROID"
	_lapor_debug()
	bot._log("Nav storage: terbang ke asteroid laluan %d titik ke (%.0f, %.0f)." % [laluan.size() - 1, (laluan.back() as Vector2).x, (laluan.back() as Vector2).y])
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
		var toleransi := 2.0
		var ok := await _terbang_ke(t, toleransi, masa)
		if not ok and i == laluan.size() - 1:
			var baki := maxf(2.0, float(akhir - Time.get_ticks_msec()) / 1000.0)
			ok = await _terbang_ke(t, 2.0, minf(baki, 10.0))
		if not ok:
			bot._log("Nav storage: gagal terbang ke titik %d (%.0f, %.0f) dari (%.0f, %.0f)." % [
				i, t.x, t.y, bot._pemain.global_position.x, bot._pemain.global_position.y])
			_lepas_semua()
			_fasa = "IDLE"
			_lapor_debug()
			return false
		await bot.get_tree().physics_frame
	await bot.get_tree().physics_frame
	await bot.get_tree().physics_frame
	var pos_akhir: Vector2 = bot._pemain.global_position
	var berjaya := dalam_asteroid_fizik(pos_akhir)
	if berjaya and not dalam_base_fizikal(pos_akhir) and sasaran != Vector2.INF:
		# Titik masuk mungkin ambang pintu tanpa lantai; jalan ikut grid kongsi
		# ke lantai/storage sebenar supaya _di_base dan modul pelapor benar.
		await jalan_grid_storage(sasaran, 16.0, 14.0, "masuk asteroid", false)
		pos_akhir = bot._pemain.global_position
		berjaya = dalam_asteroid_fizik(pos_akhir)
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
	var kotak := kotak_base_utama()
	if kotak.size.x <= 0.0 or kotak.size.y <= 0.0:
		return dalam_base_utama(c)
	var gate_b := _nod_gate_base_utama()
	var zon := _zon_pintu_node(gate_b) if gate_b != null else Rect2()
	var ruang_x: float = zon.size.x * 0.5 if zon.size.x > 0.0 else kotak.size.x * 0.15
	var ruang_y: float = zon.size.y * 0.5 if zon.size.y > 0.0 else kotak.size.y * 0.15
	return kotak.grow_individual(ruang_x, ruang_y, ruang_x, ruang_y).has_point(c)

func dalam_kotak_base(c: Vector2) -> bool:
	return dalam_base_utama(c)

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

func _pintu_permanen(node) -> bool:
	return node != null and is_instance_valid(node) and ("player_in_range" in node) and ("jumlah_digunakan" in node)

func _skor_pintu_permanen(g: Node, calon: Dictionary, sasaran: Vector2, ke_dalam: bool) -> Dictionary:
	var node = calon.get("node", null)
	if not _pintu_permanen(node):
		return {"ok": false}
	var pusat: Vector2 = (node as Node2D).global_position
	var pos_bot_p: Vector2 = bot._pemain.global_position if bot._pemain != null and is_instance_valid(bot._pemain) else Vector2.ZERO
	# Doorway permanen hanya untuk base utama: jangan pilih doorway di luar
	# asteroid semasa bot berada dalam base asteroid.
	if dalam_asteroid_fizik(pos_bot_p) and not dalam_asteroid_fizik(pusat):
		return {"ok": false}
	var zon := _zon_pintu_node(node)
	var axis := Vector2.DOWN
	if node is Node2D:
		var ay: Vector2 = (node as Node2D).global_transform.y
		if ay.length() > 0.001:
			axis = ay.normalized()
	var perp := Vector2(-axis.y, axis.x)
	var pos_bot: Vector2 = bot._pemain.global_position if bot._pemain != null and is_instance_valid(bot._pemain) else Vector2.ZERO
	var titik_sisi: Dictionary = {}
	# Cari satu titik interaksi bebas collider pada setiap sisi pintu.
	for s in [-1.0, 1.0]:
		var jumpa := false
		for jarak in [26.0, 22.0, 30.0, 18.0, 34.0, 40.0, 48.0, 56.0, 64.0, 72.0, 78.0]:
			for pinggir in [0.0, 3.0, -3.0, 6.0, -6.0]:
				var c: Vector2 = pusat + axis * (float(s) * float(jarak)) + perp * float(pinggir)
				if not zon.has_point(c):
					continue
				if ada_halangan_di(c, bot.MASK_HALANGAN, JEJARI_FIZIK_GRID):
					continue
				if _pintu_bina_boleh(c):
					continue
				var gn := _grid_berkongsi()
				if gn != null and gn.has_method("tersekat_titik") and bool(gn.call("tersekat_titik", c)) and not _pintu_permanen_boleh(c):
					continue
				titik_sisi[s] = c
				jumpa = true
				break
			if jumpa:
				break
	if not titik_sisi.has(-1.0) or not titik_sisi.has(1.0):
		return {"ok": false}
	var p_neg: Vector2 = titik_sisi[-1.0]
	var p_pos: Vector2 = titik_sisi[1.0]
	# Sisi bot semasa menjadi titik mula; klik akan teleport ke sisi lain.
	var bot_dot: float = (pos_bot - pusat).dot(axis)
	var mula_sisi := p_pos
	var sisi_lain := p_neg
	if bot_dot < 0.0:
		mula_sisi = p_neg
		sisi_lain = p_pos
	if absf(bot_dot) < 4.0 and pos_bot.distance_to(p_neg) < pos_bot.distance_to(p_pos):
		mula_sisi = p_neg
		sisi_lain = p_pos
	var dalam := mula_sisi
	var luar := sisi_lain
	if ke_dalam:
		luar = mula_sisi
		dalam = sisi_lain
	var skor := 100.0 - pos_bot.distance_to(mula_sisi) * 0.05
	return {
		"ok": true, "pusat": pusat, "dalam": dalam, "luar": luar,
		"tengah": pusat, "normal": axis,
		"sel": g.call("sel_untuk", pusat),
		"sel_dalam": g.call("sel_untuk", dalam), "sel_luar": g.call("sel_untuk", luar),
		"node": node, "jenis": "node", "permanen": true,
		"klik": pusat + Vector2(0.0, -8.0), "skor": skor,
	}

func _skor_pintu(g: Node, calon: Dictionary, sasaran: Vector2, ke_dalam: bool) -> Dictionary:
	var node_calon = calon.get("node", null)
	if _pintu_permanen(node_calon):
		return _skor_pintu_permanen(g, calon, sasaran, ke_dalam)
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

func cari_pintu(sasaran: Vector2 = Vector2.INF, ke_dalam: bool = true, pilihan: Vector2 = Vector2.INF) -> Dictionary:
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
		if pilihan != Vector2.INF and (info.get("pusat", Vector2.ZERO) as Vector2).distance_to(pilihan) <= 8.0:
			s += 100000.0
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
	_inp().tekan_wasd(_kunci_kardinal(arah))

func _lepas_semua() -> void:
	if _inp() != null:
		_inp().lepas_semua_wasd()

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
		_inp().tekan_wasd(kunci)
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
		_inp().tekan_wasd(kunci)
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
		if pos2.distance_to(pos_semak) >= TOL_SEKAT_BOT:
			pos_semak = pos2
			masa_semak = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - masa_semak >= MASA_SEKAT_BOT_MS:
			_lepas_semua()
			_nav_log("Tersekat di (%.0f, %.0f) ke %s: pos tidak berubah >%.0fpx selama %.1fs." % [
				pos2.x, pos2.y, label if label != "" else "(%.0f, %.0f)" % [titik.x, titik.y],
				TOL_SEKAT_BOT, float(MASA_SEKAT_BOT_MS) / 1000.0])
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
		if pos2.distance_to(pos_semak) >= TOL_SEKAT_BOT:
			pos_semak = pos2
			masa_semak = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - masa_semak >= MASA_SEKAT_BOT_MS:
			_lepas_semua()
			_nav_log("Tersekat di segmen grid (%.0f, %.0f): pos tidak berubah >%.0fpx selama %.1fs." % [
				pos2.x, pos2.y, TOL_SEKAT_BOT, float(MASA_SEKAT_BOT_MS) / 1000.0])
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
		_inp().tekan_wasd(kunci)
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
		if _pintu_bina_boleh(center):
			if not await _tunggu_pintu_bina_terbuka(center, akhir_ms, nama):
				return {"ok": false, "sekat": false, "arah": Vector2.ZERO}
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

func _buka_atau_tunggu_pintu(info: Dictionary, _mula: Vector2, akhir: Vector2, akhir_ms: int = 0) -> bool:
	_lepas_semua()
	# Pintu binaan BuildGrid terbuka automatik bila pemain menghampiri pusat.
	# Tunggu sehingga collider pintu terbuka; jangan tolak destinasi.
	var pusat: Vector2 = info.get("pusat", Vector2.ZERO)
	if _pintu_bina_boleh(pusat):
		var had: int = akhir_ms if akhir_ms > 0 else Time.get_ticks_msec() + 3000
		if not await _tunggu_pintu_bina_terbuka(pusat, had):
			return false
	# Pintu group Pintu yang ada kaedah buka juga dipanggil di sini.
	var node = info.get("node", null)
	if node != null and is_instance_valid(node) and node.has_method("buka"):
		node.call("buka")
	await bot.get_tree().physics_frame
	await bot.get_tree().physics_frame
	return true

func _lalui_pintu_permanen(info_awal: Dictionary, ke_dalam: bool, akhir_ms: int, nama: String) -> bool:
	var info := info_awal
	var node = info.get("node", null)
	if not _pintu_permanen(node):
		return false
	var mula: Vector2 = info.get("luar", Vector2.ZERO) if ke_dalam else info.get("dalam", Vector2.ZERO)
	_set_fasa("APPROACH")
	var pos_mula: Vector2 = bot._pemain.global_position
	if pos_mula.distance_to(mula) > 8.0:
		# A* hujung sel grid boleh tersasar sedikit dari titik interaksi;
		# align tepat dilakukan selepas ini.
		var res_jalan: Dictionary = await _jalan_fizik_ke_titik(mula, 8.0, akhir_ms, nama + " pendekatan")
		if not bool(res_jalan.get("ok", false)):
			_lepas_semua()
			var pos_j: Vector2 = bot._pemain.global_position if bot._pemain != null and is_instance_valid(bot._pemain) else pos_mula
			var gp_j: Vector2 = (node as Node2D).global_position if is_instance_valid(node) else Vector2.ZERO
			_sebab_gagal = "pintu_permanen_gagal_approach"
			_nav_log("Pintu permanen (%.0f, %.0f): gagal hampiri titik interaksi (%.0f, %.0f) dari (%.0f, %.0f); kekal modul semasa." % [
				gp_j.x, gp_j.y, mula.x, mula.y, pos_j.x, pos_j.y])
			return false
	_set_fasa("ALIGN")
	var had_align: int = mini(1500, maxi(200, akhir_ms - Time.get_ticks_msec()))
	# Toleransi align pintu permanen lebih longgar sedikit: titik interaksi
	# berada dalam zon gate yang luas, dan 1 px terlalu ketat untuk langkah
	# WASD satu frame (boleh berayun di sekitar titik).
	var tol_align: float = maxf(TOL_PUSAT, 6.0)
	var res_align := await _gerak_ke_titik_4arah(mula, tol_align, had_align, nama + " align")
	if not bool(res_align.get("ok", false)):
		_lepas_semua()
		var pos_a: Vector2 = bot._pemain.global_position
		_sebab_gagal = "pintu_permanen_gagal_align"
		_nav_log("Pintu permanen (%.0f, %.0f): gagal align ke titik interaksi (%.0f, %.0f) dari (%.0f, %.0f); kekal modul semasa." % [
			(node as Node2D).global_position.x, (node as Node2D).global_position.y, mula.x, mula.y, pos_a.x, pos_a.y])
		return false
	_set_fasa("CROSS")
	var gen := _gen_bot()
	var tamat_zon: int = mini(akhir_ms, Time.get_ticks_msec() + 800)
	while Time.get_ticks_msec() < tamat_zon:
		if _dibatalkan(gen):
			_lepas_semua()
			return false
		if not is_instance_valid(node):
			break
		if bool(node.get("player_in_range")):
			break
		await bot.get_tree().physics_frame
	var dalam_zon: bool = is_instance_valid(node) and bool(node.get("player_in_range"))
	var objek_klik: Vector2 = info.get("klik", (node as Node2D).global_position + Vector2(0.0, -8.0)) if is_instance_valid(node) else Vector2.ZERO
	var cuba_klik := 0
	var berjaya := false
	while cuba_klik < 2 and not berjaya:
		cuba_klik += 1
		if cuba_klik > 1:
			# Cubaan kedua "kemudian": beri jeda pendek dahulu.
			var jeda: int = Time.get_ticks_msec() + 350
			while Time.get_ticks_msec() < jeda:
				await bot.get_tree().physics_frame
		if Time.get_ticks_msec() >= akhir_ms or bot._pemain == null or not is_instance_valid(bot._pemain):
			break
		if not is_instance_valid(node):
			break
		if not bool(node.get("player_in_range")):
			var pos_nudge: Vector2 = bot._pemain.global_position
			if pos_nudge.distance_to(mula) > TOL_PUSAT:
				await _gerak_ke_titik_4arah(mula, TOL_PUSAT, mini(600, maxi(100, akhir_ms - Time.get_ticks_msec())), nama + " zon")
		var pos0: Vector2 = bot._pemain.global_position
		var jumlah0: int = int(node.get("jumlah_digunakan"))
		await _inp().klik_dunia(objek_klik)
		var tamat_tunggu: int = Time.get_ticks_msec() + 1200
		while Time.get_ticks_msec() < tamat_tunggu:
			if _dibatalkan(gen):
				_lepas_semua()
				return false
			if bot._pemain == null or not is_instance_valid(bot._pemain):
				break
			var pos1: Vector2 = bot._pemain.global_position
			if pos1.distance_to(pos0) > 8.0:
				berjaya = true
				break
			if is_instance_valid(node) and int(node.get("jumlah_digunakan")) != jumlah0:
				await bot.get_tree().physics_frame
				pos1 = bot._pemain.global_position
				if pos1.distance_to(pos0) > 8.0:
					berjaya = true
				break
			await bot.get_tree().physics_frame
		if not berjaya:
			var gp: Vector2 = (node as Node2D).global_position if is_instance_valid(node) else Vector2.ZERO
			_nav_log("Pintu permanen (%.0f, %.0f) klik %d: posisi tidak berubah dalam zon=%s." % [gp.x, gp.y, cuba_klik, str(dalam_zon)])
	if berjaya:
		_lepas_semua()
		var pos_akhir: Vector2 = bot._pemain.global_position
		var gp2: Vector2 = (node as Node2D).global_position if is_instance_valid(node) else Vector2.ZERO
		_nav_log("Pintu permanen (%.0f, %.0f) klik %d: posisi berubah ke (%.0f, %.0f)." % [gp2.x, gp2.y, cuba_klik, pos_akhir.x, pos_akhir.y])
		_set_fasa("INSIDE" if ke_dalam else "OUTSIDE")
		return true
	_sebab_gagal = "pintu_permanen_tidak_berubah"
	var pos_g: Vector2 = bot._pemain.global_position if bot._pemain != null and is_instance_valid(bot._pemain) else Vector2.ZERO
	var gp3: Vector2 = (node as Node2D).global_position if is_instance_valid(node) else Vector2.ZERO
	_nav_log("Pintu permanen (%.0f, %.0f) gagal: posisi tidak berubah selepas %d klik (dalam_zon=%s, pos=(%.0f, %.0f)); kekal modul semasa." % [
		gp3.x, gp3.y, cuba_klik, str(dalam_zon), pos_g.x, pos_g.y])
	_lepas_semua()
	return false

func _lalui_pintu_penuh(info_awal: Dictionary, ke_dalam: bool, sasaran: Vector2, akhir_ms: int, nama: String) -> bool:
	var info := info_awal
	if _pintu_permanen(info.get("node", null)):
		return await _lalui_pintu_permanen(info, ke_dalam, akhir_ms, nama)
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
		if not await _buka_atau_tunggu_pintu(info, mula, akhir, akhir_ms):
			_lepas_semua()
			return false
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

func lintas_pintu(sasaran: Vector2 = Vector2.INF, ke_dalam: bool = true, maks_saat: float = 16.0, pilihan: Vector2 = Vector2.INF) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	var g := _cari_grid()
	if g == null:
		return false
	var akhir_ms: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	_set_fasa("DISCOVER")
	discover_storage()
	var info := cari_pintu(sasaran, ke_dalam, pilihan)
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
func jalan_grid_storage(sasaran: Vector2, julat: float = 4.0, maks_saat: float = 20.0, label: String = "", berhenti_gate: bool = false) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	_debug_waypoint.clear()
	_debug_sel.clear()
	_debug_pintu = {}
	_debug_pintu_arah = ""
	var g := _cari_grid()
	if g == null:
		return await jalan_grid_fizik(sasaran, julat, maks_saat, label, berhenti_gate)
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

# ---- GRID FIZIKAL BERLAPIS (16/8/4 px) ----
func cell_size_for_distance(d: float) -> int:
	if d > 512.0:
		return 16
	elif d > 256.0:
		return 8
	return 4

func build_grid(size: int) -> void:
	if not _grid_static.has(size):
		_grid_static[size] = {}

func refresh_meteor_tiles() -> void:
	_grid_meteors.clear()
	if bot != null and is_instance_valid(bot) and bot.has_method("kamus_meteorit"):
		var km = bot.call("kamus_meteorit")
		if km is Dictionary:
			for id_k in (km as Dictionary).keys():
				var m = km[id_k]
				if m is Node2D and is_instance_valid(m):
					_grid_meteors.append((m as Node2D).global_position)

func tile_blocked_dynamic(t: Vector2i, size: int) -> bool:
	var c := grid_to_world(t, size)
	for mp in _grid_meteors:
		if c.distance_to(mp) < 28.0:
			return true
	return false

func _pintu_bina_boleh(c: Vector2) -> bool:
	if bot == null or not is_instance_valid(bot) or not bot.is_inside_tree():
		return false
	var bg = bot.get_tree().get_first_node_in_group("BuildGrid")
	if bg == null:
		return false
	var tile = bg.get("_tile")
	if typeof(tile) != TYPE_DICTIONARY:
		return false
	var sel := Vector2i(int(floor(c.x / 16.0)), int(floor(c.y / 16.0)))
	return int((tile as Dictionary).get(sel, -1)) == 2

func _pintu_bina_terbuka(c: Vector2) -> bool:
	if bot == null or not is_instance_valid(bot):
		return false
	return not ada_halangan_di(c, bot.MASK_HALANGAN, 1.0)

func _tunggu_pintu_bina_terbuka(c: Vector2, akhir_ms: int, nama: String = "") -> bool:
	if not _pintu_bina_boleh(c):
		return true
	if _pintu_bina_terbuka(c):
		return true
	var gen := _gen_bot()
	# Tunggu sehingga pintu auto buka (pemain menghampiri <=22px). Jangan
	# tolak destinasi hanya kerana pintu belum terbuka.
	var tamat: int = maxi(akhir_ms, Time.get_ticks_msec() + 3000)
	while Time.get_ticks_msec() < tamat:
		if _dibatalkan(gen):
			_lepas_semua()
			return false
		if bot == null or not is_instance_valid(bot) or bot._pemain == null or not is_instance_valid(bot._pemain):
			return false
		if not _pintu_bina_boleh(c):
			return true
		if _pintu_bina_terbuka(c):
			_lepas_semua()
			return true
		await bot.get_tree().physics_frame
	_sebab_gagal = "pintu_bina_tidak_terbuka"
	_lepas_semua()
	_nav_log("Pintu binaan di (%.0f, %.0f) belum terbuka selepas menunggu; sasaran tidak ditolak (%s)." % [c.x, c.y, nama])
	return false

func _grid_berkongsi() -> Node:
	if bot == null or not is_instance_valid(bot) or not bot.is_inside_tree():
		return null
	return bot.get_tree().get_first_node_in_group("GridNavigasi")

## Sel interaksi gate permanen (Doorway_Actual) sahaja yang dikecualikan
## daripada halangan fizikal. Kotak diambil daripada node Pintu sebenar,
## bukan kotak buta yang meliputi seluruh kawasan base.
func _pintu_permanen_boleh(c: Vector2) -> bool:
	if bot == null or not is_instance_valid(bot) or not bot.is_inside_tree():
		return false
	for g in bot.get_tree().get_nodes_in_group("Pintu"):
		if not (g is Node2D) or not is_instance_valid(g):
			continue
		if not ("player_in_range" in g):
			continue
		var zon := _zon_pintu_node(g).grow(2.0)
		if zon.has_point(c):
			return true
	return false

func _walkable_fizik(t: Vector2i, size: int, use_dynamic: bool) -> bool:
	var gn := _grid_berkongsi()
	if gn != null:
		var versi: int = int(gn.call("versi_dinamik"))
		if versi != _versi_grid_berkongsi:
			_versi_grid_berkongsi = versi
			_grid_static.clear()
	if not _grid_static.has(size):
		_grid_static[size] = {}
	var d: Dictionary = _grid_static[size]
	if not d.has(t):
		var c := grid_to_world(t, size)
		var blocked := ada_halangan_di(c, bot.MASK_HALANGAN, JEJARI_FIZIK_GRID)
		var pintu_bina := _pintu_bina_boleh(c)
		# Sel interaksi gate permanen dikecualikan daripada grid perabot lama
		# (ujian P5), tetapi A* guna semakan ketat di bawah untuk menolak titik
		# yang benar-benar berada dalam collider.
		if blocked and _pintu_permanen_boleh(c):
			blocked = false
		# Pintu binaan dirancang boleh lalu, tetapi pergerakan mesti tunggu
		# collider pintu benar-benar terbuka (auto-buka) sebelum masuk.
		if blocked and pintu_bina:
			blocked = false
		if not blocked and gn != null and gn.has_method("tersekat_titik") and not di_base():
			if bool(gn.call("tersekat_titik", c)) and not pintu_bina and not _pintu_permanen_boleh(c):
				blocked = true
		d[t] = blocked
	if d[t]:
		return false
	if use_dynamic:
		if not di_base() and tile_blocked_dynamic(t, size):
			return false
		var c2 := grid_to_world(t, size)
		if not di_base() and dalam_kotak_base(c2) and not dalam_lubang_gate_maya(c2):
			return false
	return true

func _walkable_fizik_ketat(t: Vector2i, size: int, use_dynamic: bool) -> bool:
	if not _walkable_fizik(t, size, use_dynamic):
		return false
	var c := grid_to_world(t, size)
	if _pintu_bina_boleh(c):
		return true
	# Titik yang jatuh dalam collider (termasuk dalam zon gate permanen)
	# mesti ditolak sebagai waypoint A*, walaupun zon gate dikecualikan grid.
	if _pintu_permanen_boleh(c) and ada_halangan_di(c, bot.MASK_HALANGAN, JEJARI_FIZIK_GRID):
		return false
	return true

func _had_grid_fizik() -> int:
	var had: int = HAD_GRID_FIZIK
	if bot != null and is_instance_valid(bot):
		var h = bot.get("HAD_GRID")
		if h != null:
			had = maxi(int(h), HAD_GRID_FIZIK)
	return had

func nearest_walkable_fizik(t: Vector2i, size: int, use_dynamic: bool) -> Variant:
	if _walkable_fizik_ketat(t, size, use_dynamic):
		return t
	for r in range(1, CARI_SEL_FIZIK_MAKS + 1):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				var nb := Vector2i(t.x + dx * size, t.y + dy * size)
				if _walkable_fizik_ketat(nb, size, use_dynamic):
					return nb
	return null

func heur(a: Vector2i, b: Vector2i, size: int) -> int:
	return (absi(a.x - b.x) + absi(a.y - b.y)) / size

func astar_path(start_w: Vector2, goal_w: Vector2, size: int, use_dynamic: bool, rekam_debug: bool = true) -> Array:
	refresh_meteor_tiles()
	_sebab_astar = ""
	var start = nearest_walkable_fizik(world_to_grid(start_w, size), size, use_dynamic)
	if start == null:
		_sebab_astar = "tiada_titik_mula"
		return []
	var goal = nearest_walkable_fizik(world_to_grid(goal_w, size), size, use_dynamic)
	if goal == null:
		_sebab_astar = "tiada_titik_tujuan"
		return []
	var open: Array = [start]
	var came: Dictionary = {}
	var gscore: Dictionary = {start: 0}
	var fscore: Dictionary = {start: heur(start, goal, size)}
	var closed: Dictionary = {}
	var had_grid: int = _had_grid_fizik()
	var mula_ms: int = Time.get_ticks_msec()
	while open.size() > 0:
		if closed.size() > 0 and closed.size() % 256 == 0 and Time.get_ticks_msec() - mula_ms > MASA_ASTAR_FIZIK_MS:
			_sebab_astar = "had_masa"
			return []
		var cur = open[0]
		var cur_i := 0
		for i in range(1, open.size()):
			if fscore.get(open[i], 1000000) < fscore.get(cur, 1000000):
				cur = open[i]
				cur_i = i
		if cur == goal:
			var path: Array = [cur]
			while came.has(cur):
				cur = came[cur]
				path.push_front(cur)
			var out: Array = []
			for t in path:
				out.append(grid_to_world(t, size))
			if rekam_debug:
				_debug_set(out, out, "ASTAR")
			return out
		open.remove_at(cur_i)
		closed[cur] = true
		if closed.size() >= had_grid:
			_sebab_astar = "had_petak"
			return []
		for d in [Vector2i(size, 0), Vector2i(-size, 0), Vector2i(0, size), Vector2i(0, -size)]:
			var nb: Vector2i = cur + (d as Vector2i)
			if closed.has(nb):
				continue
			if not _walkable_fizik_ketat(nb, size, use_dynamic):
				continue
			var tentative: int = int(gscore[cur]) + 1
			if tentative < int(gscore.get(nb, 1000000)):
				came[nb] = cur
				gscore[nb] = tentative
				fscore[nb] = tentative + heur(nb, goal, size)
				if not open.has(nb):
					open.append(nb)
	_sebab_astar = "tiada_laluan"
	return []

func gerak_arah_fizik(arah: Vector2, saat: float) -> float:
	if arah.length() < 0.01 or bot._pemain == null:
		return 0.0
	var inp = _inp()
	if inp == null:
		return 0.0
	var mula: Vector2 = bot._pemain.global_position
	var akhir_t: int = Time.get_ticks_msec() + int(saat * 1000.0)
	var kunci: Array = inp.kunci_arah_lapan(arah.normalized())
	var gen := _gen_bot()
	while Time.get_ticks_msec() < akhir_t:
		if _dibatalkan(gen):
			inp.lepas_semua_wasd()
			return 0.0
		var pulih = bot.get("bot_pulih")
		if pulih != null and pulih.has_method("_perlu_respawn") and bool(pulih.call("_perlu_respawn")):
			inp.lepas_semua_wasd()
			return 0.0
		inp.tekan_wasd(kunci)
		await bot.get_tree().physics_frame
	inp.lepas_semua_wasd()
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return 0.0
	return bot._pemain.global_position.distance_to(mula)

func _tenaga_habis() -> bool:
	if bot == null or not is_instance_valid(bot) or not bot.has_method("tenaga"):
		return false
	var t = bot.call("tenaga")
	return float(t) <= 0.0

func jalan_ke_fizik(sasaran: Vector2, julat: float = bot.JARAK_SAMPAI, maks_saat: float = 12.0, label: String = "") -> bool:
	if bot._pemain == null:
		return false
	var mula: Vector2 = bot._pemain.global_position
	_debug_set([mula, sasaran], [], "TERUS")
	var ok: bool = await _jalan_ke_dalam_fizik(sasaran, julat, maks_saat, label)
	_debug_selesai()
	return ok

func _jalan_ke_dalam_fizik(sasaran: Vector2, julat: float = bot.JARAK_SAMPAI, maks_saat: float = 12.0, label: String = "") -> bool:
	if bot._pemain == null:
		return false
	var inp = _inp()
	if inp == null:
		return false
	var nama: String = label if label != "" else "(%.0f, %.0f)" % [sasaran.x, sasaran.y]
	var akhir: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	var sisi: int = 1
	var jejak: Vector2 = bot._pemain.global_position
	var masa_jejak: int = Time.get_ticks_msec()
	var gen := _gen_bot()
	while Time.get_ticks_msec() < akhir:
		if _dibatalkan(gen):
			inp.lepas_semua_wasd()
			return false
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			return false
		var pulih = bot.get("bot_pulih")
		if pulih != null and pulih.has_method("_perlu_respawn") and bool(pulih.call("_perlu_respawn")):
			inp.lepas_semua_wasd()
			return false
		if _tenaga_habis():
			inp.lepas_semua_wasd()
			if bot.has_method("_log"):
				bot._log("Tenaga kosong semasa jalan; berhenti.")
			return false
		var pos: Vector2 = bot._pemain.global_position
		if pos.distance_to(sasaran) <= julat:
			inp.lepas_semua_wasd()
			return true
		var arah_sasar: Vector2 = (sasaran - pos).normalized()
		var gerak: float = float(await gerak_arah_fizik(arah_sasar, 0.12))
		pos = bot._pemain.global_position
		if pos.distance_to(sasaran) <= julat:
			inp.lepas_semua_wasd()
			return true
		if gerak >= 2.0:
			if Time.get_ticks_msec() - masa_jejak >= 1200:
				jejak = pos
				masa_jejak = Time.get_ticks_msec()
			continue
		inp.lepas_semua_wasd()
		var berjaya: bool = false
		var sudut_asas: float = arah_sasar.angle()
		for s_dir in [sisi, -sisi]:
			for step in [0.5, 1.0, 1.57, 2.2, 2.8]:
				var arah_cuba: Vector2 = Vector2.RIGHT.rotated(sudut_asas + step * float(s_dir))
				var depan: Vector2 = pos + arah_cuba * 14.0
				if halangan_di(depan):
					continue
				var g2: float = float(await gerak_arah_fizik(arah_cuba, 0.18))
				pos = bot._pemain.global_position
				if pos.distance_to(sasaran) <= julat:
					inp.lepas_semua_wasd()
					return true
				if g2 >= 2.0:
					berjaya = true
					sisi = int(s_dir)
					break
			if berjaya:
				break
		if not berjaya:
			var arah8: Array = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2(-1, -1).normalized(), Vector2(1, -1).normalized(), Vector2(-1, 1).normalized(), Vector2(1, 1).normalized()]
			for a8 in arah8:
				var g3: float = float(await gerak_arah_fizik(a8, 0.2))
				pos = bot._pemain.global_position
				if pos.distance_to(sasaran) <= julat:
					inp.lepas_semua_wasd()
					return true
				if g3 >= 2.0:
					berjaya = true
					break
		if Time.get_ticks_msec() - masa_jejak >= 1500:
			if bot._pemain.global_position.distance_to(jejak) < 4.0:
				sisi = -sisi
				if bot.has_method("_log"):
					bot._log("Sangkut di (%.0f, %.0f) ke %s; tukar sisi." % [pos.x, pos.y, nama])
				var arah_lepas: Vector2 = Vector2.RIGHT.rotated(sudut_asas + 1.57 * float(sisi))
				await gerak_arah_fizik(arah_lepas, 0.35)
			jejak = bot._pemain.global_position
			masa_jejak = Time.get_ticks_msec()
	inp.lepas_semua_wasd()
	return bot._pemain != null and bot._pemain.global_position.distance_to(sasaran) <= julat + 6.0

func jalan_ke_simple(sasaran: Vector2, julat: float = 2.0, maks_saat: float = 2.0, berhenti_gate: bool = false) -> bool:
	if bot._pemain == null:
		return false
	if _debug_dalam_laluan:
		return await _jalan_ke_simple_dalam(sasaran, julat, maks_saat, berhenti_gate)
	var mula: Vector2 = bot._pemain.global_position
	_debug_set([mula, sasaran], [], "TERUS")
	var ok: bool = await _jalan_ke_simple_dalam(sasaran, julat, maks_saat, berhenti_gate)
	_debug_selesai()
	return ok

func _jalan_ke_simple_dalam(sasaran: Vector2, julat: float = 2.0, maks_saat: float = 2.0, berhenti_gate: bool = false) -> bool:
	if bot._pemain == null:
		return false
	var inp = _inp()
	if inp == null:
		return false
	var akhir: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	var gen := _gen_bot()
	var gate = bot.get("_gate")
	while Time.get_ticks_msec() < akhir:
		if _dibatalkan(gen):
			inp.lepas_semua_wasd()
			return false
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			return false
		if berhenti_gate and gate != null and is_instance_valid(gate) and bool(gate.get("player_in_range")):
			inp.lepas_semua_wasd()
			return true
		if bot._pemain.global_position.distance_to(sasaran) <= julat:
			inp.lepas_semua_wasd()
			return true
		var arah: Vector2 = sasaran - bot._pemain.global_position
		inp.tekan_wasd(inp.kunci_untuk_arah(arah))
		await bot.get_tree().physics_frame
	inp.lepas_semua_wasd()
	return bot._pemain != null and bot._pemain.global_position.distance_to(sasaran) <= julat + 2.0

func boleh_capai_fizik(sasaran: Vector2) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return true
	var pos_bot: Vector2 = bot._pemain.global_position
	var bot_di_asteroid: bool = dalam_asteroid_fizik(pos_bot)
	if bot_di_asteroid and not dalam_asteroid_fizik(sasaran):
		# Gate resolver mengurus pintu/base utama; bot boleh keluar asteroid.
		return true
	if not di_base() and not bot_di_asteroid and dalam_kotak_base(sasaran) and not dalam_lubang_gate_maya(sasaran):
		return false
	var dist: float = pos_bot.distance_to(sasaran)
	var size := cell_size_for_distance(dist)
	var senarai_saiz: Array = [size]
	for sz in bot.GRID_SIZES:
		if not senarai_saiz.has(sz):
			senarai_saiz.append(sz)
	for sz in senarai_saiz:
		if not astar_path(pos_bot, sasaran, int(sz), true, false).is_empty():
			return true
	return false

func _cari_astar_fizik(sasaran: Vector2) -> Dictionary:
	var dist: float = bot._pemain.global_position.distance_to(sasaran)
	var size := cell_size_for_distance(dist)
	var senarai: Array = [size]
	for sz in [16, 8, 4]:
		if not senarai.has(sz):
			senarai.append(sz)
	var terakhir := "tiada_laluan"
	for sz in senarai:
		var path: Array = astar_path(bot._pemain.global_position, sasaran, int(sz), true, false)
		if not path.is_empty():
			return {"ok": true, "path": path, "size": int(sz)}
		if _sebab_astar != "":
			terakhir = _sebab_astar
	return {"ok": false, "path": [], "size": 0, "sebab": terakhir}

func _slide_fizik(arah_halang: Vector2, had_ms: int = 180) -> bool:
	if bot == null or bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	var pos0: Vector2 = bot._pemain.global_position
	var calon: Array = []
	if arah_halang.length() >= 0.01:
		var n := arah_halang.normalized()
		calon = [Vector2(-n.y, n.x), Vector2(n.y, -n.x)]
	else:
		calon = [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]
	for arah in calon:
		var a: Vector2 = arah as Vector2
		if ada_halangan_di(pos0 + a * 9.0, bot.MASK_HALANGAN, 5.0):
			continue
		if ada_halangan_di(pos0 + a * 3.0, bot.MASK_HALANGAN, 5.0):
			continue
		var tamat: int = Time.get_ticks_msec() + had_ms
		var gen := _gen_bot()
		while Time.get_ticks_msec() < tamat:
			if _dibatalkan(gen):
				_lepas_semua()
				return false
			if bot._pemain == null or not is_instance_valid(bot._pemain):
				return false
			_inp().tekan_wasd(_kunci_kardinal(a))
			await bot.get_tree().physics_frame
		_lepas_semua()
		if bot._pemain.global_position.distance_to(pos0) >= 1.0:
			return true
	return false

## Semak garis lurus bebas halangan dengan beberapa ray pada jejari bot.
func _ada_los_lurus(mula: Vector2, akhir: Vector2, radius: float = -1.0) -> bool:
	var seg := akhir - mula
	if seg.length() <= 0.5:
		return true
	var ruang := ruang_fizik()
	if ruang == null:
		return false
	var r: float = JEJARI_FIZIK_GRID if radius < 0.0 else radius
	var n := seg.normalized()
	var perp := Vector2(-n.y, n.x)
	var exclude: Array = []
	if bot._pemain is CollisionObject2D:
		exclude.append((bot._pemain as CollisionObject2D).get_rid())
	for off in [-r, -r * 0.5, 0.0, r * 0.5, r]:
		var o: Vector2 = perp * float(off)
		var q := PhysicsRayQueryParameters2D.create(mula + o, akhir + o, bot.MASK_HALANGAN)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		q.exclude = exclude
		if not ruang.intersect_ray(q).is_empty():
			return false
	return true

## Ringkaskan laluan A*: dari posisi semasa, ambil waypoint paling jauh yang
## ada garis lurus bebas halangan, langkau titik tengah, ulang sampai sasaran.
func _ringkaskan_laluan(path: Array, sasaran: Vector2, radius: float = -1.0) -> Array:
	if bot == null or bot._pemain == null or not is_instance_valid(bot._pemain) or path.is_empty():
		return path.duplicate()
	var r: float = JEJARI_FIZIK_GRID if radius < 0.0 else radius
	var pos: Vector2 = bot._pemain.global_position
	var calon: Array = []
	for p in path:
		if p is Vector2:
			var v: Vector2 = p
			if v.distance_to(pos) <= 1.0:
				continue
			if calon.is_empty() or (calon.back() as Vector2).distance_to(v) > 0.5:
				calon.append(v)
	if calon.is_empty():
		return []
	var akhir: Vector2 = calon.back()
	if akhir.distance_to(sasaran) > 1.0 and _ada_los_lurus(akhir, sasaran, r):
		calon.append(sasaran)
	var hasil: Array = []
	var idx := 0
	var semasa := pos
	while idx < calon.size():
		var pilih := idx
		for j in range(calon.size() - 1, idx, -1):
			if _ada_los_lurus(semasa, calon[j], r):
				pilih = j
				break
		hasil.append(calon[pilih])
		semasa = calon[pilih]
		idx = pilih + 1
	return hasil

func _gerak_lurus_los(titik: Vector2, toleransi: float, had_ms: int, sasaran: Vector2 = Vector2.INF, julat_sasaran: float = 0.0) -> Dictionary:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return {"ok": false, "sekat": false, "arah": Vector2.ZERO}
	var inp = _inp()
	if inp == null:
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
		if sasaran != Vector2.INF and pos.distance_to(sasaran) <= julat_sasaran:
			_lepas_semua()
			return {"ok": true, "sekat": false, "arah": arah_akhir}
		var d: Vector2 = titik - pos
		if d.length() <= maxf(1.5, toleransi):
			_lepas_semua()
			return {"ok": true, "sekat": false, "arah": arah_akhir}
		var arah := d.normalized()
		arah_akhir = arah
		inp.tekan_wasd(inp.kunci_arah_lapan(arah))
		await bot.get_tree().physics_frame
		var pos2: Vector2 = bot._pemain.global_position
		if pos2.distance_to(pos_semak) >= TOL_SEKAT_BOT:
			pos_semak = pos2
			masa_semak = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - masa_semak >= MASA_SEKAT_BOT_MS:
			_lepas_semua()
			_nav_log("Tersekat di (%.0f, %.0f) ke (%.0f, %.0f): pos tidak berubah >%.0fpx selama %.1fs." % [
				pos2.x, pos2.y, titik.x, titik.y, TOL_SEKAT_BOT, float(MASA_SEKAT_BOT_MS) / 1000.0])
			return {"ok": false, "sekat": true, "arah": arah_akhir}
	_lepas_semua()
	var pos_akhir: Vector2 = bot._pemain.global_position
	return {"ok": pos_akhir.distance_to(titik) <= maxf(1.5, toleransi) + 0.5, "sekat": false, "arah": arah_akhir}

func _ikuti_laluan_fizik(path: Array, sasaran: Vector2, julat: float, akhir_ms: int, nama: String, berhenti_gate: bool = false) -> Dictionary:
	if path.is_empty():
		return {"ok": false, "sekat": false, "arah": Vector2.ZERO}
	var gen := _gen_bot()
	var gate = bot.get("_gate")
	var arah_akhir := Vector2.ZERO
	var dicuba_slide: Dictionary = {}
	for i in range(path.size()):
		if _dibatalkan(gen):
			_lepas_semua()
			return {"ok": false, "sekat": false, "arah": arah_akhir}
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			return {"ok": false, "sekat": false, "arah": arah_akhir}
		if not _boleh_terus(akhir_ms):
			return {"ok": false, "sekat": false, "arah": arah_akhir}
		if berhenti_gate and gate != null and is_instance_valid(gate) and bool(gate.get("player_in_range")):
			_lepas_semua()
			return {"ok": true, "sekat": false, "arah": Vector2.ZERO}
		var pos: Vector2 = bot._pemain.global_position
		if pos.distance_to(sasaran) <= julat:
			_lepas_semua()
			return {"ok": true, "sekat": false, "arah": Vector2.ZERO}
		var center: Vector2 = path[i]
		if _pintu_bina_boleh(center):
			if not await _tunggu_pintu_bina_terbuka(center, akhir_ms, nama):
				return {"ok": false, "sekat": false, "arah": arah_akhir}
		var percubaan_titik := 0
		while true:
			var res: Dictionary
			if i == 0:
				if bot._pemain.global_position.distance_to(center) <= TOL_PUSAT:
					break
				var had0: int = maxi(150, akhir_ms - Time.get_ticks_msec())
				var d0: Vector2 = center - bot._pemain.global_position
				if absf(d0.x) > TOL_PUSAT and absf(d0.y) > TOL_PUSAT:
					res = await _gerak_lurus_los(center, TOL_PUSAT, had0, sasaran, julat)
				else:
					res = await _gerak_ke_titik_4arah(center, TOL_PUSAT, had0, nama)
			else:
				var prev: Vector2 = path[i - 1]
				var had1: int = maxi(150, akhir_ms - Time.get_ticks_msec())
				var seg: Vector2 = center - prev
				if absf(seg.x) > TOL_PUSAT and absf(seg.y) > TOL_PUSAT:
					res = await _gerak_lurus_los(center, TOL_PUSAT, had1, sasaran, julat)
				else:
					res = await _gerak_segmen_grid(prev, center, had1)
			if bool(res.get("ok", false)):
				arah_akhir = res.get("arah", arah_akhir)
				break
			if not bool(res.get("sekat", false)):
				return res
			arah_akhir = res.get("arah", arah_akhir)
			# Tersekat: cuba slide ke sisi bebas halangan sekali sahaja bagi titik ini.
			if percubaan_titik >= 1 or bool(dicuba_slide.get(i, false)):
				return {"ok": false, "sekat": true, "arah": arah_akhir}
			percubaan_titik += 1
			dicuba_slide[i] = true
			var slaid: bool = await _slide_fizik(arah_akhir)
			if not slaid:
				return {"ok": false, "sekat": true, "arah": arah_akhir}
		if berhenti_gate and gate != null and is_instance_valid(gate) and bool(gate.get("player_in_range")):
			_lepas_semua()
			return {"ok": true, "sekat": false, "arah": Vector2.ZERO}
		if bot._pemain.global_position.distance_to(sasaran) <= julat:
			_lepas_semua()
			return {"ok": true, "sekat": false, "arah": Vector2.ZERO}
	_lepas_semua()
	var pos_akhir: Vector2 = bot._pemain.global_position
	return {"ok": pos_akhir.distance_to(sasaran) <= julat + 0.5, "sekat": false, "arah": arah_akhir}

func _masa_untuk_laluan(path: Array) -> float:
	var jumlah := 0.0
	var semasa: Vector2 = bot._pemain.global_position if bot._pemain != null and is_instance_valid(bot._pemain) else Vector2.ZERO
	for p in path:
		if p is Vector2:
			var w: Vector2 = p
			jumlah += semasa.distance_to(w)
			semasa = w
	return clampf(jumlah / KELAJUAN_LALUAN_MIN + 8.0, 14.0, 240.0)

func _jalan_fizik_ke_titik(sasaran: Vector2, julat: float, akhir_ms: int, nama: String, berhenti_gate: bool = false) -> Dictionary:
	var cuba := 0
	var gen := _gen_bot()
	while cuba <= 1:
		if _dibatalkan(gen):
			_lepas_semua()
			return {"ok": false}
		if bot._pemain == null or not is_instance_valid(bot._pemain) or not _boleh_terus(akhir_ms):
			_lepas_semua()
			return {"ok": false}
		if bot._pemain.global_position.distance_to(sasaran) <= julat:
			_lepas_semua()
			return {"ok": true}
		var cari := _cari_astar_fizik(sasaran)
		if not bool(cari.get("ok", false)):
			_sebab_gagal = "tiada_laluan"
			_lepas_semua()
			_nav_log("A* fizikal tiada laluan ke %s dari (%.0f, %.0f) sebab=tiada_laluan detail=%s had_petak=%d; tidak terbang lurus." % [
				nama, bot._pemain.global_position.x, bot._pemain.global_position.y,
				str(cari.get("sebab", "tiada_laluan")), _had_grid_fizik()])
			return {"ok": false, "sebab": "tiada_laluan"}
		var path_asal: Array = cari.get("path", [])
		var path: Array = _ringkaskan_laluan(path_asal, sasaran)
		if path.is_empty():
			path = path_asal
		if _debug_grid and bot.has_method("_log"):
			bot._log("Grid %dpx %s: %d tile -> %d titik ringkas" % [int(cari.get("size", 0)), nama, path_asal.size(), path.size()])
		_debug_set(path, path, "GRID")
		# Satu cubaan A* mesti ada masa cukup untuk ikut laluan penuh, bukan
		# berhenti awal bila pemanggil beri had pendek (contoh 2 saat).
		akhir_ms = maxi(akhir_ms, Time.get_ticks_msec() + int(_masa_untuk_laluan(path) * 1000.0))
		var res: Dictionary = await _ikuti_laluan_fizik(path, sasaran, julat, akhir_ms, nama, berhenti_gate)
		if bool(res.get("ok", false)):
			return {"ok": true}
		if not bool(res.get("sekat", false)):
			return {"ok": false}
		if cuba >= 1:
			break
		cuba += 1
		_nav_log("Sekat di laluan fizik %s; slide sisi bebas dan repath sekali (%d/1)." % [nama, cuba])
		await _slide_fizik(res.get("arah", Vector2.ZERO))
	_lepas_semua()
	return {"ok": false}

func jalan_grid_fizik(sasaran: Vector2, julat: float = 4.0, maks_saat: float = 20.0, label: String = "", berhenti_gate: bool = false, tanpa_had: bool = false) -> bool:
	if bot._pemain == null:
		return false
	var inp = _inp()
	if inp == null:
		return false
	var nama: String = label if label != "" else "(%.0f, %.0f)" % [sasaran.x, sasaran.y]
	var akhir_ms: int = Time.get_ticks_msec() + (MASA_TANPA_HAD_MS if tanpa_had else int(maks_saat * 1000.0))
	var pos0: Vector2 = bot._pemain.global_position
	if pos0.distance_to(sasaran) <= julat:
		_lepas_semua()
		_debug_selesai()
		return true
	_nav_log("pergi_ke dari (%.0f, %.0f) ke %s mod=fizik fasa=cari_laluan A* grid" % [pos0.x, pos0.y, nama])
	var res: Dictionary = await _jalan_fizik_ke_titik(sasaran, julat, akhir_ms, nama, berhenti_gate)
	inp.lepas_semua_wasd()
	_debug_selesai()
	if bool(res.get("ok", false)):
		return true
	if bot._pemain != null and is_instance_valid(bot._pemain) and bot._pemain.global_position.distance_to(sasaran) <= julat + 1.0:
		return true
	return false

# ---- GRID ASTEROID (GridNavigasi cari_laluan + cache) ----
func _versi_grid() -> int:
	var g := _cari_grid()
	if g != null and g.has_method("versi_dinamik"):
		return int(g.call("versi_dinamik"))
	return -1

func _cache_invalidate_if_needed() -> void:
	var v := _versi_grid()
	if v != _versi_grid_cache:
		_versi_grid_cache = v
		_path_cache.clear()

func _path_cache_key(mula: Vector2, sasaran: Vector2) -> String:
	var sm := Vector2i(int(floor(mula.x / 16.0)), int(floor(mula.y / 16.0)))
	var ss := Vector2i(int(floor(sasaran.x / 16.0)), int(floor(sasaran.y / 16.0)))
	return "%d,%d->%d,%d@%d" % [sm.x, sm.y, ss.x, ss.y, _versi_grid_cache]

func _laluan_hujung_dekat_sempadan(path: PackedVector2Array) -> bool:
	if path.is_empty():
		return false
	var hujung: Vector2 = path[path.size() - 1]
	if not dalam_asteroid_fizik(hujung):
		return true
	var pusat := _pusat_asteroid()
	var jejari := _jejari_asteroid()
	if jejari <= 0.0:
		return true
	return pusat.distance_to(hujung) >= jejari * 0.55

func _cari_laluan_keluar_grid(g: Node, pos: Vector2, sasaran: Vector2) -> PackedVector2Array:
	if g == null or not g.has_method("cari_laluan"):
		return PackedVector2Array()
	var pusat := _pusat_asteroid()
	var arah := sasaran - pusat
	if arah.length() < 1.0:
		arah = Vector2.RIGHT
	arah = arah.normalized()
	var jejari := _jejari_asteroid()
	for frac in [0.98, 0.9, 0.8, 0.65, 0.5, 0.35]:
		for off in [0.0, 0.3, -0.3, 0.6, -0.6, 0.9, -0.9, 1.3, -1.3, PI]:
			var calon: Vector2 = pusat + arah.rotated(float(off)) * jejari * float(frac)
			if not dalam_asteroid_fizik(calon):
				continue
			var p = g.call("cari_laluan", pos, calon)
			if p is PackedVector2Array and (p as PackedVector2Array).size() > 0:
				return p
			if p is Array and (p as Array).size() > 0:
				return PackedVector2Array(p)
	return PackedVector2Array()

func jalan_grid_asteroid(sasaran: Vector2, julat: float = 4.0, maks_saat: float = 20.0, label: String = "", berhenti_gate: bool = false, tanpa_had: bool = false) -> bool:
	if bot._pemain == null:
		return false
	var inp = _inp()
	if inp == null:
		return false
	var nama: String = label if label != "" else "(%.0f, %.0f)" % [sasaran.x, sasaran.y]
	var g := _cari_grid()
	if g != null and g.has_method("cari_laluan"):
		var ada_polis := false
		for gg in _semua_grid_asteroid():
			if gg.has_method("_dalam_asteroid"):
				ada_polis = true
				break
		var sasaran_luar: bool = ada_polis and not dalam_asteroid_fizik(sasaran)
		var akhir: int = Time.get_ticks_msec() + (MASA_TANPA_HAD_MS if tanpa_had else int(maks_saat * 1000.0))
		var cuba_reroute := 0
		while Time.get_ticks_msec() < akhir:
			if bot._pemain == null or not is_instance_valid(bot._pemain):
				return false
			var gate = bot.get("_gate")
			if berhenti_gate and gate != null and is_instance_valid(gate) and bool(gate.get("player_in_range")):
				inp.lepas_semua_wasd()
				return true
			var pos: Vector2 = bot._pemain.global_position
			if pos.distance_to(sasaran) <= julat:
				inp.lepas_semua_wasd()
				return true
			_cache_invalidate_if_needed()
			var key := _path_cache_key(pos, sasaran)
			var path: PackedVector2Array
			if _path_cache.has(key):
				path = _path_cache[key]
			else:
				path = g.call("cari_laluan", pos, sasaran)
				if sasaran_luar and not _laluan_hujung_dekat_sempadan(path):
					var p_keluar := _cari_laluan_keluar_grid(g, pos, sasaran)
					if p_keluar.size() > 0 and _laluan_hujung_dekat_sempadan(p_keluar):
						path = p_keluar
					else:
						path = PackedVector2Array()
				_path_cache[key] = path
			if path.size() == 0:
				var baki: float = maxf(1.0, float(akhir - Time.get_ticks_msec()) / 1000.0)
				_nav_log("Grid asteroid tiada laluan ke %s dari (%.0f, %.0f); cuba A* fizik (tanpa_had=%s)." % [nama, pos.x, pos.y, str(tanpa_had)])
				return await jalan_grid_fizik(sasaran, julat, baki, nama, berhenti_gate, tanpa_had)
			if _debug_grid and cuba_reroute == 0 and bot.has_method("_log"):
				bot._log("Grid asteroid %s: %d titik" % [nama, path.size()])
			var path_ringkas: Array = _ringkaskan_laluan(Array(path), sasaran)
			if not path_ringkas.is_empty():
				path = PackedVector2Array(path_ringkas)
			var wp_asteroid: Array = []
			for pt in path:
				wp_asteroid.append(pt)
			_debug_set(wp_asteroid, wp_asteroid, "GRID")
			var maju := false
			var gen := _gen_bot()
			_debug_dalam_laluan = true
			for pt in path:
				if _dibatalkan(gen):
					_debug_dalam_laluan = false
					inp.lepas_semua_wasd()
					_debug_selesai()
					return false
				if bot._pemain == null or not is_instance_valid(bot._pemain):
					_debug_dalam_laluan = false
					_debug_selesai()
					return false
				if Time.get_ticks_msec() >= akhir:
					break
				if berhenti_gate and gate != null and is_instance_valid(gate) and bool(gate.get("player_in_range")):
					break
				if bot._pemain.global_position.distance_to(sasaran) <= julat:
					break
				var sebelum: Vector2 = bot._pemain.global_position
				await jalan_ke_simple(pt, 4.0, 2.2, berhenti_gate)
				inp.lepas_semua_wasd()
				await bot.get_tree().physics_frame
				if berhenti_gate and gate != null and is_instance_valid(gate) and bool(gate.get("player_in_range")):
					break
				if bot._pemain != null and is_instance_valid(bot._pemain) and bot._pemain.global_position.distance_to(sebelum) >= 1.0:
					maju = true
			_debug_dalam_laluan = false
			inp.lepas_semua_wasd()
			if bot._pemain != null and is_instance_valid(bot._pemain) and bot._pemain.global_position.distance_to(sasaran) <= julat + 6.0:
				_debug_selesai()
				return true
			if sasaran_luar and bot._pemain != null and is_instance_valid(bot._pemain):
				var baki_fizik: float = maxf(1.0, float(akhir - Time.get_ticks_msec()) / 1000.0)
				return await jalan_grid_fizik(sasaran, julat, baki_fizik, nama, berhenti_gate, tanpa_had)
			cuba_reroute += 1
			if cuba_reroute >= 6:
				break
			await bot.get_tree().physics_frame
		_debug_dalam_laluan = false
		inp.lepas_semua_wasd()
		_debug_selesai()
		return bot._pemain != null and bot._pemain.global_position.distance_to(sasaran) <= julat + 6.0
	if _debug_grid and bot.has_method("_log"):
		bot._log("Grid asteroid tiada; guna A* fizik ke %s." % nama)
	return await jalan_grid_fizik(sasaran, julat, maks_saat, nama)

func boleh_capai_asteroid(sasaran: Vector2) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return true
	var pos: Vector2 = bot._pemain.global_position
	var g := _cari_grid()
	if g != null and g.has_method("cari_laluan"):
		var path: PackedVector2Array = g.call("cari_laluan", pos, sasaran)
		if path.size() > 0:
			return true
	if dalam_asteroid_fizik(pos) and not dalam_asteroid_fizik(sasaran):
		return boleh_capai_fizik(sasaran)
	return g == null and not dalam_asteroid_fizik(pos)

func di_asteroid() -> bool:
	if bot == null or bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	var pos: Vector2 = bot._pemain.global_position
	if dalam_asteroid_fizik(pos):
		return true
	var g := _cari_grid()
	if g != null and g.has_method("boleh_dilalui"):
		return bool(g.call("boleh_dilalui", pos))
	return false
