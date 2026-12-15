extends Node2D

# Ujian serangan AOE gerudi upgrade (Reinforced Drill):
#   a0 : tanpa upgrade tiada mob cedera walaupun berkumpul dekat gerudi
#   a1 : satu ketukan gerudi upgrade cedera SEMUA mob hidup berdekatan hujung
#        gerudi serentak (3 damage setiap mob)
#   a2 : mob jauh di luar kawasan AOE tidak cedera
#   a3 : objek lombong (meteorit) dalam kawasan tidak terjejas oleh AOE
#   a4 : kadar kekal 0.5 saat (tiada ketukan tambahan sebelum 0.5 saat)
#   a5 : teks damage dan bar HP keluar untuk setiap mob yang terkena

const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const METEORIT := preload("res://scene/meteorite/meteoritecluster.tscn")
const HUSK := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")
const LEBAN := preload("res://scene/Mob/Lebah/LebahPekerja.tscn")
const PUTTER := preload("res://scene/Mob/PutterFish/PutterFish.tscn")

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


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


func _buat_mob_hp(scene: PackedScene, pos: Vector2, max_hp: int) -> Node2D:
	var mob: Node2D = scene.instantiate()
	add_child(mob)
	mob.global_position = pos
	mob.set_physics_process(false)
	mob.set_process(false)
	if "max_hp" in mob:
		mob.set("max_hp", max_hp)
	if "hp" in mob:
		mob.set("hp", max_hp)
	var hc: Node = mob.get_node_or_null("HealthComponent")
	if hc != null:
		if "max_hp" in hc:
			hc.set("max_hp", max_hp)
		if "hp" in hc:
			hc.set("hp", max_hp)
	return mob


func _hp_mob(mob: Node) -> int:
	if "hp" in mob:
		return int(mob.get("hp"))
	var hc: Node = mob.get_node_or_null("HealthComponent")
	if hc != null and "hp" in hc:
		return int(hc.get("hp"))
	return -1


func _lombong(kapal: Node2D, saat: float) -> void:
	var bingkai: int = int(round(saat * 60.0))
	for _i in bingkai:
		kapal.call("_kemas_kini_senjata", 1.0 / 60.0)


func _bil_popup_damage() -> int:
	var n: int = 0
	for anak in get_children():
		if anak is DamageNumber and not anak.is_queued_for_deletion():
			n += 1
	return n


func _ada_bar_hp(mob: Node) -> bool:
	var penunjuk: Node = mob.get_node_or_null("DamageHpLabel")
	return penunjuk != null and penunjuk.get_node_or_null("BarHp") != null


