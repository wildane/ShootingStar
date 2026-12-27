class_name PlayerCreation
extends Control

## Skrin player creation SP/MP selepas tekan New Game. Kawalan duduk terus
## atas latar gelap penuh skrin (opaque) yang menutup menu di belakang, tanpa
## panel/border. Pilihan dihantar
## melalui isyarat `disahkan` selepas pemain tekan Yes pada popup Confirm
## Character. Style kepala berlapis (kulit + rambut) ditukar dengan anak panah
## kiri/kanan ikut jantina semasa (36 lelaki / 43 perempuan); tiada scrollbar.

signal disahkan(profil: Dictionary)
signal dibatalkan

const ProfilRef := preload("res://scene/ui/ProfilPemain.gd")
const TemaPerabotRef := preload("res://scene/ui/TemaPerabot.gd")
const SafeArea := preload("res://scene/ui/SafeArea.gd")
const SHADER_WARNA_KEPALA := preload("res://scene/ui/warna_kepala.gdshader")
const TEKS_BARIS_1: String = "You have been transferred to another world."
const TEKS_BARIS_2: String = "Please state your name and your look."
const TEKS_PEMBUKA: String = TEKS_BARIS_1 + "\n" + TEKS_BARIS_2
## Jidar skrin tetap (kawalan terus atas latar gelap penuh, tiada panel).
const JIDAR_KIRI_KANAN: float = 16.0
const JIDAR_ATAS: float = 14.0
const JIDAR_BAWAH: float = 14.0
const SELA_SUSUN: int = 4
## Semua PNG kepala berukuran 300 x 340; preview ikut nisbah supaya PNG penuh
## kelihatan tanpa terpotong dan skala sama untuk semua style.
const NISBAH_KEPALA: float = 300.0 / 340.0
const SAIZ_PRATONTON: float = 140.0
const SAIZ_PRATONTON_POPUP: float = 112.0
const LAJUR_RAMBUT: int = 8
const SELA_SWATCH_RAMBUT: int = 7
const SELA_BARIS_SWATCH_RAMBUT: int = 4
const SAIZ_ANAK_PANAH: float = 34.0
const SAIZ_SWATCH: float = 24.0
const LEBAR_KAD_SAHKAN: float = 220.0
const TINGGI_KAD_SAHKAN: float = 280.0

var _jantina: String = "lelaki"
var _gaya_rambut: int = ProfilRef.GAYA_LELAKI
var _warna_kulit: int = 0
var _warna_rambut: int = 0

var _input_nama: LineEdit
var _pratonton: Control
var _lapisan_kulit: TextureRect
var _lapisan_rambut: TextureRect
var _mat_kulit: ShaderMaterial
var _mat_rambut: ShaderMaterial
var _mesej: Label
var _label_gaya: Label
var _butang_gaya_kiri: Button
var _butang_gaya_kanan: Button
var _butang_sahkan: Button
var _butang_kembali: Button
var _butang_jantina: Dictionary = {}
var _butang_kulit: Array = []
var _butang_rambut: Array = []

var _popup: Control = null
var _kad_sahkan: PanelContainer = null
var _pop_lapisan_kulit: TextureRect = null
var _pop_lapisan_rambut: TextureRect = null
var _mat_pop_kulit: ShaderMaterial = null
var _mat_pop_rambut: ShaderMaterial = null
var _label_pop_nama: Label = null
var _label_pop_jantina: Label = null
var _butang_pop_ya: Button = null
var _butang_pop_tidak: Button = null
var _jidar_skrin: MarginContainer = null
var _susun: VBoxContainer = null
var _ukur_sedia: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_warna_rambut = ProfilRef.warna_rambut_lalai(_jantina)
	_bina_ui()
	_bina_popup()
	_kemas_pilihan()
	if is_inside_tree():
		var vp := get_viewport()
		if vp != null and not vp.size_changed.is_connected(_terapkan_safe_area):
			vp.size_changed.connect(_terapkan_safe_area)
	call_deferred("_aktifkan_ukur_safe_area")
	Sfx.pasang_klik(self)

func _aktifkan_ukur_safe_area() -> void:
	_ukur_sedia = true
	_terapkan_safe_area()

