extends Node

## Ujian peta statik ringan (client-side):
## - tiada radar scan / data explore / simpan radar / SubViewport / kerja 0.12 s;
## - bentuk statik kekal dilukis sekali (asteroid, pulau, The Gate,
##   The Aqua Husk, struktur statik level) tanpa Biome Lebah;
## - perabot, dinding binaan, pintu, mesin, mob, mayat dan bag TIDAK dilukis;
## - pemain dan kapal jauh sentiasa ditunjuk tanpa scan; pemain dalam kapal jelas;
## - label tempat The Gate dan nama kapal di sebelah marker kapal;
## - peta tertutup tidak memicu bina/lukis statik semula.

const SKRIP_PETA := preload("res://scene/ui/MapOverlay.gd")
const DATA_UJI := "/tmp/map_statik_ringan_data"

var lulus: bool = true


func _ready() -> void:
	if not _data_selamat():
		_jalankan_terasing()
		return
	call_deferred("_jalan")


func _data_selamat() -> bool:
	var d := OS.get_user_data_dir().replace("\\", "/")
	return d.begins_with("/tmp/") or d.begins_with("/private/tmp/")


func _jalankan_terasing() -> void:
	var exe := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://")
	if not proj.ends_with("/"):
		proj += "/"
	var output: Array = []
	var kod := OS.execute("env", PackedStringArray([
		"XDG_DATA_HOME=" + DATA_UJI, exe, "--headless", "--audio-driver", "Dummy",
		"--path", proj, "--scene", "res://tests/test_map_statik_ringan.tscn",
	]), output, true)
	for b in output:
		printraw(str(b))
	get_tree().quit(kod)


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _skrip_poligon() -> GDScript:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nfunc poligon_map() -> PackedVector2Array:\n\treturn PackedVector2Array([to_global(Vector2(-100, -80)), to_global(Vector2(100, -80)), to_global(Vector2(100, 80)), to_global(Vector2(-100, 80))])\n"
	s.reload()
	return s


func _skrip_biome() -> GDScript:
	var s := GDScript.new()
	s.source_code = "extends Node2D\n@export var jejari_biome: float = 90.0\n"
	s.reload()
	return s


func _skrip_kapal() -> GDScript:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar _dipandu: bool = false\nvar _pemain: Node2D = null\nvar nama_kapal: String = \"Bintang\"\nfunc dipandu() -> bool:\n\treturn _dipandu\n"
	s.reload()
	return s


func _badan_statikk(pos: Vector2, saiz: Vector2, kumpulan: Array = []) -> StaticBody2D:
	var b := StaticBody2D.new()
	b.collision_layer = 2
	for g in kumpulan:
		b.add_to_group(str(g))
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = saiz
	cs.shape = r
	b.add_child(cs)
	add_child(b)
	b.global_position = pos
	return b


func _ada_segmen_dekat(segmen: Array, pos: Vector2, radius: float) -> bool:
	for s in segmen:
		var mid: Vector2 = ((s[0] as Vector2) + (s[1] as Vector2)) * 0.5
		if mid.distance_to(pos) <= radius:
			return true
	return false


