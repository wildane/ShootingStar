extends Node2D

## Ujian regresi: lepas jari joystick di atas butang HUD.
## Bila pemain drag joystick dan lepaskan jari di atas butang HUD (Map, menu
## Turret, map kapal), butang/GUI boleh menelan event lepas. Joystick mesti
## tetap reset ke tengah dan pemain berhenti bergerak (State Base dan Angkasa,
## SP dan MP guna logik sama). Butang HUD mesti masih boleh ditekan.
## Jalankan:
##   --mod=sp
##   --mod=mp

const SM_SCRIPT := preload("res://scene/astro/AstroStateMachine.gd")
const BASE_SCRIPT := preload("res://scene/astro/AstroBasteState.gd")
const ANG_SCRIPT := preload("res://scene/astro/AstroAngkasaState.gd")

var lulus: bool = true
var MODE: String = "sp"
var _butang: Button = null
var _butang_list: Array[Button] = []
var _kira_tekan: Dictionary = {}
var _hud_kiri: float = 0.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mod="):
			MODE = arg.trim_prefix("--mod=")
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu_proses(n: int = 2) -> void:
	for _i in n:
		await get_tree().process_frame


func _tunggu_fizik(n: int = 1) -> void:
	for _i in n:
		await get_tree().physics_frame


func _hantar_touch(index: int, pos: Vector2, tekan: bool, batal: bool = false) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos
	ev.pressed = tekan
	ev.canceled = batal
	get_viewport().push_input(ev, true)


