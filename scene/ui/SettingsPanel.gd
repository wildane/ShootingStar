class_name SettingsPanel
extends VBoxContainer

## Bahagian Sound dalam menu Settings (UI English, gaya panel sedia ada).
## Slider di tengah = 100% (aras asal). Semua perubahan disimpan oleh Sfx
## setempat klien; tiada apa-apa dihantar ke server.

signal kembali

const TemaPerabotRef := preload("res://scene/ui/TemaPerabot.gd")
const PERATUS_MIN: float = 0.0
const PERATUS_TENGAH: float = 100.0
const PERATUS_MAX: float = 200.0

var slider_muzik: HSlider
var slider_sfx: HSlider
var butang_muzik: Button
var butang_sfx: Button
var nilai_muzik: Label
var nilai_sfx: Label


class PenandaTengah extends Control:
	var warna: Color = Color(1.0, 1.0, 1.0, 0.95)

	func _draw() -> void:
		if size.x <= 0.0 or size.y <= 0.0:
			return
		var x: float = size.x * 0.5
		draw_line(Vector2(x, 0.0), Vector2(x, size.y), warna, 2.0, true)
		draw_circle(Vector2(x, size.y * 0.5), 2.6, warna)


func _ready() -> void:
	theme = TemaPerabotRef.bina_tema()
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	alignment = BoxContainer.ALIGNMENT_CENTER

	var tajuk := Label.new()
	tajuk.name = "TajukSettings"
	tajuk.text = "SETTINGS"
	tajuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tajuk.add_theme_font_size_override("font_size", 13)
	add_child(tajuk)

	var bahagian := Label.new()
	bahagian.name = "TajukSound"
	bahagian.text = "SOUND"
	bahagian.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bahagian.add_theme_font_size_override("font_size", 10)
	add_child(bahagian)

	_bina_kawalan(true, "Ambient Music", "Muzik")
	_bina_kawalan(false, "Sound Effects", "Sfx")

	var rehat := Control.new()
	rehat.custom_minimum_size = Vector2(0, 2)
	add_child(rehat)

	var butang_kembali := Button.new()
	butang_kembali.name = "ButangKembali"
	butang_kembali.text = "Back"
	butang_kembali.custom_minimum_size = Vector2(0, 27)
	butang_kembali.add_theme_font_size_override("font_size", 10)
	butang_kembali.pressed.connect(func() -> void: kembali.emit())
	add_child(butang_kembali)

	sync_dari_sfx()


func _bina_kawalan(is_muzik: bool, judul: String, akhiran: String) -> void:
	var baris := HBoxContainer.new()
	baris.name = "Baris" + akhiran
	baris.add_theme_constant_override("separation", 4)
	add_child(baris)

	var label := Label.new()
	label.name = "Label" + akhiran
	label.text = judul
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 9)
	baris.add_child(label)

	var nilai := Label.new()
	nilai.name = "Nilai" + akhiran
	nilai.text = "100%"
	nilai.custom_minimum_size = Vector2(32, 0)
	nilai.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	nilai.add_theme_font_size_override("font_size", 8)
	baris.add_child(nilai)

	var butang := Button.new()
	butang.name = "Butang" + akhiran
	butang.text = "On"
	butang.custom_minimum_size = Vector2(38, 23)
	butang.add_theme_font_size_override("font_size", 9)
	butang.pressed.connect(_tekan_onoff.bind(is_muzik))
	baris.add_child(butang)

	var bekas := Control.new()
	bekas.name = "BekasSlider" + akhiran
	bekas.custom_minimum_size = Vector2(0, 20)
	bekas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(bekas)

	var slider := HSlider.new()
	slider.name = "Slider" + akhiran
	slider.min_value = PERATUS_MIN
	slider.max_value = PERATUS_MAX
	slider.step = 1.0
	slider.value = PERATUS_TENGAH
	slider.custom_minimum_size = Vector2(0, 20)
	slider.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gaya_slider(slider)
	slider.value_changed.connect(_ubah_slider.bind(is_muzik))
	bekas.add_child(slider)

	var penanda := PenandaTengah.new()
	penanda.name = "Penanda" + akhiran
	penanda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	penanda.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bekas.add_child(penanda)

	if is_muzik:
		slider_muzik = slider
		butang_muzik = butang
		nilai_muzik = nilai
	else:
		slider_sfx = slider
		butang_sfx = butang
		nilai_sfx = nilai


func _gaya_slider(slider: HSlider) -> void:
	var trek := StyleBoxFlat.new()
	trek.bg_color = Color(0.03, 0.09, 0.14, 0.95)
	trek.border_color = Color(0.36, 0.9, 1, 0.55)
	trek.set_border_width_all(1)
	trek.set_corner_radius_all(3)
	trek.content_margin_top = 3.0
	trek.content_margin_bottom = 3.0
	var isi := trek.duplicate() as StyleBoxFlat
	isi.bg_color = Color(0.36, 0.9, 1, 0.85)
	isi.border_color = Color(0.5, 0.97, 1, 0.95)
	slider.add_theme_stylebox_override("slider", trek)
	slider.add_theme_stylebox_override("grabber_area", isi)
	slider.add_theme_stylebox_override("grabber_area_highlight", isi)
	var ikon := _ikon_grabber()
	if ikon != null:
		slider.add_theme_icon_override("grabber", ikon)
		slider.add_theme_icon_override("grabber_highlight", ikon)
		slider.add_theme_icon_override("grabber_disabled", ikon)


func _ikon_grabber() -> ImageTexture:
	var saiz: int = 14
	var img := Image.create(saiz, saiz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var pusat := Vector2(saiz * 0.5, saiz * 0.5)
	for y in saiz:
		for x in saiz:
			var d: float = Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(pusat)
			if d <= 4.5:
				img.set_pixel(x, y, Color(0.85, 0.98, 1, 1))
			elif d <= 6.2:
				img.set_pixel(x, y, Color(0.36, 0.9, 1, 1))
	return ImageTexture.create_from_image(img)


func _ubah_slider(nilai_baru: float, is_muzik: bool) -> void:
	if is_muzik:
		Sfx.tetapkan_volum_muzik(nilai_baru)
	else:
		Sfx.tetapkan_volum_sfx(nilai_baru)
	sync_dari_sfx()


func _tekan_onoff(is_muzik: bool) -> void:
	if is_muzik:
		Sfx.tetapkan_muzik_nyala(not Sfx.muzik_nyala())
	else:
		Sfx.tetapkan_sfx_nyala(not Sfx.sfx_nyala())
	sync_dari_sfx()


## Selaraskan kawalan UI dengan nilai Sfx semasa (dipanggil setiap kali panel dibuka).
func sync_dari_sfx() -> void:
	if slider_muzik != null:
		slider_muzik.set_value_no_signal(Sfx.peratus_muzik())
		nilai_muzik.text = "%d%%" % int(round(Sfx.peratus_muzik()))
		butang_muzik.text = "On" if Sfx.muzik_nyala() else "Off"
	if slider_sfx != null:
		slider_sfx.set_value_no_signal(Sfx.peratus_sfx())
		nilai_sfx.text = "%d%%" % int(round(Sfx.peratus_sfx()))
		butang_sfx.text = "On" if Sfx.sfx_nyala() else "Off"
