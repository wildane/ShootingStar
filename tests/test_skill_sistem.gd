extends Node2D

## Ujian sistem Skill + tab Status (SP): jadual 24 skill, keluk XP, milestone,
## semua efek berpusat, simpan/pulih SP, dan UI tab ke-4 Player Inventory.

const SkillRef := preload("res://scene/Skill/Skill.gd")
const PANEL_SCRIPT := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const INVENTORI_UI := preload("res://scene/Inventory/PlayerInventory.tscn")

class VitalPalsu extends Node:
	var hp: float = 10.0
	var max_hp: float = 10.0

class StatusPalsu extends Node:
	var hunger: float = 100.0
	var thirsty: float = 100.0
	var max_hunger: float = 100.0

var lulus: bool = true
var _gagal: int = 0


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false
		_gagal += 1


func _dekat(a: float, b: float, tol: float = 0.0001) -> bool:
	return absf(a - b) <= tol


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame


func _jalan() -> void:
	await _tunggu(60)
	_uji_senarai()
	_uji_keluk_dan_milestone()
	_uji_efek()
	_uji_sp_mp_sama()
	_uji_save_sp()
	await _uji_ui_status()
	print("SKILL_SISTEM: %d gagal" % _gagal)
	print("LULUS SEMUA" if lulus else "GAGAL")
	get_tree().quit(0 if lulus else 1)


func _uji_senarai() -> void:
	_semak(SkillRef.SENARAI.size() == 24, "S1: senarai 24 skill lengkap")
	var ids := {}
	var ikon_ada := true
	for s in SkillRef.SENARAI:
		ids[str(s["id"])] = true
		if not FileAccess.file_exists(str(s["ikon"])):
			ikon_ada = false
	_semak(ids.size() == 24, "S2: 24 id skill unik")
	_semak(ikon_ada, "S3: semua 24 ikon PNG wujud dalam assets/ui/skill/")
	var kira := {}
	for s in SkillRef.SENARAI:
		var k := str(s["kategori"])
		kira[k] = int(kira.get(k, 0)) + 1
	_semak(kira.get("Combat", 0) == 6 and kira.get("Mining", 0) == 3 and kira.get("Gathering", 0) == 3
		and kira.get("Crafting", 0) == 5 and kira.get("Survival", 0) == 7,
		"S4: kategori Combat/Mining/Gathering/Crafting/Survival = 6/3/3/5/7")
	var asing := {}
	for s in SkillRef.SENARAI:
		var id := str(s["id"])
		for kunci in SkillRef.EFEK.keys():
			if str(SkillRef.EFEK[kunci].get("skill", "")) == id:
				asing[id] = true
	var semua_ada_efek := true
	for s in SkillRef.SENARAI:
		if not asing.has(str(s["id"])):
			semua_ada_efek = false
	_semak(semua_ada_efek, "S5: setiap skill ada sekurang-kurangnya satu efek berpusat")
	var aksi_sah := true
	for aksi in SkillRef.AKSI.keys():
		var spec: Dictionary = SkillRef.AKSI[aksi]
		if not ids.has(str(spec["skill"])):
			aksi_sah = false
		if int(spec["xp"]) < 1 or int(spec["xp"]) > 3:
			aksi_sah = false
	_semak(aksi_sah, "S6: semua aksi hook sah dan beri 1-3 XP")


