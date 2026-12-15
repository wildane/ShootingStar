extends Node2D

# Ujian api ekzos Mining Ship semasa menggerudi:
#   - Mining Tool hidup + gerudi bekerja: api kecil di belakang kapal wujud,
#     guna ApiEkzos yang sama (warna/saiz/gaya), berdenyut ikut masa.
#   - Mining Tool mati: api hilang (intensiti 0), tingkah laku asal kekal.
#   - Kapal bergerak biasa: api ikut kelajuan seperti biasa.
#   - Api di belakang kapal mengikut putaran badan dan tidak menutup glow V.

const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _sedia_kapal() -> Node2D:
	var kapal: Node2D = KAPAL_LOMBONG.instantiate()
	add_child(kapal)
	kapal.set_physics_process(false)
	kapal.set_process(false)
	kapal.set("_dipandu", true)
	return kapal


func _langkah(kapal: Node2D, arah: Vector2, bingkai: int, dt: float = 1.0 / 60.0) -> void:
	for _i in bingkai:
		# Urutan sama seperti SpaceshipActual._physics_process.
		kapal.call("_kemas_kini_ekzos", arah, dt)
		kapal.call("_kemas_kini_senjata", dt)


func _jalan() -> void:
	var kapal: Node2D = _sedia_kapal()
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

	# Mining Tool mati, kapal berhenti: tiada api (tingkah laku asal).
	_langkah(kapal, Vector2.ZERO, 30)
	_semak(float(ekzos.get("intensiti")) <= 0.01,
		"a1: Mining Tool mati & kapal berhenti, tiada api (intensiti %.3f)" % float(ekzos.get("intensiti")))

	# Mining Tool hidup, kapal berhenti: api kecil keluar di belakang.
	kapal.set("_alat_aktif", true)
	_langkah(kapal, Vector2.ZERO, 60)
	_semak(gerudi.get("hidup") == true, "b1: Mining Tool hidup, gerudi bekerja")
	var intensiti: float = float(ekzos.get("intensiti"))
	var sasaran: float = float(kapal.EKZOS_LOMBONG_INTENSITI)
	_semak(intensiti > 0.2 and intensiti <= float(kapal.get("panjang_ekzos")) and absf(intensiti - sasaran) <= 0.01,
		"b2: api menggerudi wujud dengan intensiti kecil %.2f (sasaran %.2f)" % [intensiti, sasaran])
	# Panjang api = 2 + panjang_maks * intensiti * kelip (sama seperti ApiEkzos).
	var panjang_kecil: float = 2.0 + float(ekzos.get("panjang_maks")) * intensiti * 0.85
	var panjang_besar: float = 2.0 + float(ekzos.get("panjang_maks")) * intensiti * 1.0
	_semak(panjang_kecil >= 3.5 and panjang_besar <= 8.0,
		"b3: api kecil dan halus (%.1f-%.1f px, tidak menutup sprite 32 px)" % [panjang_kecil, panjang_besar])
	_semak(panjang_besar < 2.0 + float(ekzos.get("panjang_maks")),
		"b4: api menggerudi lebih pendek daripada api bergerak penuh")
	# Berdenyut/beranimasi: masa bertambah dan nilai kelip berubah.
	var masa1: float = float(ekzos.get("masa"))
	_langkah(kapal, Vector2.ZERO, 10)
	var masa2: float = float(ekzos.get("masa"))
	_semak(masa2 > masa1, "b5: api beranimasi (masa %.3f -> %.3f)" % [masa1, masa2])
	var kelip1: float = 0.85 + 0.15 * sin(masa1 * 34.0)
	var kelip2: float = 0.85 + 0.15 * sin(masa2 * 34.0)
	_semak(absf(kelip2 - kelip1) > 0.005 or absf(masa2 - masa1) > 0.1,
		"b6: kelip api berubah (%.3f -> %.3f)" % [kelip1, kelip2])
	# Warna dan gaya sama: guna kelas ApiEkzos yang sama (WARNA_LUAR/TENGAH/TERAS).
	_semak(ekzos.WARNA_LUAR == Color(0.30, 0.70, 1.0, 0.55)
		and ekzos.WARNA_TENGAH == Color(0.55, 0.92, 1.0, 0.9)
		and ekzos.WARNA_TERAS == Color(1.0, 1.0, 1.0, 0.95),
		"b7: warna api sama dengan api kapal bergerak")

	# Kedudukan: api di belakang kapal dan ikut putaran badan.
	var enjin_tengah := Vector2(0.0, 13.0)
	var sebelum: Vector2 = ekzos.to_global(enjin_tengah)
	badan.rotation = PI * 0.5
	var selepas: Vector2 = ekzos.to_global(enjin_tengah)
	_semak(selepas.distance_to(badan.to_global(enjin_tengah)) <= 0.01,
		"c1: api ikut putaran badan kapal")
	var arah_keluar: Vector2 = (selepas - kapal.global_position).normalized()
	var arah_belakang: Vector2 = Vector2.DOWN.rotated(PI * 0.5)
	_semak(arah_keluar.dot(arah_belakang) > 0.99,
		"c2: api berada di belakang kapal mengikut arah putaran badan")
	badan.rotation = 0.0

	# Tidak menutup glow V atau alur spiral biru: gerudi dilukis di atas api.
	_semak(int(gerudi.z_index) > int(ekzos.z_index),
		"c3: gerudi (z %d) di atas api ekzos (z %d)" % [int(gerudi.z_index), int(ekzos.z_index)])
	_semak(int(gerudi.z_index) > int(sprite.z_index), "c4: gerudi kekal di atas sprite kapal")
	var glow: Dictionary = gerudi.call("glow_v")
	_semak(not glow.is_empty() and absf(float(glow.get("lebar_pangkal", 0.0)) - 9.0) <= 0.001,
		"c5: glow V gerudi kekal (lebar pangkal %.1f px, tiada perubahan)" % float(glow.get("lebar_pangkal", 0.0)))

	# Mining Tool dimatikan: api hilang, gerudi berhenti.
	kapal.call("_togol_alat_lombong")
	_langkah(kapal, Vector2.ZERO, 60)
	_semak(kapal.get("_alat_aktif") == false and gerudi.get("hidup") == false,
		"d1: Mining Tool dimatikan, gerudi berhenti")
	_semak(float(ekzos.get("intensiti")) <= 0.01,
		"d2: api hilang bila Mining Tool dimatikan (intensiti %.3f)" % float(ekzos.get("intensiti")))

	# Kapal bergerak biasa (Mining Tool mati): api ikut kelajuan seperti biasa.
	kapal.set("_joystick_arah", Vector2(0.0, -1.0))
	var posisi_awal: Vector2 = kapal.global_position
	for _i in 30:
		kapal.call("_physics_process", 1.0 / 60.0)
	var bergerak: float = kapal.global_position.distance_to(posisi_awal)
	_semak(bergerak > 10.0, "m1: kapal bergerak biasa masih berfungsi (bergerak %.1f px)" % bergerak)
	_semak(float(ekzos.get("intensiti")) >= 0.9,
		"m2: api kapal bergerak biasa kekal penuh (intensiti %.2f)" % float(ekzos.get("intensiti")))
	kapal.set("_joystick_arah", Vector2.ZERO)
	for _i in 30:
		kapal.call("_kemas_kini_ekzos", Vector2.ZERO, 1.0 / 60.0)
	_semak(float(ekzos.get("intensiti")) <= 0.01,
		"m3: kapal berhenti tanpa Mining Tool, api padam semula")

	# Bergerak sambil menggerudi: api tidak dikurangkan, gerudi kekal hidup.
	kapal.set("_alat_aktif", true)
	kapal.set("_joystick_arah", Vector2(0.0, -1.0))
	for _i in 40:
		kapal.call("_physics_process", 1.0 / 60.0)
	_semak(gerudi.get("hidup") == true and float(ekzos.get("intensiti")) >= 0.9,
		"m4: bergerak sambil menggerudi - gerudi hidup, api penuh (intensiti %.2f)"
		% float(ekzos.get("intensiti")))
	kapal.set("_joystick_arah", Vector2.ZERO)

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
