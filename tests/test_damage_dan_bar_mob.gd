extends Node2D

# Ujian paparan damage dan bar HP:
#   - gerudi upgrade papar teks nombor damage gaya DamageNumber
#   - bar HP terapung di atas mob muncul, turun bila HP berkurang, ikut mob
#   - bar HP hilang bila mob mati
#   - serangan tanpa kesan papar "NO DAMAGE"
#   - kapal kecil dan Mining Ship yang kena serang papar teks damage dan HP turun

const KAPAL_KECIL := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const HUSK := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _teks_damage() -> Array:
	var hasil: Array = []
	for anak in get_children():
		if not (anak is DamageNumber):
			continue
		for cucu in anak.get_children():
			if cucu is Label:
				hasil.append((cucu as Label).text)
	return hasil


func _bilangan_teks(teks: String) -> int:
	var n: int = 0
	for s in _teks_damage():
		if str(s) == teks:
			n += 1
	return n


func _buat_kapal(scene: PackedScene, pos: Vector2) -> Node2D:
	var kapal: Node2D = scene.instantiate()
	add_child(kapal)
	kapal.global_position = pos
	kapal.set_physics_process(false)
	kapal.set_process(false)
	return kapal


func _buat_husk(pos: Vector2, max_hp: int) -> CharacterBody2D:
	var husk: CharacterBody2D = HUSK.instantiate()
	husk.set("max_hp", max_hp)
	add_child(husk)
	husk.global_position = pos
	husk.set("zona_batas", Rect2(-5000.0, -5000.0, 10000.0, 10000.0))
	husk.set("pintu_masuk", Vector2(0.0, 99999.0))
	husk.set("jarak_pintu", 1.0)
	husk.set("max_radius", 99999.0)
	husk.set("detection_radius", 0.0)
	husk.set("jarak_tembak", -1.0)
	husk.set("hp", max_hp)
	husk.set_physics_process(false)
	husk.set_process(false)
	return husk


func _lombong(kapal: Node2D, saat: float) -> void:
	var bingkai: int = int(round(saat * 60.0))
	for _i in bingkai:
		kapal.call("_kemas_kini_senjata", 1.0 / 60.0)


