extends Node2D

# Ujian glow gerudi Mining Ship (bentuk GARISAN V):
#   (a) Glow ialah dua garisan V: lebar di pangkal (14-16 px), menirus ke satu
#       titik tajam di hujung gerudi. Bukan isi padu, tiada segi tiga.
#   (b) Saiz tetap walaupun gerudi menujah.
#   (c) Garisan ikut putaran dan kedudukan gerudi.
#   (d) Glow hilang bila Mining Tool dimatikan; wizard lain (alur spiral,
#       tujah 2.5 px, ketukan 0.5 saat, tembus 8 px, sentuh hujung) kekal.

const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const METEORIT := preload("res://scene/meteorite/meteoritecluster.tscn")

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


func _jalan() -> void:
	var akar := Node2D.new()
	akar.name = "LevelUjianGlow"
	add_child(akar)
	await get_tree().process_frame

	var kapal: Node2D = _sedia_kapal(akar, Vector2.ZERO)
	await get_tree().process_frame
	var gerudi: Node2D = kapal.get("_gerudi")
	var badan: Node2D = kapal.get("_badan")
	var sprite: Sprite2D = kapal.get("_sprite")
	_semak(gerudi != null and is_instance_valid(gerudi), "g0: gerudi wujud sebagai anak badan kapal")

	# Alat mati: tiada glow.
	_semak((gerudi.call("glow_v") as Dictionary).is_empty(),
		"a0: alat mati, tiada geometri glow")

	# Alat hidup tanpa sasaran: glow V kekal menyala, animasi gerudi berhenti.
	kapal.set("_alat_aktif", true)
	_lombong(kapal, 1.0 / 60.0)
	gerudi.call("_process", 1.0 / 60.0)
	var v_menyala: Dictionary = gerudi.call("glow_v")
	_semak(not v_menyala.is_empty() and bool(gerudi.get("menyala"))
			and gerudi.get("hidup") == false,
		"a1: alat hidup tanpa sasaran, glow V kekal menyala dan gerudi berhenti")

	# Sasaran sah dalam julat: glow garisan V wujud semula.
	var meteor: Node2D = _buat_meteorit(akar, Vector2(0.0, -20.0))
	await get_tree().process_frame
	_lombong(kapal, 1.0 / 60.0)
	gerudi.call("_process", 1.0 / 60.0)
	var v: Dictionary = gerudi.call("glow_v")
	_semak(not v.is_empty() and gerudi.get("hidup") == true,
		"a1b: glow garisan V wujud bila ada sasaran sah")
	_semak(v.has("kiri") and v.has("kanan"), "a2: glow ada garisan kiri dan kanan")
	_semak(not v.has("titik") and not v.has("segitiga"),
		"a3: glow tiada geometri isi padu (tiada titik/segi tiga)")
	_semak(gerudi.z_index > sprite.z_index,
		"a4: glow dilukis di atas sprite kapal (z %d > %d)" % [gerudi.z_index, sprite.z_index])

	var kiri: Array = v["kiri"]
	var kanan: Array = v["kanan"]
	var pangkal_kiri: Vector2 = kiri[0]
	var pangkal_kanan: Vector2 = kanan[0]
	var hujung_kiri: Vector2 = kiri[1]
	var hujung_kanan: Vector2 = kanan[1]
	var lebar_pangkal: float = pangkal_kanan.x - pangkal_kiri.x
	_semak(lebar_pangkal >= 8.0 and lebar_pangkal <= 10.0,
		"b1: lebar pangkal V %.2f px (8-10 px, ikut lebar gerudi)" % lebar_pangkal)
	_semak(absf(pangkal_kiri.y - float(gerudi.PANGKAL_Y)) <= 0.001
		and absf(pangkal_kanan.y - float(gerudi.PANGKAL_Y)) <= 0.001,
		"b1b: pangkal V tepat di paras pangkal gerudi (y %.2f = %.2f)"
		% [pangkal_kiri.y, gerudi.PANGKAL_Y])
	_semak(absf(pangkal_kiri.x + lebar_pangkal * 0.5) <= 0.001
		and absf(pangkal_kanan.x - lebar_pangkal * 0.5) <= 0.001,
		"b1c: pangkal V simetri kiri-kanan pada paksi gerudi (x +/- %.2f)"
		% (lebar_pangkal * 0.5))
	_semak(absf(pangkal_kiri.x + pangkal_kanan.x) <= 0.001
		and absf(pangkal_kiri.y - pangkal_kanan.y) <= 0.001,
		"b2: pangkal V mendatar dan berpusat pada gerudi")
	_semak(hujung_kiri.is_equal_approx(hujung_kanan) and absf(hujung_kiri.x) <= 0.001,
		"b3: dua garisan bertemu tepat di satu titik hujung (x %.2f)" % hujung_kiri.x)
	_semak(hujung_kiri.y < pangkal_kiri.y,
		"b4: V menirus ke hadapan (hujung y %.2f < pangkal y %.2f)"
		% [hujung_kiri.y, pangkal_kiri.y])
	_semak(absf(hujung_kiri.y - float(gerudi.HUJUNG_Y)) <= 0.001,
		"b5: titik hujung V tepat di hujung gerudi (y %.2f)" % hujung_kiri.y)
	_semak(float(v["lebar_pangkal"]) == lebar_pangkal,
		"b6: lebar pangkal dilaporkan sepadan (%.2f px)" % lebar_pangkal)
	_semak(pangkal_kiri.x < hujung_kiri.x and pangkal_kanan.x > hujung_kanan.x,
		"b7: garisan kiri dan kanan menuju ke dalam (bentuk V)")
	# Halo: ada lapisan nipis berganda dengan alpha rendah.
	var tebal_teras: float = float(gerudi.GLOW_TEBAL_TERAS)
	var tebal_halo: float = float(gerudi.GLOW_TEBAL_HALO)
	var tebal_luar: float = float(gerudi.GLOW_TEBAL_HALO_LUAR)
	_semak(tebal_luar > tebal_halo and tebal_halo > tebal_teras and tebal_teras <= 1.2,
		"b8: garisan teras nipis (%.1f) dengan halo lebih lebar (%.1f, %.1f)"
		% [tebal_teras, tebal_halo, tebal_luar])
	_semak(float(gerudi.GLOW_ALFA_TERAS) > 0.8
		and float(gerudi.GLOW_ALFA_HALO) <= 0.35 and float(gerudi.GLOW_ALFA_HALO_LUAR) <= 0.2,
		"b9: teras terang (%.2f), halo alpha rendah (%.2f / %.2f)"
		% [gerudi.GLOW_ALFA_TERAS, gerudi.GLOW_ALFA_HALO, gerudi.GLOW_ALFA_HALO_LUAR])

	# Saiz tetap walaupun beberapa bingkai berlalu.
	for _i in 20:
		gerudi.call("_process", 1.0 / 60.0)
	var v2: Dictionary = gerudi.call("glow_v")
	_semak(absf(float(v2["lebar_pangkal"]) - lebar_pangkal) <= 0.001,
		"c1: saiz V tetap selepas beberapa bingkai")
	_semak(gerudi.scale == Vector2.ONE, "c2: skala gerudi tidak berubah (saiz tetap)")

	# Ikut putaran kapal dan kedudukan gerudi.
	badan.rotation = PI * 0.5
	gerudi.call("_process", 1.0 / 60.0)
	var v3: Dictionary = gerudi.call("glow_v")
	var kiri3: Array = v3["kiri"]
	var kanan3: Array = v3["kanan"]
	var pk_global: Vector2 = gerudi.to_global(kiri3[0])
	var pn_global: Vector2 = gerudi.to_global(kanan3[0])
	var h_global: Vector2 = gerudi.to_global(kiri3[1])
	var tengah_pangkal: Vector2 = (pk_global + pn_global) * 0.5
	var paksi: Vector2 = h_global - tengah_pangkal
	var jangka: Vector2 = Vector2(0.0, float(gerudi.GLOW_HUJUNG_Y) - float(gerudi.GLOW_PANGKAL_Y)).rotated(PI * 0.5)
	_semak(paksi.normalized().dot(jangka.normalized()) > 0.999,
		"d1: paksi V ikut putaran kapal 90 darjah")
	_semak(pk_global.distance_to(gerudi.to_global(Vector2(-lebar_pangkal * 0.5, float(gerudi.GLOW_PANGKAL_Y)))) < 0.01
		and h_global.distance_to(gerudi.to_global(Vector2(0.0, float(gerudi.GLOW_HUJUNG_Y)))) < 0.01,
		"d2: garisan V ikut kedudukan gerudi semasa")
	_semak(h_global.distance_to(badan.to_global(gerudi.position + Vector2(0.0, float(gerudi.GLOW_HUJUNG_Y)))) < 0.01,
		"d3: titik hujung V diletak pada hujung gerudi dalam badan kapal")

	# Tujah gerudi: glow ikut kedudukan gerudi.
	await get_tree().process_frame
	badan.rotation = 0.0
	kapal.global_position = Vector2.ZERO
	meteor.global_position = Vector2(0.0, -20.0)
	meteor.set("global_center_position", Vector2(0.0, -20.0))
	kapal.set("_alat_aktif", true)
	_lombong(kapal, 0.05)
	var kedudukan_awal: Vector2 = gerudi.position
	var berubah: bool = false
	for _i in 60:
		gerudi.call("_process", 1.0 / 60.0)
		if gerudi.position.distance_to(kedudukan_awal) > 0.5:
			berubah = true
	_semak(berubah, "d4: gerudi menujah (kedudukan berubah)")
	_semak(absf(float(gerudi.JARAK_TUJAH) - 2.5) < 0.001, "f1: tujah gerudi kekal 2.5 px")
	var v4: Dictionary = gerudi.call("glow_v")
	var h4: Vector2 = gerudi.to_global((v4["kiri"] as Array)[1])
	_semak(h4.distance_to(badan.to_global(gerudi.position + Vector2(0.0, float(gerudi.GLOW_HUJUNG_Y)))) < 0.01,
		"d5: glow ikut kedudukan gerudi yang menujah")

	# Alur spiral kekal: bergerak dan berputar seperti sebelumnya.
	_semak(absf(float(gerudi.JARAK_ALUR) - 2.5) < 0.001 and absf(float(gerudi.LAJU_ALUR) - 14.0) < 0.001
		and absf(float(gerudi.LEBAR_PANGKAL) - 2.2) < 0.001,
		"g1: tetapan alur spiral kekal (lebar 2.2, jarak 2.5, laju 14)")
	gerudi.set("_alur", 0.0)
	gerudi.call("_process", 0.1)
	_semak(float(gerudi.get("_alur")) > 0.0, "g2: alur spiral masih bergerak")

	# Kadar dan syarat sentuh kekal.
	_semak(absf(float(kapal.get("sela_lombong")) - 0.5) < 0.001, "f2: kadar ketukan kekal 0.5 saat")
	_semak(absf(float(kapal.get("TEMBUS_MENDALAM")) - 8.0) < 0.001, "f3: had tembus kekal 8 px")
	_semak(int(meteor.get("hp_maks")) == 10, "f4: meteorit kekal 10 HP / 10 drop")
	kapal.global_position = Vector2.ZERO
	meteor.global_position = Vector2(0.0, -60.0)
	meteor.set("global_center_position", Vector2(0.0, -60.0))
	_lombong(kapal, 1.5)
	_semak(int(meteor.get("hp")) == 10, "f5: hujung gerudi tidak sentuh, HP meteorit kekal")
	_semak(not (gerudi.call("glow_v") as Dictionary).is_empty()
			and gerudi.get("hidup") == false and bool(gerudi.get("menyala")),
		"f6: tiada sasaran dalam julat -> glow kekal, gerudi berhenti")

	# Alat dimatikan: glow hilang.
	kapal.call("_togol_alat_lombong")
	gerudi.call("_process", 1.0 / 60.0)
	_semak(kapal.get("_alat_aktif") == false, "e1: Mining Tool dimatikan")
	_semak(gerudi.get("hidup") == false and gerudi.get("menyala") == false,
		"e2: gerudi berhenti dan glow padam")
	_semak((gerudi.call("glow_v") as Dictionary).is_empty(),
		"e3: glow hilang bila alat dimatikan")

	# Gerudi hilang: tiada ralat skrip.
	kapal.call("_togol_alat_lombong")
	meteor.global_position = Vector2(0.0, -20.0)
	meteor.set("global_center_position", Vector2(0.0, -20.0))
	_lombong(kapal, 1.0 / 60.0)
	_semak(not (gerudi.call("glow_v") as Dictionary).is_empty(),
		"e4: glow hidup semula bila alat dihidupkan dan ada sasaran")
	gerudi.queue_free()
	await get_tree().process_frame
	kapal.call("_kemas_kini_senjata", 1.0 / 60.0)
	_semak(not is_instance_valid(gerudi), "e5: gerudi hilang tanpa ralat skrip")

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
