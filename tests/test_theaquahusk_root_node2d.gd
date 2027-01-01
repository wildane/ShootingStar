extends Node2D

## Ujian regresi root TheAquaHusk ialah Node2D:
## - Root Node2D, bukan StaticBody2D; StaticBody2D2 + CollisionPolygon2D kekal.
## - Dinding masih pejal untuk mask pemain dan kapal (154).
## - Husk masih melekat dan kekal pegun pada dinding TheAquaHusk sebenar.
## - Spawner dan boss kekal pada posisi dunia yang sama; spawner respawn tepat
##   pada Marker2D dan boss respawn di titik asal dunia yang sama.
## - Scene dimuat tanpa ralat.

const AQUA_SCENE := preload("res://scene/Area/TheAquaHusk/TheAquaHusk.tscn")
const HUSK := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")
const OFFSET_DUNIA := Vector2(-312.0, -992.0)
## Mask pemain ID 1 (dalam TheAquaHusk): 154 + bit layer kawasan 32 = 186.
## Pemain ID 0 (bumbung/luar) mask 154 tidak termasuk layer dinding dalam (32).
const MASK_PEMAIN_KAPAL := 186
const MASK_PEMAIN_LUAR := 154
const LAYER_DINDING_DALAM := 32
const POSISI_DUNIA_DIJANGKA := {
	"HuskLurkerSpawner1": Vector2(0.0, -1307.5),
	"HuskLurkerSpawner2": Vector2(-35.0, -895.0),
	"HuskLurkerSpawner3": Vector2(-10.0, -380.0),
	"AquaHuskMiniBoss": Vector2(-40.0, -1200.0),
}

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu_syarat(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())


func _dinding_kena(badan: CollisionObject2D, titik_dunia: Vector2, mask: int) -> bool:
	var params := PhysicsShapeQueryParameters2D.new()
	var bulat := CircleShape2D.new()
	bulat.radius = 6.0
	params.shape = bulat
	params.transform = Transform2D(0.0, titik_dunia)
	params.collision_mask = mask
	params.collide_with_areas = false
	params.collide_with_bodies = true
	var hits: Array = get_world_2d().direct_space_state.intersect_shape(params, 16)
	for h in hits:
		if h.get("collider") == badan:
			return true
	return false


func _buat_pemain_jauh() -> CharacterBody2D:
	var pemain := CharacterBody2D.new()
	pemain.name = "PemainUjiJauh"
	pemain.add_to_group("Player")
	pemain.collision_layer = 1
	pemain.collision_mask = 0
	pemain.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var bentuk := CollisionShape2D.new()
	var kapsul := CapsuleShape2D.new()
	kapsul.radius = 6.0
	kapsul.height = 18.0
	bentuk.shape = kapsul
	pemain.add_child(bentuk)
	add_child(pemain)
	pemain.global_position = Vector2(3000.0, 3000.0)
	pemain.set_physics_process(false)
	return pemain


