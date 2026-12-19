extends Node2D

## Ujian headless BUG 002-9: player tidak getar berbanding kamera yang di-snap.
## SP: --mod=sp (lalai)
## MP (server ujian port 8899 + fixture /tmp berasingan):
##   --mod=mp --url=ws://127.0.0.1:8899
## Semak: kamera snap ke grid piksel, sprite pemain sejajar grid kamera yang
## sama, pecahan origin kanvas kekal (tile/perabot tak getar), dan posisi
## fizik pemain kekal pecahan (tidak diubah oleh offset visual).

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

func _bentuk_piksel(nilai: float) -> float:
	var f: float = nilai - floorf(nilai)
	return 0.0 if absf(f) < 0.0005 or absf(f - 1.0) < 0.0005 else f

func _semak_bingkai(pemain: Node2D, kamera: Camera2D, asal_awal: Vector2, label: String) -> void:
	var pos_kam: Vector2 = kamera.global_position
	var snap: Vector2 = kamera.call("posisi_snap", pemain.global_position)
	_semak(pos_kam.distance_to(snap) < 0.0005,
		"%s: kamera di-snap ke grid (%s vs %s)" % [label, pos_kam, snap])
	for nama in ["SpriteBase", "SpriteAngkasa"]:
		var sprite := pemain.get_node_or_null(nama) as Node2D
		if sprite != null:
			_semak(sprite.global_position.distance_to(pos_kam) < 0.0005,
				"%s: %s sejajar kamera, tiada getar (%s vs %s)" % [label, nama, sprite.global_position, pos_kam])
	var asal: Vector2 = get_viewport().get_canvas_transform().origin
	_semak(absf(_bentuk_piksel(asal.x) - _bentuk_piksel(asal_awal.x)) <= 0.001
		and absf(_bentuk_piksel(asal.y) - _bentuk_piksel(asal_awal.y)) <= 0.001,
		"%s: pecahan origin kanvas kekal, dunia tak getar (%s vs %s)" % [label, asal, asal_awal])

func _uji_gerak(pemain: CharacterBody2D, label: String) -> void:
	var kamera := pemain.get_node("Camera2D") as Camera2D
	await _tunggu_bingkai(2)
	var asal_awal: Vector2 = get_viewport().get_canvas_transform().origin
	for i in 12:
		var pos_fizik: Vector2 = pemain.global_position
		pemain.global_position = pos_fizik + LANGKAH
		await _tunggu_bingkai(1)
		# Posisi fizik kekal berterusan (offset visual tidak mengubah fizik).
		_semak(absf(pemain.global_position.x - (pos_fizik.x + LANGKAH.x)) < 0.0005
			and absf(pemain.global_position.y - (pos_fizik.y + LANGKAH.y)) < 0.0005,
			"%s[%d]: posisi fizik pemain berterusan" % [label, i])
		_semak_bingkai(pemain, kamera, asal_awal, "%s[%d]" % [label, i])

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
	# Hantar posisi seperti MultiplayerWorld dan pastikan snapshot server
	# tidak mengubah posisi/kamera pemain tempatan.
	for i in 12:
		var pos_fizik: Vector2 = pemain.global_position
		pemain.global_position = pos_fizik + LANGKAH
		if i % 3 == 0:
			NetworkManager.send({"type": "pos", "x": pemain.global_position.x,
				"y": pemain.global_position.y, "rot": 0.0, "rot_visual": 0.0, "state": "base"})
		await _tunggu_bingkai(1)
		var asal: Vector2 = get_viewport().get_canvas_transform().origin
		var snap: Vector2 = kamera.call("posisi_snap", pemain.global_position)
		_semak(kamera.global_position.distance_to(snap) < 0.0005,
			"MP gerak[%d]: kamera di-snap (%s)" % [i, kamera.global_position])
		for nama in ["SpriteBase", "SpriteAngkasa"]:
			var sprite := pemain.get_node_or_null(nama) as Node2D
			if sprite != null:
				_semak(sprite.global_position.distance_to(kamera.global_position) < 0.0005,
					"MP gerak[%d]: %s sejajar kamera" % [i, nama])
		var asal_awal: Vector2 = get_viewport().get_canvas_transform().origin
		# Pecahan origin kanvas mesti kekal stabil sepanjang gerakan.
		var pecahan_sama := (i == 0)
		if i == 0:
			set_meta("asal_mp", asal)
		else:
			var a0: Vector2 = get_meta("asal_mp")
			pecahan_sama = absf(_bentuk_piksel(asal.x) - _bentuk_piksel(a0.x)) <= 0.001 \
				and absf(_bentuk_piksel(asal.y) - _bentuk_piksel(a0.y)) <= 0.001
		_semak(pecahan_sama, "MP gerak[%d]: pecahan origin kanvas kekal" % i)
	# Snapshot dunia dari server tetap masuk dan tidak mengganggu pemain tempatan.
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
