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

class StorageModulUji extends Node2D:
	var simpanan: Array = []
	func _ready() -> void:
		add_to_group("Storage")
	func bilangan_storan(id_item: String) -> int:
		for e in simpanan:
			if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
				return int(e.get("kuantiti", 0))
		return 0

class KitchenModulUji extends Node2D:
	func _ready() -> void:
		add_to_group("Kitchen")

class StesenCasUji extends Node2D:
	func _ready() -> void:
		add_to_group("StesenCasUji")

class FakeNavModul extends RefCounted:
	var bot: Node
	var panggilan: Array = []
	func dalam_base_fizikal(c: Vector2) -> bool:
		return Rect2(0.0, 0.0, 100.0, 100.0).has_point(c)
	func pergi_ke(sasaran: Vector2, opsyen: Dictionary = {}) -> bool:
		panggilan.append({"sasaran": sasaran, "label": str(opsyen.get("label", ""))})
		if bot != null and bot._pemain != null:
			bot._pemain.global_position = sasaran
		return true
	func lepas_semua_wasd() -> void:
		pass

class FakeGateModul extends RefCounted:
	var bot: Node
	var panggilan: Array = []
	func pergi_dan_guna_gate(ke_angkasa: bool) -> bool:
		panggilan.append(ke_angkasa)
		if bot != null and bot._pemain != null:
			bot._pemain.global_position = Vector2(200.0, 0.0) if ke_angkasa else Vector2(10.0, 10.0)
		return true

class FakeInputModul extends RefCounted:
	func lepas_semua_wasd() -> void:
		pass

class BotModulUji extends Node:
	const KUNCI_WASD := [KEY_W, KEY_A, KEY_S, KEY_D]
	const KOTAK_BASE_MIN := Vector2(0.0, 0.0)
	const KOTAK_BASE_MAKS := Vector2(100.0, 100.0)
	const TENAGA_KE_CHARGER := 50.0
	const TENAGA_PULIH_MIN := 30.0
	const TENAGA_PENUH := 100.0
	const JARAK_CAS := 20.0
	const NAMA_KUMPULAN_CAS := "StesenCasUji"
	const NAMA_NOD_CAS := "StesenCasUji"
	var mod_npc := false
	var npc_host = null
	var _pemain: Node2D = null
	var _level: Node = null
	var bot_nav_storage
	var bot_nav_energi
	var bot_gate_storage
	var bot_input_storage
	var bot_input_energi
	var log: Array = []
	func _di_base() -> bool:
		if bot_nav_storage == null:
			return false
		return bool(bot_nav_storage.dalam_base_fizikal(_pemain.global_position))
	func _log(teks: String) -> void:
		log.append(teks)
	func _tunggu(_saat: float) -> void:
		await get_tree().create_timer(0.001).timeout

class BotEnergiModulUji extends BotModulUji:
	var tenaga_nilai := 20.0
	func tenaga() -> float:
		return tenaga_nilai
	func tenaga_maks() -> float:
		return 100.0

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

class BotLogUji extends "res://bot/bot_main.gd":
	var log_uji: Array = []
	func _log(teks: String) -> void:
		log_uji.append(teks)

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

	# 6. Hunger, Thirsty, Overweight mula dari angkasa, asteroid dan base.
	await _uji_modul_dari_posisi()
	# 7. Tukar modul semasa navigasi berjalan -> batal serta-merta.
	await _uji_tukar_modul_semasa_nav()
	# 8. Modul ditolak bila Debug Bot OFF -> log jelas.
	_uji_tolak_modul_debug_off()

	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)

func _bina_modul_fx(pos_awal: Vector2, pos_storage: Vector2, pos_kitchen: Vector2, isi_storage: Array, kelas_bot = BotModulUji, pakai_kitchen := false) -> Dictionary:
	var akar := Node2D.new()
	add_child(akar)
	var pemain := Node2D.new()
	pemain.name = "PemainModul"
	akar.add_child(pemain)
	pemain.global_position = pos_awal
	var bot = kelas_bot.new()
	bot.name = "BotModul"
	akar.add_child(bot)
	bot._level = akar
	bot._pemain = pemain
	var nav := FakeNavModul.new()
	nav.bot = bot
	bot.bot_nav_storage = nav
	bot.bot_nav_energi = nav
	var gate := FakeGateModul.new()
	gate.bot = bot
	bot.bot_gate_storage = gate
	bot.bot_input_storage = FakeInputModul.new()
	bot.bot_input_energi = FakeInputModul.new()
	var s := StorageModulUji.new()
	s.name = "StorageModul"
	s.simpanan = isi_storage.duplicate(true)
	akar.add_child(s)
	s.global_position = pos_storage
	var k: Node2D = null
	if pakai_kitchen:
		var kk := KitchenModulUji.new()
		kk.name = "KitchenModul"
		akar.add_child(kk)
		kk.global_position = pos_kitchen
		k = kk
	return {"akar": akar, "bot": bot, "pemain": pemain, "nav": nav, "gate": gate, "storage": s, "kitchen": k}

