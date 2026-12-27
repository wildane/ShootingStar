extends Control

## Skrin Select Character MP: 3 slot per akaun, kepala berlapis (kulit + rambut)
## dengan warna tersimpan, nama dan jantina sahaja. Slot kosong membuka skrin
## PlayerCreation sedia ada; slot berisi terus masuk MP dengan karakter itu.
## Semua data dan semakan nama dibuat oleh server (mesej karakter_*).

signal cipta_diminta(slot: int)
signal pilih_diminta(slot: int)
signal kembali_diminta

const ProfilRef := preload("res://scene/ui/ProfilPemain.gd")
const SafeArea := preload("res://scene/ui/SafeArea.gd")
const SHADER_WARNA_KEPALA := preload("res://scene/ui/warna_kepala.gdshader")
const BIL_SLOT := 3
const SAIZ_KEPALA := Vector2(58.0, 66.0)
const JIDAR_ATAS: float = 4.0
const JIDAR_BAWAH: float = 6.0

var _senarai: Array = [null, null, null]
var _senarai_slot: VBoxContainer = null
var _label_ralat: Label = null
var _butang_kembali: Button = null
var _kad_slot: Array = []
var _jidar: MarginContainer = null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bina_ui()
	papar_senarai(_senarai)
	if is_inside_tree():
		var vp := get_viewport()
		if vp != null and not vp.size_changed.is_connected(_terapkan_safe_area):
			vp.size_changed.connect(_terapkan_safe_area)
	call_deferred("_terapkan_safe_area")
	if has_node("/root/Sfx") or get_node_or_null("/root/Sfx") != null:
		Sfx.pasang_klik(self)

## Tambah inset atas/bawah SafeArea pada jidar kandungan (notch/Dynamic Island
## dan home indicator), tanpa ubah saiz atau susun atur elemen.
func _terapkan_safe_area() -> void:
	if _jidar == null or not is_instance_valid(_jidar):
		return
	var margin_atas: int = int(ceil(JIDAR_ATAS + SafeArea.inset_atas()))
	var margin_bawah: int = int(ceil(JIDAR_BAWAH + SafeArea.inset_bawah()))
	_jidar.add_theme_constant_override("margin_top", margin_atas)
	_jidar.add_theme_constant_override("margin_bottom", margin_bawah)

func _bina_ui() -> void:
	var latar := ColorRect.new()
	latar.name = "Latar"
	latar.color = Color(0.035, 0.102, 0.157, 1.0)
	latar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	latar.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(latar)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sb_panel := StyleBoxFlat.new()
	sb_panel.bg_color = Color(0.035, 0.102, 0.157, 1.0)
	sb_panel.border_color = Color(0.36, 0.84, 1.0, 0.92)
	sb_panel.set_border_width_all(2)
	sb_panel.set_corner_radius_all(4)
	sb_panel.set_content_margin_all(4.0)
	panel.add_theme_stylebox_override("panel", sb_panel)
	add_child(panel)

	var jidar := MarginContainer.new()
	jidar.name = "Jidar"
	jidar.add_theme_constant_override("margin_left", 6)
	jidar.add_theme_constant_override("margin_right", 6)
	panel.add_child(jidar)
	_jidar = jidar
	_terapkan_safe_area()

	var susun := VBoxContainer.new()
	susun.name = "Susun"
	susun.add_theme_constant_override("separation", 4)
	susun.theme = _bina_tema()
	jidar.add_child(susun)

	var tajuk := Label.new()
	tajuk.name = "Tajuk"
	tajuk.text = "Select Character"
	tajuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tajuk.add_theme_font_size_override("font_size", 15)
	tajuk.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	susun.add_child(tajuk)

	_senarai_slot = VBoxContainer.new()
	_senarai_slot.name = "SenaraiSlot"
	_senarai_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_senarai_slot.add_theme_constant_override("separation", 6)
	susun.add_child(_senarai_slot)

	_label_ralat = Label.new()
	_label_ralat.name = "Ralat"
	_label_ralat.text = ""
	_label_ralat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_ralat.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label_ralat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label_ralat.custom_minimum_size = Vector2(0.0, 22.0)
	_label_ralat.add_theme_font_size_override("font_size", 8)
	_label_ralat.add_theme_color_override("font_color", Color(1.0, 0.74, 0.56, 1.0))
	susun.add_child(_label_ralat)

	_butang_kembali = Button.new()
	_butang_kembali.name = "Kembali"
	_butang_kembali.text = "Back"
	_butang_kembali.custom_minimum_size = Vector2(0.0, 30.0)
	_butang_kembali.add_theme_font_size_override("font_size", 10)
	_butang_kembali.focus_mode = Control.FOCUS_NONE
	_butang_kembali.pressed.connect(_on_kembali)
	susun.add_child(_butang_kembali)

