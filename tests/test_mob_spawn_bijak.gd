extends Node2D

## Ujian spawn bijak MobSpawner (langkah 3):
## - Saiz semakan ikut collider mob sebenar + 4 px, bukan 14 px tetap.
## - Spawn dekat meteorit/benda pejal layer lain pilih titik lain.
## - Jarak sesama mob ikut jejari collider kedua-dua mob + 8 px.
## - Kawasan sesak: tiada spawn paksa, cubaan semula 2 saat pun tidak spawn.
## - Spawner biasa (bukan husk) masih spawn dalam kawasan.
## - Klien MP tidak mengaktifkan spawner tempatan.

const MOB_SPAWNER := preload("res://scene/Mob/MobSpawner.tscn")
const HUSK := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")
const LEBAH := preload("res://scene/Mob/Lebah/LebahPekerja.tscn")

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame


func _buat_pejal(pos: Vector2, jejari: float, lapisan: int) -> StaticBody2D:
	var pejal := StaticBody2D.new()
	pejal.collision_layer = lapisan
	pejal.collision_mask = 0
	var bentuk := CollisionShape2D.new()
	var bulatan := CircleShape2D.new()
	bulatan.radius = jejari
	bentuk.shape = bulatan
	pejal.add_child(bentuk)
	add_child(pejal)
	pejal.global_position = pos
	return pejal


func _buat_spawner(scene: PackedScene, pos: Vector2, kawasan: Rect2) -> Area2D:
	var spawner: Area2D = MOB_SPAWNER.instantiate()
	spawner.set("is_loaded_from_save", true)
	spawner.set("mob_scene", scene)
	spawner.set("spawner_id", "UjiBijak%d" % int(pos.x))
	spawner.set("kawasan_spawn", [kawasan] as Array[Rect2])
	add_child(spawner)
	spawner.global_position = pos
	return spawner


func _dalam_kawasan(titik: Vector2, kawasan: Rect2) -> bool:
	return kawasan.has_point(titik)