func _uji_keluk_dan_milestone() -> void:
	_semak(SkillRef.xp_untuk_level(1) == 80 and SkillRef.xp_untuk_level(2) == 160
		and SkillRef.xp_untuk_level(5) == 400 and SkillRef.xp_untuk_level(20) == 1600,
		"K1: keluk XP = 80 * n")
	var st: Dictionary = SkillRef.lalai()
	_semak(SkillRef.SENARAI.size() == 24 and SkillRef.level(st, "mining") == 1
		and SkillRef.xp(st, "mining") == 0,
		"K2: default semua skill level 1, XP 0")
	SkillRef.catat(st, "mine_ore", 80)
	_semak(SkillRef.level(st, "mining") == 2 and SkillRef.xp(st, "mining") == 0,
		"K3: 80 XP naik level 1 -> 2, baki 0")
	# Tambah 800 lagi: 480 untuk L2->L4 (160+240=400? kira tepat di bawah)
	var st2: Dictionary = SkillRef.lalai()
	# 80+160+240+320 = 800 XP cukup ke L5, tetapi milestone besi belum.
	SkillRef.catat(st2, "mine_ore", 800)
	_semak(SkillRef.level(st2, "mining") == 4, "K4: tanpa 50 iron ore, Mining tersekat di level 4")
	_semak(SkillRef.xp(st2, "mining") == 320, "K5: baki XP 320 disimpan semasa tersekat milestone")
	var ms: Dictionary = SkillRef.info_milestone(st2, "mining")
	_semak(not ms.is_empty() and int(ms.get("sekarang", -1)) == 0 and int(ms.get("perlu", 0)) == 50
		and str(ms.get("ayat", "")) == "Next: mine 50 iron ore (0/50)",
		"K6: UI tunjuk 'Next: mine 50 iron ore (0/50)'")
	# Kumpul 50 bijih besi: setiap satu beri XP + kaunter iron_ore.
	for _i in 49:
		SkillRef.catat(st2, "mine_ore", 1, "iron_ore")
	_semak(SkillRef.level(st2, "mining") == 4 and str(SkillRef.info_milestone(st2, "mining").get("ayat", "")) == "Next: mine 50 iron ore (49/50)",
		"K7: 49/50 masih tersekat")
	SkillRef.catat(st2, "mine_ore", 1, "iron_ore")
	_semak(SkillRef.level(st2, "mining") == 5 and SkillRef.xp(st2, "mining") == 50,
		"K8: milestone 50/50 lepas -> level 5, baki XP 50 dikekalkan")
	# Milestone L10 Mining: 20 meteorite ice.
	var st3: Dictionary = SkillRef.lalai()
	st3["skills"]["mining"]["level"] = 9
	st3["skills"]["mining"]["xp"] = SkillRef.xp_untuk_level(9)
	SkillRef.semak_naik(st3, "mining")
	_semak(SkillRef.level(st3, "mining") == 9 and SkillRef.xp(st3, "mining") == 720,
		"K9: level 9 -> 10 perlukan 20 meteorite ice (XP 720 tersimpan)")
	for _i in 20:
		SkillRef.catat(st3, "mine_ice", 1)
	_semak(SkillRef.level(st3, "mining") == 10 and SkillRef.xp(st3, "mining") == 20,
		"K10: 20 meteorite ice lepas -> level 10, baki XP 20")
	# Level maksimum 20: isi semua milestone dan XP.
	var st4: Dictionary = SkillRef.lalai()
	st4["skills"]["firearm"]["counters"]["hits"] = 999
	SkillRef.catat(st4, "firearm_hit", 15200)
	_semak(SkillRef.level(st4, "firearm") == 20, "K11: level maksimum 20 dicapai")
	var xp20: int = SkillRef.xp(st4, "firearm")
	SkillRef.catat(st4, "firearm_hit", 50)
	_semak(SkillRef.level(st4, "firearm") == 20 and SkillRef.xp(st4, "firearm") == xp20,
		"K12: level 20 tidak naik lagi dan XP tidak bertambah")
	# Normalisasi data rosak / lama.
	var norm: Dictionary = SkillRef.normalis_data({"mining": {"level": 3, "xp": 10}})
	_semak(SkillRef.level(norm, "mining") == 3 and SkillRef.xp(norm, "mining") == 10
		and SkillRef.level(norm, "fishing") == 1 and SkillRef.xp(norm, "fishing") == 0,
		"K13: normalisasi data lama/rosak -> skill tiada dapat default")


