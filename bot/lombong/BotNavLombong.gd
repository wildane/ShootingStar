extends RefCounted

var bot: Node

var _ruang: PhysicsDirectSpaceState2D = null
var _bentuk_grid := CircleShape2D.new()
var _grid_static: Dictionary = {}
var _grid_meteors: Array = []
var _laluan_raycast: Dictionary = {}
var _debug_grid := false
var _versi_grid_berkongsi: int = -1
var _debug_waypoint: Array = []
var _debug_sel: Array = []
var _debug_pintu: Dictionary = {}
var _debug_fasa := ""
var _debug_dalam_laluan := false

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
	_debug_fasa = ""
	_debug_dalam_laluan = false
	_grid_static.clear()
	_grid_meteors.clear()
	_versi_grid_berkongsi = -1

func _init(b: Node) -> void:
	bot = b
	_bentuk_grid.radius = bot.JEJARI_LALUAN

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

func gerak_arah(arah: Vector2, saat: float) -> float:
	if arah.length() < 0.01:
		return 0.0
	var mula: Vector2 = bot._pemain.global_position
	var akhir_t: int = Time.get_ticks_msec() + int(saat * 1000.0)
	var kunci: Array = bot.bot_input_lombong.kunci_arah_lapan(arah.normalized())
	var gen := _gen_bot()
	while Time.get_ticks_msec() < akhir_t:
		if _dibatalkan(gen):
			bot.bot_input_lombong.lepas_semua_wasd()
			return 0.0
		if bot.bot_pulih != null and bot.bot_pulih._perlu_respawn():
			bot.bot_input_lombong.lepas_semua_wasd()
			return 0.0
		bot.bot_input_lombong.tekan_wasd(kunci)
		await bot.get_tree().physics_frame
	bot.bot_input_lombong.lepas_semua_wasd()
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return 0.0
	return bot._pemain.global_position.distance_to(mula)

func _lapor_debug() -> void:
	if bot != null and is_instance_valid(bot) and bot.has_method("lapor_debug_path"):
		bot.call("lapor_debug_path", "lombong")

func _debug_set(waypoint: Array, sel: Array, fasa: String) -> void:
	_debug_waypoint = waypoint.duplicate()
	_debug_sel = sel.duplicate()
	_debug_pintu = {}
	_debug_fasa = fasa
	_lapor_debug()

func _debug_selesai() -> void:
	if _debug_waypoint.is_empty() and _debug_sel.is_empty() and _debug_pintu.is_empty():
		return
	_debug_waypoint.clear()
	_debug_sel.clear()
	_debug_pintu = {}
	_debug_fasa = ""
	_lapor_debug()

func debug_snapshot() -> Dictionary:
	var wp: Array = []
	for p in _debug_waypoint:
		if p is Vector2:
			wp.append([float((p as Vector2).x), float((p as Vector2).y)])
	var sel_pts: Array = []
	for c in _debug_sel:
		if c is Vector2:
			sel_pts.append([float((c as Vector2).x), float((c as Vector2).y)])
	return {"fasa": _debug_fasa, "waypoint": wp, "sel": sel_pts, "pintu": {}}

func debug_bersih() -> void:
	_debug_waypoint.clear()
	_debug_sel.clear()
	_debug_pintu = {}
	_debug_fasa = ""
	_lapor_debug()

func jalan_ke(sasaran: Vector2, julat: float = bot.JARAK_SAMPAI, maks_saat: float = 12.0, label: String = "") -> bool:
	if bot._pemain == null:
		return false
	var mula: Vector2 = bot._pemain.global_position
	_debug_set([mula, sasaran], [], "TERUS")
	var ok: bool = await _jalan_ke_dalam(sasaran, julat, maks_saat, label)
	_debug_selesai()
	return ok

