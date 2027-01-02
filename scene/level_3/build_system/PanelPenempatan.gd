extends CanvasLayer

## Pengawal ikon placement perabot: Rotate dan Cancel.
## Dua ikon ini duduk dalam baris yang sama dengan butang bina perabot
## (tukul) dalam BuildSystem dan kekal di tempat (tiada panel slide/pop out).
## Cancel memulangkan pemain ke senarai perabot.

signal rotate_ditekan
signal batal_ditekan

var butang_rotate: Button = null
var butang_cancel: Button = null
var _bs: Node = null

func _ready() -> void:
	layer = 96
	visible = false

func _cari_build_system() -> Node:
	if _bs != null and is_instance_valid(_bs):
		return _bs
	var pokok := get_tree()
	if pokok == null:
		return null
	_bs = pokok.get_first_node_in_group("BuildSystem")
	if _bs == null:
		var arus := pokok.current_scene
		if arus != null:
			_bs = arus.find_child("BuildSystem", true, false)
	return _bs

func _sambung() -> bool:
	var bs := _cari_build_system()
	if bs == null or not is_instance_valid(bs):
		return false
	if butang_rotate == null or not is_instance_valid(butang_rotate):
		butang_rotate = bs.get_node_or_null("HBoxContainer/ButtonRotate") as Button
	if butang_cancel == null or not is_instance_valid(butang_cancel):
		butang_cancel = bs.get_node_or_null("HBoxContainer/ButtonCancel") as Button
	if butang_rotate == null or butang_cancel == null:
		return false
	if not butang_rotate.pressed.is_connected(_on_rotate):
		butang_rotate.pressed.connect(_on_rotate)
	if not butang_cancel.pressed.is_connected(_on_cancel):
		butang_cancel.pressed.connect(_on_cancel)
	return true

func _on_rotate() -> void:
	rotate_ditekan.emit()

func _on_cancel() -> void:
	batal_ditekan.emit()

func tunjuk(_nama: String, _tekstur: Texture2D) -> void:
	if not _sambung():
		return
	butang_rotate.visible = true
	butang_cancel.visible = true
	visible = true

func sembunyi() -> void:
	if butang_rotate != null and is_instance_valid(butang_rotate):
		butang_rotate.visible = false
	if butang_cancel != null and is_instance_valid(butang_cancel):
		butang_cancel.visible = false
	visible = false

func klik_di(pos_skrin: Vector2) -> bool:
	if not visible:
		return false
	for b in [butang_rotate, butang_cancel]:
		if b != null and is_instance_valid(b) and b.visible:
			if (b as Control).get_global_rect().has_point(pos_skrin):
				return true
	return false
