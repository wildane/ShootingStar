extends Node2D

## Ujian optimasi grid navigasi asteroid (SP & MP):
## - Grid statik hanya dikemas bila kotor; tiada kemas semula tanpa perubahan.
## - Kemas dinamik hanya mengemas sel berubah; A* konsisten dengan peta.
## - Laluan bot mengelak sel dinamik dan pulih bila badan bergerak.
## SP: default, MP: --mod=mp

const ASTEROID_SCENE := preload("res://scene/asteroid/Asteroid.tscn")

class BuildGridPalsu extends Node2D:
	var _tile: Dictionary = {}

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

func _badan(pos: Vector2, grup: String) -> CharacterBody2D:
	var b := CharacterBody2D.new()
	b.collision_layer = 128
	b.collision_mask = 0
	b.add_to_group(grup)
	var cs := CollisionShape2D.new()
	var bentuk := CircleShape2D.new()
	bentuk.radius = 3.0
	cs.shape = bentuk
	b.add_child(cs)
	add_child(b)
	b.global_position = pos
	return b

func _astar_sama(grid: Node) -> bool:
	var astar: AStarGrid2D = grid.get("_astar")
	var peta: Dictionary = grid.get("_peta_boleh")
	var reg: Rect2i = astar.region
	for gy in range(reg.position.y, reg.end.y):
		for gx in range(reg.position.x, reg.end.x):
			var t := Vector2i(gx, gy)
			if astar.is_point_solid(t) == peta.has(t):
				return false
	return true

func _jalan() -> void:
	if MODE == "mp":
		NetworkManager.aktif = true
	var bot := Node2D.new()
	bot.add_to_group("BotPemain")
	add_child(bot)
	var bg := BuildGridPalsu.new()
	bg.name = "BuildGrid"
	bg.add_to_group("BuildGrid")
	var lantai: Array[Vector2i] = [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0),
		Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1),
		Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2),
	]
	for t in lantai:
		bg._tile[t] = 0
	add_child(bg)
	var ast := ASTEROID_SCENE.instantiate()
	add_child(ast)
	await _tunggu(140)
	var grid: Node = ast.call("grid_navigasi")
	var tag := "MP" if MODE == "mp" else "SP"
	_semak(grid != null and _astar_sama(grid), "%s1: A* konsisten dengan peta selepas bina" % tag)
	_semak(grid.boleh_dilalui_sel(Vector2i(1, 1)), "%s2: sel tengah boleh dilalui sebelum halangan" % tag)

	# Statik: tiada kemas semula tanpa perubahan; perubahan ditanda kotor terus.
	grid.versi_dinamik()
	var b0: int = int(grid.get("bil_bina_ulang"))
	var v0: int = grid.versi_dinamik()
	_semak(int(grid.get("bil_bina_ulang")) == b0 and grid.versi_dinamik() == v0,
		"%s3: tiada perubahan -> grid statik tidak dikemas semula" % tag)
	bg._tile[Vector2i(1, 0)] = 1
	grid.tanda_kotor()
	var v1: int = grid.versi_dinamik()
	_semak(v1 > v0 and int(grid.get("bil_bina_ulang")) == b0 + 1
		and grid.semak_sel(Vector2i(1, 0)).get("sebab", "") == "dinding",
		"%s4: dinding ditanda kotor -> dikemas sekali dan versi naik" % tag)
	bg._tile[Vector2i(1, 0)] = 0
	grid.tanda_kotor()
	await _tunggu(20)
	_semak(grid.boleh_dilalui_sel(Vector2i(1, 0)) and grid.versi_dinamik() > v1
		and int(grid.get("bil_bina_ulang")) == b0 + 2,
		"%s5: dinding dibuang -> sel pulih, versi naik, satu kemas" % tag)

	# Halangan dinamik: sel berubah sahaja, laluan bot mengelak.
	var v2: int = grid.versi_dinamik()
	var badan := _badan(grid.tengah_sel(Vector2i(1, 1)), "mob")
	await get_tree().physics_frame
	await get_tree().physics_frame
	await _tunggu(70)
	var v3: int = grid.versi_dinamik()
	_semak(v3 > v2 and grid.semak_sel(Vector2i(1, 1)).get("sebab", "") == "dinamik",
		"%s6: badan dinamik menyekat sel dan naikkan versi" % tag)
	_semak(_astar_sama(grid), "%s7: A* kekal konsisten selepas sel dinamik berubah" % tag)
	_semak(grid.get("_dinamik_solid").size() == 1 and grid.get("_dinamik_solid").has(Vector2i(1, 1)),
		"%s8: hanya sel berubah disimpan dinamik (%d)" % [tag, (grid.get("_dinamik_solid") as Dictionary).size()])
	var laluan: PackedVector2Array = grid.cari_laluan(grid.tengah_sel(Vector2i(0, 0)), grid.tengah_sel(Vector2i(2, 2)))
	var langgar := false
	for p in laluan:
		if p.distance_to(grid.tengah_sel(Vector2i(1, 1))) < 2.0:
			langgar = true
	_semak(laluan.size() >= 3 and not langgar, "%s9: laluan bot mengelak sel dinamik (%d titik)" % [tag, laluan.size()])

	# Badan bergerak: sel lama pulih, sel baharu tersekat.
	badan.global_position = grid.tengah_sel(Vector2i(0, 2))
	await get_tree().physics_frame
	await get_tree().physics_frame
	await _tunggu(70)
	var v4: int = grid.versi_dinamik()
	_semak(v4 > v3 and grid.boleh_dilalui_sel(Vector2i(1, 1))
		and not grid.boleh_dilalui_sel(Vector2i(0, 2)),
		"%s10: sel lama pulih dan sel baharu tersekat" % tag)
	_semak(_astar_sama(grid), "%s11: A* konsisten selepas badan bergerak" % tag)
	badan.queue_free()
	await _tunggu(90)
	_semak(grid.boleh_dilalui_sel(Vector2i(0, 2)) and _astar_sama(grid),
		"%s12: badan dibuang, sel pulih sepenuhnya" % tag)
	ast.queue_free()
	bg.queue_free()
	bot.queue_free()
	await _tunggu(60)
	if MODE == "mp":
		NetworkManager.aktif = false
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
