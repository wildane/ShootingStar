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

	# Simulasi web PC: kunci zoom pada had web PC asal (1.5x),
	# walaupun kamera desktop/mobile kini boleh zoom in sampai max_zoom.
	kamera.set("_web_pc_kunci_zoom", true)
	kamera.call("_handle_scroll_zoom", 1.0)
	_semak(kamera.zoom.x == kamera.zoom_web_pc_maks and kamera.zoom.x == 1.5,
		"zoom web PC kekal 1.5x (%.3f)" % kamera.zoom.x)
	_semak(kamera.max_zoom > kamera.zoom_web_pc_maks,
		"had zoom in player dinaikkan melebihi had web PC (%.1fx)" % kamera.max_zoom)

	# Wheel up/down diabaikan.
	kamera.call("_handle_scroll_zoom", 1.0)
	_semak(kamera.zoom.x == kamera.zoom_web_pc_maks, "wheel up diabaikan")
	kamera.call("_handle_scroll_zoom", -1.0)
	_semak(kamera.zoom.x == kamera.zoom_web_pc_maks, "wheel down diabaikan")

	# Pinch diabaikan.
	kamera.touches = {0: Vector2(10, 10), 1: Vector2(50, 50)}
	kamera.call("_mula_cubit")
	kamera.call("_handle_pinch")
	_semak(kamera.zoom.x == kamera.zoom_web_pc_maks, "pinch diabaikan")

	pemain.queue_free()
	await _tunggu_bingkai(2)
	print("LULUS=" + str(lulus))
	get_tree().quit()