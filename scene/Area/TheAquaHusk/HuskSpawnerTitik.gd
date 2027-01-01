@tool
extends Area2D

const AnimasiMasukRef := preload("res://scene/kesan/AnimasiMasuk.gd")
const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")

## Spawner husk berasaskan titik tetap Marker2D.
## Hanya mengurus titik Marker2D, min_mobs/max_mobs, respawn_time, mob_scene
## dan spawner_id untuk save/load. Tiada spawn dalam editor.

@export_group("Spawner Settings")
@export var mob_scene: PackedScene
@export var respawn_time: float = 300.0
@export var spawner_id: String = "spawner_1"

@export_group("Bilangan Mob")
@export_range(1, 100, 1) var min_mobs: int = 1:
	set(value):
		min_mobs = clampi(value, 1, 100)
		if max_mobs < min_mobs:
			max_mobs = min_mobs

@export_range(1, 300, 1) var max_mobs: int = 3:
	set(value):
		max_mobs = clampi(value, 1, 300)
		if min_mobs > max_mobs:
			min_mobs = max_mobs

const JARAK_SELAMAT_PEMAIN: float = 120.0
const JARAK_MIN_HUSK_PEMAIN: float = 50.0
const MASA_COOLDOWN_TITIK: float = 60.0

var target_count: int = 0
var is_loaded_from_save: bool = false
var jejari_kolider_mob: float = 0.0
var _scene_jejari: PackedScene = null
var _cooldown_titik: Dictionary = {}

@onready var container: Node = $Container

func _ready() -> void:
	min_mobs = clampi(min_mobs, 1, 100)
	max_mobs = clampi(max_mobs, 1, 300)
	if min_mobs > max_mobs:
		max_mobs = min_mobs
	_kemas_jejari_kolider()
	if Engine.is_editor_hint():
		return
	if container != null and not container.child_exiting_tree.is_connected(_on_anak_keluar):
		container.child_exiting_tree.connect(_on_anak_keluar)
	if spawner_id == "" or spawner_id == "spawner_1":
		spawner_id = name
	await get_tree().process_frame
	# Klien multiplayer: musuh diurus oleh server, bukan spawner tempatan.
	if _klien_mp():
		return
	if not is_loaded_from_save:
		target_count = randi_range(min_mobs, max_mobs)
		for i in range(target_count):
			spawn_mob()

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		return
	_semak_mob_mati_cooldown()

func _klien_mp() -> bool:
	return NetworkManager.aktif and not NetworkManager.mod_server

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	for m in _titik_spawn():
		draw_circle(m.position, 8.0, Color(1.0, 0.75, 0.2, 0.18))
		draw_arc(m.position, 8.0, 0.0, TAU, 20, Color(1.0, 0.75, 0.2, 0.9), 1.5)

func _titik_spawn() -> Array[Marker2D]:
	var hasil: Array[Marker2D] = []
	for anak in get_children():
		if anak is Marker2D:
			hasil.append(anak as Marker2D)
	return hasil

func _ialah_mayat(nod: Node) -> bool:
	return nod is MayatMob or nod.is_in_group("Mayat")

func _ialah_mob(nod: Node) -> bool:
	if nod == null or not is_instance_valid(nod):
		return false
	return nod.is_in_group("enemy") or nod.is_in_group("enemies") \
		or nod.is_in_group("mob") \
		or (mob_scene != null and nod.scene_file_path == mob_scene.resource_path)

func _mob_hidup(nod: Node) -> bool:
	if nod == null or not is_instance_valid(nod) or nod.is_queued_for_deletion():
		return false
	if _ialah_mayat(nod) or not _ialah_mob(nod):
		return false
	var mati = nod.get("sedang_mati")
	if mati != null and bool(mati):
		return false
	return true

func _bil_mob_hidup() -> int:
	if container == null:
		return 0
	var jumlah: int = 0
	for anak in container.get_children():
		if _mob_hidup(anak):
			jumlah += 1
	return jumlah

func _masa_sekarang() -> float:
	return Time.get_ticks_msec() / 1000.0

func _rekod_cooldown_titik(nod: Node) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	if not nod.has_meta("titik_spawn"):
		return
	var indeks := int(nod.get_meta("titik_spawn"))
	if indeks < 0:
		return
	_cooldown_titik[indeks] = _masa_sekarang() + MASA_COOLDOWN_TITIK

func _dalam_cooldown(indeks: int) -> bool:
	var sekarang := _masa_sekarang()
	for k in _cooldown_titik.keys():
		if float(_cooldown_titik[k]) <= sekarang:
			_cooldown_titik.erase(k)
	return _cooldown_titik.has(indeks) and float(_cooldown_titik[indeks]) > sekarang

