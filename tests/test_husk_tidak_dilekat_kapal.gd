extends Node2D

# Ujian husk PEJAL tetapi tidak boleh ditolak/diseret:
#   - Kapal (Spaceship dan MiningShip) yang bergerak ke arah husk berhenti/
#     terhalang pada husk dan tidak boleh menembusinya.
#   - Pemain berjalan ke arah husk juga terhalang dan tidak tembus.
#   - Kedudukan husk tidak berubah langsung selepas perlanggaran.
#   - Husk masih boleh diserang peluru, mati meninggalkan mayat boleh lombong
#     (item tidak terus masuk inventori), dan masih bergerak sendiri (AI merayau).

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
	if pegun:
		husk.detection_radius = 0.0
		husk.jarak_tembak = -1.0
		husk.wander_speed = 0.0
		husk.chase_speed = 0.0
		husk.home_speed = 0.0
	else:
		# AI aktif: husk nampak dan mengejar sasaran, tetapi tidak menembak.
		husk.detection_radius = 220.0
		husk.jarak_tembak = -1.0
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


# Kapal dari kiri dan dari kanan: mesti berhenti pada husk dan tidak tembus.
func _uji_kapal_pejal(scene: PackedScene, nama: String, akar: Node2D) -> void:
	var husk: CharacterBody2D = _buat_husk(akar, Vector2(60.0, -500.0))
	var kapal: CharacterBody2D = _buat_kapal(scene, akar, Vector2(0.0, -500.0))
	await get_tree().physics_frame
	var pos_h_awal: Vector2 = husk.global_position
	var gerak_husk: float = 0.0
	kapal.set("_dipandu", true)

	# Dari kiri: kapal memandu ke kanan ke arah husk.
	kapal.set("_joystick_arah", Vector2.RIGHT)
	var x_maks: float = -99999.0
	for i in range(90):
		await get_tree().physics_frame
		x_maks = maxf(x_maks, kapal.global_position.x)
		gerak_husk = maxf(gerak_husk, husk.global_position.distance_to(pos_h_awal))
	_semak(x_maks <= 37.0 and x_maks >= 25.0,
		"%s dari kiri: kapal berhenti di husk, tidak tembus (x maks %.2f px, had %.0f)" % [nama, x_maks, 35.0])
	_semak(gerak_husk < 0.001,
		"%s dari kiri: husk tidak bergerak langsung (gerak %.4f px)" % [nama, gerak_husk])

	# Patah balik ke kiri: kapal mesti boleh bergerak pergi.
	kapal.set("_joystick_arah", Vector2.LEFT)
	for i in range(60):
		await get_tree().physics_frame
	_semak(kapal.global_position.x < -20.0,
		"%s: kapal boleh bergerak pergi selepas berhenti (x %.1f px)" % [nama, kapal.global_position.x])
	_semak(husk.global_position.distance_to(pos_h_awal) < 0.001,
		"%s: husk masih tidak bergerak selepas kapal pergi" % nama)

	# Dari kanan: letak kapal di sebelah kanan husk, pandu ke kiri.
	kapal.set("_joystick_arah", Vector2.ZERO)
	kapal.global_position = Vector2(120.0, -500.0)
	await get_tree().physics_frame
	kapal.set("_joystick_arah", Vector2.LEFT)
	var x_min: float = 99999.0
	for i in range(90):
		await get_tree().physics_frame
		x_min = minf(x_min, kapal.global_position.x)
		gerak_husk = maxf(gerak_husk, husk.global_position.distance_to(pos_h_awal))
	_semak(x_min >= 83.0 and x_min <= 95.0,
		"%s dari kanan: kapal berhenti di husk, tidak tembus (x min %.2f px, had %.0f)" % [nama, x_min, 85.0])
	_semak(gerak_husk < 0.001,
		"%s dari kanan: husk tidak bergerak langsung (gerak %.4f px)" % [nama, gerak_husk])
	_semak(husk.get_parent() == akar and not kapal.is_ancestor_of(husk),
		"%s: husk tidak menjadi anak kapal" % nama)

	kapal.queue_free()
	husk.queue_free()
	await get_tree().physics_frame


# Husk AI aktif mengejar kapal yang dipandu. Kapal melanggar husk: kapal mesti
# berhenti pada husk dan tidak tembus; husk tidak terseret.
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
	var jarak_min: float = 99999.0
	for i in range(240):
		await get_tree().physics_frame
		x_maks = maxf(x_maks, kapal.global_position.x)
		jarak_min = minf(jarak_min, kapal.global_position.distance_to(husk.global_position))
	kapal.set("_joystick_arah", Vector2.ZERO)
	await get_tree().physics_frame

	# Kapal mesti berhenti pada husk (x < 100) dan tidak pernah menembusi
	# husk (jarak pusat tidak kurang daripada jejari 16 + 9 = 25 px).
	_semak(x_maks < 100.0,
		"%s (husk AI): kapal berhenti di husk, tidak tembus (x maks %.1f px)" % [nama, x_maks])
	_semak(jarak_min >= 24.0,
		"%s (husk AI): kapal tidak menembusi husk (jarak min pusat %.2f px)" % [nama, jarak_min])

	kapal.queue_free()
	husk.queue_free()
	pemain.queue_free()
	await get_tree().physics_frame


