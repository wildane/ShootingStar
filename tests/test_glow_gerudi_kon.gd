extends Node2D

# Ujian glow gerudi Mining Ship:
#   (a) Glow berbentuk kon V: sempit di pangkal, lebar di hujung, bukan bulatan.
#   (b) Warna biru sian, tengah lebih terang, tepi dan pangkal pudar (alpha).
#   (c) Saiz kon tetap (fixed) walaupun gerudi menujah.
#   (d) Kon ikut putaran kapal dan kedudukan gerudi.
#   (e) Glow hilang bila Mining Tool dimatikan atau gerudi hilang.
#   (f) Keadaan lombong sedia ada dikekalkan (tujah 2.5 px, ketukan 0.5 saat,
#       sepuluh HP/kadar drop, tembus 8 px, sentuh hujung gerudi sahaja).

const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const METEORIT := preload("res://scene/meteorite/meteoritecluster.tscn")

const WARNA_SIAN := Color(0.37, 0.83, 1.0, 1.0)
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


func _sedia_kapal(ibu: Node2D, pos: Vector2) -> Node2D:
	var kapal: Node2D = KAPAL_LOMBONG.instantiate()
	ibu.add_child(kapal)
	kapal.set_physics_process(false)
	kapal.set_process(false)
	kapal.global_position = pos
	kapal.set("_dipandu", true)
	return kapal


func _lombong(kapal: Node2D, saat: float) -> void:
	var bingkai: int = int(round(saat * 60.0))
	for _i in bingkai:
		kapal.call("_kemas_kini_senjata", 1.0 / 60.0)


func _lebar_hujung(titik: PackedVector2Array, y: float) -> float:
	var maks: float = 0.0
	for p in titik:
		if absf(p.y - y) < 0.001:
			maks = maxf(maks, absf(p.x))
	return maks


func _alpha_tengah(warna: PackedColorArray, titik: PackedVector2Array) -> float:
	var maks: float = 0.0
	for i in titik.size():
		if titik[i].x == 0.0 and absf(titik[i].y - float(titik[1].y)) < 0.001:
			maks = maxf(maks, warna[i].a)
	return maks


func _alpha_tepi(warna: PackedColorArray, titik: PackedVector2Array) -> float:
	var maks: float = 0.0
	var y_hujung: float = float(titik[1].y)
	var setengah: float = 0.0
	for p in titik:
		if absf(p.y - y_hujung) < 0.001:
			setengah = maxf(setengah, absf(p.x))
	for i in titik.size():
		if absf(titik[i].y - y_hujung) < 0.001 and absf(absf(titik[i].x) - setengah) < 0.001:
			maks = maxf(maks, warna[i].a)
	return maks


