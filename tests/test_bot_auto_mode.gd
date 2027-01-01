extends Node

## Ujian Auto Mode bot (Mine -> Overweight -> Storage -> Mine).

const BOT_MAIN := preload("res://bot/bot_main.gd")

class FakePulih extends RefCounted:
	func _perlu_respawn() -> bool:
		return false
	func bot_dalam_kapal() -> bool:
		return false
	func keluar_kapal() -> bool:
		return true
	func reset_fasa() -> void:
		pass

class FakeMine extends RefCounted:
	var hasil := "jalan"
	var panggilan := 0
	var reset_n := 0
	func tick() -> String:
		panggilan += 1
		return hasil
	func reset_fasa() -> void:
		reset_n += 1

class FakeStorage extends RefCounted:
	var hasil := "jalan"
	var panggilan := 0
	var reset_n := 0
	func tick() -> String:
		panggilan += 1
		return hasil
	func reset_fasa() -> void:
		reset_n += 1

class FakeOverweight extends RefCounted:
	var hasil := "jalan"
	var panggilan := 0
	var reset_n := 0
	var overweight := true
	func tick() -> String:
		panggilan += 1
		return hasil
	func reset_fasa() -> void:
		reset_n += 1
	func perlu_overweight() -> bool:
		return overweight
	func _berat_bot() -> float:
		return 120.0 if overweight else 10.0

class FakeNavBlok extends RefCounted:
	var dibersihkan := 0
	func kosongkan_blacklist() -> void:
		dibersihkan += 1

class FakeInputStop extends RefCounted:
	var lepas := 0
	func lepas_semua_wasd() -> void:
		lepas += 1

class FakeNavMine extends RefCounted:
	var bot: Node
	var panggilan := 0
	var dibatalkan := false
	func tick() -> String:
		panggilan += 1
		var gen := int(bot.get("_generasi_teleport"))
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 4000:
			if gen != int(bot.get("_generasi_teleport")):
				dibatalkan = true
				return "dibatalkan"
			await (Engine.get_main_loop() as SceneTree).physics_frame
		return "jalan"
	func reset_fasa() -> void:
		pass

class FakeCraftJalan extends RefCounted:
	var panggilan := 0
	func tick() -> String:
		panggilan += 1
		return "jalan"
	func reset_fasa() -> void:
		pass

class BotUji extends "res://bot/bot_main.gd":
	var log_uji: Array = []
	func _log(teks: String) -> void:
		log_uji.append(teks)

var lulus := true

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _ada_log(bot: Node, teks: String) -> bool:
	for l in bot.log_uji:
		if str(l).find(teks) >= 0:
			return true
	return false

func _bina_bot() -> BotUji:
	var bm = BotUji.new()
	bm.mod_npc = true
	bm.debug_bot = true
	bm.bot_pulih = FakePulih.new()
	bm.bot_mine = FakeMine.new()
	bm.bot_storage = FakeStorage.new()
	bm.bot_modul_overweight = FakeOverweight.new()
	bm.bot_craft = FakeCraftJalan.new()
	bm.bot_energy = FakeMine.new()
	bm.bot_nav_lombong = FakeNavBlok.new()
	bm._debug_nav = {"lombong": bm.bot_nav_lombong}
	bm.bot_input_lombong = FakeInputStop.new()
	bm.bot_input_storage = FakeInputStop.new()
	bm.bot_input_energi = FakeInputStop.new()
	bm.bot_input_smelter = FakeInputStop.new()
	bm.bot_input_pulih = FakeInputStop.new()
	bm.bot_input_asteroid = FakeInputStop.new()
	return bm

func _ready() -> void:
	call_deferred("_jalan")

