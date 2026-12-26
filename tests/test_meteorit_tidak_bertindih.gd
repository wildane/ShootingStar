extends Node2D

## Ujian regresi meteorit tidak bertindih:
## - Spawner guna spawn_radius 100 (1..4 meteorit) dan 300 (5..12 meteorit)
##   seperti level_3. Semua meteorit yang di-spawn mesti berjarak pusat sekurang-
##   kurangnya JARAK_MIN_METEORIT (60 px), termasuk antara spawner berdekatan.
## - Beberapa seed rawak: tiada pasangan meteorit bertindih.
## - Spawn tambahan bila ruang penuh: tidak menindih meteorit sedia ada.
## - Muat save lama yang meteoritnya bertindih: meteorit dipindahkan ke titik
##   bebas dan kekal tidak bertindih.

const METEORITE_SPAWNER := preload("res://scene/meteorite/MeteoriteSpawner.tscn")
const SPAWNER_SCRIPT := preload("res://scene/meteorite/_meteorite_spawner.gd")
const JARAK_MIN := SPAWNER_SCRIPT.JARAK_MIN_METEORIT

const SPAWNER_LEVEL := [
	[Vector2(672.0, 488.0), 100.0],
	[Vector2(728.0, -768.0), 300.0],
	[Vector2(-112.0, 208.0), 100.0],
	[Vector2(144.0, 488.0), 100.0],
	[Vector2(408.0, 320.0), 100.0],
	[Vector2(144.0, -16.0), 100.0],
	[Vector2(336.0, 112.0), 100.0],
]

var lulus: bool = true


func _ready() -> void:
	if get_tree().current_scene == null:
		get_tree().current_scene = self
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu_proses(n: int = 2) -> void:
	for _i in n:
		await get_tree().process_frame


func _buat_spawner(ibu: Node, pos: Vector2, radius: float, loaded: bool = false) -> Area2D:
	var sp: Area2D = METEORITE_SPAWNER.instantiate()
	sp.set("spawn_radius", radius)
	sp.set("is_loaded_from_save", loaded)
	sp.position = pos
	ibu.add_child(sp)
	return sp


func _meteorit_dalam(ibu: Node) -> Array:
	var hasil: Array = []
	for sp in ibu.get_children():
		if not sp.has_node("Container"):
			continue
		for m in sp.get_node("Container").get_children():
			if m is Node2D and is_instance_valid(m) and not m.is_queued_for_deletion():
				hasil.append(m)
	return hasil


func _jarak_min_semua(senarai: Array) -> float:
	var minimum := INF
	for i in senarai.size():
		var a: Node2D = senarai[i] as Node2D
		for j in range(i + 1, senarai.size()):
			var b: Node2D = senarai[j] as Node2D
			minimum = minf(minimum, a.global_position.distance_to(b.global_position))
	return minimum


func _semua_bertindih(senarai: Array, jarak: float) -> bool:
	for i in senarai.size():
		var a: Node2D = senarai[i] as Node2D
		if not is_instance_valid(a) or a.is_queued_for_deletion():
			continue
		for j in range(i + 1, senarai.size()):
			var b: Node2D = senarai[j] as Node2D
			if not is_instance_valid(b) or b.is_queued_for_deletion():
				continue
			if a.global_position.distance_to(b.global_position) < jarak - 0.01:
				return true
	return false


func _kosongkan(ibu: Node) -> void:
	for anak in ibu.get_children():
		anak.queue_free()
	await _tunggu_proses(2)


