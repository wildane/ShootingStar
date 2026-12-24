extends RefCounted

var bot: Node

var _kunci_ditekan: Dictionary = {}
var _kunci_terakhir: Array = []

func _init(b: Node) -> void:
	bot = b

func tekan_wasd(kunci: Array) -> void:
	if bool(bot.get("mod_npc")) and bot.get("npc_host") != null:
		bot.npc_host.npc_tekan_wasd(kunci)
		_kunci_terakhir = kunci.duplicate()
		return
	for k in bot.KUNCI_WASD:
		var mahu: bool = kunci.has(k)
		if mahu == bool(_kunci_ditekan.get(k, false)):
			continue
		_kunci_ditekan[k] = mahu
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		ev.keycode = k
		ev.pressed = mahu
		Input.parse_input_event(ev)
	_kunci_terakhir = kunci.duplicate()

func lepas_semua_wasd() -> void:
	tekan_wasd([])

func kunci_untuk_arah(arah: Vector2) -> Array:
	var kunci: Array = []
	if arah.length() < 0.01:
		return kunci
	var n := arah.normalized()
	if n.x > 0.35:
		kunci.append(KEY_D)
	elif n.x < -0.35:
		kunci.append(KEY_A)
	if n.y > 0.35:
		kunci.append(KEY_S)
	elif n.y < -0.35:
		kunci.append(KEY_W)
	return kunci

func arah_kunci(kunci: Array) -> Vector2:
	var arah := Vector2.ZERO
	if kunci.has(KEY_D):
		arah.x += 1.0
	if kunci.has(KEY_A):
		arah.x -= 1.0
	if kunci.has(KEY_S):
		arah.y += 1.0
	if kunci.has(KEY_W):
		arah.y -= 1.0
	if arah == Vector2.ZERO:
		return Vector2.ZERO
	return arah.normalized()

func kunci_arah_lapan(arah: Vector2) -> Array:
	if arah.length() < 0.01:
		return []
	var terbaik: Array = []
	var dot_terbaik := -2.0
	for i in 8:
		var sudut := float(i) * PI / 4.0
		var calon := Vector2.RIGHT.rotated(sudut)
		var d := arah.normalized().dot(calon)
		if d > dot_terbaik + 0.0001:
			dot_terbaik = d
			terbaik = kunci_lapan(sudut)
	return terbaik

func kunci_lapan(sudut: float) -> Array:
	var i := int(round(fposmod(sudut, TAU) / (PI / 4.0))) % 8
	match i:
		0:
			return [KEY_D]
		1:
			return [KEY_D, KEY_S]
		2:
			return [KEY_S]
		3:
			return [KEY_A, KEY_S]
		4:
			return [KEY_A]
		5:
			return [KEY_A, KEY_W]
		6:
			return [KEY_W]
		_:
			return [KEY_D, KEY_W]

func klik_skrin(pos_skrin: Vector2) -> void:
	if bool(bot.get("mod_npc")):
		if bot.get("npc_host") != null:
			await bot.npc_host.npc_klik_skrin(pos_skrin)
		return
	var tekan := InputEventMouseButton.new()
	tekan.button_index = MOUSE_BUTTON_LEFT
	tekan.pressed = true
	tekan.position = pos_skrin
	tekan.global_position = pos_skrin
	bot.get_viewport().push_input(tekan, true)
	await bot.get_tree().process_frame
	var lepas := InputEventMouseButton.new()
	lepas.button_index = MOUSE_BUTTON_LEFT
	lepas.pressed = false
	lepas.position = pos_skrin
	lepas.global_position = pos_skrin
	bot.get_viewport().push_input(lepas, true)
	await bot.get_tree().process_frame

func klik_dunia(pos_dunia: Vector2) -> void:
	if bool(bot.get("mod_npc")):
		if bot.get("npc_host") != null:
			await bot.npc_host.npc_klik_dunia(pos_dunia)
		return
	await klik_skrin(bot.get_viewport().get_canvas_transform() * pos_dunia)