func _bina_tema() -> Theme:
	var tema := Theme.new()
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.047, 0.125, 0.188, 0.95)
	normal.border_color = Color(0.36, 0.84, 1.0, 0.75)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(4)
	normal.set_content_margin_all(4.0)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.09, 0.26, 0.36, 0.98)
	hover.border_color = Color(0.5, 0.97, 1.0, 1.0)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.16, 0.45, 0.58, 1.0)
	pressed.border_color = Color(0.75, 1.0, 1.0, 1.0)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.05, 0.09, 0.13, 0.7)
	disabled.border_color = Color(0.25, 0.42, 0.5, 0.5)
	tema.set_stylebox("normal", "Button", normal)
	tema.set_stylebox("hover", "Button", hover)
	tema.set_stylebox("pressed", "Button", pressed)
	tema.set_stylebox("focus", "Button", hover)
	tema.set_stylebox("disabled", "Button", disabled)
	tema.set_font_size("font_size", "Button", 9)
	tema.set_color("font_color", "Button", Color(0.86, 0.96, 1.0, 1.0))
	tema.set_color("font_hover_color", "Button", Color(1.0, 1.0, 1.0, 1.0))
	tema.set_color("font_pressed_color", "Button", Color(0.05, 0.12, 0.16, 1.0))
	tema.set_color("font_disabled_color", "Button", Color(0.46, 0.56, 0.63, 1.0))
	tema.set_color("font_color", "Label", Color(0.9, 0.97, 1.0, 1.0))
	tema.set_font_size("font_size", "Label", 9)
	return tema

## Papar senarai 3 slot (null/kamusing kosong = slot kosong).
func papar_senarai(senarai: Array) -> void:
	var baru: Array = [null, null, null]
	if typeof(senarai) == TYPE_ARRAY:
		for i in range(mini(BIL_SLOT, (senarai as Array).size())):
			var v = (senarai as Array)[i]
			if typeof(v) == TYPE_DICTIONARY and not (v as Dictionary).is_empty():
				var p: Dictionary = ProfilRef.normalisasi(v)
				if str(p.get("nama_pemain", "")).strip_edges() != "":
					baru[i] = p
	_senarai = baru
	if _senarai_slot == null:
		return
	for anak in _senarai_slot.get_children():
		_senarai_slot.remove_child(anak)
		anak.queue_free()
	_kad_slot.clear()
	for i in range(BIL_SLOT):
		var kad: Control
		if _senarai[i] == null:
			kad = _bina_kad_kosong(i)
		else:
			kad = _bina_kad_berisi(i, _senarai[i])
		_kad_slot.append(kad)
		_senarai_slot.add_child(kad)

## Tunjuk mesej ralat (contoh nama sudah wujud, minta nama lain).
func papar_ralat(teks: String) -> void:
	if _label_ralat != null:
		_label_ralat.text = str(teks)

func teks_ralat() -> String:
	return _label_ralat.text if _label_ralat != null else ""

func senarai_semasa() -> Array:
	return _senarai.duplicate(true)

