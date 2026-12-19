extends Node2D

## Ujian headless: kamera ikut pemain secara smooth tanpa snap.
## SP: --mod=sp (lalai)
## MP (server ujian port 8899 + fixture /tmp berasingan):
##   --mod=mp --url=ws://127.0.0.1:8899

const PLAYER := preload("res://scene/astro/astro2.tscn")
const LANGKAH := Vector2(1.37, 1.73)

var MODE := "sp"
var URL := "ws://127.0.0.1:8899"
var lulus: bool = true
var _init: bool = false
var _world_terakhir: Dictionary = {}
var _id_saya := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mod="):
			MODE = arg.trim_prefix("--mod=")
		elif arg.begins_with("--url="):
			URL = arg.trim_prefix("--url=")
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu_bingkai(n: int = 1) -> void:
	for i in n:
		await get_tree().process_frame


func _pastikan_pemain() -> CharacterBody2D:
	var pemain := PLAYER.instantiate() as CharacterBody2D
	pemain.set_meta("local", true)
	add_child(pemain)
	await _tunggu_bingkai(3)
	pemain.global_position = Vector2(141.37, 250.62)
	await _tunggu_bingkai(1)
	var sm = pemain.get_node_or_null("StateMachine")
	if sm != null:
		sm.set_physics_process(false)
	return pemain


func _semak_bingkai(pemain: Node2D, kamera: Camera2D, label: String) -> void:
	_semak(kamera.global_position.distance_to(pemain.global_position) < 0.001,
		"%s: kamera ikut pemain (%s)" % [label, kamera.global_position])
	for nama in ["SpriteBase", "SpriteAngkasa"]:
		var sprite := pemain.get_node_or_null(nama) as Node2D
		if sprite != null:
			_semak(sprite.position.distance_to(Vector2.ZERO) < 0.001,
				"%s: %s tidak di-offset (%s)" % [label, nama, sprite.position])


func _uji_gerak(pemain: CharacterBody2D, label: String) -> void:
	var kamera := pemain.get_node("Camera2D") as Camera2D
	await _tunggu_bingkai(2)
	for i in 12:
		var pos_fizik: Vector2 = pemain.global_position
		pemain.global_position = pos_fizik + LANGKAH
		await _tunggu_bingkai(1)
		_semak(absf(pemain.global_position.x - (pos_fizik.x + LANGKAH.x)) < 0.0005
			and absf(pemain.global_position.y - (pos_fizik.y + LANGKAH.y)) < 0.0005,
			"%s[%d]: posisi fizik pemain berterusan" % [label, i])
		_semak_bingkai(pemain, kamera, "%s[%d]" % [label, i])


func _uji_sp() -> void:
	var pemain := await _pastikan_pemain()
	_semak((pemain.get_node("Camera2D") as Camera2D).is_current(), "SP: kamera pemain aktif")
	await _uji_gerak(pemain, "SP")
	pemain.queue_free()
	await _tunggu_bingkai(2)


func _on_init(data: Dictionary) -> void:
	_id_saya = str(data.get("id", ""))
	_init = true


func _on_world(players: Dictionary) -> void:
	_world_terakhir = players


func _uji_mp() -> void:
	NetworkManager.init_received.connect(_on_init)
	NetworkManager.world_update.connect(_on_world)
	var ralat := NetworkManager.connect_server(URL, "bug0029@shootingstar.test", "Bug0029")
	_semak(ralat == OK, "MP0: mula sambung ke %s" % URL)
	var akhir := Time.get_ticks_msec() + 6000
	while Time.get_ticks_msec() < akhir and not _init:
		await get_tree().process_frame
	_semak(_init and _id_saya != "", "MP1: klien bersambung dan terima init (id %s)" % _id_saya)
	if not _init:
		return
	var pemain := await _pastikan_pemain()
	var kamera := pemain.get_node("Camera2D") as Camera2D
	_semak(kamera.is_current(), "MP2: kamera pemain tempatan aktif")
	for i in 12:
		var pos_fizik: Vector2 = pemain.global_position
		pemain.global_position = pos_fizik + LANGKAH
		if i % 3 == 0:
			NetworkManager.send({"type": "pos", "x": pemain.global_position.x,
				"y": pemain.global_position.y, "rot": 0.0, "rot_visual": 0.0, "state": "base"})
		await _tunggu_bingkai(1)
		_semak(kamera.global_position.distance_to(pemain.global_position) < 0.001,
			"MP gerak[%d]: kamera ikut pemain" % i)
		for nama in ["SpriteBase", "SpriteAngkasa"]:
			var sprite := pemain.get_node_or_null(nama) as Node2D
			if sprite != null:
				_semak(sprite.position.distance_to(Vector2.ZERO) < 0.001,
					"MP gerak[%d]: %s tidak di-offset" % [i, nama])
	var akhir_world := Time.get_ticks_msec() + 1500
	while Time.get_ticks_msec() < akhir_world and _world_terakhir.is_empty():
		await get_tree().process_frame
	_semak(not _world_terakhir.is_empty(), "MP3: snapshot dunia diterima semasa bergerak")
	var pos_sebelum: Vector2 = pemain.global_position
	await _tunggu_bingkai(6)
	_semak(pemain.global_position.distance_to(pos_sebelum) < 0.0005,
		"MP4: snapshot server tidak mengalihkan posisi pemain tempatan")
	NetworkManager.putuskan()
	pemain.queue_free()
	await _tunggu_bingkai(2)


func _jalan() -> void:
	if MODE == "mp":
		await _uji_mp()
	else:
		await _uji_sp()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
