class_name PlayerCreation
extends Control

## Skrin player creation SP selepas tekan New Game. Gaya panel sama dengan
## SaveMenu/main menu. Pilihan dihantar melalui isyarat `disahkan`.
## Style kepala berlapis (kulit + rambut) dipaparkan dalam grid yang boleh
## diskrol; panel luar kekal saiz tetap tanpa scroll.

signal disahkan(profil: Dictionary)
signal dibatalkan

const ProfilRef := preload("res://scene/ui/ProfilPemain.gd")
const TemaPerabotRef := preload("res://scene/ui/TemaPerabot.gd")
const SHADER_WARNA_KEPALA := preload("res://scene/ui/warna_kepala.gdshader")
const TEKS_PEMBUKA: String = "You have been transferred to another world. Please state your name and your look."
## Saiz dan kedudukan panel tetap (tidak ikut saiz viewport).
const LEBAR_PANEL: float = 276.0
const TINGGI_PANEL: float = 428.0
const JIDAR_ATAS_PANEL: float = 50.0
## Padding dalaman (ruang selepas garis cyan panel).
const JIDAR_KIRI_KANAN: float = 46.0
const JIDAR_ATAS: float = 48.0
const JIDAR_BAWAH: float = 32.0
const TINGGI_GRID_GAYA: float = 58.0

var _jantina: String = "lelaki"
var _gaya_rambut: int = ProfilRef.GAYA_LELAKI
var _warna_kulit: int = 0
var _warna_rambut: int = 0

var _panel: NinePatchRect = null
var _input_nama: LineEdit
var _pratonton: Control
var _lapisan_kulit: TextureRect
var _lapisan_rambut: TextureRect
var _mat_kulit: ShaderMaterial
var _mat_rambut: ShaderMaterial
var _mesej: Label
var _butang_sahkan: Button
var _butang_kembali: Button
var _skrol_gaya: ScrollContainer
var _grid_gaya: GridContainer
var _butang_jantina: Dictionary = {}
var _butang_gaya: Dictionary = {}
var _butang_kulit: Array = []
var _butang_rambut: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_warna_rambut = ProfilRef.warna_rambut_lalai(_jantina)
	_bina_ui()
	_bina_grid_gaya()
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
	# Panel bersaiz tetap: tengah mendatar, 50 px dari atas skrin.
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_left = -LEBAR_PANEL * 0.5
	panel.offset_right = LEBAR_PANEL * 0.5
	panel.offset_top = JIDAR_ATAS_PANEL
	panel.offset_bottom = JIDAR_ATAS_PANEL + TINGGI_PANEL
	add_child(panel)
	_panel = panel

	# Padding dalaman selepas garis cyan panel; tiada scroll pada panel luar.
	var jidar := MarginContainer.new()
	jidar.name = "JidarPanel"
	jidar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	jidar.add_theme_constant_override("margin_left", int(JIDAR_KIRI_KANAN))
	jidar.add_theme_constant_override("margin_top", int(JIDAR_ATAS))
	jidar.add_theme_constant_override("margin_right", int(JIDAR_KIRI_KANAN))
	jidar.add_theme_constant_override("margin_bottom", int(JIDAR_BAWAH))
	panel.add_child(jidar)

	var susun := VBoxContainer.new()
	susun.name = "Susun"
	susun.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	susun.add_theme_constant_override("separation", 4)
	susun.theme = _bina_tema()
	jidar.add_child(susun)

	_mesej = Label.new()
	_mesej.name = "MesejPembuka"
	_mesej.text = TEKS_PEMBUKA
	_mesej.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mesej.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mesej.add_theme_font_size_override("font_size", 8)
	susun.add_child(_mesej)

	# Preview dua lapisan: kulit di bawah, rambut di atas (ditint shader).
	_pratonton = Control.new()
	_pratonton.name = "Pratonton"
	_pratonton.custom_minimum_size = Vector2(54, 54)
	_pratonton.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pratonton.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pratonton.clip_contents = false
	susun.add_child(_pratonton)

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

	# Style rambut: grid semua style jender dipilih; hanya grid ini boleh skrol.
	var kumpulan_gaya := _kumpulan(susun, "Hair Style")
	_skrol_gaya = ScrollContainer.new()
	_skrol_gaya.name = "SkrolGaya"
	_skrol_gaya.custom_minimum_size = Vector2(0, TINGGI_GRID_GAYA)
	_skrol_gaya.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skrol_gaya.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_skrol_gaya.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_skrol_gaya.follow_focus = false
	_skrol_gaya.clip_contents = true
	kumpulan_gaya.add_child(_skrol_gaya)
	_grid_gaya = GridContainer.new()
	_grid_gaya.name = "GridGaya"
	_grid_gaya.columns = 6
	_grid_gaya.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_gaya.add_theme_constant_override("h_separation", 2)
	_grid_gaya.add_theme_constant_override("v_separation", 2)
	_skrol_gaya.add_child(_grid_gaya)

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