func _tutup_modul_fx(fx: Dictionary) -> void:
	var akar = fx.get("akar")
	if akar != null and is_instance_valid(akar):
		akar.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

func _ada_label(nav: FakeNavModul, label: String) -> bool:
	for p in nav.panggilan:
		if str(p.get("label", "")) == label:
			return true
	return false

func _uji_hunger_posisi(label_posisi: String, pos_awal: Vector2, pos_storage: Vector2, pos_kitchen: Vector2, jangka_gate: bool) -> void:
	NetworkManager.vital_tersimpan = {"hunger": 10.0, "thirsty": 100.0}
	NetworkManager.inventori_tersimpan = [{"id": "item_0005", "kuantiti": 1}]
	var fx := _bina_modul_fx(pos_awal, pos_storage, pos_kitchen,
		[{"id": "item_0005", "kuantiti": 2}], BotModulUji, true)
	await get_tree().process_frame
	var bot: BotModulUji = fx["bot"]
	var nav: FakeNavModul = fx["nav"]
	var gate: FakeGateModul = fx["gate"]
	var pemain: Node2D = fx["pemain"]
	var mod = preload("res://bot/BotModulHunger.gd").new(bot)
	var hasil: String = await mod.jalankan()
	_semak(hasil == "siap" and _ada_label(nav, "storage hunger") and _ada_label(nav, "kitchen")
			and pemain.global_position.distance_to(pos_kitchen + Vector2(0.0, 18.0)) <= 2.0
			and gate.panggilan.size() == 1 and bool(gate.panggilan[0]) == jangka_gate,
		"H-%s: Hunger mula dari %s sampai storage & kitchen (hasil=%s pos=%.0f,%.0f gate=%s)" % [
			label_posisi, label_posisi, hasil, pemain.global_position.x, pemain.global_position.y, str(gate.panggilan)])
	await _tutup_modul_fx(fx)

func _uji_thirsty_posisi(label_posisi: String, pos_awal: Vector2, pos_storage: Vector2, jangka_gate: bool) -> void:
	NetworkManager.vital_tersimpan = {"hunger": 100.0, "thirsty": 10.0}
	NetworkManager.inventori_tersimpan = []
	var fx := _bina_modul_fx(pos_awal, pos_storage, Vector2.ZERO,
		[{"id": "item_0010", "kuantiti": 2}], BotModulUji, false)
	await get_tree().process_frame
	var bot: BotModulUji = fx["bot"]
	var nav: FakeNavModul = fx["nav"]
	var gate: FakeGateModul = fx["gate"]
	var pemain: Node2D = fx["pemain"]
	var mod = preload("res://bot/BotModulThirsty.gd").new(bot)
	var hasil: String = await mod.jalankan()
	_semak(hasil != "siap" and hasil != "tiada_air" and _ada_label(nav, "storage thirsty")
			and pemain.global_position.distance_to(pos_storage) <= 2.0
			and gate.panggilan.size() == 1 and bool(gate.panggilan[0]) == jangka_gate,
		"T-%s: Thirsty mula dari %s sampai storage (hasil=%s pos=%.0f,%.0f gate=%s)" % [
			label_posisi, label_posisi, hasil, pemain.global_position.x, pemain.global_position.y, str(gate.panggilan)])
	await _tutup_modul_fx(fx)

func _uji_overweight_posisi(label_posisi: String, pos_awal: Vector2, pos_storage: Vector2, jangka_gate: bool) -> void:
	NetworkManager.vital_tersimpan = {"hunger": 100.0, "thirsty": 100.0}
	NetworkManager.inventori_tersimpan = [{"id": "item_0001", "kuantiti": 2000}]
	var fx := _bina_modul_fx(pos_awal, pos_storage, Vector2.ZERO,
		[{"id": "item_0001", "kuantiti": 0}], BotModulUji, false)
	await get_tree().process_frame
	var bot: BotModulUji = fx["bot"]
	var nav: FakeNavModul = fx["nav"]
	var gate: FakeGateModul = fx["gate"]
	var pemain: Node2D = fx["pemain"]
	var mod = preload("res://bot/BotModulOverweight.gd").new(bot)
	var hasil: String = await mod.jalankan()
	_semak(hasil != "tiada_storage" and _ada_label(nav, "storage overweight")
			and pemain.global_position.distance_to(pos_storage) <= 2.0
			and gate.panggilan.size() == 1 and bool(gate.panggilan[0]) == jangka_gate,
		"O-%s: Overweight mula dari %s sampai storage (hasil=%s pos=%.0f,%.0f gate=%s)" % [
			label_posisi, label_posisi, hasil, pemain.global_position.x, pemain.global_position.y, str(gate.panggilan)])
	await _tutup_modul_fx(fx)

