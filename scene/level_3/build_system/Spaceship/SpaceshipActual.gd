extends Node2D

## Kapal angkasa kecil (2x2 tile).
##
## Pemain sentuh kapal untuk buka menu, kemudian tekan Board. Semasa memandu,
## pemain disembunyi dan kapal bergerak dengan kawalan yang sama seperti pemain:
## joystick sentuh, klik/tap untuk gerak, dan WASD. Butang Exit di penjuru
## kiri atas mengeluarkan pemain semula.

## Api ekzos di belakang kapal. Panjang api ikut kelajuan kapal: makin laju,
## makin panjang. Api berkelip sedikit supaya nampak hidup.
class ApiEkzos:
	extends Node2D

	## Kedudukan muncung enjin dalam ruang tempatan badan kapal.
	const ENJIN: Array[Vector2] = [Vector2(-4.0, 13.0), Vector2(0.0, 13.0), Vector2(4.0, 13.0)]
	const WARNA_LUAR := Color(0.30, 0.70, 1.0, 0.55)
	const WARNA_TENGAH := Color(0.55, 0.92, 1.0, 0.9)
	const WARNA_TERAS := Color(1.0, 1.0, 1.0, 0.95)

	var intensiti: float = 0.0
	var panjang_maks: float = 11.0
	var masa: float = 0.0

	func _draw() -> void:
		if intensiti <= 0.02:
			return
		# Kelip kecil supaya api nampak bergerak.
		var kelip: float = 0.85 + 0.15 * sin(masa * 34.0)
		var panjang: float = 2.0 + panjang_maks * intensiti * kelip
		for muncung in ENJIN:
			var hujung: Vector2 = muncung + Vector2(0.0, panjang)
			draw_colored_polygon(
				PackedVector2Array([muncung + Vector2(-2.0, 0.0), muncung + Vector2(2.0, 0.0),
					hujung + Vector2(0.8, 0.0), hujung + Vector2(-0.8, 0.0)]),
				WARNA_LUAR)
			draw_colored_polygon(
				PackedVector2Array([muncung + Vector2(-1.2, 0.0), muncung + Vector2(1.2, 0.0),
					hujung + Vector2(0.4, -1.0), hujung + Vector2(-0.4, -1.0)]),
				WARNA_TENGAH)
			draw_line(muncung, muncung + Vector2(0.0, panjang * 0.45), WARNA_TERAS, 1.4)

## Kilat kecil di hujung laras. Ia menyala sekejap kemudian hilang sendiri.
class KilatMuncung:
	extends Node2D

	const WARNA_TERAS := Color(1.0, 1.0, 1.0, 1.0)
	const WARNA_CAHAYA := Color(0.45, 0.88, 1.0, 0.85)

	func _draw() -> void:
		# Bintang kecil yang menghala ke hadapan laras (-Y).
		draw_line(Vector2(0.0, 5.0), Vector2(0.0, -6.0), WARNA_TERAS, 1.4)
		draw_line(Vector2(-4.0, 2.0), Vector2(4.0, -2.0), WARNA_CAHAYA, 1.2)
		draw_line(Vector2(-2.5, 4.0), Vector2(2.5, -1.0), WARNA_CAHAYA, 1.2)
		draw_circle(Vector2(0.0, 0.0), 2.2, WARNA_CAHAYA)

	func nyala() -> void:
		scale = Vector2(1.3, 1.3)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(self, "scale", Vector2(0.3, 0.3), 0.12)
		tw.tween_property(self, "modulate:a", 0.0, 0.12)
		tw.chain().tween_callback(queue_free)

## Menara rail gun kecil: pangkal bulat dan laras panjang. Ia berpusing bebas
## 360 darjah untuk menghala ke musuh.
class MenaraRailgun:
	extends Node2D

	const PANJANG_LARAS: float = 9.0
	const WARNA_BESI := Color(0.20, 0.22, 0.27, 1.0)
	const WARNA_KELULI := Color(0.44, 0.48, 0.55, 1.0)
	const WARNA_CAHAYA := Color(0.42, 0.86, 1.0, 1.0)

	## Halakan laras ke sudut tempatan yang diberi. Laras menghala ke -Y.
	func halakan_rot(sudut: float, delta: float, kelajuan: float) -> void:
		rotation = lerp_angle(rotation, sudut, clampf(kelajuan * delta, 0.0, 1.0))

	## Arah laras dalam ruang tempatan menara (-Y) ditukar ke arah dunia.
	func arah_laras() -> Vector2:
		return Vector2.UP.rotated(global_rotation)

	## Titik hujung laras dalam koordinat dunia.
	func muncung() -> Vector2:
		return to_global(Vector2(0.0, -PANJANG_LARAS))

	## Kilat kecil di hujung laras.
	func kilat() -> void:
		var kesan := KilatMuncung.new()
		kesan.name = "KilatMuncung"
		kesan.position = Vector2(0.0, -PANJANG_LARAS - 1.0)
		add_child(kesan)
		kesan.nyala()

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
@export_group("Api Ekzos")
## Panjang maksimum api ekzos (px) bila kapal terbang laju penuh.
@export var panjang_ekzos: float = 11.0
## Saiz api ekzos ikut kelajuan semasa: 0 = berhenti, 1 = laju penuh.
var _intensiti_ekzos: float = 0.0
var _masa_api: float = 0.0

