extends Node2D

## Ujian regresi: kesan skill disambung ke gameplay SP & server MP.
## Setiap efek diuji pada level 1 dan level tinggi (20) melalui data Skill.gd.

const SkillRef := preload("res://scene/Skill/Skill.gd")
const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")
const DurabilityRef := preload("res://scene/Item/Durability.gd")
const HealthRef := preload("res://scene/astro/HealthComponent.gd")
const EnergyRef := preload("res://scene/astro/EnergyComponent.gd")
const GunAutoFireRef := preload("res://scene/astro/GunAutoFire.gd")
const BuildGridRef := preload("res://scene/level_3/build_system/BuildGrid.gd")
const PowerGridRef := preload("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")

var lulus: bool = true
var _gagal: int = 0

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false
		_gagal += 1

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _data_level(lv: int) -> Dictionary:
	var st: Dictionary = SkillRef.lalai()
	for s in SkillRef.SENARAI:
		st["skills"][str(s["id"])]["level"] = lv
	return st

func _pasang_level(lv: int) -> void:
	SkillManager.pakai(_data_level(lv))

func _jalan() -> void:
	await _tunggu(50)
	_uji_toughness()
	_uji_hunting_prospect_harvest()
	_uji_marksman()
	_uji_jetpack()
	_uji_suit_power()
	_uji_salvage_mechanic()
	_uji_construction()
	_uji_xp_dan_status()
	_uji_server_mp()
	SkillManager.reset()
	print("SKILL_GAMEPLAY: %d gagal" % _gagal)
	print("LULUS SEMUA" if lulus else "GAGAL")
	get_tree().quit(0 if lulus else 1)

func _uji_toughness() -> void:
	_pasang_level(1)
	_semak(SkillRef.nilai(_data_level(1), "toughness_hp") == 0.0, "T1: L1 toughness_hp = 0")
	_semak(is_equal_approx(SkillRef.nilai(_data_level(20), "toughness_hp"), 38.0), "T2: L20 toughness_hp = +38 HP")
	var regen_1: Dictionary = StatusPemainRef.langkah_regen_skill(5, 10, 0.0, SkillRef.nilai(_data_level(1), "toughness_regen"), 2.0)
	var regen_20: Dictionary = StatusPemainRef.langkah_regen_skill(5, 10, 0.0, SkillRef.nilai(_data_level(20), "toughness_regen"), 2.0)
	_semak(int(regen_1["hp"]) == 5 and int(regen_20["hp"]) == 6, "T3: regen HP L1 tiada, L20 +1 HP dalam 2s")
	var induk := Node2D.new()
	add_child(induk)
	_pasang_level(20)
	var hc = HealthRef.new()
	induk.add_child(hc)
	_semak(hc.max_hp == 48, "T4: HealthComponent SP L20 max_hp = 48")
	_pasang_level(1)
	hc._on_skill_berubah()
	_semak(hc.max_hp == 10, "T5: HealthComponent SP L1 max_hp = 10")
	SkillManager.reset()
	var xp0: int = SkillManager.xp("toughness")
	hc.hp = hc.max_hp
	hc.take_damage(1.0)
	_semak(SkillManager.xp("toughness") > xp0, "T6: terima damage beri XP Toughness")
	induk.queue_free()

func _uji_hunting_prospect_harvest() -> void:
	var l1: Dictionary = _data_level(1)
	var l20: Dictionary = _data_level(20)
	_semak(SkillRef.bilangan_drop_bonus(SkillRef.nilai(l1, "hunting_drop"), 0.0) == 1
		and SkillRef.bilangan_drop_bonus(SkillRef.nilai(l20, "hunting_drop"), 0.1) == 2,
		"H1: Hunting bonus drop L1 1, L20 peluang tambahan")
	var drop_scene := load("res://scene/meteorite/meteoritecluster.tscn") as PackedScene
	var nod_met := drop_scene.instantiate()
	var dc = nod_met.find_child("DropComponent", true, false)
	var ada_rare: bool = dc != null and dc.call("_cari_scene_rare") != null
	_semak(ada_rare, "P1: meteorit ada scene rare item_0004")
	_semak(SkillRef.nilai(l1, "prospecting_rare") == 0.0 and SkillRef.nilai(l20, "prospecting_rare") > 0.0,
		"P2: prospecting_rare L1 0, L20 > 0")
	nod_met.free()
	var f_speed_1: float = SkillRef.darab(l1, "harvest_speed")
	var f_speed_20: float = SkillRef.darab(l20, "harvest_speed")
	_semak(is_equal_approx(f_speed_1, 1.0) and f_speed_20 > 1.0, "HA1: harvest_speed L20 lebih laju")
	_semak(SkillRef.bilangan_drop_bonus(SkillRef.nilai(l1, "harvest_yield"), 0.0) == 1
		and SkillRef.bilangan_drop_bonus(SkillRef.nilai(l20, "harvest_yield"), 0.1) == 2,
		"HA2: harvest_yield L20 tambah jumlah drop")
	_semak(SkillRef.darab(l20, "mining_speed") > 1.0 and SkillRef.darab(l20, "ship_mining_speed") > 1.0,
		"HA3: mining_speed & ship_mining_speed L20 aktif")

