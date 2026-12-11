extends Node2D

## Kapal angkasa kecil (2x2 tile).
##
## Pemain sentuh kapal untuk buka menu, kemudian tekan Board. Semasa memandu,
## pemain disembunyi dan kapal bergerak dengan kawalan yang sama seperti pemain:
## joystick sentuh, klik/tap untuk gerak, dan WASD. Butang Exit di penjuru
## kiri atas mengeluarkan pemain semula.

## Menara rail gun kecil: pangkal bulat dan laras panjang. Ia berpusing bebas
## 360 darjah untuk menghala ke musuh.
class MenaraRailgun:
	extends Node2D

	const PANJANG_LARAS: float = 9.0
	const WARNA_BESI := Color(0.20, 0.22, 0.27, 1.0)
	const WARNA_KELULI := Color(0.44, 0.48, 0.55, 1.0)
	const WARNA_CAHAYA := Color(0.42, 0.86, 1.0, 1.0)

	## Halakan laras ke arah unit. Laras menghala ke -Y dalam ruang tempatan.
	func halakan(arah: Vector2, delta: float, kelajuan: float) -> void:
		if arah.length() < 0.001:
			return
		rotation = lerp_angle(rotation, arah.angle() + PI * 0.5, clampf(kelajuan * delta, 0.0, 1.0))

	## Titik hujung laras dalam koordinat dunia.
	func muncung() -> Vector2:
		return to_global(Vector2(0.0, -PANJANG_LARAS))

	func _draw() -> void:
		draw_rect(Rect2(-1.5, -PANJANG_LARAS, 3.0, PANJANG_LARAS), WARNA_BESI)
		draw_rect(Rect2(-1.0, -PANJANG_LARAS + 1.0, 2.0, PANJANG_LARAS - 1.0), WARNA_KELULI)
		draw_rect(Rect2(-1.0, -PANJANG_LARAS - 2.0, 2.0, 2.0), WARNA_CAHAYA)
		draw_circle(Vector2.ZERO, 4.0, WARNA_BESI)
		draw_circle(Vector2.ZERO, 3.0, WARNA_KELULI)
		draw_circle(Vector2.ZERO, 1.6, WARNA_CAHAYA)

const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")
const TEKSTUR := preload("res://scene/level_3/build_system/Spaceship/spaceship.png")
const PELURU := preload("res://scene/level_3/build_system/Spaceship/SpaceshipBullet.tscn")

@export_group("Pergerakan Kapal")
@export var kelajuan: float = 120.0
@export var rotation_speed: float = 12.0

@export_group("Tetapan Joystick")
@export var joystick_range: float = 60.0
@export var deadzone: float = 0.1

@export_group("Klik Untuk Gerak")
@export var click_to_move: bool = true
@export var jarak_berhenti: float = 4.0

@export_group("Papan Kekunci (WASD)")
@export var papan_kekunci_aktif: bool = true

@export_group("Senjata Kapal")
## Jarak kapal mengesan musuh. Sama konsep dengan dron: tembak hanya bila
## ada musuh dalam jarak ini dan laluan lurus tidak terhalang.
@export var detection_range: float = 220.0
# Lapisan dinding/pintu (2) dan persekitaran/meteorit (8) menghalang tembakan.
@export_flags_2d_physics var layers_that_block: int = 2 | 8
@export_flags_2d_physics var layers_for_enemies: int = 1
## Setiap sela ini kedua-dua menara rail gun tembak: satu peluru setiap
## menara. 1.0 = sekali sesaat.
@export var sela_tembakan: float = 1.0
## Jarak lekapan menara rail gun dari tengah kapal (kiri dan kanan).
@export var jarak_menara: float = 8.0
## Kelajuan menara berpusing menuju musuh.
@export var kelajuan_pusing_menara: float = 12.0

## Jarak sentuh pemain ke kapal untuk menu boleh dibuka.
const JARAK_DEKAT: float = 56.0

var _dipandu: bool = false
var _pemain: Node2D = null
var _mesin_state: Node = null
var _badan: Node2D = null
var _sprite: Sprite2D = null
var _menara: Array[MenaraRailgun] = []
var _lapis: CanvasLayer = null
var _menu: PanelContainer = null
var _butang_board: Button = null
var _butang_keluar: Button = null
var masa_ketikan_terakhir: float = 0.0
const SELA_MASA_MINIMUM: float = 0.2

