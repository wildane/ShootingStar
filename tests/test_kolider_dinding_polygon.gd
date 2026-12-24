extends Node2D

## Ujian headless: dinding/pintu BuildGrid kembali guna RectangleShape2D penuh
## sel 16x16 (sama sebelum f70c6ab), dan bangunan The Gate guna poligon ikut
## bentuk dinding luar dan dalam.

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

func _bil_collision_shape(badan: Node) -> int:
	var n := 0
	for anak in badan.get_children():
		if anak is CollisionShape2D:
			n += 1
	return n

func _bentuk_pertama(badan: Node) -> CollisionShape2D:
	for anak in badan.get_children():
		if anak is CollisionShape2D:
			return anak as CollisionShape2D
	return null

func _bil_collision_polygon(badan: Node) -> int:
	var n := 0
	for anak in badan.get_children():
		if anak is CollisionPolygon2D:
			n += 1
	return n

func _luminans(warna: Color) -> float:
	return 0.299 * warna.r + 0.587 * warna.g + 0.114 * warna.b

func _ada_zarah(titik: Vector2, topeng: int = 2) -> bool:
	var ruang := get_world_2d().direct_space_state
	var q := PhysicsPointQueryParameters2D.new()
	q.collision_mask = topeng
	q.collide_with_bodies = true
	q.position = titik
	return not ruang.intersect_point(q, 8).is_empty()

