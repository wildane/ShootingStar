extends CanvasLayer

## Panel placement perabot: ikon + nama, butang Rotate dan Cancel.
## Gaya sama dengan menu sedia ada (TemaPerabot). Cancel memulangkan pemain
## ke senarai perabot.

const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")

signal rotate_ditekan
signal batal_ditekan

var panel: PanelContainer
var ikon: TextureRect
var label_nama: Label
var butang_rotate: Button
var butang_cancel: Button
var _tween: Tween = null

func _ready() -> void:
	layer = 96
	_bina()
	visible = false

func _bina() -> void:
	panel = PanelContainer.new()
	panel.name = "PanelPenempatan"
	TemaPerabot.pasang(panel)
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.offset_left = 6.0
	panel.offset_right = 186.0
	panel.offset_top = -78.0
	panel.offset_bottom = -6.0
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(panel)

	var lajur := VBoxContainer.new()
	lajur.add_theme_constant_override("separation", 4)
	panel.add_child(lajur)

	var baris_atas := HBoxContainer.new()
	baris_atas.add_theme_constant_override("separation", 6)
	lajur.add_child(baris_atas)

	ikon = TextureRect.new()
	ikon.name = "IkonPerabot"
	ikon.custom_minimum_size = Vector2(24.0, 24.0)
	ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	baris_atas.add_child(ikon)

	label_nama = Label.new()
	label_nama.name = "LabelNama"
	label_nama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_nama.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label_nama.clip_text = true
	label_nama.add_theme_font_size_override("font_size", 10)
	baris_atas.add_child(label_nama)

	var baris := HBoxContainer.new()
	baris.add_theme_constant_override("separation", 4)
	lajur.add_child(baris)

	butang_rotate = Button.new()
	butang_rotate.name = "ButtonRotate"
	butang_rotate.text = "Rotate"
	butang_rotate.focus_mode = Control.FOCUS_NONE
	butang_rotate.tooltip_text = "Rotate 90 degrees (R)"
	butang_rotate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	butang_rotate.custom_minimum_size = Vector2(0.0, 22.0)
	butang_rotate.pressed.connect(func(): rotate_ditekan.emit())
	baris.add_child(butang_rotate)

	butang_cancel = Button.new()
	butang_cancel.name = "ButtonCancel"
	butang_cancel.text = "Cancel"
	butang_cancel.focus_mode = Control.FOCUS_NONE
	butang_cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	butang_cancel.custom_minimum_size = Vector2(0.0, 22.0)
	butang_cancel.pressed.connect(func(): batal_ditekan.emit())
	baris.add_child(butang_cancel)

func tunjuk(nama: String, tekstur: Texture2D) -> void:
	_bina_jika_perlu()
	if _tween != null and _tween.is_valid():
		_tween.kill()
	label_nama.text = nama
	ikon.texture = tekstur
	visible = true
	# Slide masuk dari kiri (panel bawah Rotate/Cancel), saiz kekal.
	panel.offset_left = -186.0
	panel.offset_right = -6.0
	panel.modulate.a = 0.0
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(panel, "offset_left", 6.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(panel, "offset_right", 186.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(panel, "modulate:a", 1.0, 0.18)

func sembunyi() -> void:
	if is_instance_valid(panel):
		if _tween != null and _tween.is_valid():
			_tween.kill()
		visible = false

func _bina_jika_perlu() -> void:
	if not is_instance_valid(panel):
		_bina()

func klik_di(pos_skrin: Vector2) -> bool:
	if not visible or not is_instance_valid(panel):
		return false
	return panel.get_global_rect().has_point(pos_skrin)