func _jalan_ke_dalam(sasaran: Vector2, julat: float = bot.JARAK_SAMPAI, maks_saat: float = 12.0, label: String = "") -> bool:
	if bot._pemain == null:
		return false
	var nama: String = label if label != "" else "(%.0f, %.0f)" % [sasaran.x, sasaran.y]
	var akhir: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	var sisi: int = 1
	var jejak: Vector2 = bot._pemain.global_position
	var masa_jejak: int = Time.get_ticks_msec()
	var gen := _gen_bot()
	while Time.get_ticks_msec() < akhir:
		if _dibatalkan(gen):
			bot.bot_input_lombong.lepas_semua_wasd()
			return false
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			return false
		if bot.bot_pulih != null and bot.bot_pulih._perlu_respawn():
			bot.bot_input_lombong.lepas_semua_wasd()
			return false
		if bot.tenaga() <= 0.0:
			bot.bot_input_lombong.lepas_semua_wasd()
			bot._log("Tenaga kosong semasa jalan; berhenti.")
			return false
		var pos: Vector2 = bot._pemain.global_position
		if pos.distance_to(sasaran) <= julat:
			bot.bot_input_lombong.lepas_semua_wasd()
			return true
		var arah_sasar: Vector2 = (sasaran - pos).normalized()
		var gerak: float = float(await gerak_arah(arah_sasar, 0.12))
		pos = bot._pemain.global_position
		if pos.distance_to(sasaran) <= julat:
			bot.bot_input_lombong.lepas_semua_wasd()
			return true
		if gerak >= 2.0:
			if Time.get_ticks_msec() - masa_jejak >= 1200:
				jejak = pos
				masa_jejak = Time.get_ticks_msec()
			continue
		bot.bot_input_lombong.lepas_semua_wasd()
		var berjaya: bool = false
		var sudut_asas: float = arah_sasar.angle()
		for s_dir in [sisi, -sisi]:
			for step in [0.5, 1.0, 1.57, 2.2, 2.8]:
				var arah_cuba: Vector2 = Vector2.RIGHT.rotated(sudut_asas + step * float(s_dir))
				var depan: Vector2 = pos + arah_cuba * 14.0
				if halangan_di(depan):
					continue
				var g2: float = float(await gerak_arah(arah_cuba, 0.18))
				pos = bot._pemain.global_position
				if pos.distance_to(sasaran) <= julat:
					bot.bot_input_lombong.lepas_semua_wasd()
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
				var g3: float = float(await gerak_arah(a8, 0.2))
				pos = bot._pemain.global_position
				if pos.distance_to(sasaran) <= julat:
					bot.bot_input_lombong.lepas_semua_wasd()
					return true
				if g3 >= 2.0:
					berjaya = true
					break
		if Time.get_ticks_msec() - masa_jejak >= 1500:
			if bot._pemain.global_position.distance_to(jejak) < 4.0:
				sisi = -sisi
				bot._log("Sangkut di (%.0f, %.0f) ke %s; tukar sisi." % [pos.x, pos.y, nama])
				var arah_lepas: Vector2 = Vector2.RIGHT.rotated(sudut_asas + 1.57 * float(sisi))
				await gerak_arah(arah_lepas, 0.35)
			jejak = bot._pemain.global_position
			masa_jejak = Time.get_ticks_msec()
	bot.bot_input_lombong.lepas_semua_wasd()
	return bot._pemain != null and bot._pemain.global_position.distance_to(sasaran) <= julat + 6.0

# ---- GRID ----
func cell_size_for_distance(d: float) -> int:
	if d > 512.0:
		return 16
	elif d > 256.0:
		return 8
	else:
		return 4

func build_grid(size: int) -> void:
	if not _grid_static.has(size):
		_grid_static[size] = {}

func grid_ready() -> void:
	if _debug_grid:
		bot._log("Grid berlapis siap (16/8/4 px, on-demand).")

func world_to_grid(w: Vector2, size: int) -> Vector2i:
	var gx := int(floor(w.x / float(size))) * size
	var gy := int(floor(w.y / float(size))) * size
	return Vector2i(gx, gy)

func grid_to_world(t: Vector2i, size: int) -> Vector2:
	return Vector2(t.x + size * 0.5, t.y + size * 0.5)

func refresh_meteor_tiles() -> void:
	_grid_meteors.clear()
	var km = bot.kamus_meteorit()
	for id_k in km.keys():
		var m = km[id_k]
		if m is Node2D and is_instance_valid(m):
			_grid_meteors.append((m as Node2D).global_position)

func tile_blocked_dynamic(t: Vector2i, size: int) -> bool:
	var c := grid_to_world(t, size)
	for mp in _grid_meteors:
		if c.distance_to(mp) < 28.0:
			return true
	return false

## Pintu binaan pemain (BuildGrid JENIS_PINTU) membuka automatik bila pemain
## hampir; untuk pathfinding sel pintu mesti dianggap boleh dilalui supaya
## bot dalam base boleh merancang laluan keluar ke gate utama.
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

func dalam_kotak_base(c: Vector2) -> bool:
	return c.x >= bot.KOTAK_BASE_MIN.x and c.x <= bot.KOTAK_BASE_MAKS.x and c.y >= bot.KOTAK_BASE_MIN.y and c.y <= bot.KOTAK_BASE_MAKS.y