## Laras mesti dalam sudut ini (darjah) sebelum menembak. Ini menjamin muncung
## dan peluru menghala ke arah yang sama.
@export var toleransi_laras: float = 6.0

## Jarak sentuh pemain ke kapal untuk menu boleh dibuka.
const JARAK_DEKAT: float = 56.0

var _dipandu: bool = false
var _pemain: Node2D = null
var _mesin_state: Node = null
var _badan: Node2D = null
var _sprite: Sprite2D = null
var _menara: Array[MenaraRailgun] = []
var _ekzos: ApiEkzos = null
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
	_bina_ekzos()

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

func _bina_ekzos() -> void:
	_ekzos = ApiEkzos.new()
	_ekzos.name = "ApiEkzos"
	_ekzos.panjang_maks = panjang_ekzos
	_badan.add_child(_ekzos)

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

	# Api ekzos: panjang ikut kelajuan sebenar kapal.
	_kemas_kini_ekzos(arah, delta)

	# Senjata: dua menara rail gun berpusing 360 darjah. Tembak hanya bila ada
	# musuh dalam jarak dan laluan lurus bebas dinding.
	if _masa_tembak > 0.0:
		_masa_tembak -= delta
	_musuh = _cari_musuh()
	_halakan_menara(delta)
	if is_instance_valid(_musuh) and _masa_tembak <= 0.0:
		if _tembak(_musuh):
			_masa_tembak = sela_tembakan

	_ikut_pemain()

func _kemas_kini_ekzos(arah: Vector2, delta: float) -> void:
	if _ekzos == null or not is_instance_valid(_ekzos):
		return
	_masa_api += delta
	# Nisbah kelajuan semasa berbanding kelajuan maksimum kapal.
	var sasaran: float = 0.0
	if arah.length() > 0.01:
		sasaran = clampf(arah.length(), 0.0, 1.0)
	_intensiti_ekzos = move_toward(_intensiti_ekzos, sasaran, 3.0 * delta)
	_ekzos.intensiti = _intensiti_ekzos
	_ekzos.masa = _masa_api
	_ekzos.queue_redraw()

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
		var sasaran_arah: Vector2 = _arah_hadapan()
		if is_instance_valid(_musuh):
			sasaran_arah = _musuh.global_position - menara.global_position
		if sasaran_arah.length() < 0.001:
			continue
		# rotation menara adalah tempatan kepada badan, jadi tolak putaran badan.
		var sudut: float = sasaran_arah.angle() + PI * 0.5
		if _badan != null:
			sudut -= _badan.rotation
		menara.halakan_rot(sudut, delta, kelajuan_pusing_menara)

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

## Tembak satu peluru dari setiap menara yang larasnya sudah menghala ke musuh.
## Peluru ikut arah laras, jadi muncung dan peluru sentiasa searah.
## Pulangkan true kalau sekurang-kurangnya satu peluru keluar.
func _tembak(musuh: Node2D) -> bool:
	var induk: Node = get_tree().current_scene
	if induk == null:
		induk = get_parent()
	if induk == null:
		return false
	var ditembak: bool = false
	for menara in _menara:
		if not is_instance_valid(menara):
			continue
		var muncung: Vector2 = menara.muncung()
		var arah_laras: Vector2 = menara.arah_laras()
		var ke_musuh: Vector2 = musuh.global_position - muncung
		if ke_musuh.length() < 0.001:
			continue
		# Jangan tembak selagi laras belum menghala ke musuh. Ini elak peluru
		# keluar ke arah lain daripada muncung.
		if absf(arah_laras.angle_to(ke_musuh)) > deg_to_rad(toleransi_laras):
			continue
		var peluru = PELURU.instantiate()
		induk.add_child(peluru)
		peluru.global_position = muncung
		peluru.arah = arah_laras
		menara.kilat()
		ditembak = true
	if ditembak:
		Sfx.mainkan_di("kapal_tembak", global_position, -9.0)
	return ditembak