func _jalan() -> void:
	var inv := get_node("/root/InventoryManager")
	inv.senarai_barang = []

	var kapal: Node2D = KAPAL_LOMBONG.instantiate()
	add_child(kapal)
	kapal.global_position = Vector2.ZERO
	kapal.set_physics_process(false)
	kapal.set_process(false)
	kapal.set("_dipandu", true)
	kapal.set("_alat_aktif", true)
	await get_tree().process_frame

	# --- a0: tanpa upgrade tiada mob cedera ---
	var tanpa_upgrade: Array[CharacterBody2D] = [
		_buat_husk(Vector2(0.0, -19.0), 10),
		_buat_husk(Vector2(22.0, -24.0), 10),
		_buat_husk(Vector2(-22.0, -26.0), 10),
	]
	await get_tree().process_frame
	_lombong(kapal, 0.6)
	var tiada_cedera: bool = true
	for mob in tanpa_upgrade:
		if int(mob.get("hp")) != 10:
			tiada_cedera = false
		mob.global_position = Vector2(900.0, 900.0)
	_semak(tiada_cedera, "a0: tanpa upgrade tiada mob cedera di kawasan gerudi")
	await get_tree().process_frame
	_lombong(kapal, 0.2)

	# --- Sediakan upgrade dan kumpulan mob ujian ---
	kapal.call("pasang_upgrade_gerudi")
	var dekat: Array[CharacterBody2D] = [
		_buat_husk(Vector2(0.0, -19.0), 10),
		_buat_husk(Vector2(22.0, -24.0), 10),
		_buat_husk(Vector2(-22.0, -26.0), 10),
	]
	var jauh: CharacterBody2D = _buat_husk(Vector2(0.0, -150.0), 10)

	# Meteorit dalam kawasan AOE tetapi tidak bersentuh dengan hujung gerudi.
	var meteor: Node2D = METEORIT.instantiate()
	add_child(meteor)
	meteor.set("direction", Vector2.ZERO)
	meteor.set("speed", 0.0)
	meteor.set("rotation_speed", 0.0)
	meteor.set("max_radius", 1000000.0)
	meteor.global_position = Vector2(40.0, -15.0)
	meteor.set("global_center_position", Vector2(40.0, -15.0))
	meteor.rotation = 0.0
	meteor.set_process(false)
	meteor.set_physics_process(false)
	var hp_meteor_awal: int = int(meteor.get("hp"))

	# Mob neutral (lebah) dan passive (pufferfish) dalam kawasan AOE: turut
	# dicederakan oleh gerudi upgrade seperti mob lain.
	var neutral_passive: Array[Node2D] = [
		_buat_mob_hp(LEBAN, Vector2(12.0, -20.0), 10),
		_buat_mob_hp(PUTTER, Vector2(-14.0, -22.0), 10),
	]
	await get_tree().process_frame

	# --- a1: satu ketukan cedera semua mob berdekatan serentak ---
	_lombong(kapal, 0.6)
	var semua_cedera: bool = true
	for mob in dekat:
		if int(mob.get("hp")) != 7:
			semua_cedera = false
			print("  mob dekat HP=", int(mob.get("hp")))
	_semak(semua_cedera, "a1: satu ketukan gerudi upgrade cedera 3 mob berdekatan serentak (10 -> 7)")
	var neutral_passive_cedera: bool = true
	for mob in neutral_passive:
		if _hp_mob(mob) != 7:
			neutral_passive_cedera = false
			print("  mob neutral/passive HP=", _hp_mob(mob))
	_semak(neutral_passive_cedera,
		"a1b: mob neutral (lebah) dan passive (pufferfish) turut cedera (10 -> 7)")
	_semak(int(jauh.get("hp")) == 10,
		"a2: mob jauh di luar kawasan AOE tidak cedera (HP %d)" % int(jauh.get("hp")))
	_semak(int(meteor.get("hp")) == hp_meteor_awal,
		"a3: objek lombong dalam kawasan tidak terjejas oleh AOE (HP %d -> %d)"
		% [hp_meteor_awal, int(meteor.get("hp"))])
	var neutral_passive_bar: bool = true
	for mob in neutral_passive:
		if not _ada_bar_hp(mob):
			neutral_passive_bar = false
	_semak(neutral_passive_bar,
		"a3b: bar HP keluar untuk mob neutral/passive yang cedera")

	# --- a5: teks damage dan bar HP keluar untuk setiap mob yang terkena ---
	var semua_bar: bool = true
	for mob in dekat:
		if not _ada_bar_hp(mob):
			semua_bar = false
	var popup: int = _bil_popup_damage()
	_semak(semua_bar and popup >= dekat.size() + neutral_passive.size(),
		"a5: teks damage (%d popup) dan bar HP keluar untuk setiap mob yang terkena (bar=%s)"
		% [popup, str(semua_bar)])

	# --- a4: kadar 3 damage setiap 0.5 saat kekal untuk setiap mob ---
	_lombong(kapal, 0.2)
	var tiada_tambahan: bool = true
	for mob in dekat:
		if int(mob.get("hp")) != 7:
			tiada_tambahan = false
	_semak(tiada_tambahan, "a4: tiada ketukan tambahan sebelum 0.5 saat (HP kekal 7)")
	_lombong(kapal, 0.4)
	var ketukan_kedua: bool = true
	for mob in dekat:
		if int(mob.get("hp")) != 4:
			ketukan_kedua = false
	_semak(ketukan_kedua, "a4b: ketukan kedua selepas 0.5 saat tolak 3 lagi setiap mob (7 -> 4)")
	var neutral_passive_dua: bool = true
	for mob in neutral_passive:
		if _hp_mob(mob) != 4:
			neutral_passive_dua = false
	_semak(int(jauh.get("hp")) == 10 and int(meteor.get("hp")) == hp_meteor_awal
		and neutral_passive_dua,
		"a4c: mob jauh dan objek lombong masih tidak terjejas; mob neutral/passive turut turun ke 4")

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
