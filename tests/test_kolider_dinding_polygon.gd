extends Node2D

## Ujian headless: kolider dinding guna polygon inner/outer wall ikut sambungan
## autotile, bukan RectangleShape2D penuh. Data tile/save tidak berubah.

const GRID := preload("res://scene/level_3/build_system/BuildGrid.gd")
const TEKSTUR_DINDING := preload("res://scene/level_3/build_system/tile_wall_atlas.png")
const TEKSTUR_PINTU := preload("res://scene/level_3/build_system/tile_door.png")
const SAIZ_SEL := 16

var lulus: bool = true

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _poli(badan: Node, nama: String) -> CollisionPolygon2D:
	for anak in badan.get_children():
		if anak is CollisionPolygon2D and str(anak.name) == nama:
			return anak as CollisionPolygon2D
	return null

func _bil_anak_poli(badan: Node, awalan: String) -> int:
	var n := 0
	for anak in badan.get_children():
		if anak is CollisionPolygon2D and str(anak.name).begins_with(awalan):
			n += 1
	return n

func _bil_collision_shape(badan: Node) -> int:
	var n := 0
	for anak in badan.get_children():
		if anak is CollisionShape2D:
			n += 1
	return n

func _luas(poly: PackedVector2Array) -> float:
	var jumlah := 0.0
	for i in range(poly.size()):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		jumlah += a.x * b.y - b.x * a.y
	return absf(jumlah) * 0.5

func _titik_dalam_poli_semua(badan: Node, titik: Vector2) -> bool:
	for anak in badan.get_children():
		if anak is CollisionPolygon2D:
			var poly: PackedVector2Array = (anak as CollisionPolygon2D).polygon
			if poly.size() >= 3 and Geometry2D.is_point_in_polygon(titik, poly):
				return true
	return false

func _semua_titik_dilitupi(badan: Node) -> bool:
	var separuh := SAIZ_SEL * 0.5
	for y in range(-int(separuh), int(separuh)):
		for x in range(-int(separuh), int(separuh)):
			if not _titik_dalam_poli_semua(badan, Vector2(x + 0.5, y + 0.5)):
				return false
	return true

func _luminans(warna: Color) -> float:
	return 0.299 * warna.r + 0.587 * warna.g + 0.114 * warna.b

