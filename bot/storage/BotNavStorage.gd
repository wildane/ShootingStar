extends RefCounted

var bot: Node

var _ruang: PhysicsDirectSpaceState2D = null
var _bentuk_grid := CircleShape2D.new()
var _grid_static: Dictionary = {}
var _grid_meteors: Array = []
var _laluan_raycast: Dictionary = {}
var _debug_grid := false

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
	var kunci: Array = bot.bot_input_storage.kunci_arah_lapan(arah.normalized())
	while Time.get_ticks_msec() < akhir_t:
		if bot.bot_pulih != null and bot.bot_pulih._perlu_respawn():
			bot.bot_input_storage.lepas_semua_wasd()
			return 0.0
		bot.bot_input_storage.tekan_wasd(kunci)
		await bot.get_tree().physics_frame
	bot.bot_input_storage.lepas_semua_wasd()
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return 0.0
	return bot._pemain.global_position.distance_to(mula)

func jalan_ke(sasaran: Vector2, julat: float = bot.JARAK_SAMPAI, maks_saat: float = 12.0, label: String = "") -> bool:
	if bot._pemain == null:
		return false
	var nama: String = label if label != "" else "(%.0f, %.0f)" % [sasaran.x, sasaran.y]
	var akhir: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	var sisi: int = 1
	var jejak: Vector2 = bot._pemain.global_position
	var masa_jejak: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() < akhir:
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			return false
		if bot.bot_pulih != null and bot.bot_pulih._perlu_respawn():
			bot.bot_input_storage.lepas_semua_wasd()
			return false
		if bot.tenaga() <= 0.0:
			bot.bot_input_storage.lepas_semua_wasd()
			bot._log("Tenaga kosong semasa jalan; berhenti.")
			return false
		var pos: Vector2 = bot._pemain.global_position
		if pos.distance_to(sasaran) <= julat:
			bot.bot_input_storage.lepas_semua_wasd()
			return true
		var arah_sasar: Vector2 = (sasaran - pos).normalized()
		var gerak: float = float(await gerak_arah(arah_sasar, 0.12))
		pos = bot._pemain.global_position
		if pos.distance_to(sasaran) <= julat:
			bot.bot_input_storage.lepas_semua_wasd()
			return true
		if gerak >= 2.0:
			if Time.get_ticks_msec() - masa_jejak >= 1200:
				jejak = pos
				masa_jejak = Time.get_ticks_msec()
			continue
		bot.bot_input_storage.lepas_semua_wasd()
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
					bot.bot_input_storage.lepas_semua_wasd()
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
					bot.bot_input_storage.lepas_semua_wasd()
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
	bot.bot_input_storage.lepas_semua_wasd()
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

func dalam_base_fizikal(c: Vector2) -> bool:
	# Klasifikasi adaptif: dalam base jika semua 8 arah kena dinding base (layer 2).
	# Bukan kotak longgar; titik angkasa seperti (144,128) tidak dianggap dalam base.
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
		var q := PhysicsRayQueryParameters2D.create(c, c + (arah as Vector2) * 300.0, 2)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		q.exclude = exclude
		if ruang.intersect_ray(q).is_empty():
			return false
	return true

func dalam_lubang_gate_maya(c: Vector2) -> bool:
	# Lubang pintu dikira dari kedudukan gate sebenar (adaptif), bukan koordinat tetap.
	var g = bot._gate
	if g != null and is_instance_valid(g) and g is Node2D:
		var p: Vector2 = (g as Node2D).global_position
		if absf(c.x - p.x) <= 24.0 and absf(c.y - p.y) <= 30.0:
			return true
	# Fallback: semak semua node Pintu.
	for n in bot.get_tree().get_nodes_in_group("Pintu"):
		if n is Node2D and is_instance_valid(n):
			var p2: Vector2 = (n as Node2D).global_position
			if absf(c.x - p2.x) <= 24.0 and absf(c.y - p2.y) <= 30.0:
				return true
	return false

func dekat_kotak_base(c: Vector2) -> bool:
	var ruang := 32.0
	return c.x >= bot.KOTAK_BASE_MIN.x - ruang and c.x <= bot.KOTAK_BASE_MAKS.x + ruang and c.y >= bot.KOTAK_BASE_MIN.y - ruang and c.y <= bot.KOTAK_BASE_MAKS.y + ruang

func di_base() -> bool:
	return bot._di_base()

