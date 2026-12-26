extends Node2D

## Ujian headless animasi masuk objek (SP + MP klien + server):
## - Semua bunyi masuk lembut berdaftar dalam Sfx.
## - Spawner mob: mob dapat animasi (fade/skala lembut), fasa selesai, kemudian
##   HP dan combat kekal berfungsi.
## - Meteorit: animasi jatuh + habuk, tidak boleh dilombong semasa jatuh,
##   boleh dilombong selepas siap; tiada nod tambahan dalam Container.
## - Mayat (boleh harvest): pudar/skala lembut dan siap.
## - Hiasan: fade lembut tanpa ubah skala/posisi.
## - Had emitter habuk aktif <= 6 dan kembali 0 selepas siap.
## - MP: server set kunci sahaja tanpa visual; klien mainkan animasi untuk
##   cermin mob dan meteorit.

const AnimasiMasukRef := preload("res://scene/kesan/AnimasiMasuk.gd")
const KesanMasukRef := preload("res://scene/kesan/KesanMasuk.gd")
const HUSK := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")
const METEORIT := preload("res://scene/meteorite/meteoritecluster.tscn")
const MAYAT := preload("res://scene/Mob/MayatHusk.tscn")
const MOB_SPAWNER := preload("res://scene/Mob/MobSpawner.tscn")
const METEOR_SPAWNER := preload("res://scene/meteorite/MeteoriteSpawner.tscn")
const MW_SCRIPT := preload("res://scene/level_3/MultiplayerWorld.gd")
const BUNYI_MASUK: Array = [
	"masuk_tanah", "masuk_terbang", "masuk_ikan", "masuk_semut",
	"masuk_meteor", "masuk_hias", "masuk_tuai",
]

var lulus: bool = true


func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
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


func _ada_kesan(nod: Node) -> bool:
	for c in nod.get_children():
		if c.get_script() == KesanMasukRef:
			return true
	return false


