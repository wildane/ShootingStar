extends Node2D

## Ujian regresi grid navigasi asteroid guna susun atur sebenar base/asteroid:
## - Tile lantai/dinding/pintu sebenar (grid_binaan.json) + Asteroid(-260,380).
## - Perabot pemain sebenar (28 solar, Storage, Inverter, Charging, Smelter,
##   Kitchen, Fabricator) pada posisi sebenar.
## - Perabot neutral sebenar (Doorway, Charging/Smelter/Fabricator/Kitchen
##   Neutral, PowerInverterNeutral, 3 SolarPanelNeutral) pada posisi level_3.
## Semakan:
## - Sel perabot hanya sel body sebenar (trigger Area2D diabaikan).
## - Lantai kosong dan sel sebelah perabot boleh dilalui.
## - Dinding, pintu dan batu asteroid kekal ditanda dengan betul.
## - Debug grid bot: hanya sel body perabot ditanda "6" (merah); lantai kosong
##   tidak merah.

const AST_SCENE := preload("res://scene/asteroid/Asteroid.tscn")
const BG_SCRIPT := preload("res://scene/level_3/build_system/BuildGrid.gd")
const SOLAR := preload("res://scene/level_3/build_system/SolarModule/SolarModuleActual.tscn")
const STORAGE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const SMELTER := preload("res://scene/level_3/build_system/smelter/Smelter_Actual.tscn")
const KITCHEN := preload("res://scene/level_3/build_system/kitchen_table/KitchenTable_Actual.tscn")
const FABRICATOR := preload("res://scene/level_3/build_system/fabricator/Fabricator_Actual.tscn")
const CHARGING := preload("res://scene/level_3/build_system/ChargingStation/ChargingStationActual.tscn")
const INVERTER := preload("res://scene/level_3/build_system/PowerInverter/PowerInverterActual.tscn")
const NEUT_INV := preload("res://scene/level_3/build_system/neutral/PowerInverterNeutral.tscn")
const NEUT_SOLAR := preload("res://scene/level_3/build_system/neutral/SolarPanelNeutral.tscn")
const NEUT_SMELTER := preload("res://scene/level_3/build_system/neutral/smelter_neutral.gd")
const NEUT_CHARGING := preload("res://scene/level_3/build_system/neutral/charging_station_neutral.gd")
const NEUT_FAB := preload("res://scene/level_3/build_system/neutral/fabricator_neutral.gd")
const NEUT_KITCHEN := preload("res://scene/level_3/build_system/neutral/kitchen_neutral.gd")
const DOORWAY := preload("res://scene/level_3/build_system/doorway/Doorway_Actual.tscn")
const BOT_MAIN := preload("res://bot/bot_main.gd")

