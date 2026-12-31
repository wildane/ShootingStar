extends Node

## Ujian modul manual bot:
## - Pilih Mine, siap satu gelung -> bot kekal Mine (bukan Craft).
## - Pilih Energi ketika tenaga penuh -> bot kekal Energi (tidak lompat Mine).
## - Oksigen rendah dari modul Mine -> pulih oksigen dahulu, modul kekal Mine.
## - Bot dalam kapal -> keluar kapal dahulu, modul kekal Mine.

const BOT_MAIN := preload("res://bot/bot_main.gd")

class BotOksigenUji extends "res://bot/bot_main.gd":
	var panggilan_oksigen := 0
	func _perlu_oksigen_base() -> bool:
		return panggilan_oksigen == 0
	func _tick_oksigen(_gen: int) -> bool:
		panggilan_oksigen += 1
		return true

class FakePulih extends RefCounted:
	var dalam_kapal := false
	var panggilan_keluar := 0
	func _perlu_respawn() -> bool:
		return false
	func bot_dalam_kapal() -> bool:
		return dalam_kapal
	func keluar_kapal() -> bool:
		panggilan_keluar += 1
		dalam_kapal = false
		return true
	func reset_fasa() -> void:
		pass

class FakeMine extends RefCounted:
	var hasil := "bahan_cukup"
	var panggilan := 0
	func tick() -> String:
		panggilan += 1
		return hasil
	func reset_fasa() -> void:
		pass

class FakeEnergi extends RefCounted:
	var hasil := "tenaga_cukup"
	var panggilan := 0
	func tick() -> String:
		panggilan += 1
		return hasil
	func reset_fasa() -> void:
		pass

class FakeCraft extends RefCounted:
	var panggilan := 0
	func tick() -> String:
		panggilan += 1
		return "cukup"
	func reset_fasa() -> void:
		pass

class FakeNavBlok extends RefCounted:
	var dibersihkan := 0
	func kosongkan_blacklist() -> void:
		dibersihkan += 1

var lulus := true

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _bina_bot() -> Node:
	var bm = BOT_MAIN.new()
	bm.mod_npc = true
	bm.debug_bot = true
	bm.bot_pulih = FakePulih.new()
	bm.bot_mine = FakeMine.new()
	bm.bot_energy = FakeEnergi.new()
	bm.bot_craft = FakeCraft.new()
	return bm

func _ready() -> void:
	call_deferred("_jalan")

func _jalan() -> void:
	# 1. Mine siap satu gelung: modul kekal Mine, Craft tidak dipanggil.
	var bm1 = _bina_bot()
	bm1.set_modul_paksa("mine")
	bm1._debug_state_berlalu = "mine"
	await bm1._tick_bot()
	await bm1._tick_bot()
	_semak(str(bm1._state_bot) == "mine" and int(bm1.bot_mine.panggilan) == 2,
		"1: pilih Mine, siap gelung, bot kekal Mine (state=%s panggilan_mine=%d)" % [str(bm1._state_bot), int(bm1.bot_mine.panggilan)])
	_semak(int(bm1.bot_craft.panggilan) == 0,
		"1b: bot tidak lompat ke Craft (panggilan_craft=%d)" % int(bm1.bot_craft.panggilan))

	# 2. Energi penuh: modul kekal Energi, tidak lompat ke Mine.
	var bm2 = _bina_bot()
	bm2.set_modul_paksa("energi")
	bm2._debug_state_berlalu = "energi"
	await bm2._tick_bot()
	await bm2._tick_bot()
	_semak(str(bm2._state_bot) == "energi" and int(bm2.bot_energy.panggilan) == 2,
		"2: pilih Energi bila tenaga penuh, bot kekal Energi (state=%s panggilan_energi=%d)" % [str(bm2._state_bot), int(bm2.bot_energy.panggilan)])
	_semak(int(bm2.bot_mine.panggilan) == 0,
		"2b: bot tidak lompat ke Mine (panggilan_mine=%d)" % int(bm2.bot_mine.panggilan))

	# 3. Oksigen rendah dari modul Mine -> pulih oksigen dahulu, modul kekal Mine.
	var bm3 = BotOksigenUji.new()
	bm3.mod_npc = false
	bm3.debug_bot = true
	bm3.bot_pulih = FakePulih.new()
	bm3.bot_mine = FakeMine.new()
	bm3.bot_craft = FakeCraft.new()
	bm3.set_modul_paksa("mine")
	bm3._debug_state_berlalu = "mine"
	await bm3._tick_bot()
	_semak(int(bm3.panggilan_oksigen) == 1 and str(bm3._state_bot) == "mine" and int(bm3.bot_mine.panggilan) == 0,
		"3: oksigen rendah cetuskan pulih oksigen dahulu, modul kekal Mine (oksigen=%d state=%s mine=%d)" % [int(bm3.panggilan_oksigen), str(bm3._state_bot), int(bm3.bot_mine.panggilan)])
	await bm3._tick_bot()
	_semak(str(bm3._state_bot) == "mine" and int(bm3.bot_mine.panggilan) == 1 and int(bm3.bot_craft.panggilan) == 0,
		"3b: selepas pulih oksigen bot kembali modul Mine (state=%s mine=%d craft=%d)" % [str(bm3._state_bot), int(bm3.bot_mine.panggilan), int(bm3.bot_craft.panggilan)])

	# 4. Bot dalam kapal -> keluar kapal dahulu, modul kekal Mine.
	var bm4 = BOT_MAIN.new()
	bm4.mod_npc = false
	bm4.debug_bot = true
	var pulih4 = FakePulih.new()
	pulih4.dalam_kapal = true
	bm4.bot_pulih = pulih4
	bm4.bot_mine = FakeMine.new()
	bm4.bot_craft = FakeCraft.new()
	bm4.set_modul_paksa("mine")
	bm4._debug_state_berlalu = "mine"
	await bm4._tick_bot()
	_semak(int(pulih4.panggilan_keluar) == 1 and str(bm4._state_bot) == "mine" and int(bm4.bot_mine.panggilan) == 0,
		"4: bot dalam kapal cetuskan keluar kapal dahulu, modul kekal Mine (keluar=%d state=%s mine=%d)" % [int(pulih4.panggilan_keluar), str(bm4._state_bot), int(bm4.bot_mine.panggilan)])
	await bm4._tick_bot()
	_semak(not bool(pulih4.dalam_kapal) and str(bm4._state_bot) == "mine" and int(bm4.bot_mine.panggilan) == 1 and int(bm4.bot_craft.panggilan) == 0,
		"4b: selepas keluar kapal bot kembali modul Mine (state=%s mine=%d craft=%d)" % [str(bm4._state_bot), int(bm4.bot_mine.panggilan), int(bm4.bot_craft.panggilan)])

	# 5. Modul ditukar -> semua blacklist nav dibersihkan.
	var bm5 = _bina_bot()
	var navblok = FakeNavBlok.new()
	bm5.bot_nav_lombong = navblok
	bm5._debug_nav = {"lombong": navblok}
	bm5._reset_fasa_state("energi")
	_semak(int(navblok.dibersihkan) >= 1,
		"5: tukar modul kosongkan semua blacklist nav (dipanggil=%d)" % int(navblok.dibersihkan))

	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
