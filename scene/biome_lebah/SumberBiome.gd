class_name SumberBiome
extends Area2D

## Sumber yang boleh dilombong atau dikutip semasa mengembara dalam biome.
## Pemain hanya perlu menyentuh dan berhenti sekejap. Buat masa ini tiada item
## dijatuhkan (drop kosong): bunyi dan serpihan sahaja.

signal habis

@export var tekstur: Texture2D
@export var nama_sumber: String = "Bijih"
@export var skala: float = 0.22
@export var masa_kutip: float = 1.1
@export var bunyi_kerja: String = "lombong"
@export var warna: Color = Color.WHITE
@export var isipadu_bunyi: float = -18.0

var _sprite: Sprite2D = null
var _masa: float = 0.0
var _di_dalam: bool = false
var _habis: bool = false


func _ready() -> void:
	add_to_group("SumberBiome")
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	_sprite = Sprite2D.new()
	_sprite.texture = tekstur
	_sprite.scale = Vector2.ONE * skala
	_sprite.modulate = warna
	add_child(_sprite)
	var bentuk := CollisionShape2D.new()
	var bulatan := CircleShape2D.new()
	bulatan.radius = 20.0
	bentuk.shape = bulatan
	add_child(bentuk)
	body_entered.connect(_on_masuk)
	area_entered.connect(_on_masuk)
	body_exited.connect(_on_keluar)
	area_exited.connect(_on_keluar)


func _process(delta: float) -> void:
	if _habis or not _di_dalam:
		if _sprite != null:
			_sprite.position = _sprite.position.lerp(Vector2.ZERO, 8.0 * delta)
		return
	_masa += delta
	# Bergegar sikit semasa dilombong, macam mesin menggerudi.
	if _sprite != null:
		_sprite.position = Vector2(randf_range(-1.4, 1.4), randf_range(-1.4, 1.4))
	if _masa >= masa_kutip:
		_kutip()


func _kutip() -> void:
	if _habis:
		return
	_habis = true
	Sfx.mainkan_di("kutip", global_position, isipadu_bunyi)
	Sfx.mainkan_di(bunyi_kerja, global_position, isipadu_bunyi - 4.0)
	_serpihan()
	emit_signal("habis")
	queue_free()


func _serpihan() -> void:
	var ibu := get_parent()
	if ibu == null:
		return
	var debu := CPUParticles2D.new()
	debu.position = position
	debu.amount = 14
	debu.lifetime = 0.6
	debu.one_shot = true
	debu.explosiveness = 1.0
	debu.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	debu.emission_sphere_radius = 16.0
	debu.direction = Vector2(0, -1)
	debu.spread = 180.0
	debu.gravity = Vector2.ZERO
	debu.initial_velocity_min = 26.0
	debu.initial_velocity_max = 74.0
	debu.color = warna.lerp(Color(1.0, 0.95, 0.8, 0.9), 0.35)
	ibu.add_child(debu)
	debu.emitting = true
	debu.finished.connect(debu.queue_free)


func _on_masuk(target: Node2D) -> void:
	if _habis or not _ialah_pemain(target):
		return
	_di_dalam = true
	_masa = 0.0
	Sfx.mainkan_di(bunyi_kerja, global_position, isipadu_bunyi)


func _on_keluar(target: Node2D) -> void:
	if _ialah_pemain(target):
		_di_dalam = false
		_masa = 0.0


func _ialah_pemain(target: Node2D) -> bool:
	if target == null:
		return false
	return target.is_in_group("Player") or target.name == "Player" or target.name == "SpaceShip"