func _uji_efek() -> void:
	# Setiap skill di level 11 (10 tingkat dari level 1).
	var st: Dictionary = SkillRef.lalai()
	for s in SkillRef.SENARAI:
		st["skills"][str(s["id"])]["level"] = 11
	var jangka := {
		"firearm_damage": 0.15, "firearm_reload": -0.05, "axe_damage": 0.15,
		"marksman_spread": -0.10, "marksman_range": 0.10,
		"drone_damage": 0.10, "drone_fire_rate": 0.10, "hunting_drop": 0.10,
		"toughness_hp": 20.0, "toughness_regen": 0.5,
		"mining_speed": 0.15, "prospecting_rare": 0.10, "ship_mining_speed": 0.15,
		"harvest_speed": 0.10, "harvest_yield": 0.10,
		"fishing_speed": 0.10, "fishing_yield": 0.10,
		"salvage_efficiency": 0.10, "salvage_recovery": 0.10,
		"smelting_time": -0.10, "fabrication_time": -0.10, "cooking_value": 0.20,
		"construction_durability": 0.15, "construction_repair_cost": -0.10,
		"power_usage": -0.10, "oxygen_usage": -0.10, "cold_protection": 0.10,
		"jetpack_fuel": -0.10, "move_speed": 0.10, "item_weight": -0.10,
		"hunger_rate": -0.10, "thirst_rate": -0.10, "map_radius": 0.30,
		"mechanic_wear": -0.10, "mechanic_repair": 0.10,
	}
	var semua_ada := true
	for k in jangka.keys():
		if not SkillRef.EFEK.has(k):
			semua_ada = false
			print("  efek hilang: ", k)
			continue
		var v: float = SkillRef.nilai(st, k)
		if not _dekat(v, float(jangka[k])):
			semua_ada = false
			print("  efek salah: %s = %s (jangka %s)" % [k, str(v), str(jangka[k])])
	_semak(semua_ada, "E1: semua %d efek dikira betul pada level 11" % jangka.size())
	_semak(SkillRef.EFEK.size() == jangka.size(), "E2: tiada efek tambahan tidak diuji")
	# Had maksimum: level 20 map_radius 3%/level = +57% dihadkan 40%.
	var st20: Dictionary = SkillRef.lalai()
	for s in SkillRef.SENARAI:
		st20["skills"][str(s["id"])]["level"] = 20
	_semak(_dekat(SkillRef.nilai(st20, "map_radius"), 0.40), "E3: had maksimum map_radius +40%")
	_semak(_dekat(SkillRef.nilai(st20, "mining_speed"), 0.285), "E4: Mining L20 = +28.5%")
	_semak(_dekat(SkillRef.darab(st20, "move_speed"), 1.19), "E5: darab move_speed L20 = 1.19")
	_semak(_dekat(SkillRef.kadar_masa(st20, "smelting_time"), 1.0 / 0.81), "E6: kadar_masa smelt L20 = 1/0.81")
	# Teks English.
	var st5: Dictionary = SkillRef.lalai()
	st5["skills"]["mining"]["level"] = 5
	_semak(SkillRef.teks_efek(st5, "mining") == "Mining Speed +6%",
		"E7: teks efek English 'Mining Speed +6%' pada level 5")
	_semak(SkillRef.teks_efek(st5, "firearm") == "Firearm Damage +0%, Reload Time +0%",
		"E8: teks efek level 1 dipaparkan tanpa nilai negatif pelik")


func _uji_sp_mp_sama() -> void:
	# SP (SkillManager) dan MP (SkillRef.catat di server) guna fungsi sama.
	var smp: Dictionary = SkillRef.lalai()
	var sm = get_node("/root/SkillManager")
	sm.reset()
	sm.tambah_aksi("mine_ore", 5, "iron_ore")
	sm.tambah_aksi("firearm_hit", 7)
	SkillRef.catat(smp, "mine_ore", 5, "iron_ore")
	SkillRef.catat(smp, "firearm_hit", 7)
	_semak(SkillRef.tanda(sm.data) == SkillRef.tanda(smp),
		"SMP1: SP dan MP beri XP, level dan kaunter sama untuk aksi sama")
	_semak(_dekat(sm.darab("move_speed"), SkillRef.darab(smp, "move_speed"))
		and sm.teks_efek("mining") == SkillRef.teks_efek(smp, "mining"),
		"SMP2: pengiraan efek SP dan MP identik")