func _uji_marksman() -> void:
	var l1: Dictionary = _data_level(1)
	var l20: Dictionary = _data_level(20)
	var s1: float = absf(GunAutoFireRef.sudut_serakan_skill(SkillRef.nilai(l1, "marksman_spread"), 1.0))
	var s20: float = absf(GunAutoFireRef.sudut_serakan_skill(SkillRef.nilai(l20, "marksman_spread"), 1.0))
	_semak(is_equal_approx(s1, GunAutoFireRef.SERAKAN_ASAS_DEG) and s20 < s1, "M1: spread L20 lebih kecil daripada L1")
	var a: Vector2 = GunAutoFireRef.arah_serakan_skill(Vector2.RIGHT, SkillRef.nilai(l20, "marksman_spread"), 1.0)
	_semak(a.length() > 0.99 and a.normalized().x < 1.0 and a.normalized().x > 0.9, "M2: arah peluru L20 terserak kecil")
	_semak(SkillRef.darab(l1, "marksman_range") == 1.0 and SkillRef.darab(l20, "marksman_range") > 1.0, "M3: jarak berkesan L20 naik")

func _uji_jetpack() -> void:
	var l1: Dictionary = _data_level(1)
	var l20: Dictionary = _data_level(20)
	var f1: float = SkillRef.darab(l1, "jetpack_fuel")
	var f20: float = SkillRef.darab(l20, "jetpack_fuel")
	_semak(is_equal_approx(f1, 1.0) and f20 < 1.0, "J1: jetpack_fuel L20 < 1")
	var e = EnergyRef.new()
	e.tenaga_beku = false
	e.rangkaian = false
	e.tenaga = 100.0
	e.guna_gerak(1.0, f1)
	var kos1: float = 100.0 - e.tenaga
	e.tenaga = 100.0
	e.guna_gerak(1.0, f20)
	var kos20: float = 100.0 - e.tenaga
	_semak(kos1 > kos20 and kos20 > 0.0, "J2: EnergyComponent guna_gerak kos L20 lebih rendah")
	e.free()

func _uji_suit_power() -> void:
	_pasang_level(1)
	var ox1: Dictionary = StatusPemainRef.langkah_oxygen(100.0, 0.0, 1.0, true, false)
	var h1: Dictionary = StatusPemainRef.langkah(100.0, 100.0, 0.0, 0.0, 1.0)
	_pasang_level(20)
	var ox20: Dictionary = StatusPemainRef.langkah_oxygen(100.0, 0.0, 1.0, true, false)
	var h20: Dictionary = StatusPemainRef.langkah(100.0, 100.0, 0.0, 0.0, 1.0)
	_semak(float(ox20["oxygen"]) > float(ox1["oxygen"]), "S1: oxygen_usage L20 lebih jimat (SP)")
	_semak(float(h20["hunger"]) > float(h1["hunger"]), "S2: hunger_rate L20 lebih perlahan (SP)")
	var p1: float = PowerGridRef._faktor_gunaan_skill(get_tree(), -1.0)
	_pasang_level(1)
	var p_l1: float = PowerGridRef._faktor_gunaan_skill(get_tree(), -1.0)
	_semak(is_equal_approx(p_l1, 1.0) and p1 < 1.0, "PW1: faktor gunaan kuasa L20 < 1, L1 = 1")
	_semak(is_equal_approx(PowerGridRef._faktor_gunaan_skill(get_tree(), 0.75), 0.75), "PW2: faktor kuasa eksplisit server dihormati")