func _jalan() -> void:
	var akar := Node2D.new()
	akar.name = "LevelUji"
	add_child(akar)
	var grid = GRID.new()
	grid.name = "BuildGrid"
	akar.add_child(grid)
	await get_tree().process_frame

	# Dinding tunggal (2,2), sepasang mendatar (5,2)-(6,2),
	# dinding di sebelah pintu (16,2), dan pintu (15,2).
	grid.muat_data_save({"tiles": [
		{"x": 2, "y": 2, "jenis": 1},
		{"x": 5, "y": 2, "jenis": 1},
		{"x": 6, "y": 2, "jenis": 1},
		{"x": 15, "y": 2, "jenis": 2},
		{"x": 16, "y": 2, "jenis": 1},
	]})
	await get_tree().physics_frame

	# 1) Dinding tunggal: satu RectangleShape2D penuh sel, tiada poligon.
	var b_tunggal = grid.nod_tile(Vector2i(2, 2))
	_semak(b_tunggal is StaticBody2D, "W1: dinding tunggal ada StaticBody2D")
	var bentuk := _bentuk_pertama(b_tunggal)
	var segi := bentuk.shape as RectangleShape2D if bentuk != null else null
	_semak(bentuk != null and segi != null and segi.size.is_equal_approx(Vector2(SAIZ_SEL, SAIZ_SEL))
		and bentuk.position.is_zero_approx()
		and _bil_collision_shape(b_tunggal) == 1
		and _bil_collision_polygon(b_tunggal) == 0,
		"W2: dinding guna satu RectangleShape2D 16x16, tiada CollisionPolygon2D")
	_semak((b_tunggal as StaticBody2D).collision_layer == (2 | 8)
		and (b_tunggal as StaticBody2D).collision_mask == 0,
		"W3: dinding pada layer halangan (2|8), mask 0")

	# 2) Pintu: RectangleShape2D penuh sel, tiada poligon.
	var b_pintu = grid.nod_tile(Vector2i(15, 2))
	var bentuk_p := _bentuk_pertama(b_pintu)
	var segi_p := bentuk_p.shape as RectangleShape2D if bentuk_p != null else null
	_semak((b_pintu as StaticBody2D).collision_layer == (2 | 8)
		and segi_p != null and segi_p.size.is_equal_approx(Vector2(SAIZ_SEL, SAIZ_SEL))
		and _bil_collision_shape(b_pintu) == 1
		and _bil_collision_polygon(b_pintu) == 0,
		"W4: pintu guna satu RectangleShape2D 16x16, tiada CollisionPolygon2D")

	# 3) Fizik: pusat dan bucu dalam sel menghalang, luar sel bebas.
	var pusat: Vector2 = grid.to_global(grid.call("_tengah_sel", Vector2i(2, 2)))
	_semak(_ada_zarah(pusat, 2) and _ada_zarah(pusat + Vector2(-7.2, -7.2), 2)
		and not _ada_zarah(pusat + Vector2(10.0, 0.0), 2),
		"W5: fizik sepadan segi empat penuh sel (tengah/bucu kena, luar bebas)")

	# 4) Buang dinding kanan: dinding kiri kekal segi empat yang sama.
	grid.call("_buang_tile", Vector2i(6, 2), false)
	await get_tree().physics_frame
	var b_kiri = grid.nod_tile(Vector2i(5, 2))
	var bentuk_k := _bentuk_pertama(b_kiri) if b_kiri != null else null
	_semak(b_kiri != null and bentuk_k != null and bentuk_k.shape is RectangleShape2D
		and (bentuk_k.shape as RectangleShape2D).size.is_equal_approx(Vector2(SAIZ_SEL, SAIZ_SEL)),
		"W6: dinding jiran kekal RectangleShape2D selepas dinding lain dibuang")

	# 5) Data save kekal sama (tile wall/door tidak berubah).
	var data: Dictionary = grid.dapatkan_data_save()
	var ada_wall := false
	var ada_door := false
	for e in data.get("tiles", []):
		if typeof(e) == TYPE_DICTIONARY:
			if int(e.get("x", -1)) == 15 and int(e.get("y", -1)) == 2 and int(e.get("jenis", -1)) == 2:
				ada_door = true
			if int(e.get("x", -1)) == 5 and int(e.get("y", -1)) == 2 and int(e.get("jenis", -1)) == 1:
				ada_wall = true
	_semak(ada_wall and ada_door, "W7: data tile wall/door kekal sama untuk save/MP sync")

	# 6) The Gate: poligon ikut bentuk dinding luar dan dalam.
	var ps := load("res://scene/level_3/level_3.tscn") as PackedScene
	var level := ps.instantiate()
	var tiada_lama := true
	for nama_lama in ["wallkanan", "wallkiri", "wallatas", "wallbawah"]:
		if level.get_node_or_null("Y_Sort_Container/" + nama_lama) != null:
			tiada_lama = false
	_semak(tiada_lama, "G1: empat wall lurus lama tiada lagi dalam scene")
	var gate := level.get_node_or_null("Y_Sort_Container/GateWalls") as StaticBody2D
	_semak(gate != null and gate.position.is_equal_approx(Vector2(141, 223))
		and gate.collision_layer == 3 and gate.collision_mask == 0
		and _bil_collision_polygon(gate) == 4 and _bil_collision_shape(gate) == 0,
		"G2: GateWalls guna 4 CollisionPolygon2D, tiada CollisionShape2D")
	if gate != null:
		gate.get_parent().remove_child(gate)
	level.free()
	if gate != null:
		add_child(gate)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var dalam_lulus := true
		for t in [Vector2(141, 223), Vector2(141, 243), Vector2(96, 223),
				Vector2(186, 223), Vector2(101, 246), Vector2(181, 233),
				Vector2(141, 271)]:
			if _ada_zarah(t, 2):
				dalam_lulus = false
		_semak(dalam_lulus, "G3: lantai dalam ikut garisan merah The Gate bebas untuk pemain")
		var dinding_lulus := true
		for t in [Vector2(61, 223), Vector2(221, 223), Vector2(141, 153),
				Vector2(141, 283), Vector2(141, 183), Vector2(111, 168),
				Vector2(171, 171), Vector2(71, 153), Vector2(211, 223)]:
			if not _ada_zarah(t, 2):
				dinding_lulus = false
		_semak(dinding_lulus, "G4: dinding luar/dalam ikut garisan merah menghalang pemain")
		var luar_lulus := true
		for t in [Vector2(41, 223), Vector2(241, 223), Vector2(141, 133), Vector2(141, 308)]:
			if _ada_zarah(t, 2):
				luar_lulus = false
		_semak(luar_lulus, "G5: luar bangunan dan takuk tengah atas/bawah bebas")
		gate.queue_free()
	await get_tree().physics_frame

	# 6b) Trigger Area2D pintu mesti menjangkau pemain di luar bangunan (y=128)
	# dan pemain dalam bangunan (y=200) tanpa mengubah posisi teleport.
	var pintu_scene := load("res://scene/level_3/build_system/doorway/Doorway_Actual.tscn") as PackedScene
	var pintu := pintu_scene.instantiate() as Node2D
	var area_pintu := pintu.get_node_or_null("Area2D")
	var jangkau_luar := false
	var jangkau_dalam := false
	if area_pintu != null:
		for anak in area_pintu.get_children():
			if not (anak is CollisionShape2D):
				continue
			var cs := anak as CollisionShape2D
			if not (cs.shape is RectangleShape2D):
				continue
			var saiz := (cs.shape as RectangleShape2D).size
			var kotak := Rect2(Vector2(141, 186) + cs.position - saiz * 0.5, saiz)
			if kotak.has_point(Vector2(144, 128)):
				jangkau_luar = true
			if kotak.has_point(Vector2(144, 200)):
				jangkau_dalam = true
	_semak(jangkau_luar and jangkau_dalam,
		"G6: Area2D trigger pintu menjangkau pemain luar (128) dan dalam (200)")
	var skrip_pintu: GDScript = pintu.get_script() as GDScript
	var kod_pintu: String = skrip_pintu.source_code if skrip_pintu != null else ""
	_semak(kod_pintu.contains("const OUTSIDE_POS := Vector2(144, 200)")
		and kod_pintu.contains("const INSIDE_POS := Vector2(144, 128)"),
		"G7: logik dan posisi teleport pintu tidak berubah (OUTSIDE 144,200 / INSIDE 144,128)")
	pintu.free()

	# 6c) Sprite bangunan The Gate guna PNG lut sinar, bukan border hitam JPEG.
	var tex_gate = load("res://scene/level_3/Image_443.png")
	var img_gate: Image = tex_gate.get_image() if tex_gate is Texture2D else null
	if img_gate != null and img_gate.is_compressed():
		img_gate.decompress()
	_semak(img_gate != null and img_gate.get_pixel(0, 0).a == 0.0
		and img_gate.get_pixel(img_gate.get_width() - 1, 0).a == 0.0
		and img_gate.get_pixel(img_gate.get_width() / 2, img_gate.get_height() / 2).a > 0.9,
		"G8: sprite The Gate guna PNG lut sinar (sudut telus, tengah legap)")
	var level_semula := ps.instantiate()
	var kapal_gate := level_semula.get_node_or_null("SpaceShip") as Sprite2D
	_semak(kapal_gate != null and kapal_gate.texture != null
		and kapal_gate.texture.resource_path == "res://scene/level_3/Image_443.png",
		"G9: SpaceShip The Gate guna Image_443.png tanpa border hitam")
	level_semula.free()

	# 7) Atlas dinding dan rim pintu kekal cerah (visual sahaja).
	var img: Image = TEKSTUR_DINDING.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGB8)
	var min_lum := 999.0
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			min_lum = minf(min_lum, _luminans(img.get_pixel(x, y)))
	_semak(img.get_width() == 256 and img.get_height() == 256 and min_lum >= 0.65,
		"W8: atlas dinding 4x4 tiada piksel border gelap (luminans min %.1f)" % min_lum)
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
		"W9: rim luar pintu cerah, tiada border hitam (luminans min %.1f)" % min_edge)

	akar.queue_free()
	await get_tree().process_frame
	print("HASIL: " + ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)
