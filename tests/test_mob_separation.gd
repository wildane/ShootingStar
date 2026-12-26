extends Node2D

## Ujian separation lembut mob (SP & MP):
## - Dua mob kecil hampir satu titik berpisah sendiri selepas beberapa detik
##   (bukan collision fizik mob-mob; semut tidak berlanggar sesama sendiri).
## - Boss AquaHusk dan Ratu tidak ditolak langsung; berat Raider > berat kecil.
## - Mob yang menyerang/dash tidak ditolak keluar dari tempat; mob kecil masih
##   menyerang sasaran.
## - MP: server mengira separation yang sama; klien tidak mengira separation
##   (posisi ikut snapshot server).

const SEMUT := preload("res://scene/biome/koloni_ant/semut_worker.tscn")
const BOSS := preload("res://scene/Mob/AquaHuskMiniBoss/AquaHuskMiniBoss.tscn")
const LEBAH := preload("res://scene/Mob/Lebah/LebahPekerja.tscn")
const LEBAH_RATU := preload("res://scene/Mob/Lebah/LebahRatu.tscn")
const RAIDER := preload("res://scene/Mob/HuskLurkerRaider/HuskLurkerRaider.tscn")
const PIRANHA := preload("res://scene/Mob/Piranha/Piranha.tscn")

var lulus: bool = true

class HSUji extends Node:
	var kena: int = 0
	var is_dead: bool = false

	func take_damage(_jumlah: float) -> void:
		kena += 1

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
	if get_tree().current_scene == null:
		get_tree().current_scene = self
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu_fizik(n: int = 1) -> void:
	for i in n:
		await get_tree().physics_frame


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame


## Semut diletak dalam wadah sendiri supaya _home ikut posisi wadah; kelajuan
## patrol 0 supaya pergerakan yang diukur ialah separation sahaja.
func _buat_semut(pos: Vector2, benih: int = 1, aggro: float = -1.0, serang: float = -1.0) -> CharacterBody2D:
	var wadah := Node2D.new()
	add_child(wadah)
	wadah.global_position = pos
	var s: CharacterBody2D = SEMUT.instantiate()
	s.set("benih", benih)
	s.set("kelajuan", 0.0)
	s.set("kelajuan_kejar", 0.0)
	s.set("jarak_aggro", aggro)
	s.set("jarak_serang", serang)
	wadah.add_child(s)
	s.global_position = pos
	s.set("_masa_bunyi_idle", 9999.0)
	return s


func _buat_pemain(pos: Vector2) -> PemainUji:
	var p := PemainUji.new()
	add_child(p)
	p.global_position = pos
	return p


func _bersih(nod: Node) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	if nod.get_parent() != null:
		nod.get_parent().queue_free()
	else:
		nod.queue_free()
	await _tunggu_fizik(3)


func _uji_berat() -> void:
	var raider: CharacterBody2D = RAIDER.instantiate()
	raider.set("muncul_terus", true)
	raider.set("mod_penyerang", false)
	raider.set("posisi_pangkalan", Vector2(99999.0, 99999.0))
	add_child(raider)
	raider.global_position = Vector2(0.0, 0.0)
	var lebah: CharacterBody2D = LEBAH.instantiate()
	add_child(lebah)
	lebah.global_position = Vector2(80.0, 0.0)
	var ratu: CharacterBody2D = LEBAH_RATU.instantiate()
	ratu.set("kelajuan_ziarah", 0.0)
	ratu.set("kelajuan_pulang", 0.0)
	add_child(ratu)
	ratu.global_position = Vector2(160.0, 0.0)
	var boss: CharacterBody2D = BOSS.instantiate()
	boss.set("jarak_jaga", -1.0)
	boss.set("jarak_serang", -1.0)
	boss.set("jarak_lepas", -1.0)
	boss.set("jarak_lepas_player", -1.0)
	add_child(boss)
	boss.global_position = Vector2(240.0, 0.0)
	var semut := _buat_semut(Vector2(320.0, 0.0))
	await _tunggu_fizik(4)

	var b_raider: float = JenisMob.berat_pisah(raider)
	var b_lebah: float = JenisMob.berat_pisah(lebah)
	var b_semut: float = JenisMob.berat_pisah(semut)
	_semak(JenisMob.berat_pisah(boss) == 0.0, "Berat boss AquaHusk = 0 (tidak ditolak)")
	_semak(JenisMob.berat_pisah(ratu) == 0.0, "Berat Ratu = 0 (tidak ditolak)")
	_semak(b_raider > b_lebah and b_raider > b_semut,
		"Berat Raider (%.2f) > lebah (%.2f)/semut (%.2f)" % [b_raider, b_lebah, b_semut])
	_semak(b_lebah > 0.0 and b_lebah <= 0.35,
		"Berat lebah kecil sedikit (%.2f)" % b_lebah)

	raider.queue_free()
	lebah.queue_free()
	ratu.queue_free()
	boss.queue_free()
	await _bersih(semut)


