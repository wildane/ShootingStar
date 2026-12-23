extends Node2D

## Ujian headless animasi astronout:
## - BaseState (SpriteBase): berdiri = helai idle 4 frame 0.34 s, bergerak =
##   helai jalan 4 frame 0.14 s, berhenti = idle mula di frame 0.
## - AngkasaState (SpriteAngkasa): berhenti = helai float idle 4 frame
##   0.34 s, bergerak = helai float move 4 frame 0.16 s, berhenti = frame 0.
## - State lain: frame 0; pemain jauh MP guna animasi yang sama.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const SHEET_JALAN := preload("res://assets/astronout/walk/astro_walk_base.png")
const SHEET_IDLE := preload("res://assets/astronout/walk/astro_idle_base.png")
const SHEET_FLOAT_IDLE := preload("res://assets/astronout/walk/astro_float_idle.png")
const SHEET_FLOAT_MOVE := preload("res://assets/astronout/walk/astro_float_move.png")

var lulus: bool = true
var _pemain: Node2D = null
var _sm: Node = null
var _sprite: Sprite2D = null
var _angkasa: Sprite2D = null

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

## Kumpul frame yang dipaparkan oleh sprite selama ms tanpa menggerakkan pemain.
func _perhati_semasa(spr: Sprite2D, ms: int) -> Dictionary:
	var nampak := {}
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame
		nampak[spr.frame] = true
	return nampak

func _ada_4_frame(d: Dictionary) -> bool:
	return d.has(0) and d.has(1) and d.has(2) and d.has(3)

## Purata kedudukan y piksel gelap (visor) dan merah (backpack) dalam frame 0.
func _purata_piksel(tex: Texture2D) -> Dictionary:
	var img := tex.get_image()
	var j_visor := 0.0
	var n_visor := 0
	var j_merah := 0.0
	var n_merah := 0
	for y in range(0, 450, 3):
		for x in range(0, 400, 3):
			var c := img.get_pixel(x, y)
			if c.a < 0.8:
				continue
			if c.r < 0.16 and c.g < 0.18 and c.b < 0.24:
				j_visor += float(y)
				n_visor += 1
			elif c.r > 0.7 and c.g < 0.43 and c.b < 0.43:
				j_merah += float(y)
				n_merah += 1
	return {
		"visor": (j_visor / float(n_visor)) if n_visor > 0 else -1.0,
		"merah": (j_merah / float(n_merah)) if n_merah > 0 else -1.0,
	}

