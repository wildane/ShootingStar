extends Node2D

## Ujian regresi GridNavigasi (asteroid + Koloni Ant):
## - Tiada kemas semula bila tiada perubahan (tiada pemasa 50 ms).
## - Perubahan BuildGrid, perabot, hiasan/telur menandakan kotor dan dikemas
##   sekali sebelum permintaan path seterusnya.
## - Tiada pengiraan bila tiada pengguna (asteroid tiada bot).
## - Ramai peminta path serentak tidak mencetuskan lebih satu kemas dinamik.
## - Path bot/semut kekal betul dan masa kemas statik dalam bajet kecil.

const ASTEROID_SCENE := preload("res://scene/asteroid/Asteroid.tscn")
const GRID_ANT := preload("res://scene/biome/koloni_ant/grid_navigasi.gd")
const BAJET_KEMAS_MS: float = 50.0

class BuildGridPalsu extends Node2D:
	signal tile_berubah
	var _tile: Dictionary = {}

	func tukar_tile(g: Vector2i, jenis: int) -> void:
		if jenis < 0:
			_tile.erase(g)
		else:
			_tile[g] = jenis
		tile_berubah.emit()

class AntPalsu extends Node2D:
	var _poligon_dalam: PackedVector2Array = PackedVector2Array([
		Vector2(-160, -160), Vector2(160, -160), Vector2(160, 160), Vector2(-160, 160)
	])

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

func _di_hiasan(nod: Node) -> bool:
	var n := nod
	while n != null:
		if n.name == "HiasanKoloniAnt" or n.name == "TelurSemut":
			return true
		n = n.get_parent()
	return false

func _uji_asteroid() -> void:
	# 1) Tanpa bot: tiada pengiraan walaupun grid wujud dan API ditanya.
	var bg := BuildGridPalsu.new()
	bg.name = "BuildGrid"
	bg.add_to_group("BuildGrid")
	for t in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(2, 2)]:
		bg._tile[t] = 0
	add_child(bg)
	var ast := ASTEROID_SCENE.instantiate()
	add_child(ast)
	await _tunggu(120)
	var grid: Node = ast.call("grid_navigasi")
	grid.versi_dinamik()
	await _tunggu(80)
	_semak(int(grid.get("bil_bina_ulang")) == 0 and int(grid.get("bil_kemas_dinamik")) == 0,
		"A1: asteroid tanpa bot tidak mengira grid langsung")

	# 2) Ada bot: bina awal sekali, kemudian tiada kemas tanpa perubahan.
	var bot := Node2D.new()
	bot.add_to_group("BotPemain")
	add_child(bot)
	var b0: int = int(grid.get("bil_bina_ulang"))
	grid.versi_dinamik()
	_semak(int(grid.get("bil_bina_ulang")) == b0 + 1, "A2: bot hadir -> grid dibina sekali")
	var b1: int = int(grid.get("bil_bina_ulang"))
	for i in range(6):
		grid.versi_dinamik()
		grid.cari_laluan(grid.tengah_sel(Vector2i(0, 0)), grid.tengah_sel(Vector2i(2, 2)))
		await get_tree().process_frame
	_semak(int(grid.get("bil_bina_ulang")) == b1,
		"A3: tiada perubahan -> grid statik tidak dikemas semula selepas beberapa bingkai")

	# 3) Isyarat BuildGrid (dinding dibina/dirobohkan) -> satu kemas setiap perubahan.
	bg.tukar_tile(Vector2i(1, 0), 1)
	var b2: int = int(grid.get("bil_bina_ulang"))
	var v2: int = grid.versi_dinamik()
	var laluan_dinding: PackedVector2Array = grid.cari_laluan(grid.tengah_sel(Vector2i(0, 0)), grid.tengah_sel(Vector2i(2, 0)))
	var langgar := false
	for p in laluan_dinding:
		if p.distance_to(grid.tengah_sel(Vector2i(1, 0))) < 2.0:
			langgar = true
	_semak(int(grid.get("bil_bina_ulang")) == b2 + 1
		and grid.semak_sel(Vector2i(1, 0)).get("sebab", "") == "dinding"
		and laluan_dinding.size() > 0 and not langgar,
		"A4: isyarat BuildGrid -> dinding dikemas sekali dan path bot mengelak")
	bg.tukar_tile(Vector2i(1, 0), 0)
	var b3: int = int(grid.get("bil_bina_ulang"))
	grid.versi_dinamik()
	_semak(int(grid.get("bil_bina_ulang")) == b3 + 1 and grid.versi_dinamik() > v2
		and grid.boleh_dilalui_sel(Vector2i(1, 0)),
		"A5: dinding dibuang, lantai baharu -> dikemas sekali dan sel pulih")

	# 4) Perabot masuk/keluar menandakan kotor melalui pemerhati pokok.
	var sel_f := Vector2i(2, 0)
	var p := _perabot(grid.tengah_sel(sel_f))
	await get_tree().process_frame
	await get_tree().process_frame
	var b4: int = int(grid.get("bil_bina_ulang"))
	_semak(grid.semak_sel(sel_f).get("sebab", "") == "perabot"
		and int(grid.get("bil_bina_ulang")) == b4 + 1,
		"A6: perabot baharu menandakan kotor dan dikemas sekali")
	p.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	var b5: int = int(grid.get("bil_bina_ulang"))
	_semak(grid.boleh_dilalui_sel(sel_f) and int(grid.get("bil_bina_ulang")) == b5 + 1,
		"A7: perabot dibuang menandakan kotor dan sel pulih")

	# 5) Ramai permintaan path serentak -> paling banyak satu kemas dinamik.
	var badan := _badan(grid.tengah_sel(Vector2i(1, 0)), "mob")
	await get_tree().physics_frame
	await get_tree().physics_frame
	await _tunggu(60)
	var d0: int = int(grid.get("bil_kemas_dinamik"))
	for i in range(8):
		grid.cari_laluan(grid.tengah_sel(Vector2i(0, 0)), grid.tengah_sel(Vector2i(2, 2)))
		grid.tersekat_titik(grid.tengah_sel(Vector2i(1, 0)))
	_semak(int(grid.get("bil_kemas_dinamik")) - d0 <= 1
		and not grid.boleh_dilalui_sel(Vector2i(1, 0)),
		"A8: 8 permintaan serentak -> <= 1 kemas dinamik dan halangan dikesan")
	badan.queue_free()
	await get_tree().process_frame

	# 6) Bajet masa kemas statik asteroid.
	grid.tanda_kotor()
	var mula: int = Time.get_ticks_usec()
	grid.versi_dinamik()
	var ms: float = float(Time.get_ticks_usec() - mula) / 1000.0
	_semak(ms <= BAJET_KEMAS_MS, "A9: masa kemas statik asteroid %.2f ms <= %.0f ms" % [ms, BAJET_KEMAS_MS])

	ast.queue_free()
	bg.queue_free()
	bot.queue_free()
	await _tunggu(60)

