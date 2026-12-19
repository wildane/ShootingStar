extends Node2D

## Ujian Bug 002-3: versi V1.001 di bucu kanan bawah main menu, saiz skrin 280x480.
const VERSI := preload("res://scene/ui/VersiGame.gd")
const MENU := preload("res://scene/main_menu/main_menu.tscn")

var lulus: bool = true

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _ready() -> void:
	call_deferred("_jalan")

func _jalan() -> void:
	# Paksa tetingkap ujian kepada saiz iPhone Xogot 280x480.
	get_window().size = Vector2i(280, 480)
	await get_tree().process_frame
	_semak(str(VERSI.VERSI) == "V1.001", "M1: satu sumber versi VersiGame.VERSI = V1.001 (%s)" % str(VERSI.VERSI))
	var menu = MENU.instantiate()
	add_child(menu)
	await _tunggu(150)
	var label: Label = menu.find_child("LabelVersi", true, false) as Label
	_semak(label != null and label.visible, "M2: label versi wujud dan kelihatan di main menu")
	if label == null:
		_free(menu)
		return
	_semak(label.text == "V1.001", "M3: teks versi dipaparkan = V1.001 (%s)" % label.text)
	var saiz_skrin := Vector2(280.0, 480.0)
	_semak(get_viewport().get_visible_rect().size.is_equal_approx(saiz_skrin),
		"M4: saiz viewport 280x480 (%s)" % str(get_viewport().get_visible_rect().size))
	var r := label.get_global_rect()
	_semak(r.position.x >= 0.0 and r.position.y >= 0.0 and r.end.x <= 280.01 and r.end.y <= 480.01,
		"M5: label versi berada dalam skrin 280x480 (rect %s)" % str(r))
	_semak(r.end.x >= 264.0 and r.end.y >= 468.0 and r.position.y >= 440.0,
		"M6: label versi dekat bucu kanan bawah (x=%.1f..%.1f, y=%.1f..%.1f)" % [r.position.x, r.end.x, r.position.y, r.end.y])
	var saiz_fon: int = label.get_theme_font_size("font_size")
	var lebar_teks: float = label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, saiz_fon).x
	_semak(saiz_fon <= 10 and lebar_teks <= r.size.x + 0.5 and r.size.y >= float(saiz_fon) + 4.0,
		"M7: teks kecil dan tidak terpotong (fon %d, lebar teks %.1f <= %.1f)" % [saiz_fon, lebar_teks, r.size.x])
	_semak(label.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"M8: label versi tidak menyekat sentuhan (mouse_filter IGNORE)")

	# Tidak bertindih dengan butang menu utama.
	var kotak := menu.find_child("Kotak", true, false) as Control
	var nama_btn := ["Teruskan", "PermainanBaru", "Muat", "Multiplayer"]
	var tiada_tindih := true
	for nama in nama_btn:
		var b := kotak.find_child(nama, true, false) as Control
		if b == null or b.get_global_rect().intersects(r):
			tiada_tindih = false
			print("  tindih: ", nama, " rect=", b.get_global_rect() if b != null else Rect2())
	_semak(tiada_tindih, "M9: label versi tidak menutup mana-mana butang menu")

	# Butang menu masih boleh ditekan: tekan Load Game -> halaman Muat, kemudian Back.
	var btn_muat := kotak.find_child("Muat", true, false) as Button
	var halaman_menu := menu.find_child("HalamanMenu", true, false) as Control
	var halaman_muat := menu.find_child("HalamanMuat", true, false) as Control
	var btn_kembali := halaman_muat.find_child("Kembali", true, false) as Button
	btn_muat.pressed.emit()
	await _tunggu(80)
	_semak(bool(halaman_muat.visible) and not bool(halaman_menu.visible),
		"M10: butang Load Game masih boleh ditekan dan buka halaman Muat")
	btn_kembali.pressed.emit()
	await _tunggu(80)
	_semak(bool(halaman_menu.visible) and not bool(halaman_muat.visible),
		"M11: butang Back masih berfungsi dan kembali ke main menu")
	_semak(label.visible and label.text == "V1.001", "M12: versi kekal kelihatan selepas navigasi menu")
	_free(menu)
	await get_tree().process_frame
	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)

func _free(menu: Node) -> void:
	menu.queue_free()