func _uji_save_sp() -> void:
	var sm = get_node("/root/SkillManager")
	var sav = get_node("/root/SaveManager")
	var pemain := CharacterBody2D.new()
	pemain.name = "PemainUjiSkill"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	add_child(pemain)
	sav.mula_permainan_baru({"nama_pemain": "UjiSkill"})
	sm.reset()
	for _i in 40:
		sm.tambah_aksi("mine_ore", 1, "iron_ore")
	sm.tambah_aksi("smelt", 3, "iron_ingot")
	var data: Dictionary = sav._kumpul_data_state()
	var dp: Dictionary = data.get("player_data", {})
	_semak(typeof(dp.get("skill", null)) == TYPE_DICTIONARY
		and int(dp["skill"]["skills"]["mining"]["xp"]) == 40
		and int(dp["skill"]["skills"]["mining"]["counters"].get("iron_ore", 0)) == 40
		and int(dp["skill"]["skills"]["smelting"]["xp"]) == 6,
		"SV1: SaveManager simpan skill SP dalam player_data['skill']")
	# Simpan ke fail slot dan baca semula.
	var ok: bool = sav.save_game()
	var slot: String = str(sav.slot_aktif)
	var baca: Dictionary = sav._baca_fail_slot(sav._laluan_slot(slot)) if ok and slot != "" else {}
	var dp2: Dictionary = baca.get("player_data", {})
	_semak(ok and typeof(dp2.get("skill", null)) == TYPE_DICTIONARY,
		"SV2: fail save SP mengandungi skill")
	sm.reset()
	sm.pakai(dp2.get("skill", {}))
	_semak(sm.xp("mining") == 40 and SkillRef.kaunter(sm.data, "mining", "iron_ore") == 40
		and sm.xp("smelting") == 6,
		"SV3: load SP pulihkan level, XP dan kaunter skill")
	# Save lama tanpa skill -> default selamat.
	sm.pakai({"skills": {}})
	_semak(sm.level("mining") == 1 and sm.xp("mining") == 0 and sm.level("mechanic") == 1,
		"SV4: karakter/save lama tanpa skill dapat default level 1, XP 0")
	sm.pakai(dp.get("skill", {}).get("skills", {}).get("mining", {}))
	_semak(sm.level("mining") == 1 and sm.xp("mining") == 0,
		"SV5: data skill tidak lengkap dinormalkan selamat")
	if slot != "":
		sav.hapus_slot(slot)
	sav._kosongkan_state_sesi()
	pemain.queue_free()


