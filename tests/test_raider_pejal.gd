extends Node2D

# Ujian HuskLurkerRaider pejal untuk kapal tetapi pemain boleh menembusi:
#   - Selepas teleport habis, kapal berhenti pada raider dan tidak boleh
#     menembusinya; pemain boleh menembusi raider dan Penghalangnya.
#   - Kedudukan raider tidak berubah langsung selepas dilanggar.
#   - Dengan AI aktif, kapal yang melanggar raider tetap berhenti dan tidak
#     tembus; raider masih bergerak sendiri.
#   - Penghalang hanya aktif selepas teleport (tidak menghalang semasa
#     berteleport).

const RAIDER := preload("res://scene/Mob/HuskLurkerRaider/HuskLurkerRaider.tscn")
const KAPAL := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _buat_raider(ibu: Node2D, pos: Vector2, pegun: bool = true) -> CharacterBody2D:
	var raider: CharacterBody2D = RAIDER.instantiate()
	raider.mod_penyerang = false
	ibu.add_child(raider)
	raider.global_position = pos
	raider.zona_batas = Rect2(-5000.0, -5000.0, 10000.0, 10000.0)
	raider.pintu_masuk = Vector2(0.0, 99999.0)
	raider.jarak_pintu = 1.0
	raider.max_radius = 99999.0
	raider.jarak_tembak = -1.0
	if pegun:
		raider.detection_radius = 0.0
		raider.wander_speed = 0.0
		raider.chase_speed = 0.0
		raider.home_speed = 0.0
	else:
		raider.detection_radius = 220.0
	return raider


func _tunggu_teleport() -> void:
	await get_tree().create_timer(0.5).timeout


func _buat_pemain(ibu: Node2D, pos: Vector2) -> CharacterBody2D:
	# Badan sama saiz/lapisan dengan pemain sebenar (astro2.tscn): layer 1,
	# mask 154, kapsul radius 6 tinggi 18.
	var pemain := CharacterBody2D.new()
	pemain.name = "PemainUjian"
	pemain.add_to_group("Player")
	pemain.collision_layer = 1
	pemain.collision_mask = 154
	pemain.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var bentuk := CollisionShape2D.new()
	var kapsul := CapsuleShape2D.new()
	kapsul.radius = 6.0
	kapsul.height = 18.0
	bentuk.shape = kapsul
	pemain.add_child(bentuk)
	ibu.add_child(pemain)
	pemain.global_position = pos
	return pemain


func _buat_kapal(scene: PackedScene, ibu: Node2D, pos: Vector2) -> CharacterBody2D:
	var kapal: CharacterBody2D = scene.instantiate()
	ibu.add_child(kapal)
	kapal.global_position = pos
	if "railgun" in kapal or kapal.has_method("_togol_railgun"):
		kapal.set("_railgun_aktif", false)
	for menara in kapal.get("_menara"):
		if is_instance_valid(menara):
			menara.set_aktif(false)
	kapal.set_process(false)
	return kapal


