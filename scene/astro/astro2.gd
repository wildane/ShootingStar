extends CharacterBody2D

@onready var camera: Camera2D = $Camera2D
@onready var collision: CollisionShape2D = $CollisionShape2D

var target_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	_sediakan_komponen_tenaga()
	_sediakan_komponen_status()
	if bool(get_meta("local", true)):
		_sediakan_pemantau_berat()
	await get_tree().process_frame
	target_pos = global_position
	
	# Aktifkan kamera hanya untuk pemain tempatan (bukan pemain jauh).
	if camera and get_meta("local", true):
		camera.make_current()
		camera.enabled = true

## Tenaga pemain: dipakai untuk bergerak di angkasa dan untuk tembakan drone.
func _sediakan_komponen_tenaga() -> void:
	if get_node_or_null("EnergyComponent") != null:
		return
	var tenaga := Node.new()
	tenaga.name = "EnergyComponent"
	tenaga.set_script(load("res://scene/astro/EnergyComponent.gd"))
	add_child(tenaga)

## Pemantau popup amaran berat (90% / >100%) untuk pemain tempatan sahaja.
func _sediakan_pemantau_berat() -> void:
	if get_node_or_null("PemantauBerat") != null:
		return
	var pemantau := Node.new()
	pemantau.name = "PemantauBerat"
	pemantau.set_script(load("res://scene/ui/PemantauBerat.gd"))
	add_child(pemantau)

## Status hunger dan thirsty pemain (sama untuk SP dan cermin pemain jauh MP).
func _sediakan_komponen_status() -> void:
	if get_node_or_null("StatusPemain") != null:
		return
	var status := Node.new()
	status.name = "StatusPemain"
	status.set_script(load("res://scene/astro/StatusPemain.gd"))
	add_child(status)
