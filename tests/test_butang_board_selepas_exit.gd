extends Node2D

# Ujian butang Board selepas pemain keluar (Exit) dari kapal:
#   - Selepas Exit, pemain berada dekat kapal: butang Board aktif serta-merta
#     tanpa pemain perlu bergerak.
#   - Pemain bergerak jauh: butang Board hilang.
#   - Pemain kembali dekat: butang Board muncul semula.
#   - Mekanik lain kekal: semasa memandu butang ialah Exit, dan kapal lain
#     tidak menawarkan Board bila pemain sedang memandu kapal ini.

const KAPAL := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu_saat(saat: float) -> void:
	await get_tree().create_timer(saat).timeout


func _buat_pemain(ibu: Node2D, pos: Vector2) -> CharacterBody2D:
	var pemain := CharacterBody2D.new()
	pemain.name = "PemainUjian"
	pemain.add_to_group("Player")
	pemain.global_position = pos
	ibu.add_child(pemain)
	return pemain


func _proses(kapal: Node2D) -> void:
	kapal.call("_process", 1.0 / 60.0)


func _jalan() -> void:
	var akar := Node2D.new()
	akar.name = "LevelUjian"
	add_child(akar)
	await get_tree().process_frame

	var kapal: Node2D = KAPAL.instantiate()
	akar.add_child(kapal)
	kapal.global_position = Vector2.ZERO
	var pemain: CharacterBody2D = _buat_pemain(akar, Vector2(0.0, 26.0))
	await get_tree().process_frame
	# Ujian ini fokus pada logik butang; matikan proses fizik kapal supaya
	# kedudukan kekal dan ujian tidak bergantung pada bingkai enjin.
	kapal.set_physics_process(false)
	kapal.set_process(false)
	var butang: Button = kapal.get("_butang_board")
	_semak(butang != null and is_instance_valid(butang), "b0: butang Board wujud")
	_semak(butang.visible == true,
		"b1: pemain dekat kapal sebelum naik, butang Board kelihatan")

	# Naik kapal melalui butang Board (aliran biasa).
	kapal.call("_togol_board")
	await _tunggu_saat(0.45)
	_semak(kapal.get("_dipandu") == true and pemain.is_in_group("DalamKapal"),
		"b2: pemain berjaya naik kapal")
	_semak(butang.visible == true and butang.tooltip_text == "Exit",
		"b3: semasa memandu butang bertukar jadi Exit")

	# Keluar (Exit) dari kapal. Pemain muncul 26 px di bawah kapal (dekat).
	kapal.call("_togol_board")
	await _tunggu_saat(0.45)
	_semak(kapal.get("_dipandu") == false and not pemain.is_in_group("DalamKapal"),
		"c0: pemain sudah keluar kapal")
	var jarak: float = kapal.global_position.distance_to(pemain.global_position)
	_semak(jarak <= 56.0, "c1: pemain berada dekat kapal selepas Exit (jarak %.1f px)" % jarak)
	# TANPA pemain bergerak: butang Board mesti sudah kelihatan.
	_semak(butang.visible == true and butang.tooltip_text == "Board",
		"c2: sejurus selepas Exit, butang Board aktif serta-merta tanpa bergerak")
	# _process juga tidak patut menyembunyikannya.
	_proses(kapal)
	_semak(butang.visible == true, "c3: butang Board kekal kelihatan pada bingkai seterusnya")

	# Pemain bergerak jauh: butang Board hilang.
	pemain.global_position = kapal.global_position + Vector2(200.0, 0.0)
	_proses(kapal)
	await _tunggu_saat(0.25)
	_semak(butang.visible == false,
		"d1: pemain bergerak jauh, butang Board hilang")
	await get_tree().process_frame
	_proses(kapal)
	await _tunggu_saat(0.25)
	_semak(butang.visible == false, "d2: butang Board kekal hilang semasa pemain jauh")

	# Pemain kembali dekat: butang Board muncul semula.
	pemain.global_position = kapal.global_position + Vector2(-30.0, 20.0)
	_proses(kapal)
	_semak(butang.visible == true and butang.tooltip_text == "Board",
		"e1: pemain kembali dekat, butang Board muncul semula")
	# Dekat sempadan jarak: 55 px masih dekat, 57 px jauh.
	pemain.global_position = kapal.global_position + Vector2(55.0, 0.0)
	_proses(kapal)
	_semak(butang.visible == true, "e2: 55 px dari kapal, butang Board kelihatan")
	pemain.global_position = kapal.global_position + Vector2(57.0, 0.0)
	_proses(kapal)
	await _tunggu_saat(0.25)
	_semak(butang.visible == false, "e3: 57 px dari kapal, butang Board hilang")

	# Semasa memandu kapal ini, kapal lain tidak menawarkan butang Board.
	var kapal_lain: Node2D = KAPAL.instantiate()
	akar.add_child(kapal_lain)
	kapal_lain.global_position = Vector2(30.0, 0.0)
	kapal_lain.set_physics_process(false)
	kapal_lain.set_process(false)
	pemain.global_position = Vector2(10.0, 0.0)
	await get_tree().process_frame
	kapal.call("_togol_board")  # naik semula kapal pertama
	await _tunggu_saat(0.45)
	_semak(kapal.get("_dipandu") == true, "f0: pemain naik semula kapal pertama")
	kapal_lain.call("_process", 1.0 / 60.0)
	var butang_lain: Button = kapal_lain.get("_butang_board")
	_semak(butang_lain.visible == false,
		"f1: kapal lain tidak tunjuk Board semasa pemain memandu kapal pertama")
	_semak(butang.visible == true and butang.tooltip_text == "Exit",
		"f2: kapal yang dipandu masih tunjuk butang Exit")

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
