extends Node2D

const PLAYER := preload("res://scene/astro/astro2.tscn")

var lulus: bool = true

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu_bingkai(n: int = 1) -> void:
	for i in n:
		await get_tree().process_frame

func _jalan() -> void:
	await _tunggu_bingkai(2)
	var pemain := PLAYER.instantiate() as CharacterBody2D
	pemain.set_meta("local", true)
	add_child(pemain)
	await _tunggu_bingkai(3)
	var kamera := pemain.get_node("Camera2D") as Camera2D

	# Mod bukan web PC: kunci tidak aktif secara lalai.
	_semak(kamera != null, "kamera wujud")
	_semak(not bool(kamera.get("_web_pc_kunci_zoom")), "web PC tidak aktif di bukan-web")

	# Simulasi web PC: kunci zoom max.
	kamera.set("_web_pc_kunci_zoom", true)
	kamera.zoom = Vector2(kamera.max_zoom, kamera.max_zoom)
	_semak(kamera.zoom.x == kamera.max_zoom, "zoom terus max (%.3f)" % kamera.zoom.x)

	# Wheel up/down diabaikan.
	kamera.call("_handle_scroll_zoom", 1.0)
	_semak(kamera.zoom.x == kamera.max_zoom, "wheel up diabaikan")
	kamera.call("_handle_scroll_zoom", -1.0)
	_semak(kamera.zoom.x == kamera.max_zoom, "wheel down diabaikan")

	# Pinch diabaikan.
	kamera.touches = {0: Vector2(10, 10), 1: Vector2(50, 50)}
	kamera.call("_mula_cubit")
	kamera.call("_handle_pinch")
	_semak(kamera.zoom.x == kamera.max_zoom, "pinch diabaikan")

	pemain.queue_free()
	await _tunggu_bingkai(2)
	print("LULUS=" + str(lulus))
	get_tree().quit()