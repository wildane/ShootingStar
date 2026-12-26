extends Node2D

## Ujian paparan peta ringan (client-side):
## - panel hitam, sempadan merah bergerigi, tiada bingkai cyan dalam;
## - isian kawasan dijelajah lembut, kawasan belum gelap, grid halus;
## - garis statik tebal/terang; glow marker dan nama kapal;
## - Biome Lebah tidak dilukis;
## - pintasan M buka/tutup peta tanpa pause;
## - tiada data radar/simpan/server baharu.

const SKRIP_PETA := preload("res://scene/ui/MapOverlay.gd")
const PINTASAN := preload("res://scene/ui/PintasanPapanKekunci.gd")
const FAIL_RADAR := "user://pemain_radar.json"

class KapalUji extends Node2D:
	var nama_kapal: String = "Bintang"
	func dipandu() -> bool:
		return false

var lulus: bool = true
var peta: CanvasLayer = null
var pemain: CharacterBody2D = null
var pintasan: Node = null

func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	get_window().size = Vector2i(800, 600)
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _tekan(kod: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kod
	ev.physical_keycode = kod
	ev.pressed = true
	get_viewport().push_input(ev, true)
	await get_tree().process_frame
	var lepas := InputEventKey.new()
	lepas.keycode = kod
	lepas.physical_keycode = kod
	lepas.pressed = false
	get_viewport().push_input(lepas, true)
	await get_tree().process_frame

func _togol_peta() -> void:
	if peta == null or not is_instance_valid(peta):
		return
	if bool(peta.call("terbuka")):
		peta.call("tutup")
		return
	if pemain == null or not is_instance_valid(pemain):
		return
	peta.call("buka", null, null, null, pemain.global_position, pemain)

func _ada_segmen_dekat(segmen: Array, pos: Vector2, radius: float) -> bool:
	for s in segmen:
		var mid: Vector2 = ((s[0] as Vector2) + (s[1] as Vector2)) * 0.5
		if mid.distance_to(pos) <= radius:
			return true
	return false

func _jalan() -> void:
	await _tunggu(80)
	if FileAccess.file_exists(FAIL_RADAR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FAIL_RADAR))

	pemain = CharacterBody2D.new()
	pemain.name = "PemainMapUji"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	var spr := Sprite2D.new()
	spr.name = "SpriteAngkasa"
	pemain.add_child(spr)
	add_child(pemain)
	pemain.global_position = Vector2(160.0, 160.0)

	var kapal := KapalUji.new()
	kapal.name = "KapalMapUji"
	kapal.add_to_group("Spaceship")
	kapal.nama_kapal = "Bintang"
	add_child(kapal)
	kapal.global_position = Vector2(420.0, 180.0)

	# Biome Lebah dengan badan statik: tidak boleh masuk peta.
	var biome := Node2D.new()
	biome.name = "BiomeLebahUji"
	biome.add_to_group("BiomeLebah")
	add_child(biome)
	biome.global_position = Vector2(900.0, -700.0)
	var biome_body := StaticBody2D.new()
	biome_body.collision_layer = 2
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(40.0, 40.0)
	cs.shape = rect
	biome_body.add_child(cs)
	biome.add_child(biome_body)
	biome_body.global_position = biome.global_position

	# Dinding statik kekal: sempadan mesti dilukis tebal dan terang.
	var dinding := StaticBody2D.new()
	dinding.name = "DindingMapUji"
	dinding.collision_layer = 2
	var cp := CollisionPolygon2D.new()
	cp.polygon = PackedVector2Array([
		Vector2(-60.0, -45.0), Vector2(60.0, -45.0),
		Vector2(60.0, 45.0), Vector2(-60.0, 45.0),
	])
	dinding.add_child(cp)
	add_child(dinding)
	dinding.global_position = Vector2(-300.0, -200.0)

	await get_tree().process_frame
	await get_tree().process_frame

	peta = SKRIP_PETA.new()
	add_child(peta)
	await _tunggu(120)

	# Panel hitam + sempadan merah bergerigi, tiada cyan.
	var gaya: StyleBox = peta._akar.get_theme_stylebox("panel")
	_semak(gaya != null and gaya.bg_color.r < 0.01 and gaya.bg_color.g < 0.01
			and gaya.bg_color.b < 0.01, "panel peta berlatar hitam")
	_semak(gaya != null and gaya.border_color.r > 0.8 and gaya.border_color.g < 0.5
			and gaya.border_color.b < 0.5, "panel peta bersempadan merah")
	_semak(peta._akar.get_theme_stylebox("panel") is StyleBoxFlat
			and (peta._akar.get_theme_stylebox("panel") as StyleBoxFlat).corner_radius_top_left == 0,
		"panel peta tiada sudut bulat cyan")
	var bingkai := peta.get("_bingkai") as Control
	_semak(peta.has_method("_lukis_bingkai_gerigi") and bingkai != null
			and bingkai.mouse_filter == Control.MOUSE_FILTER_IGNORE
			and bingkai.draw.is_connected(Callable(peta, "_lukis_bingkai_gerigi")),
		"sempadan merah bergerigi dilukis pada panel")
	_semak(SKRIP_PETA.WARNA_LATAR_MAP.r < 0.01 and SKRIP_PETA.WARNA_LATAR_MAP.g < 0.01
			and SKRIP_PETA.WARNA_LATAR_MAP.b < 0.01, "latar peta hitam")
	_semak(SKRIP_PETA.WARNA_BINGKAI.r > 0.8 and SKRIP_PETA.WARNA_BINGKAI.g < 0.5
			and SKRIP_PETA.WARNA_BINGKAI.b < 0.5, "warna bingkai peta merah")

	# Isian dijelajah lembut, sempadan jelas, grid halus.
	_semak(SKRIP_PETA.WARNA_DIJELAJAH.r > 0.08 and SKRIP_PETA.WARNA_DIJELAJAH.g > 0.2
			and SKRIP_PETA.WARNA_DIJELAJAH.b > 0.25 and SKRIP_PETA.WARNA_DIJELAJAH.a > 0.5,
		"isian kawasan dijelajah lembut, bukan hitam pekat")
	_semak(SKRIP_PETA.WARNA_GRID.a > 0.0 and SKRIP_PETA.WARNA_GRID.a <= 0.18
			and SKRIP_PETA.WARNA_GRID_UTAMA.a <= 0.24, "warna grid halus dan tidak terang")
	var latar_layer := peta.get("_lapisan_latar") as Node2D
	var statik_layer := peta.get("_lapisan_statik") as Node2D
	_semak(latar_layer != null and statik_layer != null
			and latar_layer.show_behind_parent and statik_layer.show_behind_parent
			and latar_layer.get_index() < statik_layer.get_index(),
		"lapisan latar di bawah lapisan statik dan marker")
	_semak(peta.has_method("_lukis_latar_peta")
			and latar_layer.draw.is_connected(Callable(peta, "_lukis_latar_peta")),
		"lapisan latar melukis isian dijelajah, grid dan sempadan")
	_semak(peta.has_method("_lukis_glow_marker"), "marker ada glow lembut")

	# Garis sempadan statik jelas dan tajam (dibina bila peta dibuka).
	peta.call("_pastikan_statik")
	var segmen: Array = peta.segmen_statik()
	_semak(not segmen.is_empty(), "ada segmen sempadan statik")
	var tebal_min: float = 99.0
	var warna_terang: bool = true
	for s in segmen:
		tebal_min = minf(tebal_min, float(s[3]))
		var w: Color = s[2]
		if w.r < 0.75 or w.g < 0.6 or w.b < 0.4 or w.a < 0.9:
			warna_terang = false
	_semak(tebal_min >= 1.8 and warna_terang,
		"garis sempadan tebal dan terang (min %.2f)" % tebal_min)
	_semak(not _ada_segmen_dekat(segmen, biome.global_position, 80.0),
		"Biome Lebah tidak dilukis pada peta")
	_semak(not (SKRIP_PETA.GRUP_BENTUK_DUNIA as Array).has("BiomeLebah")
			and (SKRIP_PETA.GRUP_BUKAN_STATIK as Array).has("BiomeLebah"),
		"Biome Lebah dikecualikan daripada bentuk dan struktur statik")

	# Buka peta: tiada pause, data dijelajah client-side sahaja.
	peta.call("buka", null, null, null, pemain.global_position, pemain)
	await _tunggu(150)
	_semak(bool(peta.call("terbuka")) and not get_tree().paused,
		"peta terbuka tanpa pause")
	_semak(int(peta.call("bilangan_sel_dijelajah")) > 0,
		"kawasan dijelajah direkod client-side (%d sel)" % int(peta.call("bilangan_sel_dijelajah")))
	pemain.global_position = Vector2(300.0, 160.0)
	await _tunggu(120)
	_semak(int(peta.call("bilangan_sel_dijelajah")) > 0,
		"jejak dijelajah dikemas kini bila pemain bergerak")
	_semak(peta.get("_dilalui") == null and peta.get("_pos_scan") == null
			and peta.get("_kotor") == null, "tiada state radar/scan lama")
	for nama in ["paksa_scan", "_rekod_scan", "data_radar", "muat_data_radar",
			"dalam_kawasan_scan", "sel_diterokai", "simpan_sekarang"]:
		if peta.has_method(nama):
			_semak(false, "tiada API %s" % nama)
	_semak(peta.find_children("*", "SubViewport", true, false).is_empty(),
		"tiada SubViewport dalam peta")
	_semak(not FileAccess.file_exists(FAIL_RADAR),
		"tiada fail data peta dicipta")

	# Nama kapal di sebelah marker kapal.
	_semak((peta.call("senarai_label_kapal") as Array).has("Bintang"),
		"senarai_label_kapal mengandungi nama kapal")
	_semak((peta.call("label_kapal_dilukis") as Array).has("Bintang"),
		"nama kapal dilukis pada peta")
	_semak((peta.call("posisi_marker_kapal_dilukis") as Array).has(kapal.global_position),
		"marker kapal dilukis")

	# Shortcut M buka dan tutup peta (SP/MP guna PintasanPapanKekunci sama).
	peta.call("tutup")
	await get_tree().process_frame
	pintasan = PINTASAN.new()
	pintasan.name = "PintasanMapUji"
	add_child(pintasan)
	await get_tree().process_frame
	await _tekan(KEY_M)
	_semak(bool(peta.call("terbuka")) and not get_tree().paused,
		"M: buka peta tanpa pause")
	await _tekan(KEY_M)
	_semak(not bool(peta.call("terbuka")) and not get_tree().paused,
		"M: tutup peta tanpa pause")

	peta.queue_free()
	await _tunggu(60)
	kapal.queue_free()
	pemain.queue_free()
	biome.queue_free()
	await _tunggu(40)
	if FileAccess.file_exists(FAIL_RADAR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FAIL_RADAR))
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
