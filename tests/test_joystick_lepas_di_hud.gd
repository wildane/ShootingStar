extends Node2D

## Ujian regresi: lepas jari joystick di atas butang HUD.
## Bila pemain drag joystick dan lepaskan jari di atas butang HUD, butang
## menelan event lepas. Joystick mesti tetap reset ke tengah dan pemain
## berhenti bergerak (State Base dan Angkasa, SP dan MP guna logik sama).
## Jalankan:
##   --mod=sp
##   --mod=mp

const SM_SCRIPT := preload("res://scene/astro/AstroStateMachine.gd")
const BASE_SCRIPT := preload("res://scene/astro/AstroBasteState.gd")
const ANG_SCRIPT := preload("res://scene/astro/AstroAngkasaState.gd")

var lulus: bool = true
var MODE: String = "sp"
var _butang: Button = null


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
	_butang = Button.new()
	_butang.name = "ButangHud"
	_butang.text = "HUD"
	var saiz: Vector2 = get_viewport().get_visible_rect().size
	_butang.position = Vector2(saiz.x - 130.0, 20.0)
	_butang.size = Vector2(110.0, 110.0)
	lapisan.add_child(_butang)


func _uji_state(s: Dictionary, kunci: String, nama: String) -> void:
	var sm = s["sm"]
	var state = s[kunci]
	var pemain: CharacterBody2D = s["pemain"]
	if sm.state_sekarang != state:
		sm.tukar_state(state)
	await _tunggu_proses(2)

	var segi: Rect2 = _butang.get_global_rect()
	var pos_tekan := Vector2(20.0, get_viewport().get_visible_rect().size.y - 40.0)
	var pos_lepas: Vector2 = segi.get_center()
	# Drag terakhir berlaku di luar HUD supaya arah joystick terbentuk; jari
	# kemudian dilepaskan di atas butang HUD.
	var pos_drag := Vector2(segi.position.x - 20.0, segi.position.y + 30.0)
	_semak(not segi.has_point(pos_tekan) and not segi.has_point(pos_drag)
		and segi.has_point(pos_lepas),
		"%s: titik tekan/drag di luar HUD, titik lepas di atas butang HUD" % nama)

	# Tekan joystick di dunia lalu drag.
	_hantar_touch(3, pos_tekan, true)
	await _tunggu_proses(1)
	_semak(bool(state.joystick_active) and int(state.joystick_id) == 3,
		"%s: tekan sentuh index 3 mengaktifkan joystick" % nama)
	_hantar_drag(3, pos_drag, pos_tekan)
	await _tunggu_proses(1)
	_semak((state.joystick_dir as Vector2).length() > 0.1,
		"%s: drag joystick menghasilkan arah gerak" % nama)

	# Lepas jari di atas butang HUD. Event lepas sampai ke peringkat _input
	# (sebelum GUI) tetapi ditelan butang, jadi _unhandled_input tidak nampak.
	var lepas := InputEventScreenTouch.new()
	lepas.index = 3
	lepas.position = pos_lepas
	lepas.pressed = false
	sm._input(lepas)
	await _tunggu_proses(1)
	await _tunggu_fizik(2)
	_semak(not bool(state.joystick_active) and int(state.joystick_id) == -1
		and (state.joystick_dir as Vector2) == Vector2.ZERO
		and (state.touches as Dictionary).is_empty(),
		"%s: joystick kembali netral selepas lepas di atas HUD" % nama)
	_semak((sm.jari_tertekan as Dictionary).is_empty() and int(sm.jari_joystick) == -1,
		"%s: rekod sentuhan StateMachine dibersihkan" % nama)
	if kunci == "base":
		_semak(pemain.velocity == Vector2.ZERO,
			"%s: laju pemain sifar selepas lepas di atas HUD" % nama)
	else:
		await _tunggu_fizik(60)
		_semak(pemain.velocity.length() < 0.05,
			"%s: laju pemain hampir sifar selepas lepas di atas HUD (%.4f)" % [nama, pemain.velocity.length()])

	# Sentuhan dibatalkan sistem (touchcancel) juga mesti reset joystick.
	_hantar_touch(4, pos_tekan, true)
	await _tunggu_proses(1)
	_hantar_drag(4, pos_drag, pos_tekan)
	await _tunggu_proses(1)
	_semak(int(state.joystick_id) == 4 and (state.joystick_dir as Vector2).length() > 0.1,
		"%s: joystick index 4 aktif sebelum touchcancel" % nama)
	var batal := InputEventScreenTouch.new()
	batal.index = 4
	batal.position = pos_lepas
	batal.pressed = false
	batal.canceled = true
	sm._input(batal)
	await _tunggu_proses(1)
	await _tunggu_fizik(2)
	_semak(not bool(state.joystick_active) and int(state.joystick_id) == -1
		and (state.joystick_dir as Vector2) == Vector2.ZERO,
		"%s: touchcancel di atas HUD reset joystick ke tengah" % nama)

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
		"%s: lepas biasa di luar HUD masih reset joystick" % nama)


func _jalan() -> void:
	_buat_hud()
	var s: Dictionary = _buat_pemain()
	await _tunggu_proses(3)
	var prefiks := "MP" if MODE == "mp" else "SP"
	await _uji_state(s, "base", prefiks + " Base")
	await _uji_state(s, "ang", prefiks + " Angkasa")
	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
