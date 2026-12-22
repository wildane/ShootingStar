extends RefCounted

var bot: Node

var _ruang: PhysicsDirectSpaceState2D = null
var _bentuk_grid := CircleShape2D.new()
var _grid: Node = null
var _debug_grid := false

func _init(b: Node) -> void:
	bot = b
	_bentuk_grid.radius = bot.JEJARI_LALUAN

func _cari_grid() -> Node:
	if _grid != null and is_instance_valid(_grid):
		return _grid
	if bot == null or not is_instance_valid(bot) or not bot.is_inside_tree():
		return null
	_grid = bot.get_tree().get_first_node_in_group("GridNavigasi")
	return _grid

func grid() -> Node:
	return _cari_grid()

func ada_grid() -> bool:
	return _cari_grid() != null

func grid_ready() -> void:
	_cari_grid()
	if _debug_grid:
		bot._log("Nav asteroid: grid=%s" % ("ada" if ada_grid() else "tiada"))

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
	var kunci: Array = bot.bot_input_asteroid.kunci_arah_lapan(arah.normalized())
	while Time.get_ticks_msec() < akhir_t:
		if bot.bot_pulih != null and bot.bot_pulih._perlu_respawn():
			bot.bot_input_asteroid.lepas_semua_wasd()
			return 0.0
		bot.bot_input_asteroid.tekan_wasd(kunci)
		await bot.get_tree().physics_frame
	bot.bot_input_asteroid.lepas_semua_wasd()
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return 0.0
	return bot._pemain.global_position.distance_to(mula)

func jalan_ke_simple(sasaran: Vector2, julat: float = 2.0, maks_saat: float = 2.0, berhenti_gate: bool = false) -> bool:
	if bot._pemain == null:
		return false
	var akhir: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	while Time.get_ticks_msec() < akhir:
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			return false
		if berhenti_gate and bot._gate != null and is_instance_valid(bot._gate) and bool(bot._gate.get("player_in_range")):
			bot.bot_input_asteroid.lepas_semua_wasd()
			return true
		if bot._pemain.global_position.distance_to(sasaran) <= julat:
			bot.bot_input_asteroid.lepas_semua_wasd()
			return true
		var arah: Vector2 = sasaran - bot._pemain.global_position
		bot.bot_input_asteroid.tekan_wasd(bot.bot_input_asteroid.kunci_untuk_arah(arah))
		await bot.get_tree().physics_frame
	bot.bot_input_asteroid.lepas_semua_wasd()
	return bot._pemain != null and bot._pemain.global_position.distance_to(sasaran) <= julat + 2.0

func jalan_ke(sasaran: Vector2, julat: float = bot.JARAK_SAMPAI, maks_saat: float = 12.0, label: String = "") -> bool:
	if bot._pemain == null:
		return false
	var nama: String = label if label != "" else "(%.0f, %.0f)" % [sasaran.x, sasaran.y]
	var akhir: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	var jejak: Vector2 = bot._pemain.global_position
	var masa_jejak: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() < akhir:
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			return false
		if bot.bot_pulih != null and bot.bot_pulih._perlu_respawn():
			bot.bot_input_asteroid.lepas_semua_wasd()
			return false
		if bot.tenaga() <= 0.0:
			bot.bot_input_asteroid.lepas_semua_wasd()
			bot._log("Tenaga kosong semasa jalan; berhenti.")
			return false
		var pos: Vector2 = bot._pemain.global_position
		if pos.distance_to(sasaran) <= julat:
			bot.bot_input_asteroid.lepas_semua_wasd()
			return true
		var arah_sasar: Vector2 = (sasaran - pos).normalized()
		var gerak: float = float(await gerak_arah(arah_sasar, 0.12))
		pos = bot._pemain.global_position
		if pos.distance_to(sasaran) <= julat:
			bot.bot_input_asteroid.lepas_semua_wasd()
			return true
		if gerak >= 2.0:
			if Time.get_ticks_msec() - masa_jejak >= 1200:
				jejak = pos
				masa_jejak = Time.get_ticks_msec()
			continue
		bot.bot_input_asteroid.lepas_semua_wasd()
		# Cuba arah sisi.
		var berjaya: bool = false
		var sudut_asas: float = arah_sasar.angle()
		for step in [0.5, 1.0, 1.57, 2.2, 2.8]:
			var arah_cuba: Vector2 = Vector2.RIGHT.rotated(sudut_asas + step)
			var depan: Vector2 = pos + arah_cuba * 14.0
			if halangan_di(depan):
				continue
			var g2: float = float(await gerak_arah(arah_cuba, 0.18))
			pos = bot._pemain.global_position
			if pos.distance_to(sasaran) <= julat:
				bot.bot_input_asteroid.lepas_semua_wasd()
				return true
			if g2 >= 2.0:
				berjaya = true
				break
		if not berjaya:
			var arah8: Array = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
			for a8 in arah8:
				var g3: float = float(await gerak_arah(a8, 0.2))
				pos = bot._pemain.global_position
				if pos.distance_to(sasaran) <= julat:
					bot.bot_input_asteroid.lepas_semua_wasd()
					return true
				if g3 >= 2.0:
					berjaya = true
					break
		if Time.get_ticks_msec() - masa_jejak >= 1500:
			if bot._pemain.global_position.distance_to(jejak) < 4.0:
				bot._log("Sangkut di (%.0f, %.0f) ke %s" % [pos.x, pos.y, nama])
				var arah_lepas: Vector2 = Vector2.RIGHT.rotated(sudut_asas + 1.57)
				await gerak_arah(arah_lepas, 0.35)
			jejak = bot._pemain.global_position
			masa_jejak = Time.get_ticks_msec()
	bot.bot_input_asteroid.lepas_semua_wasd()
	return bot._pemain != null and bot._pemain.global_position.distance_to(sasaran) <= julat + 6.0

