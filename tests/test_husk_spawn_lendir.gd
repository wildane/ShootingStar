extends Node2D

## Ujian headless husk spawn dan lendir:
## - Husk hanya spawn dalam kawasan line merah (bilik atas, lorong tengah,
##   bilik bawah); bukan depan pintu atau luar kawasan.
## - Husk spawn banyak tanpa bertindih (jarak minimum) dan tiada spawn bila
##   tiada ruang kosong.
## - Lendir ada collision dengan player dan struktur (tidak tembus), jarak
##   terbang 170 px, dan tidak muncul dalam 50 px dari player.
## - Husk tidak tembak lendir terlalu dekat muka player (>50 px).
## - MP (`-- --mod=mp`): server spawn husk guna MobSpawner yang sama dan klien
##   menerima cermin husk daripada snapshot.

const MOB_SPAWNER := preload("res://scene/Mob/MobSpawner.tscn")
const HUSK := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")
const LENDIR := preload("res://scene/Mob/HuskLurker/Lendir.tscn")
const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")

const DATA_DIR := "/tmp/ss_husk_spawn_mp_test"
const PORT := 8875
const PORT_ENET := 8874
const URL := "ws://127.0.0.1:8875"

class PemainUji extends CharacterBody2D:
	var hp: int = 10
	var kena: int = 0

	func _ready() -> void:
		collision_layer = 1
		collision_mask = 0
		add_to_group("Player")
		var bentuk := CollisionShape2D.new()
		var kapsul := CapsuleShape2D.new()
		kapsul.radius = 4.0
		kapsul.height = 10.0
		bentuk.shape = kapsul
		add_child(bentuk)

	func take_damage(jumlah: float) -> void:
		hp -= int(jumlah)
		kena += 1

var lulus: bool = true
var mp_mode: bool = false
var _pemain: Node2D = null
var _level: Node = null
var _pid: int = -1
var _init: bool = false
var _email: String = ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame


func _tunggu_syarat(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())


func _dalam_kawasan(titik: Vector2, kawasan: Array) -> bool:
	for r in kawasan:
		if r is Rect2 and (r as Rect2).has_point(titik):
			return true
	return false


func _is_lendir(nod: Node) -> bool:
	if nod == null or not is_instance_valid(nod):
		return false
	var skrip = nod.get_script()
	return skrip != null and str(skrip.resource_path).ends_with("/HuskLurker/lendir.gd")


func _bil_lendir() -> int:
	var n: int = 0
	for anak in get_children():
		if _is_lendir(anak):
			n += 1
	return n


func _buang_lendir() -> void:
	for anak in get_children():
		if _is_lendir(anak):
			anak.queue_free()
	await _tunggu(60)


func _buat_dinding(pos: Vector2, saiz: Vector2, lapisan: int = 2) -> StaticBody2D:
	var dinding := StaticBody2D.new()
	dinding.collision_layer = lapisan
	dinding.collision_mask = 0
	var bentuk := CollisionShape2D.new()
	var segi := RectangleShape2D.new()
	segi.size = saiz
	bentuk.shape = segi
	dinding.add_child(bentuk)
	add_child(dinding)
	dinding.global_position = pos
	return dinding