func _jalan() -> void:
	# 1. Mine overweight -> tukar Overweight serta-merta sebelum tick mine.
	var bm1 = _bina_bot()
	bm1._auto_mode = true
	bm1._modul_paksa = "auto"
	bm1._state_bot = "mine"
	bm1.bot_modul_overweight.overweight = true
	bm1.bot_modul_overweight.hasil = "jalan"
	await bm1._tick_bot()
	_semak(str(bm1._state_bot) == "overweight" and int(bm1.bot_mine.panggilan) == 0 and int(bm1.bot_modul_overweight.panggilan) == 1,
		"1: mine overweight tukar ke overweight sebelum mine tick (state=%s mine=%d overweight=%d)" % [str(bm1._state_bot), int(bm1.bot_mine.panggilan), int(bm1.bot_modul_overweight.panggilan)])
	_semak(_ada_log(bm1, "AUTO: mine -> overweight") and _ada_log(bm1, "berat="),
		"1b: log peralihan auto ada sebab dan berat")

	# 2. Overweight normal/siap -> tukar Storage.
	var bm2 = _bina_bot()
	bm2._auto_mode = true
	bm2._modul_paksa = "auto"
	bm2._state_bot = "overweight"
	bm2.bot_modul_overweight.overweight = false
	bm2.bot_modul_overweight.hasil = "siap"
	await bm2._tick_bot()
	_semak(str(bm2._state_bot) == "storage" and int(bm2.bot_modul_overweight.panggilan) == 1,
		"2: overweight siap/normal tukar ke storage (state=%s overweight=%d)" % [str(bm2._state_bot), int(bm2.bot_modul_overweight.panggilan)])
	_semak(_ada_log(bm2, "AUTO: overweight -> storage"),
		"2b: log overweight->storage ada")

	# 2c. Overweight perlu lagi tapi berat sudah normal -> tetap tukar Storage.
	var bm2c = _bina_bot()
	bm2c._auto_mode = true
	bm2c._modul_paksa = "auto"
	bm2c._state_bot = "overweight"
	bm2c.bot_modul_overweight.overweight = false
	bm2c.bot_modul_overweight.hasil = "perlu_lagi"
	await bm2c._tick_bot()
	_semak(str(bm2c._state_bot) == "storage",
		"2c: overweight berat normal walau hasil perlu_lagi tetap ke storage (state=%s)" % str(bm2c._state_bot))

	# 3. Storage siap -> Mine. Storage diam -> Mine (auto sahaja).
	var bm3 = _bina_bot()
	bm3._auto_mode = true
	bm3._modul_paksa = "auto"
	bm3._state_bot = "storage"
	bm3.bot_modul_overweight.overweight = false
	bm3.bot_storage.hasil = "siap"
	await bm3._tick_bot()
	_semak(str(bm3._state_bot) == "mine",
		"3: storage siap dalam auto tukar ke mine (state=%s)" % str(bm3._state_bot))
	var bm3b = _bina_bot()
	bm3b._auto_mode = true
	bm3b._modul_paksa = "auto"
	bm3b._state_bot = "storage"
	bm3b.bot_modul_overweight.overweight = false
	bm3b.bot_storage.hasil = "diam"
	await bm3b._tick_bot()
	_semak(str(bm3b._state_bot) == "mine",
		"3b: storage diam dalam auto tukar ke mine (state=%s)" % str(bm3b._state_bot))

	# 4. Manual tetap tak bertukar.
	var bm4 = _bina_bot()
	bm4._auto_mode = false
	bm4._modul_paksa = "storage"
	bm4._state_bot = "storage"
	bm4.bot_modul_overweight.overweight = false
	bm4.bot_storage.hasil = "diam"
	await bm4._tick_bot()
	_semak(str(bm4._state_bot) == "storage" and not bm4._auto_mode_aktif(),
		"4: modul manual storage diam kekal storage (state=%s auto=%s)" % [str(bm4._state_bot), str(bm4._auto_mode_aktif())])
	var bm4b = _bina_bot()
	bm4b._auto_mode = false
	bm4b._modul_paksa = "mine"
	bm4b._state_bot = "mine"
	bm4b.bot_modul_overweight.overweight = true
	await bm4b._tick_bot()
	_semak(str(bm4b._state_bot) == "mine" and int(bm4b.bot_mine.panggilan) == 1,
		"4b: modul manual mine kekal walau overweight (state=%s mine=%d)" % [str(bm4b._state_bot), int(bm4b.bot_mine.panggilan)])

	# 5. Pilih manual semasa auto tutup auto.
	var bm5 = _bina_bot()
	bm5._auto_mode = true
	bm5._modul_paksa = "auto"
	bm5._state_bot = "mine"
	bm5.set_modul_paksa("storage")
	_semak(str(bm5._state_bot) == "storage" and not bm5._auto_mode_aktif() and str(bm5._modul_paksa) == "storage",
		"5: pilih manual semasa auto tutup auto (state=%s auto=%s paksa=%s)" % [str(bm5._state_bot), str(bm5._auto_mode_aktif()), str(bm5._modul_paksa)])

	# 5b. Pilih auto hidupkan auto.
	var bm5b = _bina_bot()
	bm5b._auto_mode = false
	bm5b._modul_paksa = "storage"
	bm5b._state_bot = "storage"
	bm5b.bot_modul_overweight.overweight = false
	bm5b.set_modul_paksa("auto")
	_semak(bm5b._auto_mode_aktif() and str(bm5b._state_bot) == "mine",
		"5b: pilih auto hidupkan auto mode dan mula mine (auto=%s state=%s)" % [str(bm5b._auto_mode_aktif()), str(bm5b._state_bot)])

	# 6. Tukar modul serta-merta batalkan navigasi (kekal dari tingkah laku sedia ada).
	await _uji_batal_nav()

	# 7. Semakan overweight sebelum storage dalam auto.
	var bm7 = _bina_bot()
	bm7._auto_mode = true
	bm7._modul_paksa = "auto"
	bm7._state_bot = "storage"
	bm7.bot_modul_overweight.overweight = true
	bm7.bot_modul_overweight.hasil = "jalan"
	bm7.bot_storage.hasil = "siap"
	await bm7._tick_bot()
	_semak(str(bm7._state_bot) == "overweight" and int(bm7.bot_storage.panggilan) == 0 and int(bm7.bot_modul_overweight.panggilan) == 1,
		"7: auto semak overweight sebelum storage (state=%s storage=%d overweight=%d)" % [str(bm7._state_bot), int(bm7.bot_storage.panggilan), int(bm7.bot_modul_overweight.panggilan)])

	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)

