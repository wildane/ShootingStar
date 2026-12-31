extends RefCounted

## Adaptor nipis modul nav. Semua logik grid, raycast, halangan, pergerakan dan
## anti-loop ada dalam satu enjin kongsi bot/nav/BotNav.gd.

var bot: Node
var _eng

var _debug_grid: bool = false:
	set(v):
		_debug_grid = v
		if _eng != null:
			_eng._debug_grid = v
var _debug_waypoint: Array = []
var _debug_sel: Array = []
var _debug_pintu: Dictionary = {}
var _debug_pintu_arah := ""
var _debug_fasa := ""

func _init(b: Node, sumber_modul: String = "lombong", enjin = null) -> void:
	bot = b
	if enjin != null:
		_eng = enjin
	else:
		_eng = load("res://bot/nav/BotNav.gd").new(b)
	_eng.sumber = sumber_modul
	_eng._debug_grid = _debug_grid
	if _eng.has_method("daftar_debug"):
		_eng.daftar_debug(self)

func _e():
	_eng.sumber = _sumber_modul()
	return _eng

func _sumber_modul() -> String:
	return "lombong"

func _set_debug(v: bool) -> void:
	_debug_grid = v
	if _eng != null:
		_eng._debug_grid = v

func debug_snapshot() -> Dictionary:
	# Ujian debug boleh tetapkan _debug_waypoint/_debug_fasa terus pada adaptor.
	if not _debug_waypoint.is_empty() or not _debug_sel.is_empty() or not _debug_pintu.is_empty() or _debug_fasa != "":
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
		return {"fasa": _debug_fasa, "waypoint": wp, "sel": sel_pts, "pintu": pintu, "pintu_arah": _debug_pintu_arah}
	var d: Dictionary = _e().debug_snapshot()
	return d

func debug_bersih() -> void:
	_debug_waypoint.clear()
	_debug_sel.clear()
	_debug_pintu = {}
	_debug_pintu_arah = ""
	_debug_fasa = ""
	_e().debug_bersih()

func reset_selepas_teleport() -> void:
	debug_bersih()
	_e().reset_selepas_teleport()

func kosongkan_blacklist() -> void:
	_e().kosongkan_blacklist()

func keluarkan_blok_sasaran(sasaran: Vector2) -> void:
	_e().keluarkan_blok_sasaran(sasaran)

func grid_ready() -> void:
	_e().grid_ready()

func ruang_fizik() -> PhysicsDirectSpaceState2D:
	return _e().ruang_fizik()

func raycast_halangan(pos: Vector2, arah: Vector2, jarak: float) -> bool:
	return _e().raycast_halangan(pos, arah, jarak)

func ada_halangan_di(pos: Vector2, mask: int = bot.MASK_GRID, radius: float = -1.0) -> bool:
	return _e().ada_halangan_di(pos, mask, radius)

func halangan_di(pos: Vector2) -> bool:
	return _e().halangan_di(pos)

func gerak_arah(arah: Vector2, saat: float) -> float:
	return await _e().gerak_arah_fizik(arah, saat)

func jalan_ke(sasaran: Vector2, julat: float = bot.JARAK_SAMPAI, maks_saat: float = 12.0, label: String = "") -> bool:
	return await _e().jalan_ke_fizik(sasaran, julat, maks_saat, label)

func jalan_grid(sasaran: Vector2, julat: float = 4.0, maks_saat: float = 20.0, label: String = "", berhenti_gate: bool = false) -> bool:
	return await _e().jalan_grid_fizik(sasaran, julat, maks_saat, label, berhenti_gate)

func jalan_ke_simple(sasaran: Vector2, julat: float = 2.0, maks_saat: float = 2.0, berhenti_gate: bool = false) -> bool:
	return await _e().jalan_ke_simple(sasaran, julat, maks_saat, berhenti_gate)

func pergi_ke(sasaran: Vector2, opsyen: Dictionary = {}) -> bool:
	var o: Dictionary = opsyen.duplicate()
	if not o.has("mod"):
		o["mod"] = "fizik"
	return await _e().pergi_ke(sasaran, o)

func boleh_capai(sasaran: Vector2) -> bool:
	return _e().boleh_capai_fizik(sasaran)

func cell_size_for_distance(d: float) -> int:
	return _e().cell_size_for_distance(d)

func build_grid(size: int) -> void:
	_e().build_grid(size)

func world_to_grid(w: Vector2, size: int) -> Vector2i:
	return _e().world_to_grid(w, size)

func grid_to_world(t: Vector2i, size: int) -> Vector2:
	return _e().grid_to_world(t, size)

func refresh_meteor_tiles() -> void:
	_e().refresh_meteor_tiles()

func tile_blocked_dynamic(t: Vector2i, size: int) -> bool:
	return _e().tile_blocked_dynamic(t, size)

func dalam_kotak_base(c: Vector2) -> bool:
	return _e().dalam_kotak_base(c)

func dalam_base_utama(c: Vector2) -> bool:
	return _e().dalam_base_utama(c)

func dalam_asteroid_fizik(c: Vector2) -> bool:
	return _e().dalam_asteroid_fizik(c)

func ada_asteroid() -> bool:
	return _e().ada_asteroid()

func dalam_lubang_gate_maya(c: Vector2) -> bool:
	return _e().dalam_lubang_gate_maya(c)

func dekat_kotak_base(c: Vector2) -> bool:
	return _e().dekat_kotak_base(c)

func di_base() -> bool:
	return _e().di_base()

func walkable(t: Vector2i, size: int, use_dynamic: bool) -> bool:
	return _e()._walkable_fizik(t, size, use_dynamic)

func heur(a: Vector2i, b: Vector2i, size: int) -> int:
	return _e().heur(a, b, size)

func astar_path(start_w: Vector2, goal_w: Vector2, size: int, use_dynamic: bool, rekam_debug: bool = true) -> Array:
	return _e().astar_path(start_w, goal_w, size, use_dynamic, rekam_debug)

func fasa_semasa() -> String:
	return _e().fasa_semasa()

func pintu_semasa() -> Dictionary:
	return _e().pintu_semasa()

func pusat_asteroid() -> Vector2:
	return _e()._pusat_asteroid()

func cari_pintu_pilihan(sasaran: Vector2 = Vector2.INF, ke_dalam: bool = true, pilihan: Vector2 = Vector2.INF) -> Dictionary:
	return _e().cari_pintu(sasaran, ke_dalam, pilihan)

func lintas_pintu_pilihan(sasaran: Vector2 = Vector2.INF, ke_dalam: bool = true, maks_saat: float = 16.0, pilihan: Vector2 = Vector2.INF) -> bool:
	return await _e().lintas_pintu(sasaran, ke_dalam, maks_saat, pilihan)
