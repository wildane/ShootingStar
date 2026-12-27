class_name PlayerCreation
extends Control

## Skrin player creation SP selepas tekan New Game. Gaya panel sama dengan
## SaveMenu/main menu. Pilihan dihantar melalui isyarat `disahkan`.

signal disahkan(profil: Dictionary)
signal dibatalkan

const ProfilRef := preload("res://scene/ui/ProfilPemain.gd")
const TemaPerabotRef := preload("res://scene/ui/TemaPerabot.gd")
const SafeArea := preload("res://scene/ui/SafeArea.gd")
const SHADER_WARNA_KEPALA := preload("res://scene/ui/warna_kepala.gdshader")
const TEKS_PEMBUKA: String = "You have been transferred to another world. Please state your name and your look."
## Saiz panel maksimum dan padding dalaman (ruang selepas garis cyan panel).
const LEBAR_PANEL_MAKS: float = 460.0
const TINGGI_PANEL_MAKS: float = 560.0
const JIDAR_KIRI_KANAN: float = 46.0
const JIDAR_ATAS: float = 54.0
const JIDAR_BAWAH: float = 48.0

var _jantina: String = "lelaki"
var _gaya_rambut: String = "short"
var _warna_kulit: int = 0
var _warna_rambut: int = 0

var _panel: NinePatchRect = null
var _susun: VBoxContainer = null
var _skrol: ScrollContainer = null
var _input_nama: LineEdit
var _pratonton: TextureRect
var _mesej: Label
var _butang_sahkan: Button
var _butang_kembali: Button
var _butang_jantina: Dictionary = {}
var _butang_gaya: Dictionary = {}
var _butang_kulit: Array = []
var _butang_rambut: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bina_ui()
	_kemas_saiz_panel()
	if not get_viewport().size_changed.is_connected(_kemas_saiz_panel):
		get_viewport().size_changed.connect(_kemas_saiz_panel)
	call_deferred("_kemas_saiz_panel")
	_kemas_pilihan()
	Sfx.pasang_klik(self)

