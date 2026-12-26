extends Node2D

## Ujian player menembusi semua mob (SP & MP):
## - SP: pemain boleh menembusi husk, raider, AquaHusk, lebah, piranha,
##   putterfish, galaxy fish dan semut; Penghalang husk/raider tidak menghalang
##   pemain; mob tidak tersorong.
## - Mob masih menyerang selepas collision player dibuang.
## - PutterFish ikut cooldown (bukan damage setiap physics frame).
## - MP (-- --mod=mp): pemain menembusi cermin mob klien; proksi server
##   menembusi mob sebenar; semakan posisi server mengabaikan mob tetapi masih
##   menolak player-player dan player-kapal.

const HUSK := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")
const RAIDER := preload("res://scene/Mob/HuskLurkerRaider/HuskLurkerRaider.tscn")
const BOSS := preload("res://scene/Mob/AquaHuskMiniBoss/AquaHuskMiniBoss.tscn")
const LEBAH := preload("res://scene/Mob/Lebah/LebahPekerja.tscn")
const PIRANHA := preload("res://scene/Mob/Piranha/Piranha.tscn")
const PUTTER := preload("res://scene/Mob/PutterFish/PutterFish.tscn")
const GALAXY_FISH := preload("res://scene/GalaxyFish/GalaxyFish.tscn")
const SEMUT := preload("res://scene/biome/koloni_ant/semut_worker.tscn")
const PROKSI_PEMAIN := preload("res://server/proksi_pemain.gd")
const MW_SCRIPT := preload("res://scene/level_3/MultiplayerWorld.gd")

var lulus: bool = true
var mp_mode: bool = false

class HSUji extends Node:
	var kena: int = 0
	var masa: Array = []
	var is_dead: bool = false

	func take_damage(_jumlah: float) -> void:
		kena += 1
		masa.append(Time.get_ticks_msec())

class PemainUji extends CharacterBody2D:
	var hc: HSUji = null

	func _ready() -> void:
		add_to_group("Player")
		set_meta("local", true)
		collision_layer = 1
		collision_mask = 154
		motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
		var bentuk := CollisionShape2D.new()
		var kapsul := CapsuleShape2D.new()
		kapsul.radius = 6.0
		kapsul.height = 18.0
		bentuk.shape = kapsul
		add_child(bentuk)
		hc = HSUji.new()
		hc.name = "HealthComponent"
		add_child(hc)


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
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


func _tunggu_fizik(n: int = 1) -> void:
	for i in n:
		await get_tree().physics_frame


func _buat_pemain(ibu: Node, pos: Vector2) -> PemainUji:
	var p := PemainUji.new()
	p.name = "PemainUji"
	ibu.add_child(p)
	p.global_position = pos
	return p


func _konfig_husk_pegun(m: CharacterBody2D) -> void:
	m.set("zona_batas", Rect2(-9000.0, -9000.0, 18000.0, 18000.0))
	m.set("pintu_masuk", Vector2(0.0, 99999.0))
	m.set("jarak_pintu", 1.0)
	m.set("max_radius", 99999.0)
	m.set("detection_radius", 0.0)
	m.set("jarak_tembak", -1.0)
	m.set("jarak_berhenti", 80.0)
	m.set("wander_speed", 0.0)
	m.set("chase_speed", 0.0)
	m.set("home_speed", 0.0)
	m.set("crawl_speed", 0.0)
	m.set("approach_wall_speed", 0.0)
	m.set("jarak_cari_dinding", 0.0)
	m.set("mod_penyerang", false)