func _uji_dua_mob_berpisah() -> void:
	var a := _buat_semut(Vector2(0.0, 0.0), 1)
	var b := _buat_semut(Vector2(2.0, 0.0), 2)
	await _tunggu_fizik(3)
	var jarak_awal: float = a.global_position.distance_to(b.global_position)
	await _tunggu(2200)
	var jarak_akhir: float = a.global_position.distance_to(b.global_position)
	_semak(jarak_awal < 4.0, "SP dua mob bermula hampir satu titik (jarak %.2f px)" % jarak_awal)
	_semak(jarak_akhir > 12.0,
		"SP dua mob kecil berpisah selepas beberapa detik (%.2f -> %.2f px)" % [jarak_awal, jarak_akhir])
	_semak(a.global_position.distance_to(Vector2(0.0, 0.0)) > 2.0
			and b.global_position.distance_to(Vector2(2.0, 0.0)) > 2.0,
		"SP kedua-dua mob bergerak menjauhi jiran")
	# Selepas berpisah, tiada tolakan berterusan yang menyebabkan hanyut.
	var pos_a: Vector2 = a.global_position
	var pos_b: Vector2 = b.global_position
	await _tunggu(500)
	_semak(a.global_position.distance_to(pos_a) < 1.5 and b.global_position.distance_to(pos_b) < 1.5,
		"SP separation berhenti apabila jarak cukup (tidak hanyut)")
	await _bersih(a)
	await _bersih(b)


func _uji_boss_ratu_tidak_ditolak() -> void:
	var boss: CharacterBody2D = BOSS.instantiate()
	boss.set("jarak_jaga", -1.0)
	boss.set("jarak_serang", -1.0)
	boss.set("jarak_lepas", -1.0)
	boss.set("jarak_lepas_player", -1.0)
	add_child(boss)
	boss.global_position = Vector2(0.0, 0.0)
	var s1 := _buat_semut(Vector2(2.0, 0.0), 1)
	await _tunggu_fizik(3)
	var pos_boss: Vector2 = boss.global_position
	var pos_s1: Vector2 = s1.global_position
	await _tunggu(1600)
	_semak(boss.global_position.distance_to(pos_boss) < 0.01,
		"SP boss AquaHusk tidak ditolak oleh mob kecil (gerak %.4f px)" % boss.global_position.distance_to(pos_boss))
	_semak(s1.global_position.distance_to(pos_s1) > 2.0,
		"SP mob kecil ditolak menjauhi boss (gerak %.2f px)" % s1.global_position.distance_to(pos_s1))
	boss.queue_free()
	await _bersih(s1)

	var ratu: CharacterBody2D = LEBAH_RATU.instantiate()
	ratu.set("kelajuan_ziarah", 0.0)
	ratu.set("kelajuan_kejar", 0.0)
	ratu.set("kelajuan_pulang", 0.0)
	add_child(ratu)
	ratu.global_position = Vector2(0.0, 300.0)
	var s2 := _buat_semut(Vector2(2.0, 300.0), 2)
	await _tunggu_fizik(3)
	var pos_ratu: Vector2 = ratu.global_position
	var pos_s2: Vector2 = s2.global_position
	await _tunggu(1600)
	_semak(ratu.global_position.distance_to(pos_ratu) < 0.01,
		"SP Ratu tidak ditolak oleh mob kecil (gerak %.4f px)" % ratu.global_position.distance_to(pos_ratu))
	_semak(s2.global_position.distance_to(pos_s2) > 2.0,
		"SP mob kecil ditolak menjauhi Ratu (gerak %.2f px)" % s2.global_position.distance_to(pos_s2))
	ratu.queue_free()
	await _bersih(s2)


