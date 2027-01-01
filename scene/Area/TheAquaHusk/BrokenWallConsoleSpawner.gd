@tool
extends Node2D

## Spawner BrokenWallConsole TheAquaHusk berasaskan titik dinding Marker2D.
## Tiga spawner (section 1/2/3) berkongsi skrip ini; setiap satu ada
## spawner_id unik (untuk save/state MP) dan had 3-5 konsol aktif sendiri.
## id_konsol diambil daripada kaunter kongsi supaya unik merentas spawner.
##
## Satu sistem yang sama untuk SP dan server MP:
## - SP: spawner tempatan spawn/respawn konsol dan konsol guna harvest tempatan.
## - Server MP: spawner yang sama memilik spawn/respawn; pelayan hantar state
##   konsol dalam snapshot dunia dan klien cermin state itu.
## - Klien MP tidak spawn/respawn konsol sendiri.

const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")

signal konsol_dispawn(konsol: Node)
signal konsol_dibuang(konsol: Node)

@export_group("Spawner Settings")
@export var konsol_scene: PackedScene
## Masa (saat) sebelum konsol yang habis muncul semula, macam respawn meteor.
@export var respawn_time: float = 30.0:
	set(value):
		respawn_time = maxf(value, 0.01)
		if is_node_ready() and respawn_timer != null:
			respawn_timer.wait_time = respawn_time
@export var spawner_id: String = ""

@export_group("Bilangan Konsol")
@export_range(1, 100, 1) var min_konsol: int = 3:
	set(value):
		min_konsol = clampi(value, 1, 100)
		if max_konsol < min_konsol:
			max_konsol = min_konsol

@export_range(1, 100, 1) var max_konsol: int = 5:
	set(value):
		max_konsol = clampi(value, 1, 100)
		if min_konsol > max_konsol:
			min_konsol = max_konsol

var target_count: int = 0
var is_loaded_from_save: bool = false
## Kaunter id_konsol global (proses yang sama) supaya id unik merentas semua
## spawner section; klien MP cermin konsol ikut id ini.
static var _id_global_seterusnya: int = 1
## Titik yang baru ditinggalkan konsol habis: dielak semasa respawn jika ada
## titik bebas lain supaya konsol muncul semula di dinding lain.
var _titik_habis: Dictionary = {}
## Tempoh animasi letupan terakhir sebelum nod konsol habis dibuang.
const MASA_BUANG_KONSOL: float = 0.45

@onready var container: Node = $Container
@onready var respawn_timer: Timer = $Timer


func _ready() -> void:
	add_to_group("BrokenWallConsoleSpawner")
	min_konsol = clampi(min_konsol, 1, 100)
	max_konsol = clampi(max_konsol, min_konsol, 100)
	if Engine.is_editor_hint():
		return
	if spawner_id == "" or spawner_id == "BrokenWallConsoleSpawner":
		spawner_id = str(name)
	if respawn_timer != null:
		respawn_timer.one_shot = true
		respawn_timer.wait_time = respawn_time
		if not respawn_timer.timeout.is_connected(_on_timer_timeout):
			respawn_timer.timeout.connect(_on_timer_timeout)
	# Klien MP: konsol diurus server; MultiplayerWorld cermin state snapshot.
	if NetworkManager.aktif and not NetworkManager.mod_server:
		return
	if is_loaded_from_save:
		return
	if container == null or konsol_scene == null:
		return
	target_count = randi_range(min_konsol, max_konsol)
	for i in range(target_count):
		spawn_konsol()


func _titik_spawn() -> Array[Marker2D]:
	var hasil: Array[Marker2D] = []
	for anak in get_children():
		if anak is Marker2D:
			hasil.append(anak as Marker2D)
	return hasil


func _indeks_dipakai() -> Dictionary:
	var dipakai: Dictionary = {}
	if container == null:
		return dipakai
	for anak in container.get_children():
		if not is_instance_valid(anak) or anak.is_queued_for_deletion():
			continue
		# Konsol habis menunggu dibuang; titiknya boleh dipakai semula.
		if anak.get("habis") != null and bool(anak.get("habis")):
			continue
		if anak.has_meta("titik_spawn"):
			dipakai[int(anak.get_meta("titik_spawn"))] = true
	return dipakai


## Senarai konsol aktif (belum habis) dalam container spawner.
func senarai_konsol_aktif() -> Array:
	var hasil: Array = []
	if container == null:
		return hasil
	for anak in container.get_children():
		if not is_instance_valid(anak) or anak.is_queued_for_deletion():
			continue
		if anak.get("habis") != null and bool(anak.get("habis")):
			continue
		hasil.append(anak)
	return hasil


func _bilangan_aktif() -> int:
	return senarai_konsol_aktif().size()


func _bersih_habis_pada_titik(indeks: int) -> void:
	if container == null:
		return
	for anak in container.get_children():
		if not is_instance_valid(anak) or anak.is_queued_for_deletion():
			continue
		if not anak.has_meta("titik_spawn") or int(anak.get_meta("titik_spawn")) != indeks:
			continue
		if anak.get("habis") != null and bool(anak.get("habis")):
			anak.queue_free()