func _buat_mob_pegun(jenis: String, pos: Vector2, ibu: Node = null) -> CharacterBody2D:
	if ibu == null:
		ibu = self
	var m: CharacterBody2D = null
	match jenis:
		"husk":
			m = HUSK.instantiate()
			ibu.add_child(m)
			m.global_position = pos
			_konfig_husk_pegun(m)
		"raider":
			m = RAIDER.instantiate()
			m.set("muncul_terus", true)
			m.set("mod_penyerang", false)
			ibu.add_child(m)
			m.global_position = pos
			_konfig_husk_pegun(m)
		"boss":
			m = BOSS.instantiate()
			ibu.add_child(m)
			m.global_position = pos
			m.set("jarak_jaga", -1.0)
			m.set("jarak_serang", -1.0)
			m.set("jarak_lepas", -1.0)
			m.set("jarak_lepas_player", -1.0)
			m.set("jarak_kawasan", -1.0)
		"lebah":
			m = LEBAH.instantiate()
			ibu.add_child(m)
			m.global_position = pos
			m.set("kelajuan_ziarah", 0.0)
			m.set("kelajuan_kejar", 0.0)
			m.set("kelajuan_pulang", 0.0)
		"piranha":
			m = PIRANHA.instantiate()
			ibu.add_child(m)
			m.global_position = pos
			m.set("detection_radius", 0.0)
			m.set("chase_speed", 0.0)
			m.set("wander_speed", 0.0)
			m.set("home_speed", 0.0)
			m.set("max_radius", 99999.0)
		"putter":
			m = PUTTER.instantiate()
			ibu.add_child(m)
			m.global_position = pos
			m.set("wander_speed", 0.0)
			m.set("home_speed", 0.0)
			var atk = m.get_node_or_null("AttackComponent")
			if atk != null:
				atk.set("detection_radius", -1.0)
		"fish":
			m = GALAXY_FISH.instantiate()
			ibu.add_child(m)
			m.global_position = pos
			m.set("wander_speed", 0.0)
			m.set("flee_speed", 0.0)
			m.set("detection_radius", 0.0)
		"semut":
			m = SEMUT.instantiate()
			ibu.add_child(m)
			m.global_position = pos
			m.set("kelajuan", 0.0)
			m.set("kelajuan_kejar", 0.0)
			m.set("jarak_aggro", -1.0)
			m.set("jarak_serang", -1.0)
		_:
			return null
	return m


func _buang_proyektil() -> void:
	for anak in get_children():
		if not (anak is Node):
			continue
		var skrip = anak.get_script()
		if skrip == null:
			continue
		var laluan := str(skrip.resource_path)
		if laluan.ends_with("/HuskLurker/lendir.gd") \
				or laluan.ends_with("/AquaHuskMiniBoss/lendir_boss.gd") \
				or laluan.ends_with("/Lebah/SengatRatu.gd"):
			anak.queue_free()
	await _tunggu_fizik(2)


func _bersih_pemain_mob(pemain: Node, mob: Node) -> void:
	if pemain != null and is_instance_valid(pemain):
		if pemain.is_in_group("Player"):
			pemain.remove_from_group("Player")
		pemain.queue_free()
	if mob != null and is_instance_valid(mob):
		mob.queue_free()
	await _tunggu_fizik(3)
	await _buang_proyektil()


func _gerak_pemain_lurus(pemain: CharacterBody2D, bingkai: int = 80) -> float:
	var x_maks: float = -99999.0
	for i in bingkai:
		pemain.velocity = Vector2(80.0, 0.0)
		pemain.move_and_slide()
		await get_tree().physics_frame
		x_maks = maxf(x_maks, pemain.global_position.x)
	return x_maks


# ==========================================================
# SP
# ==========================================================
func _uji_lalu_sp() -> void:
	var senarai := ["husk", "raider", "boss", "lebah", "piranha", "putter", "fish", "semut"]
	for jenis in senarai:
		var pemain := _buat_pemain(self, Vector2.ZERO)
		var mob := _buat_mob_pegun(jenis, Vector2(60.0, 0.0))
		await _tunggu_fizik(4)
		var pos_awal: Vector2 = mob.global_position
		var x_maks: float = await _gerak_pemain_lurus(pemain, 80)
		_semak(x_maks > 85.0,
			"SP %s: pemain menembusi mob (x maks %.1f px)" % [jenis, x_maks])
		_semak(mob.global_position.distance_to(pos_awal) < 1.5,
			"SP %s: mob tidak tersorong oleh pemain (gerak %.3f px)" % [
				jenis, mob.global_position.distance_to(pos_awal)])
		await _bersih_pemain_mob(pemain, mob)