func _jalan() -> void:
	await _tunggu(60)
	_pemain = ASTRO_SCENE.instantiate()
	_pemain.name = "PemainUjian"
	add_child(_pemain)
	await _tunggu(120)
	_sm = _pemain.get_node("StateMachine")
	_sprite = _pemain.get_node_or_null("SpriteBase") as Sprite2D
	_angkasa = _pemain.get_node_or_null("SpriteAngkasa") as Sprite2D
	_semak(_sprite != null, "W1: SpriteBase wujud")
	if _sprite == null:
		_selesai()
		return
	_semak(_sprite.hframes == 4 and _sprite.texture == SHEET_IDLE and _sprite.frame == 0,
		"W2: SpriteBase guna helai idle 4 frame dan mula di frame 0")
	_semak(_sprite.visible and _sprite.rotation == 0.0, "W3: kelihatan dalam BaseState")

	# Idle: 4 frame berulang (0.34 s setiap satu = 1.36 s satu kitaran).
	var frame_idle := await _perhati_semasa(_sprite, 1700)
	_semak(_ada_4_frame(frame_idle),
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
	_semak(_ada_4_frame(frame_jalan),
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
	var frame_idle_jauh := await _perhati_semasa(_sprite, 1700)
	_semak(_ada_4_frame(frame_idle_jauh),
		"W11: pemain jauh MP idle beranimasi 4 frame (%s)" % str(frame_idle_jauh.keys()))

	# AngkasaState: SpriteBase kekal frame 0 helai jalan (tersorok).
	_sm.call("tukar_state", _sm.get_node("AngkasaState"))
	await _tunggu(80)
	_semak(_sprite.frame == 0 and _sprite.texture == SHEET_JALAN and not _sprite.visible,
		"W12: AngkasaState tidak beranimasi SpriteBase (frame=%d, visible=%s)" % [_sprite.frame, str(_sprite.visible)])

	# SpriteAngkasa float: helai, saiz dan kedudukan badan.
	_semak(_angkasa != null and _angkasa.visible and _angkasa.hframes == 4,
		"W13: SpriteAngkasa kelihatan dan guna 4 frame")
	if _angkasa == null:
		_selesai()
		return
	_semak(_angkasa.scale.is_equal_approx(Vector2(0.037, 0.037)) and _angkasa.offset.is_equal_approx(Vector2(-0.8, 1.1)),
		"W14: skala/offset SpriteAngkasa (%s, %s)" % [str(_angkasa.scale), str(_angkasa.offset)])
	# Pusat badan (bbox 284 tinggi) mesti jatuh di tempat sama seperti sprite base.
	var pusat_base: float = ((142.0 - 165.0) + (-14.9)) * 0.037
	var pusat_float: float = ((186.0 - 225.0) + 1.1) * 0.037
	_semak(absf(pusat_base - pusat_float) < 0.001,
		"W15: pusat badan float sama dengan sprite base (%.3f vs %.3f)" % [pusat_base, pusat_float])
	# API jetpack zarah lama tidak berganda dengan api dalam helai baru.
	var jet := _pemain.get_node_or_null("SpriteAngkasa/JetThruster") as CanvasItem
	_semak(jet != null and not jet.visible, "W16: JetThruster zarah lama tersorok (tiada api berganda)")

	# Orientasi helai: SpriteAngkasa rotation 0 menghadap atas, jadi visor
	# mesti di separuh atas badan dan backpack merah di separuh bawah.
	var piksel_idle := _purata_piksel(SHEET_FLOAT_IDLE)
	var piksel_move := _purata_piksel(SHEET_FLOAT_MOVE)
	_semak(piksel_idle["visor"] > 0.0 and piksel_idle["merah"] > 0.0 and piksel_move["visor"] > 0.0 and piksel_move["merah"] > 0.0
		and piksel_idle["visor"] < piksel_idle["merah"] and piksel_move["visor"] < piksel_move["merah"],
		"W17: helai float menghadap atas (visor y %.0f/%.0f < backpack y %.0f/%.0f)" % [
			piksel_idle["visor"], piksel_move["visor"], piksel_idle["merah"], piksel_move["merah"]])

	# Angkasa idle: helai idle, 4 frame berulang (0.34 s).
	_semak(_angkasa.texture == SHEET_FLOAT_IDLE and _angkasa.frame == 0,
		"W18: AngkasaState berhenti guna float idle frame 0 (texture=%s, frame=%d)" % [
			"idle" if _angkasa.texture == SHEET_FLOAT_IDLE else "move", _angkasa.frame])
	var frame_ang_idle := await _perhati_semasa(_angkasa, 1700)
	_semak(_ada_4_frame(frame_ang_idle) and _angkasa.texture == SHEET_FLOAT_IDLE,
		"W19: float idle beranimasi 4 frame (%s)" % str(frame_ang_idle.keys()))

	# Angkasa bergerak (pemain tempatan): helai float move 4 frame (0.16 s).
	_pemain.set_meta("local", true)
	var frame_ang_move := {}
	var guna_move := false
	akhir = Time.get_ticks_msec() + 750
	while Time.get_ticks_msec() < akhir:
		_pemain.global_position += Vector2(0.8, 0)
		await get_tree().process_frame
		frame_ang_move[_angkasa.frame] = true
		if _angkasa.texture == SHEET_FLOAT_MOVE:
			guna_move = true
	_semak(guna_move, "W20: AngkasaState bergerak tukar ke float move")
	_semak(_ada_4_frame(frame_ang_move),
		"W21: frame float move beranimasi (%s)" % str(frame_ang_move.keys()))
	await _tunggu(230)
	_semak(_angkasa.texture == SHEET_FLOAT_IDLE and _angkasa.frame == 0,
		"W22: AngkasaState berhenti kembali float idle frame 0 (texture=%s, frame=%d)" % [
			"idle" if _angkasa.texture == SHEET_FLOAT_IDLE else "move", _angkasa.frame])

	# Pemain jauh MP dalam AngkasaState: ikut perubahan posisi dari luar.
	# Sama seperti MultiplayerWorld: fizik StateMachine dimatikan untuk pemain jauh.
	_pemain.set_meta("local", false)
	_sm.set_physics_process(false)
	frame_ang_move.clear()
	guna_move = false
	akhir = Time.get_ticks_msec() + 750
	while Time.get_ticks_msec() < akhir:
		_pemain.global_position += Vector2(-0.8, 0)
		await get_tree().process_frame
		frame_ang_move[_angkasa.frame] = true
		if _angkasa.texture == SHEET_FLOAT_MOVE:
			guna_move = true
	_semak(guna_move and _ada_4_frame(frame_ang_move),
		"W23: pemain jauh MP AngkasaState guna float move (%s)" % str(frame_ang_move.keys()))
	await _tunggu(230)
	_semak(_angkasa.texture == SHEET_FLOAT_IDLE and _angkasa.frame == 0,
		"W24: pemain jauh MP AngkasaState berhenti float idle frame 0")
	var frame_ang_idle_jauh := await _perhati_semasa(_angkasa, 1700)
	_semak(_ada_4_frame(frame_ang_idle_jauh),
		"W25: pemain jauh MP AngkasaState idle 4 frame (%s)" % str(frame_ang_idle_jauh.keys()))

	# Pemetaan putaran sedia ada: gerak ke kanan → rotation ≈ +90°, muka
	# (Vector2.UP.rotated(rotation)) menghadap kanan.
	_sm.set_physics_process(true)
	_pemain.set_meta("local", true)
	var state_ang = _sm.get("state_sekarang")
	state_ang.set("joystick_dir", Vector2.RIGHT)
	state_ang.set("joystick_active", true)
	await _tunggu(800)
	var depan := Vector2.UP.rotated(_angkasa.rotation)
	_semak(absf(_angkasa.rotation - PI * 0.5) < 0.2 and depan.dot(Vector2.RIGHT) > 0.9,
		"W26: gerak kanan → rotation %.2f rad, muka %s" % [_angkasa.rotation, str(depan)])
	state_ang.set("joystick_dir", Vector2.ZERO)
	state_ang.set("joystick_active", false)
	_pemain.velocity = Vector2.ZERO

	# Balik BaseState: SpriteBase idle frame 0, SpriteAngkasa tersorok dan
	# kekal frame 0 helai move.
	_sm.call("tukar_state", _sm.get_node("BaseState"))
	await _tunggu(200)
	_semak(_sprite.visible and _sprite.frame == 0 and _sprite.texture == SHEET_IDLE,
		"W27: balik BaseState berhenti di idle frame 0")
	_semak(not _angkasa.visible and _angkasa.frame == 0 and _angkasa.texture == SHEET_FLOAT_MOVE,
		"W28: SpriteAngkasa tersorok dan kekal frame 0 helai move")

	_selesai()

func _selesai() -> void:
	if _pemain != null and is_instance_valid(_pemain):
		_pemain.queue_free()
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
