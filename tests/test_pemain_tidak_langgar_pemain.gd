extends Node2D

## Ujian headless: pemain tidak berlanggar sesama pemain/bot (mask layer 1 mati),
## tetapi masih berlanggar dengan dinding (layer 2), perabot (layer 5), mob (layer 8).

const ASTRO := preload("res://scene/astro/astro2.tscn")

var lulus: bool = true

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _ready() -> void:
	call_deferred("_jalan")

func _jalan() -> void:
	await get_tree().process_frame
	var pemain := ASTRO.instantiate() as CharacterBody2D
	add_child(pemain)
	await get_tree().physics_frame
	_semak((pemain.collision_mask & 1) == 0,
		"PM1: collision_mask pemain tidak termasuk layer 1 (pemain/bot)")
	_semak((pemain.collision_mask & 2) != 0,
		"PM2: collision dengan dinding (layer 2) kekal")
	_semak((pemain.collision_mask & 16) != 0 or (pemain.collision_mask & 4) != 0,
		"PM3: collision dengan perabot/environment kekal")
	# Dua pemain tidak saling melanggar: mask layer 1 mati pada kedua-duanya.
	var pemain2 := ASTRO.instantiate() as CharacterBody2D
	add_child(pemain2)
	pemain2.global_position = pemain.global_position + Vector2(4.0, 0.0)
	await get_tree().physics_frame
	_semak((pemain2.collision_mask & 1) == 0,
		"PM4: pemain kedua juga tidak langgar pemain/bot")
	print("MOD=SP LULUS=" + str(lulus))
	if not lulus:
		get_tree().quit(1)
	else:
		get_tree().quit(0)