## Pilih titik dinding bebas secara rawak tanpa ulang. Pulangkan -1 bila penuh.
## `elak` ialah titik yang baru ditinggalkan konsol habis; dielak jika ada
## pilihan bebas lain.
func _pilih_indeks_bebas(elak: Dictionary = {}) -> int:
	var titik: Array[Marker2D] = _titik_spawn()
	if titik.is_empty():
		return -1
	var dipakai: Dictionary = _indeks_dipakai()
	var calon: Array = []
	for i in titik.size():
		if not dipakai.has(i):
			calon.append(i)
	if calon.is_empty():
		return -1
	if calon.size() > 1 and not elak.is_empty():
		var calon_lain: Array = []
		for i in calon:
			if not elak.has(int(i)):
				calon_lain.append(i)
		if not calon_lain.is_empty():
			calon = calon_lain
	# Kocok supaya pilihan rawak tanpa ulang.
	for i in range(calon.size() - 1, 0, -1):
		var j: int = randi_range(0, i)
		var sem: int = int(calon[i])
		calon[i] = calon[j]
		calon[j] = sem
	return int(calon[0])


## Spawn satu konsol pada titik dinding bebas secara rawak. Pulangkan nod atau null.
func spawn_konsol() -> Node:
	if container == null or konsol_scene == null:
		return null
	var indeks: int = _pilih_indeks_bebas(_titik_habis)
	if indeks < 0:
		return null
	var titik: Array[Marker2D] = _titik_spawn()
	if indeks >= titik.size():
		return null
	var marker: Marker2D = titik[indeks]
	_titik_habis.erase(indeks)
	_bersih_habis_pada_titik(indeks)
	var konsol = konsol_scene.instantiate()
	if konsol == null:
		return null
	if konsol.get("id_konsol") != null:
		konsol.set("id_konsol", _id_global_seterusnya)
		_id_global_seterusnya += 1
	if "id_lapisan_kawasan" in konsol:
		konsol.set("id_lapisan_kawasan", LapisanRef.ID_AQUA)
	konsol.set_meta("titik_spawn", indeks)
	container.add_child(konsol)
	if konsol is Node2D:
		var nod2d := konsol as Node2D
		nod2d.global_position = marker.global_position
		nod2d.global_rotation = marker.global_rotation
	if konsol.has_signal("konsol_habis") and not konsol.konsol_habis.is_connected(_on_konsol_habis):
		konsol.konsol_habis.connect(_on_konsol_habis.bind(konsol))
	if konsol.has_method("_kemas_kini_cahaya"):
		konsol.call("_kemas_kini_cahaya")
	emit_signal("konsol_dispawn", konsol)
	return konsol


func _on_konsol_habis(konsol: Node) -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if konsol != null and konsol.has_meta("konsol_habis_dijadual"):
		return
	if konsol != null:
		konsol.set_meta("konsol_habis_dijadual", true)
		if konsol.has_meta("titik_spawn"):
			_titik_habis[int(konsol.get_meta("titik_spawn"))] = true
	_buang_konsol_lewat(konsol)
	_mulakan_timer_respawn()


func _buang_konsol_lewat(konsol: Node) -> void:
	if is_inside_tree():
		await get_tree().create_timer(MASA_BUANG_KONSOL).timeout
	if not is_inside_tree():
		return
	if is_instance_valid(konsol) and not konsol.is_queued_for_deletion():
		konsol.queue_free()
		emit_signal("konsol_dibuang", konsol)


func _mulakan_timer_respawn() -> void:
	if respawn_timer == null:
		return
	if _bilangan_aktif() >= target_count:
		return
	if respawn_timer.is_stopped():
		respawn_timer.start(maxf(respawn_time, 0.01))


func _on_timer_timeout() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if _bilangan_aktif() < target_count:
		spawn_konsol()
	if _bilangan_aktif() < target_count:
		_mulakan_timer_respawn()


## State konsol untuk snapshot dunia server MP. Klien cermin state ini dan
## tidak menjalankan spawn/respawn sendiri.
func dapatkan_state_server() -> Array:
	var hasil: Array = []
	if container == null:
		return hasil
	for anak in container.get_children():
		if not (anak is Node2D) or not is_instance_valid(anak) or anak.is_queued_for_deletion():
			continue
		var id_k := 0
		if anak.get("id_konsol") != null:
			id_k = int(anak.get("id_konsol"))
		if id_k <= 0:
			continue
		var baki := 5
		if anak.get("baki_ketukan") != null:
			baki = int(anak.get("baki_ketukan"))
		var habis := false
		if anak.get("habis") != null:
			habis = bool(anak.get("habis"))
		var nod2d := anak as Node2D
		hasil.append({
			"id": id_k,
			"x": nod2d.global_position.x,
			"y": nod2d.global_position.y,
			"rot": nod2d.global_rotation,
			"baki": baki,
			"habis": habis,
			"lapisan": LapisanRef.id_dari_nod(anak),
		})
	return hasil