func walkable(t: Vector2i, size: int, use_dynamic: bool) -> bool:
	if not _grid_static.has(size):
		_grid_static[size] = {}
	var d: Dictionary = _grid_static[size]
	if not d.has(t):
		var c := grid_to_world(t, size)
		var blocked := ada_halangan_di(c, bot.MASK_HALANGAN, 2.0)
		# Jangan tanda kawasan pintu sebenar sebagai blocked (adaptif).
		if not blocked:
			pass
		else:
			var g = bot._gate
			if g != null and is_instance_valid(g) and g is Node2D:
				var p: Vector2 = (g as Node2D).global_position
				if absf(c.x - p.x) <= 24.0 and absf(c.y - p.y) <= 36.0:
					blocked = false
			if blocked:
				for n in bot.get_tree().get_nodes_in_group("Pintu"):
					if n is Node2D and is_instance_valid(n):
						var p2: Vector2 = (n as Node2D).global_position
						if absf(c.x - p2.x) <= 24.0 and absf(c.y - p2.y) <= 36.0:
							blocked = false
							break
		d[t] = blocked
	if d[t]:
		return false
	if use_dynamic:
		if tile_blocked_dynamic(t, size):
			return false
		var c2 := grid_to_world(t, size)
		if not di_base() and dalam_base_fizikal(c2) and not dalam_lubang_gate_maya(c2):
			return false
	return true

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

func astar_path(start_w: Vector2, goal_w: Vector2, size: int, use_dynamic: bool) -> Array:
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
	var akhir: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	while Time.get_ticks_msec() < akhir:
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			return false
		if berhenti_gate and bot._gate != null and is_instance_valid(bot._gate) and bool(bot._gate.get("player_in_range")):
			bot.bot_input_storage.lepas_semua_wasd()
			return true
		if bot._pemain.global_position.distance_to(sasaran) <= julat:
			bot.bot_input_storage.lepas_semua_wasd()
			return true
		var arah: Vector2 = sasaran - bot._pemain.global_position
		bot.bot_input_storage.tekan_wasd(bot.bot_input_storage.kunci_untuk_arah(arah))
		await bot.get_tree().physics_frame
	bot.bot_input_storage.lepas_semua_wasd()
	return bot._pemain != null and bot._pemain.global_position.distance_to(sasaran) <= julat + 2.0

func _los_bebas(a: Vector2, b: Vector2) -> bool:
	var ruang := ruang_fizik()
	if ruang == null:
		return false
	var arah: Vector2 = b - a
	var jarak := arah.length()
	if jarak < 1.0:
		return true
	var n := arah / jarak
	var query := PhysicsRayQueryParameters2D.create(a + n * 2.0, b - n * 2.0, bot.MASK_HALANGAN)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	if bot._pemain is CollisionObject2D:
		query.exclude = [(bot._pemain as CollisionObject2D).get_rid()]
	return ruang.intersect_ray(query).is_empty()

func _simplify_path(path: Array, sasaran: Vector2) -> Array:
	# Pilih waypoint jauh: lompat titik perantaraan jika ada line-of-sight.
	if path.is_empty():
		return []
	var out: Array = []
	var i := 0
	while i < path.size() - 1:
		out.append(path[i])
		var lompat := i + 1
		var j := path.size() - 1
		while j > i + 1:
			if _los_bebas(path[i], path[j]):
				lompat = j
				break
			j -= 1
		i = lompat
	out.append(path[path.size() - 1])
	# Pastikan titik akhir dekat sasaran.
	if out.is_empty() or (out.back() as Vector2).distance_to(sasaran) > 8.0:
		out.append(sasaran)
	return out

func _jalan_terus_ke(sasaran: Vector2, julat: float, maks_saat: float, label: String, berhenti_gate: bool) -> bool:
	# Jalan jarak jauh ke satu sasaran. Hanya tukar arah bila halangan/sangkut.
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	var akhir: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	var jejak: Vector2 = bot._pemain.global_position
	var masa_jejak: int = Time.get_ticks_msec()
	var pusing: int = 0
	while Time.get_ticks_msec() < akhir:
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			return false
		if bot.bot_pulih != null and bot.bot_pulih._perlu_respawn():
			bot.bot_input_storage.lepas_semua_wasd()
			return false
		if bot.tenaga() <= 0.0:
			bot.bot_input_storage.lepas_semua_wasd()
			return false
		if berhenti_gate and bot._gate != null and is_instance_valid(bot._gate) and bool(bot._gate.get("player_in_range")):
			bot.bot_input_storage.lepas_semua_wasd()
			return true
		var pos: Vector2 = bot._pemain.global_position
		if pos.distance_to(sasaran) <= julat:
			bot.bot_input_storage.lepas_semua_wasd()
			return true
		var arah: Vector2 = (sasaran - pos).normalized()
		var depan: Vector2 = pos + arah * 18.0
		if raycast_halangan(pos, arah, 18.0) or halangan_di(depan):
			# Halangan baharu: minta reroute dari jalan_grid.
			bot.bot_input_storage.lepas_semua_wasd()
			return false
		# Gerak terus (jarak jauh), bukan langkah kecil berulang.
		var kunci: Array = bot.bot_input_storage.kunci_arah_lapan(arah)
		bot.bot_input_storage.tekan_wasd(kunci)
		await bot.get_tree().physics_frame
		var pos2: Vector2 = bot._pemain.global_position
		if Time.get_ticks_msec() - masa_jejak >= 600:
			if pos2.distance_to(jejak) < 2.0:
				pusing += 1
				bot.bot_input_storage.lepas_semua_wasd()
				# Cuba elak halangan kecil, tapi jangan zigzag tiap frame.
				var sudut := arah.angle()
				var sisi := 1 if (pusing % 2) == 1 else -1
				for step in [0.7, 1.2, 1.8]:
					var arah_cuba: Vector2 = Vector2.RIGHT.rotated(sudut + step * float(sisi))
					if not raycast_halangan(pos2, arah_cuba, 18.0):
						await gerak_arah(arah_cuba, 0.25)
						break
				if pusing >= 3:
					return false
				jejak = bot._pemain.global_position
				masa_jejak = Time.get_ticks_msec()
				continue
			jejak = pos2
			masa_jejak = Time.get_ticks_msec()
	bot.bot_input_storage.lepas_semua_wasd()
	return bot._pemain != null and is_instance_valid(bot._pemain) and bot._pemain.global_position.distance_to(sasaran) <= julat + 6.0

