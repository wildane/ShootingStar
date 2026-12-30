extends Node2D

## Ujian regresi despawn mayat + respawn husk TheAquaHusk:
## - MayatHusk masa_despawn 60s; semua mayat lain 300s; MayatMob lalai 0.
## - SP: MayatHusk hilang selepas 60s; ikan/lebah/semut hilang selepas 300s.
## - Server MP: _mayat_telah_luput guna 60s untuk Husk dan 300s untuk mayat lain.
## - Spawner husk kira husk hidup sahaja; mayat tidak menghalang respawn.
## - Mayat husk hilang (harvest/despawn) mencetuskan spawn serta-merta.
## - Titik husk yang mati tidak dipilih dalam cooldown 60s.
## - respawn_time spawner husk TheAquaHusk = 120s.

const MAYAT_HUSK := preload("res://scene/Mob/MayatHusk.tscn")
const MAYAT_GALAXY := preload("res://scene/Mob/MayatGalaxyFish.tscn")
const MAYAT_LEBAH := preload("res://scene/Mob/Lebah/MayatLebah.tscn")
const MAYAT_SEMUT := preload("res://scene/biome/koloni_ant/MayatSemut.tscn")
const HUSK := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")
const AQUA_SCENE := preload("res://scene/Area/TheAquaHusk/TheAquaHusk.tscn")
const SKRIP_TITIK := "res://scene/Area/TheAquaHusk/HuskSpawnerTitik.gd"
const MAYAT_LAIN_300 := [
	"res://scene/Mob/MayatGalaxyFish.tscn",
	"res://scene/Mob/MayatPiranha.tscn",
	"res://scene/Mob/MayatPutterFish.tscn",
	"res://scene/biome/koloni_ant/MayatSemut.tscn",
	"res://scene/Mob/Lebah/MayatLebah.tscn",
	"res://scene/Mob/Lebah/MayatLebahMagma.tscn",
	"res://scene/Mob/Lebah/MayatLebahNila.tscn",
	"res://scene/Mob/Lebah/MayatLebahPekerja.tscn",
	"res://scene/Mob/Lebah/MayatLebahPekerjaNila.tscn",
	"res://scene/Mob/Lebah/MayatLebahPekerjaMagma.tscn",
	"res://scene/Mob/Lebah/MayatLebahPengawal.tscn",
	"res://scene/Mob/Lebah/MayatLebahPengawalNila.tscn",
	"res://scene/Mob/Lebah/MayatLebahPengawalMagma.tscn",
	"res://scene/Mob/Lebah/MayatLebahRatu.tscn",
	"res://scene/Mob/Lebah/MayatLebahRatuNila.tscn",
	"res://scene/Mob/Lebah/MayatLebahRatuMagma.tscn",
]

var lulus: bool = true
var _kaunter: int = 0


class DropKira extends Node2D:
	func trigger_drop(_banyak: int = 1) -> void:
		pass


func _ready() -> void:
	if get_tree().current_scene == null:
		get_tree().current_scene = self
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame


func _sudah_hilang(nod) -> bool:
	return nod == null or not is_instance_valid(nod) or (nod as Node).is_queued_for_deletion() \
		or not (nod as Node).is_inside_tree()


func _buat_spawner(titik: Array, respawn: float) -> Area2D:
	var sp := Area2D.new()
	sp.set_script(load(SKRIP_TITIK))
	_kaunter += 1
	sp.name = "UjiDespawn%d" % _kaunter
	sp.set("mob_scene", HUSK)
	sp.set("respawn_time", respawn)
	sp.set("min_mobs", 1)
	sp.set("max_mobs", 3)
	sp.set("is_loaded_from_save", true)
	sp.set("spawner_id", "UjiDespawn%d" % _kaunter)
	var container := Node.new()
	container.name = "Container"
	sp.add_child(container)
	for i in titik.size():
		var m := Marker2D.new()
		m.name = "TitikSpawn_%d" % (i + 1)
		m.position = titik[i]
		sp.add_child(m)
	return sp


func _markers(sp: Node) -> Array:
	var hasil: Array = []
	for anak in sp.get_children():
		if anak is Marker2D:
			hasil.append(anak)
	return hasil


func _indeks_marker(pos: Vector2, markers: Array) -> int:
	for i in markers.size():
		if pos.distance_to((markers[i] as Marker2D).global_position) <= 1.0:
			return i
	return -1


func _buat_mayat_sp(scene: PackedScene, pos: Vector2) -> Node2D:
	var m: Node2D = scene.instantiate()
	m.set("masa_muncul", 0.0)
	m.set_process(false)
	add_child(m)
	m.global_position = pos
	return m