func _uji_ant() -> void:
	var ibu := AntPalsu.new()
	add_child(ibu)
	var hiasan := Node2D.new()
	hiasan.name = "HiasanKoloniAnt"
	ibu.add_child(hiasan)
	var akar := Sprite2D.new()
	akar.name = "Akar01"
	akar.position = Vector2(32, 32)
	akar.set_meta("jejari_halangan", 8.0)
	hiasan.add_child(akar)
	var telur := Node2D.new()
	telur.name = "TelurSemut"
	ibu.add_child(telur)
	var grid := GRID_ANT.new()
	grid.name = "GridNavigasi"
	ibu.add_child(grid)
	await _tunggu(30)
	_semak(grid.tersekat_titik(Vector2(32, 32)) and not grid.boleh_dilalui(Vector2(32, 32)),
		"B1: hiasan awal menyekat grid Ant")
	var b0: int = int(grid.get("bil_bina_statik"))
	for i in range(4):
		grid.versi_dinamik()
		grid.cari_laluan(Vector2(-80, -80), Vector2(80, 80))
		await get_tree().process_frame
	_semak(int(grid.get("bil_bina_statik")) == b0,
		"B2: tiada perubahan hiasan/telur -> grid Ant tidak dikemas semula")

	# Tambah telur baharu -> isyarat kotor melalui pemerhati pokok, path mengelak.
	var telur2 := Sprite2D.new()
	telur2.name = "Telur02"
	telur2.position = Vector2(-48, 0)
	telur2.set_meta("jejari_halangan", 6.0)
	telur.add_child(telur2)
	await get_tree().process_frame
	await get_tree().process_frame
	var v0: int = grid.versi_dinamik()
	_semak(int(grid.get("bil_bina_statik")) == b0 + 1 and grid.tersekat_titik(Vector2(-48, 0)),
		"B3: telur baharu menandakan kotor dan dikemas sekali")
	var laluan: PackedVector2Array = grid.cari_laluan(Vector2(-80, 80), Vector2(80, 80))
	_semak(laluan.size() > 0, "B4: path semut/bot masih berfungsi selepas telur berubah")
	# Tolak hiasan dan tanda kotor manual (perubahan transform hiasan).
	akar.position = Vector2(-96, 48)
	grid.tanda_kotor()
	grid.versi_dinamik()
	_semak(grid.versi_dinamik() > v0 and grid.tersekat_titik(Vector2(-96, 48)),
		"B5: perubahan hiasan ditanda kotor dan dikemas")
	# Ramai semut minta path serentak -> satu kemas dinamik.
	await _tunggu(300)
	var d0: int = int(grid.get("bil_kemas_dinamik"))
	for i in range(8):
		grid.cari_laluan(Vector2(-100, -100), Vector2(100, 100))
	_semak(int(grid.get("bil_kemas_dinamik")) - d0 <= 1,
		"B6: 8 path semut serentak -> <= 1 kemas dinamik")
	# Bajet masa kemas statik pulau (15k sel).
	grid.tanda_kotor()
	var mula: int = Time.get_ticks_usec()
	grid.versi_dinamik()
	var ms: float = float(Time.get_ticks_usec() - mula) / 1000.0
	_semak(ms <= BAJET_KEMAS_MS, "B7: masa kemas statik Ant %.2f ms <= %.0f ms" % [ms, BAJET_KEMAS_MS])
	ibu.queue_free()
	await _tunggu(40)

func _jalan() -> void:
	await _uji_asteroid()
	await _uji_ant()
	print("LULUS=%s" % str(lulus))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
