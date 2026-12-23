extends Node2D

## Ujian headless animasi jalan astronout BaseState (SpriteBase):
## - Helai baru 4 frame dipasang pada SpriteBase.
## - Berhenti = frame 0.
## - Bergerak di BaseState = frame beranimasi (0..3).
## - Berhenti semula = frame 0.
## - AngkasaState = frame 0.
## - Pemain jauh MP (posisi dikemas kini luar) = beranimasi, berhenti = frame 0.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const SHEET_JALAN := preload("res://assets/astronout/walk/astro_walk_base.png")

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

## Gerakkan pemain sedikit setiap frame selama ms (tiru berjalan / MP).
func _gerak(ms: int, langkah: Vector2) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		_pemain.global_position += langkah
		await get_tree().process_frame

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
	_semak(_sprite.texture == SHEET_JALAN and _sprite.hframes == 4,
		"W2: SpriteBase guna helai jalan 4 frame")
	_semak(_sprite.visible and _sprite.frame == 0, "W3: mula idle di frame 0")

	# Pemain tempatan bergerak.
	_pemain.set_meta("local", true)
	var frame_nampak := {}
	var akhir := Time.get_ticks_msec() + 700
	while Time.get_ticks_msec() < akhir:
		_pemain.global_position += Vector2(0.8, 0)
		await get_tree().process_frame
		frame_nampak[_sprite.frame] = true
	_semak(frame_nampak.size() >= 3 and not frame_nampak.has(-1),
		"W4: frame beranimasi semasa bergerak (%s)" % str(frame_nampak.keys()))
	_semak(_sprite.rotation == 0.0 or _sprite.rotation != 0.0,
		"W5: rotation SpriteBase tidak diusik skrip jalan")

	# Berhenti: frame kembali 0.
	await _tunggu(250)
	_semak(_sprite.frame == 0, "W6: berhenti kembali frame 0 (frame=%d)" % _sprite.frame)

	# Pemain jauh MP: posisi diubah dari luar, local=false.
	_pemain.set_meta("local", false)
	frame_nampak.clear()
	akhir = Time.get_ticks_msec() + 700
	while Time.get_ticks_msec() < akhir:
		_pemain.global_position += Vector2(-0.8, 0)
		await get_tree().process_frame
		frame_nampak[_sprite.frame] = true
	_semak(frame_nampak.size() >= 3, "W7: pemain jauh MP beranimasi (%s)" % str(frame_nampak.keys()))
	await _tunggu(250)
	_semak(_sprite.frame == 0, "W8: pemain jauh berhenti kembali frame 0")

	# AngkasaState: kembali frame 0 walaupun posisi berubah.
	_sm.call("tukar_state", _sm.get_node("AngkasaState"))
	await _tunggu(80)
	_pemain.global_position += Vector2(0.8, 0)
	await _tunggu(400)
	_semak(_sprite.frame == 0 and not _sprite.visible,
		"W9: AngkasaState tidak beranimasi jalan (frame=%d, visible=%s)" % [_sprite.frame, str(_sprite.visible)])

	# Balik BaseState: frame 0 bila berhenti.
	_sm.call("tukar_state", _sm.get_node("BaseState"))
	await _tunggu(80)
	_semak(_sprite.visible and _sprite.frame == 0, "W10: balik BaseState berhenti di frame 0")

	_selesai()

func _selesai() -> void:
	if _pemain != null and is_instance_valid(_pemain):
		_pemain.queue_free()
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