func _jalan() -> void:
	if get_tree().current_scene == null:
		get_tree().current_scene = self
	seed(20261226)

	# --- 1) Saiz semakan ikut collider sebenar + 4 px; cubaan = 60 ---
	var spawner: Area2D = _buat_spawner(HUSK, Vector2(-2000.0, -2000.0),
		Rect2(-2140.0, -2140.0, 280.0, 280.0))
	await get_tree().physics_frame
	_semak(is_equal_approx(float(spawner.get("jejari_kolider_mob")), 13.0),
		"jejari semakan husk = collider 9 + 4 = 13 px (%.2f)" % float(spawner.get("jejari_kolider_mob")))
	_semak(int(spawner.get("cubaan_spawn")) == 60,
		"cubaan spawn lalai = 60 (%d)" % int(spawner.get("cubaan_spawn")))

	# --- 2) Spawn dekat meteorit (layer 8): mesti pilih titik lain ---
	var pusat_meteor := Vector2(-2000.0, -2000.0)
	_buat_pejal(pusat_meteor, 35.0, 8)
	await get_tree().physics_frame
	_semak(not bool(spawner.call("posisi_sah_untuk_mob", pusat_meteor + Vector2(20.0, 0.0))),
		"titik atas meteorit layer 8 ditolak")
	spawner.set("target_count", 1)
	spawner.call("spawn_mob")
	var anak: Array = spawner.get_node("Container").get_children()
	var pos_mob: Vector2 = (anak[0] as Node2D).global_position if not anak.is_empty() else Vector2.INF
	_semak(anak.size() == 1 and pos_mob.is_finite()
			and _dalam_kawasan(pos_mob, Rect2(-2140.0, -2140.0, 280.0, 280.0)),
		"spawn dekat meteorit berjaya dalam kawasan")
	_semak(anak.size() == 1 and pos_mob.distance_to(pusat_meteor) >= 42.0,
		"spawn dekat meteorit pilih titik lain, bukan atas meteorit (%.1f px)" % pos_mob.distance_to(pusat_meteor))

	# --- 3) Benda pejal layer lain (perabot/mesin layer 16) juga dielak ---
	var spawner_perabot: Area2D = _buat_spawner(HUSK, Vector2(-3000.0, -3000.0),
		Rect2(-3140.0, -3140.0, 280.0, 280.0))
	_buat_pejal(Vector2(-3000.0, -3000.0), 25.0, 16)
	await get_tree().physics_frame
	_semak(not bool(spawner_perabot.call("posisi_sah_untuk_mob", Vector2(-3000.0, -3000.0))),
		"benda pejal layer 16 ditolak (bukan hardcode 1|2 sahaja)")

	# --- 4) Jarak sesama mob ikut jejari collider: husk 13 + mob 34 + 8 = 55 px ---
	var pusat_spacing := Vector2(-5000.0, -5000.0)
	var spawner_spacing: Area2D = _buat_spawner(HUSK, pusat_spacing,
		Rect2(-5140.0, -5140.0, 280.0, 280.0))
	var dummy := CharacterBody2D.new()
	dummy.name = "MobBesarUji"
	dummy.collision_layer = 128
	dummy.collision_mask = 0
	dummy.add_to_group("mob")
	dummy.add_to_group("enemy")
	var bentuk_dummy := CollisionShape2D.new()
	var bulatan_dummy := CircleShape2D.new()
	bulatan_dummy.radius = 30.0
	bentuk_dummy.shape = bulatan_dummy
	dummy.add_child(bentuk_dummy)
	add_child(dummy)
	dummy.global_position = pusat_spacing
	await get_tree().physics_frame
	_semak(not bool(spawner_spacing.call("posisi_sah_untuk_mob", pusat_spacing + Vector2(50.0, 0.0))),
		"jarak 50 px dari mob radius 30 ditolak (perlu 13+34+8=55)")
	_semak(bool(spawner_spacing.call("posisi_sah_untuk_mob", pusat_spacing + Vector2(56.0, 0.0))),
		"jarak 56 px dari mob radius 30 diterima")
	spawner_spacing.set("target_count", 1)
	spawner_spacing.call("spawn_mob")
	var anak_spacing: Array = spawner_spacing.get_node("Container").get_children()
	var jauh_spacing: float = (anak_spacing[0] as Node2D).global_position.distance_to(pusat_spacing) \
		if not anak_spacing.is_empty() else -1.0
	_semak(anak_spacing.size() == 1 and jauh_spacing >= 54.9,
		"spawn sesama mob ikut radius collider (jarak %.2f px >= 55)" % jauh_spacing)

	# --- 5) Spawner biasa (bukan husk) masih berfungsi ---
	var pusat_leba := Vector2(-8000.0, -8000.0)
	var spawner_leba: Area2D = _buat_spawner(LEBAH, pusat_leba,
		Rect2(-8100.0, -8100.0, 200.0, 200.0))
	await get_tree().physics_frame
	spawner_leba.set("target_count", 1)
	spawner_leba.call("spawn_mob")
	var anak_leba: Array = spawner_leba.get_node("Container").get_children()
	var pos_leba: Vector2 = (anak_leba[0] as Node2D).global_position if not anak_leba.is_empty() else Vector2.INF
	_semak(anak_leba.size() == 1 and pos_leba.is_finite()
			and _dalam_kawasan(pos_leba, Rect2(-8100.0, -8100.0, 200.0, 200.0)),
		"spawner biasa (lebah) spawn dalam kawasan")

	# --- 6) Kawasan sesak: tiada spawn paksa, cubaan semula 2 saat pun tiada ---
	var pusat_sesak := Vector2(-11000.0, -11000.0)
	var kawasan_sesak := Rect2(-11010.0, -11010.0, 20.0, 20.0)
	var spawner_sesak: Area2D = _buat_spawner(HUSK, pusat_sesak, kawasan_sesak)
	_buat_pejal(pusat_sesak, 40.0, 8)
	await get_tree().physics_frame
	var titik_sesak: Vector2 = spawner_sesak.call("cari_posisi_spawn")
	_semak(not titik_sesak.is_finite(),
		"kawasan sesak: cari_posisi_spawn pulangkan Vector2.INF")
	spawner_sesak.set("target_count", 1)
	spawner_sesak.call("spawn_mob")
	_semak(int(spawner_sesak.get_node("Container").get_child_count()) == 0,
		"kawasan sesak: tiada spawn paksa")

	# --- 6b) Kawasan polygon (local): dalam/luar, gerak spawner, depan pintu, tiada paksa ---
	var pusat_poly := Vector2(-15000.0, -15000.0)
	# Polygon local kepada spawner, bentuk U: takuk tengah bawah = depan pintu.
	var poly := PackedVector2Array([
		Vector2(-60.0, -60.0), Vector2(60.0, -60.0),
		Vector2(60.0, 60.0), Vector2(20.0, 60.0),
		Vector2(20.0, 0.0), Vector2(-20.0, 0.0),
		Vector2(-20.0, 60.0), Vector2(-60.0, 60.0),
	])
	var spawner_poly: Area2D = MOB_SPAWNER.instantiate()
	spawner_poly.set("is_loaded_from_save", true)
	spawner_poly.set("mob_scene", HUSK)
	spawner_poly.set("spawner_id", "UjiPolygon")
	spawner_poly.set("kawasan_polygon", [poly] as Array[PackedVector2Array])
	# Rect2 lain sengaja diberi: polygon mesti diutamakan.
	spawner_poly.set("kawasan_spawn", [Rect2(-15280.0, -14900.0, 100.0, 100.0)] as Array[Rect2])
	add_child(spawner_poly)
	spawner_poly.global_position = pusat_poly
	await get_tree().physics_frame
	_semak(bool(spawner_poly.call("posisi_sah_untuk_mob", pusat_poly + Vector2(-40.0, 0.0))),
		"polygon local: titik dalam kawasan diterima")
	_semak(not bool(spawner_poly.call("posisi_sah_untuk_mob", pusat_poly + Vector2(-80.0, 0.0))),
		"polygon local: titik luar kawasan ditolak")
	_semak(not bool(spawner_poly.call("posisi_sah_untuk_mob", pusat_poly + Vector2(0.0, 30.0))),
		"polygon local: kawasan depan pintu dikecualikan")
	_semak(not bool(spawner_poly.call("posisi_sah_untuk_mob", Vector2(-15250.0, -14850.0))),
		"polygon diutamakan daripada kawasan_spawn Rect2")
	# Gerak node spawner: polygon local mesti ikut bergerak (global_position).
	spawner_poly.global_position = pusat_poly + Vector2(300.0, 300.0)
	await get_tree().physics_frame
	_semak(bool(spawner_poly.call("posisi_sah_untuk_mob", pusat_poly + Vector2(300.0, 300.0) + Vector2(-40.0, 0.0))),
		"polygon local ikut bergerak bila spawner digerakkan")
	_semak(not bool(spawner_poly.call("posisi_sah_untuk_mob", pusat_poly + Vector2(-40.0, 0.0))),
		"titik dunia lama ditolak selepas spawner digerakkan")
	spawner_poly.global_position = pusat_poly
	await get_tree().physics_frame
	spawner_poly.set("target_count", 1)
	spawner_poly.call("spawn_mob")
	var anak_poly: Array = spawner_poly.get_node("Container").get_children()
	var pos_poly: Vector2 = (anak_poly[0] as Node2D).global_position if not anak_poly.is_empty() else Vector2.INF
	_semak(anak_poly.size() == 1 and pos_poly.is_finite()
			and Geometry2D.is_point_in_polygon(pos_poly - spawner_poly.global_position, poly),
		"spawn polygon berada dalam bentuk polygon (local + global_position)")

	var pusat_poly_sesak := Vector2(-17000.0, -17000.0)
	var poly_sesak := PackedVector2Array([
		Vector2(-10.0, -10.0), Vector2(10.0, -10.0),
		Vector2(10.0, 10.0), Vector2(-10.0, 10.0),
	])
	var spawner_poly_sesak: Area2D = MOB_SPAWNER.instantiate()
	spawner_poly_sesak.set("is_loaded_from_save", true)
	spawner_poly_sesak.set("mob_scene", HUSK)
	spawner_poly_sesak.set("spawner_id", "UjiPolygonSesak")
	spawner_poly_sesak.set("kawasan_polygon", [poly_sesak] as Array[PackedVector2Array])
	add_child(spawner_poly_sesak)
	spawner_poly_sesak.global_position = pusat_poly_sesak
	_buat_pejal(pusat_poly_sesak, 60.0, 8)
	await get_tree().physics_frame
	var titik_poly_sesak: Vector2 = spawner_poly_sesak.call("cari_posisi_spawn")
	_semak(not titik_poly_sesak.is_finite(),
		"polygon sesak: cari_posisi_spawn pulangkan Vector2.INF")
	spawner_poly_sesak.set("target_count", 1)
	spawner_poly_sesak.call("spawn_mob")
	_semak(int(spawner_poly_sesak.get_node("Container").get_child_count()) == 0,
		"polygon sesak: tiada spawn paksa")

	await _tunggu(2200)
	_semak(int(spawner_sesak.get_node("Container").get_child_count()) == 0,
		"kawasan sesak: cubaan semula 2 saat masih tidak spawn")
	spawner_sesak.queue_free()
	spawner_poly.queue_free()
	spawner_poly_sesak.queue_free()

	# --- 7) Klien MP tidak aktifkan spawner tempatan ---
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	var spawner_klien: Area2D = MOB_SPAWNER.instantiate()
	spawner_klien.set("mob_scene", HUSK)
	spawner_klien.set("spawner_id", "UjiKlienMP")
	spawner_klien.set("kawasan_spawn", [Rect2(-100.0, -100.0, 20.0, 20.0)] as Array[Rect2])
	add_child(spawner_klien)
	spawner_klien.global_position = Vector2(9000.0, 9000.0)
	await _tunggu(150)
	_semak(int(spawner_klien.get_node("Container").get_child_count()) == 0,
		"klien MP tidak spawn mob tempatan")
	spawner_klien.queue_free()
	NetworkManager.aktif = false
	NetworkManager.mod_server = false

	for nod in [spawner, spawner_perabot, spawner_spacing, spawner_leba, dummy]:
		if is_instance_valid(nod):
			nod.queue_free()
	await _tunggu(120)

	_semak(lulus, "semua ujian spawn bijak lulus")
	print("LULUS=%s" % str(lulus))
	get_tree().quit(0 if lulus else 1)
