extends Node2D

## Ujian grid navigasi asteroid (Item 9d2) SP & MP.
## - Grid 16px dalam group GridNavigasi, API sama dengan grid Koloni Ant.
## - Sel lantai boleh lalu; dinding, pintu, batu dan sel tanpa lantai tersekat.
## - Struktur dibina/dibuang dan halangan dinamik (pemain, mob, perabot)
##   dikemas kini serta menaikkan versi_dinamik().
## - Grid Koloni Ant masih berfungsi (tiada regresi).
## SP: default
## MP: --mod=mp (laluan logik MP: pemain tempatan vs pemain lain, sync tile)

const ASTEROID_SCENE := preload("res://scene/asteroid/Asteroid.tscn")
const GRID_ANT := preload("res://scene/biome/koloni_ant/grid_navigasi.gd")

class BuildGridPalsu extends Node2D:
	var _tile: Dictionary = {}

class AntPalsu extends Node2D:
	var _poligon_dalam: PackedVector2Array = PackedVector2Array([
		Vector2(-64, -64), Vector2(64, -64), Vector2(64, 64), Vector2(-64, 64)
	])

var MODE := "sp"
var lulus: bool = true
var _gagal: int = 0

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mod="):
			MODE = arg.trim_prefix("--mod=")
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false
		_gagal += 1

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _badan(u: Node, lapisan: int, pos: Vector2, grup: String = "") -> CharacterBody2D:
	var b := CharacterBody2D.new()
	b.collision_layer = lapisan
	b.collision_mask = 0
	if grup != "":
		b.add_to_group(grup)
	var cs := CollisionShape2D.new()
	var bentuk := CircleShape2D.new()
	bentuk.radius = 3.0
	cs.shape = bentuk
	b.add_child(cs)
	add_child(b)
	b.global_position = pos
	return b

func _perabot(pos: Vector2) -> Node2D:
	var p := Node2D.new()
	p.add_to_group("Furniture")
	var cs := CollisionShape2D.new()
	var bentuk := CircleShape2D.new()
	bentuk.radius = 4.0
	cs.shape = bentuk
	p.add_child(cs)
	add_child(p)
	p.global_position = pos
	return p

func _cari_sel_batu(grid: Node) -> Variant:
	for gy in range(-20, 21):
		for gx in range(-20, 21):
			var t := Vector2i(gx, gy)
			var c: Vector2 = grid.tengah_sel(t)
			var dalam: bool = grid._dalam_asteroid(c)
			var batu: bool = grid._dalam_batu(c)
			if batu and not dalam:
				return t
	return null

