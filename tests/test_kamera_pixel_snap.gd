extends Node2D

## Ujian headless BUG 29: kamera snap ke grid piksel untuk beberapa saiz
## viewport, gerakan mendatar dan menyerong, dan singleplayer tidak berubah.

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


func _bentuk_piksel(nilai: float) -> float:
	# Bahagian pecahan relatif kepada piksel; -0.0 dibuang.
	var f: float = nilai - floorf(nilai)
	return 0.0 if _hampir_sama(f, 1.0) or _hampir_sama(f, 0.0) else f


func _semak_kamera_snap(kamera: Camera2D, pemain: Node2D, label: String, jangka_asal: Vector2) -> void:
	var pos: Vector2 = kamera.global_position
	var snap: Vector2 = kamera.call("posisi_snap", pemain.global_position)
	_semak(_hampir_sama(pos.x, snap.x) and _hampir_sama(pos.y, snap.y),
		"%s: kamera (%s) sama dengan posisi snap pemain (%s)" % [label, pos, snap])
	_semak(_hampir_sama(pos.x, snappedf(pos.x, 1.0)) and _hampir_sama(pos.y, snappedf(pos.y, 1.0))
		or not _hampir_sama(kamera.zoom.x, 1.0),
		"%s: kamera integer pada zoom 1 (%s)" % [label, pos])
	# Sprite pemain di-snap ke grid kamera yang sama: tiada getar ±0.5 px
	# berbanding kamera walaupun posisi fizik pemain pecahan.
	for nama in ["SpriteBase", "SpriteAngkasa"]:
		var sprite := pemain.get_node_or_null(nama) as Node2D
		if sprite != null:
			_semak(sprite.global_position.distance_to(pos) < 0.0005,
				"%s: sprite %s sejajar grid kamera (%s vs %s)" % [label, nama, sprite.global_position, pos])
	# Transform kanvas: bahagian pecahan origin mesti kekal sama setiap bingkai
	# (objek dunia statik tidak berubah subpixel).
	var asal: Vector2 = get_viewport().get_canvas_transform().origin
	_semak(_hampir_sama(_bentuk_piksel(asal.x), _bentuk_piksel(jangka_asal.x), 0.001)
		and _hampir_sama(_bentuk_piksel(asal.y), _bentuk_piksel(jangka_asal.y), 0.001),
		"%s: pecahan origin kanvas kekal (%s vs %s)" % [label, asal, jangka_asal])


func _gerak_pemain(pemain: Node2D, kamera: Camera2D, langkah: Vector2, bilangan: int, label: String) -> void:
	var jangka_asal: Vector2 = get_viewport().get_canvas_transform().origin
	var pos_awal: Vector2 = kamera.global_position
	for i in bilangan:
		pemain.global_position += langkah
		await _tunggu_bingkai(1)
		_semak_kamera_snap(kamera, pemain, "%s[%d]" % [label, i], jangka_asal)
	var pos_akhir: Vector2 = kamera.global_position
	_semak(pos_akhir != pos_awal, "%s: kamera bergerak ikut pemain" % label)


