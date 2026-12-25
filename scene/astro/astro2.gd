extends CharacterBody2D

@onready var camera: Camera2D = $Camera2D
@onready var collision: CollisionShape2D = $CollisionShape2D

var target_pos: Vector2 = Vector2.ZERO

## Pusat kepala cut-out (kepala 87) dalam koordinat tempatan sprite aktif.
## Digunakan sebagai sandaran bila CutoutVisual tidak aktif.
const PUSAT_KEPALA_BASE := Vector2(0.0587188, -3.0620593)
const PUSAT_KEPALA_ANGKASA := Vector2(-0.1179188, 0.3129593)

func _ready() -> void:
	_sediakan_komponen_tenaga()
	_sediakan_komponen_status()
	if bool(get_meta("local", true)):
		_sediakan_pemantau_berat()
		_sediakan_komponen_langkah()
		_sedia_komponen_jetpack()
	await get_tree().process_frame
	target_pos = global_position
	
	# Aktifkan kamera hanya untuk pemain tempatan (bukan pemain jauh).
	if camera and get_meta("local", true):
		camera.make_current()
		camera.enabled = true

## Selaraskan collider dengan siluet kepala cut-out yang sedang dipaparkan.
## Hanya geometri collider yang dikemas kini; gerakan dan kelajuan kekal.
func _physics_process(_delta: float) -> void:
	_kemas_kini_kolider()

func _kemas_kini_kolider() -> void:
	if collision == null:
		return
	var di_angkasa: bool = _di_angkasa()
	var spr := get_node_or_null("SpriteAngkasa" if di_angkasa else "SpriteBase") as Node2D
	var kepala := _kepala_cutout()
	if kepala != null and kepala.visible:
		collision.global_position = kepala.global_position
		if spr != null:
			collision.global_rotation = spr.global_rotation
		return
	if spr == null:
		return
	var pusat: Vector2 = PUSAT_KEPALA_ANGKASA if di_angkasa else PUSAT_KEPALA_BASE
	collision.global_position = spr.to_global(pusat)
	collision.global_rotation = spr.global_rotation

func _di_angkasa() -> bool:
	var sm := get_node_or_null("StateMachine")
	if sm == null:
		return false
	var semasa = sm.get("state_sekarang")
	if semasa == null:
		return false
	return str(semasa.name).to_lower().contains("angkasa")

func _kepala_cutout() -> Sprite2D:
	var vis := get_node_or_null("AuroraVisual")
	if vis == null:
		return null
	var cut := vis.get_node_or_null("CutoutVisual") as Node2D
	if cut == null or not cut.visible:
		return null
	var kepala := cut.get_node_or_null("CutKepala") as Sprite2D
	if kepala == null or not kepala.visible:
		return null
	return kepala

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

## Bunyi langkah pemain tempatan sahaja (SP & MP). Pemain jauh tidak dapat
## komponen ini supaya bunyi tidak diduplikasi atau dihantar ke klien lain.
func _sediakan_komponen_langkah() -> void:
	if get_node_or_null("FootstepComponent") != null:
		return
	var langkah := Node.new()
	langkah.name = "FootstepComponent"
	langkah.set_script(load("res://scene/astro/FootstepComponent.gd"))
	add_child(langkah)

## Bunyi jetpack terbang pemain tempatan sahaja (SP & MP). Pemain jauh tidak
## dapat komponen ini supaya bunyi tidak diduplikasi atau dihantar ke klien lain.
func _sedia_komponen_jetpack() -> void:
	if get_node_or_null("JetpackSoundComponent") != null:
		return
	var jet := Node.new()
	jet.name = "JetpackSoundComponent"
	jet.set_script(load("res://scene/astro/JetpackSoundComponent.gd"))
	add_child(jet)

## Status hunger dan thirsty pemain (sama untuk SP dan cermin pemain jauh MP).
func _sediakan_komponen_status() -> void:
	if get_node_or_null("StatusPemain") != null:
		return
	var status := Node.new()
	status.name = "StatusPemain"
	status.set_script(load("res://scene/astro/StatusPemain.gd"))
	add_child(status)
