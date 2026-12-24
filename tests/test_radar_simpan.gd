extends Node

## Ujian kecil simpan/muat radar Part B (SP) dan data rosak.
## Ujian ini menulis dan memadam user://pemain_radar.json serta
## user://pemain_penanda.json. Ia sentiasa dijalankan dalam proses anak
## dengan XDG_DATA_HOME=/tmp supaya data pengguna sebenar tidak disentuh.

const SKRIP_RADAR := preload("res://scene/ui/MapOverlay.gd")
const FAIL := "user://pemain_radar.json"
const DATA_UJI := "/tmp/radar_simpan_test_data"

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
		"XDG_DATA_HOME=" + DATA_UJI, exe, "--headless", "--path", proj,
		"--scene", "res://tests/test_radar_simpan.tscn",
	]), output, true)
	for b in output:
		printraw(str(b))
	get_tree().quit(kod)


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _ada_subteks(senarai: Array, cari: String) -> bool:
	for t in senarai:
		if str(t).contains(cari):
			return true
	return false


func _tulis(teks: String) -> void:
	var f := FileAccess.open(FAIL, FileAccess.WRITE)
	if f != null:
		f.store_string(teks)
		f.close()


func _hapus() -> void:
	if FileAccess.file_exists(FAIL):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FAIL))


func _peta_baru() -> CanvasLayer:
	var p := SKRIP_RADAR.new()
	add_child(p)
	return p