const SEL := 16.0
const KELOMPOK := [
	"Furniture", "PerabotNeutral", "Pintu", "SolarModule", "PowerInverter",
	"SpaceFactory", "Kitchen", "Smelter", "Relau", "StesenCas",
	"ResearchTable", "Turret", "Storage",
]
const TILES := [Vector3i(-24, 25, 1), Vector3i(-24, 26, 1), Vector3i(-24, 27, 1), Vector3i(-24, 28, 1), Vector3i(-23, 19, 1), Vector3i(-23, 20, 1), Vector3i(-23, 21, 1), Vector3i(-23, 22, 1), Vector3i(-23, 23, 1), Vector3i(-23, 24, 1), Vector3i(-23, 25, 1), Vector3i(-23, 28, 1), Vector3i(-23, 29, 1), Vector3i(-22, 18, 1), Vector3i(-22, 19, 1), Vector3i(-22, 29, 1), Vector3i(-22, 30, 1), Vector3i(-21, 17, 1), Vector3i(-21, 18, 1), Vector3i(-21, 30, 1), Vector3i(-20, 16, 1), Vector3i(-20, 17, 1), Vector3i(-20, 30, 1), Vector3i(-19, 16, 1), Vector3i(-19, 17, 0), Vector3i(-19, 30, 1), Vector3i(-18, 16, 1), Vector3i(-18, 17, 0), Vector3i(-18, 30, 1), Vector3i(-17, 16, 1), Vector3i(-17, 17, 0), Vector3i(-17, 18, 0), Vector3i(-17, 19, 0), Vector3i(-17, 20, 0), Vector3i(-17, 21, 0), Vector3i(-17, 22, 0), Vector3i(-17, 23, 0), Vector3i(-17, 24, 0), Vector3i(-17, 25, 0), Vector3i(-17, 26, 0), Vector3i(-17, 27, 0), Vector3i(-17, 28, 0), Vector3i(-17, 29, 0), Vector3i(-17, 30, 1), Vector3i(-16, 16, 1), Vector3i(-16, 17, 0), Vector3i(-16, 18, 0), Vector3i(-16, 19, 0), Vector3i(-16, 20, 0), Vector3i(-16, 21, 0), Vector3i(-16, 22, 0), Vector3i(-16, 23, 0), Vector3i(-16, 24, 0), Vector3i(-16, 25, 0), Vector3i(-16, 26, 0), Vector3i(-16, 27, 0), Vector3i(-16, 28, 0), Vector3i(-16, 29, 0), Vector3i(-16, 30, 1), Vector3i(-15, 16, 1), Vector3i(-15, 17, 0), Vector3i(-15, 18, 0), Vector3i(-15, 19, 0), Vector3i(-15, 20, 0), Vector3i(-15, 21, 0), Vector3i(-15, 22, 0), Vector3i(-15, 23, 0), Vector3i(-15, 24, 0), Vector3i(-15, 25, 0), Vector3i(-15, 26, 0), Vector3i(-15, 27, 0), Vector3i(-15, 28, 0), Vector3i(-15, 29, 0), Vector3i(-15, 30, 1), Vector3i(-14, 16, 1), Vector3i(-14, 17, 1), Vector3i(-14, 18, 0), Vector3i(-14, 19, 0), Vector3i(-14, 20, 0), Vector3i(-14, 21, 0), Vector3i(-14, 22, 0), Vector3i(-14, 23, 0), Vector3i(-14, 24, 0), Vector3i(-14, 25, 0), Vector3i(-14, 26, 0), Vector3i(-14, 27, 0), Vector3i(-14, 28, 0), Vector3i(-14, 29, 1), Vector3i(-14, 30, 1), Vector3i(-13, 17, 1), Vector3i(-13, 18, 1), Vector3i(-13, 19, 1), Vector3i(-13, 20, 0), Vector3i(-13, 21, 0), Vector3i(-13, 22, 0), Vector3i(-13, 23, 0), Vector3i(-13, 24, 0), Vector3i(-13, 25, 0), Vector3i(-13, 26, 0), Vector3i(-13, 27, 0), Vector3i(-13, 28, 1), Vector3i(-13, 29, 1), Vector3i(-12, 19, 1), Vector3i(-12, 20, 1), Vector3i(-12, 21, 0), Vector3i(-12, 22, 0), Vector3i(-12, 23, 0), Vector3i(-12, 24, 0), Vector3i(-12, 25, 0), Vector3i(-12, 26, 0), Vector3i(-12, 27, 0), Vector3i(-12, 28, 1), Vector3i(-11, 20, 1), Vector3i(-11, 21, 1), Vector3i(-11, 22, 1), Vector3i(-11, 23, 0), Vector3i(-11, 24, 0), Vector3i(-11, 25, 0), Vector3i(-11, 26, 0), Vector3i(-11, 27, 1), Vector3i(-11, 28, 1), Vector3i(-10, 22, 1), Vector3i(-10, 23, 0), Vector3i(-10, 24, 0), Vector3i(-10, 25, 0), Vector3i(-10, 26, 1), Vector3i(-10, 27, 1), Vector3i(-9, 22, 1), Vector3i(-9, 23, 1), Vector3i(-9, 24, 2), Vector3i(-9, 25, 1), Vector3i(-9, 26, 1)]
const SOLAR_POS := [Vector2i(-328, 352), Vector2i(-296, 368), Vector2i(-296, 336), Vector2i(-312, 304), Vector2i(-296, 304), Vector2i(-312, 336), Vector2i(-328, 320), Vector2i(-344, 336), Vector2i(-344, 368), Vector2i(-312, 368), Vector2i(-328, 384), Vector2i(-344, 400), Vector2i(-328, 416), Vector2i(-344, 432), Vector2i(-280, 304), Vector2i(-280, 336), Vector2i(-280, 368), Vector2i(-280, 400), Vector2i(-296, 400), Vector2i(-312, 400), Vector2i(-328, 448), Vector2i(-280, 432), Vector2i(-312, 432), Vector2i(-296, 432), Vector2i(-312, 464), Vector2i(-296, 464), Vector2i(-280, 464), Vector2i(-360, 432)]