func _bina_ui() -> void:
	var dim := ColorRect.new()
	dim.name = "LatarGelap"
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var panel := NinePatchRect.new()
	panel.name = "Panel"
	panel.texture = load("res://scene/main_menu/panel_menu.png")
	panel.patch_margin_left = 40
	panel.patch_margin_top = 40
	panel.patch_margin_right = 40
	panel.patch_margin_bottom = 40
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	add_child(panel)
	_panel = panel

	# Padding dalaman selepas garis cyan panel; kandungan boleh diskrol.
	var jidar := MarginContainer.new()
	jidar.name = "JidarPanel"
	jidar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	jidar.add_theme_constant_override("margin_left", int(JIDAR_KIRI_KANAN))
	jidar.add_theme_constant_override("margin_top", int(JIDAR_ATAS))
	jidar.add_theme_constant_override("margin_right", int(JIDAR_KIRI_KANAN))
	jidar.add_theme_constant_override("margin_bottom", int(JIDAR_BAWAH))
	panel.add_child(jidar)

	_skrol = ScrollContainer.new()
	_skrol.name = "Skrol"
	_skrol.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_skrol.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_skrol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skrol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	jidar.add_child(_skrol)

	var susun := VBoxContainer.new()
	susun.name = "Susun"
	susun.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	susun.add_theme_constant_override("separation", 8)
	susun.theme = _bina_tema()
	_skrol.add_child(susun)
	_susun = susun

	_mesej = Label.new()
	_mesej.name = "MesejPembuka"
	_mesej.text = TEKS_PEMBUKA
	_mesej.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mesej.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mesej.add_theme_font_size_override("font_size", 8)
	susun.add_child(_mesej)

	_pratonton = TextureRect.new()
	_pratonton.name = "Pratonton"
	_pratonton.custom_minimum_size = Vector2(86, 96)
	_pratonton.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pratonton.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pratonton.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pratonton.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_pratonton.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_WARNA_KEPALA
	_pratonton.material = mat
	susun.add_child(_pratonton)

	# Nama pemain.
	var kumpulan_nama := _kumpulan(susun, "Name")
	_input_nama = LineEdit.new()
	_input_nama.name = "InputNama"
	_input_nama.placeholder_text = "Enter your name"
	_input_nama.max_length = ProfilRef.NAMA_MAKS
	_input_nama.custom_minimum_size = Vector2(0, 24)
	_input_nama.add_theme_font_size_override("font_size", 9)
	_input_nama.text_changed.connect(_on_nama_berubah)
	_input_nama.text_submitted.connect(_on_nama_dihantar)
	kumpulan_nama.add_child(_input_nama)

	# Jender.
	var kumpulan_jantina := _kumpulan(susun, "Gender")
	var baris_jantina := HBoxContainer.new()
	baris_jantina.name = "BarisJantina"
	baris_jantina.add_theme_constant_override("separation", 4)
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
	baris_kulit.add_theme_constant_override("separation", 3)
	kumpulan_kulit.add_child(baris_kulit)
	for i in ProfilRef.WARNA_KULIT.size():
		var sw := _butang_swatch("Kulit%d" % i, ProfilRef.WARNA_KULIT[i],
			str(ProfilRef.NAMA_KULIT[i]))
		sw.pressed.connect(_pilih_kulit.bind(i))
		baris_kulit.add_child(sw)
		_butang_kulit.append(sw)

	# Warna rambut.
	var kumpulan_rambut := _kumpulan(susun, "Hair Color")
	var baris_rambut := HBoxContainer.new()
	baris_rambut.name = "BarisRambut"
	baris_rambut.add_theme_constant_override("separation", 4)
	kumpulan_rambut.add_child(baris_rambut)
	for i in ProfilRef.WARNA_RAMBUT.size():
		var sw := _butang_swatch("Rambut%d" % i, ProfilRef.WARNA_RAMBUT[i],
			str(ProfilRef.NAMA_RAMBUT[i]))
		sw.pressed.connect(_pilih_rambut.bind(i))
		baris_rambut.add_child(sw)
		_butang_rambut.append(sw)

	# Style rambut: satu style bagi setiap jender.
	var kumpulan_gaya := _kumpulan(susun, "Hair Style")
	var baris_gaya := HBoxContainer.new()
	baris_gaya.name = "BarisGaya"
	baris_gaya.add_theme_constant_override("separation", 4)
	kumpulan_gaya.add_child(baris_gaya)
	var btn_short := _butang_pilihan("GayaShort", "Short")
	btn_short.pressed.connect(_pilih_gaya.bind(ProfilRef.GAYA_LELAKI))
	baris_gaya.add_child(btn_short)
	_butang_gaya[ProfilRef.GAYA_LELAKI] = btn_short
	var btn_ponytail := _butang_pilihan("GayaPonytail", "Ponytail")
	btn_ponytail.pressed.connect(_pilih_gaya.bind(ProfilRef.GAYA_PEREMPUAN))
	baris_gaya.add_child(btn_ponytail)
	_butang_gaya[ProfilRef.GAYA_PEREMPUAN] = btn_ponytail

	# Butang hujung.
	var baris_aksi := HBoxContainer.new()
	baris_aksi.name = "BarisAksi"
	baris_aksi.add_theme_constant_override("separation", 6)
	susun.add_child(baris_aksi)
	_butang_kembali = Button.new()
	_butang_kembali.name = "ButangKembali"
	_butang_kembali.text = "Back"
	_butang_kembali.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_butang_kembali.custom_minimum_size = Vector2(0, 26)
	_butang_kembali.add_theme_font_size_override("font_size", 9)
	_butang_kembali.pressed.connect(_kembali)
	baris_aksi.add_child(_butang_kembali)
	_butang_sahkan = Button.new()
	_butang_sahkan.name = "ButangSahkan"
	_butang_sahkan.text = "Confirm"
	_butang_sahkan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_butang_sahkan.custom_minimum_size = Vector2(0, 26)
	_butang_sahkan.add_theme_font_size_override("font_size", 9)
	_butang_sahkan.disabled = true
	_butang_sahkan.pressed.connect(_sahkan)
	baris_aksi.add_child(_butang_sahkan)

## Satu kumpulan label + kawalan dengan jarak kemas dalam panel.
func _kumpulan(susun: VBoxContainer, teks: String) -> VBoxContainer:
	var kumpulan := VBoxContainer.new()
	kumpulan.name = "Kumpulan" + teks.replace(" ", "")
	kumpulan.add_theme_constant_override("separation", 2)
	kumpulan.add_child(_label_bahagian(teks))
	susun.add_child(kumpulan)
	return kumpulan