func _jalan() -> void:
	await get_tree().process_frame
	NetworkManager.aktif = false
	var fail_penanda := "user://pemain_penanda.json"
	var fail_radar := "user://pemain_radar.json"
	for f in [fail_penanda, fail_radar]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))

	# --- Sumber peta: tiada logik scan/explore/simpan radar/SubViewport ---
	var src: String = FileAccess.get_file_as_string("res://scene/ui/MapOverlay.gd")
	for token in ["_rekod_scan", "_dilalui", "RADIUS_SCAN", "SELANG_SCAN", "SELANG_SIMPAN",
			"FAIL_RADAR", "SubViewport", "radar_simpan", "radar_update",
			"_lukis_kawasan_explore", "WARNA_BORDER_EXPLORE", "_segarkan_objek",
			"senarai_objek_radar", "_cache_outline", "_poligon_jubin"]:
		_semak(not src.contains(token), "sumber MapOverlay tiada '%s'" % token)
	_semak(not src.contains("func _process") or not src.contains("get_nodes_in_group(\"mob\")"),
		"tiada scan kumpulan mob setiap frame")

	# --- Dunia ujian: bentuk statik kekal + benda yang mesti diabaikan ---
	var asteroid = load("res://scene/asteroid/Asteroid.gd").new()
	asteroid.name = "AsteroidUji"
	asteroid.jejari = 120.0
	add_child(asteroid)
	asteroid.global_position = Vector2(-500.0, 300.0)

	var pulau := Node2D.new()
	pulau.set_script(_skrip_poligon())
	pulau.add_to_group("BiomeKoloniAnt")
	add_child(pulau)
	pulau.global_position = Vector2(-1500.0, 0.0)

	var biome_lebah := Node2D.new()
	biome_lebah.set_script(_skrip_biome())
	biome_lebah.add_to_group("BiomeLebah")
	add_child(biome_lebah)
	biome_lebah.global_position = Vector2(900.0, 900.0)
	# Badan statik di bawah Biome Lebah juga mesti diabaikan sepenuhnya.
	var biome_body := StaticBody2D.new()
	biome_body.name = "BadanBiomeLebahUji"
	biome_body.collision_layer = 2
	var cs_biome := CollisionShape2D.new()
	var rect_biome := RectangleShape2D.new()
	rect_biome.size = Vector2(40.0, 40.0)
	cs_biome.shape = rect_biome
	biome_body.add_child(cs_biome)
	biome_lebah.add_child(biome_body)
	biome_body.global_position = Vector2(900.0, 900.0)

	var gate_label := _badan_statikk(Vector2(141.0, 186.0), Vector2(20.0, 12.5), ["Pintu", "PerabotNeutral"])
	gate_label.name = "PintuTheGate"
	var gate_walls := StaticBody2D.new()
	gate_walls.name = "DindingGateUji"
	gate_walls.collision_layer = 2
	var cp_gate := CollisionPolygon2D.new()
	cp_gate.polygon = PackedVector2Array([
		Vector2(-90.0, -80.0), Vector2(90.0, -80.0), Vector2(90.0, 80.0), Vector2(-90.0, 80.0),
	])
	gate_walls.add_child(cp_gate)
	add_child(gate_walls)
	gate_walls.global_position = Vector2(141.0, 260.0)

	var aqua := StaticBody2D.new()
	aqua.name = "TheAquaHuskUji"
	aqua.collision_layer = 2
	var cp_aqua := CollisionPolygon2D.new()
	cp_aqua.polygon = PackedVector2Array([
		Vector2(-24.0, -24.0), Vector2(24.0, -24.0), Vector2(24.0, 24.0), Vector2(-24.0, 24.0),
	])
	aqua.add_child(cp_aqua)
	add_child(aqua)
	aqua.global_position = Vector2(-40.0, -1240.0)

	# Pintu binaan/neutral berasingan (bukan The Gate): mesti tidak dilukis.
	var pintu_lain := _badan_statikk(Vector2(3000.0, 3000.0), Vector2(30.0, 30.0), ["Pintu", "PerabotNeutral"])
	pintu_lain.name = "PintuLain"
	# Perabot: mesti tidak dilukis.
	var perabot := _badan_statikk(Vector2(600.0, 600.0), Vector2(50.0, 50.0), ["Furniture"])
	perabot.name = "Furniture"
	# Dinding binaan pemain di bawah BuildGrid: mesti tidak dilukis.
	var grid := Node2D.new()
	grid.name = "BuildGrid"
	grid.add_to_group("BuildGrid")
	add_child(grid)
	var dinding_binaan := StaticBody2D.new()
	dinding_binaan.name = "DindingBinaan"
	dinding_binaan.collision_layer = 2
	var cs_bina := CollisionShape2D.new()
	var rect_bina := RectangleShape2D.new()
	rect_bina.size = Vector2(60.0, 60.0)
	cs_bina.shape = rect_bina
	dinding_binaan.add_child(cs_bina)
	grid.add_child(dinding_binaan)
	dinding_binaan.global_position = Vector2(700.0, -400.0)

	# Pemain dan kapal jauh.
	var pemain := CharacterBody2D.new()
	pemain.name = "PemainUji"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	var spr_ang := Sprite2D.new()
	spr_ang.name = "SpriteAngkasa"
	pemain.add_child(spr_ang)
	add_child(pemain)
	pemain.global_position = Vector2(160.0, 160.0)

	var kapal := Node2D.new()
	kapal.name = "KapalJauh"
	kapal.set_script(_skrip_kapal())
	kapal.add_to_group("Spaceship")
	add_child(kapal)
	kapal.global_position = Vector2(12000.0, -9000.0)

	# Objek dinamik yang mesti tiada pada peta.
	var mob := Node2D.new()
	mob.name = "MobUji"
	mob.add_to_group("mob")
	mob.add_to_group("enemy")
	var spr_mob := Sprite2D.new()
	spr_mob.name = "Sprite2D"
	mob.add_child(spr_mob)
	add_child(mob)
	mob.global_position = Vector2(-3000.0, 2500.0)
	var mayat := Node2D.new()
	mayat.name = "MayatUji"
	mayat.add_to_group("Mayat")
	var spr_mayat := Sprite2D.new()
	spr_mayat.name = "Sprite2D"
	mayat.add_child(spr_mayat)
	add_child(mayat)
	mayat.global_position = Vector2(-2990.0, 2500.0)
	var beg := Node2D.new()
	beg.name = "BegUji"
	beg.add_to_group("BegBarang")
	add_child(beg)
	beg.global_position = Vector2(-2980.0, 2500.0)
	var lombong := Node2D.new()
	lombong.name = "BatuLombongUji"
	lombong.add_to_group("BatuLombong")
	add_child(lombong)
	lombong.global_position = Vector2(-2970.0, 2500.0)
	await get_tree().process_frame
	await get_tree().process_frame

	# --- Buka peta: tiada scan/data explore/SubViewport ---
	var peta = SKRIP_PETA.new()
	add_child(peta)
	await get_tree().process_frame
	_semak(peta.get("_dilalui") == null, "tiada data _dilalui / explored")
	_semak(not peta.has_method("paksa_scan") and not peta.has_method("_rekod_scan")
		and not peta.has_method("data_radar") and not peta.has_method("muat_data_radar")
		and not peta.has_method("dalam_kawasan_scan") and not peta.has_method("sel_diterokai"),
		"tiada API radar scan/explore/simpan data scan")
	_semak(peta.find_children("*", "SubViewport", true, false).is_empty(),
		"tiada SubViewport dalam peta")
	_semak(not FileAccess.file_exists(fail_radar), "tiada fail pemain_radar.json dicipta")

	peta.buka(null, null, null, Vector2.ZERO, pemain)
	await get_tree().process_frame
	await get_tree().process_frame
	peta._kanvas.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame

	_semak(peta.statik_siap(), "cache bentuk statik siap")
	# Lapisan latar dan statik mesti di atas latar panel (bukan z_index negatif)
	# dan di belakang lukisan marker _kanvas.
	var latar_map := peta.get("_latar") as ColorRect
	var lapisan_map := peta.get("_lapisan_statik") as Node2D
	_semak(latar_map != null and lapisan_map != null
			and latar_map.show_behind_parent and lapisan_map.show_behind_parent
			and _z_berkesan(latar_map) >= 0 and _z_berkesan(lapisan_map) >= 0,
		"latar dan lapisan statik di atas latar panel, di belakang marker (z %d/%d)"
		% [_z_berkesan(latar_map) if latar_map != null else -1,
			_z_berkesan(lapisan_map) if lapisan_map != null else -1])
	var bina0: int = peta.bilangan_bina_statik()
	var lukis0: int = peta.bilangan_lukis_lapisan_statik()
	_semak(bina0 == 1, "bentuk statik dibina sekali (%d)" % bina0)
	_semak(lukis0 == 1, "lapisan statik dilukis sekali (%d)" % lukis0)
	var segmen: Array = peta.segmen_statik()
	_semak(segmen.size() > 20, "bentuk statik ada segmen (%d)" % segmen.size())
	_semak(_ada_segmen_dekat(segmen, asteroid.global_position, 140.0),
		"asteroid besar dilukis pada peta")
	_semak(_ada_segmen_dekat(segmen, pulau.global_position, 130.0),
		"pulau Koloni Ant dilukis pada peta")
	_semak(not _ada_segmen_dekat(segmen, biome_lebah.global_position, 100.0),
		"biome lebah tidak dilukis pada peta")
	_semak(not _ada_segmen_dekat(segmen, biome_body.global_position, 60.0),
		"badan statik biome lebah tidak dilukis pada peta")
	_semak(_ada_segmen_dekat(segmen, gate_walls.global_position, 110.0),
		"The Gate dilukis pada peta")
	_semak(_ada_segmen_dekat(segmen, aqua.global_position, 40.0),
		"The Aqua Husk dilukis pada peta")

	_semak(not _ada_segmen_dekat(segmen, perabot.global_position, 50.0),
		"perabot tidak dilukis pada peta")
	_semak(not _ada_segmen_dekat(segmen, dinding_binaan.global_position, 50.0),
		"dinding binaan BuildGrid tidak dilukis pada peta")
	_semak(not _ada_segmen_dekat(segmen, pintu_lain.global_position, 50.0),
		"pintu binaan/neutral tidak dilukis pada peta")
	for pos_abaikan in [mob.global_position, mayat.global_position, beg.global_position, lombong.global_position]:
		_semak(not _ada_segmen_dekat(segmen, pos_abaikan, 40.0),
			"mob/mayat/bag/sumber tiada dalam segmen statik")

	# Marker pemain & kapal jauh.
	_semak(peta.pemain_dilukis(), "titik pemain dilukis")
	_semak(peta.posisi_marker_pemain_dilukis().distance_to(pemain.global_position) < 0.01,
		"titik pemain di posisi pemain")
	var kapal_dilukis: Array = peta.posisi_marker_kapal_dilukis()
	_semak(kapal_dilukis.size() == 1 and (kapal_dilukis[0] as Vector2).distance_to(kapal.global_position) < 0.01,
		"kapal jauh tetap dilukis tanpa scan (%d kapal)" % kapal_dilukis.size())
	_semak(not kapal_dilukis.has(mob.global_position),
		"mob tidak menjadi marker kapal")
	_semak(peta.posisi_marker_pemain_dilukis().distance_to(mob.global_position) > 10.0
		and peta.posisi_marker_pemain_dilukis().distance_to(mayat.global_position) > 10.0
		and peta.posisi_marker_pemain_dilukis().distance_to(beg.global_position) > 10.0,
		"mob/mayat/bag tidak dilukis sebagai marker")

	# Label: hanya The Gate.
	var label_map: Array = peta.label_tempat_map()
	_semak(label_map.size() == 1 and str(label_map[0].get("nama", "")) == "The Gate",
		"label_tempat_map hanya The Gate")
	var label_lukis: Array = peta.label_dilukis()
	_semak(label_lukis.size() == 1 and str(label_lukis[0]) == "The Gate",
		"label dilukis hanya The Gate (%s)" % str(label_lukis))
	var nama_kapal_lukis: Array = peta.label_kapal_dilukis()
	_semak(nama_kapal_lukis.has("Bintang") and peta.senarai_label_kapal().has("Bintang"),
		"nama kapal dipaparkan di sebelah marker kapal (%s)" % str(nama_kapal_lukis))
	var teks_ui: Array = []
	for anak in peta._akar.find_children("*", "Label", true, false):
		teks_ui.append((anak as Label).text)
	for anak in peta._akar.find_children("*", "Button", true, false):
		teks_ui.append((anak as Button).text)
	_semak(not _ada_subteks(teks_ui, "Aqua") and not _ada_subteks(teks_ui, "Bintang")
		and not _ada_subteks(teks_ui, "RADAR") and not _ada_subteks(teks_ui, "Mob")
		and not _ada_subteks(teks_ui, "Mayat") and not _ada_subteks(teks_ui, "Bag"),
		"UI peta tiada label lain/nama kapal")

	# Pan, zoom, tutup/buka, redraw: statik tidak dibina/dilukis semula.
	peta.zoom_masuk()
	peta._mula_seret(Vector2(120.0, 120.0))
	peta._kemas_kini_seret(Vector2(70.0, 90.0))
	peta._selesaikan_seret(Vector2(70.0, 90.0))
	peta.tengah_pada_pemain()
	await get_tree().process_frame
	peta._kanvas.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(peta.bilangan_bina_statik() == bina0 and peta.bilangan_lukis_lapisan_statik() == lukis0,
		"lapisan statik tiada redraw semasa pan/zoom/redraw (%d/%d)" \
		% [peta.bilangan_bina_statik(), peta.bilangan_lukis_lapisan_statik()])
	peta.tutup()
	await get_tree().process_frame
	for i in 20:
		await get_tree().process_frame
	peta.buka(null, null, null, Vector2.ZERO, pemain)
	await get_tree().process_frame
	peta._kanvas.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(peta.bilangan_bina_statik() == bina0,
		"bentuk statik tidak dibina semula selepas tutup-buka (%d)" % peta.bilangan_bina_statik())
	_semak(not FileAccess.file_exists(fail_radar), "tiada simpanan radar selepas buka/tutup")

	# Pemain dalam kapal: titik pemain kekal jelas di posisi kapal yang dipandu.
	var kapal_host := Node2D.new()
	kapal_host.name = "KapalHost"
	kapal_host.set_script(_skrip_kapal())
	kapal_host.add_to_group("Spaceship")
	add_child(kapal_host)
	kapal_host.global_position = pemain.global_position + Vector2(30.0, 0.0)
	kapal_host.set("_dipandu", true)
	kapal_host.set("_pemain", pemain)
	pemain.add_to_group("DalamKapal")
	pemain.visible = false
	await get_tree().process_frame
	peta._kanvas.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(peta.pemain_dilukis() and peta.pemain_dalam_kapal_dilukis(),
		"pemain dalam kapal masih ditunjuk")
	_semak(peta.posisi_marker_pemain_dilukis().distance_to(kapal_host.global_position) < 0.01,
		"titik pemain dalam kapal di posisi kapal")
	var kapal_selepas: Array = peta.posisi_marker_kapal_dilukis()
	_semak(kapal_selepas.size() == 2 and kapal_selepas.has(kapal_host.global_position),
		"kapal host dan kapal jauh kedua-duanya dilukis")
	peta.tutup()
	await get_tree().process_frame
	_semak(peta.bilangan_bina_statik() == bina0, "tiada bina statik semasa peta tertutup")
	peta.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# Bersihkan fail penanda ujian.
	if FileAccess.file_exists(fail_penanda):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(fail_penanda))
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)


func _ada_subteks(senarai: Array, cari: String) -> bool:
	for t in senarai:
		if str(t).contains(cari):
			return true
	return false


func _z_berkesan(item: CanvasItem) -> int:
	if item == null:
		return 0
	var z: int = item.z_index
	if item.z_as_relative and item.get_parent() is CanvasItem:
		z += _z_berkesan(item.get_parent() as CanvasItem)
	return z
