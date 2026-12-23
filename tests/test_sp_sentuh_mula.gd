extends Node2D

## Ujian regresi: sentuhan gerakan pertama mesti berfungsi sebaik masuk SP.
## Muat level_3 dalam mod SP (New Game) dan hantar sentuhan selepas fade/tutorial
## muncul. Joystick mesti aktif dan pemain bergerak tanpa perlu zoom/menu.

const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")

var lulus: bool = true


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu(saat: float) -> void:
	await get_tree().create_timer(saat).timeout


func _hantar_touch(index: int, pos: Vector2, tekan: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos
	ev.pressed = tekan
	get_viewport().push_input(ev, true)


func _hantar_drag(index: int, pos: Vector2, dari: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = pos
	ev.relative = pos - dari
	get_viewport().push_input(ev, true)


func _cari_kawalan_stop_aktif() -> Array:
	var hasil: Array = []
	for c in get_tree().root.find_children("*", "Control", true, false):
		var ctrl := c as Control
		if ctrl == null or not ctrl.is_visible_in_tree():
			continue
		if ctrl.mouse_filter != Control.MOUSE_FILTER_STOP:
			continue
		var saiz := get_viewport().get_visible_rect().size
		if ctrl.get_global_rect().size.x >= saiz.x * 0.9 and ctrl.get_global_rect().size.y >= saiz.y * 0.9:
			hasil.append(ctrl)
	return hasil


func _ready() -> void:
	NetworkManager.aktif = false
	SaveManager.mula_permainan_baru()
	var level = LEVEL_SCENE.instantiate()
	add_child(level)
	await _tunggu(3.2)

	var pemain := get_tree().get_first_node_in_group("Player") as CharacterBody2D
	_semak(is_instance_valid(pemain), "pemain wujud selepas masuk SP")
	var sm = pemain.get_node_or_null("StateMachine") if pemain != null else null
	_semak(sm != null, "StateMachine wujud")
	if sm == null:
		print("LULUS=%s" % lulus)
		get_tree().quit(0 if lulus else 1)
		return

	var saiz := get_viewport().get_visible_rect().size
	print("[Uji] Saiz viewport: ", saiz)
	var stop := _cari_kawalan_stop_aktif()
	for c in stop:
		print("[Uji] Control STOP penuh: ", c.get_path(), " rect=", c.get_global_rect())
	_semak(stop.is_empty(), "tiada Control STOP penuh skrin yang menelan sentuhan")

	var tekan := Vector2(saiz.x * 0.25, saiz.y * 0.45)
	var pegang := tekan + Vector2(30.0, 0.0)
	_hantar_touch(1, tekan, true)
	await _tunggu(0.05)
	var state = sm.state_sekarang
	_semak(state != null and int(state.joystick_id) == 1 and bool(state.joystick_active),
		"sentuhan pertama mengaktifkan joystick")
	_hantar_drag(1, pegang, tekan)
	await _tunggu(0.05)
	_semak(state != null and (state.joystick_dir as Vector2).length() > 0.1,
		"drag pertama menghasilkan arah gerak")
	var pos_awal: Vector2 = pemain.global_position
	await _tunggu(0.4)
	var gerak: float = pemain.global_position.distance_to(pos_awal)
	_semak(gerak > 1.0, "pemain bergerak selepas sentuhan pertama (jarak %.2f)" % gerak)
	_hantar_touch(1, pegang, false)
	await _tunggu(0.05)
	_semak(state != null and not bool(state.joystick_active),
		"joystick reset selepas jari dilepas")

	# Jari hantu: tekan indeks 7 tanpa event lepas (Safari hilang lepas jari),
	# kemudian sentuhan baharu indeks 4 mesti ambil alih joystick dan bergerak.
	_hantar_touch(7, tekan, true)
	await _tunggu(0.05)
	_hantar_drag(7, pegang, tekan)
	await _tunggu(0.05)
	_semak(int(state.joystick_id) == 7, "joystick index 7 aktif sebelum lepas hilang")
	_hantar_touch(4, tekan, true)
	await _tunggu(0.05)
	_semak(int(state.joystick_id) == 4 and int(sm.jari_joystick) == 4,
		"jari baharu ambil alih joystick daripada indeks hantu")
	_hantar_drag(4, pegang, tekan)
	await _tunggu(0.05)
	_semak((state.joystick_dir as Vector2).length() > 0.1,
		"drag jari baharu menghasilkan arah selepas indeks hantu")
	var pos_hantu: Vector2 = pemain.global_position
	await _tunggu(0.3)
	_semak(pemain.global_position.distance_to(pos_hantu) > 0.5,
		"pemain bergerak walaupun ada indeks hantu lama")
	_hantar_touch(4, pegang, false)
	await _tunggu(0.05)
	_semak(not bool(state.joystick_active) and (sm.jari_tertekan as Dictionary).is_empty(),
		"lepas jari baharu membersihkan state joystick dan StateMachine")

	# Pinch_mode kamera tersangkut tanpa jari tidak boleh menyekat satu jari.
	var kamera = pemain.get_node_or_null("Camera2D")
	_semak(kamera != null, "kamera pemain wujud")
	if kamera != null:
		kamera.pinch_mode = true
		(kamera.touches as Dictionary).clear()
		_hantar_touch(5, tekan, true)
		await _tunggu(0.05)
		_hantar_drag(5, pegang, tekan)
		await _tunggu(0.05)
		_semak(int(state.joystick_id) == 5 and (state.joystick_dir as Vector2).length() > 0.1,
			"satu jari bergerak walaupun pinch_mode lama tersangkut")
		_hantar_touch(5, pegang, false)
		await _tunggu(0.05)

	# Lepas jari Safari yang sampai sebagai tetikus tiruan sahaja mesti
	# membuang sentuhan hantu kamera (supaya pinch seterusnya tidak rosak).
	_hantar_touch(6, tekan, true)
	await _tunggu(0.05)
	_semak((kamera.touches as Dictionary).size() == 1, "kamera merekod sentuhan jari 6")
	var lepas_tiruan := InputEventMouseButton.new()
	lepas_tiruan.button_index = MOUSE_BUTTON_LEFT
	lepas_tiruan.pressed = false
	lepas_tiruan.position = tekan
	lepas_tiruan.global_position = tekan
	lepas_tiruan.device = InputEvent.DEVICE_ID_EMULATION
	get_viewport().push_input(lepas_tiruan, true)
	await _tunggu(0.05)
	_semak((kamera.touches as Dictionary).is_empty() and not bool(kamera.pinch_mode),
		"tetikus tiruan lepas membersihkan sentuhan hantu kamera")
	_semak(not bool(state.joystick_active) and (sm.jari_tertekan as Dictionary).is_empty(),
		"tetikus tiruan lepas menghentikan joystick")

	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
