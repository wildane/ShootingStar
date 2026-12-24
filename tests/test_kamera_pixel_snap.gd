extends Node2D

## Ujian headless: kamera ikut pemain secara smooth tanpa snap ke grid piksel.
## (tingkah baharu selepas revert Bug 29 / Bug 002-9)

const PLAYER := preload("res://scene/astro/astro2.tscn")
const SAIZ_UJIAN: Array[Vector2i] = [
	Vector2i(280, 480),
	Vector2i(320, 240),
	Vector2i(375, 667),
	Vector2i(480, 280),
]

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu_bingkai(bilangan: int = 1) -> void:
	for i in bilangan:
		await get_tree().process_frame


func _hampir_sama(a: float, b: float, toleransi: float = 0.0005) -> bool:
	return absf(a - b) <= toleransi


func _jalan() -> void:
	var menu_asal: Vector2i = get_window().size
	get_window().size = Vector2i(280, 480)
	await _tunggu_bingkai(2)

	for saiz in SAIZ_UJIAN:
		get_window().size = saiz
		await _tunggu_bingkai(2)
		var vp: Vector2 = get_viewport().get_visible_rect().size
		_semak(vp.x > 0.0 and vp.y > 0.0, "viewport %s sah (visible %.0fx%.0f)" % [saiz, vp.x, vp.y])

		var pemain := PLAYER.instantiate() as CharacterBody2D
		pemain.set_meta("local", true)
		add_child(pemain)
		await _tunggu_bingkai(3)
		pemain.global_position = Vector2(141.37, 250.62)
		await _tunggu_bingkai(1)
		var kamera := pemain.get_node("Camera2D") as Camera2D
		_semak(kamera != null, "%s: kamera wujud" % saiz)
		if kamera == null:
			pemain.queue_free()
			continue
		_semak(kamera.is_current(), "%s: kamera pemain tempatan aktif" % saiz)
		_semak(_hampir_sama(kamera.zoom.x, 1.0), "%s: zoom awal kekal 1.0" % saiz)

		# Kamera ikut pemain secara smooth (tanpa snap ke grid piksel).
		for i in 10:
			pemain.global_position += Vector2(2.37, 0.0)
			await _tunggu_bingkai(1)
			_semak(kamera.global_position.distance_to(pemain.global_position) < 0.001,
				"%s: kamera ikut pemain mendatar [%d]" % [saiz, i])

		for i in 10:
			pemain.global_position += Vector2(1.73, -2.11)
			await _tunggu_bingkai(1)
			_semak(kamera.global_position.distance_to(pemain.global_position) < 0.001,
				"%s: kamera ikut pemain menyerong [%d]" % [saiz, i])

		# Sprite pemain tidak dialihkan ke grid (position kekal asal).
		for nama in ["SpriteBase", "SpriteAngkasa"]:
			var sprite := pemain.get_node_or_null(nama) as Node2D
			if sprite != null:
				_semak(sprite.position.distance_to(Vector2.ZERO) < 0.001,
					"%s: sprite %s tidak di-offset (%s)" % [saiz, nama, sprite.position])

		# Zoom tatal masih berfungsi dan boleh zoom in lebih dekat daripada
		# had lama 1.5x, kemudian zoom out balik ke normal.
		kamera.call("_handle_scroll_zoom", 1.0)
		_semak(kamera.zoom.x > 1.0 and kamera.zoom.x <= kamera.max_zoom,
			"%s: zoom tatal masih berfungsi (%.3f)" % [saiz, kamera.zoom.x])
		for i in 40:
			kamera.call("_handle_scroll_zoom", 1.0)
		_semak(kamera.zoom.x > 1.5 and absf(kamera.zoom.x - kamera.max_zoom) < 0.001,
			"%s: zoom in player lebih dekat (%.2fx)" % [saiz, kamera.zoom.x])
		for i in 60:
			kamera.call("_handle_scroll_zoom", -1.0)
		_semak(absf(kamera.zoom.x - kamera.min_zoom) < 0.001,
			"%s: zoom out balik ke had asal (%.2fx)" % [saiz, kamera.zoom.x])
		kamera.zoom = Vector2.ONE
		await _tunggu_bingkai(1)

		pemain.queue_free()
		await _tunggu_bingkai(2)

	# SP: kamera aktif, zoom dan shake asal masih berfungsi, pemain bergerak berterusan.
	get_window().size = Vector2i(280, 480)
	await _tunggu_bingkai(2)
	var sp := PLAYER.instantiate() as CharacterBody2D
	sp.set_meta("local", true)
	add_child(sp)
	await _tunggu_bingkai(3)
	var cam_sp := sp.get_node("Camera2D") as Camera2D
	sp.global_position = Vector2(141.25, 250.75)
	await _tunggu_bingkai(1)
	_semak(cam_sp.is_current(), "SP: kamera aktif")
	_semak(cam_sp.global_position.distance_to(sp.global_position) < 0.001, "SP: kamera ikut pemain")
	cam_sp.call("_handle_scroll_zoom", 1.0)
	_semak(cam_sp.zoom.x > 1.0 and cam_sp.zoom.x <= cam_sp.max_zoom,
		"SP: zoom tatal masih berfungsi (%.3f)" % cam_sp.zoom.x)
	for i in 40:
		cam_sp.call("_handle_scroll_zoom", 1.0)
	_semak(cam_sp.zoom.x > 1.5 and absf(cam_sp.zoom.x - cam_sp.max_zoom) < 0.001,
		"SP: zoom in player lebih dekat (%.2fx)" % cam_sp.zoom.x)
	cam_sp.zoom = Vector2.ONE
	await _tunggu_bingkai(1)
	cam_sp.call("goncang", 2.0, 0.15)
	await _tunggu_bingkai(2)
	_semak(cam_sp.offset != Vector2.ZERO, "SP: kesan goncang kamera kekal")
	await get_tree().create_timer(0.4).timeout
	_semak(cam_sp.offset == Vector2.ZERO, "SP: goncang kembali sifar")
	await _tunggu_bingkai(1)
	sp.queue_free()
	await _tunggu_bingkai(2)

	# MP: hanya kamera pemain tempatan mengikut; kamera pemain jauh tidak mengambil alih.
	var mp_tempatan := PLAYER.instantiate() as CharacterBody2D
	mp_tempatan.set_meta("local", true)
	add_child(mp_tempatan)
	var mp_jauh := PLAYER.instantiate() as CharacterBody2D
	mp_jauh.set_meta("local", false)
	add_child(mp_jauh)
	await _tunggu_bingkai(3)
	var cam_mp := mp_tempatan.get_node("Camera2D") as Camera2D
	var cam_jauh := mp_jauh.get_node_or_null("Camera2D") as Camera2D
	mp_tempatan.global_position = Vector2(180.4, 220.6)
	mp_jauh.global_position = Vector2(300.0, 320.0)
	await _tunggu_bingkai(2)
	_semak(cam_mp != null and cam_mp.is_current(), "MP: kamera pemain tempatan aktif")
	_semak(cam_jauh == null or not cam_jauh.is_current(), "MP: kamera pemain jauh tidak mengambil alih")
	_semak(cam_mp.global_position.distance_to(mp_tempatan.global_position) < 0.001,
		"MP: kamera pemain tempatan ikut pemain")
	if cam_jauh != null:
		_semak(cam_jauh.global_position.distance_to(mp_jauh.global_position) < 0.001 or not cam_jauh.is_current(),
			"MP: kamera pemain jauh ikut pemainnya sendiri")
	mp_tempatan.queue_free()
	mp_jauh.queue_free()
	await _tunggu_bingkai(2)

	get_window().size = menu_asal
	await _tunggu_bingkai(1)

	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
