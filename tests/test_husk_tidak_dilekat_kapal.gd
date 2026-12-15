extends Node2D

# Ujian husk tidak melekat/diseret oleh kapal atau ditolak oleh pemain:
#   - Kapal (Spaceship dan MiningShip) yang bergerak ke arah husk tidak
#     menyeret atau menggerakkan husk, dan husk tidak menjadi anak kapal.
#   - Pemain berjalan ke arah husk tidak menolak husk.
#   - Husk masih boleh diserang (peluru dan take_damage), masih mati, dan
#     masih bergerak sendiri (AI merayau).

const HUSK := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")
const KAPAL := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const PELURU := preload("res://scene/level_3/build_system/Spaceship/SpaceshipBullet.tscn")

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _buat_husk(ibu: Node2D, pos: Vector2, pegun: bool = true) -> CharacterBody2D:
	var husk: CharacterBody2D = HUSK.instantiate()
	ibu.add_child(husk)
	husk.global_position = pos
	# Zon luas supaya husk tidak "patah balik" ke sarang.
	husk.zona_batas = Rect2(-5000.0, -5000.0, 10000.0, 10000.0)
	husk.pintu_masuk = Vector2(0.0, 99999.0)
	husk.jarak_pintu = 1.0
	husk.max_radius = 99999.0
	husk.detection_radius = 0.0
	husk.jarak_tembak = -1.0
	if pegun:
		# Husk tetap menjalankan move_and_slide setiap bingkai, jadi jika ada
		# pelepasan fizik daripada perlanggaran, ia tetap akan berlaku.
		husk.wander_speed = 0.0
		husk.chase_speed = 0.0
		husk.home_speed = 0.0
	return husk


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
	# Matikan senjata supaya ujian hanya menguji perlanggaran.
	if "railgun" in kapal or kapal.has_method("_togol_railgun"):
		kapal.set("_railgun_aktif", false)
	for menara in kapal.get("_menara"):
		if is_instance_valid(menara):
			menara.set_aktif(false)
	kapal.set_process(false)
	return kapal


func _uji_kapal_seret(scene: PackedScene, nama: String, akar: Node2D) -> void:
	var husk: CharacterBody2D = _buat_husk(akar, Vector2(60.0, -500.0))
	var kapal: CharacterBody2D = _buat_kapal(scene, akar, Vector2(0.0, -500.0))
	await get_tree().physics_frame
	var pos_awal: Vector2 = husk.global_position
	var seretan_maks: float = 0.0
	kapal.set("_dipandu", true)

	# Kapal memandu ke kanan, melanggar husk, kemudian patah balik ke kiri.
	for arah in [Vector2.RIGHT, Vector2.LEFT]:
		kapal.set("_joystick_arah", arah)
		for i in range(90):
			await get_tree().physics_frame
			seretan_maks = maxf(seretan_maks, husk.global_position.distance_to(pos_awal))
	kapal.set("_joystick_arah", Vector2.ZERO)
	await get_tree().physics_frame
	seretan_maks = maxf(seretan_maks, husk.global_position.distance_to(pos_awal))

	_semak(seretan_maks < 1.0,
		"%s: husk tidak diseret semasa kapal melanggar (gerak maks %.2f px)" % [nama, seretan_maks])
	_semak(husk.get_parent() == akar,
		"%s: husk tidak menjadi anak kapal" % nama)
	_semak(not kapal.is_ancestor_of(husk),
		"%s: kapal bukan induk husk" % nama)

	kapal.queue_free()
	husk.queue_free()
	await get_tree().physics_frame


# Senario sebenar: husk AI aktif (mengejar kapal yang dipandu) dan kapal
# melanggar husk dari hadapan. Kapal mesti boleh terus bergerak melepasi husk;
# husk tidak boleh melekat atau terseret bersama kapal.
func _uji_kapal_langgar_husk_ai(scene: PackedScene, nama: String, akar: Node2D) -> void:
	var pemain: CharacterBody2D = _buat_pemain(akar, Vector2(0.0, -500.0))
	pemain.add_to_group("DalamKapal")
	pemain.set_physics_process(false)
	var kapal: CharacterBody2D = _buat_kapal(scene, akar, Vector2(0.0, -500.0))
	kapal.set("_pemain", pemain)
	await get_tree().process_frame
	var husk: CharacterBody2D = _buat_husk(akar, Vector2(120.0, -500.0), false)
	await get_tree().physics_frame
	kapal.set("_dipandu", true)

	kapal.set("_joystick_arah", Vector2.RIGHT)
	var x_maks: float = -99999.0
	var jarak_maks: float = 0.0
	for i in range(240):
		await get_tree().physics_frame
		x_maks = maxf(x_maks, kapal.global_position.x)
		jarak_maks = maxf(jarak_maks, kapal.global_position.distance_to(husk.global_position))
	kapal.set("_joystick_arah", Vector2.ZERO)
	await get_tree().physics_frame

	# Kapal bergerak 120 px/s selama 4 saat: mesti melepasi husk (x > 250)
	# kalau husk tidak menyekat atau melekat pada kapal.
	_semak(x_maks > 250.0,
		"%s (husk AI): kapal melepasi husk tanpa tersekat/melekat (x maks %.1f px)" % [nama, x_maks])
	_semak(jarak_maks > 100.0,
		"%s (husk AI): husk tidak kekal melekat pada kapal (jarak maks %.1f px)" % [nama, jarak_maks])

	kapal.queue_free()
	husk.queue_free()
	pemain.queue_free()
	await get_tree().physics_frame


