extends Node2D

## Ujian HuskSpawnerTitik (spawner husk titik tetap TheAquaHusk):
## - Jumlah Marker2D: Spawner1=10, Spawner2=12, Spawner3=7; skrip sendiri.
## - Spawner1 = 5..5 (garisan merah atas), Spawner2 = 10..12 (dua garisan
##   kuning tengah), Spawner3 = 5..7 (garisan oren bawah).
## - Mob spawn tepat pada posisi Marker2D, tanpa ulang; semua titik sah.
## - Undian target_count 5..5, 10..12 dan 5..7.
## - Respawn ikut respawn_time dan kembali ke Marker2D.
## - Titik tidak sah (dalam dinding) dilangkau; tiada spawn paksa.
## - Save/load mengekalkan target_count dan posisi mob.

const AQUA_SCENE := preload("res://scene/Area/TheAquaHusk/TheAquaHusk.tscn")
const HUSK := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")
const SKRIP_TITIK := "res://scene/Area/TheAquaHusk/HuskSpawnerTitik.gd"
const JANGKA_TITIK := {
	"HuskLurkerSpawner1": 10,
	"HuskLurkerSpawner2": 12,
	"HuskLurkerSpawner3": 7,
}
var POLY_LOKAL := {
	"HuskLurkerSpawner1": PackedVector2Array([
		Vector2(-350.0, 0.0), Vector2(260.0, 0.0),
		Vector2(260.0, 230.0), Vector2(-350.0, 230.0)]),
	"HuskLurkerSpawner2": PackedVector2Array([
		Vector2(-135.0, -160.0), Vector2(140.0, -160.0),
		Vector2(140.0, 320.0), Vector2(-135.0, 320.0)]),
	"HuskLurkerSpawner3": PackedVector2Array([
		Vector2(-300.0, -165.0), Vector2(265.0, -165.0),
		Vector2(265.0, 90.0), Vector2(-300.0, 90.0)]),
}
const JANGKA_MAKS := {
	"HuskLurkerSpawner1": 5,
	"HuskLurkerSpawner2": 12,
	"HuskLurkerSpawner3": 7,
}
const JANGKA_JULAT := {
	"HuskLurkerSpawner1": [5, 5],
	"HuskLurkerSpawner2": [10, 12],
	"HuskLurkerSpawner3": [5, 7],
}

var lulus: bool = true
var _kaunter_spawner: int = 0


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


func _markers(sp: Node) -> Array:
	var hasil: Array = []
	for anak in sp.get_children():
		if anak is Marker2D:
			hasil.append(anak)
	return hasil


func _buat_spawner_titik(titik: Array, minv: int, maxv: int,
		loaded: bool = true, respawn: float = 25.0) -> Area2D:
	var sp := Area2D.new()
	sp.set_script(load(SKRIP_TITIK))
	_kaunter_spawner += 1
	sp.name = "UjiTitik%d" % _kaunter_spawner
	sp.set("mob_scene", HUSK)
	sp.set("respawn_time", respawn)
	sp.set("min_mobs", minv)
	sp.set("max_mobs", maxv)
	sp.set("is_loaded_from_save", loaded)
	sp.set("spawner_id", "UjiTitik%d" % _kaunter_spawner)
	var container := Node.new()
	container.name = "Container"
	sp.add_child(container)
	for i in titik.size():
		var m := Marker2D.new()
		m.name = "TitikSpawn_%d" % (i + 1)
		m.position = titik[i]
		sp.add_child(m)
	return sp


func _buat_bulat(pos: Vector2, radius: float, lapisan: int = 2) -> StaticBody2D:
	var badan := StaticBody2D.new()
	badan.collision_layer = lapisan
	badan.collision_mask = 0
	var bentuk := CollisionShape2D.new()
	var bulat := CircleShape2D.new()
	bulat.radius = radius
	bentuk.shape = bulat
	badan.add_child(bentuk)
	add_child(badan)
	badan.global_position = pos
	return badan


func _pada_mana_marker(pos: Vector2, markers: Array) -> int:
	for i in markers.size():
		if pos.distance_to((markers[i] as Marker2D).global_position) <= 0.1:
			return i
	return -1


func _buat_spawner_undi(minv: int, maxv: int) -> Area2D:
	var sp := Area2D.new()
	sp.set_script(load(SKRIP_TITIK))
	_kaunter_spawner += 1
	sp.name = "UjiUndi%d" % _kaunter_spawner
	sp.set("min_mobs", minv)
	sp.set("max_mobs", maxv)
	sp.set("spawner_id", "UjiUndi%d" % _kaunter_spawner)
	var container := Node.new()
	container.name = "Container"
	sp.add_child(container)
	return sp