## Turunkan semua kandungan ikut safe area peranti (notch/Dynamic Island dan
## home indicator), tanpa ubah saiz atau susun atur elemen.
func _terapkan_safe_area() -> void:
	if _jidar_skrin == null or not is_instance_valid(_jidar_skrin):
		return
	var inset_atas: float = SafeArea.inset_atas()
	var inset_bawah: float = SafeArea.inset_bawah()
	var margin_atas: int = int(ceil(JIDAR_ATAS + inset_atas))
	var margin_bawah: int = int(ceil(JIDAR_BAWAH + inset_bawah))
	if _susun != null and is_instance_valid(_susun) and _ukur_sedia:
		_susun.add_theme_constant_override("separation", SELA_SUSUN)
		var tinggi_skrin: float = size.y
		if tinggi_skrin <= 0.0 and is_inside_tree():
			tinggi_skrin = get_viewport_rect().size.y
		if tinggi_skrin > 0.0:
			var tersedia: float = tinggi_skrin - float(margin_atas) - float(margin_bawah)
			var perlu: float = _susun.get_combined_minimum_size().y
			if perlu > tersedia + 0.5:
				var bil_gap: int = maxi(1, _susun.get_child_count() - 1)
				var kurang: float = perlu - tersedia
				var sela_baru: int = maxi(0, SELA_SUSUN - int(ceil(kurang / float(bil_gap))))
				_susun.add_theme_constant_override("separation", sela_baru)
				perlu = _susun.get_combined_minimum_size().y
				if perlu > tersedia + 0.5:
					# Skrin sangat pendek: kurangkan padding asas atas, tetapi kekal
					# di bawah inset safe area peranti.
					var lebihan: float = perlu - tersedia
					var atas_min: int = int(ceil(inset_atas)) + 4
					margin_atas = maxi(atas_min, margin_atas - int(ceil(lebihan)))
	_jidar_skrin.add_theme_constant_override("margin_top", margin_atas)
	_jidar_skrin.add_theme_constant_override("margin_bottom", margin_bawah)

