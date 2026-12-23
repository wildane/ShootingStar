extends Node2D

## Ujian headless animasi astronout BaseState (SpriteBase):
## - Berdiri (idle): helai idle, 4 frame berulang ikut tempo 0.34 s.
## - Bergerak: tukar ke helai jalan, 4 frame ikut tempo 0.14 s.
## - Berhenti semula: kembali ke helai idle, mula di frame 0.
## - AngkasaState: frame 0 helai jalan.
## - Pemain jauh MP: idle dan jalan ikut posisi yang dikemas kini luar.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const SHEET_JALAN := preload("res://assets/astronout/walk/astro_walk_base.png")
const SHEET_IDLE := preload("res://assets/astronout/walk/astro_idle_base.png")

var lulus: bool = true
var _pemain: Node2D = null
var _sm: Node = null
var _sprite: Sprite2D = null

func _ready() -> void:
	get_window().size = Vector2i(280, 480)
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

## Kumpul frame yang dipaparkan selama ms tanpa menggerakkan pemain.
func _perhati_semasa(ms: int) -> Dictionary:
	var nampak := {}
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame
		nampak[_sprite.frame] = true
	return nampak

func _jalan() -> void:
	await _tunggu(60)
	_pemain = ASTRO_SCENE.instantiate()
	_pemain.name = "PemainUjian"
	add_child(_pemain)
	await _tunggu(120)
	_sm = _pemain.get_node("StateMachine")
	_sprite = _pemain.get_node_or_null("SpriteBase") as Sprite2D
	_semak(_sprite != null, "W1: SpriteBase wujud")
	if _sprite == null:
		_selesai()
		return
	_semak(_sprite.hframes == 4 and _sprite.texture == SHEET_IDLE and _sprite.frame == 0,
		"W2: SpriteBase guna helai idle 4 frame dan mula di frame 0")
	_semak(_sprite.visible and _sprite.rotation == 0.0, "W3: kelihatan dalam BaseState")

	# Idle: 4 frame berulang (0.34 s setiap satu = 1.36 s satu kitaran).
	var frame_idle := await _perhati_semasa(1700)
	_semak(frame_idle.has(0) and frame_idle.has(1) and frame_idle.has(2) and frame_idle.has(3),
		"W4: idle beranimasi 4 frame (%s)" % str(frame_idle.keys()))
	_semak(_sprite.texture == SHEET_IDLE, "W5: texture kekal helai idle semasa berdiri")

	# Pemain tempatan bergerak: tukar ke helai jalan.
	_pemain.set_meta("local", true)
	var frame_jalan := {}
	var guna_jalan := false
	var akhir := Time.get_ticks_msec() + 700
	while Time.get_ticks_msec() < akhir:
		_pemain.global_position += Vector2(0.8, 0)
		await get_tree().process_frame
		frame_jalan[_sprite.frame] = true
		if _sprite.texture == SHEET_JALAN:
			guna_jalan = true
	_semak(guna_jalan, "W6: bergerak tukar ke helai jalan")
	_semak(frame_jalan.has(0) and frame_jalan.has(1) and frame_jalan.has(2) and frame_jalan.has(3),
		"W7: frame jalan beranimasi (%s)" % str(frame_jalan.keys()))

	# Berhenti: kembali ke helai idle, mula di frame 0.
	await _tunggu(230)
	_semak(_sprite.texture == SHEET_IDLE and _sprite.frame == 0,
		"W8: berhenti kembali idle frame 0 (texture=%s, frame=%d)" % [
			"idle" if _sprite.texture == SHEET_IDLE else "jalan", _sprite.frame])

	# Pemain jauh MP: posisi diubah dari luar, local=false.
	_pemain.set_meta("local", false)
	frame_jalan.clear()
	guna_jalan = false
	akhir = Time.get_ticks_msec() + 700
	while Time.get_ticks_msec() < akhir:
		_pemain.global_position += Vector2(-0.8, 0)
		await get_tree().process_frame
		frame_jalan[_sprite.frame] = true
		if _sprite.texture == SHEET_JALAN:
			guna_jalan = true
	_semak(guna_jalan and frame_jalan.size() >= 3,
		"W9: pemain jauh MP guna helai jalan (%s)" % str(frame_jalan.keys()))
	await _tunggu(230)
	_semak(_sprite.texture == SHEET_IDLE and _sprite.frame == 0,
		"W10: pemain jauh berhenti kembali idle frame 0")
	var frame_idle_jauh := await _perhati_semasa(1700)
	_semak(frame_idle_jauh.has(0) and frame_idle_jauh.has(1) and frame_idle_jauh.has(2) and frame_idle_jauh.has(3),
		"W11: pemain jauh MP idle beranimasi 4 frame (%s)" % str(frame_idle_jauh.keys()))

	# AngkasaState: kekal frame 0 helai jalan.
	_sm.call("tukar_state", _sm.get_node("AngkasaState"))
	await _tunggu(80)
	_pemain.global_position += Vector2(0.8, 0)
	await _tunggu(400)
	_semak(_sprite.frame == 0 and _sprite.texture == SHEET_JALAN and not _sprite.visible,
		"W12: AngkasaState tidak beranimasi (frame=%d, visible=%s)" % [_sprite.frame, str(_sprite.visible)])

	# Balik BaseState: idle frame 0.
	_sm.call("tukar_state", _sm.get_node("BaseState"))
	await _tunggu(80)
	_semak(_sprite.visible and _sprite.texture == SHEET_IDLE and _sprite.frame == 0,
		"W13: balik BaseState berhenti di idle frame 0")

	_selesai()

func _selesai() -> void:
	if _pemain != null and is_instance_valid(_pemain):
		_pemain.queue_free()
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
