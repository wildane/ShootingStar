extends Node2D

## Ujian headless: panel Status (tab ke-4 Player Inventory) mesti papar skill
## Toughness yang sama macam gameplay, untuk SP dan MP.
## Kes data sebenar: Toughness level 2, XP 59, max HP 12, hp 12.
## - SP: HealthComponent kira max HP 12 daripada SkillManager; panel papar
##   "Level 2", "Max HP +2 HP", bar XP 59/160 dan Health "12.0 / 12.0".
## - MP: server simpan skill dalam profil["skill"]; mesej skill_sync dan
##   karakter_dipilih memakai data yang sama. SaveManager.mula_sesi_mp tidak
##   lagi reset SkillManager sehingga panel papar Level 2 +2 HP dengan max HP 12
##   daripada vital server.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const SkillRef := preload("res://scene/Skill/Skill.gd")
const INVENTORI_UI := preload("res://scene/Inventory/PlayerInventory.tscn")
const PANEL_SCRIPT := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")

const EMAIL := "wildane@gmail.com"

class VitalPalsu extends Node:
	var hp: float = 12.0
	var max_hp: float = 12.0

class StatusPalsu extends Node:
	var hunger: float = 100.0
	var thirsty: float = 100.0
	var max_hunger: float = 100.0

var lulus: bool = true

func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.is_ready = false
	NetworkManager.mod_server = false
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _data_toughness() -> Dictionary:
	var st: Dictionary = SkillRef.lalai()
	st["skills"]["toughness"]["level"] = 2
	st["skills"]["toughness"]["xp"] = 59
	return st

func _kemas_panel_status(tag: String, jangka_hp: String) -> void:
	var ui = INVENTORI_UI.instantiate()
	add_child(ui)
	ui.call("show_inventory")
	await _tunggu(120)
	var panel = ui.get("_panel") as Control
	var btn_status := panel.get("butang_status") as Button
	if btn_status != null:
		btn_status.pressed.emit()
	await _tunggu(200)
	panel = ui.get("_panel") as Control
	var baris: Node = null
	if panel != null:
		baris = panel.find_child("Skill_toughness", true, false)
	var lv: Label = baris.find_child("LevelSkill", true, false) as Label if baris != null else null
	var efek: Label = baris.find_child("EfekSkill", true, false) as Label if baris != null else null
	var xp: ProgressBar = baris.find_child("XpBar", true, false) as ProgressBar if baris != null else null
	var nilai_hp: Label = panel.find_child("Nilai_Health", true, false) as Label if panel != null else null
	_semak(lv != null and lv.text == "Level 2",
		"%s: panel papar Toughness Level 2 (%s)" % [tag, lv.text if lv != null else "tiada"])
	_semak(efek != null and efek.text == "Max HP +2 HP, Rest Regen +0.1 HP/s",
		"%s: panel papar efek Toughness 'Max HP +2 HP, Rest Regen +0.1 HP/s' (%s)" % [tag, efek.text if efek != null else "tiada"])
	_semak(xp != null and is_equal_approx(xp.max_value, 160.0) and is_equal_approx(xp.value, 59.0),
		"%s: bar XP Toughness 59/160 (Level 2 -> Level 3 perlu 160 XP)" % tag)
	_semak(nilai_hp != null and nilai_hp.text == jangka_hp,
		"%s: panel papar Health %s (%s)" % [tag, jangka_hp, nilai_hp.text if nilai_hp != null else "tiada"])
	ui.queue_free()
	await _tunggu(80)

func _uji_sp() -> void:
	SkillManager.pakai(_data_toughness())
	InventoryManager.senarai_barang.clear()
	var pemain: Node = ASTRO_SCENE.instantiate()
	pemain.set_meta("local", true)
	add_child(pemain)
	await _tunggu(160)
	var hc = pemain.get_node("HealthComponent")
	_semak(int(hc.get("max_hp")) == 12 and int(hc.get("hp")) == 12,
		"SP1: Toughness L2 -> HealthComponent max HP 12 (max_hp=%d, hp=%d)" % [
			int(hc.get("max_hp")), int(hc.get("hp"))])
	await _kemas_panel_status("SP2", "12.0 / 12.0")
	pemain.queue_free()
	await _tunggu(80)
	SkillManager.reset()

func _uji_mp() -> void:
	var srv = load("res://server/server_dunia.gd").new()
	srv.set("_karakter_klien", {
		"wildane@gmail.com": {
			"nama_pemain": "Monyet",
			"skill": _data_toughness(),
		},
	})
	srv.set("_vital_klien", {})
	var sk_srv: Dictionary = srv.call("_skill_untuk_email", EMAIL)
	var vital_srv: Dictionary = srv.call("_vital_email", EMAIL)
	_semak(SkillRef.level(sk_srv, "toughness") == 2 and SkillRef.xp(sk_srv, "toughness") == 59
			and int(vital_srv.get("max_hp", -1)) == 12,
		"MP1: server Monyet -> Toughness L2 XP 59, max HP 12 (level=%d xp=%d max_hp=%d)" % [
			SkillRef.level(sk_srv, "toughness"), SkillRef.xp(sk_srv, "toughness"),
			int(vital_srv.get("max_hp", -1))])
	_semak(is_equal_approx(SkillRef.nilai(sk_srv, "toughness_hp"), 2.0),
		"MP2: efek server toughness_hp = +2 HP")

	# Klien terima skill_sync, kemudian masuk MP (main menu panggil mula_sesi_mp).
	SkillManager.reset()
	NetworkManager.call("_pakai_skill_data", {"type": "skill_sync", "skill": sk_srv})
	_semak(SkillManager.level("toughness") == 2 and SkillManager.xp("toughness") == 59,
		"MP3: skill_sync klien pakai Toughness L2 XP 59")
	SaveManager.mula_sesi_mp()
	_semak(SkillManager.level("toughness") == 2 and SkillManager.xp("toughness") == 59,
		"MP4: mula_sesi_mp tidak reset skill rasmi server (kekal L2 XP 59)")

	# Klien terima karakter_dipilih: skill berada dalam data["profil"]["skill"].
	SkillManager.reset()
	NetworkManager.call("_pakai_skill_data", {
		"type": "karakter_dipilih",
		"profil": {"nama_pemain": "Monyet", "skill": sk_srv},
	})
	_semak(SkillManager.level("toughness") == 2 and SkillManager.xp("toughness") == 59,
		"MP5: karakter_dipilih baca profil['skill'] -> Toughness L2 XP 59")

	# Panel klien MP: HealthComponent sudah dapat max_hp 12 daripada vital server.
	var pemain := CharacterBody2D.new()
	pemain.name = "PemainMPUji"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	add_child(pemain)
	var vital := VitalPalsu.new()
	vital.name = "HealthComponent"
	pemain.add_child(vital)
	var status := StatusPalsu.new()
	status.name = "StatusPemain"
	pemain.add_child(status)
	await _kemas_panel_status("MP6", "12.0 / 12.0")
	pemain.queue_free()
	srv.free()
	SaveManager.bersihkan_sesi_mp()
	await _tunggu(80)

func _jalan() -> void:
	await _uji_sp()
	await _uji_mp()
	print("HASIL SKILL PANEL TOUGHNESS: " + ("LULUS" if lulus else "GAGAL"))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
