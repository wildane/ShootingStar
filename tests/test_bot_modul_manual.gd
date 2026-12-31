extends Node

## Ujian modul manual bot:
## - Pilih Mine, siap satu gelung -> bot kekal Mine (bukan Craft).
## - Pilih Energi ketika tenaga penuh -> bot kekal Energi (tidak lompat Mine).

const BOT_MAIN := preload("res://bot/bot_main.gd")

class FakePulih extends RefCounted:
	func _perlu_respawn() -> bool:
		return false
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

	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