func jalan_grid(sasaran: Vector2, julat: float = 4.0, maks_saat: float = 20.0, label: String = "", berhenti_gate: bool = false) -> bool:
	if bot._pemain == null:
		return false
	var nama: String = label if label != "" else "(%.0f, %.0f)" % [sasaran.x, sasaran.y]
	var g := _cari_grid()
	# Jika ada grid navigasi (asteroid), guna cari_laluan().
	if g != null and g.has_method("cari_laluan"):
		var path: PackedVector2Array = g.call("cari_laluan", bot._pemain.global_position, sasaran)
		if path.size() > 0:
			if _debug_grid:
				bot._log("Grid asteroid %s: %d titik" % [nama, path.size()])
			var akhir: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
			for pt in path:
				if bot._pemain == null or not is_instance_valid(bot._pemain):
					return false
				if Time.get_ticks_msec() >= akhir:
					break
				if berhenti_gate and bot._gate != null and is_instance_valid(bot._gate) and bool(bot._gate.get("player_in_range")):
					break
				if bot._pemain.global_position.distance_to(sasaran) <= julat:
					break
				await jalan_ke_simple(pt, 4.0, 2.2, berhenti_gate)
				bot.bot_input_asteroid.lepas_semua_wasd()
				await bot.get_tree().physics_frame
				if berhenti_gate and bot._gate != null and is_instance_valid(bot._gate) and bool(bot._gate.get("player_in_range")):
					break
			bot.bot_input_asteroid.lepas_semua_wasd()
			return bot._pemain != null and bot._pemain.global_position.distance_to(sasaran) <= julat + 6.0
	# Tiada grid / tiada laluan: kekalkan cara lama (gerakan terus).
	if _debug_grid:
		bot._log("Grid asteroid tiada laluan ke %s; cuba terus." % nama)
	return await jalan_ke(sasaran, julat, maks_saat, nama)

func boleh_capai(sasaran: Vector2) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return true
	var g := _cari_grid()
	if g != null and g.has_method("cari_laluan"):
		var path: PackedVector2Array = g.call("cari_laluan", bot._pemain.global_position, sasaran)
		return path.size() > 0
	return true

func di_asteroid() -> bool:
	var g := _cari_grid()
	if g == null:
		return false
	if g.has_method("boleh_dilalui"):
		return bool(g.call("boleh_dilalui", bot._pemain.global_position))
	return false

func di_base() -> bool:
	return bot._di_base()

func dalam_kotak_base(c: Vector2) -> bool:
	return c.x >= bot.KOTAK_BASE_MIN.x and c.x <= bot.KOTAK_BASE_MAKS.x and c.y >= bot.KOTAK_BASE_MIN.y and c.y <= bot.KOTAK_BASE_MAKS.y

func dalam_lubang_gate_maya(c: Vector2) -> bool:
	return c.x >= 128.0 and c.x <= 156.0 and c.y <= 200.0