func _uji_modul_dari_posisi() -> void:
	var asal_inv = NetworkManager.inventori_tersimpan.duplicate(true)
	var asal_vital = NetworkManager.vital_tersimpan.duplicate(true)
	var posisi := [
		["angkasa", Vector2(200.0, 0.0), Vector2(30.0, 10.0), false],
		["asteroid", Vector2(-300.0, 0.0), Vector2(30.0, 10.0), false],
		["base", Vector2(10.0, 10.0), Vector2(200.0, 0.0), true],
	]
	for p in posisi:
		var nama: String = p[0]
		var awal: Vector2 = p[1]
		var stor: Vector2 = p[2]
		var keluar: bool = p[3]
		var dapur := stor + Vector2(15.0, 0.0)
		await _uji_hunger_posisi(nama, awal, stor, dapur, keluar)
		await _uji_thirsty_posisi(nama, awal, stor, keluar)
		await _uji_overweight_posisi(nama, awal, stor, keluar)
	# 7. Energi boleh mula dari angkasa: masuk base ikut gate lalu cas.
	NetworkManager.vital_tersimpan = {"tenaga": 20.0, "max_energy": 100.0}
	var fx_e := _bina_modul_fx(Vector2(200.0, 0.0), Vector2(10.0, 10.0), Vector2.ZERO, [], BotEnergiModulUji, false)
	var stesen := StesenCasUji.new()
	stesen.name = "StesenCasModul"
	fx_e["akar"].add_child(stesen)
	stesen.global_position = Vector2(40.0, 10.0)
	await get_tree().process_frame
	var bot_e: BotEnergiModulUji = fx_e["bot"]
	var nav_e: FakeNavModul = fx_e["nav"]
	var gate_e: FakeGateModul = fx_e["gate"]
	var mod_e = preload("res://bot/energi/BotEnergy.gd").new(bot_e)
	bot_e.tenaga_nilai = 20.0
	var hasil_e: String = await mod_e.jalankan_state()
	_semak(hasil_e == "cas_selesai" and gate_e.panggilan == [false] and nav_e.panggilan.size() >= 1,
		"E1: Energi dari angkasa masuk gate lalu pergi ke stesen cas (hasil=%s gate=%s nav=%d)" % [hasil_e, str(gate_e.panggilan), nav_e.panggilan.size()])
	await _tutup_modul_fx(fx_e)
	# 8. Pulih tidak mencetus sendiri hanya kerana bot jauh di angkasa/base.
	NetworkManager.vital_tersimpan = asal_vital
	NetworkManager.inventori_tersimpan = asal_inv

func _tick_di_belakang(bm: Node, out: Dictionary) -> void:
	await bm._tick_bot()
	out["selesai"] = true

func _uji_tukar_modul_semasa_nav() -> void:
	var bm = _bina_bot()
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
	_semak(long_mine.panggilan == 1 and not bool(out.get("selesai", false)),
		"7a: modul mine sedang berjalan dalam navigasi sebelum tukar (panggilan=%d selesai=%s)" % [
			long_mine.panggilan, str(out.get("selesai", false))])
	bm.set_modul_paksa("craft")
	var gen1 := int(bm.get("_generasi_teleport"))
	for i in 8:
		await get_tree().physics_frame
	_semak(gen1 == gen0 + 1 and long_mine.dibatalkan and bool(out.get("selesai", false)) and inp.lepas >= 1,
		"7b: tukar modul naikkan generasi, hentikan WASD dan batalkan navigasi lama serta-merta (gen %d->%d batal=%s selesai=%s lepas=%d)" % [
			gen0, gen1, str(long_mine.dibatalkan), str(out.get("selesai", false)), inp.lepas])
	_semak(str(bm.get("_state_bot")) == "craft",
		"7c: modul baharu dipilih (state=%s)" % str(bm.get("_state_bot")))
	await bm._tick_bot()
	_semak(int(bm.bot_craft.panggilan) == 1 and long_mine.panggilan == 1,
		"7d: tick seterusnya mula modul baharu tanpa ulang modul lama (craft=%d mine=%d)" % [
			int(bm.bot_craft.panggilan), long_mine.panggilan])
	bm.free()

func _uji_tolak_modul_debug_off() -> void:
	var bm := BotLogUji.new()
	bm.debug_bot = false
	bm._state_bot = "mine"
	bm._modul_paksa = "auto"
	bm.set_modul_paksa("energi")
	var ada_log := false
	for l in bm.log_uji:
		if str(l).find("Modul energi ditolak: Debug bot OFF") >= 0:
			ada_log = true
			break
	_semak(ada_log and str(bm.get("_state_bot")) == "mine" and str(bm.get("_modul_paksa")) == "auto",
		"8a: modul ditolak bila Debug Bot OFF dengan log jelas (log=%s state=%s paksa=%s)" % [
			str(ada_log), str(bm.get("_state_bot")), str(bm.get("_modul_paksa"))])
	bm.free()
