extends Node2D

## Ujian headless (2026-12-23):
## 1) Mati dalam kapal (bunuh/hunger/thirst) keluar guna logik exit sedia ada:
##    pemain keluar kapal, kawalan lepas, railgun/drill off, SP & MP.
## 2) Pop-up mati tiada skrin gelap/fade; sebaik tekan Respawn pemain terus
##    berada di platform dan boleh bergerak walaupun animasi platform belum habis
##    (SP & MP, bunuh/hunger/thirst).
## 3) Animasi spawn hanya New Game (SP) / join pertama (MP); Load Game & rejoin
##    tiada animasi spawn; respawn animation tetap main.

const DATA_DIR := "/tmp/ss_mati_respawn_test"
const PORT := 8857
const PORT_ENET := 8856
const URL := "ws://127.0.0.1:8857"
const EMAIL_A := "mati.kapal@shootingstar.test"
const EMAIL_H := "mati.hunger@shootingstar.test"
const EMAIL_T := "mati.thirst@shootingstar.test"
const SMALL_SCENE := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const MINING_SCENE := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")

var lulus: bool = true
var _pid: int = -1
var _init: bool = false
var _level: Node = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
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

func _on_init(_d) -> void:
	_init = true

func _dir_data() -> String:
	return DATA_DIR + "/godot/app_userdata/ShootingStar"