func _jalan() -> void:
	var akar := Node2D.new()
	akar.name = "LevelUji"
	add_child(akar)
	var grid = GRID.new()
	grid.name = "BuildGrid"
	akar.add_child(grid)
	await get_tree().process_frame

	# Dinding tunggal (2,2), sepasang mendatar (5,2)-(6,2),
	# dinding tengah (10,10) dikelilingi 4 jiran, dan dinding (16,2) di
	# sebelah pintu (15,2).
	grid.muat_data_save({"tiles": [
		{"x": 2, "y": 2, "jenis": 1},
		{"x": 5, "y": 2, "jenis": 1},
		{"x": 6, "y": 2, "jenis": 1},
		{"x": 10, "y": 10, "jenis": 1},
		{"x": 10, "y": 9, "jenis": 1},
		{"x": 11, "y": 10, "jenis": 1},
		{"x": 10, "y": 11, "jenis": 1},
		{"x": 9, "y": 10, "jenis": 1},
		{"x": 15, "y": 2, "jenis": 2},
		{"x": 16, "y": 2, "jenis": 1},
	]})
	await get_tree().physics_frame

	# 1) Dinding tunggal: InnerWall + 4 jalur OuterWall, tiada RectangleShape2D.
	var b_tunggal = grid.nod_tile(Vector2i(2, 2))
	_semak(b_tunggal is StaticBody2D,
		"W1: dinding tunggal ada StaticBody2D")
	var dalam := _poli(b_tunggal, "InnerWall")
	_semak(dalam != null and _bil_anak_poli(b_tunggal, "OuterWall_") == 4
		and _bil_collision_shape(b_tunggal) == 0,
		"W2: dinding tunggal guna polygon InnerWall + 4 OuterWall, tiada CollisionShape2D")
	if dalam != null:
		_semak(absf(_luas(dalam.polygon) - 13.0 * 13.0) < 0.01,
			"W3: InnerWall dinding tunggal inset 1.5px pada semua sisi (luas 169)")
	var poli_n := _poli(b_tunggal, "OuterWall_N")
	var poli_w := _poli(b_tunggal, "OuterWall_W")
	_semak(poli_n != null and _poli(b_tunggal, "OuterWall_E") != null
		and _poli(b_tunggal, "OuterWall_S") != null and poli_w != null,
		"W4: keempat-empat sisi terdedah ada poligon rim luar")
	_semak(poli_n != null and _titik_dalam_poli_semua(b_tunggal, Vector2(-7.5, -7.5))
		and _semua_titik_dilitupi(b_tunggal),
		"W5: gabungan InnerWall + OuterWall meliputi seluruh sel 16x16")
	# Fizik sebenar: sudut luar dan tengah dinding menghentikan query.
	var ruang := get_world_2d().direct_space_state
	var pusat: Vector2 = grid.to_global(grid.call("_tengah_sel", Vector2i(2, 2)))
	var q := PhysicsPointQueryParameters2D.new()
	q.collision_mask = 2
	q.collide_with_bodies = true
	q.position = pusat + Vector2(-7.5, -7.5)
	var dekat_bucu := not ruang.intersect_point(q, 4).is_empty()
	q.position = pusat + Vector2(0.0, 0.0)
	var tengah := not ruang.intersect_point(q, 4).is_empty()
	q.position = pusat + Vector2(10.0, 0.0)
	var luar := not ruang.intersect_point(q, 4).is_empty()
	_semak(dekat_bucu and tengah and not luar,
		"W6: fizik polygon sepadan bentuk dinding (bucu/tengah kena, luar bebas)")

	# 2) Sepasang mendatar: sisi bertemu tiada rim luar, InnerWall sampai tepi.
	var b_kiri = grid.nod_tile(Vector2i(5, 2))
	var b_kanan = grid.nod_tile(Vector2i(6, 2))
	var d_kiri := _poli(b_kiri, "InnerWall")
	var d_kanan := _poli(b_kanan, "InnerWall")
	_semak(_bil_anak_poli(b_kiri, "OuterWall_") == 3
		and _poli(b_kiri, "OuterWall_E") == null
		and _bil_anak_poli(b_kanan, "OuterWall_") == 3
		and _poli(b_kanan, "OuterWall_W") == null,
		"W7: dinding bersambung tidak ada rim luar pada sisi bertemu (3 jalur luar)")
	_semak(d_kiri != null and d_kanan != null
		and absf(_luas(d_kiri.polygon) - 14.5 * 13.0) < 0.01
		and absf(_luas(d_kanan.polygon) - 14.5 * 13.0) < 0.01,
		"W8: InnerWall dinding bersambung sampai tepi sisi sambungan (luas 188.5)")

	# 3) Dinding tengah dikelilingi penuh: tiada rim luar, InnerWall penuh sel.
	var b_tengah = grid.nod_tile(Vector2i(10, 10))
	_semak(_bil_anak_poli(b_tengah, "OuterWall_") == 0
		and _luas(_poli(b_tengah, "InnerWall").polygon) == 16.0 * 16.0,
		"W9: dinding dalam (4 jiran) tiada OuterWall, InnerWall penuh 16x16")

	# 4) Pintu: poligon penuh sel; dinding di sebelah pintu tiada rim sisi pintu.
	var b_pintu = grid.nod_tile(Vector2i(15, 2))
	var b_sebelah = grid.nod_tile(Vector2i(16, 2))
	var door_poly := _poli(b_pintu, "DoorWall")
	_semak((b_pintu as StaticBody2D).collision_layer == (2 | 8)
		and door_poly != null and _luas(door_poly.polygon) == 16.0 * 16.0
		and _bil_collision_shape(b_pintu) == 0,
		"W10: pintu guna poligon penuh sel pada layer halangan, tiada RectangleShape2D")
	_semak(_poli(b_sebelah, "OuterWall_W") == null
		and _bil_anak_poli(b_sebelah, "OuterWall_") == 3,
		"W11: dinding di sebelah pintu tiada rim luar pada sisi pintu")

	# 5) Bubus jiran: buang dinding kanan, dinding kiri dapat semula rim timur.
	grid.call("_buang_tile", Vector2i(6, 2), false)
	await get_tree().physics_frame
	var b_kiri_baru = grid.nod_tile(Vector2i(5, 2))
	_semak(_poli(b_kiri_baru, "OuterWall_E") != null
		and _bil_anak_poli(b_kiri_baru, "OuterWall_") == 4,
		"W12: bentuk kolider jiran dikemas kini selepas dinding dibuang")

	# 6) Data save kekal sama (tile wall/door tidak berubah).
	var data: Dictionary = grid.dapatkan_data_save()
	var ada_wall := false
	var ada_door := false
	for e in data.get("tiles", []):
		if typeof(e) == TYPE_DICTIONARY:
			if int(e.get("x", -1)) == 10 and int(e.get("y", -1)) == 10 and int(e.get("jenis", -1)) == 1:
				ada_wall = true
			if int(e.get("x", -1)) == 15 and int(e.get("y", -1)) == 2 and int(e.get("jenis", -1)) == 2:
				ada_door = true
	_semak(ada_wall and ada_door, "W13: data tile wall/door kekal sama untuk save/MP sync")

	# 7) Atlas dinding tiada border gelap/hitam.
	var img: Image = TEKSTUR_DINDING.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGB8)
	var min_lum := 999.0
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			min_lum = minf(min_lum, _luminans(img.get_pixel(x, y)))
	_semak(img.get_width() == 256 and img.get_height() == 256 and min_lum >= 0.65,
		"W14: atlas dinding 4x4 tiada piksel border gelap (luminans min %.1f)" % min_lum)
	# Rim atas/bawah pintu juga cerah (tiada border hitam di tepi wall).
	var img_pintu: Image = TEKSTUR_PINTU.get_image()
	if img_pintu.is_compressed():
		img_pintu.decompress()
	img_pintu.convert(Image.FORMAT_RGB8)
	var min_edge := 999.0
	for x in range(img_pintu.get_width()):
		for d in range(6):
			min_edge = minf(min_edge, _luminans(img_pintu.get_pixel(x, d)))
			min_edge = minf(min_edge, _luminans(img_pintu.get_pixel(x, img_pintu.get_height() - 1 - d)))
	_semak(min_edge >= 0.60,
		"W15: rim luar pintu cerah, tiada border hitam (luminans min %.1f)" % min_edge)

	akar.queue_free()
	await get_tree().process_frame
	print("HASIL: " + ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)