func _uji_mob_serang_sp() -> void:
	# Husk: lendir mesti kena player walaupun collision badan dibuang.
	var pemain := _buat_pemain(self, Vector2(75.0, 0.0))
	var husk: CharacterBody2D = HUSK.instantiate()
	husk.set("zona_batas", Rect2(-9000.0, -9000.0, 18000.0, 18000.0))
	husk.set("pintu_masuk", Vector2(0.0, 99999.0))
	husk.set("jarak_pintu", 1.0)
	husk.set("max_radius", 99999.0)
	husk.set("detection_radius", 220.0)
	husk.set("jarak_tembak", 150.0)
	husk.set("cooldown_tembak", 0.6)
	add_child(husk)
	husk.global_position = Vector2.ZERO
	await _tunggu(1400)
	_semak(pemain.hc.kena > 0, "SP husk: masih serang player (kena %d)" % pemain.hc.kena)
	await _bersih_pemain_mob(pemain, husk)

	# Raider: lendir player.
	pemain = _buat_pemain(self, Vector2(75.0, 0.0))
	var raider: CharacterBody2D = RAIDER.instantiate()
	raider.set("muncul_terus", true)
	raider.set("mod_penyerang", true)
	raider.set("posisi_pangkalan", Vector2(99999.0, 99999.0))
	raider.set("zona_batas", Rect2(-9000.0, -9000.0, 18000.0, 18000.0))
	raider.set("max_radius", 99999.0)
	raider.set("detection_radius", 220.0)
	raider.set("jarak_tembak", 150.0)
	add_child(raider)
	raider.global_position = Vector2.ZERO
	await _tunggu(1400)
	_semak(pemain.hc.kena > 0, "SP raider: masih serang player (kena %d)" % pemain.hc.kena)
	await _bersih_pemain_mob(pemain, raider)

	# Boss: volley lendir.
	pemain = _buat_pemain(self, Vector2(100.0, 0.0))
	var boss: CharacterBody2D = BOSS.instantiate()
	boss.set("jarak_jaga", 220.0)
	boss.set("jarak_serang", 320.0)
	boss.set("telegraf_tembak", 0.05)
	boss.set("bilangan_peluru", 1)
	boss.set("serakan_peluru", 0.0)
	boss.set("cooldown_tembak", 0.4)
	add_child(boss)
	boss.global_position = Vector2.ZERO
	await _tunggu(1700)
	_semak(pemain.hc.kena > 0, "SP boss: masih serang player (kena %d)" % pemain.hc.kena)
	await _bersih_pemain_mob(pemain, boss)

	# Lebah: sengatan melee.
	pemain = _buat_pemain(self, Vector2(25.0, 0.0))
	var lebah: CharacterBody2D = LEBAH.instantiate()
	lebah.set("kelajuan_ziarah", 0.0)
	lebah.set("kelajuan_pulang", 0.0)
	lebah.set("masa_bersedia", 0.05)
	lebah.set("jeda_sengat", 0.1)
	add_child(lebah)
	lebah.global_position = Vector2.ZERO
	lebah.set("_masa_sengat", 0.0)
	lebah.call("jadi_marah", 10.0)
	await _tunggu(1400)
	_semak(pemain.hc.kena > 0, "SP lebah: masih serang player (kena %d)" % pemain.hc.kena)
	await _bersih_pemain_mob(pemain, lebah)

	# Piranha: gigitan.
	pemain = _buat_pemain(self, Vector2(12.0, 0.0))
	var piranha: CharacterBody2D = PIRANHA.instantiate()
	add_child(piranha)
	piranha.global_position = Vector2.ZERO
	await _tunggu(700)
	_semak(pemain.hc.kena > 0, "SP piranha: masih serang player (kena %d)" % pemain.hc.kena)
	await _bersih_pemain_mob(pemain, piranha)

	# PutterFish: gigitan + cooldown (bukan setiap physics frame).
	pemain = _buat_pemain(self, Vector2(5.0, 0.0))
	var putter: CharacterBody2D = PUTTER.instantiate()
	add_child(putter)
	putter.global_position = Vector2.ZERO
	putter.set("wander_speed", 0.0)
	putter.set("home_speed", 0.0)
	await _tunggu(2400)
	var kena_putter: int = pemain.hc.kena
	var masa: Array = pemain.hc.masa
	var jarak_min: float = 99999.0
	for i in range(1, masa.size()):
		jarak_min = minf(jarak_min, float(int(masa[i]) - int(masa[i - 1])))
	_semak(kena_putter >= 2 and kena_putter <= 3,
		"SP putter: damage ikut cooldown dalam 2.4s (%d kena, bukan setiap frame)" % kena_putter)
	_semak(masa.size() < 2 or jarak_min >= 800.0,
		"SP putter: jeda antara gigitan >= 0.8s (min %.0f ms)" % jarak_min)
	await _bersih_pemain_mob(pemain, putter)

	# Semut: serangan melee masih berfungsi.
	pemain = _buat_pemain(self, Vector2(15.0, 0.0))
	var semut: CharacterBody2D = SEMUT.instantiate()
	add_child(semut)
	semut.global_position = Vector2.ZERO
	await _tunggu(700)
	_semak(pemain.hc.kena > 0, "SP semut: masih serang player (kena %d)" % pemain.hc.kena)
	await _bersih_pemain_mob(pemain, semut)


