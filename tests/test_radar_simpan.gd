extends Node

## Ujian peta ringan (UI, zoom, pan, waypoint & kompas) dan pengesahan tiada
## radar scan / simpan data scan. Marker waypoint kekal client-side.
## Ujian ini menulis dan memadam user://pemain_penanda.json; ia berjalan
## dalam proses anak dengan XDG_DATA_HOME=/tmp supaya data pengguna selamat.

const SKRIP_PETA := preload("res://scene/ui/MapOverlay.gd")
const FAIL_PENANDA := "user://pemain_penanda.json"
const FAIL_RADAR := "user://pemain_radar.json"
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
		"XDG_DATA_HOME=" + DATA_UJI, exe, "--headless", "--audio-driver", "Dummy",
		"--path", proj, "--scene", "res://tests/test_radar_simpan.tscn",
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


func _hapus(nama_fail: String) -> void:
	if FileAccess.file_exists(nama_fail):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(nama_fail))


func _peta_baru() -> CanvasLayer:
	var p := SKRIP_PETA.new()
	add_child(p)
	return p


func _jalan() -> void:
	await get_tree().process_frame
	NetworkManager.aktif = false
	_hapus(FAIL_PENANDA)
	_hapus(FAIL_RADAR)

	# 1. Tiada radar scan/explore/simpan data scan.
	var p0 := _peta_baru()
	await get_tree().process_frame
	_semak(p0.get("_dilalui") == null and p0.get("_pos_scan") == null
		and p0.get("_kotor") == null, "peta tiada state data explore/scan")
	_semak(not p0.has_method("paksa_scan") and not p0.has_method("_rekod_scan")
		and not p0.has_method("data_radar") and not p0.has_method("muat_data_radar")
		and not p0.has_method("simpan_sekarang"), "tiada API radar/simpan scan")
	_semak(p0.find_children("*", "SubViewport", true, false).is_empty(),
		"tiada SubViewport dalam peta")
	_semak(not p0.is_processing() or p0.terbuka() == false, "peta tertutup tidak memproses lukisan")
	p0.free()
	_semak(not FileAccess.file_exists(FAIL_RADAR), "tiada fail pemain_radar.json dicipta")

	# 2. Panel hampir penuh skrin, tema dan butang English.
	var pemain := CharacterBody2D.new()
	pemain.add_to_group("Player")
	var spr_ang := Sprite2D.new()
	spr_ang.name = "SpriteAngkasa"
	spr_ang.texture = load("res://scene/astro/Image_701.png")
	pemain.add_child(spr_ang)
	add_child(pemain)
	pemain.global_position = Vector2(160.0, 160.0)
	await get_tree().process_frame
	var p1 := _peta_baru()
	p1.buka(null, null, null, Vector2.ZERO, pemain)
	await get_tree().process_frame
	await get_tree().process_frame
	var vp: Vector2 = get_viewport().get_visible_rect().size
	_semak(p1._akar.size.x >= vp.x - 24.0 and p1._akar.size.y >= vp.y - 24.0,
		"panel map hampir penuh skrin (%.0fx%.0f / %.0fx%.0f)" % [p1._akar.size.x, p1._akar.size.y, vp.x, vp.y])
	var rect_akar: Rect2 = p1._akar.get_global_rect()
	var rect_kanvas: Rect2 = p1._kanvas.get_global_rect()
	var gaya_akar: StyleBox = p1._akar.get_theme_stylebox("panel")
	var tebal_akar := 2.0
	if gaya_akar is StyleBoxFlat:
		tebal_akar = float((gaya_akar as StyleBoxFlat).border_width_left)
	_semak(absf(rect_kanvas.position.x - (rect_akar.position.x + tebal_akar)) <= 0.6
		and absf(rect_kanvas.end.x - (rect_akar.end.x - tebal_akar)) <= 0.6
		and absf(rect_kanvas.end.y - (rect_akar.end.y - tebal_akar)) <= 0.6,
		"kandungan map penuh sampai border dalam panel")
	_semak(p1._butang_tutup.text == "CLOSE" and p1._butang_tengah.text == ""
		and p1._butang_tengah.icon != null
		and p1._butang_tengah.icon_alignment == HORIZONTAL_ALIGNMENT_CENTER,
		"butang tutup CLOSE dan center guna ikon bulat")
	_semak(p1.terbuka(), "panel peta terbuka tanpa pause")

	# 3. Pan & center.
	var pusat0: Vector2 = p1._pusat_pandangan()
	p1._mula_seret(Vector2(120.0, 120.0))
	p1._kemas_kini_seret(Vector2(80.0, 100.0))
	p1._selesaikan_seret(Vector2(80.0, 100.0))
	_semak(p1.sedang_dipan(), "map boleh pan dengan drag")
	var pusat_pan: Vector2 = p1._pusat_pandangan()
	_semak(pusat_pan.distance_to(pusat0) > 1.0, "pusat map berubah selepas pan")
	pemain.global_position += Vector2(40.0, 0.0)
	_semak(p1._pusat_pandangan().distance_to(pusat_pan) < 0.01,
		"semasa pan map tidak ikut center player")
	p1.tengah_pada_pemain()
	_semak(not p1.sedang_dipan()
		and p1._pusat_pandangan().distance_to(pemain.global_position) < 0.01,
		"butang ikon lokasi kembali cepat ke posisi player")

	# 4. Zoom: butang, kekal, had.
	var z0: float = p1.zoom_semasa()
	var sk0: float = p1._skala_semasa()
	p1._butang_zoom_masuk.pressed.emit()
	_semak(p1.zoom_semasa() > z0 and p1._skala_semasa() > sk0, "butang + zoom in map")
	p1._butang_zoom_keluar.pressed.emit()
	p1._butang_zoom_keluar.pressed.emit()
	_semak(p1.zoom_semasa() < z0 and p1._skala_semasa() < sk0, "butang - zoom out map")
	var z_simpan: float = p1.zoom_semasa()
	p1.tutup()
	p1.buka(null, null, null, Vector2.ZERO, pemain)
	await get_tree().process_frame
	_semak(absf(p1.zoom_semasa() - z_simpan) < 0.0001, "zoom kekal antara buka tutup map")
	for i in 40:
		p1.zoom_masuk()
	_semak(absf(p1.zoom_semasa() - SKRIP_PETA.ZOOM_MAKS) < 0.001, "zoom ada had atas")
	for i in 80:
		p1.zoom_keluar()
	_semak(absf(p1.zoom_semasa() - SKRIP_PETA.ZOOM_MIN) < 0.001, "zoom ada had bawah")

	# 5. Teks UI: MAP sahaja, hanya label The Gate.
	var teks_ui: Array = []
	for anak in p1._akar.find_children("*", "Label", true, false):
		teks_ui.append((anak as Label).text)
	for anak in p1._akar.find_children("*", "Button", true, false):
		teks_ui.append((anak as Button).text)
	_semak(teks_ui.has("MAP") and not _ada_subteks(teks_ui, "RADAR"),
		"tajuk MAP sahaja, tiada tajuk RADAR")
	_semak(not _ada_subteks(teks_ui, "Dark") and not _ada_subteks(teks_ui, "Drag")
		and not _ada_subteks(teks_ui, "Click") and not _ada_subteks(teks_ui, "Aqua"),
		"tiada teks penerangan/label lain dalam map")
	_semak(p1._butang_zoom_masuk.text == "+" and p1._butang_zoom_keluar.text == "-",
		"butang zoom + dan - dalam English")
	var gaya_panel: StyleBox = p1._akar.get_theme_stylebox("panel")
	_semak(gaya_panel != null and gaya_panel.bg_color.r < 0.01
			and gaya_panel.bg_color.g < 0.01 and gaya_panel.bg_color.b < 0.01,
		"panel map berlatar hitam")
	_semak(gaya_panel != null and gaya_panel.border_color.r > 0.8
			and gaya_panel.border_color.g < 0.5 and gaya_panel.border_color.b < 0.5,
		"panel map bersempadan merah")
	var label_tempat: Array = p1.label_tempat_map()
	_semak(label_tempat.size() == 1 and str(label_tempat[0].get("nama", "")) == "The Gate",
		"hanya satu label tempat: The Gate")
	_semak(SKRIP_PETA.WARNA_PEMAIN.b > SKRIP_PETA.WARNA_PEMAIN.r, "marker player biru")
	_semak(SKRIP_PETA.WARNA_KAPAL.g > SKRIP_PETA.WARNA_KAPAL.r
		and SKRIP_PETA.WARNA_KAPAL.g > SKRIP_PETA.WARNA_KAPAL.b, "marker kapal hijau")
	_semak(SKRIP_PETA.WARNA_LATAR_MAP.r < 0.01 and SKRIP_PETA.WARNA_LATAR_MAP.g < 0.01
		and SKRIP_PETA.WARNA_LATAR_MAP.b < 0.01, "latar map hitam")
	_semak(SKRIP_PETA.WARNA_BINGKAI.r > 0.8 and SKRIP_PETA.WARNA_BINGKAI.g < 0.5
		and SKRIP_PETA.WARNA_BINGKAI.b < 0.5, "bingkai map merah")

	# 6. Waypoint: letak, simpan ikut pemain, muat semula, tekan sama buang.
	var pos_marker := Vector2(420.0, 360.0)
	p1.tetapkan_penanda(pos_marker)
	_semak(p1.ada_penanda() and FileAccess.file_exists(FAIL_PENANDA),
		"marker disimpan ke fail JSON lokal")
	p1.free()
	await get_tree().process_frame
	var p2 := _peta_baru()
	_semak(p2.ada_penanda() and p2.posisi_penanda().distance_to(pos_marker) < 0.01,
		"marker dimuat semula ikut pemain")
	p2._pemain = pemain
	p2.buka(null, null, null, Vector2.ZERO, pemain)
	await get_tree().process_frame
	await get_tree().process_frame
	var skrin_marker: Vector2 = p2._skrin_untuk_dunia(pos_marker)
	p2._tekan_peta(skrin_marker)
	_semak(not p2.ada_penanda(), "tekan marker sama buang marker")
	p2._tekan_peta(Vector2(p2._kanvas.size.x * 0.5 + 20.0, p2._kanvas.size.y * 0.5))
	_semak(p2.ada_penanda(), "tekan tempat lain letak marker baharu")
	p2.buang_penanda()
	p2.free()
	await get_tree().process_frame
	var p3 := _peta_baru()
	_semak(not p3.ada_penanda(), "marker dibuang kekal tiada selepas muat semula")

	# 7. Compass HUD: arah betul, ada jarak, hilang bila map dibuka / tiada marker.
	p3._pemain = pemain
	spr_ang.rotation = 0.0
	p3.tetapkan_penanda(pemain.global_position + Vector2(120.0, 0.0))
	p3._kemas_kompas()
	_semak(p3.kompas_aktif(), "compass HUD kelihatan bila map ditutup dan ada marker")
	_semak(absf(p3.sudut_kompas_relatif() - PI / 2.0) < 0.05,
		"compass tunjuk arah kanan bila pemain hadap atas (marker di kanan)")
	_semak(p3.teks_kompas().contains("120"), "compass tunjuk jarak ke marker (%s)" % p3.teks_kompas())
	p3.buka(null, null, null, Vector2.ZERO, pemain)
	await get_tree().process_frame
	_semak(not p3.kompas_aktif(), "compass hilang semasa map dibuka")
	p3.tutup()
	_semak(p3.kompas_aktif(), "compass kembali bila map ditutup")
	p3.buang_penanda()
	_semak(not p3.kompas_aktif(), "compass hilang bila tiada marker")
	p3.free()

	# Fail marker rosak -> tiada marker, tiada crash.
	var frosak := FileAccess.open(FAIL_PENANDA, FileAccess.WRITE)
	if frosak != null:
		frosak.store_string("{rosak")
		frosak.close()
	var p4 := _peta_baru()
	_semak(not p4.ada_penanda(), "fail marker rosak -> tiada marker, tiada crash")
	p4.free()
	_hapus(FAIL_PENANDA)

	# 8. Tiada simpanan radar sepanjang ujian.
	_semak(not FileAccess.file_exists(FAIL_RADAR), "tiada fail pemain_radar.json selepas semua operasi")
	pemain.queue_free()
	await get_tree().process_frame
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