func _semak_konfigurasi_level() -> void:
	var state: SceneState = LEVEL_SCENE.get_state()
	for nama in ["HuskLurkerSpawner1", "HuskLurkerSpawner2", "HuskLurkerSpawner3"]:
		var jumpa: bool = false
		var pintu_bersih: bool = true
		var pos_nod := Vector2.ZERO
		var ada_rect_lama: bool = false
		for i in state.get_node_count():
			if str(state.get_node_name(i)) != nama:
				continue
			var nilai_poly = null
			for p in state.get_node_property_count(i):
				var nama_prop := str(state.get_node_property_name(i, p))
				if nama_prop == "position":
					pos_nod = state.get_node_property_value(i, p) as Vector2
				elif nama_prop == "kawasan_spawn":
					ada_rect_lama = true
				elif nama_prop == "kawasan_polygon":
					nilai_poly = state.get_node_property_value(i, p)
			if nilai_poly is Array and (nilai_poly as Array).size() == 1:
				var poly = (nilai_poly as Array)[0]
				if poly is PackedVector2Array and (poly as PackedVector2Array).size() >= 4:
					var poly_dunia := PackedVector2Array()
					for titik in (poly as PackedVector2Array):
						poly_dunia.append(pos_nod + titik)
					jumpa = true
					for t in [Vector2(141.0, 186.0), Vector2(141.0, 205.0), Vector2(141.0, 223.0)]:
						if Geometry2D.is_point_in_polygon(t, poly_dunia):
							pintu_bersih = false
			break
		_semak(jumpa and pintu_bersih and not ada_rect_lama,
			"%s dalam level_3 guna polygon local kawasan spawn tanpa Rect2 lama dan tanpa pintu masuk" % nama)