func _bina_ui() -> void:
	var dim := ColorRect.new()
	dim.name = "LatarGelap"
	# Opaque penuh skrin: menutup menu utama/SaveMenu di belakang sepenuhnya.
	dim.color = Color(0.01, 0.025, 0.05, 1.0)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	# Tiada kotak/border panel: kawalan terus atas latar gelap penuh.
	var jidar := MarginContainer.new()
	jidar.name = "JidarSkrin"
	jidar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	jidar.add_theme_constant_override("margin_left", int(JIDAR_KIRI_KANAN))
	jidar.add_theme_constant_override("margin_right", int(JIDAR_KIRI_KANAN))
	add_child(jidar)
	_jidar_skrin = jidar

	var susun := VBoxContainer.new()
	susun.name = "Susun"
	susun.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	susun.size_flags_vertical = Control.SIZE_EXPAND_FILL
	susun.add_theme_constant_override("separation", SELA_SUSUN)
	susun.theme = _bina_tema()
	jidar.add_child(susun)
	_susun = susun

	_mesej = Label.new()
	_mesej.name = "MesejPembuka"
	_mesej.text = TEKS_PEMBUKA
	_mesej.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mesej.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mesej.add_theme_font_size_override("font_size", 8)
	_mesej.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0, 1.0))
	susun.add_child(_mesej)

	# Bahagian kepala: anak panah kiri, pratonton dua lapisan, anak panah kanan,
	# kemudian label "Style X / 79" di bawah kepala.
	var bahagian_gaya := VBoxContainer.new()
	bahagian_gaya.name = "BahagianGaya"
	bahagian_gaya.add_theme_constant_override("separation", 1)
	susun.add_child(bahagian_gaya)

	var baris_pratonton := HBoxContainer.new()
	baris_pratonton.name = "BarisPratonton"
	baris_pratonton.alignment = BoxContainer.ALIGNMENT_CENTER
	baris_pratonton.add_theme_constant_override("separation", 10)
	bahagian_gaya.add_child(baris_pratonton)

	_butang_gaya_kiri = _butang_anak_panah("ButangGayaKiri", "<", "Previous Style")
	_butang_gaya_kiri.pressed.connect(_gaya_langkah.bind(-1))
	baris_pratonton.add_child(_butang_gaya_kiri)

	_pratonton = Control.new()
	_pratonton.name = "Pratonton"
	_pratonton.custom_minimum_size = Vector2(SAIZ_PRATONTON * NISBAH_KEPALA, SAIZ_PRATONTON)
	_pratonton.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pratonton.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pratonton.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pratonton.clip_contents = false
	baris_pratonton.add_child(_pratonton)

	_mat_kulit = ShaderMaterial.new()
	_mat_kulit.shader = SHADER_WARNA_KEPALA
	_mat_kulit.set_shader_parameter("mod_lapisan", 1)
	_lapisan_kulit = _butang_lapisan_preview("LapisanKulit", _mat_kulit)
	_pratonton.add_child(_lapisan_kulit)
	_lapisan_kulit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mat_rambut = ShaderMaterial.new()
	_mat_rambut.shader = SHADER_WARNA_KEPALA
	_mat_rambut.set_shader_parameter("mod_lapisan", 2)
	_lapisan_rambut = _butang_lapisan_preview("LapisanRambut", _mat_rambut)
	_pratonton.add_child(_lapisan_rambut)
	_lapisan_rambut.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_butang_gaya_kanan = _butang_anak_panah("ButangGayaKanan", ">", "Next Style")
	_butang_gaya_kanan.pressed.connect(_gaya_langkah.bind(1))
	baris_pratonton.add_child(_butang_gaya_kanan)

	_label_gaya = Label.new()
	_label_gaya.name = "LabelGaya"
	_label_gaya.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_gaya.add_theme_font_size_override("font_size", 8)
	_label_gaya.add_theme_color_override("font_color", Color(0.75, 0.85, 0.92, 1.0))
	bahagian_gaya.add_child(_label_gaya)

	# Nama pemain.
	var kumpulan_nama := _kumpulan(susun, "Name")
	_input_nama = LineEdit.new()
	_input_nama.name = "InputNama"
	_input_nama.placeholder_text = "Enter your name"
	_input_nama.max_length = ProfilRef.NAMA_MAKS
	_input_nama.custom_minimum_size = Vector2(0, 28)
	_input_nama.add_theme_font_size_override("font_size", 9)
	_input_nama.text_changed.connect(_on_nama_berubah)
	_input_nama.text_submitted.connect(_on_nama_dihantar)
	kumpulan_nama.add_child(_input_nama)

	# Jantina.
	var kumpulan_jantina := _kumpulan(susun, "Gender")
	var baris_jantina := HBoxContainer.new()
	baris_jantina.name = "BarisJantina"
	baris_jantina.add_theme_constant_override("separation", 6)
	kumpulan_jantina.add_child(baris_jantina)
	var btn_lelaki := _butang_pilihan("ButangLelaki", "Male")
	btn_lelaki.pressed.connect(_pilih_jantina.bind("lelaki"))
	baris_jantina.add_child(btn_lelaki)
	_butang_jantina["lelaki"] = btn_lelaki
	var btn_perempuan := _butang_pilihan("ButangPerempuan", "Female")
	btn_perempuan.pressed.connect(_pilih_jantina.bind("perempuan"))
	baris_jantina.add_child(btn_perempuan)
	_butang_jantina["perempuan"] = btn_perempuan

	# Warna kulit.
	var kumpulan_kulit := _kumpulan(susun, "Skin Tone")
	var baris_kulit := HBoxContainer.new()
	baris_kulit.name = "BarisKulit"
	baris_kulit.add_theme_constant_override("separation", 7)
	kumpulan_kulit.add_child(baris_kulit)
	for i in ProfilRef.WARNA_KULIT.size():
		var sw := _butang_swatch("Kulit%d" % i, ProfilRef.WARNA_KULIT[i],
			str(ProfilRef.NAMA_KULIT[i]))
		sw.pressed.connect(_pilih_kulit.bind(i))
		baris_kulit.add_child(sw)
		_butang_kulit.append(sw)

	# Warna rambut: grid tetap 8 lajur (24 warna = 3 baris), tiada scrollbar.
	var kumpulan_rambut := _kumpulan(susun, "Hair Color")
	var grid_rambut := GridContainer.new()
	grid_rambut.name = "GridRambut"
	grid_rambut.columns = LAJUR_RAMBUT
	grid_rambut.add_theme_constant_override("h_separation", SELA_SWATCH_RAMBUT)
	grid_rambut.add_theme_constant_override("v_separation", SELA_BARIS_SWATCH_RAMBUT)
	kumpulan_rambut.add_child(grid_rambut)
	for i in ProfilRef.WARNA_RAMBUT.size():
		var sw := _butang_swatch("Rambut%d" % i, ProfilRef.WARNA_RAMBUT[i],
			str(ProfilRef.NAMA_RAMBUT[i]))
		sw.pressed.connect(_pilih_rambut.bind(i))
		grid_rambut.add_child(sw)
		_butang_rambut.append(sw)

	# Ruang anjal supaya teks di atas dan butang hujung di bawah skrin.
	var ruang := Control.new()
	ruang.name = "RuangBawah"
	ruang.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ruang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	susun.add_child(ruang)

	# Butang hujung: Back dan Confirm sisi ke sisi di bawah.
	var baris_aksi := HBoxContainer.new()
	baris_aksi.name = "BarisAksi"
	baris_aksi.add_theme_constant_override("separation", 8)
	susun.add_child(baris_aksi)
	_butang_kembali = Button.new()
	_butang_kembali.name = "ButangKembali"
	_butang_kembali.text = "Back"
	_butang_kembali.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_butang_kembali.custom_minimum_size = Vector2(0, 32)
	_butang_kembali.add_theme_font_size_override("font_size", 10)
	_letak_gaya_butang(_butang_kembali, false)
	_butang_kembali.pressed.connect(_kembali)
	baris_aksi.add_child(_butang_kembali)
	_butang_sahkan = Button.new()
	_butang_sahkan.name = "ButangSahkan"
	_butang_sahkan.text = "Confirm"
	_butang_sahkan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_butang_sahkan.custom_minimum_size = Vector2(0, 32)
	_butang_sahkan.add_theme_font_size_override("font_size", 10)
	_letak_gaya_butang(_butang_sahkan, true)
	_butang_sahkan.disabled = true
	_butang_sahkan.pressed.connect(_sahkan)
	baris_aksi.add_child(_butang_sahkan)
	_terapkan_safe_area()