func _jalan() -> void:
	var akar := Node2D.new()
	akar.name = "LevelUjian"
	add_child(akar)
	await get_tree().process_frame

	# 1) Kapal kecil dan kapal lombong tidak menyeret husk.
	await _uji_kapal_seret(KAPAL, "Spaceship", akar)
	await _uji_kapal_seret(KAPAL_LOMBONG, "MiningShip", akar)
	# 1b) Dengan husk AI aktif, kapal yang melanggar husk tidak tersekat dan
	# husk tidak melekat/terseret.
	await _uji_kapal_langgar_husk_ai(KAPAL, "Spaceship", akar)
	await _uji_kapal_langgar_husk_ai(KAPAL_LOMBONG, "MiningShip", akar)

	# 2) Pemain berjalan ke arah husk tidak menolak husk.
	var husk_p: CharacterBody2D = _buat_husk(akar, Vector2(60.0, 100.0))
	var pemain: CharacterBody2D = _buat_pemain(akar, Vector2(0.0, 100.0))
	await get_tree().physics_frame
	var pos_p_awal: Vector2 = husk_p.global_position
	var tolak_maks: float = 0.0
	var x_pemain_maks: float = -99999.0
	for i in range(120):
		pemain.velocity = Vector2(80.0, 0.0)
		pemain.move_and_slide()
		await get_tree().physics_frame
		tolak_maks = maxf(tolak_maks, husk_p.global_position.distance_to(pos_p_awal))
		x_pemain_maks = maxf(x_pemain_maks, pemain.global_position.x)
	# Pemain patah balik.
	for i in range(120):
		pemain.velocity = Vector2(-80.0, 0.0)
		pemain.move_and_slide()
		await get_tree().physics_frame
		tolak_maks = maxf(tolak_maks, husk_p.global_position.distance_to(pos_p_awal))
	_semak(tolak_maks < 1.0,
		"Pemain: husk tidak ditolak semasa pemain melanggar (gerak maks %.2f px)" % tolak_maks)
	_semak(x_pemain_maks > 140.0,
		"Pemain: pemain tidak tersekat pada husk (x maks %.1f px)" % x_pemain_maks)
	if pemain.is_in_group("Player"):
		pemain.remove_from_group("Player")
	pemain.queue_free()
	husk_p.queue_free()
	await get_tree().physics_frame

	# 3) Husk masih boleh diserang peluru dan mati seperti biasa.
	var husk_s: CharacterBody2D = _buat_husk(akar, Vector2(-300.0, -500.0))
	await get_tree().physics_frame
	var hp_awal: int = int(husk_s.hp)
	var peluru: Area2D = PELURU.instantiate()
	peluru.set("arah", Vector2.RIGHT)
	peluru.set("damage", 1.0)
	akar.add_child(peluru)
	peluru.global_position = Vector2(-320.0, -500.0)
	for i in range(30):
		await get_tree().physics_frame
	_semak(is_instance_valid(husk_s) and int(husk_s.hp) == hp_awal - 1,
		"Husk masih diserang peluru (HP %d -> %d)" % [hp_awal, int(husk_s.hp) if is_instance_valid(husk_s) else -999])
	# Serangan langsung sehingga mati.
	husk_s.take_damage(float(husk_s.max_hp) + 1.0)
	_semak(bool(husk_s.get("sedang_mati")) == true, "Husk masih boleh mati bila HP habis")
	await get_tree().create_timer(0.6).timeout
	_semak(not is_instance_valid(husk_s), "Husk hilang selepas mati")

	# 4) Husk masih bergerak sendiri (AI merayau) tanpa disentuh apa-apa.
	var husk_m: CharacterBody2D = _buat_husk(akar, Vector2(0.0, 400.0), false)
	await get_tree().physics_frame
	var pos_m_awal: Vector2 = husk_m.global_position
	var gerak_maks: float = 0.0
	for i in range(90):
		await get_tree().physics_frame
		gerak_maks = maxf(gerak_maks, husk_m.global_position.distance_to(pos_m_awal))
	_semak(gerak_maks > 5.0,
		"Husk masih bergerak sendiri (gerak %.2f px)" % gerak_maks)
	husk_m.queue_free()
	await get_tree().physics_frame

	print("SELESAI: ", "SEMUA LULUS" if lulus else "ADA GAGAL")
	get_tree().quit(0 if lulus else 1)