func _uji_sp() -> void:
	await _uji_lalu_sp()
	await _uji_mob_serang_sp()


# ==========================================================
# MP: klien (cermin) + server (proksi & semakan posisi)
# ==========================================================
func _ada_exception(a: PhysicsBody2D, b: PhysicsBody2D) -> bool:
	if a == null or b == null or not is_instance_valid(a) or not is_instance_valid(b):
		return false
	return a.get_collision_exceptions().has(b) and b.get_collision_exceptions().has(a)

func _lepas_exception_mob(proksi: PhysicsBody2D, mob: Node) -> void:
	if proksi == null or not is_instance_valid(proksi) or mob == null or not is_instance_valid(mob):
		return
	if mob is PhysicsBody2D:
		proksi.remove_collision_exception_with(mob)
		(mob as PhysicsBody2D).remove_collision_exception_with(proksi)
	var ph := mob.get_node_or_null("Penghalang")
	if ph != null and ph is PhysicsBody2D:
		proksi.remove_collision_exception_with(ph)
		(ph as PhysicsBody2D).remove_collision_exception_with(proksi)


func _uji_mp_klien() -> void:
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	NetworkManager.user_id = "1"
	var ibu := Node2D.new()
	ibu.name = "IbuMP"
	add_child(ibu)
	var ysort := Node2D.new()
	ysort.name = "Y_Sort_Container"
	ibu.add_child(ysort)
	var mw := Node.new()
	mw.name = "MultiplayerWorld"
	mw.set_script(MW_SCRIPT)
	ibu.add_child(mw)
	await _tunggu_fizik(2)
	mw.set_physics_process(false)
	mw.set_process(false)

	var senarai := ["husk", "raider", "boss", "lebah", "piranha", "putter", "fish", "semut"]
	for jenis in senarai:
		var pemain := _buat_pemain(self, Vector2.ZERO)
		var id: String = "uji_" + str(jenis)
		mw.call("_spawn_musuh", id, jenis, Vector2(60.0, 0.0), 0.0, 10, {})
		await _tunggu_fizik(4)
		var mobs: Dictionary = mw.get("_musuh")
		var mob = mobs.get(id)
		_semak(mob != null and is_instance_valid(mob),
			"MP klien %s: cermin mob dicipta" % jenis)
		if mob != null and is_instance_valid(mob):
			var x_maks: float = await _gerak_pemain_lurus(pemain, 80)
			_semak(x_maks > 85.0,
				"MP klien %s: pemain menembusi cermin mob (x maks %.1f px)" % [jenis, x_maks])
			_semak(_ada_exception(mob, pemain),
				"MP klien %s: exception dua hala pemain-cermin mob wujud" % jenis)
		if pemain.is_in_group("Player"):
			pemain.remove_from_group("Player")
		pemain.queue_free()
		mw.call("_buang_musuh", id)
		await _tunggu_fizik(4)
	ibu.queue_free()
	await _tunggu_fizik(3)


