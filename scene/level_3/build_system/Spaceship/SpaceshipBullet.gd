extends Area2D

## Peluru kapal angkasa kecil. Dimiliki kapal: hanya kapal yang menembaknya.
## Arah ditetapkan oleh kapal melalui `arah` sebelum peluru bergerak.

@export var speed: float = 340.0
@export var damage: float = 12.0
@export var max_range: float = 280.0

var arah: Vector2 = Vector2.UP
var _titik_mula: Vector2 = Vector2.ZERO
var _arah_diset: bool = false

func _ready() -> void:
	body_entered.connect(_kena)
	area_entered.connect(_kena)
	_titik_mula = global_position
	# Peluru hilang sendiri kalau tiada apa yang dikenanya.
	get_tree().create_timer(2.0).timeout.connect(queue_free)

func _physics_process(delta: float) -> void:
	if not _arah_diset:
		_titik_mula = global_position
		_arah_diset = true

	global_position += arah * speed * delta
	rotation = arah.angle() + PI * 0.5

	if global_position.distance_to(_titik_mula) >= max_range:
		queue_free()

func _kena(objek: Node) -> void:
	var sasaran: Node = objek
	if objek is Area2D and objek.get_parent() != null:
		sasaran = objek.get_parent()

	if sasaran.is_in_group("enemy"):
		var sumber_hp: Node = sasaran
		if sasaran.has_node("HealthComponent"):
			sumber_hp = sasaran.get_node("HealthComponent")
			sumber_hp.take_damage(damage)
		elif sasaran.has_method("take_damage"):
			sasaran.take_damage(damage)
		if is_instance_valid(sasaran):
			DamageNumber.tunjuk(sasaran, sasaran.global_position, damage)
		queue_free()
		return

	# Dinding, pintu, perabot atau asteroid: peluru terhenti.
	if sasaran is StaticBody2D or objek is StaticBody2D:
		queue_free()
