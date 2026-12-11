extends Node2D

## Kapal angkasa kecil (2x2 tile).
##
## Pemain sentuh kapal untuk buka menu, kemudian tekan Board. Semasa memandu,
## pemain disembunyi dan kapal bergerak ke arah jari/klik yang ditahan.
## Butang Exit di penjuru kanan atas mengeluarkan pemain semula.

const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")
const TEKSTUR := preload("res://scene/level_3/build_system/Spaceship/spaceship.png")

@export var kelajuan: float = 95.0
## Jarak sentuh pemain ke kapal untuk menu boleh dibuka.
const JARAK_DEKAT: float = 56.0

var _dipandu: bool = false
var _pemain: Node2D = null
var _mesin_state: Node = null
var _sasaran: Vector2 = Vector2.ZERO
var _ada_sasaran: bool = false
var _sprite: Sprite2D = null
var _lapis: CanvasLayer = null
var _menu: PanelContainer = null
var _butang_board: Button = null
var _butang_keluar: Button = null
var masa_ketikan_terakhir: float = 0.0
const SELA_MASA_MINIMUM: float = 0.2

func _ready() -> void:
	add_to_group("Spaceship")
	z_index = 5

	_sprite = Sprite2D.new()
	_sprite.name = "Sprite2D"
	_sprite.texture = TEKSTUR
	_sprite.scale = Vector2(0.25, 0.25)
	add_child(_sprite)

	_lapis = CanvasLayer.new()
	_lapis.name = "CanvasLayer"
	_lapis.layer = 10
	add_child(_lapis)

	_bina_menu()
	_bina_butang_keluar()

func _bina_menu() -> void:
	_menu = PanelContainer.new()
	_menu.name = "MenuUI"
	_menu.custom_minimum_size = Vector2(140.0, 0.0)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu.visible = false
	TemaPerabot.pasang(_menu)
	_lapis.add_child(_menu)

	var susun := VBoxContainer.new()
	susun.add_theme_constant_override("separation", 4)
	_menu.add_child(susun)

	var tajuk := Label.new()
	tajuk.text = "Small Spaceship"
	tajuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tajuk.add_theme_font_size_override("font_size", 10)
	susun.add_child(tajuk)

	_butang_board = Button.new()
	_butang_board.name = "ButangBoard"
	_butang_board.text = "Board"
	_butang_board.pressed.connect(_naik)
	susun.add_child(_butang_board)

	var tutup := Button.new()
	tutup.text = "Close"
	tutup.pressed.connect(_tutup_menu)
	susun.add_child(tutup)

	if Sfx != null and Sfx.has_method("pasang_klik"):
		Sfx.pasang_klik(_menu)

func _bina_butang_keluar() -> void:
	_butang_keluar = Button.new()
	_butang_keluar.name = "ButangKeluar"
	_butang_keluar.text = "Exit"
	_butang_keluar.custom_minimum_size = Vector2(48.0, 22.0)
	_butang_keluar.position = Vector2(8.0, 8.0)
	_butang_keluar.visible = false
	_butang_keluar.pressed.connect(_keluar)
	_lapis.add_child(_butang_keluar)

# ----------------------------------------------------------
# SENTUH KAPAL UNTUK MENU
# ----------------------------------------------------------
func _input(event: InputEvent) -> void:
	if _dipandu:
		return
	var tap: bool = (event is InputEventScreenTouch and event.pressed) \
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if not tap:
		return
	if _menu != null and _menu.visible:
		return
	var kawalan := get_viewport().gui_get_hovered_control()
	if kawalan != null and kawalan.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return
	if not _dekat_pemain() or not _tap_kapal(event.position):
		return
	var masa := Time.get_ticks_msec() / 1000.0
	if masa - masa_ketikan_terakhir < SELA_MASA_MINIMUM:
		return
	masa_ketikan_terakhir = masa
	_menu.visible = true
	Sfx.mainkan("menu_fabrikasi", -7.0)
	get_viewport().set_input_as_handled()

func _dekat_pemain() -> bool:
	var pemain := get_tree().get_first_node_in_group("Player") as Node2D
	return pemain != null and is_instance_valid(pemain) \
		and global_position.distance_to(pemain.global_position) <= JARAK_DEKAT

func _tap_kapal(pos_skrin: Vector2) -> bool:
	var dunia: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * pos_skrin
	return Rect2(global_position - Vector2(22.0, 22.0), Vector2(44.0, 44.0)).has_point(dunia)

func _tutup_menu() -> void:
	_menu.visible = false
	Sfx.mainkan("menu_tutup", -7.0)

# ----------------------------------------------------------
# NAIK / KELUAR
# ----------------------------------------------------------
func _naik() -> void:
	var pemain := get_tree().get_first_node_in_group("Player") as Node2D
	if pemain == null or not is_instance_valid(pemain):
		return
	_pemain = pemain
	_mesin_state = pemain.get_node_or_null("StateMachine")
	_dipandu = true
	_menu.visible = false
	_butang_keluar.visible = true
	pemain.visible = false
	pemain.velocity = Vector2.ZERO
	if _mesin_state != null:
		_mesin_state.set_process_unhandled_input(false)
		_mesin_state.set_physics_process(false)
	_ikut_pemain()
	Sfx.mainkan("menu_tutup", -7.0)
	Sfx.mainkan_di("kapal_enjin", global_position, -6.0)
	set_physics_process(true)
	set_process_unhandled_input(true)

func _keluar() -> void:
	_dipandu = false
	_ada_sasaran = false
	_butang_keluar.visible = false
	set_physics_process(false)
	set_process_unhandled_input(false)
	if _pemain != null and is_instance_valid(_pemain):
		_pemain.visible = true
		_pemain.global_position = global_position + Vector2(0.0, 26.0)
		_pemain.velocity = Vector2.ZERO
		if _mesin_state != null:
			_mesin_state.set_process_unhandled_input(true)
			_mesin_state.set_physics_process(true)
	Sfx.mainkan("menu_tutup", -7.0)

func _ikut_pemain() -> void:
	if _pemain != null and is_instance_valid(_pemain):
		_pemain.global_position = global_position

# ----------------------------------------------------------
# MEMANDU: tahan jari/klik pada skrin untuk terbang ke arah itu
# ----------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if not _dipandu:
		return
	var dunia: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * event.position
	if event is InputEventScreenTouch:
		if event.pressed:
			_sasaran = dunia
			_ada_sasaran = true
		else:
			_ada_sasaran = false
	elif event is InputEventScreenDrag:
		_sasaran = dunia
		_ada_sasaran = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_sasaran = dunia
			_ada_sasaran = true
		else:
			_ada_sasaran = false

func _physics_process(delta: float) -> void:
	if not _dipandu:
		return
	if _ada_sasaran:
		var arah: Vector2 = _sasaran - global_position
		var jarak: float = arah.length()
		if jarak > 3.0:
			var halaju: Vector2 = arah / jarak * kelajuan
			global_position += halaju * delta
			if _sprite != null:
				_sprite.rotation = halaju.angle() + PI * 0.5
		elif jarak > 0.0:
			global_position = _sasaran
	_ikut_pemain()