func _bina_popup() -> void:
	_popup = Control.new()
	_popup.name = "PopupSahkan"
	_popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	_popup.visible = false
	add_child(_popup)

	var dim := ColorRect.new()
	dim.name = "LatarPopup"
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_popup.add_child(dim)

	_kad_sahkan = PanelContainer.new()
	_kad_sahkan.name = "KadSahkan"
	_kad_sahkan.anchor_left = 0.5
	_kad_sahkan.anchor_right = 0.5
	_kad_sahkan.anchor_top = 0.5
	_kad_sahkan.anchor_bottom = 0.5
	_kad_sahkan.offset_left = -LEBAR_KAD_SAHKAN * 0.5
	_kad_sahkan.offset_right = LEBAR_KAD_SAHKAN * 0.5
	_kad_sahkan.offset_top = -TINGGI_KAD_SAHKAN * 0.5
	_kad_sahkan.offset_bottom = TINGGI_KAD_SAHKAN * 0.5
	var sb_kad := StyleBoxFlat.new()
	sb_kad.bg_color = Color(0.035, 0.1, 0.16, 0.98)
	sb_kad.border_color = Color(0.36, 0.9, 1.0, 0.9)
	sb_kad.set_border_width_all(2)
	sb_kad.set_corner_radius_all(8)
	sb_kad.set_content_margin_all(12)
	_kad_sahkan.add_theme_stylebox_override("panel", sb_kad)
	_popup.add_child(_kad_sahkan)

	var isi := VBoxContainer.new()
	isi.name = "IsiSahkan"
	isi.add_theme_constant_override("separation", 6)
	isi.theme = _bina_tema()
	_kad_sahkan.add_child(isi)

	var tajuk := Label.new()
	tajuk.name = "TajukSahkan"
	tajuk.text = "Confirm Character"
	tajuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tajuk.add_theme_font_size_override("font_size", 12)
	tajuk.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0, 1.0))
	isi.add_child(tajuk)

	var pop_pratonton := Control.new()
	pop_pratonton.name = "PopPratonton"
	pop_pratonton.custom_minimum_size = Vector2(SAIZ_PRATONTON_POPUP * NISBAH_KEPALA, SAIZ_PRATONTON_POPUP)
	pop_pratonton.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pop_pratonton.clip_contents = false
	pop_pratonton.mouse_filter = Control.MOUSE_FILTER_IGNORE
	isi.add_child(pop_pratonton)

	_mat_pop_kulit = ShaderMaterial.new()
	_mat_pop_kulit.shader = SHADER_WARNA_KEPALA
	_mat_pop_kulit.set_shader_parameter("mod_lapisan", 1)
	_pop_lapisan_kulit = _butang_lapisan_preview("PopLapisanKulit", _mat_pop_kulit)
	pop_pratonton.add_child(_pop_lapisan_kulit)
	_pop_lapisan_kulit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mat_pop_rambut = ShaderMaterial.new()
	_mat_pop_rambut.shader = SHADER_WARNA_KEPALA
	_mat_pop_rambut.set_shader_parameter("mod_lapisan", 2)
	_pop_lapisan_rambut = _butang_lapisan_preview("PopLapisanRambut", _mat_pop_rambut)
	pop_pratonton.add_child(_pop_lapisan_rambut)
	_pop_lapisan_rambut.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Gap bawah PNG sebelum teks Name/Gender.
	var jarak := Control.new()
	jarak.name = "JarakBawahKepala"
	jarak.custom_minimum_size = Vector2(0, 4)
	jarak.mouse_filter = Control.MOUSE_FILTER_IGNORE
	isi.add_child(jarak)

	_label_pop_nama = Label.new()
	_label_pop_nama.name = "LabelNamaSah"
	_label_pop_nama.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_pop_nama.add_theme_font_size_override("font_size", 10)
	_label_pop_nama.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0, 1.0))
	isi.add_child(_label_pop_nama)

	_label_pop_jantina = Label.new()
	_label_pop_jantina.name = "LabelJantinaSah"
	_label_pop_jantina.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_pop_jantina.add_theme_font_size_override("font_size", 10)
	_label_pop_jantina.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0, 1.0))
	isi.add_child(_label_pop_jantina)

	var ruang := Control.new()
	ruang.name = "RuangPopup"
	ruang.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ruang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	isi.add_child(ruang)

	var baris := HBoxContainer.new()
	baris.name = "BarisSahkan"
	baris.add_theme_constant_override("separation", 8)
	isi.add_child(baris)
	_butang_pop_ya = Button.new()
	_butang_pop_ya.name = "ButangYa"
	_butang_pop_ya.text = "Yes"
	_butang_pop_ya.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_butang_pop_ya.custom_minimum_size = Vector2(0, 30)
	_butang_pop_ya.add_theme_font_size_override("font_size", 10)
	_letak_gaya_butang(_butang_pop_ya, true)
	_butang_pop_ya.pressed.connect(_on_popup_ya)
	baris.add_child(_butang_pop_ya)
	_butang_pop_tidak = Button.new()
	_butang_pop_tidak.name = "ButangTidak"
	_butang_pop_tidak.text = "No"
	_butang_pop_tidak.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_butang_pop_tidak.custom_minimum_size = Vector2(0, 30)
	_butang_pop_tidak.add_theme_font_size_override("font_size", 10)
	_letak_gaya_butang(_butang_pop_tidak, false, true)
	_butang_pop_tidak.pressed.connect(_on_popup_tidak)
	baris.add_child(_butang_pop_tidak)