func _uji_sp() -> void:
	if get_tree().current_scene == null:
		get_tree().current_scene = self
	seed(20261226)
	_semak_konfigurasi_level()

	# --- 1) Kawasan spawn husk (had line merah) ---
	var spawner: Area2D = MOB_SPAWNER.instantiate()
	spawner.set("is_loaded_from_save", true)
	spawner.set("mob_scene", HUSK)
	spawner.set("spawner_id", "UjiHusk")
	spawner.set("cubaan_spawn", 120)
	spawner.set("jarak_selamat_pemain", 120.0)
	spawner.set("jarak_selamat_mob", 32.0)
	add_child(spawner)
	spawner.global_position = Vector2(-40.0, -700.0)
	await get_tree().physics_frame

	var kawasan: Array = spawner.call("kawasan_spawn_berkesan")
	_semak(kawasan.size() == 3, "spawner husk ada 3 kawasan had (atas, lorong, bawah)")
	_semak(bool(spawner.call("posisi_sah_untuk_mob", Vector2(-40.0, -1300.0))),
		"bilik atas dalam line merah dibenarkan")
	_semak(bool(spawner.call("posisi_sah_untuk_mob", Vector2(-40.0, -1200.0))),
		"leher bilik atas ke lorong dalam line merah dibenarkan")
	_semak(bool(spawner.call("posisi_sah_untuk_mob", Vector2(-40.0, -700.0))),
		"lorong tengah dalam line merah dibenarkan")
	_semak(bool(spawner.call("posisi_sah_untuk_mob", Vector2(-40.0, -380.0))),
		"bilik bawah dalam line merah dibenarkan")
	_semak(not bool(spawner.call("posisi_sah_untuk_mob", Vector2(-40.0, -140.0))),
		"depan pintu masuk tidak dibenarkan")
	_semak(not bool(spawner.call("posisi_sah_untuk_mob", Vector2(-40.0, -1460.0))),
		"pintu atas/luar line merah tidak dibenarkan")
	_semak(not bool(spawner.call("posisi_sah_untuk_mob", Vector2(-250.0, -700.0))),
		"sayap sisi luar line merah tidak dibenarkan")
	_semak(not bool(spawner.call("posisi_sah_untuk_mob", Vector2(350.0, -700.0))),
		"luar base tidak dibenarkan")

	# Husk boleh spawn banyak; semua mesti dalam kawasan dan tak bertindih.
	var sasaran_banyak: int = 18
	for i in 120:
		if int(spawner.get_node("Container").get_child_count()) >= sasaran_banyak:
			break
		spawner.call("spawn_mob")
	var mobs: Array = spawner.get_node("Container").get_children()
	_semak(mobs.size() >= 12,
		"husk boleh spawn banyak dalam kawasan (%d husk)" % mobs.size())
	var semua_dalam: bool = true
	var tiada_tindih: bool = true
	var jarak_min_terkecil: float = INF
	for i in mobs.size():
		var a: Node2D = mobs[i] as Node2D
		if a == null or not _dalam_kawasan(a.global_position, kawasan):
			semua_dalam = false
		for j in range(i + 1, mobs.size()):
			var b: Node2D = mobs[j] as Node2D
			if b == null:
				tiada_tindih = false
				continue
			var d: float = a.global_position.distance_to(b.global_position)
			jarak_min_terkecil = minf(jarak_min_terkecil, d)
			if d < 31.99 or d <= 18.0:
				tiada_tindih = false
	_semak(semua_dalam, "semua husk spawn berada dalam kawasan line merah")
	_semak(tiada_tindih and is_finite(jarak_min_terkecil),
		"husk spawn tak bertindih (jarak minimum %.2f px)" % jarak_min_terkecil)

	spawner.queue_free()
	await _tunggu(120)

	# Tiada ruang kosong -> jangan spawn.
	var penuh: Area2D = MOB_SPAWNER.instantiate()
	penuh.set("is_loaded_from_save", true)
	penuh.set("mob_scene", HUSK)
	penuh.set("spawner_id", "UjiPenuh")
	penuh.set("cubaan_spawn", 30)
	penuh.set("jarak_selamat_pemain", 0.0)
	penuh.set("jarak_selamat_mob", 32.0)
	var zon_sempit: Array[Rect2] = [Rect2(5000.0, 5000.0, 20.0, 20.0)]
	penuh.set("kawasan_spawn", zon_sempit)
	add_child(penuh)
	penuh.global_position = Vector2(5010.0, 5010.0)
	var penghalang := Node2D.new()
	penghalang.add_to_group("enemy")
	add_child(penghalang)
	penghalang.global_position = Vector2(5010.0, 5010.0)
	await get_tree().physics_frame
	penuh.call("spawn_mob")
	_semak(int(penuh.get_node("Container").get_child_count()) == 0,
		"tiada ruang kosong: husk tidak di-spawn")

	# --- 2) Lendir: collision player, struktur, julat 170 px ---
	await _buang_lendir()
	var pemain := PemainUji.new()
	add_child(pemain)
	pemain.global_position = Vector2(1910.0, 0.0)
	await get_tree().physics_frame
	var lendir_player: Area2D = LENDIR.instantiate()
	_semak(is_equal_approx(float(lendir_player.get("jarak_maksimum")), 170.0),
		"lendir husk jarak maksimum 170 px")
	_semak(lendir_player.collision_mask == 3,
		"lendir husk collision mask player dan struktur (3)")
	add_child(lendir_player)
	lendir_player.global_position = Vector2(1850.0, 0.0)
	lendir_player.call("tembak", Vector2.RIGHT, 1)
	var kena_player: bool = await _tunggu_syarat(1200, func():
		return is_instance_valid(lendir_player) and bool(lendir_player.get("sudah_pecah")))
	_semak(kena_player and pemain.kena == 1,
		"lendir husk kena player dan pecah, bukan tembus (kena %d)" % pemain.kena)
	await _tunggu(80)
	_semak(pemain.kena == 1, "lendir tidak beri damage berganda pada player")
	pemain.queue_free()
	await _tunggu(380)
	await _buang_lendir()

	var dinding := _buat_dinding(Vector2(2010.0, 300.0), Vector2(20.0, 80.0), 2)
	await get_tree().physics_frame
	var lendir_dinding: Area2D = LENDIR.instantiate()
	add_child(lendir_dinding)
	lendir_dinding.global_position = Vector2(1940.0, 300.0)
	lendir_dinding.call("tembak", Vector2.RIGHT, 1)
	var kena_dinding: bool = await _tunggu_syarat(1200, func():
		return is_instance_valid(lendir_dinding) and bool(lendir_dinding.get("sudah_pecah")))
	_semak(kena_dinding and is_instance_valid(lendir_dinding) \
			and lendir_dinding.global_position.x < 2010.0,
		"lendir husk kena struktur dan berhenti, bukan tembus (x %.1f)" % (
			lendir_dinding.global_position.x if is_instance_valid(lendir_dinding) else -1.0))
	await _tunggu(380)
	dinding.queue_free()
	await _buang_lendir()

	var lendir_jauh: Area2D = LENDIR.instantiate()
	add_child(lendir_jauh)
	lendir_jauh.global_position = Vector2(3000.0, 0.0)
	lendir_jauh.call("tembak", Vector2.RIGHT, 1)
	var pecs_jauh: bool = await _tunggu_syarat(2200, func():
		return is_instance_valid(lendir_jauh) and bool(lendir_jauh.get("sudah_pecah")))
	var jarak_terbang: float = float(lendir_jauh.get("jarak_dilalui")) \
		if is_instance_valid(lendir_jauh) else -1.0
	_semak(pecs_jauh and jarak_terbang >= 169.0 and jarak_terbang <= 172.0,
		"lendir husk terbang kira-kira 170 px (%.1f px)" % jarak_terbang)
	await _tunggu(380)
	await _buang_lendir()

	# --- 3) Husk tidak tembak terlalu dekat muka player (>50 px) ---
	var husk: CharacterBody2D = HUSK.instantiate()
	add_child(husk)
	husk.global_position = Vector2(4000.0, 0.0)
	husk.set("zona_batas", Rect2(-9000.0, -9000.0, 18000.0, 18000.0))
	husk.set("pintu_masuk", Vector2(0.0, 99999.0))
	husk.set("jarak_pintu", 1.0)
	husk.set("max_radius", 99999.0)
	husk.set("jarak_tembak", 150.0)
	husk.set("cooldown_tembak", 0.15)
	husk.set_physics_process(false)
	await get_tree().physics_frame
	var pemain_dekat := PemainUji.new()
	add_child(pemain_dekat)
	pemain_dekat.global_position = husk.global_position + Vector2(45.0, 0.0)
	await get_tree().physics_frame
	var n0: int = _bil_lendir()
	husk.set("cooldown_lendir", 0.0)
	husk.call("_tembak_lendir", pemain_dekat)
	_semak(_bil_lendir() == n0 and is_equal_approx(float(husk.get("cooldown_lendir")), 0.0),
		"husk tidak tembak lendir pada jarak 45 px dari player")
	pemain_dekat.global_position = husk.global_position + Vector2(55.0, 0.0)
	await get_tree().physics_frame
	husk.set("cooldown_lendir", 0.0)
	husk.call("_tembak_lendir", pemain_dekat)
	_semak(_bil_lendir() == n0 and is_equal_approx(float(husk.get("cooldown_lendir")), 0.0),
		"lendir tidak muncul dalam 50 px dari player (jarak husk 55 px)")
	pemain_dekat.global_position = husk.global_position + Vector2(70.0, 0.0)
	await get_tree().physics_frame
	husk.set("cooldown_lendir", 0.0)
	husk.call("_tembak_lendir", pemain_dekat)
	var lendir_baharu: Node2D = null
	for anak in get_children():
		if _is_lendir(anak):
			lendir_baharu = anak as Node2D
			break
	_semak(_bil_lendir() == n0 + 1 and lendir_baharu != null \
			and lendir_baharu.global_position.distance_to(pemain_dekat.global_position) > 50.0 \
			and float(husk.get("cooldown_lendir")) > 0.0,
		"husk tembak lendir bila jarak selamat (>50 px dari player)")
	_semak(is_equal_approx(float(husk.get("jarak_min_tembak")), 50.0),
		"jarak minimum tembak husk 50 px")
	await _buang_lendir()
	pemain_dekat.queue_free()
	husk.queue_free()
	penghalang.queue_free()
	penuh.queue_free()
	await _tunggu(120)