func _butang_lapisan_preview(nama: String, mat: ShaderMaterial) -> TextureRect:
	var tr := TextureRect.new()
	tr.name = nama
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.material = mat
	return tr

## Satu kumpulan label + kawalan dengan jarak kemas dalam panel.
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

## Bina semula grid style untuk jender semasa (semua style boleh dipilih).
func _bina_grid_gaya() -> void:
	if _grid_gaya == null:
		return
	for anak in _grid_gaya.get_children():
		_grid_gaya.remove_child(anak)
		anak.queue_free()
	_butang_gaya.clear()
	for gaya in ProfilRef.senarai_gaya(_jantina):
		var butang := _butang_gaya_tile(int(gaya))
		_grid_gaya.add_child(butang)
		_butang_gaya[int(gaya)] = butang
	if _skrol_gaya != null:
		_skrol_gaya.scroll_vertical = 0

func _butang_gaya_tile(gaya: int) -> Button:
	var butang := Button.new()
	butang.name = "Gaya%d" % gaya
	butang.tooltip_text = "Style %d" % gaya
	butang.toggle_mode = true
	butang.focus_mode = Control.FOCUS_NONE
	butang.custom_minimum_size = Vector2(28, 32)
	butang.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	butang.clip_contents = true
	butang.mouse_filter = Control.MOUSE_FILTER_STOP
	butang.pressed.connect(_pilih_gaya.bind(gaya))
	var lap: Dictionary = ProfilRef.lapisan_gaya(gaya)
	var mat_k := _lapisan_tile(butang, "LapisanKulit", lap.get("kulit") as Texture2D, 1)
	var mat_r := _lapisan_tile(butang, "LapisanRambut", lap.get("rambut") as Texture2D, 2)
	butang.set_meta("mat_kulit", mat_k)
	butang.set_meta("mat_rambut", mat_r)
	_letak_gaya_tile(butang, false)
	return butang

func _lapisan_tile(butang: Button, nama: String, tex: Texture2D, mod: int) -> ShaderMaterial:
	var tr := TextureRect.new()
	tr.name = nama
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_WARNA_KEPALA
	mat.set_shader_parameter("mod_lapisan", mod)
	tr.material = mat
	butang.add_child(tr)
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.offset_left = 1
	tr.offset_top = 1
	tr.offset_right = -1
	tr.offset_bottom = -1
	return mat

func _letak_gaya_tile(butang: Button, dipilih: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.09, 0.14, 0.92)
	sb.set_corner_radius_all(3)
	sb.set_border_width_all(2 if dipilih else 1)
	sb.border_color = Color(1, 1, 1, 1) if dipilih else Color(0.36, 0.9, 1.0, 0.45)
	sb.set_content_margin_all(0)
	var hover := sb.duplicate() as StyleBoxFlat
	if not dipilih:
		hover.border_color = Color(0.5, 0.97, 1.0, 0.9)
	butang.add_theme_stylebox_override("normal", sb)
	butang.add_theme_stylebox_override("hover", hover)
	butang.add_theme_stylebox_override("pressed", sb)
	butang.add_theme_stylebox_override("hover_pressed", hover)
	butang.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func _pilih_jantina(jantina: String) -> void:
	var baru: String = "perempuan" if str(jantina).to_lower() == "perempuan" else "lelaki"
	var tukar: bool = baru != _jantina
	_jantina = baru
	_gaya_rambut = ProfilRef.gaya_untuk(_jantina)
	_warna_kulit = 0
	_warna_rambut = ProfilRef.warna_rambut_lalai(_jantina)
	if tukar:
		_bina_grid_gaya()
	_kemas_pilihan()