func _butang_lapisan_preview(nama: String, mat: ShaderMaterial) -> TextureRect:
	var tr := TextureRect.new()
	tr.name = nama
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.clip_contents = false
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.material = mat
	return tr

func _butang_anak_panah(nama: String, teks: String, tooltip: String) -> Button:
	var butang := Button.new()
	butang.name = nama
	butang.text = teks
	butang.tooltip_text = tooltip
	butang.focus_mode = Control.FOCUS_NONE
	butang.custom_minimum_size = Vector2(SAIZ_ANAK_PANAH, SAIZ_ANAK_PANAH)
	butang.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	butang.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	butang.add_theme_font_size_override("font_size", 16)
	butang.add_theme_color_override("font_color", Color(0.5, 0.97, 1.0, 1.0))
	butang.add_theme_color_override("font_hover_color", Color(0.8, 0.99, 1.0, 1.0))
	butang.add_theme_color_override("font_pressed_color", Color(0.08, 0.2, 0.27, 1.0))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.13, 0.2, 0.95)
	sb.set_corner_radius_all(int(SAIZ_ANAK_PANAH * 0.5))
	sb.set_border_width_all(2)
	sb.border_color = Color(0.36, 0.9, 1.0, 0.9)
	sb.set_content_margin_all(0)
	var hover := sb.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.07, 0.2, 0.28, 0.98)
	hover.border_color = Color(0.5, 0.97, 1.0, 1.0)
	var tekan := sb.duplicate() as StyleBoxFlat
	tekan.bg_color = Color(0.5, 0.97, 1.0, 0.95)
	tekan.border_color = Color(0.7, 0.99, 1.0, 1.0)
	butang.add_theme_stylebox_override("normal", sb)
	butang.add_theme_stylebox_override("hover", hover)
	butang.add_theme_stylebox_override("pressed", tekan)
	butang.add_theme_stylebox_override("hover_pressed", tekan)
	butang.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return butang