## Saiz panel ikut skrin semasa: besar pada PC, muat dalam skrin kecil tanpa
## bertindih butang pause di kanan atas. Kandungan lebih akan diskrol.
func _kemas_saiz_panel() -> void:
	if _panel == null or not is_instance_valid(_panel):
		return
	var skrin: Vector2 = get_viewport_rect().size
	if skrin.x <= 0.0 or skrin.y <= 0.0:
		return
	var inset: float = SafeArea.inset_atas()
	var jidar_x: float = clampf(skrin.x * 0.007, 2.0, 20.0)
	var lebar: float = clampf(skrin.x - jidar_x * 2.0, 240.0, LEBAR_PANEL_MAKS)
	lebar = minf(lebar, maxf(120.0, skrin.x - 4.0))
	var jidar_atas: float = maxf(54.0, inset + 46.0)
	var jidar_bawah: float = 12.0
	var tinggi_max: float = maxf(180.0, skrin.y - jidar_atas - jidar_bawah)
	var tinggi: float = minf(tinggi_max, TINGGI_PANEL_MAKS)
	var x: float = (skrin.x - lebar) * 0.5
	var y: float = jidar_atas + (tinggi_max - tinggi) * 0.5
	_panel.offset_left = x - skrin.x * 0.5
	_panel.offset_right = x + lebar - skrin.x * 0.5
	_panel.offset_top = y - skrin.y * 0.5
	_panel.offset_bottom = y + tinggi - skrin.y * 0.5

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
	butang.custom_minimum_size = Vector2(0, 24)
	butang.add_theme_font_size_override("font_size", 9)
	return butang

func _butang_swatch(nama: String, warna: Color, tooltip: String) -> Button:
	var butang := Button.new()
	butang.name = nama
	butang.tooltip_text = tooltip
	butang.focus_mode = Control.FOCUS_NONE
	butang.custom_minimum_size = Vector2(22, 20)
	butang.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_letak_gaya_swatch(butang, warna, false)
	return butang

func _letak_gaya_swatch(butang: Button, warna: Color, dipilih: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = warna
	sb.set_corner_radius_all(4)
	sb.set_border_width_all(3 if dipilih else 1)
	sb.border_color = Color(1, 1, 1, 1) if dipilih else Color(0.08, 0.16, 0.24, 0.9)
	sb.set_content_margin_all(0)
	butang.add_theme_stylebox_override("normal", sb)
	butang.add_theme_stylebox_override("hover", sb)
	butang.add_theme_stylebox_override("pressed", sb)

func _pilih_jantina(jantina: String) -> void:
	var baru: String = "perempuan" if str(jantina).to_lower() == "perempuan" else "lelaki"
	var tukar: bool = baru != _jantina
	_jantina = baru
	_gaya_rambut = ProfilRef.gaya_untuk(_jantina)
	if tukar:
		_warna_rambut = ProfilRef.warna_rambut_lalai(_jantina)
	_kemas_pilihan()

func _pilih_gaya(gaya: String) -> void:
	_pilih_jantina(ProfilRef.jantina_untuk_gaya(gaya))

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
	for k in _butang_gaya.keys():
		var b: Button = _butang_gaya[k] as Button
		if b != null:
			b.button_pressed = (k == _gaya_rambut)
	for i in _butang_kulit.size():
		var b: Button = _butang_kulit[i] as Button
		if b != null:
			_letak_gaya_swatch(b, ProfilRef.WARNA_KULIT[i], i == _warna_kulit)
	for i in _butang_rambut.size():
		var b: Button = _butang_rambut[i] as Button
		if b != null:
			_letak_gaya_swatch(b, ProfilRef.WARNA_RAMBUT[i], i == _warna_rambut)
	_kemas_pratonton()

func _kemas_pratonton() -> void:
	if _pratonton == null:
		return
	_pratonton.texture = ProfilRef.tekstur_untuk(_jantina, _gaya_rambut)
	var mat := _pratonton.material as ShaderMaterial
	if mat == null:
		mat = ShaderMaterial.new()
		mat.shader = SHADER_WARNA_KEPALA
		_pratonton.material = mat
	mat.set_shader_parameter("warna_kulit", ProfilRef.warna_kulit_ke(_warna_kulit))
	mat.set_shader_parameter("warna_rambut", ProfilRef.warna_rambut_ke(_warna_rambut))

func _sahkan() -> void:
	var nama: String = _input_nama.text.strip_edges() if _input_nama != null else ""
	if nama == "":
		if _input_nama != null:
			_input_nama.grab_focus()
		return
	var profil: Dictionary = ProfilRef.normalisasi({
		"nama_pemain": nama,
		"jantina": _jantina,
		"warna_kulit": _warna_kulit,
		"warna_rambut": _warna_rambut,
		"gaya_rambut": _gaya_rambut,
	})
	disahkan.emit(profil)

func _kembali() -> void:
	dibatalkan.emit()

func teks_pembuka() -> String:
	return _mesej.text if _mesej != null else TEKS_PEMBUKA