func _semak_mob_mati_cooldown() -> void:
	if _klien_mp() or container == null or not is_inside_tree():
		return
	for anak in container.get_children():
		if not is_instance_valid(anak) or anak.is_queued_for_deletion():
			continue
		if not _ialah_mob(anak) or _ialah_mayat(anak):
			continue
		if anak.has_meta("cooldown_titik_direkod"):
			continue
		var mati = anak.get("sedang_mati")
		if mati == null or not bool(mati):
			continue
		anak.set_meta("cooldown_titik_direkod", true)
		_rekod_cooldown_titik(anak)
		if not anak.has_meta("respawn_dijadual"):
			anak.set_meta("respawn_dijadual", true)
			_jadualkan_respawn()

func _indeks_dipakai() -> Dictionary:
	var dipakai: Dictionary = {}
	for mob in container.get_children():
		if not _mob_hidup(mob):
			continue
		if mob.has_meta("titik_spawn"):
			dipakai[int(mob.get_meta("titik_spawn"))] = true
	return dipakai

func _kemas_jejari_kolider() -> void:
	if mob_scene == _scene_jejari and jejari_kolider_mob > 0.0:
		return
	_scene_jejari = mob_scene
	jejari_kolider_mob = JenisMob.jejari_kolider_scene(mob_scene)

func posisi_sah_untuk_mob(titik: Vector2) -> bool:
	_kemas_jejari_kolider()
	if terlalu_dekat_kumpulan(titik, "Player", JARAK_SELAMAT_PEMAIN):
		return false
	if _ada_pemain_terlalu_dekat(titik, JARAK_MIN_HUSK_PEMAIN):
		return false
	if JenisMob.terlalu_dekat_mob_lain(get_tree(), titik, jejari_kolider_mob):
		return false
	if ZonBinaan.bulatan_kena_zon(get_world_2d(), titik, jejari_kolider_mob):
		return false
	return not bertindih_dinding(titik)

func _ada_pemain_terlalu_dekat(titik: Vector2, jarak_min: float) -> bool:
	if jarak_min <= 0.0:
		return false
	for nod in get_tree().get_nodes_in_group("Player"):
		if nod is Node2D and not nod.is_queued_for_deletion():
			if (nod as Node2D).global_position.distance_to(titik) <= jarak_min:
				return true
	return false

func terlalu_dekat_kumpulan(titik: Vector2, kumpulan: String, jarak_min: float) -> bool:
	if jarak_min <= 0.0:
		return false
	for nod in get_tree().get_nodes_in_group(kumpulan):
		if nod is Node2D and not nod.is_queued_for_deletion():
			if (nod as Node2D).global_position.distance_to(titik) < jarak_min:
				return true
	return false

func bertindih_dinding(titik: Vector2) -> bool:
	_kemas_jejari_kolider()
	# Titik spawn husk dalam berada dalam liputan penghalang bumbung; penghalang
	# itu hanya untuk mob luar (ID 0), jadi abaikan bitnya di sini.
	return JenisMob.bertindih_benda_pejal(get_world_2d(), titik, jejari_kolider_mob,
		LapisanRef.BIT_PENGHALANG_BUMBUNG)

## Pilih titik Marker2D sah secara rawak tanpa ulang untuk mob hidup.
## Pulangkan Vector2.INF kalau tiada titik sah (jangan spawn paksa).
func cari_posisi_spawn() -> Vector2:
	var titik: Array[Marker2D] = _titik_spawn()
	if titik.is_empty():
		return Vector2.INF
	var dipakai: Dictionary = _indeks_dipakai()
	var calon: Array = []
	for i in titik.size():
		if not dipakai.has(i) and not _dalam_cooldown(i):
			calon.append(i)
	# Kocok supaya pilihan rawak tanpa ulang.
	for i in range(calon.size() - 1, 0, -1):
		var j: int = randi_range(0, i)
		var sem: int = int(calon[i])
		calon[i] = calon[j]
		calon[j] = sem
	for indeks in calon:
		var pos: Vector2 = titik[int(indeks)].global_position
		if posisi_sah_untuk_mob(pos):
			return pos
	return Vector2.INF

func _pilih_indeks_titik(posisi: Vector2) -> int:
	var titik: Array[Marker2D] = _titik_spawn()
	for i in titik.size():
		if titik[i].global_position.distance_to(posisi) <= 0.01:
			return i
	return -1

