extends Node2D

# Ujian api ekzos Mining Ship:
#   1. Kapal bergerak (Mining Tool hidup atau mati): api ikut kelajuan seperti biasa.
#   2. Kapal berhenti + Mining Tool hidup + gerudi menggerudi objek lombong
#      (sasaran sah + gerudi menujah, sama dengan keadaan gegaran): api kecil
#      keluar di belakang kapal.
#   3. Kapal berhenti + Mining Tool hidup tetapi tiada objek: tiada api.
#   4. Kapal berhenti + Mining Tool mati: tiada api.

const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const METEORIT := preload("res://scene/meteorite/meteoritecluster.tscn")
const JEJARI_METEORIT: float = 25.5

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _buat_meteorit(ibu: Node2D, pos: Vector2) -> Node2D:
	var meteor: Node2D = METEORIT.instantiate()
	ibu.add_child(meteor)
	meteor.set("direction", Vector2.ZERO)
	meteor.set("speed", 0.0)
	meteor.set("rotation_speed", 0.0)
	meteor.set("max_radius", 1000000.0)
	meteor.global_position = pos
	meteor.set("global_center_position", pos)
	meteor.rotation = 0.0
	meteor.set_process(false)
	meteor.set_physics_process(false)
	return meteor


func _pindah_meteorit(meteor: Node2D, pos: Vector2) -> void:
	meteor.global_position = pos
	meteor.set("global_center_position", pos)


func _sedia_kapal(ibu: Node2D) -> Node2D:
	var kapal: Node2D = KAPAL_LOMBONG.instantiate()
	ibu.add_child(kapal)
	kapal.set_physics_process(false)
	kapal.set_process(false)
	kapal.set("_dipandu", true)
	return kapal


## Urutan sama seperti SpaceshipActual._physics_process: ekzos dulu, kemudian senjata.
func _langkah(kapal: Node2D, arah: Vector2, bingkai: int, dt: float = 1.0 / 60.0) -> void:
	for _i in bingkai:
		kapal.call("_kemas_kini_ekzos", arah, dt)
		kapal.call("_kemas_kini_senjata", dt)