func dalam_lubang_gate_maya(c: Vector2) -> bool:
	return c.x >= 128.0 and c.x <= 156.0 and c.y <= 200.0

func dekat_kotak_base(c: Vector2) -> bool:
	var ruang := 32.0
	return c.x >= bot.KOTAK_BASE_MIN.x - ruang and c.x <= bot.KOTAK_BASE_MAKS.x + ruang and c.y >= bot.KOTAK_BASE_MIN.y - ruang and c.y <= bot.KOTAK_BASE_MAKS.y + ruang

func di_base() -> bool:
	return bot._di_base()

func walkable(t: Vector2i, size: int, use_dynamic: bool) -> bool:
	# Grid navigasi kongsi pulau (jika ada): halangan hiasan/sarang/pintu dan
	# binaan pemain diambil dari grid yang sama dengan semut. Di luar pulau
	# semakan ini tidak mengubah apa-apa.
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
		var blocked := ada_halangan_di(c, bot.MASK_HALANGAN, 2.0)
		if c.x >= 128 and c.x <= 156 and c.y >= 148 and c.y <= 200:
			blocked = false
		if blocked and di_base() and _pintu_bina_boleh(c):
			blocked = false
		# GridNavigasi asteroid hanya untuk lantai asteroid. Di base/asteroid
		# (BaseState) sel tanpa tile floor masih boleh dilalui secara fizikal,
		# jadi jangan sekat laluan ke gate dengan semakan grid asteroid.
		if not blocked and gn != null and gn.has_method("tersekat_titik") and not di_base():
			if bool(gn.call("tersekat_titik", c)):
				blocked = true
		d[t] = blocked
	if d[t]:
		return false
	if use_dynamic:
		# Meteorit terapung hanya halangan di angkasa; di base ia tidak
		# sepatutnya menyekat laluan pejalan kaki ke gate.
		if not di_base() and tile_blocked_dynamic(t, size):
			return false
		var c2 := grid_to_world(t, size)
		if not di_base() and dalam_kotak_base(c2) and not dalam_lubang_gate_maya(c2):
			return false
	return true


func _grid_berkongsi() -> Node:
	if bot == null or not is_instance_valid(bot) or not bot.is_inside_tree():
		return null
	return bot.get_tree().get_first_node_in_group("GridNavigasi")

func nearest_walkable(t: Vector2i, size: int, use_dynamic: bool) -> Variant:
	if walkable(t, size, use_dynamic):
		return t
	for r in range(1, 10):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				var nb := Vector2i(t.x + dx * size, t.y + dy * size)
				if walkable(nb, size, use_dynamic):
					return nb
	return null

func heur(a: Vector2i, b: Vector2i, size: int) -> int:
	return (absi(a.x - b.x) + absi(a.y - b.y)) / size

func astar_path(start_w: Vector2, goal_w: Vector2, size: int, use_dynamic: bool, rekam_debug: bool = true) -> Array:
	refresh_meteor_tiles()
	var start = nearest_walkable(world_to_grid(start_w, size), size, use_dynamic)
	var goal = nearest_walkable(world_to_grid(goal_w, size), size, use_dynamic)
	if start == null or goal == null:
		return []
	var open: Array = [start]
	var came: Dictionary = {}
	var gscore: Dictionary = {start: 0}
	var fscore: Dictionary = {start: heur(start, goal, size)}
	var closed: Dictionary = {}
	while open.size() > 0:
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
		if closed.size() > bot.HAD_GRID:
			return []
		for d in [Vector2i(size, 0), Vector2i(-size, 0), Vector2i(0, size), Vector2i(0, -size)]:
			var nb: Vector2i = cur + (d as Vector2i)
			if closed.has(nb):
				continue
			if not walkable(nb, size, use_dynamic):
				continue
			var tentative: int = int(gscore[cur]) + 1
			if tentative < int(gscore.get(nb, 1000000)):
				came[nb] = cur
				gscore[nb] = tentative
				fscore[nb] = tentative + heur(nb, goal, size)
				if not open.has(nb):
					open.append(nb)
	return []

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
	var akhir: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	var gen := _gen_bot()
	while Time.get_ticks_msec() < akhir:
		if _dibatalkan(gen):
			bot.bot_input_lombong.lepas_semua_wasd()
			return false
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			return false
		if berhenti_gate and bot._gate != null and is_instance_valid(bot._gate) and bool(bot._gate.get("player_in_range")):
			bot.bot_input_lombong.lepas_semua_wasd()
			return true
		if bot._pemain.global_position.distance_to(sasaran) <= julat:
			bot.bot_input_lombong.lepas_semua_wasd()
			return true
		var arah: Vector2 = sasaran - bot._pemain.global_position
		bot.bot_input_lombong.tekan_wasd(bot.bot_input_lombong.kunci_untuk_arah(arah))
		await bot.get_tree().physics_frame
	bot.bot_input_lombong.lepas_semua_wasd()
	return bot._pemain != null and bot._pemain.global_position.distance_to(sasaran) <= julat + 2.0

