extends Node2D

## Ujian headless: posisi pemain dipulihkan tidak bertindih dinding/perabot/kapal.
## - SP: SaveManager.pakai_data_player (default)
## - MP: -- --mod=mp (server ujian port 8899, salinan JSON /tmp)
## Meliputi: bertindih dinding, perabot (Smelter), kapal, tiada perubahan bila
## posisi simpanan sudah bebas, fallback platform, dan pemain boleh bergerak.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")
const PLATFORM_SCRIPT := preload("res://scene/level_3/PlatformSpawn.gd")
const SMELTER_SCENE := preload("res://scene/level_3/build_system/smelter/Smelter_Actual.tscn")
const SHIP_SCENE := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")

const DATA_DIR := "/tmp/ss_posisi_pulih_mp_test"
const PORT := 8899
const PORT_ENET := 8898
const URL := "ws://127.0.0.1:8899"
const EMAIL_DINDING := "pos.dinding@shootingstar.test"
const EMAIL_PERABOT := "pos.perabot@shootingstar.test"
const EMAIL_BEBAS := "pos.bebas@shootingstar.test"
const POS_DINDING := Vector2(300.0, 300.0)
const POS_PERABOT_SIMPAN := Vector2(700.0, 292.0)
const POS_BEBAS := Vector2(900.0, 300.0)
const POS_PLATFORM := PlatformSpawn.POSISI_SPAWN
const POS_BLOK_JAUH := Vector2(1500.0, 1500.0)

var lulus: bool = true
var mp_mode: bool = false
var _pid: int = -1
var _init: bool = false
var _level: Node = null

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

