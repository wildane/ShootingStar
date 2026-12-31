extends RefCounted

## Pemilih nav: guna GridNavigasi asteroid bila ada, jika tidak guna nav asal.
## Modul ini supaya bot_main boleh pilih nav tanpa ubah modul lombong.

var _asal
var _asteroid
var bot: Node
var _debug_grid := false

func _init(b: Node, asal, asteroid) -> void:
	bot = b
	_asal = asal
	_asteroid = asteroid

func _set_debug(v: bool) -> void:
	_debug_grid = v
	if _asal != null:
		_asal._debug_grid = v
	if _asteroid != null:
		_asteroid._debug_grid = v

func _nav():
	# Guna GridNavigasi asteroid hanya bila bot benar-benar berada di dalam
	# asteroid. Di base/angkasa guna nav asal supaya pathfinding base tidak
	# terganggu oleh grid asteroid yang jauh.
	if _asteroid != null and _asteroid.ada_grid() and _asteroid.has_method("di_asteroid") and bool(_asteroid.call("di_asteroid")):
		return _asteroid
	return _asal

func grid_ready() -> void:
	if _asal != null and _asal.has_method("grid_ready"):
		_asal.grid_ready()
	if _asteroid != null and _asteroid.has_method("grid_ready"):
		_asteroid.grid_ready()

func _sasaran_dalam_asteroid(sasaran: Vector2) -> bool:
	if _asteroid == null or not _asteroid.has_method("grid"):
		return false
	var g = _asteroid.call("grid")
	if g == null or not g.has_method("_dalam_asteroid"):
		return false
	return bool(g.call("_dalam_asteroid", sasaran))

func jalan_grid(sasaran: Vector2, julat: float = 4.0, maks_saat: float = 20.0, label: String = "", berhenti_gate: bool = false) -> bool:
	var n = _nav()
	# Nav asteroid hanya untuk sasaran di dalam asteroid. Sasaran luar (cth gate
	# base atau stesen) mesti guna nav fizikal asal supaya laluan merentas base
	# tidak tersekat pada sel asteroid tanpa floor.
	if n == _asteroid and _asal != null and not _sasaran_dalam_asteroid(sasaran):
		return await _asal.jalan_grid(sasaran, julat, maks_saat, label, berhenti_gate)
	return await n.jalan_grid(sasaran, julat, maks_saat, label, berhenti_gate)

func jalan_ke(sasaran: Vector2, julat: float = 3.0, maks_saat: float = 12.0, label: String = "") -> bool:
	return await _nav().jalan_ke(sasaran, julat, maks_saat, label)

func pergi_ke(sasaran: Vector2, opsyen: Dictionary = {}) -> bool:
	var n = _nav()
	var o: Dictionary = opsyen.duplicate()
	if _asal != null and not o.has("mod"):
		if n == _asteroid and not _sasaran_dalam_asteroid(sasaran):
			o["mod"] = "fizik"
		elif n == _asteroid:
			o["mod"] = "asteroid"
	return await n.pergi_ke(sasaran, o)

func jalan_ke_simple(sasaran: Vector2, julat: float = 2.0, maks_saat: float = 2.0, berhenti_gate: bool = false) -> bool:
	return await _nav().jalan_ke_simple(sasaran, julat, maks_saat, berhenti_gate)

func gerak_arah(arah: Vector2, saat: float) -> float:
	return await _nav().gerak_arah(arah, saat)

func boleh_capai(sasaran: Vector2) -> bool:
	return _nav().boleh_capai(sasaran)

func halangan_di(pos: Vector2) -> bool:
	return _nav().halangan_di(pos)

func di_base() -> bool:
	return _nav().di_base()

func dalam_kotak_base(c: Vector2) -> bool:
	return _nav().dalam_kotak_base(c)

func dalam_base_utama(c: Vector2) -> bool:
	return _nav().dalam_base_utama(c)

func dalam_base_fizikal(c: Vector2) -> bool:
	return _nav().dalam_base_fizikal(c)

func dalam_lubang_gate_maya(c: Vector2) -> bool:
	return _nav().dalam_lubang_gate_maya(c)

func debug_snapshot() -> Dictionary:
	var n = _nav()
	if n != null and n.has_method("debug_snapshot"):
		var d = n.call("debug_snapshot")
		if d is Dictionary:
			return d
	return {}

func debug_bersih() -> void:
	if _asal != null and _asal.has_method("debug_bersih"):
		_asal.call("debug_bersih")
	if _asteroid != null and _asteroid.has_method("debug_bersih"):
		_asteroid.call("debug_bersih")

func reset_selepas_teleport() -> void:
	if _asal != null and _asal.has_method("reset_selepas_teleport"):
		_asal.call("reset_selepas_teleport")
	if _asteroid != null and _asteroid.has_method("reset_selepas_teleport"):
		_asteroid.call("reset_selepas_teleport")

func kosongkan_blacklist() -> void:
	if _asal != null and _asal.has_method("kosongkan_blacklist"):
		_asal.call("kosongkan_blacklist")
	if _asteroid != null and _asteroid.has_method("kosongkan_blacklist"):
		_asteroid.call("kosongkan_blacklist")

func keluarkan_blok_sasaran(sasaran: Vector2) -> void:
	if _asal != null and _asal.has_method("keluarkan_blok_sasaran"):
		_asal.call("keluarkan_blok_sasaran", sasaran)
	if _asteroid != null and _asteroid.has_method("keluarkan_blok_sasaran"):
		_asteroid.call("keluarkan_blok_sasaran", sasaran)