func _uji_salvage_mechanic() -> void:
	var l1: Dictionary = _data_level(1)
	var l20: Dictionary = _data_level(20)
	var resipi := {"bahan": [{"id": "item_0001", "nama": "Iron Ore", "kuantiti": 10}]}
	var kos_asas: int = int(DurabilityRef.kos_repair(resipi, 50, 1.0)[0]["kuantiti"])
	var f_baiki: float = clampf(SkillRef.darab(l20, "salvage_efficiency") / maxf(1.0, SkillRef.darab(l20, "mechanic_repair")), 0.1, 1.0)
	var kos_murah: int = int(DurabilityRef.kos_repair(resipi, 50, f_baiki)[0]["kuantiti"])
	_semak(kos_murah <= kos_asas, "SV1: Repair L20 tidak lebih mahal")
	var scrap1: int = int(DurabilityRef.hasil_scrap(resipi, 100, 1.0, 0.0, 0.5)[0]["kuantiti"])
	var scrap20: int = int(DurabilityRef.hasil_scrap(resipi, 100, SkillRef.darab(l20, "salvage_efficiency"),
		SkillRef.nilai(l20, "salvage_recovery"), 0.05)[0]["kuantiti"])
	_semak(scrap20 > scrap1, "SV2: Scrap L20 lebih berkesan")
	var w1: float = SkillRef.darab(l1, "mechanic_wear")
	var w20: float = SkillRef.darab(l20, "mechanic_wear")
	_semak(is_equal_approx(w1, 1.0) and w20 < 1.0, "MC1: mechanic_wear L20 < 1")
	_semak(SkillRef.susut_berkesan(5, w1, 0.0) == 5 and SkillRef.susut_berkesan(5, w20, 0.0) == 4
		and SkillRef.susut_berkesan(5, w20, 0.99) == 5, "MC2: haus L20 berkurang ikut peluang")

func _uji_construction() -> void:
	var bg = BuildGridRef.new()
	add_child(bg)
	bg._tile[Vector2i.ZERO] = 1
	_pasang_level(1)
	var hp1: int = bg.hp_maks_tile(1)
	_pasang_level(20)
	var hp20: int = bg.hp_maks_tile(1)
	_semak(hp1 == 3 and hp20 >= 4, "C1: ketahanan dinding L20 > L1")
	bg._hp_tile[Vector2i.ZERO] = 1
	bg.faktor_baiki_skill = 1.0
	var k1: int = bg.kos_repair_tile(Vector2i.ZERO)
	bg.faktor_baiki_skill = 0.7
	var k2: int = bg.kos_repair_tile(Vector2i.ZERO)
	_semak(k2 <= k1, "C2: kos baiki tile L20 tidak lebih mahal")
	bg.queue_free()
	var l20: Dictionary = _data_level(20)
	_semak(SkillRef.kadar_masa(l20, "smelting_time") > 1.0 and SkillRef.kadar_masa(l20, "fabrication_time") > 1.0,
		"CR1: smelting_time & fabrication_time L20 aktif")

func _uji_xp_dan_status() -> void:
	SkillManager.reset()
	SkillManager.tambah_aksi("damage_taken", 1)
	SkillManager.tambah_aksi("carry", 1)
	_semak(SkillManager.xp("toughness") == 1 and SkillManager.xp("logistics") == 1,
		"X1: XP hook Toughness & Logistics berfungsi")
	_pasang_level(1)
	var w1: float = StatusPemainRef.berat_item("item_0001")
	_pasang_level(20)
	var w20: float = StatusPemainRef.berat_item("item_0001")
	_semak(w20 < w1, "X2: item_weight L20 lebih ringan (Logistics)")
	_semak(SkillRef.kadar_masa(_data_level(20), "firearm_reload") > 1.0, "X3: reload Firearm L20 lebih laju")

func _uji_server_mp() -> void:
	var semak: Array = [
		["res://server/server_vital.gd", "toughness_hp", "MP Toughness server"],
		["res://server/server_vital.gd", "toughness_regen", "MP regen Toughness server"],
		["res://server/server_vital.gd", "jetpack_fuel", "MP jetpack fuel server"],
		["res://server/server_vital.gd", "mechanic_wear", "MP mechanic wear server"],
		["res://server/server_vital.gd", "damage_taken", "MP XP Toughness server"],
		["res://server/server_dron.gd", "marksman_spread", "MP spread Marksman server"],
		["res://server/server_dron.gd", "firearm_damage", "MP damage Firearm server"],
		["res://server/server_dron.gd", "drone_damage", "MP damage Drone server"],
		["res://server/server_dunia.gd", "prospecting_rare", "MP prospecting server"],
		["res://server/server_ikan_mayat.gd", "harvest_speed", "MP harvest speed server"],
		["res://server/server_kapal.gd", "ship_mining_speed", "MP ship mining speed server"],
		["res://server/server_musuh.gd", "axe_damage", "MP axe damage server"],
		["res://server/server_sesi.gd", "construction_durability", "MP construction server"],
		["res://server/server_resipi.gd", "salvage_efficiency", "MP salvage server"],
		["res://server/server_teras.gd", "power_usage", "MP power server"],
		["res://server/server_storage.gd", "\"carry\"", "MP XP carry server"],
	]
	for item in semak:
		var isi: String = FileAccess.get_file_as_string(str(item[0]))
		_semak(isi.contains(str(item[1])), str(item[2]))