# ==========================================================
# MP: server guna MobSpawner/HuskLurker/lendir.gd yang sama dengan SP.
# ==========================================================
func _dir_data() -> String:
	return DATA_DIR + "/godot/app_userdata/ShootingStar"


func _tulis_fixture_mp() -> void:
	var dir := _dir_data()
	DirAccess.make_dir_recursive_absolute(dir)
	var inv_data := {}
	inv_data[_email] = []
	var f := FileAccess.open(dir + "/pemain_inventori.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(inv_data))
		f.close()


func _mula_server() -> void:
	var exe := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://")
	_pid = OS.create_process("env", PackedStringArray([
		"XDG_DATA_HOME=" + DATA_DIR, exe, "--headless", "--path", proj,
		"res://server/server.tscn", "--", "--port=%d" % PORT,
		"--enet-port=%d" % PORT_ENET, "--seed=12345", "--grace-putus=1.0",
	]), false)


func _henti_server() -> void:
	if _pid > 0:
		OS.kill(_pid)
		_pid = -1


func _on_init(_d = null) -> void:
	_init = true


func _pemain_mp() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and is_instance_valid(p) and bool(p.get_meta("local", false)):
			return p as Node2D
	return null


func _sambung_dan_muat_level() -> bool:
	if not NetworkManager.init_received.is_connected(_on_init):
		NetworkManager.init_received.connect(_on_init)
	for cubaan in 3:
		_init = false
		NetworkManager.aktif = false
		var ralat := NetworkManager.connect_server(URL, _email, "Husk")
		if ralat == OK:
			var akhir := Time.get_ticks_msec() + 15000
			while Time.get_ticks_msec() < akhir and not _init:
				await get_tree().process_frame
		if _init:
			break
		NetworkManager.putuskan()
		await _tunggu(800)
	if not _init:
		return false
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	_level = LEVEL_SCENE.instantiate()
	add_child(_level)
	return await _tunggu_syarat(9000, Callable(self, "_level_mp_siap"))


func _level_mp_siap() -> bool:
	return _level != null and _pemain_mp() != null \
			and _level.get_node_or_null("MultiplayerWorld") != null


func _senarai_husk_mp() -> Array:
	var senarai: Array = []
	for m in get_tree().get_nodes_in_group("enemy_mp"):
		if m is Node2D and is_instance_valid(m):
			var skrip = m.get_script()
			if skrip != null and str(skrip.resource_path).ends_with("/HuskLurker/HuskLurker.gd"):
				senarai.append(m)
	return senarai


func _uji_mp() -> void:
	_email = "husk.spawn.%d@shootingstar.test" % Time.get_ticks_msec()
	OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	_tulis_fixture_mp()
	_mula_server()
	await _tunggu(8000)
	_semak(await _sambung_dan_muat_level(), "MP1: sambung dan muat level berjaya")
	_pemain = _pemain_mp()
	if _pemain == null:
		return
	var ada_husk: bool = await _tunggu_syarat(6000, func():
		return _senarai_husk_mp().size() >= 3)
	var husks: Array = _senarai_husk_mp()
	_semak(ada_husk, "MP2: server spawn banyak husk dan klien terima cermin husk (%d)" % husks.size())
	var semua_dari_server: bool = not husks.is_empty()
	var semua_skrip_mp: bool = not husks.is_empty()
	for m in husks:
		var nod: Node = m as Node
		if not bool(nod.get_meta("dari_server", false)):
			semua_dari_server = false
		var skrip = nod.get_script()
		if skrip == null or not str(skrip.resource_path).ends_with("/HuskLurker/HuskLurker.gd"):
			semua_skrip_mp = false
		if not is_equal_approx(float(nod.get("jarak_min_tembak")), 50.0):
			semua_skrip_mp = false
	_semak(semua_dari_server, "MP3: husk MP ialah cermin dari server (bukan AI tempatan)")
	_semak(semua_skrip_mp, "MP4: husk MP guna HuskLurker.gd sama dengan SP (jarak min 50 px)")
	NetworkManager.putuskan()
	NetworkManager.aktif = false
	await _tunggu(200)


func _jalan() -> void:
	if mp_mode:
		await _uji_mp()
		_henti_server()
		if NetworkManager.init_received.is_connected(_on_init):
			NetworkManager.init_received.disconnect(_on_init)
		OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	else:
		await _uji_sp()
	_semak(lulus, "semua ujian husk spawn dan lendir lulus")
	await get_tree().process_frame
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	get_tree().quit(0 if lulus else 1)