func _jalan() -> void:
	var akar := Node2D.new()
	akar.name = "LevelUjian"
	add_child(akar)
	await get_tree().process_frame

	# 1) Kapal kecil dan kapal lombong terhalang pada husk, husk tidak bergerak.
	await _uji_kapal_pejal(KAPAL, "Spaceship", akar)
	await _uji_kapal_pejal(KAPAL_LOMBONG, "MiningShip", akar)
	# 1b) Dengan husk AI aktif, kapal tetap berhenti dan tidak tembus.
	await _uji_kapal_langgar_husk_ai(KAPAL, "Spaceship", akar)
	await _uji_kapal_langgar_husk_ai(KAPAL_LOMBONG, "MiningShip", akar)

	# 2) Pemain berjalan ke arah husk terhalang dan tidak tembus; husk tidak
	# bergerak langsung.
	var husk_p: CharacterBody2D = _buat_husk(akar, Vector2(60.0, 100.0))
	var pemain: CharacterBody2D = _buat_pemain(akar, Vector2(0.0, 100.0))
	await get_tree().physics_frame
	var pos_p_awal: Vector2 = husk_p.global_position
	var gerak_husk_p: float = 0.0
	var x_pemain_maks: float = -99999.0
	for i in range(120):
		pemain.velocity = Vector2(80.0, 0.0)
		pemain.move_and_slide()
		await get_tree().physics_frame
		gerak_husk_p = maxf(gerak_husk_p, husk_p.global_position.distance_to(pos_p_awal))
		x_pemain_maks = maxf(x_pemain_maks, pemain.global_position.x)
	_semak(x_pemain_maks <= 46.0 and x_pemain_maks >= 40.0,
		"Pemain: pemain berhenti di husk, tidak tembus (x maks %.2f px, had %.0f)" % [x_pemain_maks, 45.0])
	_semak(gerak_husk_p < 0.001,
		"Pemain: husk tidak ditolak atau bergerak langsung (gerak %.4f px)" % gerak_husk_p)
	# Pemain patah balik: mesti boleh bergerak pergi, husk tetap diam.
	var x_pemain_min: float = 99999.0
	for i in range(120):
		pemain.velocity = Vector2(-80.0, 0.0)
		pemain.move_and_slide()
		await get_tree().physics_frame
		gerak_husk_p = maxf(gerak_husk_p, husk_p.global_position.distance_to(pos_p_awal))
		x_pemain_min = minf(x_pemain_min, pemain.global_position.x)
	_semak(x_pemain_min < 0.0,
		"Pemain: pemain boleh bergerak pergi selepas berhenti (x min %.1f px)" % x_pemain_min)
	_semak(gerak_husk_p < 0.001,
		"Pemain: husk kekal diam selepas pemain bergerak pergi (gerak %.4f px)" % gerak_husk_p)
	if pemain.is_in_group("Player"):
		pemain.remove_from_group("Player")
	pemain.queue_free()
	husk_p.queue_free()
	await get_tree().physics_frame

	# 3) Husk pejal pada lapisan 16, badan husk pada lapisan 128 (untuk peluru).
	var husk_s: CharacterBody2D = _buat_husk(akar, Vector2(-300.0, -500.0))
	await get_tree().physics_frame
	var penghalang = husk_s.get("_penghalang")
	_semak(penghalang is StaticBody2D and (penghalang as StaticBody2D).collision_layer == 16,
		"Husk ada penghalang pejal StaticBody2D pada lapisan 16")
	_semak(husk_s.collision_layer == 128,
		"Badan husk kekal pada lapisan 128 untuk peluru")

	# 4) Husk masih boleh diserang peluru, mati, dan meninggalkan mayat.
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

	var inv: Node = get_node_or_null("/root/InventoryManager")
	var item_awal: int = 0
	if inv != null and inv.has_method("bilangan_item"):
		item_awal = int(inv.call("bilangan_item", "item_0008"))
	husk_s.take_damage(float(husk_s.max_hp) + 1.0)
	_semak(bool(husk_s.get("sedang_mati")) == true, "Husk masih boleh mati bila HP habis")
	await get_tree().physics_frame
	_semak(penghalang.collision_layer == 0,
		"Penghalang husk hilang selepas husk mati (lapisan 0)")
	await get_tree().create_timer(0.6).timeout
	_semak(not is_instance_valid(husk_s), "Husk hilang selepas mati")
	if inv != null and inv.has_method("bilangan_item"):
		var item_akhir: int = int(inv.call("bilangan_item", "item_0008"))
		_semak(item_akhir == item_awal,
			"Husk tidak lagi drop terus ke inventori (bilangan %d -> %d)" % [item_awal, item_akhir])
	var mayat_husk: Array = []
	for m in get_tree().get_nodes_in_group("Mayat"):
		if m != null and is_instance_valid(m) and (m as Node).is_inside_tree():
			mayat_husk.append(m)
	_semak(mayat_husk.size() >= 1,
		"Husk mati meninggalkan mayat boleh lombong (%d mayat)" % mayat_husk.size())

	# 5) Husk masih bergerak sendiri (AI merayau) tanpa disentuh apa-apa.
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