func _letak_gaya_butang(butang: Button, utama: bool, kelabu: bool = false) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.2, 0.27, 0.96) if utama else Color(0.04, 0.1, 0.16, 0.94)
	sb.set_corner_radius_all(4)
	sb.set_border_width_all(2 if utama else 1)
	if kelabu:
		sb.bg_color = Color(0.12, 0.14, 0.17, 0.95)
		sb.border_color = Color(0.5, 0.55, 0.6, 0.8)
	else:
		sb.border_color = Color(0.5, 0.97, 1.0, 0.95) if utama else Color(0.36, 0.9, 1.0, 0.55)
	sb.set_content_margin_all(0)
	var hover := sb.duplicate() as StyleBoxFlat
	if kelabu:
		hover.bg_color = Color(0.17, 0.2, 0.24, 0.98)
	else:
		hover.bg_color = Color(0.07, 0.27, 0.35, 0.98)
		hover.border_color = Color(0.6, 0.98, 1.0, 1.0)
	var tekan := hover.duplicate() as StyleBoxFlat
	butang.add_theme_stylebox_override("normal", sb)
	butang.add_theme_stylebox_override("hover", hover)
	butang.add_theme_stylebox_override("pressed", tekan)
	butang.add_theme_stylebox_override("hover_pressed", tekan)
	butang.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if utama:
		butang.add_theme_color_override("font_color", Color(0.95, 0.99, 1.0, 1.0))
		butang.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))
		butang.add_theme_color_override("font_pressed_color", Color(0.95, 0.99, 1.0, 1.0))
	else:
		butang.add_theme_color_override("font_color", Color(0.8, 0.9, 0.96, 1.0))

## Satu kumpulan label + kawalan dengan jarak kemas dalam susun skrin.
func _kumpulan(susun: VBoxContainer, teks: String) -> VBoxContainer:
	var kumpulan := VBoxContainer.new()
	kumpulan.name = "Kumpulan" + teks.replace(" ", "")
	kumpulan.add_theme_constant_override("separation", 1)
	kumpulan.add_child(_label_bahagian(teks))
	susun.add_child(kumpulan)
	return kumpulan

func _bina_tema() -> Theme:
	var tema: Theme = TemaPerabotRef.bina_tema()
	tema.set_font_size("font_size", "Label", 8)
	var kotak := StyleBoxFlat.new()
	kotak.bg_color = Color(0.03, 0.09, 0.14, 0.95)
	kotak.border_color = Color(0.36, 0.9, 1.0, 0.7)
	kotak.set_border_width_all(1)
	kotak.set_corner_radius_all(4)
	kotak.set_content_margin_all(4.0)
	var fokus := kotak.duplicate() as StyleBoxFlat
	fokus.border_color = Color(0.5, 0.97, 1.0, 1.0)
	tema.set_stylebox("normal", "LineEdit", kotak)
	tema.set_stylebox("focus", "LineEdit", fokus)
	tema.set_color("font_color", "LineEdit", Color(0.85, 0.97, 1.0, 1.0))
	tema.set_color("font_placeholder_color", "LineEdit", Color(0.55, 0.7, 0.8, 0.85))
	tema.set_color("caret_color", "LineEdit", Color(0.5, 0.97, 1.0, 1.0))
	tema.set_font_size("font_size", "LineEdit", 9)
	return tema