func _jalan() -> void:
	var menu_asal: Vector2i = get_window().size
	get_window().size = Vector2i(280, 480)
	await _tunggu_bingkai(2)
	var vp_280: Vector2 = get_viewport().get_visible_rect().size
	_semak(vp_280 == Vector2(280, 480), "viewport 280x480 boleh ditetapkan (didapati %s)" % vp_280)

	# 1) Kamera snap untuk beberapa saiz viewport, pemain gerak mendatar dan menyerong.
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
		var asal0: Vector2 = get_viewport().get_canvas_transform().origin
		_semak(_hampir_sama(_bentuk_piksel(asal0.x), 0.0, 0.001)
			or bool(saiz.x % 2 == 1),
			"%s: origin kanvas sejajar piksel pada saiz genap" % saiz)

		await _gerak_pemain(pemain, kamera, Vector2(2.37, 0.0), 10, "mendatar %s" % saiz)
		await _gerak_pemain(pemain, kamera, Vector2(1.73, -2.11), 10, "menyerong %s" % saiz)

		# Kamera tidak tersentak lebih 1 piksel skrin berbanding sasaran tepat.
		_semak(kamera.global_position.distance_to(pemain.global_position) <= 0.75,
			"%s: beza kamera-pemain dalam 1 piksel" % saiz)

		# Zoom pecahan: langkah snap ikut piksel skrin (1/zoom).
		kamera.zoom = Vector2(0.8, 0.8)
		pemain.global_position += Vector2(0.31, 0.44)
		await _tunggu_bingkai(2)
		var snap_zoom: Vector2 = kamera.call("posisi_snap", pemain.global_position)
		_semak(kamera.global_position.distance_to(snap_zoom) < 0.001,
			"%s: kamera snap ikut skrin pada zoom 0.8" % saiz)
		var asal_zoom: Vector2 = get_viewport().get_canvas_transform().origin
		_semak(absf(asal_zoom.x - roundf(asal_zoom.x)) <= 0.01
			and absf(asal_zoom.y - roundf(asal_zoom.y)) <= 0.01,
			"%s: origin kanvas integer pada zoom 0.8 (%s)" % [saiz, asal_zoom])
		kamera.zoom = Vector2.ONE

		pemain.queue_free()
		await _tunggu_bingkai(2)

	# 2) Singleplayer tidak terjejas: kamera pemain lokal kekal aktif, zoom dan
	# shake asal masih berfungsi, dan pemain bergerak berterusan.
	get_window().size = Vector2i(280, 480)
	await _tunggu_bingkai(2)
	var sp := PLAYER.instantiate() as CharacterBody2D
	sp.set_meta("local", true)
	add_child(sp)
	await _tunggu_bingkai(3)
	var cam_sp := sp.get_node("Camera2D") as Camera2D
	sp.global_position = Vector2(141.25, 250.75)
	await _tunggu_bingkai(1)
	var asal_sp: Vector2 = get_viewport().get_canvas_transform().origin
	_semak(cam_sp.global_position == Vector2(141.0, 251.0),
		"SP: kamera dibundarkan ke piksel terdekat (%s)" % cam_sp.global_position)
	_semak(cam_sp.is_current(), "SP: kamera aktif")
	cam_sp.call("_handle_scroll_zoom", 1.0)
	_semak(cam_sp.zoom.x > 1.0 and cam_sp.zoom.x <= cam_sp.max_zoom,
		"SP: zoom tatal masih berfungsi (%.3f)" % cam_sp.zoom.x)
	cam_sp.zoom = Vector2.ONE
	await _tunggu_bingkai(1)
	cam_sp.call("goncang", 2.0, 0.15)
	await _tunggu_bingkai(2)
	_semak(cam_sp.offset != Vector2.ZERO, "SP: kesan goncang kamera kekal")
	await get_tree().create_timer(0.4).timeout
	_semak(cam_sp.offset == Vector2.ZERO, "SP: goncang kembali sifar")
	# Timer timeout berlaku selepas proses kamera dalam bingkai yang sama;
	# tunggu satu bingkai penuh sebelum mula menggerakkan pemain SP.
	await _tunggu_bingkai(1)
	await _gerak_pemain(sp, cam_sp, Vector2(1.37, 1.37), 8, "SP menyerong")
	_semak(cam_sp.is_current(), "SP: kamera masih aktif selepas gerakan")
	_semak(_bentuk_piksel(get_viewport().get_canvas_transform().origin.x) == _bentuk_piksel(asal_sp.x),
		"SP: dunia stabil selepas gerakan")
	sp.queue_free()
	await _tunggu_bingkai(2)

	# 3) Simulasi multiplayer: hanya kamera pemain tempatan yang mengikut dan
	# di-snap; kamera pemain jauh tidak mengambil alih kamera global.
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
	_semak(cam_mp.global_position == Vector2(180.0, 221.0),
		"MP: kamera pemain tempatan di-snap (%s)" % cam_mp.global_position)
	if cam_jauh != null:
		_semak(cam_jauh.global_position != mp_tempatan.global_position.round(),
			"MP: kamera pemain jauh tidak ikut posisi pemain tempatan")
	await _gerak_pemain(mp_tempatan, cam_mp, Vector2(2.2, -1.7), 8, "MP menyerong")
	_semak(cam_mp.is_current(), "MP: kamera tempatan kekal aktif")
	mp_tempatan.queue_free()
	mp_jauh.queue_free()
	await _tunggu_bingkai(2)
	get_window().size = menu_asal
	await _tunggu_bingkai(1)

	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
