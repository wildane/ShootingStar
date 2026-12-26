extends Area2D

# ==========================================================
# SENGAT RATU - projektil serangan jauh ratu lebah.
# Terbang lurus ke arah pemain, kemudian hilang selepas kena
# atau selepas jarak/hayat habis. Lebah lain tidak tercedera.
# ==========================================================

@export var kelajuan: float = 300.0
@export var jarak_maksimum: float = 460.0
@export var hayat: float = 2.2
@export var kerosakan: int = 1

var arah: Vector2 = Vector2.RIGHT
var jarak_dilalui: float = 0.0
var masa_hidup: float = 0.0
var sudah_kena: bool = false
## Klien multiplayer: cermin visual sahaja (tiada collision/damage tempatan).
var visual_mp: bool = false
## Penanda server: sengat sudah mengenai badan (untuk kesan kena klien).
var kena_badan: bool = false


func _ready() -> void:
	if visual_mp:
		collision_layer = 0
		collision_mask = 0
		set_deferred("monitoring", false)
		set_deferred("monitorable", false)
		queue_redraw()
		return
	add_to_group("SengatRatu")
	body_entered.connect(_on_body_entered)
	queue_redraw()


## Dipanggil ratu sejurus selepas projektil ditambah ke scene.
func tembak(hala: Vector2, dmg: int = 1) -> void:
	arah = hala.normalized()
	kerosakan = dmg
	rotation = arah.angle()
	Sfx.mainkan_di("lebah_sengat", global_position, -12.0, 1.15)


func _physics_process(delta: float) -> void:
	if sudah_kena:
		return
	var langkah: float = kelajuan * delta
	global_position += arah * langkah
	jarak_dilalui += langkah
	masa_hidup += delta
	if jarak_dilalui >= jarak_maksimum or masa_hidup >= hayat:
		_hilang()


func _on_body_entered(body: Node) -> void:
	if sudah_kena or not is_instance_valid(body):
		return
	# Jangan cedera sesama sendiri.
	if body.is_in_group("Lebah") or body.is_in_group("enemy") or body.is_in_group("enemies"):
		return
	# Pemain mati masih dalam scene: sengat terbang lepas, tidak kena sesiapa.
	if not SasaranPemain.hidup(body):
		return
	if body is StaticBody2D:
		_hilang()
		return
	_kena(body)


func _kena(body: Node) -> void:
	sudah_kena = true
	kena_badan = true
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	var hc = body.get_node_or_null("HealthComponent")
	if hc != null and hc.has_method("take_damage"):
		hc.take_damage(kerosakan, true)
	elif body.has_method("take_damage"):
		body.take_damage(kerosakan)
	_percik()
	_luntur()
	await get_tree().create_timer(0.12).timeout
	if is_instance_valid(self):
		queue_free()


func _hilang() -> void:
	if sudah_kena:
		return
	sudah_kena = true
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	queue_free()


# Percikan kecil pada titik kena supaya sengat nampak padu.
func _percik() -> void:
	var ibu := get_parent()
	if not (ibu is Node2D):
		return
	var percikan := CPUParticles2D.new()
	percikan.position = (ibu as Node2D).to_local(global_position)
	percikan.amount = 10
	percikan.lifetime = 0.3
	percikan.one_shot = true
	percikan.explosiveness = 1.0
	percikan.direction = -arah
	percikan.spread = 55.0
	percikan.gravity = Vector2.ZERO
	percikan.initial_velocity_min = 40.0
	percikan.initial_velocity_max = 110.0
	percikan.scale_amount_min = 0.4
	percikan.scale_amount_max = 0.9
	percikan.color = Color(1.0, 0.86, 0.4, 0.95)
	ibu.add_child(percikan)
	percikan.emitting = true
	percikan.finished.connect(percikan.queue_free)


# Kilau sengat yang pudar sebaik kena.
func _luntur() -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.1)


# Bentuk sengat dilukis dalam kod supaya tiada aset baharu diperlukan:
# jarum tirus kuning-madu dengan ekor nipis.
func _draw() -> void:
	var jarum := PackedVector2Array([
		Vector2(-8.0, -2.2),
		Vector2(3.0, -1.6),
		Vector2(9.5, 0.0),
		Vector2(3.0, 1.6),
		Vector2(-8.0, 2.2),
	])
	draw_colored_polygon(jarum, Color(1.0, 0.86, 0.35, 0.95))
	draw_line(Vector2(-9.0, 0.0), Vector2(-3.0, 0.0), Color(1.0, 1.0, 0.8, 0.75), 1.4)
