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
const AQUA_SCENE := preload("res://scene/Area/TheAquaHusk/TheAquaHusk.tscn")
const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")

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


func _baca_prop_scene(state: SceneState, nama_nod: String, nama_prop: String) -> Variant:
	for i in state.get_node_count():
		if str(state.get_node_name(i)) == nama_nod:
			for p in state.get_node_property_count(i):
				if str(state.get_node_property_name(i, p)) == nama_prop:
					return state.get_node_property_value(i, p)
	return null


func _semak_jumlah_scene(state: SceneState, jangkaan: Dictionary, label: String) -> void:
	for nama in jangkaan:
		var lo = _baca_prop_scene(state, nama, "min_mobs")
		var hi = _baca_prop_scene(state, nama, "max_mobs")
		var dijangka: Array = jangkaan[nama]
		_semak(lo != null and hi != null and int(lo) == int(dijangka[0]) and int(hi) == int(dijangka[1]),
			"%s/%s min_mobs=%d max_mobs=%d eksplisit" % [label, nama, int(dijangka[0]), int(dijangka[1])])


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

	# --- 8) Jumlah mob eksplisit: spawn_radius tidak ubah jumlah; semakan min > max ---
	var spawner_jumlah: Area2D = MOB_SPAWNER.instantiate()
	spawner_jumlah.set("is_loaded_from_save", true)
	spawner_jumlah.set("spawner_id", "UjiJumlah")
	add_child(spawner_jumlah)
	spawner_jumlah.global_position = Vector2(-20000.0, -20000.0)
	await get_tree().physics_frame
	var nama_prop: Array = []
	for pr in spawner_jumlah.get_property_list():
		nama_prop.append(str(pr.get("name", "")))
	_semak(not nama_prop.has("min_divider") and not nama_prop.has("max_divider"),
		"min_divider/max_divider tiada lagi dalam MobSpawner")
	_semak(int(spawner_jumlah.get("min_mobs")) == 1 and int(spawner_jumlah.get("max_mobs")) == 3,
		"nilai lalai min_mobs=1, max_mobs=3")
	spawner_jumlah.set("min_mobs", 5)
	spawner_jumlah.set("max_mobs", 7)
	spawner_jumlah.set("target_count", 6)
	spawner_jumlah.set("spawn_radius", 1000.0)
	spawner_jumlah.set("spawn_radius", 40.0)
	_semak(int(spawner_jumlah.get("min_mobs")) == 5 and int(spawner_jumlah.get("max_mobs")) == 7
			and int(spawner_jumlah.get("target_count")) == 6,
		"ubah spawn_radius tidak ubah min_mobs/max_mobs/target_count")
	spawner_jumlah.set("min_mobs", 9)
	spawner_jumlah.set("max_mobs", 4)
	_semak(int(spawner_jumlah.get("min_mobs")) <= int(spawner_jumlah.get("max_mobs")),
		"semakan min_mobs > max_mobs membetulkan julat (%d..%d)" % [
			int(spawner_jumlah.get("min_mobs")), int(spawner_jumlah.get("max_mobs"))])
	spawner_jumlah.queue_free()

	# Undian target_count ikut min_mobs..max_mobs (5..7), bukan spawn_radius.
	seed(424242)
	var undian: Array = []
	var semua_dalam_julat: bool = true
	for i in 40:
		var sp_undi: Area2D = MOB_SPAWNER.instantiate()
		sp_undi.set("spawner_id", "UjiUndi%d" % i)
		sp_undi.set("min_mobs", 5)
		sp_undi.set("max_mobs", 7)
		sp_undi.set("spawn_radius", 50.0 + float(i))
		add_child(sp_undi)
		await get_tree().process_frame
		await get_tree().process_frame
		var tc: int = int(sp_undi.get("target_count"))
		undian.append(tc)
		if tc < 5 or tc > 7:
			semua_dalam_julat = false
		sp_undi.queue_free()
	await _tunggu(60)
	_semak(semua_dalam_julat and undian.has(5) and undian.has(7),
		"target_count diundi antara min_mobs=5 dan max_mobs=7 (%s)" % str(undian))

	# --- 9) Scene: semua spawner lain kekal jumlah asal 1..3; Aqua spawner1 = 5..5, spawner2 = 10..12, spawner3 = 5..7 ---
	_semak_jumlah_scene(AQUA_SCENE.get_state(), {
		"HuskLurkerSpawner1": [5, 5],
		"HuskLurkerSpawner2": [10, 12],
		"HuskLurkerSpawner3": [5, 7],
	}, "TheAquaHusk")
	var aqua_contoh: Node = AQUA_SCENE.instantiate()
	var jangka_titik := {"HuskLurkerSpawner1": 10, "HuskLurkerSpawner2": 12, "HuskLurkerSpawner3": 7}
	for nama in jangka_titik:
		var sp_titik := aqua_contoh.get_node_or_null(nama)
		var bilangan_titik: int = 0
		var skrip_titik_ok: bool = false
		if sp_titik != null:
			for anak_titik in sp_titik.get_children():
				if anak_titik is Marker2D:
					bilangan_titik += 1
			var skrip = sp_titik.get_script()
			var laluan: String = str(skrip.resource_path) if skrip != null else ""
			skrip_titik_ok = laluan.ends_with("/HuskSpawnerTitik.gd") and not laluan.ends_with("/MobSpawner.gd")
		_semak(sp_titik != null and skrip_titik_ok and bilangan_titik == int(jangka_titik[nama]),
			"TheAquaHusk/%s guna HuskSpawnerTitik.gd dengan %d Marker2D" % [nama, int(jangka_titik[nama])])
	aqua_contoh.free()
	_semak_jumlah_scene(LEVEL_SCENE.get_state(), {
		"MobSpawner": [1, 3],
		"MobSpawner2": [1, 3],
		"MobSpawner3": [1, 3],
		"MobSpawner4": [1, 3],
		"MobSpawner5": [1, 3],
	}, "level_3")

	# target_count ikut julat baharu TheAquaHusk: 5..5 sentiasa 5; 10..12 dalam julat.
	seed(515151)
	var undian_aqua: Array = []
	var aqua_julat_ok: bool = true
	for i in 30:
		var sp_a: Area2D = MOB_SPAWNER.instantiate()
		sp_a.set("spawner_id", "UjiAquaA%d" % i)
		sp_a.set("min_mobs", 5 if i < 15 else 10)
		sp_a.set("max_mobs", 5 if i < 15 else 12)
		sp_a.set("spawn_radius", 60.0 + float(i))
		add_child(sp_a)
		await get_tree().process_frame
		await get_tree().process_frame
		var tca: int = int(sp_a.get("target_count"))
		if i < 15:
			if tca != 5:
				aqua_julat_ok = false
		else:
			undian_aqua.append(tca)
			if tca < 10 or tca > 12:
				aqua_julat_ok = false
		sp_a.queue_free()
	await _tunggu(60)
	_semak(aqua_julat_ok and undian_aqua.has(10) and undian_aqua.has(12),
		"target_count TheAquaHusk: 5..5 sentiasa 5; 10..12 dalam julat (%s)" % str(undian_aqua))

	# --- 10) Respawn masih ikut respawn_time ---
	var pusat_respawn := Vector2(-22000.0, -22000.0)
	var spawner_respawn: Area2D = _buat_spawner(HUSK, pusat_respawn,
		Rect2(-22140.0, -22140.0, 280.0, 280.0))
	spawner_respawn.set("min_mobs", 1)
	spawner_respawn.set("max_mobs", 1)
	spawner_respawn.set("respawn_time", 0.8)
	spawner_respawn.set("target_count", 1)
	await get_tree().physics_frame
	spawner_respawn.call("spawn_mob")
	var anak_respawn: Array = spawner_respawn.get_node("Container").get_children()
	_semak(anak_respawn.size() == 1, "respawn: husk mula di-spawn")
	var id_respawn: int = (anak_respawn[0] as Node).get_instance_id() if not anak_respawn.is_empty() else 0
	if not anak_respawn.is_empty():
		(anak_respawn[0] as Node).queue_free()
	await get_tree().physics_frame
	await _tunggu(250)
	_semak(int(spawner_respawn.get_node("Container").get_child_count()) == 0,
		"respawn belum berlaku sebelum respawn_time (0.8 saat)")
	var ada_baru: bool = false
	var akhir_respawn := Time.get_ticks_msec() + 2000
	while Time.get_ticks_msec() < akhir_respawn and not ada_baru:
		for c in spawner_respawn.get_node("Container").get_children():
			if is_instance_valid(c) and (c as Node).get_instance_id() != id_respawn:
				ada_baru = true
		if not ada_baru:
			await get_tree().process_frame
	_semak(ada_baru, "respawn berlaku selepas respawn_time")

	for nod in [spawner, spawner_perabot, spawner_spacing, spawner_leba, spawner_respawn, dummy]:
		if is_instance_valid(nod):
			nod.queue_free()
	await _tunggu(120)

	_semak(lulus, "semua ujian spawn bijak lulus")
	print("LULUS=%s" % str(lulus))
	get_tree().quit(0 if lulus else 1)