func _jalan() -> void:
	var akar := Node2D.new()
	akar.name = "LevelUjian"
	add_child(akar)
	await get_tree().process_frame

	var kapal: Node2D = _sedia_kapal(akar)
	await get_tree().process_frame
	var ekzos: Node2D = kapal.get("_ekzos")
	var gerudi: Node2D = kapal.get("_gerudi")
	var badan: Node2D = kapal.get("_badan")
	var sprite: Sprite2D = kapal.get("_sprite")

	_semak(ekzos != null and is_instance_valid(ekzos) and ekzos.get_parent() == badan,
		"e0: api ekzos sedia ada pada badan kapal (anak Badan)")
	_semak(ekzos.name == "ApiEkzos", "e1: guna nod ApiEkzos yang sama seperti kapal bergerak")
	_semak(absf(float(ekzos.get("panjang_maks")) - float(kapal.get("panjang_ekzos"))) <= 0.001,
		"e2: panjang maksimum api sama dengan kapal bergerak (%.1f px)" % float(ekzos.get("panjang_maks")))
	var enjin: Array = ekzos.ENJIN
	var di_belakang: bool = enjin.size() > 0
	for titik in enjin:
		if (titik as Vector2).y <= 0.0:
			di_belakang = false
	_semak(di_belakang, "e3: muncung api di belakang kapal (+Y dalam badan kapal)")

	# --- Peraturan 4: berhenti + Mining Tool mati -> tiada api ---
	_langkah(kapal, Vector2.ZERO, 30)
	_semak(float(ekzos.get("intensiti")) <= 0.01,
		"r4: berhenti + Mining Tool mati, tiada api (intensiti %.3f)" % float(ekzos.get("intensiti")))

	# --- Peraturan 3: berhenti + Mining Tool hidup tetapi tiada objek -> tiada api ---
	kapal.set("_alat_aktif", true)
	_langkah(kapal, Vector2.ZERO, 60)
	_semak(gerudi.get("hidup") == false,
		"r3: Mining Tool hidup tanpa sasaran, animasi gerudi berhenti")
	_semak(kapal.get("_sasaran_lombong") == null and gerudi.get("menyentuh") == false,
		"r3: tiada objek lombong dalam jangkauan gerudi")
	_semak(float(ekzos.get("intensiti")) <= 0.01,
		"r3: berhenti + Mining Tool hidup tetapi tiada objek, tiada api (intensiti %.3f)"
		% float(ekzos.get("intensiti")))

	# --- Peraturan 2: berhenti + Mining Tool hidup + gerudi menggerudi objek -> api kecil ---
	# Hujung gerudi (0, -15) masuk 5 px ke dalam meteorit (jejari 25.5).
	var meteor: Node2D = _buat_meteorit(akar, Vector2(0.0, -(JEJARI_METEORIT + 15.0 - 5.0)))
	await get_tree().process_frame
	_langkah(kapal, Vector2.ZERO, 60)
	_semak(kapal.get("_sasaran_lombong") == meteor and gerudi.get("menyentuh") == true,
		"r2: gerudi benar-benar menggerudi objek lombong (sasaran sah + menujah)")
	_semak(kapal.get("_sasaran_gegar") == meteor,
		"r2: keadaan aktif menggerudi sama dengan gegaran kapal/objek")
	var intensiti: float = float(ekzos.get("intensiti"))
	var sasaran: float = float(kapal.EKZOS_LOMBONG_INTENSITI)
	_semak(intensiti > 0.2 and absf(intensiti - sasaran) <= 0.01,
		"r2: berhenti + menggerudi objek, api kecil wujud (intensiti %.2f, sasaran %.2f)"
		% [intensiti, sasaran])
	var panjang_kecil: float = 2.0 + float(ekzos.get("panjang_maks")) * intensiti * 0.85
	var panjang_besar: float = 2.0 + float(ekzos.get("panjang_maks")) * intensiti * 1.0
	_semak(panjang_kecil >= 3.5 and panjang_besar <= 8.0,
		"r2: api kecil dan halus (%.1f-%.1f px, tidak menutup sprite 32 px)" % [panjang_kecil, panjang_besar])
	_semak(panjang_besar < 2.0 + float(ekzos.get("panjang_maks")),
		"r2: api menggerudi lebih pendek daripada api bergerak penuh")
	var masa1: float = float(ekzos.get("masa"))
	_langkah(kapal, Vector2.ZERO, 10)
	var masa2: float = float(ekzos.get("masa"))
	_semak(masa2 > masa1, "r2: api beranimasi/berdenyut (masa %.3f -> %.3f)" % [masa1, masa2])
	var kelip1: float = 0.85 + 0.15 * sin(masa1 * 34.0)
	var kelip2: float = 0.85 + 0.15 * sin(masa2 * 34.0)
	_semak(absf(kelip2 - kelip1) > 0.005, "r2: kelip api berubah (%.3f -> %.3f)" % [kelip1, kelip2])
	_semak(ekzos.WARNA_LUAR == Color(0.30, 0.70, 1.0, 0.55)
		and ekzos.WARNA_TENGAH == Color(0.55, 0.92, 1.0, 0.9)
		and ekzos.WARNA_TERAS == Color(1.0, 1.0, 1.0, 0.95),
		"r2: warna api sama dengan api kapal bergerak")

	# Api di belakang kapal dan ikut putaran badan.
	var enjin_tengah := Vector2(0.0, 13.0)
	badan.rotation = PI * 0.5
	var selepas: Vector2 = ekzos.to_global(enjin_tengah)
	_semak(selepas.distance_to(badan.to_global(enjin_tengah)) <= 0.01,
		"r2: api ikut putaran badan kapal")
	var arah_keluar: Vector2 = (selepas - badan.global_position).normalized()
	var arah_belakang: Vector2 = Vector2.DOWN.rotated(PI * 0.5)
	_semak(arah_keluar.dot(arah_belakang) > 0.99,
		"r2: api berada di belakang kapal mengikut arah putaran badan")
	badan.rotation = 0.0

	# Glow V dan alur spiral tidak ditutup api.
	_semak(int(gerudi.z_index) > int(ekzos.z_index),
		"r2: gerudi (z %d) di atas api ekzos (z %d)" % [int(gerudi.z_index), int(ekzos.z_index)])
	_semak(int(gerudi.z_index) > int(sprite.z_index), "r2: gerudi kekal di atas sprite kapal")
	var glow: Dictionary = gerudi.call("glow_v")
	_semak(not glow.is_empty() and absf(float(glow.get("lebar_pangkal", 0.0)) - 9.0) <= 0.001,
		"r2: glow V gerudi kekal (lebar pangkal %.1f px)" % float(glow.get("lebar_pangkal", 0.0)))

	# Objek lombong dijauhkan (Mining Tool masih hidup, kapal masih berhenti):
	# api mesti padam semula.
	_pindah_meteorit(meteor, Vector2(0.0, -300.0))
	_langkah(kapal, Vector2.ZERO, 60)
	_semak(gerudi.get("hidup") == false and kapal.get("_sasaran_lombong") == null,
		"r3b: Mining Tool masih hidup, objek dijauhkan, gerudi berhenti")
	_semak(float(ekzos.get("intensiti")) <= 0.01,
		"r3b: gerudi tidak menggerudi objek, api padam (intensiti %.3f)"
		% float(ekzos.get("intensiti")))

	# --- Peraturan 1: kapal bergerak tanpa Mining Tool -> api ikut kelajuan ---
	kapal.call("_togol_alat_lombong")
	_semak(kapal.get("_alat_aktif") == false and gerudi.get("hidup") == false,
		"r1: Mining Tool dimatikan, gerudi berhenti")
	kapal.set("_joystick_arah", Vector2(0.0, 1.0))
	var posisi_awal: Vector2 = kapal.global_position
	for _i in 30:
		kapal.call("_physics_process", 1.0 / 60.0)
	var bergerak: float = kapal.global_position.distance_to(posisi_awal)
	_semak(bergerak > 10.0, "r1: kapal bergerak biasa berfungsi (bergerak %.1f px)" % bergerak)
	_semak(float(ekzos.get("intensiti")) >= 0.9,
		"r1: kapal bergerak tanpa Mining Tool, api penuh (intensiti %.2f)"
		% float(ekzos.get("intensiti")))
	kapal.set("_joystick_arah", Vector2.ZERO)
	for _i in 30:
		kapal.call("_kemas_kini_ekzos", Vector2.ZERO, 1.0 / 60.0)
	_semak(float(ekzos.get("intensiti")) <= 0.01,
		"r4b: kapal berhenti tanpa Mining Tool, api padam semula")

	# --- Peraturan 1 lagi: kapal bergerak sambil Mining Tool hidup -> api biasa ---
	kapal.set("_alat_aktif", true)
	kapal.set("_joystick_arah", Vector2(0.0, 1.0))
	for _i in 40:
		kapal.call("_physics_process", 1.0 / 60.0)
	_semak(gerudi.get("hidup") == false and float(ekzos.get("intensiti")) >= 0.9,
		"r1b: bergerak sambil Mining Tool hidup tanpa sasaran, gerudi berhenti, api biasa (intensiti %.2f)"
		% float(ekzos.get("intensiti")))
	kapal.set("_joystick_arah", Vector2.ZERO)
	# Berhenti semula tanpa objek lombong: api padam walaupun Mining Tool hidup.
	for _i in 30:
		kapal.call("_physics_process", 1.0 / 60.0)
	_semak(float(ekzos.get("intensiti")) <= 0.01,
		"r3c: berhenti + Mining Tool hidup tanpa objek, tiada api (intensiti %.3f)"
		% float(ekzos.get("intensiti")))

	# --- Peraturan 5: kapal rosak / HP 0 semasa bergerak -> tiada api langsung ---
	kapal.set("_alat_aktif", false)
	kapal.set("_dipandu", true)
	kapal.set("_joystick_arah", Vector2(0.0, 1.0))
	for _i in 40:
		kapal.call("_physics_process", 1.0 / 60.0)
	_semak(float(ekzos.get("intensiti")) >= 0.9,
		"r5: kapal hidup bergerak, api exhaust menyala (intensiti %.2f)"
		% float(ekzos.get("intensiti")))
	var hp_sebelum: float = float(kapal.get("hp"))
	kapal.call("take_damage", float(kapal.get("hp_maks")) + 1.0)
	_semak(hp_sebelum > 0.0 and float(kapal.get("hp")) <= 0.0 and bool(kapal.get("_rosak")),
		"r5: HP kapal habis (%.1f -> %.1f), kapal rosak" % [hp_sebelum, float(kapal.get("hp"))])
	_semak(float(ekzos.get("intensiti")) <= 0.01,
		"r5: api exhaust padam serta-merta bila HP habis (intensiti %.3f)"
		% float(ekzos.get("intensiti")))
	# Kapal masih dalam keadaan bergerak/arahan diberikan: api mesti kekal padam.
	kapal.set("_dipandu", true)
	kapal.set("_joystick_arah", Vector2(0.0, 1.0))
	var intensiti_rosak_maks: float = 0.0
	for _i in 60:
		kapal.call("_physics_process", 1.0 / 60.0)
		kapal.call("_kemas_kini_ekzos", Vector2(0.0, 1.0), 1.0 / 60.0)
		kapal.call("_kemas_kini_senjata", 1.0 / 60.0)
		intensiti_rosak_maks = maxf(intensiti_rosak_maks, float(ekzos.get("intensiti")))
	_semak(kapal.velocity.length() <= 0.01,
		"r5: kapal rosak berhenti bergerak walaupun joystick ditolak")
	_semak(intensiti_rosak_maks <= 0.01,
		"r5: kapal rosak/HP 0 tiada api exhaust langsung (intensiti maks %.3f)"
		% intensiti_rosak_maks)
	# Baiki kapal: api hanya boleh menyala semula selepas kapal hidup (HP > 0).
	kapal.call("_selesai_baiki_kapal")
	_semak(float(kapal.get("hp")) > 0.0 and not bool(kapal.get("_rosak")),
		"r5: kapal dibaiki, HP pulih dan tidak rosak")
	kapal.set("_dipandu", true)
	kapal.set("_joystick_arah", Vector2(0.0, 1.0))
	for _i in 40:
		kapal.call("_physics_process", 1.0 / 60.0)
	_semak(float(ekzos.get("intensiti")) >= 0.9,
		"r5: selepas dibaiki dan hidup, api exhaust menyala semula (intensiti %.2f)"
		% float(ekzos.get("intensiti")))
	kapal.set("_joystick_arah", Vector2.ZERO)
	for _i in 30:
		kapal.call("_kemas_kini_ekzos", Vector2.ZERO, 1.0 / 60.0)
	_semak(float(ekzos.get("intensiti")) <= 0.01,
		"r5: kapal hidup berhenti, api padam biasa (intensiti %.3f)"
		% float(ekzos.get("intensiti")))

	# --- Peraturan 5b: kapal rosak semasa menggerudi -> api gerudi juga padam ---
	kapal.global_position = Vector2.ZERO
	kapal.velocity = Vector2.ZERO
	(kapal.get("_badan") as Node2D).rotation = 0.0
	_pindah_meteorit(meteor, Vector2(0.0, -(JEJARI_METEORIT + 15.0 - 5.0)))
	kapal.set("_alat_aktif", true)
	kapal.set("_dipandu", true)
	await get_tree().process_frame
	_langkah(kapal, Vector2.ZERO, 60)
	_semak(float(ekzos.get("intensiti")) > 0.2,
		"r5b: kapal hidup menggerudi, api kecil wujud (intensiti %.2f)"
		% float(ekzos.get("intensiti")))
	kapal.call("take_damage", float(kapal.get("hp_maks")) + 1.0)
	_semak(bool(kapal.get("_rosak")) and float(ekzos.get("intensiti")) <= 0.01,
		"r5b: HP habis semasa menggerudi, api gerudi padam serta-merta (intensiti %.3f)"
		% float(ekzos.get("intensiti")))
	kapal.set("_dipandu", true)
	kapal.set("_alat_aktif", true)
	for _i in 40:
		kapal.call("_kemas_kini_ekzos", Vector2.ZERO, 1.0 / 60.0)
		kapal.call("_kemas_kini_senjata", 1.0 / 60.0)
	_semak(float(ekzos.get("intensiti")) <= 0.01 and gerudi.get("hidup") == false,
		"r5b: kapal rosak tiada api walaupun Mining Tool masih hidup (intensiti %.3f)"
		% float(ekzos.get("intensiti")))

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