func _tunggu_fizik(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _tunggu_syarat(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())

func _buat_dinding(ibu: Node, pos: Vector2, saiz: Vector2 = Vector2(16.0, 16.0)) -> StaticBody2D:
	var b := StaticBody2D.new()
	b.name = "DindingUji"
	b.collision_layer = 2 | 8
	b.collision_mask = 0
	var cs := CollisionShape2D.new()
	var bentuk := RectangleShape2D.new()
	bentuk.size = saiz
	cs.shape = bentuk
	b.add_child(cs)
	ibu.add_child(b)
	b.global_position = pos
	return b

func _buat_platform(ibu: Node) -> Node2D:
	var platform := Node2D.new()
	platform.name = "PlatformSpawn"
	platform.set_script(PLATFORM_SCRIPT)
	platform.position = POS_PLATFORM
	ibu.add_child(platform)
	return platform

func _pemain_bertindih(p: Node2D) -> bool:
	var kol := p.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if kol == null or kol.shape == null:
		return false
	var ruang := p.get_world_2d().direct_space_state
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = kol.shape
	q.transform = kol.global_transform
	q.collision_mask = 2 | 8 | 16
	q.collide_with_bodies = true
	q.collide_with_areas = false
	var kecuali: Array[RID] = [(p as CollisionObject2D).get_rid()]
	q.exclude = kecuali
	return not ruang.intersect_shape(q, 8).is_empty()

func _semak_selaras(p: Node2D, tag: String) -> void:
	var kol := p.get_node_or_null("CollisionShape2D") as Node2D
	var vis := p.get_node_or_null("AuroraVisual/CutoutVisual") as Node2D
	var kp := p.get_node_or_null("AuroraVisual/CutoutVisual/CutKepala") as Node2D
	var spr := p.get_node_or_null("SpriteBase") as Node2D
	_semak(kol != null and kp != null and vis != null and spr != null
			and kol.global_position.distance_to(kp.global_position) <= 0.8
			and vis.global_position.distance_to(spr.global_position) <= 0.8,
		tag + ": visual dan kolider diselaraskan dengan posisi pemain")

func _tekan(kod: int, tekan: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kod
	ev.physical_keycode = kod
	ev.pressed = tekan
	Input.parse_input_event(ev)

func _semak_boleh_gerak(p: Node2D, arah: Vector2, tag: String) -> void:
	if arah.length() < 0.01:
		arah = Vector2.RIGHT
	var arah_use := arah.normalized()
	var kunci_x: int = 0
	var kunci_y: int = 0
	if arah_use.x > 0.2:
		kunci_x = KEY_D
	elif arah_use.x < -0.2:
		kunci_x = KEY_A
	if arah_use.y > 0.2:
		kunci_y = KEY_S
	elif arah_use.y < -0.2:
		kunci_y = KEY_W
	var pos0 := p.global_position
	if kunci_x != 0:
		_tekan(kunci_x, true)
	if kunci_y != 0:
		_tekan(kunci_y, true)
	await _tunggu_fizik(30)
	if kunci_x != 0:
		_tekan(kunci_x, false)
	if kunci_y != 0:
		_tekan(kunci_y, false)
	await _tunggu_fizik(2)
	var jauh: float = p.global_position.distance_to(pos0)
	_semak(jauh > 3.0, "%s: pemain boleh bergerak selepas pulih (%.1f px)" % [tag, jauh])

func _pulih_dan_semak(p: Node2D, pos_simpan: Vector2, tag: String, jangka_bergerak: bool = true) -> void:
	SaveManager.data_player = {"pos_x": pos_simpan.x, "pos_y": pos_simpan.y}
	SaveManager.pakai_data_player(p)
	await _tunggu_fizik(3)
	var pos_akhir := p.global_position
	var jauh: float = pos_akhir.distance_to(pos_simpan)
	_semak(not _pemain_bertindih(p), tag + "1: kapsul pemain bebas daripada collider pejal")
	_semak(jauh > 1.0 and jauh <= 95.0,
		"%s2: pemain dipindah ke titik bebas terdekat (%.1f px dari simpanan)" % [tag, jauh])
	_semak_selaras(p, tag + "3")
	if jangka_bergerak:
		await _semak_boleh_gerak(p, pos_akhir - pos_simpan, tag + "4")

func _uji_sp() -> void:
	NetworkManager.aktif = false
	SaveManager.sesi_mp = false
	SaveManager.slot_aktif = ""
	SaveManager.data_player = {}
	var akar := Node2D.new()
	akar.name = "DuniaUjiSP"
	add_child(akar)
	_buat_platform(akar)
	_buat_dinding(akar, POS_DINDING)
	var smelter := SMELTER_SCENE.instantiate() as Node2D
	smelter.name = "SmelterUji"
	smelter.position = Vector2(700.0, 300.0)
	akar.add_child(smelter)
	var kapal := SHIP_SCENE.instantiate() as Node2D
	kapal.name = "KapalUji"
	kapal.position = Vector2(500.0, 450.0)
	akar.add_child(kapal)
	await _tunggu_fizik(3)

	var p := ASTRO_SCENE.instantiate() as Node2D
	p.set_meta("local", true)
	akar.add_child(p)
	p.global_position = Vector2(950.0, 550.0)
	await _tunggu_fizik(3)

	# 1) Bertindih dinding.
	await _pulih_dan_semak(p, POS_DINDING, "SP_DINDING")

	# 2) Bertindih perabot Smelter (collision di 700, 292).
	await _pulih_dan_semak(p, POS_PERABOT_SIMPAN, "SP_PERABOT")

	# 3) Bertindih kapal.
	await _pulih_dan_semak(p, kapal.global_position, "SP_KAPAL")

	# 4) Posisi simpanan sudah bebas: tiada perubahan.
	SaveManager.data_player = {"pos_x": POS_BEBAS.x, "pos_y": POS_BEBAS.y}
	SaveManager.pakai_data_player(p)
	await _tunggu_fizik(3)
	_semak(p.global_position.distance_to(POS_BEBAS) <= 0.05,
		"SP_BEBAS1: posisi simpanan yang bebas tidak berubah (%.1f, %.1f)" % [p.global_position.x, p.global_position.y])
	_semak(not _pemain_bertindih(p), "SP_BEBAS2: kapsul kekal bebas")
	_semak_selaras(p, "SP_BEBAS3")

	# 5) Tiada titik bebas dekat: jatuh balik ke platform spawn selamat.
	_buat_dinding(akar, POS_BLOK_JAUH, Vector2(260.0, 260.0))
	await _tunggu_fizik(2)
	SaveManager.data_player = {"pos_x": POS_BLOK_JAUH.x, "pos_y": POS_BLOK_JAUH.y}
	SaveManager.pakai_data_player(p)
	await _tunggu_fizik(3)
	_semak(p.global_position.distance_to(POS_PLATFORM) <= 0.5,
		"SP_PLATFORM1: tiada titik bebas dekat -> platform spawn (%.1f, %.1f)" % [p.global_position.x, p.global_position.y])
	_semak(not _pemain_bertindih(p), "SP_PLATFORM2: platform spawn bebas")
	_semak_selaras(p, "SP_PLATFORM3")

	SaveManager.data_player = {}
	akar.queue_free()
	await _tunggu_fizik(2)

# ==========================================================
# MP: klien penuh dengan server ujian 8899 dan fixture /tmp
# ==========================================================
func _dir_data() -> String:
	return DATA_DIR + "/godot/app_userdata/ShootingStar"

func _tulis_json(nama: String, data) -> void:
	DirAccess.make_dir_recursive_absolute(_dir_data())
	var f := FileAccess.open(_dir_data() + "/" + nama, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()

func _tulis_fixture() -> void:
	var vital := {}
	for email in [EMAIL_DINDING, EMAIL_PERABOT, EMAIL_BEBAS]:
		vital[email] = {"hp": 10, "max_hp": 10, "mati": false, "tenaga": 100.0,
			"max_energy": 100.0, "hunger": 100.0, "thirsty": 100.0, "oxygen": 100.0}
	_tulis_json("pemain_vital.json", vital)
	_tulis_json("pemain_inventori.json", {})
	_tulis_json("pemain_lokasi.json", {
		EMAIL_DINDING: {"x": POS_DINDING.x, "y": POS_DINDING.y, "state": "base"},
		EMAIL_PERABOT: {"x": POS_PERABOT_SIMPAN.x, "y": POS_PERABOT_SIMPAN.y, "state": "base"},
		EMAIL_BEBAS: {"x": POS_BEBAS.x, "y": POS_BEBAS.y, "state": "base"},
	})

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

func _on_init(_d) -> void:
	_init = true

func _sambung_dan_muat_level(email: String) -> Node2D:
	if not NetworkManager.init_received.is_connected(_on_init):
		NetworkManager.init_received.connect(_on_init)
	for cubaan in 4:
		_init = false
		NetworkManager.aktif = false
		var ralat := NetworkManager.connect_server(URL, email, "PosUji")
		if ralat == OK:
			var akhir := Time.get_ticks_msec() + 12000
			while Time.get_ticks_msec() < akhir and not _init:
				await get_tree().process_frame
		if _init:
			break
		NetworkManager.putuskan()
		await _tunggu(900)
	if not _init:
		return null
	await _tunggu_syarat(4000, func(): return bool(NetworkManager.get("pos_tersimpan_diterima")))
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	_level = LEVEL_SCENE.instantiate()
	add_child(_level)
	var ok: bool = await _tunggu_syarat(8000, func():
		return _pemain_lokal() != null and _level.get_node_or_null("MultiplayerWorld") != null)
	if not ok:
		return null
	var mw := _level.get_node_or_null("MultiplayerWorld")
	await _tunggu_syarat(4000, func(): return mw != null and bool(mw.get("_pos_tersimpan_dipaka")))
	await _tunggu_fizik(4)
	return _pemain_lokal()

func _pemain_lokal() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if is_instance_valid(p) and p is Node2D and bool(p.get_meta("local", false)):
			return p as Node2D
	return null

func _putus_level() -> void:
	NetworkManager.putuskan()
	if _level != null and is_instance_valid(_level):
		_level.free()
	_level = null
	await _tunggu(300)
	await _tunggu_fizik(2)

func _semak_mp_kes(pos_simpan: Vector2, tag: String, bebas: bool, arah: Vector2 = Vector2.ZERO) -> void:
	var p := await _sambung_dan_muat_level(str(_email_semasa))
	if p == null:
		_semak(false, tag + "0: klien MP bersambung dan pemain wujud")
		await _putus_level()
		return
	var pos_akhir := p.global_position
	var jauh: float = pos_akhir.distance_to(pos_simpan)
	_semak(not _pemain_bertindih(p), tag + "1: kapsul pemain bebas daripada collider pejal (MP)")
	if bebas:
		_semak(jauh <= 0.5, "%s2: posisi simpanan bebas tidak berubah (%.1f px)" % [tag, jauh])
	else:
		_semak(jauh > 1.0 and jauh <= 95.0,
			"%s2: pemain MP dipindah ke titik bebas terdekat (%.1f px)" % [tag, jauh])
	_semak_selaras(p, tag + "3")
	var arah_gerak: Vector2 = arah if not bebas else Vector2.RIGHT
	if not bebas and arah_gerak.length() < 0.01:
		arah_gerak = pos_akhir - pos_simpan
	await _semak_boleh_gerak(p, arah_gerak, tag + "4")
	await _putus_level()

var _email_semasa: String = ""

func _uji_mp() -> void:
	OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	_tulis_fixture()
	_mula_server()
	await _tunggu(500)
	var akar := Node2D.new()
	akar.name = "DuniaUjiMP"
	add_child(akar)
	_buat_dinding(akar, POS_DINDING)
	var smelter := SMELTER_SCENE.instantiate() as Node2D
	smelter.name = "SmelterUji"
	smelter.position = Vector2(700.0, 300.0)
	akar.add_child(smelter)
	await _tunggu_fizik(3)

	_email_semasa = EMAIL_DINDING
	await _semak_mp_kes(POS_DINDING, "MP_DINDING", false)
	_email_semasa = EMAIL_PERABOT
	await _semak_mp_kes(POS_PERABOT_SIMPAN, "MP_PERABOT", false)
	_email_semasa = EMAIL_BEBAS
	await _semak_mp_kes(POS_BEBAS, "MP_BEBAS", true)

	_henti_server()
	NetworkManager.putuskan()
	akar.queue_free()
	await _tunggu(300)

func _jalan() -> void:
	if mp_mode:
		await _uji_mp()
	else:
		await _uji_sp()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