func _tulis_json(nama: String, data) -> void:
	DirAccess.make_dir_recursive_absolute(_dir_data())
	var f := FileAccess.open(_dir_data() + "/" + nama, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()

func _tulis_fixture() -> void:
	_tulis_json("pemain_lokasi.json", {})
	_tulis_json("pemain_vital.json", {
		EMAIL_A: {"hp": 10, "max_hp": 10, "mati": false, "tenaga": 100.0, "max_energy": 100.0, "hunger": 100.0, "thirsty": 100.0},
		EMAIL_H: {"hp": 1, "max_hp": 10, "mati": false, "tenaga": 100.0, "max_energy": 100.0, "hunger": 0.0, "thirsty": 100.0},
		EMAIL_T: {"hp": 1, "max_hp": 10, "mati": false, "tenaga": 100.0, "max_energy": 100.0, "hunger": 100.0, "thirsty": 0.0},
	})
	_tulis_json("pemain_inventori.json", {})
	_tulis_json("kapal_server.json", {
		"id_seterusnya": 3,
		"kapal": {
			"1": {"id": 1, "jenis": "kapal_kecil", "nama": "TestSmall", "pemilik": EMAIL_A,
				"x": 181.0, "y": 250.0, "rot": 0.0, "penunggang": 0, "railgun_aktif": false, "alat_aktif": false},
			"2": {"id": 2, "jenis": "kapal_lombong", "nama": "TestMining", "pemilik": EMAIL_A,
				"x": 181.0, "y": 250.0, "rot": 0.0, "penunggang": 0, "railgun_aktif": false, "alat_aktif": false},
		},
	})

func _pemain_lokal() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if is_instance_valid(p) and p is Node2D and bool(p.get_meta("local", false)):
			return p as Node2D
	return null

func _platform(level: Node) -> Node2D:
	return level.get_node_or_null("PlatformSpawn") as Node2D if level != null else null

func _semak_boleh_gerak(pemain: Node2D, platform: Node2D, rc: Node, awalan: String) -> void:
	var black: ColorRect = rc.get("_black_screen") as ColorRect
	_semak(bool(pemain.get("visible")), "%s1: karakter nampak sebaik tekan respawn" % awalan)
	_semak(pemain.global_position.distance_to(platform.global_position) <= 10.0,
		"%s1b: pemain berhampiran platform respawn (%s)" % [awalan, str(pemain.global_position)])
	_semak(platform != null and bool(platform.get("sedang_beranimasi")),
		"%s2: animasi platform masih berjalan semasa ujian gerak" % awalan)
	_semak(black == null or black.color.a <= 0.01,
		"%s3: tiada skrin gelap/fade semasa respawn" % awalan)
	_semak(rc.get("_canvas_layer") == null,
		"%s4: pop-up mati ditutup selepas tekan Respawn" % awalan)
	_semak(pemain.is_physics_processing(), "%s5: physics pemain aktif sebaik nampak" % awalan)
	var sm = pemain.get_node_or_null("StateMachine")
	var base = sm.get_node_or_null("BaseState") if sm != null else null
	_semak(sm != null and sm.is_physics_processing() and sm.is_processing_unhandled_input() and base != null,
		"%s6: StateMachine/base aktif sebaik nampak" % awalan)
	if base == null:
		return
	var pos_awal: Vector2 = pemain.global_position
	var max_x: float = pos_awal.x
	var bergerak_semasa_anim: bool = false
	base.set("joystick_dir", Vector2.RIGHT)
	var had_gerak := Time.get_ticks_msec() + 600
	while Time.get_ticks_msec() < had_gerak:
		await get_tree().process_frame
		var x: float = pemain.global_position.x
		if x > max_x:
			max_x = x
		if x > pos_awal.x + 1.5 and platform != null and bool(platform.get("sedang_beranimasi")):
			bergerak_semasa_anim = true
		if bergerak_semasa_anim:
			break
	base.set("joystick_dir", Vector2.ZERO)
	_semak(max_x > pos_awal.x + 1.5,
		"%s7: pemain terus bergerak semasa animasi/fade (%.1f -> %.1f)" % [awalan, pos_awal.x, max_x])
	_semak(bergerak_semasa_anim,
		"%s8: gerakan berlaku sebelum animasi platform tamat" % awalan)

func _sedia_rc_respawn(rc: Node) -> void:
	# Percepat kira detik untuk ujian ini; ujian urutan mati menyemak 20 saat.
	rc.set("respawn_delay", 0.0)
	rc.set("fade_out_duration", 0.05)
	rc.set("fade_in_duration", 1.2)

func _tekan_respawn(rc: Node) -> void:
	rc.call("_on_respawn_pressed")

func _tunggu_respawn_tamat(rc: Node, ms: int = 4000) -> void:
	await _tunggu_syarat(ms, func(): return not bool(rc.get("_is_respawning")))

func _kosongkan_level(level: Node) -> void:
	if level != null and is_instance_valid(level):
		level.free()
	await get_tree().process_frame
	await get_tree().process_frame

# ==========================================================
# SP
# ==========================================================
func _uji_sp() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	SaveManager.mula_permainan_baru()
	var inv = get_node_or_null("/root/InventoryManager")
	if inv != null:
		inv.senarai_barang.clear()
	# New Game: animasi spawn mesti main.
	_level = (load("res://scene/level_3/level_3.tscn") as PackedScene).instantiate()
	add_child(_level)
	var platform := _platform(_level)
	_semak(platform != null, "SP0: PlatformSpawn wujud")
	if platform == null:
		return
	var main_spawn: bool = await _tunggu_syarat(3000, func(): return int(platform.get("bilangan_kesan")) >= 1)
	_semak(main_spawn and bool(platform.get("sedang_beranimasi")),
		"SP1: New Game mainkan animasi spawn")
	var pemain := await _tunggu_syarat(3000, func(): return _pemain_lokal() != null)
	var p := _pemain_lokal()
	_semak(pemain and p != null, "SP2: pemain lokal wujud")
	if p == null:
		return
	var hc = p.get_node_or_null("HealthComponent")
	var rc = p.get_node_or_null("RespawnComponent")
	var status = p.get_node_or_null("StatusPemain")
	_semak(hc != null and rc != null and status != null, "SP3: komponen pemain wujud")
	if hc == null or rc == null or status == null:
		return
	status.set_process(false)
	_sedia_rc_respawn(rc)

	# --- Mati dalam kapal kecil sebab hunger: exit serta-merta + railgun off.
	var kapal: Node2D = SMALL_SCENE.instantiate()
	add_child(kapal)
	kapal.global_position = p.global_position + Vector2(40.0, 0.0)
	await _tunggu(100)
	kapal.call("_naik")
	var naik: bool = await _tunggu_syarat(1500, func(): return bool(kapal.get("_dipandu")) and not bool(kapal.get("_sedang_board")))
	_semak(naik and p.is_in_group("DalamKapal"), "SPK1: pemain naik kapal kecil")
	kapal.set("_railgun_aktif", true)
	for m in kapal.get("_menara"):
		if m != null and is_instance_valid(m) and m.has_method("set_aktif"):
			m.call("set_aktif", true)
	var pos_kapal: Vector2 = kapal.global_position
	hc.set("hp", 1)
	hc.set("is_dead", false)
	status.set("hunger", 0.0)
	status.set("thirsty", 100.0)
	status.set("_baki_lapar", 19.9)
	status.set("_baki_dahaga", 0.0)
	status.call("_langkah_tempatan", 0.2)
	_semak(bool(hc.get("is_dead")), "SPK2: mati kelaparan dalam kapal")
	_semak(not bool(kapal.get("_dipandu")) and not p.is_in_group("DalamKapal"),
		"SPK3: mati dalam kapal -> pemain keluar kapal serta-merta")
	_semak(not bool(kapal.get("_railgun_aktif")) and not kapal.is_physics_processing()
		and not kapal.is_processing_unhandled_input(),
		"SPK4: kawalan kapal lepas + railgun off")
	var menara_hidup := false
	for m in kapal.get("_menara"):
		if m != null and is_instance_valid(m) and m.has_method("set_aktif") and bool(m.get("aktif")):
			menara_hidup = true
	_semak(not menara_hidup, "SPK5: semua menara railgun off")
	var sm_p = p.get_node_or_null("StateMachine")
	_semak(sm_p != null and not sm_p.is_processing_unhandled_input() and not sm_p.is_physics_processing(),
		"SPK6: kawalan pemain dikunci semasa mati")
	kapal.set("_joystick_arah", Vector2.RIGHT)
	await _tunggu(150)
	_semak(kapal.global_position.distance_to(pos_kapal) <= 0.5, "SPK7: kapal tidak lagi bergerak selepas mati")
	# Respawn: pemain terus boleh gerak bila nampak.
	await _tunggu_syarat(2500, func(): return bool(rc.get("_is_respawning")))
	_tekan_respawn(rc)
	await _tunggu_syarat(1200, func(): return bool(p.get("visible")) and bool(rc.get("_is_respawning")))
	await _semak_boleh_gerak(p, platform, rc, "SPRH")
	await _tunggu_respawn_tamat(rc)
	kapal.queue_free()
	await get_tree().process_frame

	# --- Mati dalam kapal lombong sebab dibunuh: drill off.
	var lombong: Node2D = MINING_SCENE.instantiate()
	add_child(lombong)
	lombong.global_position = p.global_position + Vector2(40.0, 0.0)
	await _tunggu(100)
	lombong.call("_naik")
	var naik_l: bool = await _tunggu_syarat(1500, func(): return bool(lombong.get("_dipandu")) and not bool(lombong.get("_sedang_board")))
	_semak(naik_l and p.is_in_group("DalamKapal"), "SPL1: pemain naik kapal lombong")
	lombong.set("_alat_aktif", true)
	lombong.call("_set_gerudi_aktif", true)
	var gerudi = lombong.get("_gerudi")
	_semak(gerudi != null and bool(gerudi.get("hidup")), "SPL2: drill hidup sebelum mati")
	hc.set("hp", 10)
	hc.set("is_dead", false)
	hc.call("take_damage", 99.0)
	_semak(bool(hc.get("is_dead")), "SPL3: mati dibunuh dalam kapal lombong")
	_semak(not bool(lombong.get("_dipandu")) and not p.is_in_group("DalamKapal"),
		"SPL4: mati dalam kapal lombong -> keluar kapal serta-merta")
	_semak(not bool(lombong.get("_alat_aktif")) and gerudi != null and not bool(gerudi.get("hidup")),
		"SPL5: alat lombong + drill off")
	await _tunggu_syarat(2500, func(): return bool(rc.get("_is_respawning")))
	_tekan_respawn(rc)
	await _tunggu_syarat(1200, func(): return bool(p.get("visible")) and bool(rc.get("_is_respawning")))
	await _semak_boleh_gerak(p, platform, rc, "SPRK")
	await _tunggu_respawn_tamat(rc)
	lombong.queue_free()
	await get_tree().process_frame

	# --- Mati sebab kehausan (di darat): respawn terus boleh gerak.
	status.set("hunger", 100.0)
	status.set("thirsty", 0.0)
	status.set("_baki_lapar", 0.0)
	status.set("_baki_dahaga", 11.9)
	hc.set("hp", 1)
	hc.set("is_dead", false)
	status.call("_langkah_tempatan", 0.2)
	_semak(bool(hc.get("is_dead")), "SPT1: mati kehausan")
	await _tunggu_syarat(2500, func(): return bool(rc.get("_is_respawning")))
	_tekan_respawn(rc)
	await _tunggu_syarat(1200, func(): return bool(p.get("visible")) and bool(rc.get("_is_respawning")))
	await _semak_boleh_gerak(p, platform, rc, "SPRT")
	await _tunggu_respawn_tamat(rc)

	# --- Load Game: tiada animasi spawn.
	await _kosongkan_level(_level)
	_level = null
	SaveManager.tetapkan_slot("slot_ujian_mati")
	var bil_sebelum: int = 0
	_level = (load("res://scene/level_3/level_3.tscn") as PackedScene).instantiate()
	add_child(_level)
	var plat_load := _platform(_level)
	var p_load_ok: bool = await _tunggu_syarat(2500, func(): return _pemain_lokal() != null)
	await _tunggu(350)
	_semak(p_load_ok and plat_load != null, "SPLJ1: Load Game spawnkan pemain")
	_semak(plat_load != null and int(plat_load.get("bilangan_kesan")) == bil_sebelum
		and not bool(plat_load.get("sedang_beranimasi")),
		"SPLJ2: Load Game tiada animasi spawn")
	await _kosongkan_level(_level)
	_level = null

# ==========================================================
# MP
# ==========================================================
func _mula_server() -> void:
	OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	_tulis_fixture()
	var exe := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://")
	_pid = OS.create_process("env", PackedStringArray([
		"XDG_DATA_HOME=" + DATA_DIR, exe, "--headless", "--path", proj,
		"res://tests/bantu_server_mati.tscn", "--", "--port=%d" % PORT,
		"--enet-port=%d" % PORT_ENET, "--seed=12345",
		"--email-hunger=" + EMAIL_H, "--email-thirst=" + EMAIL_T,
	]), false)
	await _tunggu(10000)

func _henti_server() -> void:
	if _pid > 0:
		OS.kill(_pid)
		_pid = -1

func _sambung(email: String) -> bool:
	_init = false
	if not NetworkManager.init_received.is_connected(_on_init):
		NetworkManager.init_received.connect(_on_init)
	var ralat := NetworkManager.connect_server(URL, email, "MatiTest")
	if ralat != OK:
		return false
	var ok: bool = await _tunggu_syarat(10000, func(): return _init)
	if not ok:
		return false
	await _tunggu_syarat(3000, func(): return bool(NetworkManager.get("pos_tersimpan_diterima")))
	return true

func _muat_level_mp() -> Node2D:
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	_level = (load("res://scene/level_3/level_3.tscn") as PackedScene).instantiate()
	add_child(_level)
	await _tunggu_syarat(6000, func(): return _pemain_lokal() != null and _level.get_node_or_null("MultiplayerWorld") != null)
	await _tunggu(350)
	return _pemain_lokal()

func _putus_level() -> void:
	NetworkManager.putuskan()
	await _kosongkan_level(_level)
	_level = null
	await _tunggu(350)

func _kapal_server_di(mw: Node, kid: String) -> Node2D:
	if mw == null or not is_instance_valid(mw):
		return null
	var d = mw.get("_kapal_server")
	if typeof(d) != TYPE_DICTIONARY:
		return null
	var k = (d as Dictionary).get(kid, null)
	return k as Node2D if k != null and is_instance_valid(k) else null

func _kapal_snapshot(mw: Node, kid: String) -> Dictionary:
	if mw == null or not is_instance_valid(mw):
		return {}
	var d = mw.get("_kapal_item_terakhir")
	if typeof(d) != TYPE_DICTIONARY:
		return {}
	var item = (d as Dictionary).get(kid, {})
	return item if typeof(item) == TYPE_DICTIONARY else {}

func _uji_mp() -> void:
	await _mula_server()
	# --- Join pertama EMAIL_A: animasi spawn mesti main.
	var ok := await _sambung(EMAIL_A)
	_semak(ok and bool(NetworkManager.get("pos_spawn_pertama")),
		"MP1: join pertama akaun (spawn_pertama=true)")
	if not ok:
		return
	var p := await _muat_level_mp()
	var platform := _platform(_level)
	_semak(p != null and platform != null, "MP2: pemain & platform sedia")
	if p == null or platform == null:
		return
	var main_awal: bool = await _tunggu_syarat(1500, func(): return int(platform.get("bilangan_kesan")) >= 1)
	_semak(main_awal and bool(platform.get("sedang_beranimasi")),
		"MP3: join pertama mainkan animasi spawn")
	await _tunggu(500)
	await _putus_level()

	# --- Rejoin EMAIL_A: tiada animasi spawn.
	ok = await _sambung(EMAIL_A)
	_semak(ok and not bool(NetworkManager.get("pos_spawn_pertama")),
		"MP4: rejoin akaun (spawn_pertama=false)")
	if not ok:
		return
	p = await _muat_level_mp()
	platform = _platform(_level)
	_semak(p != null and platform != null, "MP5: pemain & platform sedia selepas rejoin")
	if p == null or platform == null:
		return
	await _tunggu(600)
	_semak(int(platform.get("bilangan_kesan")) == 0 and not bool(platform.get("sedang_beranimasi")),
		"MP6: rejoin tiada animasi spawn")
	var hc = p.get_node_or_null("HealthComponent")
	var rc = p.get_node_or_null("RespawnComponent")
	var mw = _level.get_node_or_null("MultiplayerWorld")
	_semak(hc != null and rc != null and mw != null, "MP7: komponen & MultiplayerWorld sedia")
	if hc == null or rc == null or mw == null:
		return
	_sedia_rc_respawn(rc)
	await _tunggu(400)

	# --- Mati dalam kapal kecil MP (dibunuh): server & klien keluar kapal.
	NetworkManager.send({"type": "kapal_naik", "id": 1})
	var kapal1 := await _tunggu_syarat(3000, func():
		var k := _kapal_server_di(mw, "1")
		return k != null and bool(k.get("_dipandu")) and p.is_in_group("DalamKapal"))
	var k1 := _kapal_server_di(mw, "1")
	_semak(kapal1 and k1 != null, "MPK1: pemain naik kapal kecil MP")
	if k1 != null:
		NetworkManager.send({"type": "kapal_railgun", "id": 1, "aktif": true})
		await _tunggu_syarat(1500, func(): return bool(k1.get("_railgun_aktif")))
		_semak(bool(k1.get("_railgun_aktif")), "MPK2: railgun ON sebelum mati")
	NetworkManager.send({"type": "vital_gerak", "aksi": "kerosakan", "jumlah": 100.0})
	await _tunggu_syarat(2000, func(): return bool(hc.get("is_dead")))
	_semak(bool(hc.get("is_dead")), "MPK3: mati dibunuh dalam kapal MP")
	_semak(k1 != null and not bool(k1.get("_dipandu")) and not p.is_in_group("DalamKapal"),
		"MPK4: mati dalam kapal MP -> pemain keluar kapal serta-merta")
	_semak(k1 != null and not bool(k1.get("_railgun_aktif")) and not k1.is_physics_processing(),
		"MPK5: kawalan kapal MP lepas + railgun off")
	var snap_ok: bool = await _tunggu_syarat(2000, func():
		var s := _kapal_snapshot(mw, "1")
		return not s.is_empty() and str(s.get("penunggang", "x")) == "" \
			and not bool(s.get("railgun_aktif", true)) and not bool(s.get("alat_aktif", true)))
	var snap1: Dictionary = _kapal_snapshot(mw, "1")
	_semak(snap_ok, "MPK6: server lepas penunggang + railgun/drill off (%s)" % str(snap1))
	await _tunggu_syarat(2500, func(): return bool(rc.get("_is_respawning")))
	_tekan_respawn(rc)
	await _tunggu_syarat(1500, func(): return bool(p.get("visible")) and bool(rc.get("_is_respawning")))
	await _tunggu_syarat(2000, func():
		var v: Dictionary = NetworkManager.vital_tersimpan
		return int(v.get("hp", 0)) == int(v.get("max_hp", 0)) and not bool(v.get("mati", true)))
	await _semak_boleh_gerak(p, platform, rc, "MPRK")
	await _tunggu_respawn_tamat(rc)

	# --- Mati dalam kapal lombong MP: drill off.
	NetworkManager.send({"type": "kapal_naik", "id": 2})
	var kapal2_ok: bool = await _tunggu_syarat(3000, func():
		var k := _kapal_server_di(mw, "2")
		return k != null and bool(k.get("_dipandu")) and p.is_in_group("DalamKapal"))
	var k2 := _kapal_server_di(mw, "2")
	_semak(kapal2_ok and k2 != null, "MPL1: pemain naik kapal lombong MP")
	if k2 != null:
		NetworkManager.send({"type": "kapal_alat", "id": 2, "aktif": true})
		var alat_on: bool = await _tunggu_syarat(2000, func():
			var s := _kapal_snapshot(mw, "2")
			return bool(s.get("alat_aktif", false)))
		_semak(alat_on, "MPL2: drill alat ON sebelum mati")
	NetworkManager.send({"type": "vital_gerak", "aksi": "kerosakan", "jumlah": 100.0})
	await _tunggu_syarat(2000, func(): return bool(hc.get("is_dead")))
	_semak(bool(hc.get("is_dead")), "MPL3: mati dalam kapal lombong MP")
	_semak(k2 != null and not bool(k2.get("_dipandu")) and not bool(k2.get("_alat_aktif"))
		and not p.is_in_group("DalamKapal"),
		"MPL4: kapal lombong MP lepas + alat/drill off")
	var snap2_ok: bool = await _tunggu_syarat(2000, func():
		var s := _kapal_snapshot(mw, "2")
		return not s.is_empty() and str(s.get("penunggang", "x")) == "" \
			and not bool(s.get("alat_aktif", true)) and not bool(s.get("railgun_aktif", true)))
	_semak(snap2_ok, "MPL5: server lepas penunggang + alat/drill off (%s)" % str(_kapal_snapshot(mw, "2")))
	await _tunggu_syarat(2500, func(): return bool(rc.get("_is_respawning")))
	_tekan_respawn(rc)
	await _tunggu_syarat(1500, func(): return bool(p.get("visible")))
	await _tunggu_respawn_tamat(rc)
	await _putus_level()

	# --- Mati hunger MP: respawn terus boleh gerak.
	ok = await _sambung(EMAIL_H)
	_semak(ok, "MPH1: klien hunger bersambung")
	if ok:
		p = await _muat_level_mp()
		platform = _platform(_level)
		var hc_h = p.get_node_or_null("HealthComponent") if p != null else null
		var rc_h = p.get_node_or_null("RespawnComponent") if p != null else null
		var sm_h = p.get_node_or_null("StateMachine") if p != null else null
		_semak(hc_h != null and rc_h != null and platform != null, "MPH2: komponen hunger sedia")
		if hc_h != null and rc_h != null and platform != null:
			_sedia_rc_respawn(rc_h)
			var mati_h: bool = await _tunggu_syarat(3000, func(): return bool(hc_h.get("is_dead")) or bool(rc_h.get("_is_respawning")))
			_semak(mati_h, "MPH3: mati kelaparan MP (logik server)")
			await _tunggu_syarat(2500, func(): return bool(rc_h.get("_is_respawning")))
			_tekan_respawn(rc_h)
			await _tunggu_syarat(1500, func(): return bool(p.get("visible")) and bool(rc_h.get("_is_respawning")))
			await _tunggu_syarat(2000, func():
				var v: Dictionary = NetworkManager.vital_tersimpan
				return int(v.get("hp", 0)) == int(v.get("max_hp", 0)) and not bool(v.get("mati", true)))
			await _semak_boleh_gerak(p, platform, rc_h, "MPRH")
			await _tunggu_respawn_tamat(rc_h)
		await _putus_level()

	# --- Mati thirst MP: respawn terus boleh gerak.
	ok = await _sambung(EMAIL_T)
	_semak(ok, "MPT1: klien thirst bersambung")
	if ok:
		p = await _muat_level_mp()
		platform = _platform(_level)
		var hc_t = p.get_node_or_null("HealthComponent") if p != null else null
		var rc_t = p.get_node_or_null("RespawnComponent") if p != null else null
		_semak(hc_t != null and rc_t != null and platform != null, "MPT2: komponen thirst sedia")
		if hc_t != null and rc_t != null and platform != null:
			_sedia_rc_respawn(rc_t)
			var mati_t: bool = await _tunggu_syarat(3000, func(): return bool(hc_t.get("is_dead")) or bool(rc_t.get("_is_respawning")))
			_semak(mati_t, "MPT3: mati kehausan MP (logik server)")
			await _tunggu_syarat(2500, func(): return bool(rc_t.get("_is_respawning")))
			_tekan_respawn(rc_t)
			await _tunggu_syarat(1500, func(): return bool(p.get("visible")) and bool(rc_t.get("_is_respawning")))
			await _tunggu_syarat(2000, func():
				var v: Dictionary = NetworkManager.vital_tersimpan
				return int(v.get("hp", 0)) == int(v.get("max_hp", 0)) and not bool(v.get("mati", true)))
			await _semak_boleh_gerak(p, platform, rc_t, "MPRT")
			await _tunggu_respawn_tamat(rc_t)
		await _putus_level()

func _jalan() -> void:
	if not OS.get_cmdline_user_args().has("--mp-only"):
		await _uji_sp()
	if not OS.get_cmdline_user_args().has("--sp-only"):
		await _uji_mp()
		_henti_server()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