## Sel lantai kosong yang dahulu tersilap ditanda merah oleh trigger besar.
const SEL_KOSONG_BEKAS_MERAH := [
	Vector2i(-19, 17), Vector2i(-18, 17), Vector2i(-17, 18), Vector2i(-17, 19),
	Vector2i(-15, 20), Vector2i(-16, 22), Vector2i(-17, 24), Vector2i(-14, 25),
	Vector2i(-16, 27), Vector2i(-13, 23), Vector2i(-12, 23), Vector2i(-11, 23),
	Vector2i(-10, 23), Vector2i(-10, 24), Vector2i(-10, 25),
]
## Sel lantai yang benar-benar bertindih body perabot sebenar (20 sel).
const SEL_PERABOT_BENAR := [
	Vector2i(-16, 17), Vector2i(-15, 17), Vector2i(-16, 18), Vector2i(-15, 18),
	Vector2i(-17, 20), Vector2i(-16, 20), Vector2i(-17, 21), Vector2i(-16, 21),
	Vector2i(-17, 22), Vector2i(-17, 23), Vector2i(-12, 21), Vector2i(-12, 22),
	Vector2i(-13, 26), Vector2i(-12, 26), Vector2i(-13, 27), Vector2i(-12, 27),
	Vector2i(-16, 28), Vector2i(-15, 28), Vector2i(-16, 29), Vector2i(-15, 29),
]

var lulus: bool = true
var _gagal: int = 0

func _ready() -> void:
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

func _tambah(induk: Node, scene: PackedScene, pos: Vector2, nama: String, skrip: Script = null) -> Node2D:
	var n := scene.instantiate() as Node2D
	n.name = nama
	if skrip != null:
		n.set_script(skrip)
	induk.add_child(n)
	n.global_position = pos
	return n

## AABB body sahaja versi ujian (Area2D trigger diabaikan).
func _aabb_body(nod: Node, acc: Array) -> void:
	if nod is Area2D or nod.has_meta("kawasan_trigger"):
		return
	if nod is CollisionShape2D:
		var cs := nod as CollisionShape2D
		if not cs.disabled and cs.shape != null:
			var r: Rect2 = cs.shape.get_rect()
			for sudut in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
				var wp: Vector2 = cs.global_transform * sudut
				if wp.x < acc[0].x: acc[0].x = wp.x
				if wp.y < acc[0].y: acc[0].y = wp.y
				if wp.x > acc[1].x: acc[1].x = wp.x
				if wp.y > acc[1].y: acc[1].y = wp.y
				acc[2] = true
	for a in nod.get_children():
		_aabb_body(a, acc)

func _aabb_body_nod(nod: Node) -> Rect2:
	var acc: Array = [Vector2(INF, INF), Vector2(-INF, -INF), false]
	_aabb_body(nod, acc)
	if not bool(acc[2]):
		return Rect2()
	return Rect2(acc[0], acc[1] - acc[0])

func _sel_dari_aabb(aabb: Rect2, grid: Node) -> Array:
	var hasil: Array = []
	var x0 := int(floor(aabb.position.x / SEL))
	var x1 := int(floor(aabb.end.x / SEL))
	var y0 := int(floor(aabb.position.y / SEL))
	var y1 := int(floor(aabb.end.y / SEL))
	for gy in range(y0, y1 + 1):
		for gx in range(x0, x1 + 1):
			var t := Vector2i(gx, gy)
			var sel_rect := Rect2(Vector2(t) * SEL, Vector2(SEL, SEL))
			if sel_rect.intersects(aabb) and bool(grid.call("_dalam_asteroid", grid.call("tengah_sel", t))):
				hasil.append(t)
	return hasil