func _jalan() -> void:
	NetworkManager.aktif = false
	seed(20261226)

	# --- 1) Semua spawner level_3 bersama: tiada meteorit bertindih ---
	var ibu := Node2D.new()
	ibu.name = "SpawnerUji"
	add_child(ibu)
	for data in SPAWNER_LEVEL:
		_buat_spawner(ibu, data[0] as Vector2, float(data[1]))
	await _tunggu_proses(4)
	var semua := _meteorit_dalam(ibu)
	var jarak_min := _jarak_min_semua(semua)
	_semak(semua.size() >= 20 and semua.size() <= 36,
		"level: semua spawner spawn meteorit (%d)" % semua.size())
	_semak(semua.size() >= 2 and jarak_min >= JARAK_MIN - 0.01,
		"level: tiada meteorit bertindih antara semua spawner (jarak min %.2f px, had %.1f)"
		% [jarak_min, JARAK_MIN])
	var dalam_radius := true
	for sp in ibu.get_children():
		var pos_sp: Vector2 = (sp as Node2D).global_position
		var radius: float = float(sp.get("spawn_radius"))
		for m in sp.get_node("Container").get_children():
			if not is_instance_valid(m) or (m as Node).is_queued_for_deletion():
				continue
			if (m as Node2D).global_position.distance_to(pos_sp) > radius + 1.0:
				dalam_radius = false
	_semak(dalam_radius, "level: semua meteorit kekal dalam radius spawner")
	await _kosongkan(ibu)

	# --- 2) Beberapa seed rawak, spawner radius 100 (1..4 meteorit) ---
	var semua_seed_ok: bool = true
	var bilangan_min := 99
	var bilangan_maks := 0
	var seed_gagal := -1
	for s in 10:
		seed(1000 + s)
		var satu := Node2D.new()
		add_child(satu)
		var sp := _buat_spawner(satu, Vector2(2000.0 + s * 700.0, 2000.0), 100.0)
		await _tunggu_proses(3)
		var senarai := _meteorit_dalam(satu)
		bilangan_min = mini(bilangan_min, senarai.size())
		bilangan_maks = maxi(bilangan_maks, senarai.size())
		var sp_ok: bool = senarai.size() >= 1 and senarai.size() <= 4 \
			and int(sp.get("target_count")) == senarai.size() \
			and not _semua_bertindih(senarai, JARAK_MIN)
		if not sp_ok:
			semua_seed_ok = false
			if seed_gagal < 0:
				seed_gagal = s
		await _kosongkan(satu)
	_semak(semua_seed_ok,
		"seed rawak: semua 10 seed tiada meteorit bertindih (%d..%d meteorit)" % [bilangan_min, bilangan_maks])
	if not semua_seed_ok:
		print("  seed gagal pertama: ", seed_gagal + 1000)

	# --- 3) Spawn tambahan tidak menindih meteorit sedia ada ---
	seed(555)
	var ibu2 := Node2D.new()
	add_child(ibu2)
	var sp2 := _buat_spawner(ibu2, Vector2(-2000.0, 2000.0), 100.0)
	await _tunggu_proses(3)
	for _i in 12:
		sp2.call("spawn_meteorite_at_random")
	var senarai2 := _meteorit_dalam(ibu2)
	_semak(senarai2.size() >= 1 and not _semua_bertindih(senarai2, JARAK_MIN),
		"spawn tambahan: tiada meteorit bertindih (%d meteorit, jarak min %.2f px)"
		% [senarai2.size(), _jarak_min_semua(senarai2)])
	await _kosongkan(ibu2)

	# --- 4) Muat save lama yang bertindih: dipindah ke titik bebas ---
	var ibu3 := Node2D.new()
	add_child(ibu3)
	var sp3 := _buat_spawner(ibu3, Vector2(0.0, 8000.0), 100.0, true)
	await _tunggu_proses(2)
	sp3.call("muat_data_save", {
		"target_count": 2,
		"mob_positions": [
			{"x": 0.0, "y": 8000.0},
			{"x": 5.0, "y": 8000.0},
		],
	})
	await _tunggu_proses(2)
	var senarai3 := _meteorit_dalam(ibu3)
	var jarak_save := _jarak_min_semua(senarai3)
	_semak(senarai3.size() == 2 and jarak_save >= JARAK_MIN - 0.01,
		"muat save: meteorit bertindih dipindah, jarak min %.2f px" % jarak_save)
	await _kosongkan(ibu3)

	_semak(lulus, "semua ujian meteorit tidak bertindih lulus")
	await get_tree().process_frame
	print("LULUS=%s" % str(lulus))
	get_tree().quit(0 if lulus else 1)