func _bina_kad_kosong(slot: int) -> Control:
	var kad := PanelContainer.new()
	kad.name = "Slot%d" % slot
	kad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	kad.custom_minimum_size = Vector2(0.0, 86.0)
	kad.mouse_filter = Control.MOUSE_FILTER_STOP
	kad.add_theme_stylebox_override("panel", _gaya_kad_kosong(false))

	var isi := HBoxContainer.new()
	isi.name = "IsiCipta"
	isi.alignment = BoxContainer.ALIGNMENT_CENTER
	isi.add_theme_constant_override("separation", 8)
	isi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kad.add_child(isi)

	var ikon := TextureRect.new()
	ikon.name = "IkonPlus"
	ikon.texture = _tekstur_plus()
	ikon.custom_minimum_size = Vector2(34.0, 34.0)
	ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ikon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	isi.add_child(ikon)

	var label := Label.new()
	label.name = "LabelCipta"
	label.text = "Create New Character"
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color(0.78, 0.93, 1.0, 1.0))
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	isi.add_child(label)

	# Butang lut sinar penuh kad: seluruh slot boleh ditekan. Teks sama
	# disimpan pada butang untuk aksesibiliti dan ujian automatik.
	var butang := Button.new()
	butang.name = "ButangCipta"
	butang.text = "Create New Character"
	butang.flat = true
	butang.focus_mode = Control.FOCUS_NONE
	butang.modulate.a = 0.0
	butang.mouse_filter = Control.MOUSE_FILTER_STOP
	butang.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	butang.size_flags_vertical = Control.SIZE_EXPAND_FILL
	butang.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	butang.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	butang.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	butang.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	butang.pressed.connect(_on_cipta.bind(slot))
	kad.add_child(butang)
	return kad

func _bina_kad_berisi(slot: int, profil: Dictionary) -> Control:
	var kad := PanelContainer.new()
	kad.name = "Slot%d" % slot
	kad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	kad.custom_minimum_size = Vector2(0.0, 86.0)
	kad.mouse_filter = Control.MOUSE_FILTER_STOP
	kad.add_theme_stylebox_override("panel", _gaya_kad_berisi())
	kad.gui_input.connect(_on_kad_input.bind(slot))

	var isi := HBoxContainer.new()
	isi.name = "Isi"
	isi.add_theme_constant_override("separation", 8)
	isi.size_flags_vertical = Control.SIZE_EXPAND_FILL
	isi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kad.add_child(isi)

	var kepala := Control.new()
	kepala.name = "Kepala"
	kepala.custom_minimum_size = SAIZ_KEPALA
	kepala.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kepala.clip_contents = false
	kepala.mouse_filter = Control.MOUSE_FILTER_IGNORE
	isi.add_child(kepala)

	var gaya := int(profil.get("gaya_rambut", 0))
	var lapisan: Dictionary = ProfilRef.lapisan_gaya(gaya)
	var warna_kulit: Color = ProfilRef.warna_kulit_ke(int(profil.get("warna_kulit", 0)))
	var warna_rambut: Color = ProfilRef.warna_rambut_ke(int(profil.get("warna_rambut", 0)))

	var mat_kulit := ShaderMaterial.new()
	mat_kulit.shader = SHADER_WARNA_KEPALA
	mat_kulit.set_shader_parameter("mod_lapisan", 1)
	mat_kulit.set_shader_parameter("warna_kulit", warna_kulit)
	mat_kulit.set_shader_parameter("warna_rambut", warna_rambut)
	var lap_kulit := _buat_lapisan("Kulit", mat_kulit, lapisan.get("kulit", null) as Texture2D)
	kepala.add_child(lap_kulit)
	lap_kulit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var mat_rambut := ShaderMaterial.new()
	mat_rambut.shader = SHADER_WARNA_KEPALA
	mat_rambut.set_shader_parameter("mod_lapisan", 2)
	mat_rambut.set_shader_parameter("warna_kulit", warna_kulit)
	mat_rambut.set_shader_parameter("warna_rambut", warna_rambut)
	var lap_rambut := _buat_lapisan("Rambut", mat_rambut, lapisan.get("rambut", null) as Texture2D)
	kepala.add_child(lap_rambut)
	lap_rambut.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var kanan := VBoxContainer.new()
	kanan.name = "Maklumat"
	kanan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kanan.size_flags_vertical = Control.SIZE_EXPAND_FILL
	kanan.add_theme_constant_override("separation", 1)
	kanan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	isi.add_child(kanan)

	var label_nama := Label.new()
	label_nama.name = "Nama"
	label_nama.text = str(profil.get("nama_pemain", ""))
	label_nama.clip_text = true
	label_nama.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label_nama.add_theme_font_size_override("font_size", 11)
	label_nama.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	label_nama.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kanan.add_child(label_nama)

	var label_jantina := Label.new()
	label_jantina.name = "Jantina"
	label_jantina.text = "Female" if str(profil.get("jantina", "lelaki")) == "perempuan" else "Male"
	label_jantina.add_theme_font_size_override("font_size", 8)
	label_jantina.add_theme_color_override("font_color", Color(0.69, 0.78, 0.86, 1.0))
	label_jantina.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kanan.add_child(label_jantina)

	var ruang := Control.new()
	ruang.name = "Ruang"
	ruang.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ruang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kanan.add_child(ruang)

	var butang := Button.new()
	butang.name = "ButangPilih"
	butang.text = "Select"
	butang.focus_mode = Control.FOCUS_NONE
	butang.custom_minimum_size = Vector2(0.0, 24.0)
	butang.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	butang.add_theme_font_size_override("font_size", 8)
	var sb_n := StyleBoxFlat.new()
	sb_n.bg_color = Color(0.04, 0.12, 0.18, 0.9)
	sb_n.border_color = Color(0.36, 0.84, 1.0, 0.9)
	sb_n.set_border_width_all(1)
	sb_n.set_corner_radius_all(4)
	sb_n.set_content_margin_all(3.0)
	var sb_h := sb_n.duplicate() as StyleBoxFlat
	sb_h.bg_color = Color(0.09, 0.28, 0.38, 0.98)
	sb_h.border_color = Color(0.5, 0.97, 1.0, 1.0)
	butang.add_theme_stylebox_override("normal", sb_n)
	butang.add_theme_stylebox_override("hover", sb_h)
	butang.add_theme_stylebox_override("pressed", sb_h)
	butang.add_theme_stylebox_override("focus", sb_h)
	butang.add_theme_color_override("font_color", Color(0.86, 0.97, 1.0, 1.0))
	butang.pressed.connect(_on_pilih.bind(slot))
	kanan.add_child(butang)
	return kad