func _jalan() -> void:
	NetworkManager.aktif = false
	_hapus()

	# 1. Data rosak / lama: mula kosong, tiada crash.
	var rosak := [
		"{rosak", "null", "123", "[]", "{}", "{\"lokal\": \"rosak\"}",
		"{\"lokal\": [1, \"x\"]}", "{\"lokal\": [1, 2, 3]}",
		"{\"lokal\": [999999999, 2]}", "{\"lokal\": [\"1\", 2]}",
	]
	for i in range(rosak.size()):
		_tulis(rosak[i])
		var p := _peta_baru()
		_semak(p.bilangan_sel_diterokai() == 0, "data rosak #%d -> kosong" % i)
		p.free()

	# 2. muat_data_radar menolak bentuk tidak sah tanpa crash.
	var p2 := _peta_baru()
	for mentah in [null, "abc", [1, 2, 3], [1, "x"], [INF, 2], [1, 2, "z", 4]]:
		p2.muat_data_radar(mentah)
		_semak(p2.bilangan_sel_diterokai() == 0, "muat tolak data tidak sah")
	p2.queue_free()

	# 3. Simpan -> muat semula (SP, ikut slot pemain).
	_hapus()
	var p3 := _peta_baru()
	p3._dilalui[Vector2i(10, 20)] = true
	p3._dilalui[Vector2i(-3, 4)] = true
	p3._kotor = true
	p3.simpan_sekarang()
	_semak(FileAccess.file_exists(FAIL), "fail JSON radar lokal ditulis")
	var data = JSON.parse_string(FileAccess.get_file_as_string(FAIL))
	_semak(typeof(data) == TYPE_DICTIONARY, "fail JSON ialah dictionary")
	var kunci: String = p3._kunci_lokal()
	_semak(data.has(kunci), "kunci pemain '%s' wujud" % kunci)
	_semak(typeof(data.get(kunci)) == TYPE_ARRAY and data[kunci].size() == 4,
		"senarai sel flat [x,y,...] disimpan")
	p3.free()

	var p4 := _peta_baru()
	_semak(p4.bilangan_sel_diterokai() == 2, "rekod dimuat semula (2 sel)")
	_semak(p4.sel_diterokai(Vector2(10.5 * 20.0, 20.5 * 20.0)),
		"sel (10,20) terang selepas muat")
	_semak(p4.sel_diterokai(Vector2(-2.5 * 20.0, 4.5 * 20.0)),
		"sel (-3,4) terang selepas muat")
	p4.free()

	# 4. Simpan automatik masa keluar dunia (_exit_tree).
	_hapus()
	var p5 := _peta_baru()
	p5._dilalui[Vector2i(7, 8)] = true
	p5._kotor = true
	p5.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(FileAccess.file_exists(FAIL), "simpan automatik masa keluar dunia")
	var p6 := _peta_baru()
	_semak(p6.bilangan_sel_diterokai() == 1, "rekod keluar dunia dimuat semula")
	p6.free()

	# 5. Part C: cache outline sprite, sempadan kuning dan arah kon pandang.
	var p7 := _peta_baru()
	var spr := Sprite2D.new()
	spr.texture = load("res://scene/astro/Image_701.png")
	p7.add_child(spr)
	var pol1: Array = p7._poligon_untuk_sprite(spr)
	_semak(pol1.size() > 0, "outline sprite dijana dari alpha tekstur")
	_semak(p7.bilangan_cache_outline() == 1, "outline disimpan dalam cache")
	var bukan_kotak := false
	for pol in pol1:
		if pol.size() > 4:
			bukan_kotak = true
	_semak(bukan_kotak, "outline ikut bentuk sprite, bukan kotak collision")
	var pol2: Array = p7._poligon_untuk_sprite(spr)
	_semak(p7.bilangan_cache_outline() == 1 and pol2.size() == pol1.size(),
		"panggilan kedua guna cache outline")
	_semak(SKRIP_RADAR.WARNA_BINGKAI.b > 0.8 and SKRIP_RADAR.WARNA_BINGKAI.g > 0.8
		and SKRIP_RADAR.WARNA_BINGKAI.r < 0.6, "bingkai map ikut tema UI cyan")
	_semak(SKRIP_RADAR.WARNA_LATAR_MAP.r < 0.01 and SKRIP_RADAR.WARNA_LATAR_MAP.g < 0.01
		and SKRIP_RADAR.WARNA_LATAR_MAP.b < 0.01, "latar map hitam")

	var palsu := Node2D.new()
	var s_ang := Sprite2D.new()
	s_ang.name = "SpriteAngkasa"
	palsu.add_child(s_ang)
	p7.add_child(palsu)
	p7._pemain = palsu
	s_ang.rotation = 0.0
	_semak(p7.arah_pandang_pemain().distance_to(Vector2.UP) < 0.01,
		"kon pandang ikut arah atas")
	s_ang.rotation = PI / 2.0
	_semak(p7.arah_pandang_pemain().distance_to(Vector2.RIGHT) < 0.01,
		"kon pandang ikut arah kanan")
	s_ang.rotation = PI
	_semak(p7.arah_pandang_pemain().distance_to(Vector2.DOWN) < 0.01,
		"kon pandang ikut arah bawah")
	p7.buka(null, null, null, Vector2.ZERO, palsu)
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(p7.terbuka(), "panel radar Part C terbuka tanpa pause")
	p7.tutup()
	p7.free()

	# 6. Part D: panel hampir penuh skrin, teks English, pan, wall/door,
	# waypoint simpan/buang dan compass HUD.
	var fail_penanda := "user://pemain_penanda.json"
	if FileAccess.file_exists(fail_penanda):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(fail_penanda))
	var grid := BuildGrid.new()
	grid.set("_tile", {
		Vector2i(0, 0): 1, Vector2i(1, 0): 2, Vector2i(2, 0): 1,
	})
	add_child(grid)
	await get_tree().process_frame

	var p8 := _peta_baru()
	var pemain := CharacterBody2D.new()
	pemain.add_to_group("Player")
	var spr_ang := Sprite2D.new()
	spr_ang.name = "SpriteAngkasa"
	spr_ang.texture = load("res://scene/astro/Image_701.png")
	pemain.add_child(spr_ang)
	add_child(pemain)
	pemain.global_position = Vector2(160.0, 160.0)
	await get_tree().process_frame
	p8.buka(null, null, null, Vector2.ZERO, pemain)
	await get_tree().process_frame
	await get_tree().process_frame
	var vp: Vector2 = get_viewport().get_visible_rect().size
	_semak(p8._akar.size.x >= vp.x - 24.0 and p8._akar.size.y >= vp.y - 24.0,
		"panel map hampir penuh skrin (%.0fx%.0f / %.0fx%.0f)" % [p8._akar.size.x, p8._akar.size.y, vp.x, vp.y])
	var rect_akar: Rect2 = p8._akar.get_global_rect()
	var rect_kanvas: Rect2 = p8._kanvas.get_global_rect()
	var gaya_akar: StyleBox = p8._akar.get_theme_stylebox("panel")
	var tebal_akar := 2.0
	if gaya_akar is StyleBoxFlat:
		tebal_akar = float((gaya_akar as StyleBoxFlat).border_width_left)
	_semak(absf(rect_kanvas.position.x - (rect_akar.position.x + tebal_akar)) <= 0.6
		and absf(rect_kanvas.end.x - (rect_akar.end.x - tebal_akar)) <= 0.6
		and absf(rect_kanvas.end.y - (rect_akar.end.y - tebal_akar)) <= 0.6,
		"kandungan map penuh sampai border dalam panel (kanvas %.1f,%.1f-%.1f,%.1f; panel %.1f,%.1f-%.1f,%.1f)"
		% [rect_kanvas.position.x, rect_kanvas.position.y, rect_kanvas.end.x, rect_kanvas.end.y,
			rect_akar.position.x, rect_akar.position.y, rect_akar.end.x, rect_akar.end.y])
	var src_map_awal: String = FileAccess.get_file_as_string("res://scene/ui/MapOverlay.gd")
	var i_radar_awal := src_map_awal.find("func _lukis_radar")
	var i_radar_awal_end := src_map_awal.find("\nfunc ", i_radar_awal + 5)
	var badan_kanvas: String = src_map_awal.substr(i_radar_awal, i_radar_awal_end - i_radar_awal)
	_semak(not badan_kanvas.contains("WARNA_BINGKAI"),
		"tiada bingkai biru/cyan dalaman dilukis dalam kanvas map")
	_semak(p8._butang_tutup.text == "CLOSE" and p8._butang_tengah.text == ""
		and p8._butang_tengah.icon != null
		and p8._butang_tengah.icon_alignment == HORIZONTAL_ALIGNMENT_CENTER,
		"butang tutup teks CLOSE dan center guna ikon bulat")

	# Wall (1) dan door (2) dikesan dan outline jubin dijana dari tile betul.
	p8._dilalui[Vector2i(0, 0)] = true
	p8._dilalui[Vector2i(0, 1)] = true
	p8._segarkan_objek()
	_semak(p8.senarai_struktur_radar().size() == 3,
		"3 tile wall/door BuildGrid dikesan untuk map")
	_semak(p8.bilangan_struktur_map() >= 1, "wall/door dalam sel diterokai dilukis")
	var pol_wall: Array = p8._poligon_jubin(SKRIP_RADAR.TEKSTUR_DINDING,
		Rect2(0, 0, 64, 64), "W|0")
	var pol_pintu: Array = p8._poligon_jubin(SKRIP_RADAR.TEKSTUR_PINTU,
		Rect2(Vector2.ZERO, SKRIP_RADAR.TEKSTUR_PINTU.get_size()), "D|0")
	_semak(pol_wall.size() > 0 and pol_pintu.size() > 0,
		"outline wall dan door dijana dari tekstur tile")
	_semak(p8.bilangan_cache_jubin() >= 2, "outline wall/door disimpan dalam cache")

	# Pan: center tidak ikut pemain semasa pan; CENTER kembali ke pemain.
	var pusat0: Vector2 = p8._pusat_pandangan()
	p8._mula_seret(Vector2(120.0, 120.0))
	p8._kemas_kini_seret(Vector2(80.0, 100.0))
	p8._selesaikan_seret(Vector2(80.0, 100.0))
	_semak(p8.sedang_dipan(), "map boleh pan dengan drag")
	var pusat_pan: Vector2 = p8._pusat_pandangan()
	_semak(pusat_pan.distance_to(pusat0) > 1.0, "pusat map berubah selepas pan")
	pemain.global_position += Vector2(40.0, 0.0)
	_semak(p8._pusat_pandangan().distance_to(pusat_pan) < 0.01,
		"semasa pan map tidak ikut center player")
	p8.tengah_pada_pemain()
	_semak(not p8.sedang_dipan()
		and p8._pusat_pandangan().distance_to(pemain.global_position) < 0.01,
		"butang ikon lokasi kembali cepat ke posisi player")

	# Waypoint: letak, simpan ikut pemain, muat semula, tekan sama buang.
	var pos_marker := Vector2(420.0, 360.0)
	p8.tetapkan_penanda(pos_marker)
	_semak(p8.ada_penanda() and FileAccess.file_exists(fail_penanda),
		"marker disimpan ke fail JSON lokal")
	p8.free()
	await get_tree().process_frame
	var p9 := _peta_baru()
	_semak(p9.ada_penanda() and p9.posisi_penanda().distance_to(pos_marker) < 0.01,
		"marker dimuat semula ikut pemain")
	p9._pemain = pemain
	p9.buka(null, null, null, Vector2.ZERO, pemain)
	await get_tree().process_frame
	await get_tree().process_frame
	var skrin_marker: Vector2 = p9._skrin_untuk_dunia(pos_marker)
	p9._tekan_peta(skrin_marker)
	_semak(not p9.ada_penanda(), "tekan marker sama buang marker")
	p9._tekan_peta(Vector2(p9._kanvas.size.x * 0.5 + 20.0, p9._kanvas.size.y * 0.5))
	_semak(p9.ada_penanda(), "tekan tempat lain letak marker baharu")
	p9.buang_penanda()
	p9.free()
	await get_tree().process_frame
	var p10 := _peta_baru()
	_semak(not p10.ada_penanda(), "marker dibuang kekal tiada selepas muat semula")

	# Compass HUD: arah betul, ada jarak, hilang bila map dibuka / tiada marker.
	p10._pemain = pemain
	spr_ang.rotation = 0.0
	p10.tetapkan_penanda(pemain.global_position + Vector2(120.0, 0.0))
	p10._kemas_kompas()
	_semak(p10.kompas_aktif(), "compass HUD kelihatan bila map ditutup dan ada marker")
	_semak(absf(p10.sudut_kompas_relatif() - PI / 2.0) < 0.05,
		"compass tunjuk arah kanan bila pemain hadap atas (marker di kanan)")
	_semak(p10.teks_kompas().contains("120"), "compass tunjuk jarak ke marker (%s)" % p10.teks_kompas())
	p10.buka(null, null, null, Vector2.ZERO, pemain)
	await get_tree().process_frame
	_semak(not p10.kompas_aktif(), "compass hilang semasa map dibuka")
	p10.tutup()
	_semak(p10.kompas_aktif(), "compass kembali bila map ditutup")
	p10.buang_penanda()
	_semak(not p10.kompas_aktif(), "compass hilang bila tiada marker")
	p10.free()

	# Fail marker rosak -> tiada marker, tiada crash.
	var frosak := FileAccess.open(fail_penanda, FileAccess.WRITE)
	if frosak != null:
		frosak.store_string("{rosak")
		frosak.close()
	var p11 := _peta_baru()
	_semak(not p11.ada_penanda(), "fail marker rosak -> tiada marker, tiada crash")
	p11.free()

	# 7. Part E: zoom, border merah explore, nama tempat, tema & warna marker.
	var p12 := _peta_baru()
	p12._pemain = pemain
	p12.buka(null, null, null, Vector2.ZERO, pemain)
	await get_tree().process_frame
	await get_tree().process_frame
	var z0: float = p12.zoom_semasa()
	var sk0: float = p12._skala_semasa()
	p12._butang_zoom_masuk.pressed.emit()
	await get_tree().process_frame
	_semak(p12.zoom_semasa() > z0 and p12._skala_semasa() > sk0, "butang + zoom in map")
	p12._butang_zoom_keluar.pressed.emit()
	p12._butang_zoom_keluar.pressed.emit()
	await get_tree().process_frame
	_semak(p12.zoom_semasa() < z0 and p12._skala_semasa() < sk0, "butang - zoom out map")
	var z_simpan: float = p12.zoom_semasa()
	p12.tutup()
	p12.buka(null, null, null, Vector2.ZERO, pemain)
	await get_tree().process_frame
	_semak(absf(p12.zoom_semasa() - z_simpan) < 0.0001, "zoom kekal antara buka tutup map")
	_semak(SKRIP_RADAR.ZOOM_MAKS >= 8.0 and SKRIP_RADAR.ZOOM_LANGKAH > 1.0,
		"zoom in map lebih dekat (maks %.1fx)" % SKRIP_RADAR.ZOOM_MAKS)
	p12._zoom = 1.0
	p12.zoom_masuk()
	for i in 9:
		p12.zoom_masuk()
	_semak(p12.zoom_semasa() > 3.0 and p12.zoom_semasa() <= SKRIP_RADAR.ZOOM_MAKS,
		"zoom in map melepasi had lama 3x (%.2fx)" % p12.zoom_semasa())
	for i in 40:
		p12.zoom_masuk()
	_semak(absf(p12.zoom_semasa() - SKRIP_RADAR.ZOOM_MAKS) < 0.001, "zoom ada had atas")
	for i in 80:
		p12.zoom_keluar()
	_semak(absf(p12.zoom_semasa() - SKRIP_RADAR.ZOOM_MIN) < 0.001, "zoom ada had bawah")

	p12._dilalui.clear()
	p12._dilalui[Vector2i(0, 0)] = true
	_semak(p12.kira_sisi_sempadan_explore() == 4, "satu sel explore ada 4 sisi border merah")
	p12._dilalui[Vector2i(1, 0)] = true
	_semak(p12.kira_sisi_sempadan_explore() == 6, "dua sel bersebelahan kongsi border merah")
	_semak(SKRIP_RADAR.WARNA_BORDER_EXPLORE.r > 0.9 and SKRIP_RADAR.WARNA_BORDER_EXPLORE.g < 0.4
		and SKRIP_RADAR.WARNA_BORDER_EXPLORE.b < 0.4, "border kawasan explore berwarna merah")
	var src_radar: String = FileAccess.get_file_as_string("res://scene/ui/MapOverlay.gd")
	var i_ex := src_radar.find("func _lukis_kawasan_explore")
	var i_ex_end := src_radar.find("\nfunc ", i_ex + 5)
	var badan_explore: String = src_radar.substr(i_ex, i_ex_end - i_ex)
	_semak(badan_explore.contains("WARNA_BORDER_EXPLORE") and badan_explore.contains("draw_line"),
		"sempadan merah bergerigi masih dilukis pada kawasan explore")
	var i_radar := src_radar.find("func _lukis_radar")
	var i_radar_end := src_radar.find("\nfunc ", i_radar + 5)
	var badan_radar: String = src_radar.substr(i_radar, i_radar_end - i_radar)
	_semak(not badan_radar.contains("WARNA_BINGKAI"),
		"tiada bingkai cyan dalam kanvas map")

	var label_tempat: Array = p12.label_tempat_map()
	_semak(label_tempat.size() == 2 and str(label_tempat[0].get("nama")) == "The Gate"
		and str(label_tempat[1].get("nama")) == "The Aqua Husk",
		"hanya dua nama tempat: The Gate dan The Aqua Husk")
	var teks_ui: Array = []
	for anak in p12._akar.find_children("*", "Label", true, false):
		teks_ui.append((anak as Label).text)
	for anak in p12._akar.find_children("*", "Button", true, false):
		teks_ui.append((anak as Button).text)
	_semak(teks_ui.has("MAP") and not _ada_subteks(teks_ui, "RADAR"),
		"tajuk MAP sahaja, tiada tajuk RADAR")
	_semak(not _ada_subteks(teks_ui, "Dark") and not _ada_subteks(teks_ui, "Drag")
		and not _ada_subteks(teks_ui, "Click"), "tiada teks penerangan dalam map")
	_semak(p12._butang_zoom_masuk.text == "+" and p12._butang_zoom_keluar.text == "-",
		"butang zoom + dan - dalam English")
	var gaya_panel: StyleBox = p12._akar.get_theme_stylebox("panel")
	_semak(gaya_panel != null and gaya_panel.border_color.b > gaya_panel.border_color.r,
		"panel map ikut tema UI sedia ada (border cyan)")

	# Marker warna: player biru, kapal hijau + nama, mob merah.
	_semak(SKRIP_RADAR.WARNA_PEMAIN.b > SKRIP_RADAR.WARNA_PEMAIN.r, "marker player biru")
	_semak(SKRIP_RADAR.WARNA_KAPAL.g > SKRIP_RADAR.WARNA_KAPAL.r
		and SKRIP_RADAR.WARNA_KAPAL.g > SKRIP_RADAR.WARNA_KAPAL.b, "marker kapal hijau")
	_semak(SKRIP_RADAR.WARNA_MOB.r > SKRIP_RADAR.WARNA_MOB.g
		and SKRIP_RADAR.WARNA_MOB.r > SKRIP_RADAR.WARNA_MOB.b, "marker mob merah")
	var skrip_kapal := GDScript.new()
	skrip_kapal.source_code = "extends Node2D\nvar nama_kapal: String = \"Bintang\"\n"
	skrip_kapal.reload()
	var kapal := Node2D.new()
	kapal.set_script(skrip_kapal)
	kapal.add_to_group("Spaceship")
	var spr_k := Sprite2D.new()
	spr_k.texture = load("res://scene/astro/Image_701.png")
	kapal.add_child(spr_k)
	add_child(kapal)
	kapal.global_position = pemain.global_position + Vector2(60.0, 0.0)
	var mob := Node2D.new()
	mob.add_to_group("enemy")
	var spr_m := Sprite2D.new()
	spr_m.texture = load("res://scene/astro/Image_701.png")
	mob.add_child(spr_m)
	add_child(mob)
	mob.global_position = pemain.global_position + Vector2(0.0, 60.0)
	await get_tree().process_frame
	p12._dilalui.clear()
	p12._dilalui[Vector2i(floori(kapal.global_position.x / 20.0), floori(kapal.global_position.y / 20.0))] = true
	p12._dilalui[Vector2i(floori(mob.global_position.x / 20.0), floori(mob.global_position.y / 20.0))] = true
	p12._segarkan_objek()
	_semak(p12.jenis_objek(kapal) == "kapal" and p12.jenis_objek(mob) == "mob",
		"jenis marker kapal dan mob dikesan")
	_semak(p12.warna_objek("kapal") == SKRIP_RADAR.WARNA_KAPAL
		and p12.warna_objek("mob") == SKRIP_RADAR.WARNA_MOB, "warna outline ikut jenis marker")
	_semak(p12.senarai_label_kapal().has("Bintang"),
		"nama kapal dipaparkan di sebelah marker hijau")
	p12._kanvas.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	p12.tutup()
	p12.free()

	# 8. Part F: dinding/struktur statik level (The Gate / The Aqua Husk).
	var dinding_gate := StaticBody2D.new()
	dinding_gate.name = "DindingGateUji"
	dinding_gate.collision_layer = 3
	var cs_gate := CollisionShape2D.new()
	var rect_gate := RectangleShape2D.new()
	rect_gate.size = Vector2(80.0, 20.0)
	cs_gate.shape = rect_gate
	dinding_gate.add_child(cs_gate)
	add_child(dinding_gate)
	dinding_gate.global_position = pemain.global_position + Vector2(-60.0, -40.0)
	var dinding_aqua := StaticBody2D.new()
	dinding_aqua.name = "DindingAquaUji"
	dinding_aqua.collision_layer = 2
	var cp_aqua := CollisionPolygon2D.new()
	cp_aqua.polygon = PackedVector2Array([
		Vector2(-20.0, -20.0), Vector2(20.0, -20.0),
		Vector2(20.0, 20.0), Vector2(-20.0, 20.0),
	])
	dinding_aqua.add_child(cp_aqua)
	add_child(dinding_aqua)
	dinding_aqua.global_position = pemain.global_position + Vector2(40.0, 40.0)
	var perabot_statik := StaticBody2D.new()
	perabot_statik.add_to_group("Furniture")
	perabot_statik.collision_layer = 2
	var cs_perabot := CollisionShape2D.new()
	var rect_perabot := RectangleShape2D.new()
	rect_perabot.size = Vector2(30.0, 30.0)
	cs_perabot.shape = rect_perabot
	perabot_statik.add_child(cs_perabot)
	add_child(perabot_statik)
	perabot_statik.global_position = pemain.global_position + Vector2(100.0, -80.0)
	await get_tree().process_frame
	var p13 := _peta_baru()
	p13._pemain = pemain
	p13.buka(null, null, null, Vector2.ZERO, pemain)
	await get_tree().process_frame
	p13._dilalui.clear()
	for titik in [dinding_gate.global_position, dinding_aqua.global_position,
			perabot_statik.global_position, Vector2(8.0, 8.0), Vector2(24.0, 8.0), Vector2(40.0, 8.0)]:
		var sel := Vector2i(floori(titik.x / 20.0), floori(titik.y / 20.0))
		p13._dilalui[sel] = true
	p13._segarkan_objek()
	await get_tree().process_frame
	_semak(p13.struktur_statikk_siap(), "cache struktur statik siap pada pembinaan pertama")
	var bil_seg: int = p13.bilangan_segmen_struktur_statikk()
	_semak(bil_seg > 0, "segmen struktur statik dijana dari collision (%d)" % bil_seg)
	_semak(p13.kira_segmen_struktur_statikk_terlihat() > 0,
		"struktur statik dalam sel explore dilukis pada map")
	var dekat_gate := 0
	var dekat_aqua := 0
	var dekat_perabot := 0
	for s in p13.segmen_struktur_statikk():
		var mid: Vector2 = ((s[0] as Vector2) + (s[1] as Vector2)) * 0.5
		if mid.distance_to(dinding_gate.global_position) < 120.0:
			dekat_gate += 1
		if mid.distance_to(dinding_aqua.global_position) < 120.0:
			dekat_aqua += 1
		if mid.distance_to(perabot_statik.global_position) < 40.0:
			dekat_perabot += 1
	_semak(dekat_gate > 0 and dekat_aqua > 0,
		"collision bentuk dan poligon level diambil sebagai dinding map")
	_semak(dekat_perabot == 0, "perabot (objek) tidak diulang sebagai struktur statik")
	# Cache tidak dibina semula: bodi statik baharu selepas cache tidak ditambah.
	var dinding_lewat := StaticBody2D.new()
	dinding_lewat.collision_layer = 2
	var cs_lewat := CollisionShape2D.new()
	var rect_lewat := RectangleShape2D.new()
	rect_lewat.size = Vector2(20.0, 20.0)
	cs_lewat.shape = rect_lewat
	dinding_lewat.add_child(cs_lewat)
	add_child(dinding_lewat)
	dinding_lewat.global_position = pemain.global_position + Vector2(-100.0, 100.0)
	await get_tree().process_frame
	p13._segarkan_objek()
	_semak(p13.bilangan_segmen_struktur_statikk() == bil_seg,
		"cache struktur statik dibina sekali sahaja (tidak berat)")
	_semak(p13.bilangan_struktur_map() >= 3,
		"wall/door BuildGrid masih dilukis bersama struktur statik")
	p13._kanvas.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	p13.tutup()
	p13.free()
	dinding_gate.queue_free()
	dinding_aqua.queue_free()
	perabot_statik.queue_free()
	dinding_lewat.queue_free()
	kapal.queue_free()
	mob.queue_free()
	pemain.queue_free()
	grid.queue_free()
	await get_tree().process_frame

	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