func jalan_grid(sasaran: Vector2, julat: float = 4.0, maks_saat: float = 20.0, label: String = "", berhenti_gate: bool = false) -> bool:
	if bot._pemain == null:
		return false
	var nama: String = label if label != "" else "(%.0f, %.0f)" % [sasaran.x, sasaran.y]
	var dist: float = bot._pemain.global_position.distance_to(sasaran)
	var size := cell_size_for_distance(dist)
	var path: Array = []
	var size_guna := size
	for sz in [size, 16, 8, 4]:
		if sz < size:
			continue
		path = astar_path(bot._pemain.global_position, sasaran, sz, true, false)
		if not path.is_empty():
			size_guna = sz
			break
	if path.is_empty():
		for sz in [8, 4]:
			if sz == size_guna:
				continue
			path = astar_path(bot._pemain.global_position, sasaran, sz, true, false)
			if not path.is_empty():
				size_guna = sz
				break
	if path.is_empty():
		if _debug_grid:
			bot._log("Grid tiada laluan ke %s; cuba terus." % nama)
		return await jalan_ke(sasaran, julat, maks_saat, nama)
	if _debug_grid:
		bot._log("Grid %dpx %s: %d tile" % [size_guna, nama, path.size()])
	var langkah: Array = []
	var step_langkah := 1 if path.size() < 40 else maxi(1, 16 / maxi(size_guna, 1))
	if step_langkah > 1 and not di_base():
		for pt in path:
			if dekat_kotak_base(pt):
				step_langkah = 1
				break
	var i := 0
	while i < path.size():
		langkah.append(path[i])
		i += step_langkah
	if langkah.is_empty() or langkah.back() != path.back():
		langkah.append(path.back())
	_debug_set(langkah, path, "GRID")
	var akhir: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	var gen := _gen_bot()
	_debug_dalam_laluan = true
	for pt in langkah:
		if _dibatalkan(gen):
			_debug_dalam_laluan = false
			bot.bot_input_lombong.lepas_semua_wasd()
			_debug_selesai()
			return false
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			_debug_dalam_laluan = false
			_debug_selesai()
			return false
		if Time.get_ticks_msec() >= akhir:
			break
		if berhenti_gate and bot._gate != null and is_instance_valid(bot._gate) and bool(bot._gate.get("player_in_range")):
			break
		if bot._pemain.global_position.distance_to(sasaran) <= julat:
			break
		var sebelum: Vector2 = bot._pemain.global_position
		await jalan_ke_simple(pt, 4.0, 2.2, berhenti_gate)
		bot.bot_input_lombong.lepas_semua_wasd()
		await bot.get_tree().physics_frame
		if berhenti_gate and bot._gate != null and is_instance_valid(bot._gate) and bool(bot._gate.get("player_in_range")):
			break
		if bot._pemain != null and is_instance_valid(bot._pemain) and bot._pemain.global_position.distance_to(sebelum) < 1.0:
			await jalan_ke_simple(pt, 4.0, 1.0, berhenti_gate)
			bot.bot_input_lombong.lepas_semua_wasd()
	_debug_dalam_laluan = false
	bot.bot_input_lombong.lepas_semua_wasd()
	_debug_selesai()
	return bot._pemain != null and bot._pemain.global_position.distance_to(sasaran) <= julat + 6.0

func boleh_capai(sasaran: Vector2) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return true
	if not di_base() and dalam_kotak_base(sasaran) and not dalam_lubang_gate_maya(sasaran):
		return false
	var dist: float = bot._pemain.global_position.distance_to(sasaran)
	var size := cell_size_for_distance(dist)
	var senarai_saiz: Array = [size]
	for sz in bot.GRID_SIZES:
		if not senarai_saiz.has(sz):
			senarai_saiz.append(sz)
	for sz in senarai_saiz:
		if not astar_path(bot._pemain.global_position, sasaran, int(sz), true, false).is_empty():
			return true
	return false