# Kapal dari kiri dan kanan melanggar raider yang berdiri: berhenti pada raider,
# tidak tembus, raider tidak bergerak langsung.
func _uji_kapal_pejal(scene: PackedScene, nama: String, akar: Node2D) -> void:
	var raider: CharacterBody2D = _buat_raider(akar, Vector2(60.0, -500.0))
	await _tunggu_teleport()
	var ph = raider.get("_penghalang")
	_semak(bool(raider.get("_dalam_teleport")) == false,
		"%s: raider sudah selesai teleport" % nama)
	_semak(ph is StaticBody2D and (ph as StaticBody2D).collision_layer == 16,
		"%s: penghalang pejal raider aktif selepas teleport (lapisan 16)" % nama)
	# Raider ialah mob luar (ID 0): mask asal 11 + bit penghalang bumbung
	# TheAquaHusk (1024) supaya tidak boleh masuk ke bawah bumbung.
	_semak(raider.collision_layer == 128
			and raider.collision_mask == (11 | LapisanRef.BIT_PENGHALANG_BUMBUNG),
		"%s: badan raider pulih ke lapisan 128 / mask 11 + bit penghalang bumbung (1024)" % nama)

	var kapal: CharacterBody2D = _buat_kapal(scene, akar, Vector2(0.0, -500.0))
	await get_tree().physics_frame
	var pos_h_awal: Vector2 = raider.global_position
	var gerak_raider: float = 0.0
	kapal.set("_dipandu", true)

	kapal.set("_joystick_arah", Vector2.RIGHT)
	var x_maks: float = -99999.0
	for i in range(90):
		await get_tree().physics_frame
		x_maks = maxf(x_maks, kapal.global_position.x)
		gerak_raider = maxf(gerak_raider, raider.global_position.distance_to(pos_h_awal))
	_semak(x_maks <= 37.0 and x_maks >= 25.0,
		"%s dari kiri: kapal berhenti di raider, tidak tembus (x maks %.2f px, had %.0f)" % [nama, x_maks, 35.0])
	_semak(gerak_raider < 0.001,
		"%s dari kiri: raider tidak bergerak langsung (gerak %.4f px)" % [nama, gerak_raider])

	kapal.set("_joystick_arah", Vector2.LEFT)
	for i in range(60):
		await get_tree().physics_frame
	_semak(kapal.global_position.x < -20.0,
		"%s: kapal boleh bergerak pergi selepas berhenti (x %.1f px)" % [nama, kapal.global_position.x])
	_semak(raider.global_position.distance_to(pos_h_awal) < 0.001,
		"%s: raider masih tidak bergerak selepas kapal pergi" % nama)

	kapal.set("_joystick_arah", Vector2.ZERO)
	kapal.global_position = Vector2(120.0, -500.0)
	await get_tree().physics_frame
	kapal.set("_joystick_arah", Vector2.LEFT)
	var x_min: float = 99999.0
	for i in range(90):
		await get_tree().physics_frame
		x_min = minf(x_min, kapal.global_position.x)
		gerak_raider = maxf(gerak_raider, raider.global_position.distance_to(pos_h_awal))
	_semak(x_min >= 83.0 and x_min <= 95.0,
		"%s dari kanan: kapal berhenti di raider, tidak tembus (x min %.2f px, had %.0f)" % [nama, x_min, 85.0])
	_semak(gerak_raider < 0.001,
		"%s dari kanan: raider tidak bergerak langsung (gerak %.4f px)" % [nama, gerak_raider])
	_semak(raider.get_parent() == akar and not kapal.is_ancestor_of(raider),
		"%s: raider tidak menjadi anak kapal" % nama)

	kapal.queue_free()
	raider.queue_free()
	await get_tree().physics_frame


# Raider dengan AI aktif mengejar kapal yang dipandu. Kapal melanggar raider:
# kapal berhenti dan tidak tembus; raider tidak terseret.
func _uji_kapal_langgar_raider_ai(scene: PackedScene, nama: String, akar: Node2D) -> void:
	var pemain: CharacterBody2D = _buat_pemain(akar, Vector2(0.0, -500.0))
	pemain.add_to_group("DalamKapal")
	pemain.set_physics_process(false)
	var kapal: CharacterBody2D = _buat_kapal(scene, akar, Vector2(0.0, -500.0))
	kapal.set("_pemain", pemain)
	await get_tree().process_frame
	var raider: CharacterBody2D = _buat_raider(akar, Vector2(120.0, -500.0), false)
	await _tunggu_teleport()
	_semak(bool(raider.get("_dalam_teleport")) == false,
		"%s (raider AI): raider aktif selepas teleport" % nama)
	kapal.set("_dipandu", true)

	kapal.set("_joystick_arah", Vector2.RIGHT)
	var x_maks: float = -99999.0
	var jarak_min: float = 99999.0
	for i in range(240):
		await get_tree().physics_frame
		x_maks = maxf(x_maks, kapal.global_position.x)
		jarak_min = minf(jarak_min, kapal.global_position.distance_to(raider.global_position))
	kapal.set("_joystick_arah", Vector2.ZERO)
	await get_tree().physics_frame

	_semak(x_maks < 100.0,
		"%s (raider AI): kapal berhenti di raider, tidak tembus (x maks %.1f px)" % [nama, x_maks])
	_semak(jarak_min >= 24.0,
		"%s (raider AI): kapal tidak menembusi raider (jarak min pusat %.2f px)" % [nama, jarak_min])

	kapal.queue_free()
	raider.queue_free()
	pemain.queue_free()
	await get_tree().physics_frame