# Keadaan kawalan sentuh, sama seperti AstroBaseState.
var _touches: Dictionary = {}
var _joystick_id: int = -1
var _joystick_pusat: Vector2 = Vector2.ZERO
var _joystick_arah: Vector2 = Vector2.ZERO
var _sasaran: Vector2 = Vector2.ZERO
var _ada_sasaran: bool = false
var _masa_tembak: float = 0.0
var _musuh: Node2D = null

func _ready() -> void:
	add_to_group("Spaceship")
	z_index = 5

	# Badan kapal berputar mengikut arah terbang. Sprite dan menara adalah
	# anak badan, jadi semuanya berpusing bersama.
	_badan = Node2D.new()
	_badan.name = "Badan"
	add_child(_badan)

	_sprite = Sprite2D.new()
	_sprite.name = "Sprite2D"
	_sprite.texture = TEKSTUR
	_sprite.scale = Vector2(0.25, 0.25)
	_badan.add_child(_sprite)

	_bina_menara()

	_lapis = CanvasLayer.new()
	_lapis.name = "CanvasLayer"
	_lapis.layer = 10
	add_child(_lapis)

	_bina_menu()
	_bina_butang_keluar()

func _bina_menara() -> void:
	_menara.clear()
	for tanda in [-1.0, 1.0]:
		var menara := MenaraRailgun.new()
		menara.name = "RailgunKiri" if tanda < 0.0 else "RailgunKanan"
		menara.position = Vector2(jarak_menara * tanda, 0.0)
		_badan.add_child(menara)
		_menara.append(menara)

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
	_kosongkan_sentuhan()
	_ikut_pemain()
	_masa_tembak = 0.0
	Sfx.mainkan("menu_tutup", -7.0)
	Sfx.mainkan_di("kapal_enjin", global_position, -6.0)
	set_physics_process(true)
	set_process_unhandled_input(true)

func _keluar() -> void:
	_dipandu = false
	_musuh = null
	_kosongkan_sentuhan()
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
# KAWALAN MEMANDU: joystick sentuh, klik/tap gerak, WASD
# ----------------------------------------------------------
func _kosongkan_sentuhan() -> void:
	_touches.clear()
	_joystick_id = -1
	_joystick_pusat = Vector2.ZERO
	_joystick_arah = Vector2.ZERO
	_ada_sasaran = false

# Klik kiri + herek mouse ditukar jadi sentuhan maya (jari 0), sama seperti
# AstroStateMachine, supaya joystick sentuh berfungsi di desktop.
func _input_sentuhan(event: InputEvent) -> InputEvent:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var sentuhan := InputEventScreenTouch.new()
		sentuhan.index = 0
		sentuhan.position = event.position
		sentuhan.pressed = event.pressed
		return sentuhan
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		var heret := InputEventScreenDrag.new()
		heret.index = 0
		heret.position = event.position
		heret.relative = event.relative
		return heret
	return event

func _unhandled_input(event: InputEvent) -> void:
	if not _dipandu:
		return
	var ev := _input_sentuhan(event)

	if ev is InputEventScreenTouch:
		# Sentuhan yang dibatalkan sistem dikira lepas jari.
		if ev.pressed and not ev.canceled:
			_touches[ev.index] = ev.position
			if _joystick_id == -1:
				_joystick_id = ev.index
				_joystick_pusat = ev.position
				_joystick_arah = Vector2.ZERO
				# CLICK TO MOVE: tekan = terbang ke titik yang ditekan.
				if click_to_move:
					_sasaran = _skrin_ke_dunia(ev.position)
					_ada_sasaran = true
		else:
			_touches.erase(ev.index)
			if ev.index == _joystick_id:
				_joystick_id = -1
				_joystick_arah = Vector2.ZERO

	elif ev is InputEventScreenDrag:
		# Abaikan drag jari hantu (tiada rekod tekan).
		if not _touches.has(ev.index):
			return
		_touches[ev.index] = ev.position
		if ev.index == _joystick_id:
			var delta: Vector2 = ev.position - _joystick_pusat
			if delta.length() > joystick_range:
				delta = delta.limit_length(joystick_range)
			var normalized: Vector2 = delta / joystick_range
			if normalized.length() < deadzone:
				_joystick_arah = Vector2.ZERO
			else:
				_joystick_arah = normalized
				_ada_sasaran = false # joystick ambil alih kawalan