func jalan_grid(sasaran: Vector2, julat: float = 4.0, maks_saat: float = 20.0, label: String = "", berhenti_gate: bool = false) -> bool:
	if bot._pemain == null:
		return false
	var nama: String = label if label != "" else "(%.0f, %.0f)" % [sasaran.x, sasaran.y]
	var akhir: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	var cuba_reroute := 0
	while Time.get_ticks_msec() < akhir:
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			return false
		if berhenti_gate and bot._gate != null and is_instance_valid(bot._gate) and bool(bot._gate.get("player_in_range")):
			bot.bot_input_storage.lepas_semua_wasd()
			return true
		var pos: Vector2 = bot._pemain.global_position
		if pos.distance_to(sasaran) <= julat:
			bot.bot_input_storage.lepas_semua_wasd()
			return true
		var dist: float = pos.distance_to(sasaran)
		var size := cell_size_for_distance(dist)
		var path: Array = []
		var size_guna := size
		for sz in [size, 16, 8, 4]:
			if sz < size:
				continue
			path = astar_path(pos, sasaran, sz, true)
			if not path.is_empty():
				size_guna = sz
				break
		if path.is_empty():
			for sz in [8, 4]:
				if sz == size_guna:
					continue
				path = astar_path(pos, sasaran, sz, true)
				if not path.is_empty():
					size_guna = sz
					break
		if path.is_empty():
			if _debug_grid:
				bot._log("Grid tiada laluan ke %s; cuba terus." % nama)
			return await jalan_ke(sasaran, julat, minf(8.0, float(akhir - Time.get_ticks_msec()) / 1000.0), nama)
		# Simplify: jangan ikut setiap tile. Ambil waypoint jauh sahaja.
		var langkah: Array = _simplify_path(path, sasaran)
		if _debug_grid:
			bot._log("Grid %dpx %s: %d tile -> %d waypoint" % [size_guna, nama, path.size(), langkah.size()])
		var maju := false
		for pt in langkah:
			if bot._pemain == null or not is_instance_valid(bot._pemain):
				return false
			if Time.get_ticks_msec() >= akhir:
				break
			if berhenti_gate and bot._gate != null and is_instance_valid(bot._gate) and bool(bot._gate.get("player_in_range")):
				bot.bot_input_storage.lepas_semua_wasd()
				return true
			if bot._pemain.global_position.distance_to(sasaran) <= julat:
				bot.bot_input_storage.lepas_semua_wasd()
				return true
			var baki: float = float(akhir - Time.get_ticks_msec()) / 1000.0
			var ok: bool = await _jalan_terus_ke(pt, 8.0, minf(baki, 6.0), nama, berhenti_gate)
			if ok:
				maju = true
				continue
			# Halangan baharu/sangkut: keluar loop dan kira semula path sekali.
			maju = true
			break
		bot.bot_input_storage.lepas_semua_wasd()
		if bot._pemain != null and is_instance_valid(bot._pemain) and bot._pemain.global_position.distance_to(sasaran) <= julat + 6.0:
			return true
		if not maju:
			cuba_reroute += 1
		else:
			cuba_reroute += 1
		if cuba_reroute >= 6:
			break
		# Kira semula laluan hanya bila perlu (halangan/sangkut), bukan setiap 4px.
		await bot.get_tree().physics_frame
	bot.bot_input_storage.lepas_semua_wasd()
	return bot._pemain != null and is_instance_valid(bot._pemain) and bot._pemain.global_position.distance_to(sasaran) <= julat + 6.0

func boleh_capai(sasaran: Vector2) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return true
	if not di_base() and dalam_base_fizikal(sasaran) and not dalam_lubang_gate_maya(sasaran):
		return false
	var dist: float = bot._pemain.global_position.distance_to(sasaran)
	var size := cell_size_for_distance(dist)
	var senarai_saiz: Array = [size]
	for sz in bot.GRID_SIZES:
		if not senarai_saiz.has(sz):
			senarai_saiz.append(sz)
	for sz in senarai_saiz:
		if not astar_path(bot._pemain.global_position, sasaran, int(sz), true).is_empty():
			return true
	return false