func _gaya_kad_berisi() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.047, 0.125, 0.188, 1.0)
	sb.border_color = Color(0.30, 0.66, 0.84, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.set_content_margin_all(7.0)
	return sb

func _gaya_kad_kosong(hover: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.047, 0.125, 0.188, 1.0)
	sb.border_color = Color(0.42, 0.82, 1.0, 0.9) if hover else Color(0.30, 0.66, 0.84, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.set_content_margin_all(7.0)
	return sb

func _buat_lapisan(nama: String, mat: ShaderMaterial, teks: Texture2D) -> TextureRect:
	var tr := TextureRect.new()
	tr.name = nama
	tr.texture = teks
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.clip_contents = false
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.material = mat
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

## Bulatan plus cyan untuk slot kosong, dilukis terus ke ImageTexture.
func _tekstur_plus() -> Texture2D:
	var saiz := 36
	var img := Image.create(saiz, saiz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var pusat := (float(saiz) - 1.0) * 0.5
	var warna := Color(0.36, 0.84, 1.0, 1.0)
	for y in range(saiz):
		for x in range(saiz):
			var dx: float = float(x) - pusat
			var dy: float = float(y) - pusat
			var r: float = sqrt(dx * dx + dy * dy)
			var cincin: bool = r >= 14.5 and r <= 17.2
			var palang: bool = (absf(dx) <= 1.7 and absf(dy) <= 7.0) \
				or (absf(dy) <= 1.7 and absf(dx) <= 7.0)
			if cincin or palang:
				img.set_pixel(x, y, warna)
	return ImageTexture.create_from_image(img)

func _on_kad_input(event: InputEvent, slot: int) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_on_pilih(slot)

func _on_cipta(slot: int) -> void:
	cipta_diminta.emit(slot)

func _on_pilih(slot: int) -> void:
	pilih_diminta.emit(slot)

func _on_kembali() -> void:
	kembali_diminta.emit()