func _jalan() -> void:
	await get_tree().process_frame

	var kapal: Node2D = _buat_kapal(KAPAL_LOMBONG, Vector2.ZERO)
	kapal.set("_dipandu", true)
	kapal.set("_alat_aktif", true)
	kapal.call("pasang_upgrade_gerudi")
	var husk: CharacterBody2D = _buat_husk(Vector2(0.0, -19.0), 10)
	await get_tree().process_frame

	_semak(_bilangan_teks("3") == 0 and husk.get_node_or_null(DamageNumber.NAMA_NODE_HP) == null,
		"d0: sebelum cedera tiada teks damage dan tiada bar HP")

	# Ketukan pertama: HP 10 -> 7, teks "3" keluar, bar HP muncul 7/10.
	_lombong(kapal, 0.6)
	_semak(int(husk.get("hp")) == 7 and _bilangan_teks("3") == 1,
		"d1: ketukan gerudi papar teks damage 3 (HP %d, teks %s)"
		% [int(husk.get("hp")), str(_teks_damage())])
	var penunjuk: Node = husk.get_node_or_null(DamageNumber.NAMA_NODE_HP)
	var bar: HpBar = penunjuk.get_node_or_null("BarHp") if penunjuk != null else null
	_semak(penunjuk != null and bar != null and bar._teks.text == "7/10"
		and absf(bar._nisbah_semasa - 0.7) <= 0.01,
		"d2: bar HP muncul di atas husk dan tunjuk 7/10")

	# Bar ialah anak mob (bukan top_level) dan duduk atas kepala sprite.
	var kotak0: Rect2 = DamageNumber.kotak_sprite(husk)
	var pn: Node2D = penunjuk as Node2D if penunjuk != null else null
	_semak(penunjuk != null and penunjuk.get_parent() == husk and pn != null and not pn.top_level,
		"d2b: bar HP ialah anak husk (bukan node top_level berasingan)")
	if pn != null and bar != null and kotak0.size.x > 0.0:
		var r_bar: Rect2 = (bar as Control).get_global_rect()
		var tengah_kepala: float = kotak0.position.x + kotak0.size.x * 0.5
		_semak(r_bar.position.y < kotak0.position.y and r_bar.end.y <= kotak0.position.y + 0.5
			and kotak0.position.y - r_bar.end.y <= DamageNumber.JARAK_BAR_ATAS + 0.5
			and absf((r_bar.position.x + r_bar.size.x * 0.5) - tengah_kepala) <= 0.6,
			"d2c: bar HP rapat di tengah atas kepala sprite (bar %s, kepala %s)" % [str(r_bar), str(kotak0)])
		_semak(bar.saiz_bar.x < 62.0 and bar.saiz_bar.y < 12.0 and bar.saiz_bar.x >= 38.0 and bar.saiz_bar.y >= 8.0,
			"d2d: bar HP lebih kecil daripada 62x12 tetapi masih jelas (%s)" % str(bar.saiz_bar))

	# Bar ikut mob bergerak dan kekal di atas kepala sprite.
	husk.global_position = Vector2(120.0, -50.0)
	await get_tree().process_frame
	var kotak1: Rect2 = DamageNumber.kotak_sprite(husk)
	var atas_tengah := Vector2(kotak1.position.x + kotak1.size.x * 0.5, kotak1.position.y - DamageNumber.JARAK_BAR_ATAS)
	_semak(is_instance_valid(penunjuk) and pn != null
		and pn.global_position.distance_to(atas_tengah) <= 0.05,
		"d3: bar HP ikut mob bergerak dan kekal atas kepala (%.1f, %.1f)"
		% [pn.global_position.x, pn.global_position.y])
	husk.global_position = Vector2(0.0, -19.0)
	await get_tree().process_frame

	# Ketukan kedua: HP 7 -> 4, bar turun ke 4/10, teks damage baharu keluar.
	_lombong(kapal, 0.6)
	_semak(int(husk.get("hp")) == 4 and _bilangan_teks("3") >= 2,
		"d4: ketukan kedua papar teks damage lagi (HP %d, teks %s)"
		% [int(husk.get("hp")), str(_teks_damage())])
	_semak(is_instance_valid(penunjuk) and bar._teks.text == "4/10"
		and absf(bar._nisbah_semasa - 0.4) <= 0.01,
		"d5: bar HP turun ke 4/10 bila HP berkurang")

	# Hit maut/overkill: bar HP tunjuk 0 dahulu sebelum mob mati.
	_lombong(kapal, 1.2)
	await get_tree().process_frame
	var penunjuk_mati: Node = husk.get_node_or_null(DamageNumber.NAMA_NODE_HP)
	var bar_mati: HpBar = penunjuk_mati.get_node_or_null("BarHp") if penunjuk_mati != null else null
	_semak(penunjuk_mati != null and bar_mati != null and bar_mati._teks.text == "0/10"
		and bool(husk.get("sedang_mati")),
		"d6: hit maut tunjuk bar HP 0/10 sebelum mob hilang (teks %s, mati=%s)"
		% [bar_mati._teks.text if bar_mati != null else "-", str(husk.get("sedang_mati"))])
	# Selepas animasi mati selesai, bar/mob hilang.
	await get_tree().create_timer(0.7).timeout
	await get_tree().process_frame
	_semak(not is_instance_valid(husk) or husk.is_queued_for_deletion(),
		"d6b: mob hilang selepas bar HP 0 dipaparkan")
	await get_tree().process_frame
	_semak(not is_instance_valid(penunjuk_mati),
		"d6c: bar HP hilang bersama mob (anak mob)")

	# Serangan tanpa kesan papar "NO DAMAGE" guna gaya DamageNumber yang sama.
	DamageNumber.tunjuk(self, Vector2.ZERO, 0.0)
	await get_tree().process_frame
	_semak(_bilangan_teks("NO DAMAGE") >= 1,
		"d7: serangan tanpa damage papar teks NO DAMAGE")

	# Kapal kecil dan Mining Ship: teks damage keluar dan HP berkurang.
	var kapal_kecil: Node2D = _buat_kapal(KAPAL_KECIL, Vector2(200.0, 0.0))
	var kapal_lombong: Node2D = _buat_kapal(KAPAL_LOMBONG, Vector2(-200.0, 0.0))
	await get_tree().process_frame
	var hp_kecil: float = float(kapal_kecil.get("hp"))
	var teks_2_awal: int = _bilangan_teks("2")
	kapal_kecil.call("take_damage", 2.0)
	_semak(absf(float(kapal_kecil.get("hp")) - (hp_kecil - 2.0)) <= 0.001
		and _bilangan_teks("2") == teks_2_awal + 1,
		"d8: kapal kecil kena serang papar teks damage 2 dan HP turun %.0f -> %.0f"
		% [hp_kecil, float(kapal_kecil.get("hp"))])

	var hp_lombong: float = float(kapal_lombong.get("hp"))
	var teks_3_awal: int = _bilangan_teks("3")
	kapal_lombong.call("take_damage", 3.0)
	_semak(absf(float(kapal_lombong.get("hp")) - (hp_lombong - 3.0)) <= 0.001
		and _bilangan_teks("3") == teks_3_awal + 1,
		"d9: Mining Ship kena serang papar teks damage 3 dan HP turun %.0f -> %.0f"
		% [hp_lombong, float(kapal_lombong.get("hp"))])

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