func _jalan() -> void:
	var aqua: Node2D = AQUA_SCENE.instantiate() as Node2D
	_semak(aqua != null and aqua is Node2D and not (aqua is StaticBody2D),
		"root TheAquaHusk ialah Node2D, bukan StaticBody2D")

	var sprite := aqua.get_node_or_null("Sprite2D") as Sprite2D
	var badan := aqua.get_node_or_null("StaticBody2D2") as StaticBody2D
	var poly := aqua.get_node_or_null("StaticBody2D2/CollisionPolygon2D") as CollisionPolygon2D
	_semak(sprite != null, "Sprite2D kekal dalam TheAquaHusk")
	_semak(badan != null and poly != null and poly.polygon.size() >= 3,
		"StaticBody2D2 + CollisionPolygon2D kekal (%d bucu)" % (
			poly.polygon.size() if poly != null else 0))
	_semak(badan != null and badan.collision_layer == LAYER_DINDING_DALAM and badan.collision_mask == 65665,
		"StaticBody2D2 kekal collision_layer=32 (layer 6 kawasan dalam), collision_mask=65665")

	var spawners: Array = []
	for nama in ["HuskLurkerSpawner1", "HuskLurkerSpawner2", "HuskLurkerSpawner3"]:
		var sp := aqua.get_node_or_null(nama)
		_semak(sp != null and sp is Node2D, "%s kekal dalam TheAquaHusk" % nama)
		if sp != null:
			sp.set("is_loaded_from_save", true)
			spawners.append(sp)
	var boss := aqua.get_node_or_null("AquaHuskMiniBoss") as Node2D
	_semak(boss != null, "AquaHuskMiniBoss kekal dalam TheAquaHusk")
	if boss != null:
		boss.set("respawn_time", 1.0)

	aqua.position = OFFSET_DUNIA
	add_child(aqua)
	await get_tree().physics_frame
	await get_tree().physics_frame

	# 1) Posisi dunia spawner dan boss kekal.
	var posisi_ok: bool = true
	for nama in POSISI_DUNIA_DIJANGKA:
		var nod := aqua.get_node_or_null(nama) as Node2D
		var dijangka: Vector2 = POSISI_DUNIA_DIJANGKA[nama]
		if nod == null or nod.global_position.distance_to(dijangka) > 0.01:
			posisi_ok = false
		_semak(nod != null and nod.global_position.distance_to(dijangka) <= 0.01,
			"%s posisi dunia kekal (%.1f, %.1f)" % [nama, dijangka.x, dijangka.y])
	_semak(posisi_ok, "semua spawner dan boss kekal pada posisi dunia lama")

	# 2) Dinding dalam hanya pejal untuk pemain ID 1 (dalam kawasan).
	# Pemain ID 0 (bumbung/luar) boleh lalu tanpa tersekat.
	var titik_dalam := OFFSET_DUNIA + Vector2(-36.0, 560.0)
	_semak(badan != null and _dinding_kena(badan, titik_dalam, MASK_PEMAIN_KAPAL),
		"dinding TheAquaHusk pejal untuk player ID 1 (mask 186)")
	_semak(badan != null and not _dinding_kena(badan, titik_dalam, MASK_PEMAIN_LUAR),
		"dinding dalam tidak menyekat pemain ID 0 (mask 154)")

	# 3) Husk dalam TheAquaHusk (ID 1) masih melekat dan kekal pegun pada
	# dinding TheAquaHusk sebenar. Husk dijadikan anak aqua supaya tergolong
	# ID 1 (kawasan dalam); mob luar ID 0 dihalang penghalang bumbung.
	var pemain := _buat_pemain_jauh()
	var husk: CharacterBody2D = HUSK.instantiate() as CharacterBody2D
	aqua.add_child(husk)
	husk.global_position = OFFSET_DUNIA + Vector2(-90.0, 560.0)
	husk.zona_batas = Rect2(-9000.0, -9000.0, 18000.0, 18000.0)
	husk.pintu_masuk = Vector2(0.0, 99999.0)
	husk.jarak_pintu = 1.0
	husk.max_radius = 99999.0
	husk.detection_radius = 0.0
	husk.jarak_tembak = -1.0
	var muka_dinding: float = OFFSET_DUNIA.x - 64.0
	var melekat: bool = await _tunggu_syarat(6000, func():
		return is_instance_valid(husk) and bool(husk.get("melekat_dinding")))
	_semak(melekat, "husk melekat pada dinding TheAquaHusk sebenar")
	var pos_mula: Vector2 = husk.global_position
	var jarak_muka: float = absf(husk.global_position.x - muka_dinding)
	_semak(melekat and jarak_muka >= 6.0 and jarak_muka <= 16.0,
		"husk melekat pada permukaan dinding TheAquaHusk (jarak pusat %.2f px)" % jarak_muka)
	for i in 100:
		await get_tree().physics_frame
	var jarak_jalar: float = pos_mula.distance_to(husk.global_position)
	var masih_lekat: bool = bool(husk.get("melekat_dinding"))
	var jarak_muka_akhir: float = absf(husk.global_position.x - muka_dinding)
	_semak(masih_lekat and jarak_muka_akhir <= 16.0 and jarak_jalar <= 0.5,
		"husk masih pegun pada dinding TheAquaHusk (gerak %.2f px)" % jarak_jalar)
	husk.queue_free()
	pemain.queue_free()
	await get_tree().physics_frame

	# 4) Spawner respawn husk tepat pada Marker2D dalam kawasan dunia.
	var sp_uji := spawners[0] as Node2D
	sp_uji.set("respawn_time", 1.0)
	# Ujian respawn manual: tetapkan sasaran 1 supaya spawner menjadualkan semula.
	sp_uji.set("target_count", 1)
	var container := sp_uji.get_node("Container")
	var marker_uji: Array = []
	for m in sp_uji.get_children():
		if m is Marker2D:
			marker_uji.append(m)
	var pada_marker := func(pos: Vector2) -> bool:
		for m in marker_uji:
			if pos.distance_to((m as Marker2D).global_position) <= 0.1:
				return true
		return false
	sp_uji.call("spawn_mob")
	await get_tree().physics_frame
	var anak_awal: Array = container.get_children()
	var pos_awal_spawn := Vector2.INF
	var id_lama: int = 0
	if not anak_awal.is_empty() and anak_awal[0] is Node2D:
		pos_awal_spawn = (anak_awal[0] as Node2D).global_position
		id_lama = (anak_awal[0] as Node).get_instance_id()
	_semak(pos_awal_spawn.is_finite() and bool(pada_marker.call(pos_awal_spawn)),
		"spawner spawn husk tepat pada Marker2D TheAquaHusk")
	if id_lama != 0:
		for c in container.get_children():
			if is_instance_valid(c):
				c.queue_free()
	var ada_respawn: bool = await _tunggu_syarat(6000, func():
		for c in container.get_children():
			if is_instance_valid(c) and c is Node2D and c.get_instance_id() != id_lama:
				return true
		return false)
	var pos_respawn := Vector2.INF
	for c in container.get_children():
		if is_instance_valid(c) and c is Node2D and c.get_instance_id() != id_lama:
			pos_respawn = (c as Node2D).global_position
			break
	_semak(ada_respawn and pos_respawn.is_finite() and bool(pada_marker.call(pos_respawn)),
		"spawner respawn husk tepat pada Marker2D")

	# 5) Boss respawn pada titik asal dunia yang sama.
	if boss != null:
		await get_tree().process_frame
		var pos_awal_boss: Vector2 = boss.global_position
		var titik_asal: Vector2 = boss.get("titik_asal")
		_semak(titik_asal.distance_to(POSISI_DUNIA_DIJANGKA["AquaHuskMiniBoss"]) <= 0.01,
			"boss titik asal = posisi dunia lama (%.1f, %.1f)" % [titik_asal.x, titik_asal.y])
		boss.set_physics_process(false)
		boss.call("_mati")
		var hidup_semula: bool = await _tunggu_syarat(6000, func():
			return not bool(boss.get("sedang_mati")))
		_semak(hidup_semula and boss.global_position.distance_to(pos_awal_boss) <= 0.01,
			"boss respawn di posisi dunia sama (%.1f, %.1f)" % [
				boss.global_position.x, boss.global_position.y])

	aqua.queue_free()
	await get_tree().create_timer(0.1).timeout
	print("HASIL: " + ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)
