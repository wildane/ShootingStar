extends CharacterBody2D

const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")

# --- EXPORTED CONFIGURATIONS ---
@export_group("Movement Speeds")
@export var wander_speed: float = 30.0       
@export var flee_speed: float = 120.0        
@export var panic_speed_multiplier: float = 1.8 

@export_group("AI Parameters & Ranges")
@export var detection_radius: float = 150.0   
@export var flee_distance_target: float = 600.0 
@export var wander_change_time: float = 3.0  

@export_group("Boundary Settings")
@export var max_radius: float = 1500.0       
@export var custom_center_node: Node2D      

# --- INTERNAL VARIABLES ---
var global_center_position: Vector2 = Vector2.ZERO
var current_speed: float = 30.0
var move_direction: Vector2 = Vector2.RIGHT
var wander_timer: float = 0.0
var target_player: Node2D = null

var is_fleeing: bool = false
var is_panicking: bool = false
var panic_timer: float = 0.0

var flee_start_position: Vector2 = Vector2.ZERO
var is_braking: bool = false
var braking_timer: float = 0.0
var is_returning_home: bool = false
var is_dying: bool = false 
var _dikecualikan: Array[Node] = []

## Jenis mob: ikan ini tidak menyerang pemain. Bila ditembak, ia lari daripada
## penembak selama 3 saat, kemudian tenang semula berhampiran tempat asal.
@export_group("Jenis Mob")
@export var jenis_asal: JenisMob.Jenis = JenisMob.Jenis.PASSIVE
var jenis: JenisMob.Jenis = JenisMob.Jenis.PASSIVE
var keadaan: JenisMob.Keadaan = JenisMob.Keadaan.TENANG

@onready var sprite: Sprite2D = $Sprite2D

func _ready() -> void:
	jenis = jenis_asal
	collision_mask = LapisanRef.mask_mob_dengan_penghalang(self, collision_mask)
	_pick_random_direction()
	global_center_position = custom_center_node.global_position if is_instance_valid(custom_center_node) else global_position

## Pemain sasaran. Single player: pemain/kapal tempatan seperti biasa.
## Server multiplayer: proksi pemain sebenar (kumpulan "PemainServer"),
## pilih yang terdekat supaya ikan bertindak pada pemain berhampiran.
func _cari_pemain() -> Node2D:
	var senarai := get_tree().get_nodes_in_group("PemainServer")
	if senarai.is_empty():
		return SasaranPemain.cari(get_tree())
	var terdekat: Node2D = null
	var jarak: float = INF
	for p in senarai:
		if not (p is Node2D) or not SasaranPemain.hidup(p):
			continue
		var d: float = global_position.distance_to((p as Node2D).global_position)
		if d < jarak:
			jarak = d
			terdekat = p as Node2D
	return terdekat

func _physics_process(delta: float) -> void:
	if is_dying: return 
	JenisMob.kecualikan_pemain(self, _dikecualikan)
	
	# Sasaran: kapal yang dipandu (pemain di dalamnya) atau pemain berjalan.
	target_player = _cari_pemain()

	var player_nearby: bool = false
	if is_instance_valid(target_player):
		var distance_to_player = global_position.distance_to(target_player.global_position)
		if distance_to_player <= detection_radius:
			player_nearby = true

	var distance_from_spawn = global_position.distance_to(global_center_position)
	
	# --- STATE MACHINE PRIORITY ---
	if player_nearby and not is_fleeing and not is_panicking:
		is_returning_home = false  
		is_fleeing = true
		flee_start_position = global_position
		# TUKAR: Ambil arah rawak (random) semasa mula flee
		_pick_random_direction()

	elif distance_from_spawn > max_radius and not is_returning_home and not player_nearby:
		is_returning_home = true
		is_fleeing = false
		is_braking = false
		is_panicking = false

	# --- EXECUTE STATES ---
	if is_returning_home:
		move_direction = lerp(move_direction, (global_center_position - global_position).normalized(), 5.0 * delta).normalized()
		current_speed = wander_speed
		if distance_from_spawn < 30.0: 
			is_returning_home = false
			_pick_random_direction()
			
	elif is_panicking:
		# Lari daripada penembak. Tempoh dikira sendiri (3 saat) supaya ikan
		# tidak terus panik selepas penembak berhenti menembak.
		panic_timer -= delta
		current_speed = flee_speed * panic_speed_multiplier
		# Jangan lari keluar dunia: bila menghampiri had, pusing balik.
		if distance_from_spawn > max_radius * 0.85:
			move_direction = lerp(move_direction,
				(global_center_position - global_position).normalized(),
				5.0 * delta).normalized()
		if panic_timer <= 0.0:
			is_panicking = false
			keadaan = JenisMob.Keadaan.TENANG
			# Kembali tenang berhampiran tempat asal, bukan terus merayau jauh.
			is_fleeing = false
			is_braking = false
			is_returning_home = true
		
	elif is_fleeing:
		current_speed = flee_speed
		if global_position.distance_to(flee_start_position) >= flee_distance_target:
			is_fleeing = false
			is_braking = true
			braking_timer = 1.0 
		# DIKEMAS KINI: Kod lama yang memaksa arah bertentangan pemain dibuang dari sini

	elif is_braking:
		braking_timer -= delta
		current_speed = lerp(wander_speed, flee_speed, clamp(braking_timer, 0.0, 1.0))
		if braking_timer <= 0.0:
			is_braking = false
			_pick_random_direction()
	else:
		current_speed = wander_speed
		wander_timer += delta
		if wander_timer >= wander_change_time: _pick_random_direction()

	# INTEGRASI FIZIK
	velocity = JenisMob.pisahkan_mob(self, move_direction * current_speed)
	if move_and_slide() or is_on_wall():
		_handle_physics_bounce()

	if move_direction != Vector2.ZERO:
		rotation = lerp_angle(rotation, move_direction.angle(), 8.0 * delta)

func _pick_random_direction() -> void:
	wander_timer = 0.0
	move_direction = Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized()

func _handle_physics_bounce() -> void:
	var collision_count = get_slide_collision_count()
	if collision_count > 0:
		# DIKEMAS KINI: Kod tolak HP dibuang sepenuhnya.
		# Semua jenis perlanggaran (termasuk pemain) akan menyebabkan ikan melantun secara fizik.
		move_direction = move_direction.bounce(get_slide_collision(0).get_normal()).normalized()
		is_fleeing = false
		is_panicking = false
		is_braking = false
		wander_timer = 0.0

## Ditembak: lari daripada penembak selama 3 saat. Penembak dalam praktiknya
## ialah pemain atau kapal yang dipandu, jadi arah larian diambil daripada
## posisi pemain semasa.
func trigger_panic_movement() -> void:
	is_panicking = true
	keadaan = JenisMob.Keadaan.LARI
	is_fleeing = false
	is_braking = false
	is_returning_home = false
	panic_timer = JenisMob.MASA_LARI
	flee_start_position = global_position
	var penembak: Node2D = _cari_pemain()
	if is_instance_valid(penembak):
		var jauh: Vector2 = global_position - penembak.global_position
		if jauh.length() > 0.01:
			move_direction = jauh.normalized()
			return
	_pick_random_direction()