func _jalan() -> void:
	await get_tree().process_frame
	# --- 1) Bunyi masuk lembut ---
	var aliran: Dictionary = Sfx.get("_aliran")
	var semua_ada: bool = true
	for nama in BUNYI_MASUK:
		if not aliran.has(nama):
			semua_ada = false
			print("  bunyi tiada: ", nama)
	_semak(semua_ada, "semua 7 bunyi masuk lembut berdaftar dalam Sfx")
	var metrik0: Dictionary = Sfx.metrik_audio()
	Sfx.mainkan_di("masuk_tanah", Vector2.ZERO, -15.0)
	var metrik1: Dictionary = Sfx.metrik_audio()
	_semak(int(metrik1.get("diputar", 0)) > int(metrik0.get("diputar", 0)),
		"bunyi masuk dimainkan melalui mainkan_di")

	# --- 2) Spawner mob (Husk) ---
	var sp: Area2D = MOB_SPAWNER.instantiate()
	sp.set("is_loaded_from_save", true)
	sp.set("mob_scene", HUSK)
	sp.set("spawner_id", "UjiAnimasiMob")
	sp.set("kawasan_spawn", [Rect2(400.0, 400.0, 160.0, 160.0)] as Array[Rect2])
	add_child(sp)
	sp.global_position = Vector2(480.0, 480.0)
	await get_tree().physics_frame
	sp.set("target_count", 1)
	sp.call("spawn_mob")
	await get_tree().process_frame
	await get_tree().process_frame
	var anak: Array = sp.get_node("Container").get_children()
	var mob: Node2D = anak[0] if not anak.is_empty() else null
	_semak(mob != null and AnimasiMasukRef.sedang_masuk(mob),
		"spawner mob: mob baharu dalam fasa masuk")
	_semak(mob != null and _ada_kesan(mob) and mob.modulate.a < 0.95,
		"spawner mob: animasi lembut mengubah alpha (%.2f)" % (mob.modulate.a if mob else -1.0))
	var hp0: int = int(mob.get("hp")) if mob != null else -1
	var lapisan0: int = mob.collision_layer if mob != null else -1
	await _tunggu(760)
	_semak(mob != null and not AnimasiMasukRef.sedang_masuk(mob)
			and not _ada_kesan(mob) and absf(mob.modulate.a - 1.0) < 0.01,
		"spawner mob: animasi tamat dan alpha pulih")
	_semak(mob != null and int(mob.get("hp")) == hp0 and mob.collision_layer == lapisan0
			and int(hp0) > 0,
		"spawner mob: HP dan collision tidak berubah (%d, layer %d)" % [hp0, lapisan0])
	if mob != null:
		mob.call("take_damage", 1)
		_semak(int(mob.get("hp")) == hp0 - 1,
			"spawner mob: boleh diserang selepas animasi siap")
	sp.queue_free()
	await _tunggu(80)

	# --- 3) Meteorit: jatuh, habuk, kunci sementara ---
	var spm: Area2D = METEOR_SPAWNER.instantiate()
	spm.set("is_loaded_from_save", true)
	spm.set("meteorite_scene", METEORIT)
	spm.set("spawn_radius", 100.0)
	spm.set("spawner_id", "UjiAnimasiMeteor")
	add_child(spm)
	spm.global_position = Vector2(-600.0, -600.0)
	await get_tree().physics_frame
	spm.call("spawn_meteorite_at_position", Vector2(-600.0, -600.0))
	await get_tree().process_frame
	var bekas: Node = spm.get_node("Container")
	_semak(bekas.get_child_count() == 1, "meteorit: tiada nod tambahan dalam Container")
	var met: Node2D = bekas.get_child(0) as Node2D if bekas.get_child_count() > 0 else null
	_semak(met != null and AnimasiMasukRef.sedang_masuk(met) and _ada_kesan(met),
		"meteorit: fasa jatuh + kesan masuk aktif")
	if met != null:
		var hp_met0: int = int(met.get("hp"))
		met.call("take_damage")
		_semak(int(met.get("hp")) == hp_met0 and int(met.get("jumlah_dilombong")) == 0,
			"meteorit: tidak boleh dilombong semasa animasi jatuh")
	await _tunggu(800)
	_semak(met != null and not AnimasiMasukRef.sedang_masuk(met)
			and not _ada_kesan(met) and absf(met.modulate.a - 1.0) < 0.01,
		"meteorit: animasi tamat, alpha pulih")
	if met != null:
		var hp_met1: int = int(met.get("hp"))
		met.call("take_damage")
		_semak(int(met.get("hp")) == hp_met1 - 2,
			"meteorit: boleh dilombong selepas animasi siap")
	spm.queue_free()
	await _tunggu(80)

	# --- 4) Had emitter habuk ---
	for i in 12:
		KesanMasukRef._cipta_habuk(Vector2(i * 10.0, 0.0), self)
	_semak(KesanMasukRef.emitter_aktif() <= KesanMasukRef.HAD_EMITTER_AKTIF,
		"had emitter habuk aktif <= %d (%d)" % [KesanMasukRef.HAD_EMITTER_AKTIF,
			KesanMasukRef.emitter_aktif()])
	await _tunggu(1400)
	_semak(KesanMasukRef.emitter_aktif() == 0,
		"emitter habuk dilepas selepas siap (%d)" % KesanMasukRef.emitter_aktif())

	# --- 5) Mayat (boleh harvest) ---
	var mayat: Node2D = MAYAT.instantiate()
	add_child(mayat)
	mayat.global_position = Vector2(900.0, 900.0)
	AnimasiMasukRef.mainkan(mayat, AnimasiMasukRef.JENIS_MAYAT)
	await get_tree().process_frame
	_semak(AnimasiMasukRef.sedang_masuk(mayat) and _ada_kesan(mayat),
		"mayat: animasi masuk aktif")
	await _tunggu(500)
	_semak(not AnimasiMasukRef.sedang_masuk(mayat) and not _ada_kesan(mayat)
			and absf(mayat.modulate.a - 1.0) < 0.01,
		"mayat: animasi masuk tamat")
	mayat.queue_free()
	await _tunggu(50)

	# --- 6) Hiasan: fade lembut tanpa ubah skala/posisi ---
	var bekas_hias := Node2D.new()
	add_child(bekas_hias)
	bekas_hias.global_position = Vector2(1200.0, 0.0)
	var spr_a := Sprite2D.new()
	var spr_b := Sprite2D.new()
	var skala_a := Vector2(0.4, 0.4)
	spr_a.scale = skala_a
	bekas_hias.add_child(spr_a)
	bekas_hias.add_child(spr_b)
	var pos_b := spr_b.position
	AnimasiMasukRef.mainkan_hiasan([spr_a, spr_b], bekas_hias.global_position)
	_semak(spr_a.self_modulate.a < 0.05 and spr_b.self_modulate.a < 0.05,
		"hiasan: mula pudar (self_modulate alpha rendah)")
	await _tunggu(750)
	_semak(absf(spr_a.self_modulate.a - 1.0) < 0.02 and absf(spr_b.self_modulate.a - 1.0) < 0.02,
		"hiasan: fade siap ke alpha penuh")
	_semak(spr_a.scale.distance_to(skala_a) < 0.0001 and spr_b.position.distance_to(pos_b) < 0.0001,
		"hiasan: skala dan posisi tidak berubah")
	bekas_hias.queue_free()
	await _tunggu(50)

	# --- 7) Server MP: kunci set, tiada visual/bunyi tempatan ---
	NetworkManager.mod_server = true
	var husk_srv: Node2D = HUSK.instantiate()
	add_child(husk_srv)
	AnimasiMasukRef.mainkan(husk_srv, AnimasiMasukRef.JENIS_MOB_TANAH)
	await get_tree().process_frame
	_semak(AnimasiMasukRef.sedang_masuk(husk_srv) and not _ada_kesan(husk_srv)
			and absf(husk_srv.modulate.a - 1.0) < 0.01,
		"MP server: kunci masa set tetapi tiada animasi dimainkan di server")
	husk_srv.queue_free()
	NetworkManager.mod_server = false
	await _tunggu(30)

	# --- 8) Klien MP: cermin mob + meteorit ada animasi masuk ---
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	NetworkManager.user_id = "1"
	var ibu := Node2D.new()
	ibu.name = "IbuMPAnim"
	add_child(ibu)
	var ysort := Node2D.new()
	ysort.name = "Y_Sort_Container"
	ibu.add_child(ysort)
	var mw := Node.new()
	mw.name = "MultiplayerWorld"
	mw.set_script(MW_SCRIPT)
	ibu.add_child(mw)
	await _tunggu(60)
	mw.set_physics_process(false)
	mw.set_process(false)
	mw.call("_spawn_musuh", "a_lebah", "lebah", Vector2(40.0, 0.0), 0.0, 10, {})
	mw.call("_spawn_musuh", "a_fish", "fish", Vector2(80.0, 0.0), 0.0, 5, {})
	mw.call("_spawn_musuh", "a_husk", "husk", Vector2(120.0, 0.0), 0.0, 3, {})
	mw.call("_spawn_meteorit", "9", Vector2(-300.0, 0.0), 0.0, 10)
	await get_tree().process_frame
	await get_tree().process_frame
	var musuh: Dictionary = mw.get("_musuh")
	var lebah = musuh.get("a_lebah", null)
	var ikan = musuh.get("a_fish", null)
	var husk_mp = musuh.get("a_husk", null)
	_semak(lebah != null and AnimasiMasukRef.sedang_masuk(lebah) and _ada_kesan(lebah)
			and ikan != null and AnimasiMasukRef.sedang_masuk(ikan) and _ada_kesan(ikan)
			and husk_mp != null and AnimasiMasukRef.sedang_masuk(husk_mp) and _ada_kesan(husk_mp),
		"MP klien: semua cermin mob (lebah/ikan/husk) dapat animasi masuk")
	var met_mp: Dictionary = mw.get("_meteorit")
	var m_mp = met_mp.get("9", null)
	_semak(m_mp != null and AnimasiMasukRef.sedang_masuk(m_mp) and _ada_kesan(m_mp),
		"MP klien: cermin meteorit dapat animasi jatuh")
	await _tunggu(800)
	_semak(lebah != null and not AnimasiMasukRef.sedang_masuk(lebah) and not _ada_kesan(lebah)
			and m_mp != null and not AnimasiMasukRef.sedang_masuk(m_mp) and not _ada_kesan(m_mp),
		"MP klien: animasi cermin tamat dan nod kesan dibuang")
	NetworkManager.aktif = false
	NetworkManager.user_id = ""
	ibu.queue_free()
	await _tunggu(60)

	print("LULUS=%s" % str(lulus))
	get_tree().quit(0 if lulus else 1)