func arah_papan_kekunci() -> Vector2:
	if not papan_kekunci_aktif:
		return Vector2.ZERO
	var arah := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A):
		arah.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		arah.x += 1.0
	if Input.is_physical_key_pressed(KEY_W):
		arah.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		arah.y += 1.0
	if arah == Vector2.ZERO:
		return Vector2.ZERO
	return arah.normalized()

func _skrin_ke_dunia(pos_skrin: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * pos_skrin

func _physics_process(delta: float) -> void:
	if not _dipandu:
		return

	# Joystick sentuh diutamakan, kemudian WASD.
	var arah: Vector2 = _joystick_arah
	if arah.length() <= 0.01:
		arah = arah_papan_kekunci()
		if arah != Vector2.ZERO:
			_ada_sasaran = false

	# CLICK TO MOVE: kalau tiada arahan manual, pergi ke titik yang ditekan.
	if arah.length() == 0.0 and _ada_sasaran:
		var ke_sasaran: Vector2 = _sasaran - global_position
		if ke_sasaran.length() <= jarak_berhenti:
			_ada_sasaran = false
			global_position = _sasaran
		else:
			arah = ke_sasaran.normalized()

	if arah.length() > 0.01:
		global_position += arah * kelajuan * delta
		if _badan != null:
			_badan.rotation = lerp_angle(_badan.rotation,
				arah.angle() + PI * 0.5, rotation_speed * delta)

	# Senjata: dua menara rail gun berpusing 360 darjah. Tembak hanya bila ada
	# musuh dalam jarak dan laluan lurus bebas dinding.
	if _masa_tembak > 0.0:
		_masa_tembak -= delta
	_musuh = _cari_musuh()
	_halakan_menara(delta)
	if is_instance_valid(_musuh) and _masa_tembak <= 0.0:
		_masa_tembak = sela_tembakan
		_tembak(_musuh)

	_ikut_pemain()

# Arah muncung kapal (hadapan kapal).
func _arah_hadapan() -> Vector2:
	if _badan == null:
		return Vector2.UP
	return Vector2.UP.rotated(_badan.rotation)

func _halakan_menara(delta: float) -> void:
	if _menara.is_empty():
		return
	for menara in _menara:
		if not is_instance_valid(menara):
			continue
		if is_instance_valid(_musuh):
			menara.halakan(_musuh.global_position - menara.global_position, delta, kelajuan_pusing_menara)
		else:
			menara.halakan(_arah_hadapan(), delta, kelajuan_pusing_menara)

# Musuh terdekat dalam detection_range dengan laluan lurus bebas dinding.
# Pandangan 360 darjah kerana menara rail gun boleh berpusing penuh.
func _cari_musuh() -> Node2D:
	var terdekat: Node2D = null
	var jarak_terdekat: float = detection_range
	for calon in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(calon) or calon is not Node2D:
			continue
		if calon.get("is_dying") == true:
			continue
		var jarak: float = global_position.distance_to(calon.global_position)
		if jarak <= 0.01 or jarak >= jarak_terdekat:
			continue
		if _laluan_jelas(calon) and jarak < jarak_terdekat:
			jarak_terdekat = jarak
			terdekat = calon
	return terdekat

func _laluan_jelas(musuh: Node2D) -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position, musuh.global_position)
	query.collision_mask = layers_that_block | layers_for_enemies
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var hasil := get_world_2d().direct_space_state.intersect_ray(query)
	if hasil.is_empty():
		return true
	var kena = hasil.get("collider")
	return kena == musuh or (kena != null and kena.get_parent() == musuh)

func _tembak(musuh: Node2D) -> void:
	var induk: Node = get_tree().current_scene
	if induk == null:
		induk = get_parent()
	if induk == null:
		return
	var arah_ganti: Vector2 = (musuh.global_position - global_position).normalized()
	if arah_ganti == Vector2.ZERO:
		arah_ganti = _arah_hadapan()
	# Satu peluru dari muncung setiap menara rail gun.
	for menara in _menara:
		if not is_instance_valid(menara):
			continue
		var muncung: Vector2 = menara.muncung()
		# Setiap peluru menghala ke musuh dari muncungnya sendiri supaya tepat
		# walaupun musuh kecil, sama seperti peluru dron.
		var arah: Vector2 = (musuh.global_position - muncung).normalized()
		var peluru = PELURU.instantiate()
		induk.add_child(peluru)
		peluru.global_position = muncung
		peluru.arah = arah if arah != Vector2.ZERO else arah_ganti
	Sfx.mainkan_di("kapal_tembak", global_position, -9.0)