func _uji_ui_status() -> void:
	var sm = get_node("/root/SkillManager")
	var inv = get_node("/root/InventoryManager")
	sm.reset()
	sm.data["skills"]["mining"]["level"] = 2
	sm.data["skills"]["mining"]["xp"] = 40
	sm.data["skills"]["firearm"]["level"] = 4
	sm.data["skills"]["firearm"]["xp"] = 320
	sm.data["skills"]["firearm"]["counters"]["hits"] = 23
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", [])
	inv.set("_memulihkan", false)
	var pemain := CharacterBody2D.new()
	pemain.name = "PemainUjiStatus"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	add_child(pemain)
	var vital := VitalPalsu.new()
	vital.name = "HealthComponent"
	pemain.add_child(vital)
	var status := StatusPalsu.new()
	status.name = "StatusPemain"
	pemain.add_child(status)
	var ui = INVENTORI_UI.instantiate()
	add_child(ui)
	ui.call("show_inventory")
	await _tunggu(120)
	var panel = ui.get("_panel") as Control
	var btn_stat := panel.get("butang_stat") as Button
	var btn_eq := panel.get("butang_equipment") as Button
	var btn_tw := panel.get("butang_tools_weapon") as Button
	var btn_st := panel.get("butang_status") as Button
	_semak(btn_stat != null and btn_eq != null and btn_tw != null and btn_st != null,
		"U1: empat tab/tile (Stat, Equipment, Tools/Weapon, Status) wujud")
	if btn_st != null:
		_semak(btn_st.name == "ButangStatus" and btn_st.tooltip_text == "Status"
			and btn_st.custom_minimum_size == Vector2(30.0, 30.0)
			and btn_st.get_theme_constant("icon_max_width") == 22
			and btn_st.icon != null,
			"U2: tab Status guna gaya tile sedia ada (30x30, ikon 22 px, PNG)")
		var r_tw := btn_tw.get_global_rect()
		var r_st := btn_st.get_global_rect()
		_semak(absf(r_tw.position.y - r_st.position.y) <= 0.5
			and r_st.position.x >= r_tw.end.x + 3.5
			and r_st.size.is_equal_approx(Vector2(30.0, 30.0))
			and btn_stat.text == "" and btn_eq.text == "" and btn_tw.text == "",
			"U3: Status di hujung baris sebagai tab ke-4, 3 tab lama kekal")
		_semak(btn_stat.tooltip_text == "Stat" and btn_eq.tooltip_text == "Equipment"
			and btn_tw.tooltip_text == "Tools / Weapon",
			"U4: nama 3 tab lama tidak berubah")
		var geo_lama: Array = []
		for b in [btn_stat, btn_eq, btn_tw]:
			geo_lama.append((b as Button).get_global_rect())
		btn_st.pressed.emit()
		await _tunggu(200)
		panel = ui.get("_panel") as Control
		_semak(panel != null and str(panel.get("mod_sumber")) == "pemain_status",
			"U5: tekan Status buka paparan Player Inventory mod pemain_status")
		if panel != null:
			var geo_baru: Array = []
			for nama_b in ["butang_stat", "butang_equipment", "butang_tools_weapon"]:
				var b2 := panel.get(nama_b) as Button
				geo_baru.append(b2.get_global_rect() if b2 != null else Rect2())
			_semak(geo_baru == geo_lama and panel.get_global_rect().size.is_equal_approx(Vector2(264.0, 472.0)),
				"U5b: saiz panel dan kedudukan 3 tab lama kekal sama selepas buka Status (%s vs %s, saiz %s)" % [str(geo_lama), str(geo_baru), str(panel.get_global_rect().size)])
	if panel == null:
		ui.queue_free()
		return
	var senarai := panel.find_child("SenaraiSkill", true, false) as VBoxContainer
	var skrol := panel.find_child("ScrollStatus", true, false) as ScrollContainer
	_semak(senarai != null and skrol != null, "U6: senarai skill boleh skrol (ScrollStatus + SenaraiSkill)")
	_semak(panel.find_child("BaseState", true, false) != null
		and panel.find_child("RuangStatPemain", true, false) != null,
		"U7: header avatar dan stat kekal dalam tab Status")
	if senarai == null:
		ui.queue_free()
		return
	var baris: Array = []
	var kategori: Array = []
	for c in senarai.get_children():
		if c.name.begins_with("Skill_"):
			baris.append(c)
		elif c.name.begins_with("Kategori_"):
			kategori.append(str(c.get("text")))
	_semak(baris.size() == 24, "U8: 24 baris skill dipaparkan (%d)" % baris.size())
	_semak(kategori == ["COMBAT", "MINING", "GATHERING", "CRAFTING", "SURVIVAL"],
		"U9: 5 tajuk kategori ikut susunan")
	var baris_sah := true
	var ikon_22 := true
	for b in baris:
		var ikon := b.find_child("IkonSkill", true, false) as TextureRect
		var nama := b.find_child("NamaSkill", true, false) as Label
		var lv := b.find_child("LevelSkill", true, false) as Label
		var bar := b.find_child("XpBar", true, false) as ProgressBar
		var efek := b.find_child("EfekSkill", true, false) as Label
		if ikon == null or nama == null or lv == null or bar == null or efek == null:
			baris_sah = false
			continue
		if ikon.custom_minimum_size != Vector2(22.0, 22.0) or ikon.texture == null:
			ikon_22 = false
		if not lv.text.begins_with("Level ") or efek.text.strip_edges() == "":
			baris_sah = false
	_semak(baris_sah, "U10: setiap baris ada ikon, nama, 'Level X', bar XP dan teks efek English")
	_semak(ikon_22, "U11: semua ikon skill 22 px dan bertekstur")
	var b_mining := senarai.get_node_or_null("Skill_mining") as Control
	var b_firearm := senarai.get_node_or_null("Skill_firearm") as Control
	if b_mining != null:
		var lv_m := b_mining.find_child("LevelSkill", true, false) as Label
		var bar_m := b_mining.find_child("XpBar", true, false) as ProgressBar
		var ms_m := b_mining.find_child("MilestoneSkill", true, false) as Label
		_semak(lv_m.text == "Level 2" and _dekat(bar_m.max_value, 160.0) and _dekat(bar_m.value, 40.0)
			and (ms_m == null or not ms_m.visible),
			"U12: bar XP Mining betul (40/160, Level 2) dan tiada milestone tersekat")
	if b_firearm != null:
		var bar_f := b_firearm.find_child("XpBar", true, false) as ProgressBar
		var ms_f := b_firearm.find_child("MilestoneSkill", true, false) as Label
		_semak(_dekat(bar_f.max_value, 320.0) and _dekat(bar_f.value, 320.0)
			and ms_f != null and ms_f.visible
			and ms_f.text == "Next: hit enemies 50 times (23/50)",
			"U13: milestone tersekat dipaparkan 'Next: hit enemies 50 times (23/50)'")
	ui.queue_free()
	await _tunggu(80)