func _tambah_mayat_ke_container(scene: PackedScene, container: Node, pos: Vector2,
		proses: bool = false) -> Node2D:
	var m: Node2D = scene.instantiate()
	m.set("masa_muncul", 0.0)
	m.set_process(proses)
	container.add_child(m)
	m.global_position = pos
	return m


func _tunggu_ada_hidup(sp: Node, ms: int) -> Node:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		for anak in sp.get_node("Container").get_children():
			if is_instance_valid(anak) and not anak.is_queued_for_deletion():
				if anak is MayatMob or anak.is_in_group("Mayat"):
					continue
				if not anak.has_meta("titik_spawn"):
					continue
				var mati = anak.get("sedang_mati")
				if mati != null and bool(mati):
					continue
				return anak
		await get_tree().process_frame
	return null


func _bersihkan_spawner(sp: Node) -> void:
	sp.queue_free()
	await _tunggu(120)


func _jalan() -> void:
	NetworkManager.aktif = false
	NetworkManager.is_ready = false
	NetworkManager.mod_server = false
	NetworkManager.user_id = ""

	# --- 1) Nilai export dan scene ---
	var asas: Area2D = load("res://scene/Mob/MayatMob.gd").new()
	_semak(is_equal_approx(float(asas.get("masa_despawn")), 0.0),
		"MayatMob lalai masa_despawn = 0 (tiada despawn)")
	asas.free()
	var husk_contoh: Node2D = MAYAT_HUSK.instantiate()
	_semak(is_equal_approx(float(husk_contoh.get("masa_despawn")), 60.0),
		"MayatHusk masa_despawn = 60 saat")
	husk_contoh.free()
	var semua_300: bool = true
	for laluan in MAYAT_LAIN_300:
		var sen: PackedScene = load(laluan)
		if sen == null:
			semua_300 = false
			continue
		var m: Node2D = sen.instantiate()
		if not is_equal_approx(float(m.get("masa_despawn")), 300.0):
			semua_300 = false
		m.free()
	_semak(semua_300 and MAYAT_LAIN_300.size() == 16,
		"semua 16 mayat lain (ikan/lebah/semut/piranha/putter) masa_despawn = 300 saat")

	var aqua: Node2D = AQUA_SCENE.instantiate()
	var husk_respawn_ok: bool = true
	for nama in ["HuskLurkerSpawner1", "HuskLurkerSpawner2", "HuskLurkerSpawner3"]:
		var sp := aqua.get_node_or_null(nama)
		if sp == null or not is_equal_approx(float(sp.get("respawn_time")), 120.0):
			husk_respawn_ok = false
	_semak(husk_respawn_ok, "semua 3 spawner husk TheAquaHusk respawn_time = 120 saat")
	var bos := aqua.get_node_or_null("AquaHuskMiniBoss")
	var konsol := aqua.get_node_or_null("BrokenWallConsoleSpawner1")
	_semak(bos != null and is_equal_approx(float(bos.get("respawn_time")), 30.0)
			and konsol != null and is_equal_approx(float(konsol.get("respawn_time")), 30.0),
		"spawner bukan husk (boss 30s, konsol 30s) tidak berubah")
	aqua.free()

	# --- 2) SP: husk despawn 60s; ikan/lebah/semut despawn 300s ---
	var m_husk := _buat_mayat_sp(MAYAT_HUSK, Vector2(100.0, 100.0))
	m_husk.call("_process", 59.0)
	_semak(is_instance_valid(m_husk) and not m_husk.is_queued_for_deletion(),
		"SP: MayatHusk masih ada pada 59 saat")
	m_husk.call("_process", 1.2)
	_semak(m_husk.is_queued_for_deletion(), "SP: MayatHusk despawn selepas 60 saat")
	await _tunggu(80)
	_semak(_sudah_hilang(m_husk), "SP: MayatHusk hilang dari pokok selepas despawn")

	for item in [[MAYAT_GALAXY, "Ikan Galaxy"], [MAYAT_LEBAH, "Lebah"], [MAYAT_SEMUT, "Semut"]]:
		var m := _buat_mayat_sp(item[0] as PackedScene,
			Vector2(200.0 + float(_kaunter) * 20.0, 100.0))
		m.call("_process", 299.0)
		_semak(is_instance_valid(m) and not m.is_queued_for_deletion(),
			"SP: mayat %s masih ada pada 299 saat" % str(item[1]))
		m.call("_process", 2.0)
		_semak(m.is_queued_for_deletion(),
			"SP: mayat %s despawn selepas 300 saat" % str(item[1]))
		await _tunggu(80)
		_semak(_sudah_hilang(m), "SP: mayat %s hilang dari pokok" % str(item[1]))

	# --- 3) Server MP: 60s Husk sahaja, 300s mayat lain ---
	var pelayan = load("res://server/server_ikan_mayat.gd").new()
	var sekarang := Time.get_ticks_msec() / 1000.0
	var srv_husk := MAYAT_HUSK.instantiate()
	srv_husk.set_meta("masa_mula_server", sekarang - 59.5)
	_semak(not bool(pelayan.call("_mayat_telah_luput", srv_husk)),
		"MP server: MayatHusk belum luput pada 59.5 saat")
	srv_husk.set_meta("masa_mula_server", sekarang - 60.5)
	_semak(bool(pelayan.call("_mayat_telah_luput", srv_husk)),
		"MP server: MayatHusk luput pada 60.5 saat")
	srv_husk.free()
	for sen_srv in [MAYAT_GALAXY, MAYAT_LEBAH, MAYAT_SEMUT]:
		var srv_lain: Node2D = sen_srv.instantiate()
		srv_lain.set_meta("masa_mula_server", sekarang - 60.5)
		var luput_awal: bool = bool(pelayan.call("_mayat_telah_luput", srv_lain))
		srv_lain.set_meta("masa_mula_server", sekarang - 299.5)
		var luput_299: bool = bool(pelayan.call("_mayat_telah_luput", srv_lain))
		srv_lain.set_meta("masa_mula_server", sekarang - 300.5)
		var luput_300: bool = bool(pelayan.call("_mayat_telah_luput", srv_lain))
		_semak(not luput_awal and not luput_299 and luput_300,
			"MP server: %s guna 300 saat (60.5=%s, 299.5=%s, 300.5=%s)" % [
				str(srv_lain.name), str(luput_awal), str(luput_299), str(luput_300)])
		srv_lain.free()
	pelayan.free()

	# --- 4) Spawner kira husk hidup sahaja + respawn walaupun mayat ada ---
	var sp1 := _buat_spawner([Vector2(0.0, 0.0), Vector2(100.0, 0.0), Vector2(200.0, 0.0)], 0.4)
	sp1.position = Vector2(-40000.0, -40000.0)
	add_child(sp1)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var m1 := _markers(sp1)
	var c1: Node = sp1.get_node("Container")
	sp1.set("target_count", 1)
	sp1.call("spawn_mob")
	await get_tree().physics_frame
	var husk1 = await _tunggu_ada_hidup(sp1, 100)
	var idx1: int = -1
	if husk1 != null:
		idx1 = int((husk1 as Node).get_meta("titik_spawn", -1))
	_semak(husk1 != null and idx1 >= 0, "spawner: husk mula spawn pada Marker2D")
	if husk1 != null:
		(husk1 as Node).queue_free()
	await get_tree().physics_frame
	# Mayat husk berada dalam container yang sama; ia bukan husk hidup.
	var mayat1 := _tambah_mayat_ke_container(MAYAT_HUSK, c1,
		(m1[idx1] as Marker2D).global_position if idx1 >= 0 else sp1.global_position)
	await get_tree().physics_frame
	_semak(int(sp1.call("_bil_mob_hidup")) == 0
			and c1.get_child_count() >= 1,
		"spawner: mayat tidak dikira sebagai husk hidup")
	await _tunggu(220)
	var hidup_awal = await _tunggu_ada_hidup(sp1, 1)
	_semak(hidup_awal == null, "spawner: belum respawn sebelum respawn_time")
	var husk_baru = await _tunggu_ada_hidup(sp1, 1500)
	var idx_baru: int = int((husk_baru as Node).get_meta("titik_spawn", -1)) if husk_baru != null else -1
	_semak(husk_baru != null and idx_baru >= 0 and idx_baru != idx1,
		"spawner: husk respawn walaupun mayat masih ada, di titik lain (lama=%d baru=%d)" % [idx1, idx_baru])
	_semak(is_instance_valid(mayat1) and mayat1.is_inside_tree(),
		"spawner: mayat lama masih ada semasa husk baru spawn")
	await _bersihkan_spawner(sp1)

	# --- 5) Cooldown titik 60s: titik dengan mayat baru tidak dipilih ---
	var sp2 := _buat_spawner([Vector2(0.0, 0.0), Vector2(100.0, 0.0)], 120.0)
	sp2.position = Vector2(-42000.0, -40000.0)
	add_child(sp2)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var m2 := _markers(sp2)
	var c2: Node = sp2.get_node("Container")
	sp2.set("target_count", 1)
	sp2.call("spawn_mob")
	await get_tree().physics_frame
	var husk2 = await _tunggu_ada_hidup(sp2, 100)
	var idx2: int = int((husk2 as Node).get_meta("titik_spawn", -1)) if husk2 != null else -1
	if husk2 != null:
		(husk2 as Node).queue_free()
	await get_tree().physics_frame
	if idx2 >= 0:
		_tambah_mayat_ke_container(MAYAT_HUSK, c2, (m2[idx2] as Marker2D).global_position)
	await get_tree().physics_frame
	var peta_const: Dictionary = load(SKRIP_TITIK).get_script_constant_map()
	_semak(is_equal_approx(float(peta_const.get("MASA_COOLDOWN_TITIK", 0.0)), 60.0),
		"spawner: MASA_COOLDOWN_TITIK = 60 saat")
	_semak(idx2 >= 0 and bool(sp2.call("_dalam_cooldown", idx2)),
		"spawner: titik husk yang mati berada dalam cooldown 60s")
	var titik_lain_ok: bool = idx2 >= 0
	for _i in 20:
		var pos_pilih: Vector2 = sp2.call("cari_posisi_spawn")
		if not pos_pilih.is_finite() or _indeks_marker(pos_pilih, m2) == idx2:
			titik_lain_ok = false
	_semak(titik_lain_ok,
		"spawner: titik dengan mayat baru tidak dipilih dalam 60s; titik lain dipilih")
	if idx2 >= 0:
		var cd: Dictionary = sp2.get("_cooldown_titik")
		cd[idx2] = Time.get_ticks_msec() / 1000.0 - 0.1
		_semak(not bool(sp2.call("_dalam_cooldown", idx2)),
			"spawner: cooldown titik tamat selepas 60s (simulasi masa)")
	await _bersihkan_spawner(sp2)

	# --- 6) Mayat hilang (harvest habis) -> spawn serta-merta walau respawn 120s ---
	var sp3 := _buat_spawner([Vector2(0.0, 0.0), Vector2(100.0, 0.0), Vector2(200.0, 0.0)], 120.0)
	sp3.position = Vector2(-44000.0, -40000.0)
	add_child(sp3)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var m3 := _markers(sp3)
	var c3: Node = sp3.get_node("Container")
	sp3.set("target_count", 1)
	sp3.call("spawn_mob")
	await get_tree().physics_frame
	var husk3 = await _tunggu_ada_hidup(sp3, 100)
	var idx3: int = int((husk3 as Node).get_meta("titik_spawn", -1)) if husk3 != null else -1
	if husk3 != null:
		(husk3 as Node).queue_free()
	await get_tree().physics_frame
	var mayat3 := _tambah_mayat_ke_container(MAYAT_HUSK, c3,
		(m3[idx3] as Marker2D).global_position if idx3 >= 0 else sp3.global_position)
	var drop_lama := mayat3.get_node_or_null("DropComponent")
	if drop_lama != null:
		mayat3.remove_child(drop_lama)
		drop_lama.queue_free()
	var drop_kira := DropKira.new()
	drop_kira.name = "DropComponent"
	mayat3.add_child(drop_kira)
	await get_tree().physics_frame
	for _i in 3:
		mayat3.call("harvest")
	_semak(_sudah_hilang(mayat3), "spawner: mayat husk habis di-harvest")
	var husk3_baru = await _tunggu_ada_hidup(sp3, 1000)
	var idx3_baru: int = int((husk3_baru as Node).get_meta("titik_spawn", -1)) if husk3_baru != null else -1
	_semak(husk3_baru != null and idx3_baru >= 0 and idx3_baru != idx3,
		"spawner: husk spawn serta-merta bila mayat hilang (respawn_time 120s belum tamat)")
	await _bersihkan_spawner(sp3)

	# --- 7) Mayat despawn sendiri -> spawner semak dan spawn ---
	var sp4 := _buat_spawner([Vector2(0.0, 0.0), Vector2(100.0, 0.0)], 120.0)
	sp4.position = Vector2(-46000.0, -40000.0)
	add_child(sp4)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var m4 := _markers(sp4)
	var c4: Node = sp4.get_node("Container")
	sp4.set("target_count", 1)
	sp4.call("spawn_mob")
	await get_tree().physics_frame
	var husk4 = await _tunggu_ada_hidup(sp4, 100)
	var idx4: int = int((husk4 as Node).get_meta("titik_spawn", -1)) if husk4 != null else -1
	if husk4 != null:
		(husk4 as Node).queue_free()
	await get_tree().physics_frame
	var mayat4 := _tambah_mayat_ke_container(MAYAT_HUSK, c4,
		(m4[idx4] as Marker2D).global_position if idx4 >= 0 else sp4.global_position, true)
	mayat4.set("masa_despawn", 0.25)
	await _tunggu(500)
	var mayat4_hilang: bool = _sudah_hilang(mayat4)
	var husk4_baru = await _tunggu_ada_hidup(sp4, 1000)
	_semak(mayat4_hilang and husk4_baru != null,
		"spawner: husk spawn selepas mayat despawn sendiri")
	await _bersihkan_spawner(sp4)

	print("LULUS=%s" % str(lulus))
	get_tree().quit(0 if lulus else 1)