func _tick_di_belakang(bm: Node, out: Dictionary) -> void:
	await bm._tick_bot()
	out["selesai"] = true

func _uji_batal_nav() -> void:
	var bm = _bina_bot()
	bm._auto_mode = false
	bm.bot_craft = FakeCraftJalan.new()
	var long_mine := FakeNavMine.new()
	long_mine.bot = bm
	bm.bot_mine = long_mine
	var inp := FakeInputStop.new()
	bm.bot_input_lombong = inp
	bm.set_modul_paksa("mine")
	bm._state_bot = "mine"
	var gen0 := int(bm.get("_generasi_teleport"))
	var out := {"selesai": false}
	_tick_di_belakang(bm, out)
	await get_tree().physics_frame
	await get_tree().physics_frame
	bm.set_modul_paksa("craft")
	var gen1 := int(bm.get("_generasi_teleport"))
	for i in 8:
		await get_tree().physics_frame
	_semak(gen1 == gen0 + 1 and long_mine.dibatalkan and bool(out.get("selesai", false)) and inp.lepas >= 1,
		"6: tukar modul serta-merta batalkan navigasi (gen %d->%d batal=%s selesai=%s lepas=%d)" % [gen0, gen1, str(long_mine.dibatalkan), str(out.get("selesai", false)), inp.lepas])
	bm.free()