func _jalan() -> void:
	if get_tree().current_scene == null:
		get_tree().current_scene = self
	seed(20261226)

	# --- 1) Scene: bilangan marker, nama, skrip dan kedudukan awal ---
	var aqua_contoh: Node = AQUA_SCENE.instantiate()
	for nama in JANGKA_TITIK:
		var sp := aqua_contoh.get_node_or_null(nama)
		var skrip_ok: bool = false
		var marker: Array = []
		var nama_ok: bool = true
		var dalam_ok: bool = true
		var jarak_ok: bool = true
		var julat_ok: bool = false
		if sp != null:
			var skrip = sp.get_script()
			var laluan: String = str(skrip.resource_path) if skrip != null else ""
			skrip_ok = laluan.ends_with("/HuskSpawnerTitik.gd") and not laluan.ends_with("/MobSpawner.gd")
			julat_ok = int(sp.get("min_mobs")) == int(JANGKA_JULAT[nama][0]) \
				and int(sp.get("max_mobs")) == int(JANGKA_JULAT[nama][1])
			marker = _markers(sp)
			for i in marker.size():
				var m: Marker2D = marker[i]
				if not str(m.name).begins_with("TitikSpawn_"):
					nama_ok = false
				if not Geometry2D.is_point_in_polygon(m.position, POLY_LOKAL[nama]):
					dalam_ok = false
				for j in range(i + 1, marker.size()):
					if m.position.distance_to((marker[j] as Marker2D).position) < 50.0:
						jarak_ok = false
		_semak(sp != null and skrip_ok,
			"%s guna HuskSpawnerTitik.gd (bukan MobSpawner.gd)" % nama)
		_semak(julat_ok,
			"%s min_mobs/max_mobs = %d..%d" % [nama, int(JANGKA_JULAT[nama][0]), int(JANGKA_JULAT[nama][1])])
		_semak(marker.size() == int(JANGKA_TITIK[nama]) and nama_ok,
			"%s ada %d titik Marker2D bernama TitikSpawn_*" % [nama, int(JANGKA_TITIK[nama])])
		_semak(dalam_ok and jarak_ok,
			"%s: semua titik dalam zon garisan spawn dan tidak bertindih" % nama)
	aqua_contoh.free()

	# --- 2) Mob spawn tepat pada Marker2D, tanpa ulang ---
	var aqua: Node2D = AQUA_SCENE.instantiate()
	for nama in JANGKA_TITIK:
		var sp := aqua.get_node_or_null(nama)
		if sp != null:
			sp.set("is_loaded_from_save", true)
	aqua.position = Vector2(-312.0, -992.0)
	add_child(aqua)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var semua_titik_sah: bool = true
	var jumlah_titik: int = 0
	for nama in JANGKA_TITIK:
		var sp_sah := aqua.get_node_or_null(nama) as Node2D
		if sp_sah == null:
			semua_titik_sah = false
			continue
		for m in _markers(sp_sah):
			jumlah_titik += 1
			if not bool(sp_sah.call("posisi_sah_untuk_mob", (m as Marker2D).global_position)):
				semua_titik_sah = false
	_semak(semua_titik_sah and jumlah_titik == 29,
		"semua %d titik Marker2D sah (tidak dalam dinding/pintu/terlalu rapat)" % jumlah_titik)
	for nama in JANGKA_TITIK:
		var sp := aqua.get_node(nama) as Node2D
		var marker: Array = _markers(sp)
		var jangka: int = int(JANGKA_MAKS[nama])
		sp.set("target_count", jangka)
		for _i in jangka:
			sp.call("spawn_mob")
		var anak: Array = sp.get_node("Container").get_children()
		var indeks_dipakai: Dictionary = {}
		var semua_marker: bool = anak.size() == jangka
		for a in anak:
			var pos: Vector2 = (a as Node2D).global_position
			var idx: int = _pada_mana_marker(pos, marker)
			if idx < 0 or indeks_dipakai.has(idx):
				semua_marker = false
			indeks_dipakai[idx] = true
		_semak(anak.size() == jangka and semua_marker and indeks_dipakai.size() == jangka,
			"%s spawn %d husk tepat pada %d Marker2D tanpa ulang" % [nama, jangka, marker.size()])
	aqua.queue_free()
	await _tunggu(120)

	# --- 3) Titik tidak sah (dalam dinding) dilangkau; tiada spawn paksa ---
	var sp_dinding: Area2D = _buat_spawner_titik([Vector2(0.0, 0.0), Vector2(120.0, 0.0)], 1, 1)
	sp_dinding.position = Vector2(-25000.0, -25000.0)
	add_child(sp_dinding)
	var dinding1 := _buat_bulat(sp_dinding.global_position, 25.0, 2)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var marker_dinding: Array = _markers(sp_dinding)
	_semak(not bool(sp_dinding.call("posisi_sah_untuk_mob", sp_dinding.global_position))
			and bool(sp_dinding.call("posisi_sah_untuk_mob",
				(marker_dinding[1] as Marker2D).global_position)),
		"posisi_sah_untuk_mob tolak titik dinding dan terima titik bebas")
	sp_dinding.set("target_count", 1)
	sp_dinding.call("spawn_mob")
	var anak_dinding: Array = sp_dinding.get_node("Container").get_children()
	var pos_dinding: Vector2 = (anak_dinding[0] as Node2D).global_position \
		if not anak_dinding.is_empty() else Vector2.INF
	_semak(anak_dinding.size() == 1 and pos_dinding.distance_to(
			(marker_dinding[1] as Marker2D).global_position) <= 0.01,
		"titik dalam dinding dilangkau; husk spawn di titik sah lain")
	sp_dinding.queue_free()
	dinding1.queue_free()
	await _tunggu(80)

	var sp_penuh: Area2D = _buat_spawner_titik([Vector2(0.0, 0.0)], 1, 1)
	sp_penuh.position = Vector2(-27000.0, -27000.0)
	add_child(sp_penuh)
	var dinding2 := _buat_bulat(sp_penuh.global_position, 25.0, 2)
	await get_tree().physics_frame
	await get_tree().physics_frame
	sp_penuh.set("target_count", 1)
	sp_penuh.call("spawn_mob")
	_semak(int(sp_penuh.get_node("Container").get_child_count()) == 0,
		"semua titik dalam dinding: tiada spawn paksa")
	await _tunggu(2200)
	_semak(int(sp_penuh.get_node("Container").get_child_count()) == 0,
		"semua titik dalam dinding: cubaan semula 2 saat masih tiada spawn")
	sp_penuh.queue_free()
	dinding2.queue_free()
	await _tunggu(80)

	var sp_pemain: Area2D = _buat_spawner_titik([Vector2(0.0, 0.0)], 1, 1)
	sp_pemain.position = Vector2(-29000.0, -29000.0)
	add_child(sp_pemain)
	var pemain_dekat := Node2D.new()
	pemain_dekat.add_to_group("Player")
	add_child(pemain_dekat)
	pemain_dekat.global_position = sp_pemain.global_position
	await get_tree().physics_frame
	_semak(not bool(sp_pemain.call("posisi_sah_untuk_mob", sp_pemain.global_position)),
		"titik terlalu dekat pemain ditolak")
	pemain_dekat.queue_free()
	sp_pemain.queue_free()
	await _tunggu(80)

	# --- 4) Undian target_count ikut min_mobs..max_mobs ---
	seed(246810)
	var semua_5_5: bool = true
	for i in 15:
		var sp_u := _buat_spawner_undi(5, 5)
		add_child(sp_u)
		await get_tree().process_frame
		await get_tree().process_frame
		if int(sp_u.get("target_count")) != 5:
			semua_5_5 = false
		sp_u.queue_free()
		await get_tree().process_frame
	_semak(semua_5_5, "undian 5..5 sentiasa target_count 5")

	var undi_10_12: Array = []
	var ok_10_12: bool = true
	for i in 40:
		var sp_u := _buat_spawner_undi(10, 12)
		add_child(sp_u)
		await get_tree().process_frame
		await get_tree().process_frame
		var tc: int = int(sp_u.get("target_count"))
		undi_10_12.append(tc)
		if tc < 10 or tc > 12:
			ok_10_12 = false
		sp_u.queue_free()
		await get_tree().process_frame
	_semak(ok_10_12 and undi_10_12.has(10) and undi_10_12.has(12),
		"undian 10..12 dalam julat (%s)" % str(undi_10_12))

	var undi_5_7: Array = []
	var ok_5_7: bool = true
	for i in 40:
		var sp_u := _buat_spawner_undi(5, 7)
		add_child(sp_u)
		await get_tree().process_frame
		await get_tree().process_frame
		var tc: int = int(sp_u.get("target_count"))
		undi_5_7.append(tc)
		if tc < 5 or tc > 7:
			ok_5_7 = false
		sp_u.queue_free()
		await get_tree().process_frame
	_semak(ok_5_7 and undi_5_7.has(5) and undi_5_7.has(7),
		"undian 5..7 dalam julat (%s)" % str(undi_5_7))

	# --- 5) Respawn ikut respawn_time dan kembali ke Marker2D ---
	var sp_respawn: Area2D = _buat_spawner_titik(
		[Vector2(0.0, 0.0), Vector2(100.0, 0.0)], 1, 1, true, 0.8)
	sp_respawn.position = Vector2(-30000.0, -30000.0)
	add_child(sp_respawn)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var marker_respawn: Array = _markers(sp_respawn)
	var container_respawn: Node = sp_respawn.get_node("Container")
	sp_respawn.set("target_count", 1)
	sp_respawn.call("spawn_mob")
	var anak_respawn: Array = container_respawn.get_children()
	_semak(anak_respawn.size() == 1 and _pada_mana_marker(
			(anak_respawn[0] as Node2D).global_position, marker_respawn) >= 0,
		"respawn: husk mula spawn pada Marker2D")
	if not anak_respawn.is_empty():
		(anak_respawn[0] as Node).queue_free()
	await get_tree().physics_frame
	await _tunggu(250)
	_semak(container_respawn.get_child_count() == 0,
		"respawn belum berlaku sebelum respawn_time (0.8 saat)")
	var ada_baru: bool = false
	var akhir := Time.get_ticks_msec() + 2000
	while Time.get_ticks_msec() < akhir and not ada_baru:
		for c in container_respawn.get_children():
			if is_instance_valid(c) and not (c as Node).is_queued_for_deletion():
				ada_baru = true
		if not ada_baru:
			await get_tree().process_frame
	var pos_baru := Vector2.INF
	for c in container_respawn.get_children():
		if is_instance_valid(c) and not (c as Node).is_queued_for_deletion():
			pos_baru = (c as Node2D).global_position
			break
	_semak(ada_baru and pos_baru.is_finite()
			and _pada_mana_marker(pos_baru, marker_respawn) >= 0,
		"respawn selepas respawn_time kembali ke Marker2D (ada=%s pos=%s)" % [str(ada_baru), str(pos_baru)])
	sp_respawn.queue_free()
	await _tunggu(80)

	# --- 6) Save/load: target_count dan posisi mob dikekalkan ---
	var sp_src: Area2D = _buat_spawner_titik([Vector2(0.0, 0.0), Vector2(100.0, 0.0)], 2, 2)
	sp_src.position = Vector2(-32000.0, -32000.0)
	add_child(sp_src)
	await get_tree().physics_frame
	await get_tree().physics_frame
	sp_src.set("target_count", 2)
	sp_src.call("spawn_mob")
	sp_src.call("spawn_mob")
	var pos_src: Array = []
	for c in (sp_src.get_node("Container") as Node).get_children():
		pos_src.append((c as Node2D).global_position)
	var data: Dictionary = sp_src.call("dapatkan_data_save")
	_semak(int(data.get("target_count", -1)) == 2 and (data.get("mob_positions", []) as Array).size() == 2,
		"save: target_count 2 dan 2 posisi mob disimpan")
	sp_src.queue_free()
	await _tunggu(120)

	var sp_dst: Area2D = _buat_spawner_titik([Vector2(0.0, 0.0), Vector2(100.0, 0.0)], 2, 2)
	sp_dst.position = Vector2(-32000.0, -32000.0)
	add_child(sp_dst)
	await get_tree().physics_frame
	sp_dst.call("muat_data_save", data)
	await get_tree().physics_frame
	var anak_dst: Array = (sp_dst.get_node("Container") as Node).get_children()
	var pos_dst: Array = []
	for c in anak_dst:
		pos_dst.append((c as Node2D).global_position)
	var pos_sama: bool = pos_dst.size() == pos_src.size()
	if pos_sama:
		for i in pos_src.size():
			if (pos_src[i] as Vector2).distance_to(pos_dst[i]) > 0.1:
				pos_sama = false
	_semak(anak_dst.size() == 2 and int(sp_dst.get("target_count")) == 2 and pos_sama,
		"load: 2 mob dimuat pada posisi sama dan target_count 2 (anak=%d tc=%d src=%s dst=%s)" % [
			anak_dst.size(), int(sp_dst.get("target_count")), str(pos_src), str(pos_dst)])
	sp_dst.queue_free()
	await _tunggu(80)

	print("LULUS=%s" % str(lulus))
	get_tree().quit(0 if lulus else 1)