func _label_bahagian(teks: String) -> Label:
	var label := Label.new()
	label.text = teks
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0, 1.0))
	return label

func _butang_pilihan(nama: String, teks: String) -> Button:
	var butang := Button.new()
	butang.name = nama
	butang.text = teks
	butang.toggle_mode = true
	butang.focus_mode = Control.FOCUS_NONE
	butang.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	butang.custom_minimum_size = Vector2(0, 28)
	butang.add_theme_font_size_override("font_size", 9)
	return butang

func _butang_swatch(nama: String, warna: Color, tooltip: String) -> Button:
	var butang := Button.new()
	butang.name = nama
	butang.tooltip_text = tooltip
	butang.focus_mode = Control.FOCUS_NONE
	butang.custom_minimum_size = Vector2(SAIZ_SWATCH, SAIZ_SWATCH)
	butang.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_letak_gaya_swatch(butang, warna, false)
	return butang

func _letak_gaya_swatch(butang: Button, warna: Color, dipilih: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = warna
	sb.set_corner_radius_all(int(SAIZ_SWATCH * 0.5))
	sb.set_border_width_all(3 if dipilih else 1)
	sb.border_color = Color(0.5, 0.97, 1.0, 1.0) if dipilih else Color(0.08, 0.16, 0.24, 0.9)
	sb.set_content_margin_all(0)
	var hover := sb.duplicate() as StyleBoxFlat
	hover.border_color = Color(0.5, 0.97, 1.0, 0.85)
	butang.add_theme_stylebox_override("normal", sb)
	butang.add_theme_stylebox_override("hover", hover)
	butang.add_theme_stylebox_override("pressed", sb)

func _gaya_langkah(langkah: int) -> void:
	# Anak panah kekal dalam jantina semasa sahaja dan wrap ikut senarai jantina.
	var baru: int = ProfilRef.gaya_langkah_jantina(_gaya_rambut, langkah, _jantina)
	if baru != 0:
		_pilih_gaya(baru)

func _pilih_jantina(jantina: String) -> void:
	var baru: String = "perempuan" if str(jantina).to_lower() == "perempuan" else "lelaki"
	_jantina = baru
	_gaya_rambut = ProfilRef.gaya_untuk(_jantina)
	_warna_kulit = 0
	_warna_rambut = ProfilRef.warna_rambut_lalai(_jantina)
	_kemas_pilihan()

func _pilih_gaya(gaya: int) -> void:
	# Style mesti sah untuk jantina semasa; jantina tidak ditukar ikut style.
	var n: int = ProfilRef.gaya_sah(gaya, _jantina)
	if n == 0:
		return
	_gaya_rambut = n
	# Style baharu bermula dengan warna asal jender: biru (lelaki) / pink
	# (perempuan) dan kulit default. Swatch selepas ini override serta-merta.
	_warna_kulit = 0
	_warna_rambut = ProfilRef.warna_rambut_lalai(_jantina)
	_kemas_pilihan()

func _pilih_kulit(indeks: int) -> void:
	_warna_kulit = clampi(indeks, 0, ProfilRef.WARNA_KULIT.size() - 1)
	_kemas_pilihan()

func _pilih_rambut(indeks: int) -> void:
	_warna_rambut = clampi(indeks, 0, ProfilRef.WARNA_RAMBUT.size() - 1)
	_kemas_pilihan()

func _on_nama_berubah(teks: String) -> void:
	if _butang_sahkan != null:
		_butang_sahkan.disabled = teks.strip_edges() == ""

func _on_nama_dihantar(_teks: String) -> void:
	_sahkan()

func _kemas_pilihan() -> void:
	for k in _butang_jantina.keys():
		var b: Button = _butang_jantina[k] as Button
		if b != null:
			b.button_pressed = (k == _jantina)
	for i in _butang_kulit.size():
		var b: Button = _butang_kulit[i] as Button
		if b != null:
			_letak_gaya_swatch(b, ProfilRef.WARNA_KULIT[i], i == _warna_kulit)
	for i in _butang_rambut.size():
		var b: Button = _butang_rambut[i] as Button
		if b != null:
			_letak_gaya_swatch(b, ProfilRef.WARNA_RAMBUT[i], i == _warna_rambut)
	if _label_gaya != null:
		var senarai: Array[int] = ProfilRef.senarai_semua_gaya()
		var indeks: int = ProfilRef.indeks_gaya(_gaya_rambut)
		if indeks < 0:
			indeks = 0
		_label_gaya.text = "Style %d / %d" % [indeks + 1, senarai.size()]
	_kemas_pratonton()

func _pasang_lapisan(lap_kulit: TextureRect, lap_rambut: TextureRect,
		mat_kulit: ShaderMaterial, mat_rambut: ShaderMaterial) -> void:
	if lap_kulit == null or lap_rambut == null:
		return
	var lap: Dictionary = ProfilRef.lapisan_gaya(_gaya_rambut)
	if lap.is_empty():
		var gaya_lalai: int = ProfilRef.gaya_untuk(_jantina)
		lap = ProfilRef.lapisan_gaya(gaya_lalai)
	lap_kulit.texture = lap.get("kulit") as Texture2D
	lap_rambut.texture = lap.get("rambut") as Texture2D
	var warna_kulit: Color = ProfilRef.warna_kulit_ke(_warna_kulit)
	var warna_rambut: Color = ProfilRef.warna_rambut_ke(_warna_rambut)
	if mat_kulit != null:
		mat_kulit.set_shader_parameter("mod_lapisan", 1)
		mat_kulit.set_shader_parameter("warna_kulit", warna_kulit)
		mat_kulit.set_shader_parameter("warna_rambut", warna_rambut)
	if mat_rambut != null:
		mat_rambut.set_shader_parameter("mod_lapisan", 2)
		mat_rambut.set_shader_parameter("warna_kulit", warna_kulit)
		mat_rambut.set_shader_parameter("warna_rambut", warna_rambut)

func _kemas_pratonton() -> void:
	_pasang_lapisan(_lapisan_kulit, _lapisan_rambut, _mat_kulit, _mat_rambut)

func _kemas_popup(nama: String) -> void:
	if _label_pop_nama != null:
		_label_pop_nama.text = "Name : %s" % nama
	if _label_pop_jantina != null:
		var jantina_teks: String = "Female" if _jantina == "perempuan" else "Male"
		_label_pop_jantina.text = "Gender : %s" % jantina_teks
	_pasang_lapisan(_pop_lapisan_kulit, _pop_lapisan_rambut, _mat_pop_kulit, _mat_pop_rambut)

func _sahkan() -> void:
	if _popup != null and _popup.visible:
		return
	var nama: String = _input_nama.text.strip_edges() if _input_nama != null else ""
	if nama == "":
		if _input_nama != null:
			_input_nama.grab_focus()
		return
	_kemas_popup(nama)
	if _popup != null:
		_popup.visible = true

func _on_popup_ya() -> void:
	var nama: String = _input_nama.text.strip_edges() if _input_nama != null else ""
	if nama == "":
		_on_popup_tidak()
		return
	if _popup != null:
		_popup.visible = false
	var profil: Dictionary = ProfilRef.normalisasi({
		"nama_pemain": nama,
		"jantina": _jantina,
		"warna_kulit": _warna_kulit,
		"warna_rambut": _warna_rambut,
		"gaya_rambut": _gaya_rambut,
	})
	disahkan.emit(profil)

func _on_popup_tidak() -> void:
	if _popup != null:
		_popup.visible = false

func _kembali() -> void:
	dibatalkan.emit()

func teks_pembuka() -> String:
	return _mesej.text if _mesej != null else TEKS_PEMBUKA

func popup_terbuka() -> bool:
	return _popup != null and _popup.visible