func _pilih_gaya(gaya: int) -> void:
	var n: int = ProfilRef.gaya_sah(gaya)
	if n == 0:
		return
	var jantina_baru: String = ProfilRef.jantina_untuk_gaya(n)
	var tukar: bool = jantina_baru != _jantina
	_jantina = jantina_baru
	_gaya_rambut = n
	# Style baharu bermula dengan warna asal jender: biru (lelaki) / pink
	# (perempuan) dan kulit default. Swatch selepas ini override serta-merta.
	_warna_kulit = 0
	_warna_rambut = ProfilRef.warna_rambut_lalai(_jantina)
	if tukar:
		_bina_grid_gaya()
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
	for k in _butang_gaya.keys():
		var b: Button = _butang_gaya[k] as Button
		if b == null:
			continue
		var dipilih: bool = int(k) == _gaya_rambut
		b.button_pressed = dipilih
		_letak_gaya_tile(b, dipilih)
		_kemas_warna_tile(b)
	for i in _butang_kulit.size():
		var b: Button = _butang_kulit[i] as Button
		if b != null:
			_letak_gaya_swatch(b, ProfilRef.WARNA_KULIT[i], i == _warna_kulit)
	for i in _butang_rambut.size():
		var b: Button = _butang_rambut[i] as Button
		if b != null:
			_letak_gaya_swatch(b, ProfilRef.WARNA_RAMBUT[i], i == _warna_rambut)
	_kemas_pratonton()

func _kemas_warna_tile(butang: Button) -> void:
	var warna_kulit: Color = ProfilRef.warna_kulit_ke(_warna_kulit)
	var warna_rambut: Color = ProfilRef.warna_rambut_ke(_warna_rambut)
	var mk := butang.get_meta("mat_kulit", null) as ShaderMaterial
	var mr := butang.get_meta("mat_rambut", null) as ShaderMaterial
	if mk != null:
		mk.set_shader_parameter("warna_kulit", warna_kulit)
		mk.set_shader_parameter("warna_rambut", warna_rambut)
	if mr != null:
		mr.set_shader_parameter("warna_kulit", warna_kulit)
		mr.set_shader_parameter("warna_rambut", warna_rambut)

func _kemas_pratonton() -> void:
	if _pratonton == null or _lapisan_kulit == null or _lapisan_rambut == null:
		return
	var lap: Dictionary = ProfilRef.lapisan_gaya(_gaya_rambut)
	if lap.is_empty():
		var jantina: String = _jantina
		var gaya_lalai: int = ProfilRef.gaya_untuk(jantina)
		lap = ProfilRef.lapisan_gaya(gaya_lalai)
	_lapisan_kulit.texture = lap.get("kulit") as Texture2D
	_lapisan_rambut.texture = lap.get("rambut") as Texture2D
	var warna_kulit: Color = ProfilRef.warna_kulit_ke(_warna_kulit)
	var warna_rambut: Color = ProfilRef.warna_rambut_ke(_warna_rambut)
	if _mat_kulit != null:
		_mat_kulit.set_shader_parameter("mod_lapisan", 1)
		_mat_kulit.set_shader_parameter("warna_kulit", warna_kulit)
		_mat_kulit.set_shader_parameter("warna_rambut", warna_rambut)
	if _mat_rambut != null:
		_mat_rambut.set_shader_parameter("mod_lapisan", 2)
		_mat_rambut.set_shader_parameter("warna_kulit", warna_kulit)
		_mat_rambut.set_shader_parameter("warna_rambut", warna_rambut)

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