func _uji_asteroid(tag: String) -> void:
	var bot := Node2D.new()
	bot.add_to_group("BotPemain")
	add_child(bot)
	var bg := BuildGridPalsu.new()
	bg.name = "BuildGrid"
	bg.add_to_group("BuildGrid")
	var lantai: Array[Vector2i] = [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0),
		Vector2i(0, 1), Vector2i(2, 1), Vector2i(2, 2),
	]
	for t in lantai:
		bg._tile[t] = 0
	add_child(bg)
	var ast := ASTEROID_SCENE.instantiate()
	add_child(ast)
	await _tunggu(120)

	_semak(ast.has_method("grid_navigasi") and ast.call("grid_navigasi") != null,
		"%s1: asteroid membina GridNavigasi" % tag)
	var grid: Node = ast.call("grid_navigasi")
	_semak(grid != null and grid.is_in_group("GridNavigasi") and grid.name == "GridNavigasi",
		"%s2: grid dalam group GridNavigasi" % tag)
	_semak(is_equal_approx(float(grid.get("SEL")), 16.0),
		"%s3: saiz sel grid 16px" % tag)
	_semak(grid.sel_untuk(Vector2(0, 0)) == Vector2i(0, 0)
		and grid.sel_untuk(Vector2(15.9, 15.9)) == Vector2i(0, 0)
		and grid.sel_untuk(Vector2(-0.1, -0.1)) == Vector2i(-1, -1)
		and grid.tengah_sel(Vector2i(0, 0)).is_equal_approx(Vector2(8, 8))
		and grid.tengah_sel(Vector2i(-1, -1)).is_equal_approx(Vector2(-8, -8)),
		"%s4: origin dan pusat sel sejajar dunia (16px)" % tag)

	# Sel lantai asas boleh lalu, API A* wujud.
	var sel0 := Vector2i(0, 0)
	var sel_tuju := Vector2i(2, 2)
	_semak(grid.boleh_dilalui_sel(sel0) and not grid.tersekat_sel(sel0)
		and grid.semak_sel(sel0).get("sebab", "?") == "",
		"%s5: sel lantai boleh dilalui (sebab kosong)" % tag)
	var laluan: PackedVector2Array = grid.cari_laluan(grid.tengah_sel(sel0), grid.tengah_sel(sel_tuju))
	_semak(laluan.size() > 0, "%s6: cari_laluan berjaya dari (0,0) ke (2,2) (%d titik)" % [tag, laluan.size()])
	var dekat_batu = _cari_sel_batu(grid)
	_semak(dekat_batu != null
		and grid.semak_sel(dekat_batu).get("sebab", "") == "batu_asteroid"
		and grid.tersekat_sel(dekat_batu),
		"%s7: sel batu asteroid tersekat (sebab batu_asteroid)" % tag)
	_semak(not grid.tersekat_titik(Vector2(400, 400))
		and not grid.boleh_dilalui(Vector2(400, 400)),
		"%s8: titik di luar batu bebas tetapi bukan kawasan boleh lalu" % tag)

	# Dinding -> halangan; buang dinding -> tiada floor; bina floor -> boleh lalu.
	var versi0: int = grid.versi_dinamik()
	bg._tile[Vector2i(1, 0)] = 1
	grid.tanda_kotor()
	await _tunggu(60)
	var sem_wall: Dictionary = grid.semak_sel(Vector2i(1, 0))
	_semak(not sem_wall.get("boleh_dilalui", true) and sem_wall.get("sebab", "") == "dinding"
		and grid.tersekat_titik(grid.tengah_sel(Vector2i(1, 0)))
		and grid.versi_dinamik() > versi0,
		"%s9: dinding yang dibina jadi halangan dan naikkan versi" % tag)
	bg._tile.erase(Vector2i(1, 0))
	grid.tanda_kotor()
	await _tunggu(60)
	var sem_erase: Dictionary = grid.semak_sel(Vector2i(1, 0))
	_semak(not sem_erase.get("boleh_dilalui", true)
		and sem_erase.get("sebab", "") == "tiada_floor",
		"%s10: struktur dibuang kemas kini sel kepada tiada_floor" % tag)
	var versi2: int = grid.versi_dinamik()
	bg._tile[Vector2i(1, 0)] = 0
	grid.tanda_kotor()
	await _tunggu(60)
	_semak(grid.boleh_dilalui_sel(Vector2i(1, 0)) and grid.versi_dinamik() > versi2,
		"%s11: lantai dibina semula boleh dilalui dan naikkan versi" % tag)

	# Halangan dinamik: pemain lain, pemain tempatan, mob, perabot.
	var sel_p := Vector2i(0, 1)
	var p_lain := _badan(self, 1, grid.tengah_sel(sel_p), "Player")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var sem_p: Dictionary = grid.semak_sel(sel_p)
	_semak(not sem_p.get("boleh_dilalui", true) and sem_p.get("sebab", "") == "dinamik"
		and grid.tersekat_titik(grid.tengah_sel(sel_p)),
		"%s12: pemain lain jadi halangan dinamik" % tag)
	p_lain.queue_free()
	await _tunggu(80)

	var sel_l := Vector2i(0, 1)
	var p_lokal := _badan(self, 1, grid.tengah_sel(sel_l), "Player")
	p_lokal.set_meta("local", true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_semak(grid.boleh_dilalui_sel(sel_l),
		"%s13: pemain tempatan tidak menyekat dirinya (bot boleh bergerak)" % tag)
	p_lokal.queue_free()
	await _tunggu(80)

	var sel_m := Vector2i(2, 1)
	var mob := _badan(self, 128, grid.tengah_sel(sel_m), "mob")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_semak(grid.semak_sel(sel_m).get("sebab", "") == "dinamik"
		and not grid.boleh_dilalui_sel(sel_m),
		"%s14: mob jadi halangan dinamik" % tag)
	mob.queue_free()
	await _tunggu(80)

	var sel_f := Vector2i(2, 0)
	var perabot := _perabot(grid.tengah_sel(sel_f))
	await _tunggu(80)
	_semak(grid.semak_sel(sel_f).get("sebab", "") == "perabot"
		and not grid.boleh_dilalui_sel(sel_f),
		"%s15: perabot jadi halangan" % tag)
	perabot.queue_free()
	await _tunggu(80)
	_semak(grid.boleh_dilalui_sel(sel_f),
		"%s16: buang perabot pulihkan sel boleh lalu" % tag)

	ast.queue_free()
	bg.queue_free()
	bot.queue_free()
	await _tunggu(80)

func _perabot_trigger_besar(pos: Vector2, rot: float) -> StaticBody2D:
	var p := StaticBody2D.new()
	p.add_to_group("Furniture")
	p.collision_layer = 3
	p.collision_mask = 0
	# Body 4x4 (64x64) dengan offset dan putaran; AABB dunia kekal 0..64.
	var cs := CollisionShape2D.new()
	var body_shape := RectangleShape2D.new()
	body_shape.size = Vector2(64.0, 64.0)
	cs.shape = body_shape
	cs.position = Vector2(-16.0, 0.0)
	p.add_child(cs)
	# Trigger Area2D lebih besar daripada body (112x112).
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 0
	area.set_meta("kawasan_trigger", true)
	var trig := CollisionShape2D.new()
	var trig_shape := RectangleShape2D.new()
	trig_shape.size = Vector2(112.0, 112.0)
	trig.shape = trig_shape
	area.add_child(trig)
	p.add_child(area)
	# Shape trigger terus dengan meta kawasan_trigger mesti diabaikan.
	var meta_trig := CollisionShape2D.new()
	var meta_shape := RectangleShape2D.new()
	meta_shape.size = Vector2(96.0, 96.0)
	meta_trig.shape = meta_shape
	meta_trig.set_meta("kawasan_trigger", true)
	p.add_child(meta_trig)
	# Shape disabled juga mesti diabaikan.
	var off_cs := CollisionShape2D.new()
	var off_shape := RectangleShape2D.new()
	off_shape.size = Vector2(128.0, 128.0)
	off_cs.shape = off_shape
	off_cs.disabled = true
	p.add_child(off_cs)
	add_child(p)
	p.global_position = pos
	p.rotation = rot
	return p

func _uji_perabot_trigger_besar(tag: String) -> void:
	var bot := Node2D.new()
	bot.add_to_group("BotPemain")
	bot.name = "BotUjiTrigger"
	add_child(bot)
	var bg := BuildGridPalsu.new()
	bg.name = "BuildGrid"
	bg.add_to_group("BuildGrid")
	for y in range(-1, 5):
		for x in range(-1, 5):
			bg._tile[Vector2i(x, y)] = 0
	add_child(bg)
	var ast := ASTEROID_SCENE.instantiate()
	ast.name = "AsteroidUjiTrigger"
	add_child(ast)
	await _tunggu(120)
	var grid: Node = ast.call("grid_navigasi")
	var perabot := _perabot_trigger_besar(Vector2(32.0, 48.0), PI * 0.5)
	await _tunggu(80)
	grid.tanda_kotor()
	grid.versi_dinamik()
	var set_perabot: Dictionary = grid.get("_perabot")
	var body_4x4_ok := true
	for y in range(0, 4):
		for x in range(0, 4):
			if str(grid.semak_sel(Vector2i(x, y)).get("sebab", "")) != "perabot":
				body_4x4_ok = false
	_semak(body_4x4_ok and set_perabot.size() == 16,
		"%sT1: perabot 4x4 + trigger 112x112 hanya sekat 16 sel body (%d sel)" % [tag, set_perabot.size()])
	var tiada_luar := true
	for t in set_perabot:
		if not (t is Vector2i) or (t as Vector2i).x < 0 or (t as Vector2i).x > 3 \
				or (t as Vector2i).y < 0 or (t as Vector2i).y > 3:
			tiada_luar = false
	_semak(tiada_luar, "%sT2: tiada sel luar body ditanda oleh trigger besar" % tag)
	var depan_ok: bool = grid.boleh_dilalui_sel(Vector2i(-1, 1)) \
		and grid.boleh_dilalui_sel(Vector2i(4, 1)) \
		and grid.boleh_dilalui_sel(Vector2i(4, 2)) \
		and grid.boleh_dilalui_sel(Vector2i(0, -1)) \
		and grid.boleh_dilalui_sel(Vector2i(0, 4))
	_semak(depan_ok,
		"%sT3: sel kosong bersebelahan dan depan perabot masih boleh dilalui" % tag)
	var laluan: PackedVector2Array = grid.cari_laluan(
		grid.tengah_sel(Vector2i(-1, 1)), grid.tengah_sel(Vector2i(4, 1)))
	var selamat := not laluan.is_empty()
	for q in laluan:
		if set_perabot.has(grid.sel_untuk(q as Vector2)):
			selamat = false
	_semak(selamat, "%sT4: path bot melalui ruang kosong mengelak perabot berjaya (%d titik)" % [tag, laluan.size()])
	perabot.queue_free()
	ast.queue_free()
	bg.queue_free()
	bot.queue_free()
	await _tunggu(80)

func _uji_ant(tag: String) -> void:
	var ibu := AntPalsu.new()
	add_child(ibu)
	var hiasan := Node2D.new()
	hiasan.name = "HiasanKoloniAnt"
	ibu.add_child(hiasan)
	var sp := Sprite2D.new()
	sp.position = Vector2(8, 8)
	sp.set_meta("jejari_halangan", 4.0)
	hiasan.add_child(sp)
	var grid := GRID_ANT.new()
	grid.name = "GridNavigasi"
	ibu.add_child(grid)
	await _tunggu(80)
	_semak(grid.is_in_group("GridNavigasi") and is_equal_approx(float(grid.get("SEL")), 16.0),
		"%sA1: grid Ant masih 16px dan dalam group GridNavigasi" % tag)
	_semak(grid.tersekat_titik(Vector2(8, 8)) and not grid.boleh_dilalui(Vector2(8, 8)),
		"%sA2: hiasan Ant masih menyekat sel" % tag)
	_semak(grid.boleh_dilalui(Vector2(-24, -24))
		and grid.cari_laluan(Vector2(-24, -24), Vector2(24, 24)).size() > 0,
		"%sA3: laluan Ant masih berfungsi (tiada regresi)" % tag)
	ibu.queue_free()
	await _tunggu(60)

func _jalan() -> void:
	get_window().size = Vector2i(1280, 720)
	await _tunggu(40)
	if MODE == "mp":
		NetworkManager.aktif = true
	await _uji_asteroid("MP" if MODE == "mp" else "SP")
	await _uji_perabot_trigger_besar("MP" if MODE == "mp" else "SP")
	await _uji_ant("MP" if MODE == "mp" else "SP")
	if MODE == "mp":
		NetworkManager.aktif = false
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