func _jalan() -> void:
	var akar := Node2D.new()
	akar.name = "LevelUjian"
	add_child(akar)
	await get_tree().process_frame

	# 0) Semasa berteleport, penghalang raider belum aktif.
	var raider_t: CharacterBody2D = _buat_raider(akar, Vector2(0.0, 0.0))
	await get_tree().process_frame
	var ph_t = raider_t.get("_penghalang")
	_semak(bool(raider_t.get("_dalam_teleport")) == true,
		"Raider: sedang berteleport sejurus muncul")
	_semak(ph_t is StaticBody2D and (ph_t as StaticBody2D).collision_layer == 0,
		"Raider: penghalang tidak aktif semasa berteleport (lapisan 0)")
	await _tunggu_teleport()
	_semak((ph_t as StaticBody2D).collision_layer == 16,
		"Raider: penghalang aktif selepas teleport habis (lapisan 16)")
	raider_t.queue_free()
	await get_tree().physics_frame

	# 1) Kapal kecil dan kapal lombong terhalang pada raider; raider tidak bergerak.
	await _uji_kapal_pejal(KAPAL, "Spaceship", akar)
	await _uji_kapal_pejal(KAPAL_LOMBONG, "MiningShip", akar)
	# 2) Dengan AI aktif, kapal tetap berhenti dan tidak tembus.
	await _uji_kapal_langgar_raider_ai(KAPAL, "Spaceship", akar)
	await _uji_kapal_langgar_raider_ai(KAPAL_LOMBONG, "MiningShip", akar)

	# 3) Pemain berjalan ke arah raider menembusi raider dan Penghalang; raider diam.
	var raider_p: CharacterBody2D = _buat_raider(akar, Vector2(60.0, 100.0))
	await _tunggu_teleport()
	var pemain: CharacterBody2D = _buat_pemain(akar, Vector2(0.0, 100.0))
	await get_tree().physics_frame
	var pos_p_awal: Vector2 = raider_p.global_position
	var gerak_raider_p: float = 0.0
	var x_pemain_maks: float = -99999.0
	for i in range(80):
		pemain.velocity = Vector2(80.0, 0.0)
		pemain.move_and_slide()
		await get_tree().physics_frame
		gerak_raider_p = maxf(gerak_raider_p, raider_p.global_position.distance_to(pos_p_awal))
		x_pemain_maks = maxf(x_pemain_maks, pemain.global_position.x)
	_semak(x_pemain_maks > 100.0,
		"Pemain: pemain menembusi raider dan Penghalang (x maks %.2f px)" % x_pemain_maks)
	_semak(gerak_raider_p < 0.001,
		"Pemain: raider tidak ditolak atau bergerak langsung (gerak %.4f px)" % gerak_raider_p)
	var x_pemain_min: float = 99999.0
	for i in range(120):
		pemain.velocity = Vector2(-80.0, 0.0)
		pemain.move_and_slide()
		await get_tree().physics_frame
		gerak_raider_p = maxf(gerak_raider_p, raider_p.global_position.distance_to(pos_p_awal))
		x_pemain_min = minf(x_pemain_min, pemain.global_position.x)
	_semak(x_pemain_min < 0.0,
		"Pemain: pemain boleh bergerak balik menembusi raider (x min %.1f px)" % x_pemain_min)
	_semak(gerak_raider_p < 0.001,
		"Pemain: raider kekal diam selepas pemain bergerak pergi (gerak %.4f px)" % gerak_raider_p)
	if pemain.is_in_group("Player"):
		pemain.remove_from_group("Player")
	pemain.queue_free()
	raider_p.queue_free()
	await get_tree().physics_frame

	# 4) Raider masih bergerak sendiri (AI merayau) selepas teleport.
	var raider_m: CharacterBody2D = _buat_raider(akar, Vector2(0.0, 400.0), false)
	await _tunggu_teleport()
	var pos_m_awal: Vector2 = raider_m.global_position
	var gerak_maks: float = 0.0
	for i in range(90):
		await get_tree().physics_frame
		gerak_maks = maxf(gerak_maks, raider_m.global_position.distance_to(pos_m_awal))
	_semak(gerak_maks > 5.0,
		"Raider masih bergerak sendiri selepas teleport (gerak %.2f px)" % gerak_maks)
	raider_m.queue_free()
	await get_tree().physics_frame

	print("SELESAI: ", "SEMUA LULUS" if lulus else "ADA GAGAL")
	get_tree().quit(0 if lulus else 1)
