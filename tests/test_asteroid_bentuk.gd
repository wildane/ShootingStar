extends Node2D

## Ujian migrasi bentuk asteroid ke dalam Asteroid.tscn:
## - Poligon disimpan dalam scene (Permukaan.polygon, Tepi/TepiGlow points)
##   dan sama dengan formula lama (jejari 150, 28 sisi, ketebalan 26).
## - Posisi asteroid dalam level_3 dan nilai jejari tidak berubah.
## - _poligon_dalam dikira daripada poligon scene; kawasan bina sama.
## - Tiada collider; pemain boleh tembus.
## - GridNavigasi wujud dan berfungsi.
## - _ready() tidak menjana semula bentuk bila scene sudah ada poligon.

const ASTEROID_SCENE := preload("res://scene/asteroid/Asteroid.tscn")
const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")
const JEJARI: float = 150.0
const SISI: int = 28
const KETEBALAN: float = 26.0
const TOL: float = 0.001

class BuildGridPalsu extends Node2D:
	var _tile: Dictionary = {}

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame


func _poligon_lama() -> Array:
	var luar := PackedVector2Array()
	var dalam := PackedVector2Array()
	for i in range(SISI):
		var sudut: float = TAU * float(i) / float(SISI)
		var r: float = JEJARI * (1.0 + 0.09 * sin(sudut * 3.0 + 0.7) + 0.05 * cos(sudut * 5.0))
		var r_dalam: float = maxf(r - KETEBALAN, JEJARI * 0.15)
		var arah := Vector2(cos(sudut), sin(sudut))
		luar.append(arah * r)
		dalam.append(arah * r_dalam)
	return [luar, dalam]


func _poligon_sama(a: PackedVector2Array, b: PackedVector2Array, tol: float = TOL) -> bool:
	if a.size() != b.size():
		return false
	for i in range(a.size()):
		if a[i].distance_to(b[i]) > tol:
			return false
	return true


func _ada_collider(nod: Node) -> bool:
	if nod is CollisionObject2D or nod is CollisionShape2D or nod is CollisionPolygon2D:
		return true
	for anak in nod.get_children():
		if _ada_collider(anak):
			return true
	return false