func _uji_mp_server() -> void:
	NetworkManager.aktif = true
	NetworkManager.mod_server = true
	var proksi: CharacterBody2D = PROKSI_PEMAIN.new()
	add_child(proksi)
	proksi.global_position = Vector2(60.0, 0.0)
	await _tunggu_fizik(2)

	var senarai := ["husk", "raider", "boss", "lebah", "piranha", "putter", "fish", "semut"]
	for jenis in senarai:
		var mob := _buat_mob_pegun(jenis, Vector2(0.0, 0.0))
		await _tunggu_fizik(4)
		_semak(_ada_exception(mob, proksi),
			"MP server %s: exception dua hala proksi-mob wujud" % jenis)
		# Proksi server berada layer 1, mask 0. Mob mesti menembusinya apabila
		# bergerak (sama seperti pemain SP).
		mob.set_physics_process(false)
		mob.velocity = Vector2.ZERO
		mob.global_position = Vector2.ZERO
		proksi.global_position = Vector2(60.0, 0.0)
		await _tunggu_fizik(1)
		var x_maks: float = -99999.0
		for i in 80:
			mob.velocity = Vector2(80.0, 0.0)
			mob.move_and_slide()
			await get_tree().physics_frame
			x_maks = maxf(x_maks, mob.global_position.x)
		_semak(x_maks > 85.0,
			"MP server %s: mob tidak terhalang oleh proksi pemain (x maks %.1f px)" % [jenis, x_maks])
		if proksi.is_in_group("Player"):
			proksi.remove_from_group("Player")
		_lepas_exception_mob(proksi, mob)
		mob.queue_free()
		await _tunggu_fizik(3)
		proksi.add_to_group("Player")
		proksi.global_position = Vector2(60.0, 0.0)

	proksi.remove_from_group("Player")
	proksi.queue_free()
	await _tunggu_fizik(2)

	# Semakan posisi server: mob/Penghalang tidak lagi menghalang, tetapi
	# proksi pemain lain dan kapal masih menghalang.
	var husk: CharacterBody2D = _buat_mob_pegun("husk", Vector2(1000.0, 1000.0))
	await _tunggu_fizik(2)
	var srv = load("res://server/server_dunia.gd").new()
	srv.set("_dunia", self)
	_semak(not bool(srv.call("_pemain_pos_bertindih", Vector2(1000.0, 1000.0), 999)),
		"MP server: posisi bertindih husk/Penghalang tidak lagi ditolak")
	husk.queue_free()
	await _tunggu_fizik(2)

	var pemain_lain := CharacterBody2D.new()
	pemain_lain.name = "PemainLainUji"
	pemain_lain.add_to_group("PemainServer")
	pemain_lain.collision_layer = 1
	pemain_lain.collision_mask = 0
	var bentuk_p := CollisionShape2D.new()
	var kapsul := CapsuleShape2D.new()
	kapsul.radius = 6.0
	kapsul.height = 18.0
	bentuk_p.shape = kapsul
	pemain_lain.add_child(bentuk_p)
	add_child(pemain_lain)
	pemain_lain.global_position = Vector2(2000.0, 2000.0)
	var kapal := StaticBody2D.new()
	kapal.name = "KapalUji"
	kapal.add_to_group("Spaceship")
	kapal.collision_layer = 2
	kapal.collision_mask = 0
	var bentuk_k := CollisionShape2D.new()
	var bulatan := CircleShape2D.new()
	bulatan.radius = 16.0
	bentuk_k.shape = bulatan
	kapal.add_child(bentuk_k)
	add_child(kapal)
	kapal.global_position = Vector2(3000.0, 3000.0)
	await _tunggu_fizik(2)
	_semak(bool(srv.call("_pemain_pos_bertindih", Vector2(2000.0, 2000.0), 999)),
		"MP server: player-player masih ditolak")
	_semak(bool(srv.call("_pemain_pos_bertindih", Vector2(3000.0, 3000.0), 999)),
		"MP server: player-kapal masih ditolak")
	srv.free()
	pemain_lain.queue_free()
	kapal.queue_free()
	await _tunggu_fizik(2)


func _uji_mp() -> void:
	await _uji_mp_klien()
	await _uji_mp_server()
	NetworkManager.aktif = false
	NetworkManager.mod_server = false


func _jalan() -> void:
	if mp_mode:
		await _uji_mp()
		_semak(lulus, "semua ujian player tembus mob MP lulus")
		print("MOD=MP LULUS=%s" % str(lulus))
	else:
		await _uji_sp()
		_semak(lulus, "semua ujian player tembus mob SP lulus")
		print("MOD=SP LULUS=%s" % str(lulus))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