func spawn_mob() -> void:
	if not mob_scene:
		return
	var spawn_pos := cari_posisi_spawn()
	if not spawn_pos.is_finite():
		# Tiada titik sah (dinding/sesak): jangan spawn paksa, cuba lagi.
		_cuba_spawn_semula()
		return
	var mob = mob_scene.instantiate()
	container.add_child(mob)
	mob.global_position = spawn_pos
	AnimasiMasukRef.mainkan(mob, AnimasiMasukRef.jenis_mob(mob))
	var indeks: int = _pilih_indeks_titik(spawn_pos)
	if indeks >= 0:
		mob.set_meta("titik_spawn", indeks)

func _on_anak_keluar(nod: Node) -> void:
	if Engine.is_editor_hint() or _klien_mp():
		return
	if nod == null or not is_instance_valid(nod):
		return
	if nod.has_meta("spawner_abaikan"):
		return
	if not is_inside_tree() or is_queued_for_deletion():
		return
	if _ialah_mayat(nod):
		call_deferred("_semak_dan_spawn_sekarang")
		return
	if not _ialah_mob(nod):
		return
	if not nod.has_meta("cooldown_titik_direkod"):
		nod.set_meta("cooldown_titik_direkod", true)
		_rekod_cooldown_titik(nod)
	if not nod.has_meta("respawn_dijadual"):
		nod.set_meta("respawn_dijadual", true)
		_jadualkan_respawn()

func _jadualkan_respawn() -> void:
	if Engine.is_editor_hint() or _klien_mp():
		return
	if not is_inside_tree() or is_queued_for_deletion():
		return
	var tunggu := maxf(respawn_time, 0.01)
	await get_tree().create_timer(tunggu).timeout
	if not is_inside_tree() or is_queued_for_deletion():
		return
	if _bil_mob_hidup() < target_count:
		spawn_mob()

func _semak_dan_spawn_sekarang() -> void:
	if Engine.is_editor_hint() or _klien_mp():
		return
	if container == null or not is_inside_tree() or is_queued_for_deletion():
		return
	while _bil_mob_hidup() < target_count:
		var sebelum := _bil_mob_hidup()
		spawn_mob()
		if _bil_mob_hidup() <= sebelum:
			break

func _cuba_spawn_semula() -> void:
	if not is_inside_tree():
		return
	await get_tree().create_timer(2.0).timeout
	if is_inside_tree() and _bil_mob_hidup() < target_count:
		spawn_mob()

# --- SAVE/LOAD + KIRAAN MASA OFFLINE MOB ---

func dapatkan_data_save() -> Dictionary:
	var positions: Array = []
	for mob in container.get_children():
		if _mob_hidup(mob) and mob.is_inside_tree():
			positions.append({"x": mob.global_position.x, "y": mob.global_position.y})
	return {
		"target_count": target_count,
		"mob_positions": positions,
		"waktu_simpanan": Time.get_unix_time_from_system()
	}

func muat_data_save(data: Dictionary) -> void:
	is_loaded_from_save = true
	for child in container.get_children():
		if child is Node:
			child.set_meta("spawner_abaikan", true)
			child.queue_free()
	_cooldown_titik.clear()
	var positions = data.get("mob_positions", [])
	if positions.size() > max_mobs:
		print("Spawner [", spawner_id, "]: Mob tersimpan (", positions.size(), ") melebihi had max (", max_mobs, "). Memotong mob lebihan...")
		positions = positions.slice(0, max_mobs)
	target_count = clampi(int(data.get("target_count", 0)), min_mobs, max_mobs)
	var jumlah_hidup = positions.size()
	for pos_dict in positions:
		var global_pos = Vector2(pos_dict.get("x", 0.0), pos_dict.get("y", 0.0))
		if not mob_scene:
			continue
		if not posisi_sah_untuk_mob(global_pos):
			var pos_ganti := cari_posisi_spawn()
			if not pos_ganti.is_finite():
				continue
			global_pos = pos_ganti
		var mob = mob_scene.instantiate()
		container.add_child(mob)
		mob.global_position = global_pos
		var indeks: int = _pilih_indeks_titik(global_pos)
		if indeks >= 0:
			mob.set_meta("titik_spawn", indeks)
	if data.has("waktu_simpanan") and jumlah_hidup < target_count:
		var waktu_sekarang = Time.get_unix_time_from_system()
		var waktu_lepas = data.get("waktu_simpanan", waktu_sekarang)
		var beza_masa_saat = waktu_sekarang - waktu_lepas
		var kuota_respawn = int(beza_masa_saat / max(1.0, respawn_time))
		while _bil_mob_hidup() < target_count and kuota_respawn > 0:
			spawn_mob()
			kuota_respawn -= 1