func _jalan() -> void:
	var lama: Array = _poligon_lama()
	var luar_lama: PackedVector2Array = lama[0]
	var dalam_lama: PackedVector2Array = lama[1]

	# --- 1) Poligon dan garis tepi dibakar dalam scene ---
	var mentah := ASTEROID_SCENE.instantiate()
	var perm_mentah := mentah.get_node_or_null("Permukaan") as Polygon2D
	var tepi_mentah := mentah.get_node_or_null("Tepi") as Line2D
	var glow_mentah := mentah.get_node_or_null("TepiGlow") as Line2D
	_semak(perm_mentah != null and perm_mentah.polygon.size() == SISI,
		"1: Permukaan.polygon dalam scene ada 28 titik (%d)" % (perm_mentah.polygon.size() if perm_mentah else -1))
	_semak(perm_mentah != null and _poligon_sama(perm_mentah.polygon, luar_lama),
		"2: poligon scene sama dengan formula lama (jejari 150, 28 sisi)")
	_semak(tepi_mentah != null and _poligon_sama(tepi_mentah.points, luar_lama),
		"3: Tepi.points dalam scene sama dengan poligon lama")
	_semak(glow_mentah != null and _poligon_sama(glow_mentah.points, luar_lama),
		"4: TepiGlow.points dalam scene sama dengan poligon lama")
	_semak(tepi_mentah != null and glow_mentah != null
		and tepi_mentah.width == 3.0 and glow_mentah.width == 9.0
		and tepi_mentah.default_color.is_equal_approx(Color(0.36, 0.72, 0.95, 0.55))
		and glow_mentah.default_color.is_equal_approx(Color(0.55, 0.88, 1.0, 0.12)),
		"5: warna dan ketebalan tepi/glow kekal sama")
	mentah.free()

	# --- 2) Level_3: posisi asteroid dan bentuk tidak berubah ---
	var level := LEVEL_SCENE.instantiate()
	var ast_level := level.get_node_or_null("Asteroid") as Node2D
	_semak(ast_level != null and ast_level.position.is_equal_approx(Vector2(-260.0, 380.0))
		and is_equal_approx(float(ast_level.get("jejari")), 150.0)
		and int(ast_level.get("bilangan_sisi")) == SISI
		and is_equal_approx(float(ast_level.get("ketebalan")), KETEBALAN),
		"6: Asteroid dalam level_3 kekal di (-260, 380) dengan jejari/sisi/ketebalan sama")
	var perm_level := ast_level.get_node_or_null("Permukaan") as Polygon2D if ast_level != null else null
	_semak(perm_level != null and _poligon_sama(perm_level.polygon, luar_lama),
		"7: poligon Asteroid dalam level_3 sama dengan formula lama")
	level.free()

	# --- 3) Runtime baca scene; tiada collider; kawasan bina sama ---
	var bg := BuildGridPalsu.new()
	bg.name = "BuildGrid"
	bg.add_to_group("BuildGrid")
	var lantai: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]
	for t in lantai:
		bg._tile[t] = 0
	add_child(bg)
	var bot_grid := Node2D.new()
	bot_grid.add_to_group("BotPemain")
	add_child(bot_grid)
	var ast := ASTEROID_SCENE.instantiate()
	add_child(ast)
	await _tunggu(100)

	var pol: PackedVector2Array = ast.get("_poligon")
	var pol_dalam: PackedVector2Array = ast.get("_poligon_dalam")
	_semak(_poligon_sama(pol, luar_lama), "8: _poligon runtime sama dengan formula lama")
	_semak(_poligon_sama(pol_dalam, dalam_lama), "9: _poligon_dalam dikira sama dengan formula lama")
	_semak(not _ada_collider(ast) and ast.get_node_or_null("GridNavigasi") != null
		and ast.get_node_or_null("Permukaan") != null and ast.get_node_or_null("Tepi") != null
		and ast.get_node_or_null("TepiGlow") != null,
		"10: tiada collider, node asal dikekalkan, GridNavigasi wujud")
	var perm := ast.get_node("Permukaan") as Polygon2D
	_semak(perm.texture != null and perm.texture_scale.is_equal_approx(Vector2(3.004902, 3.004902))
		and perm.texture_offset.is_equal_approx(Vector2(512.0, 512.0))
		and _poligon_sama((ast.get_node("Tepi") as Line2D).points, luar_lama)
		and _poligon_sama((ast.get_node("TepiGlow") as Line2D).points, luar_lama),
		"11: tekstur, skala offset dan garis tepi kekal sama")

	# Titik pemain/objek lain tidak berlanggar dengan asteroid (tiada collider).
	var ruang := get_world_2d().direct_space_state
	var titik_ujian: Array[Vector2] = [ast.to_global(Vector2.ZERO), ast.to_global(Vector2(120.0, 0.0))]
	var kena := false
	for titik in titik_ujian:
		var q := PhysicsPointQueryParameters2D.new()
		q.position = titik
		q.collision_mask = 0xFFFFFFFF
		q.collide_with_bodies = true
		q.collide_with_areas = true
		if not ruang.intersect_point(q, 32).is_empty():
			kena = true
	_semak(not kena, "12: pemain masih boleh tembus asteroid (tiada perlanggaran)")

	var bil_dalam: int = 0
	var semua_sama: bool = true
	for gy in range(-20, 21):
		for gx in range(-20, 21):
			var c := Vector2(float(gx) * 16.0 + 8.0, float(gy) * 16.0 + 8.0)
			var jangka: bool = Geometry2D.is_point_in_polygon(c, dalam_lama)
			var dapat: bool = bool(ast.call("dalam_asteroid", ast.to_global(c)))
			if dapat != jangka:
				semua_sama = false
			if dapat:
				bil_dalam += 1
			if bool(ast.call("boleh_bina_di", ast.to_global(c))) != jangka:
				semua_sama = false
	_semak(semua_sama and bil_dalam == 189,
		"13: kawasan bina semua sel grid 16px sama dengan formula lama (%d sel)" % bil_dalam)
	_semak(bool(ast.call("boleh_bina_di", ast.to_global(Vector2.ZERO)))
		and not bool(ast.call("boleh_bina_di", ast.to_global(Vector2(150.0, 0.0))))
		and not bool(ast.call("boleh_bina_di", ast.to_global(Vector2(0.0, 120.0)))),
		"14: titik tengah boleh bina, titik tepi/luar tidak boleh bina")

	# Bangunan sedia ada (fixture ujian Bug 33) masih sah dalam grid 16px.
	var ast_level_pos := Vector2(-260.0, 380.0)
	var fixture_sah: bool = true
	for g in [Vector2i(-17, 23), Vector2i(-17, 24), Vector2i(-16, 24), Vector2i(-15, 24),
			Vector2i(-13, 24), Vector2i(-17, 22), Vector2i(-16, 22), Vector2i(-15, 22),
			Vector2i(-14, 22)]:
		var pos_dunia := Vector2(float(g.x) * 16.0 + 8.0, float(g.y) * 16.0 + 8.0)
		if not bool(ast.call("boleh_bina_di", ast.global_position + (pos_dunia - ast_level_pos))):
			fixture_sah = false
	_semak(fixture_sah, "15: bangunan sedia ada atas asteroid masih dalam kawasan bina")

	# GridNavigasi anak berfungsi: sel lantai dalam asteroid boleh dilalui.
	var grid: Node = ast.call("grid_navigasi")
	_semak(grid != null and grid.is_in_group("GridNavigasi")
		and grid.name == "GridNavigasi" and is_equal_approx(float(grid.get("SEL")), 16.0),
		"16: GridNavigasi anak wujud dalam group GridNavigasi (16px)")
	await _tunggu(80)
	_semak(grid.boleh_dilalui_sel(Vector2i(0, 0))
		and grid.cari_laluan(grid.tengah_sel(Vector2i(0, 0)), grid.tengah_sel(Vector2i(1, 0))).size() > 0
		and not grid.boleh_dilalui_sel(Vector2i(0, 20)),
		"17: GridNavigasi masih boleh lalu sel lantai dan halang sel luar asteroid")

	ast.queue_free()
	bg.queue_free()
	bot_grid.queue_free()
	await _tunggu(80)

	# --- 4) _ready() ikut poligon yang diedit dalam scene, bukan jana semula ---
	var ast2 := ASTEROID_SCENE.instantiate()
	var perm2 := ast2.get_node("Permukaan") as Polygon2D
	var empat_segi := PackedVector2Array([
		Vector2(-80.0, -80.0), Vector2(80.0, -80.0),
		Vector2(80.0, 80.0), Vector2(-80.0, 80.0),
	])
	perm2.polygon = empat_segi
	add_child(ast2)
	await _tunggu(80)
	var pol2: PackedVector2Array = ast2.get("_poligon")
	var dalam2: PackedVector2Array = ast2.get("_poligon_dalam")
	var nisbah: float = (80.0 * sqrt(2.0) - KETEBALAN) / (80.0 * sqrt(2.0))
	var dalam_jangka := PackedVector2Array([
		Vector2(-80.0, -80.0) * nisbah, Vector2(80.0, -80.0) * nisbah,
		Vector2(80.0, 80.0) * nisbah, Vector2(-80.0, 80.0) * nisbah,
	])
	_semak(pol2 == empat_segi and _poligon_sama(dalam2, dalam_jangka),
		"18: _ready() guna poligon scene yang diedit dan kira kawasan bina daripadanya")
	ast2.queue_free()
	await _tunggu(60)

	_semak(lulus, "semua ujian bentuk asteroid lulus")
	print("LULUS=%s" % str(lulus))
	get_tree().quit(0 if lulus else 1)