func _hantar_drag(index: int, pos: Vector2, dari: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = pos
	ev.relative = pos - dari
	get_viewport().push_input(ev, true)


func _fizik_mouse(pos: Vector2, tekan: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = tekan
	ev.position = pos
	ev.global_position = pos
	if tekan:
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(ev)


func _fizik_motion(pos: Vector2, dari: Vector2, tekan: bool = false) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	ev.relative = pos - dari
	if tekan:
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(ev)


func _buat_pemain() -> Dictionary:
	var pemain := CharacterBody2D.new()
	pemain.name = "PemainUji"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	var sm = SM_SCRIPT.new()
	sm.name = "StateMachine"
	var base = BASE_SCRIPT.new()
	base.name = "BaseState"
	var ang = ANG_SCRIPT.new()
	ang.name = "AngkasaState"
	base.astro = pemain
	ang.astro = pemain
	pemain.add_child(sm)
	pemain.add_child(base)
	pemain.add_child(ang)
	sm.state_awal = base
	add_child(pemain)
	return {"pemain": pemain, "sm": sm, "base": base, "ang": ang}


func _buat_hud() -> void:
	var lapisan := CanvasLayer.new()
	lapisan.name = "HudUji"
	add_child(lapisan)
	var saiz: Vector2 = get_viewport().get_visible_rect().size
	var nama_butang := ["ButangPeta", "TurretButton", "ButangPetaKapal"]
	var x := saiz.x - 280.0
	_hud_kiri = x
	for nama in nama_butang:
		var b := Button.new()
		b.name = nama
		b.text = nama
		b.position = Vector2(x, 20.0)
		b.size = Vector2(88.0, 80.0)
		lapisan.add_child(b)
		_butang_list.append(b)
		_kira_tekan[b] = 0
		b.pressed.connect(_on_butang_tekan.bind(b))
		x += 92.0
	_butang = _butang_list[0]


func _on_butang_tekan(b: Button) -> void:
	_kira_tekan[b] = int(_kira_tekan.get(b, 0)) + 1


func _klik_fizikal(butang: Button) -> void:
	var pos: Vector2 = butang.get_global_rect().get_center()
	var gerak := InputEventMouseMotion.new()
	gerak.position = pos
	gerak.global_position = pos
	get_viewport().push_input(gerak, true)
	await _tunggu_proses(1)
	var tekan := InputEventMouseButton.new()
	tekan.button_index = MOUSE_BUTTON_LEFT
	tekan.pressed = true
	tekan.position = pos
	tekan.global_position = pos
	tekan.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(tekan, true)
	await _tunggu_proses(1)
	var lepas := InputEventMouseButton.new()
	lepas.button_index = MOUSE_BUTTON_LEFT
	lepas.pressed = false
	lepas.position = pos
	lepas.global_position = pos
	get_viewport().push_input(lepas, true)
	await _tunggu_proses(2)
	await _tunggu_fizik(1)


func _uji_state(s: Dictionary, kunci: String, nama: String) -> void:
	var sm = s["sm"]
	var state = s[kunci]
	var pemain: CharacterBody2D = s["pemain"]
	if sm.state_sekarang != state:
		sm.tukar_state(state)
	await _tunggu_proses(2)

	for butang in _butang_list:
		var nama_b: String = "%s %s" % [nama, butang.name]
		var segi: Rect2 = butang.get_global_rect()
		var pos_tekan := Vector2(20.0, get_viewport().get_visible_rect().size.y - 40.0)
		var pos_lepas: Vector2 = segi.get_center()
		# Drag terakhir berlaku di luar HUD supaya arah joystick terbentuk; jari
		# kemudian dilepaskan di atas butang HUD.
		var pos_drag := Vector2(_hud_kiri - 20.0, segi.position.y + 30.0)
		_semak(not segi.has_point(pos_tekan) and not segi.has_point(pos_drag)
			and segi.has_point(pos_lepas),
			"%s: titik tekan/drag di luar HUD, titik lepas di atas butang" % nama_b)

		# Tekan joystick di dunia lalu drag (sentuhan sebenar).
		_hantar_touch(3, pos_tekan, true)
		await _tunggu_proses(1)
		_semak(bool(state.joystick_active) and int(state.joystick_id) == 3,
			"%s: tekan sentuh index 3 mengaktifkan joystick" % nama_b)
		_hantar_drag(3, pos_drag, pos_tekan)
		await _tunggu_proses(1)
		_semak((state.joystick_dir as Vector2).length() > 0.1,
			"%s: drag joystick menghasilkan arah gerak" % nama_b)

		# Lepas jari di atas butang HUD melalui dispatch penuh.
		_hantar_touch(3, pos_lepas, false)
		await _tunggu_proses(1)
		await _tunggu_fizik(2)
		_semak(not bool(state.joystick_active) and int(state.joystick_id) == -1
			and (state.joystick_dir as Vector2) == Vector2.ZERO
			and (state.touches as Dictionary).is_empty(),
			"%s: joystick kembali netral selepas lepas di atas butang" % nama_b)
		_semak((sm.jari_tertekan as Dictionary).is_empty() and int(sm.jari_joystick) == -1,
			"%s: rekod sentuhan StateMachine dibersihkan" % nama_b)
		if kunci == "base":
			_semak(pemain.velocity == Vector2.ZERO,
				"%s: laju pemain sifar selepas lepas di atas butang" % nama_b)
		else:
			await _tunggu_fizik(60)
			_semak(pemain.velocity.length() < 0.05,
				"%s: laju pemain hampir sifar selepas lepas di atas butang (%.4f)" % [nama_b, pemain.velocity.length()])

		# Kes event lepas ditelan GUI/Button: _input/_unhandled_input StateMachine
		# tidak nampak release. Input fizikal digunakan sebagai sandaran.
		sm.set("_touch_device", false)
		sm.set_process_unhandled_input(true)
		sm.set_process_input(true)
		_fizik_mouse(pos_tekan, true)
		await _tunggu_proses(1)
		_fizik_motion(pos_drag, pos_tekan, true)
		await _tunggu_proses(1)
		_semak(bool(state.joystick_active) and (state.joystick_dir as Vector2).length() > 0.1,
			"%s: joystick aktif sebelum lepas ditelan GUI" % nama_b)
		# Simulasi release ditelan Control/Button: StateMachine tidak menerima
		# event, tetapi status fizikal Input sudah dilepas.
		sm.set_process_unhandled_input(false)
		sm.set_process_input(false)
		_fizik_mouse(pos_lepas, false)
		await _tunggu_proses(1)
		await _tunggu_fizik(2)
		sm.set_process_unhandled_input(true)
		sm.set_process_input(true)
		_semak(not bool(state.joystick_active) and int(state.joystick_id) == -1
			and (state.joystick_dir as Vector2) == Vector2.ZERO
			and (state.touches as Dictionary).is_empty(),
			"%s: joystick reset walau release ditelan GUI" % nama_b)
		_semak((sm.jari_tertekan as Dictionary).is_empty() and int(sm.jari_joystick) == -1,
			"%s: rekod sentuhan dibersihkan oleh sandaran fizikal" % nama_b)
		if kunci == "base":
			_semak(pemain.velocity == Vector2.ZERO,
				"%s: pemain berhenti walau release ditelan GUI" % nama_b)
		else:
			await _tunggu_fizik(60)
			_semak(pemain.velocity.length() < 0.05,
				"%s: laju pemain hampir sifar walau release ditelan GUI (%.4f)" % [nama_b, pemain.velocity.length()])

		# Web/Safari: hanya tetikus tiruan (device -1) sampai bila lepas di atas
		# butang; joystick tetap mesti reset walaupun index sentuhan 0.
		_hantar_touch(0, pos_tekan, true)
		await _tunggu_proses(1)
		_hantar_drag(0, pos_drag, pos_tekan)
		await _tunggu_proses(1)
		_semak(int(state.joystick_id) == 0 and (state.joystick_dir as Vector2).length() > 0.1,
			"%s: joystick index 0 aktif sebelum lepas tetikus tiruan" % nama_b)
		var lepas_tiruan := InputEventMouseButton.new()
		lepas_tiruan.button_index = MOUSE_BUTTON_LEFT
		lepas_tiruan.pressed = false
		lepas_tiruan.position = pos_lepas
		lepas_tiruan.global_position = pos_lepas
		lepas_tiruan.device = InputEvent.DEVICE_ID_EMULATION
		get_viewport().push_input(lepas_tiruan, true)
		await _tunggu_proses(1)
		await _tunggu_fizik(2)
		_semak(not bool(state.joystick_active) and int(state.joystick_id) == -1
			and (state.joystick_dir as Vector2) == Vector2.ZERO
			and (state.touches as Dictionary).is_empty(),
			"%s: lepas tetikus tiruan reset joystick di atas butang" % nama_b)

		# Sentuhan dibatalkan sistem (touchcancel) juga mesti reset joystick.
		_hantar_touch(4, pos_tekan, true)
		await _tunggu_proses(1)
		_hantar_drag(4, pos_drag, pos_tekan)
		await _tunggu_proses(1)
		_semak(int(state.joystick_id) == 4 and (state.joystick_dir as Vector2).length() > 0.1,
			"%s: joystick index 4 aktif sebelum touchcancel" % nama_b)
		var batal := InputEventScreenTouch.new()
		batal.index = 4
		batal.position = pos_lepas
		batal.pressed = false
		batal.canceled = true
		get_viewport().push_input(batal, true)
		await _tunggu_proses(1)
		await _tunggu_fizik(2)
		_semak(not bool(state.joystick_active) and int(state.joystick_id) == -1
			and (state.joystick_dir as Vector2) == Vector2.ZERO,
			"%s: touchcancel di atas HUD reset joystick ke tengah" % nama_b)

		# Lepas biasa di luar HUD masih berfungsi melalui _unhandled_input asal.
		_hantar_touch(5, pos_tekan, true)
		await _tunggu_proses(1)
		_hantar_drag(5, pos_drag, pos_tekan)
		await _tunggu_proses(1)
		_hantar_touch(5, pos_drag, false)
		await _tunggu_proses(1)
		await _tunggu_fizik(2)
		_semak(not bool(state.joystick_active) and int(state.joystick_id) == -1
			and (state.joystick_dir as Vector2) == Vector2.ZERO,
			"%s: lepas biasa di luar HUD masih reset joystick" % nama_b)

		# Butang HUD itu sendiri mesti masih boleh ditekan.
		var awal := int(_kira_tekan.get(butang, 0))
		await _klik_fizikal(butang)
		_semak(int(_kira_tekan.get(butang, 0)) == awal + 1,
			"%s: butang HUD masih boleh ditekan" % nama_b)
		_semak(not bool(state.joystick_active),
			"%s: klik butang HUD tidak mengaktifkan joystick" % nama_b)


func _jalan() -> void:
	_buat_hud()
	var s: Dictionary = _buat_pemain()
	await _tunggu_proses(3)
	var prefiks := "MP" if MODE == "mp" else "SP"
	await _uji_state(s, "base", prefiks + " Base")
	await _uji_state(s, "ang", prefiks + " Angkasa")
	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
