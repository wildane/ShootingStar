extends Node

## Ujian kecil simpan/muat radar Part B (SP) dan data rosak.
## Jalankan dengan XDG_DATA_HOME=/tmp/... supaya fail pemain sebenar tidak disentuh.

const SKRIP_RADAR := preload("res://scene/ui/MapOverlay.gd")
const FAIL := "user://pemain_radar.json"

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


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
	_semak(SKRIP_RADAR.WARNA_SEMPADAN.r > 0.9 and SKRIP_RADAR.WARNA_SEMPADAN.g > 0.7
		and SKRIP_RADAR.WARNA_SEMPADAN.b < 0.4, "sempadan map berwarna kuning")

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
	_semak(p8._butang_tutup.text == "CLOSE" and p8._butang_tengah.text == "CENTER",
		"teks UI map dalam English (CLOSE / CENTER)")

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
		"butang CENTER kembali cepat ke posisi player")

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
	pemain.queue_free()
	grid.queue_free()
	await get_tree().process_frame

	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