func _uji_serang_dan_dash() -> void:
	# Semut menyerang pemain; semut jiran bertindih tidak boleh menolaknya.
	var pemain := _buat_pemain(Vector2(20.0, 600.0))
	var penyerang := _buat_semut(Vector2(0.0, 600.0), 1, 240.0, 40.0)
	var jiran := _buat_semut(Vector2(2.0, 600.0), 2)
	await _tunggu_fizik(3)
	var pos_penyerang: Vector2 = penyerang.global_position
	var pos_jiran: Vector2 = jiran.global_position
	await _tunggu(1200)
	_semak(pemain.hc.kena > 0,
		"SP semut kecil masih menyerang sasaran (%d kena)" % pemain.hc.kena)
	_semak(penyerang.global_position.distance_to(pos_penyerang) < 0.01,
		"SP semut yang menyerang tidak ditolak keluar dari tempat (gerak %.4f px)" % penyerang.global_position.distance_to(pos_penyerang))
	_semak(jiran.global_position.distance_to(pos_jiran) > 1.0,
		"SP jiran tetap ditolak menjauhi penyerang (gerak %.2f px)" % jiran.global_position.distance_to(pos_jiran))
	if pemain.is_in_group("Player"):
		pemain.remove_from_group("Player")
	pemain.queue_free()
	await _bersih(penyerang)
	await _bersih(jiran)

	# Piranha semasa dash: tidak ditolak walaupun ada jiran bertindih.
	var piranha: CharacterBody2D = PIRANHA.instantiate()
	piranha.set("max_radius", 99999.0)
	piranha.set("detection_radius", 0.0)
	add_child(piranha)
	piranha.global_position = Vector2(0.0, 900.0)
	await _tunggu_fizik(2)
	piranha.set("is_attacking_dash", true)
	var jiran2 := _buat_semut(Vector2(2.0, 900.0), 3)
	await _tunggu_fizik(3)
	var pos_piranha: Vector2 = piranha.global_position
	await _tunggu(500)
	_semak(piranha.global_position.distance_to(pos_piranha) < 0.01,
		"SP piranha semasa dash tidak ditolak (gerak %.4f px)" % piranha.global_position.distance_to(pos_piranha))
	piranha.queue_free()
	await _bersih(jiran2)


func _uji_mp() -> void:
	NetworkManager.aktif = true
	NetworkManager.mod_server = true
	var a := _buat_semut(Vector2(0.0, 1200.0), 1)
	var b := _buat_semut(Vector2(2.0, 1200.0), 2)
	await _tunggu_fizik(3)
	var jarak_awal: float = a.global_position.distance_to(b.global_position)
	await _tunggu(2200)
	var jarak_server: float = a.global_position.distance_to(b.global_position)
	_semak(jarak_server > 12.0,
		"MP server: dua mob tidak bertindih (%.2f -> %.2f px)" % [jarak_awal, jarak_server])
	await _bersih(a)
	await _bersih(b)

	# Klien MP: separation tidak dikira (mob ikut snapshot server).
	NetworkManager.mod_server = false
	var c := _buat_semut(Vector2(0.0, 1500.0), 1)
	var d := _buat_semut(Vector2(2.0, 1500.0), 2)
	await _tunggu_fizik(3)
	var jarak_klien_awal: float = c.global_position.distance_to(d.global_position)
	await _tunggu(600)
	var jarak_klien_akhir: float = c.global_position.distance_to(d.global_position)
	_semak(absf(jarak_klien_akhir - jarak_klien_awal) < 0.5,
		"MP klien: separation tidak dijalankan (jarak %.2f -> %.2f px)" % [jarak_klien_awal, jarak_klien_akhir])
	await _bersih(c)
	await _bersih(d)
	NetworkManager.aktif = false
	NetworkManager.mod_server = false


func _jalan() -> void:
	await _uji_berat()
	await _uji_dua_mob_berpisah()
	await _uji_boss_ratu_tidak_ditolak()
	await _uji_serang_dan_dash()
	await _uji_mp()
	_semak(lulus, "semua ujian separation lembut mob lulus")
	print("LULUS=%s" % str(lulus))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