func _kod_debug(sebab: String) -> String:
	match sebab:
		"": return "0"
		"batu_asteroid": return "1"
		"dinding": return "2"
		"pintu": return "3"
		"tiada_floor": return "4"
		"dinamik": return "5"
		"luar_asteroid": return "."
	return "6"

func _jalan() -> void:
	get_window().size = Vector2i(1280, 720)
	await _tunggu(40)
	var bot := Node2D.new()
	bot.name = "BotPemainUji"
	bot.add_to_group("BotPemain")
	add_child(bot)
	var bg = BG_SCRIPT.new()
	bg.name = "BuildGrid"
	add_child(bg)
	for t in TILES:
		bg._tile[Vector2i(t.x, t.y)] = t.z
	var ast := AST_SCENE.instantiate() as Node2D
	ast.name = "Asteroid"
	ast.position = Vector2(-260, 380)
	add_child(ast)
	await _tunggu(60)
	var induk := Node2D.new()
	induk.name = "Y_Sort_Container"
	add_child(induk)
	var list: Array = []
	for i in range(SOLAR_POS.size()):
		var sp: Vector2i = SOLAR_POS[i]
		list.append(_tambah(induk, SOLAR, Vector2(sp), "Solar%d" % i))
	list.append(_tambah(induk, STORAGE, Vector2(-256, 336), "Storage"))
	list.append(_tambah(induk, INVERTER, Vector2(-264, 368), "Inverter"))
	list.append(_tambah(induk, CHARGING, Vector2(-184, 352), "Charging"))
	list.append(_tambah(induk, SMELTER, Vector2(-240, 464), "Smelter"))
	list.append(_tambah(induk, KITCHEN, Vector2(-240, 288), "Kitchen"))
	list.append(_tambah(induk, FABRICATOR, Vector2(-192, 432), "Fabricator"))
	# Perabot neutral mengikut susun atur sebenar level_3.
	var neutral: Array = []
	neutral.append(_tambah(induk, DOORWAY, Vector2(141, 186), "Doorway"))
	neutral.append(_tambah(induk, CHARGING, Vector2(180, 200), "ChargingStationNeutral", NEUT_CHARGING))
	neutral.append(_tambah(induk, SMELTER, Vector2(98, 240), "SmelterNeutral", NEUT_SMELTER))
	neutral.append(_tambah(induk, FABRICATOR, Vector2(184, 252), "FabricatorNeutral", NEUT_FAB))
	neutral.append(_tambah(induk, KITCHEN, Vector2(100, 208), "KitchenNeutral", NEUT_KITCHEN))
	neutral.append(_tambah(induk, NEUT_INV, Vector2(100, 334), "PowerInverterNeutral"))
	neutral.append(_tambah(induk, NEUT_SOLAR, Vector2(194, 336), "SolarPanelNeutral1"))
	neutral.append(_tambah(induk, NEUT_SOLAR, Vector2(216, 336), "SolarPanelNeutral2"))
	neutral.append(_tambah(induk, NEUT_SOLAR, Vector2(238, 336), "SolarPanelNeutral3"))
	await _tunggu(120)
	var grid: Node = ast.call("grid_navigasi")
	_semak(grid != null, "S0: Asteroid membina GridNavigasi")
	grid.tanda_kotor()
	grid.versi_dinamik()
	await _tunggu(60)

	# 1) Sel perabot = body sebenar sahaja (trigger diabaikan).
	var peta: Dictionary = grid.get("_perabot")
	var jangka := {}
	var semua_nod: Array = []
	for nama in KELOMPOK:
		for nod in get_tree().get_nodes_in_group(nama):
			if not is_instance_valid(nod) or nod.is_queued_for_deletion():
				continue
			if not semua_nod.has(nod):
				semua_nod.append(nod)
	for nod in semua_nod:
		var aabb: Rect2 = _aabb_body_nod(nod)
		if aabb.size.x <= 0.0 or aabb.size.y <= 0.0:
			continue
		for t in _sel_dari_aabb(aabb, grid):
			jangka[t] = true
	var jangka_sama: bool = jangka.size() == peta.size()
	if jangka_sama:
		for t in jangka.keys():
			if not peta.has(t):
				jangka_sama = false
				break
	_semak(jangka_sama and peta.size() == 76,
		"R1: sel perabot dalam asteroid sama dengan footprint body sebenar (%d sel, jangka %d)" % [peta.size(), jangka.size()])
	_semak(not peta.has(Vector2i(-19, 17)) and not peta.has(Vector2i(-17, 24)) and not peta.has(Vector2i(-10, 25)),
		"R2: sel lantai kosong di sebelah perabot tiada dalam set perabot")
	_semak(peta.has(Vector2i(-17, 20)) and peta.has(Vector2i(-16, 21)) and peta.has(Vector2i(-17, 22))
			and peta.has(Vector2i(-12, 21)) and peta.has(Vector2i(-13, 26)) and peta.has(Vector2i(-16, 28))
			and peta.has(Vector2i(-15, 17)),
		"R3: sel body Storage/Inverter/Charging/Fabricator/Smelter/Kitchen ditanda perabot")

	# 2) Semak sel: hanya 20 sel lantai perabot merah; lantai kosong boleh lalu.
	var bil_perabot := 0
	var bil_kosong := 0
	var bil_dinding := 0
	var bil_pintu := 0
	var bil_batu := 0
	var bil_tiada_floor := 0
	var bil_luar := 0
	var set_perabot: Array = []
	var sebab_lain: Array = []
	for y in range(16, 31):
		for x in range(-23, -8):
			var sem: Dictionary = grid.semak_sel(Vector2i(x, y))
			var sebab := str(sem.get("sebab", "?"))
			match sebab:
				"perabot":
					bil_perabot += 1
					set_perabot.append(Vector2i(x, y))
					if bool(sem.get("boleh_dilalui", true)):
						sebab_lain.append(Vector2i(x, y))
				"":
					bil_kosong += 1
					if not bool(sem.get("boleh_dilalui", false)):
						sebab_lain.append(Vector2i(x, y))
				"dinding": bil_dinding += 1
				"pintu": bil_pintu += 1
				"batu_asteroid": bil_batu += 1
				"tiada_floor": bil_tiada_floor += 1
				"luar_asteroid": bil_luar += 1
				_:
					sebab_lain.append(Vector2i(x, y))
	_semak(bil_perabot == 20 and set_perabot.size() == SEL_PERABOT_BENAR.size(),
		"R4: hanya %d sel lantai perabot ditanda (jangka 20)" % bil_perabot)
	var set_ok := true
	for t in SEL_PERABOT_BENAR:
		if not set_perabot.has(t):
			set_ok = false
	var tiada_lebih := true
	for t in set_perabot:
		if not SEL_PERABOT_BENAR.has(t):
			tiada_lebih = false
	_semak(set_ok and tiada_lebih,
		"R5: set sel perabot sepadan footprint body sebenar (20 sel)")
	_semak(bil_kosong == 54 and bil_luar == 12 and sebab_lain.is_empty(),
		"R6: lantai kosong %d sel boleh lalu, luar asteroid %d, tiada sebab pelik (%d)" % [bil_kosong, bil_luar, sebab_lain.size()])
	_semak(bil_dinding == 53 and bil_pintu == 1 and bil_batu == 26,
		"R7: dinding (%d), pintu (%d), batu asteroid (%d) kekal ditanda" % [bil_dinding, bil_pintu, bil_batu])
	_semak(str(grid.semak_sel(Vector2i(-9, 24)).get("sebab", "")) == "pintu"
			and str(grid.semak_sel(Vector2i(-20, 16)).get("sebab", "")) == "dinding"
			and str(grid.semak_sel(Vector2i(-21, 21)).get("sebab", "")) == "tiada_floor",
		"R8: pintu, dinding dan sel solar tanpa floor kekal dengan sebab betul")
	var kosong_ok := true
	for t in SEL_KOSONG_BEKAS_MERAH:
		var sem2: Dictionary = grid.semak_sel(t)
		if str(sem2.get("sebab", "?")) != "" or not bool(sem2.get("boleh_dilalui", false)):
			kosong_ok = false
	_semak(kosong_ok, "R9: semua sel kosong bekas merah kini boleh dilalui")

	# 3) Perabot neutral: AABB guna body sahaja, bukan trigger besar.
	var body_ok := true
	for nod in neutral:
		var ab_grid: Rect2 = grid.call("_aabb_keseluruhan", nod, true)
		var ab_test: Rect2 = _aabb_body_nod(nod)
		if not ab_grid.is_equal_approx(ab_test):
			body_ok = false
		if not (grid.get("_id_perabot") as Dictionary).has(nod.get_instance_id()):
			body_ok = false
	_semak(body_ok, "R10: AABB perabot neutral sama dengan body sahaja dan dijejak grid")
	var doorway: Node2D = neutral[0]
	var ab_door: Rect2 = grid.call("_aabb_keseluruhan", doorway, true)
	_semak(absf(ab_door.size.x - 20.0) <= 0.01 and absf(ab_door.size.y - 12.5) <= 0.01,
		"R11: trigger Doorway 48x118 diabaikan, body 20x12.5 sahaja (%s)" % str(ab_door.size))

	# 4) Debug grid bot di pos (-93,315): hanya sel body perabot = "6" merah.
	var bm = BOT_MAIN.new()
	bm.name = "BotDebugUji"
	var pemain := Node2D.new()
	pemain.name = "PemainUji"
	add_child(pemain)
	pemain.global_position = Vector2(-93, 315)
	bm._pemain = pemain
	bm._debug_grid_ujian = grid
	var snap: Dictionary = bm._debug_snapshot_grid()
	var rows: Array = snap.get("rows", [])
	var r: int = int(snap.get("r", 0))
	var cx: int = int(snap.get("cx", 0))
	var cy: int = int(snap.get("cy", 0))
	_semak(r == 20 and cx == -6 and cy == 19 and rows.size() == 41,
		"R12: snapshot debug di (-93,315) guna sel tengah (-6,19), r=20")
	var debug_ok := true
	var bil_merah := 0
	var bil_merah_salah := 0
	for y in range(16, 31):
		for x in range(-23, -8):
			var sem3: Dictionary = grid.semak_sel(Vector2i(x, y))
			var jangka_kod := _kod_debug(str(sem3.get("sebab", "")))
			var iy: int = y - (cy - r)
			var ix: int = x - (cx - r)
			var baris := str(rows[iy]) if iy >= 0 and iy < rows.size() else ""
			var kod := baris[ix] if ix >= 0 and ix < baris.length() else "!"
			if kod != jangka_kod:
				debug_ok = false
			if kod == "6":
				bil_merah += 1
				if not SEL_PERABOT_BENAR.has(Vector2i(x, y)):
					bil_merah_salah += 1
	_semak(debug_ok, "R13: kod grid debug sepadan dengan sebab semak_sel")
	_semak(bil_merah == 20 and bil_merah_salah == 0,
		"R14: hanya 20 sel body perabot merah, tiada sel kosong merah (%d/%d)" % [bil_merah, bil_merah_salah])
	var bekas_ok := true
	for t in SEL_KOSONG_BEKAS_MERAH:
		var iy2: int = t.y - (cy - r)
		var ix2: int = t.x - (cx - r)
		if str(rows[iy2])[ix2] != "0":
			bekas_ok = false
	_semak(bekas_ok, "R15: sel lantai kosong bekas merah kini kod 0 (boleh lalu)")
	var warna_ok: bool = bil_merah == 20
	for t in SEL_PERABOT_BENAR:
		var iy3: int = t.y - (cy - r)
		var ix3: int = t.x - (cx - r)
		if str(rows[iy3])[ix3] != "6":
			warna_ok = false
	_semak(warna_ok, "R16: sel body perabot sebenar ditanda kod 6 merah dalam debug grid")

	pemain.queue_free()
	bm.free()
	induk.queue_free()
	ast.queue_free()
	bg.queue_free()
	bot.queue_free()
	await _tunggu(80)
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