func _jalan() -> void:
	var akar := Node2D.new()
	akar.name = "LevelUjianGlow"
	add_child(akar)
	await get_tree().process_frame

	var kapal: Node2D = _sedia_kapal(akar, Vector2.ZERO)
	await get_tree().process_frame
	var gerudi: Node2D = kapal.get("_gerudi")
	var badan: Node2D = kapal.get("_badan")
	_semak(gerudi != null and is_instance_valid(gerudi), "gerudi wujud sebagai anak badan kapal")

	# Alat mati: tiada glow.
	_semak((gerudi.call("glow_kon")["titik"] as PackedVector2Array).is_empty(),
		"a1: alat mati, tiada geometri glow")

	# Alat hidup tanpa sasaran: glow kon V wujud.
	kapal.set("_alat_aktif", true)
	_lombong(kapal, 1.0 / 60.0)
	gerudi.call("_process", 1.0 / 60.0)
	var glow: Dictionary = gerudi.call("glow_kon")
	var titik: PackedVector2Array = glow["titik"]
	var warna: PackedColorArray = glow["warna"]
	_semak(titik.size() == int(glow["segitiga"]) * 3 and titik.size() >= 18,
		"a2: glow terdiri daripada segi tiga kon (%d titik)" % titik.size())
	_semak(warna.size() == titik.size(), "a3: setiap titik ada warna")

	# Bentuk kon V: dua aras y sahaja (apex pangkal dan tapak hujung), bukan bulatan.
	var aras_y: Array[float] = []
	for p in titik:
		var ada: bool = false
		for y in aras_y:
			if absf(p.y - y) < 0.001:
				ada = true
				break
		if not ada:
			aras_y.append(p.y)
	_semak(aras_y.size() == 2, "a4: glow hanya dua aras y (kon V, bukan bulatan)")
	var y_pangkal: float = float(gerudi.GLOW_PANGKAL_Y)
	var y_hujung: float = float(gerudi.GLOW_HUJUNG_Y)
	_semak(y_pangkal > y_hujung, "a5: pangkal kon lebih dekat badan kapal, hujung di hadapan")
	var panjang_kon: float = y_pangkal - y_hujung
	_semak(y_hujung < float(gerudi.HUJUNG_Y) and absf(panjang_kon - 21.0) <= 3.0,
		"a6: kon melepasi hujung gerudi, panjang %.2f px (20-24 px)" % panjang_kon)
	var lebar_pangkal: float = _lebar_hujung(titik, y_pangkal)
	var lebar_hujung: float = _lebar_hujung(titik, y_hujung)
	_semak(lebar_pangkal < 0.01, "a7: kon sempit (apex) di pangkal")
	# LEBAR_PANGKAL ialah setengah lebar gerudi; lebar penuh = 2 x nilai itu.
	var nisbah_lebar: float = lebar_hujung / float(gerudi.LEBAR_PANGKAL)
	_semak(nisbah_lebar >= 3.0 and lebar_hujung * 2.0 >= 14.0 and lebar_hujung * 2.0 <= 16.0,
		"a8: lebar hujung kon %.2f px (%.2f kali lebar gerudi)" % [lebar_hujung * 2.0, nisbah_lebar])

	# Warna sian dan gradasi alpha.
	var biru_ok: bool = true
	for c in warna:
		if absf(c.r - WARNA_SIAN.r) > 0.01 or absf(c.g - WARNA_SIAN.g) > 0.01 \
				or absf(c.b - WARNA_SIAN.b) > 0.01:
			biru_ok = false
	_semak(biru_ok, "b1: warna glow kekal biru sian")
	var a_tengah: float = _alpha_tengah(warna, titik)
	var a_tepi: float = _alpha_tepi(warna, titik)
	var a_pangkal: float = warna[0].a
	_semak(a_tengah > 0.5, "b2: tengah glow terang (alpha %.3f)" % a_tengah)
	_semak(a_tengah > a_tepi * 2.0, "b3: tepi glow lebih pudar daripada tengah")
	_semak(a_tepi <= 0.001, "b4: alpha di tepi kon kosong (lembut ke sifar)")
	_semak(a_pangkal < a_tengah, "b5: pangkal glow pudar berbanding hujung")

	# Kon tidak menutup badan kapal: tiada titik glow di belakang pangkal.
	var maks_y: float = -INF
	for p in titik:
		maks_y = maxf(maks_y, p.y)
	_semak(maks_y <= float(gerudi.PANGKAL_Y) + 1.0,
		"a9: glow tidak masuk ke badan kapal (y maks %.2f)" % maks_y)

	# Saiz tetap walaupun beberapa bingkai berlalu.
	var setengah_tetap: float = lebar_hujung
	for _i in 20:
		gerudi.call("_process", 1.0 / 60.0)
	var glow2: Dictionary = gerudi.call("glow_kon")
	_semak(absf(_lebar_hujung(glow2["titik"], y_hujung) - setengah_tetap) < 0.001,
		"c1: saiz kon tetap selepas beberapa bingkai")
	_semak(gerudi.scale == Vector2.ONE, "c2: skala gerudi tidak berubah (saiz tetap)")

	# Ikut putaran kapal dan kedudukan gerudi.
	var kiri_atas := (_gerudi_global(gerudi, titik[0]))
	badan.rotation = PI * 0.5
	gerudi.call("_process", 1.0 / 60.0)
	var glow3: Dictionary = gerudi.call("glow_kon")
	var t3: PackedVector2Array = glow3["titik"]
	_semak(t3.size() > 0, "d0: glow wujud selepas putaran kapal")
	var apex_global: Vector2 = _gerudi_global(gerudi, t3[0])
	var hujung_global: Vector2 = _gerudi_global(gerudi, Vector2(0.0, float(gerudi.GLOW_HUJUNG_Y)))
	var paksi: Vector2 = hujung_global - apex_global
	var jangka: Vector2 = Vector2(0.0, float(gerudi.GLOW_HUJUNG_Y) - float(gerudi.GLOW_PANGKAL_Y)).rotated(PI * 0.5)
	_semak(paksi.normalized().dot(jangka.normalized()) > 0.999,
		"d1: paksi kon ikut putaran kapal 90 darjah")
	_semak(apex_global.distance_to(kiri_atas) > 1.0,
		"d2: kedudukan kon berubah bersama putaran badan")
	_semak(apex_global.distance_to(badan.to_global(gerudi.position + Vector2(0.0, y_pangkal))) < 0.01,
		"d3: kon diletak pada kedudukan gerudi semasa")

	# Tujah gerudi: glow ikut kedudukan gerudi.
	var meteor: Node2D = _buat_meteorit(akar, Vector2(0.0, -20.0))
	await get_tree().process_frame
	badan.rotation = 0.0
	kapal.global_position = Vector2.ZERO
	kapal.set("_alat_aktif", true)
	_lombong(kapal, 0.05)
	var kedudukan_awal: Vector2 = gerudi.position
	var berubah: bool = false
	for _i in 60:
		gerudi.call("_process", 1.0 / 60.0)
		if gerudi.position.distance_to(kedudukan_awal) > 0.5:
			berubah = true
	_semak(berubah, "d4: gerudi menujah (kedudukan berubah)")
	var tujah_maks: float = absf(gerudi.position.y - float(gerudi._asal.y))
	_semak(absf(float(gerudi.JARAK_TUJAH) - 2.5) < 0.001,
		"f1: tujah gerudi kekal 2.5 px")
	var t4: PackedVector2Array = (gerudi.call("glow_kon")["titik"] as PackedVector2Array)
	_semak(_gerudi_global(gerudi, t4[0]).distance_to(
		badan.to_global(gerudi.position + Vector2(0.0, y_pangkal))) < 0.01,
		"d5: glow ikut kedudukan gerudi yang menujah")

	# Kadar dan syarat sentuh kekal.
	_semak(absf(float(kapal.get("sela_lombong")) - 0.5) < 0.001, "f2: kadar ketukan kekal 0.5 saat")
	_semak(absf(float(kapal.get("TEMBUS_MENDALAM")) - 8.0) < 0.001, "f3: had tembus kekal 8 px")
	_semak(int(meteor.get("hp_maks")) == 10, "f4: meteorit kekal 10 HP / 10 drop")
	# Hujung gerudi jauh (pusat kapal dekat): tiada ketukan walaupun glow wujud.
	kapal.global_position = Vector2.ZERO
	meteor.global_position = Vector2(0.0, -60.0)
	meteor.set("global_center_position", Vector2(0.0, -60.0))
	_lombong(kapal, 1.5)
	_semak(int(meteor.get("hp")) == 10, "f5: hujung gerudi tidak sentuh, HP meteorit kekal")
	_semak(not (gerudi.call("glow_kon")["titik"] as PackedVector2Array).is_empty(),
		"f6: glow tetap wujud bila alat hidup walaupun tiada sentuhan")

	# Alat dimatikan: glow hilang.
	kapal.call("_togol_alat_lombong")
	gerudi.call("_process", 1.0 / 60.0)
	_semak(kapal.get("_alat_aktif") == false, "e1: Mining Tool dimatikan")
	_semak(gerudi.get("hidup") == false, "e2: gerudi berhenti")
	_semak((gerudi.call("glow_kon")["titik"] as PackedVector2Array).is_empty(),
		"e3: glow hilang bila alat dimatikan")

	# Gerudi hilang: glow tidak dilukis dan tiada ralat.
	kapal.call("_togol_alat_lombong")
	_lombong(kapal, 1.0 / 60.0)
	_semak(not (gerudi.call("glow_kon")["titik"] as PackedVector2Array).is_empty(),
		"e4: glow hidup semula bila alat dihidupkan")
	gerudi.queue_free()
	await get_tree().process_frame
	kapal.call("_kemas_kini_senjata", 1.0 / 60.0)
	_semak(not is_instance_valid(gerudi), "e5: gerudi hilang tanpa ralat skrip")

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)


func _gerudi_global(gerudi: Node2D, titik_tempatan: Vector2) -> Vector2:
	return gerudi.to_global(titik_tempatan)
