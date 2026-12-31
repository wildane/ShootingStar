extends Node

## Ujian kunci sasaran, balas sasaran dan peraturan Mine terbaru:
## - S1-S3: Kunci sasaran tiada had 15s; kekal sampai meteorit pecah/hilang.
## - M1-M6: Satu cubaan guna A* penuh dengan masa cukup (bukan 2s); tukar
##   sasaran hanya selepas dua cubaan gagal; meteorit gagal diblok >= 60s dan
##   tidak dipilih semula sebagai sasaran.
## - N1-N3: Tiada had masa melombong, tiada klik, kiraan hanya naik bila pecah.
## - B1-B3: Tiada balik base (bahan cukup/tenaga rendah/kiraan); tenaga habis
##   berhenti dan lapor.
## - K1-K4: Blacklist meteorit dan nav maksimum 3 entri; clear entri pecah.
## - R1: Tiada meteorit -> log dan bot kekal diam tanpa ronda.

const BOT_MINE_SCRIPT := preload("res://bot/lombong/BotMine.gd")
const BOT_NAV_SCRIPT := preload("res://bot/nav/BotNav.gd")

class MeteorUji extends Node2D:
	var hp := 10

class HostMeteor extends Node:
	var kamus: Dictionary = {}
	func npc_kamus_meteorit() -> Dictionary:
		return kamus

class FakeInput extends RefCounted:
	var bil_tekan := 0
	var klik_bil := 0
	func tekan_wasd(_k: Array) -> void:
		bil_tekan += 1
	func lepas_semua_wasd() -> void:
		pass
	func kunci_untuk_arah(_a: Vector2) -> Array:
		return []
	func kunci_arah_lapan(_a: Vector2) -> Array:
		return []
	func klik_dunia(_pos: Vector2) -> void:
		klik_bil += 1

class FakeNav extends RefCounted:
	var gagal := false
	var panggilan: Array = []
	var blok_dikeluarkan: Array = []
	var blacklist_dikosongkan := 0
	func pergi_ke(sasaran: Vector2, opsyen: Dictionary = {}) -> bool:
		panggilan.append({"sasaran": sasaran, "maks": float(opsyen.get("maks", 0.0)),
			"ada_maks": opsyen.has("maks"), "tanpa_had": bool(opsyen.get("tanpa_had", false)),
			"label": str(opsyen.get("label", ""))})
		return not gagal
	func di_base() -> bool:
		return false
	func dalam_kotak_base(_p: Vector2) -> bool:
		return false
	func dalam_lubang_gate_maya(_p: Vector2) -> bool:
		return false
	func boleh_capai(_p: Vector2) -> bool:
		return true
	func kosongkan_blacklist() -> void:
		blacklist_dikosongkan += 1
	func keluarkan_blok_sasaran(pos: Vector2) -> void:
		blok_dikeluarkan.append(pos)

class BotUji extends Node:
	const KUNCI_AWAL := Vector2(144.0, 20.0)
	const JEJARI_LALUAN := 18.0
	const MASK_HALANGAN := 2 | 4 | 8 | 16 | 128
	const MASK_GRID := 2 | 4 | 16
	const HAD_GRID := 1600
	const KOTAK_BASE_MIN := Vector2(36.0, 116.0)
	const KOTAK_BASE_MAKS := Vector2(252.0, 332.0)
	const SASARAN_STEEL := 10
	const ID_BESI := "item_0001"
	const ID_AIS := "item_0002"
	const BESI_PER_STEEL := 3
	const AIS_PER_STEEL := 1
	const MET_MINE_PERLAWATAN := 3
	const JARAK_SENTUH := 36.0
	const TENAGA_KE_CHARGER := 50.0
	var mod_npc := true
	var npc_host = null
	var _pemain: Node2D = null
	var bot_nav_lombong = null
	var bot_nav_storage = null
	var bot_input_lombong = null
	var _generasi_teleport := 0
	var _steel_diminta := 0
	var _di_base_nilai := false
	var tenaga_nilai := 100.0
	var output_steel := 10
	var inv_besi := 10
	var inv_ais := 10
	var gate_panggilan := 0
	var log: Array = []
	func _di_base() -> bool:
		return _di_base_nilai
	func tenaga() -> float:
		return tenaga_nilai
	func kira_output_steel() -> int:
		return output_steel
	func kira_inventori(id: String) -> int:
		return inv_besi if id == ID_BESI else inv_ais
	func gate_ke(_ke_angkasa: bool) -> void:
		gate_panggilan += 1
	func _log(teks: String) -> void:
		log.append(teks)

var lulus: bool = true

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _sedia_bot() -> Dictionary:
	var bot := BotUji.new()
	bot.name = "BotMineUji"
	add_child(bot)
	var pemain := Node2D.new()
	pemain.name = "Pemain"
	bot.add_child(pemain)
	pemain.global_position = Vector2.ZERO
	var host := HostMeteor.new()
	host.name = "HostMeteor"
	add_child(host)
	bot.npc_host = host
	bot._pemain = pemain
	var nav := FakeNav.new()
	bot.bot_nav_lombong = nav
	var inp := FakeInput.new()
	bot.bot_input_lombong = inp
	var mine = BOT_MINE_SCRIPT.new(bot)
	return {"bot": bot, "pemain": pemain, "host": host, "nav": nav, "inp": inp, "mine": mine}

func _meteor(ibu: Node, pos: Vector2, hp: int = 10) -> MeteorUji:
	var m := MeteorUji.new()
	m.hp = hp
	m.name = "Meteor%d" % int(pos.x)
	ibu.add_child(m)
	m.global_position = pos
	return m

func _lepas_fixture(f: Dictionary) -> void:
	for nama in ["bot", "host"]:
		var n = f.get(nama)
		if n != null and is_instance_valid(n):
			n.queue_free()
	await get_tree().process_frame

func _uji_kunci_sasaran() -> void:
	var f := _sedia_bot()
	var bot: BotUji = f["bot"]
	var host: HostMeteor = f["host"]
	var mine = f["mine"]
	var m1 := _meteor(self, Vector2(100.0, 0.0))
	var m2 := _meteor(self, Vector2(40.0, 0.0))
	host.kamus = {"1": m1, "2": m2}
	var id1: String = mine.cari_meteorit(false)
	_semak(id1 == "2", "S1: meteorit terdekat dipilih mula-mula (%s)" % id1)
	# Tambah meteorit lebih dekat selepas kunci: sasaran lama mesti kekal.
	var m3 := _meteor(self, Vector2(8.0, 0.0))
	host.kamus = {"1": m1, "2": m2, "3": m3}
	var id_sama: String = mine.cari_meteorit(false)
	_semak(id_sama == "2" and mine.get("_sasaran_kunci_hingga") == null,
		"S2: kunci sasaran kekal tanpa had 15s (%s)" % id_sama)
	# Meteorit pecah/hilang: kunci dilepas dan pilih seterusnya.
	host.kamus = {"1": m1, "3": m3}
	var id_baru: String = mine.cari_meteorit(false)
	_semak(id_baru == "3", "S3: kunci dilepas bila meteorit hilang/pecah, pilih seterusnya (%s)" % id_baru)
	m1.queue_free()
	m2.queue_free()
	m3.queue_free()
	await _lepas_fixture(f)

func _uji_cubaan_penuh_blok() -> void:
	var f := _sedia_bot()
	var bot: BotUji = f["bot"]
	var host: HostMeteor = f["host"]
	var nav: FakeNav = f["nav"]
	var mine = f["mine"]
	var m1 := _meteor(self, Vector2(200.0, 0.0))
	var m2 := _meteor(self, Vector2(100.0, 0.0))
	host.kamus = {"1": m1, "2": m2}
	nav.gagal = true
	# tick 1: idle -> mine_loop -> pilih sasaran -> navigate dalam tick sama.
	await mine.tick()
	_semak(str(mine.get("_sasaran_kunci_id")) == "2" and str(mine.get("_fasa")) == "navigate",
		"M1: sasaran dikunci dan fasa navigate bermula (id=%s fasa=%s)" % [
			str(mine.get("_sasaran_kunci_id")), str(mine.get("_fasa"))])
	# Cubaan pertama gagal penuh.
	await mine.tick()
	_semak(nav.panggilan.size() == 1 and bool(nav.panggilan[0].get("tanpa_had", false))
			and not bool(nav.panggilan[0].get("ada_maks", true)),
		"M2: cubaan pertama guna A* tanpa had masa (tanpa_had=%s ada_maks=%s)" % [
			str(nav.panggilan[0].get("tanpa_had", false)) if nav.panggilan.size() > 0 else "?",
			str(nav.panggilan[0].get("ada_maks", true)) if nav.panggilan.size() > 0 else "?"])
	_semak(str(mine.get("_sasaran_kunci_id")) == "2" and int(mine.get("_sasaran_gagal_kali")) == 1,
		"M3: belum tukar sasaran selepas satu cubaan gagal (id=%s gagal=%s)" % [
			str(mine.get("_sasaran_kunci_id")), str(mine.get("_sasaran_gagal_kali"))])
	# Cubaan kedua gagal penuh -> sekat >= 60s dan lepas kunci.
	await mine.tick()
	var blok: Dictionary = mine.get("_meteor_blok")
	var baki := 0.0
	if blok.has("2"):
		baki = float(blok["2"]) - Time.get_ticks_msec() / 1000.0
	_semak(nav.panggilan.size() == 2 and baki >= 59.0 and str(mine.get("_sasaran_kunci_id")) == "",
		"M4: tukar sasaran selepas dua cubaan gagal; meteorit gagal diblok %.0fs" % baki)
	# Selepas blok, meteorit gagal tidak dipilih semula walaupun lebih dekat.
	var id_setelah: String = mine.cari_meteorit(false)
	_semak(id_setelah == "1",
		"M5: meteorit gagal tidak dipilih semula dalam tempoh blok (%s)" % id_setelah)
	var nav_blok_ms: int = int(BOT_NAV_SCRIPT.NAV_BLOK_MS)
	_semak(nav_blok_ms >= 60000,
		"M6: blacklist enjin nav >= 60s (%d ms)" % nav_blok_ms)
	m1.queue_free()
	m2.queue_free()
	await _lepas_fixture(f)

func _uji_tiada_had_masa_dan_klik() -> void:
	var src := FileAccess.get_file_as_string("res://bot/lombong/BotMine.gd")
	_semak(src.find("TEMPOH_MINE") < 0 and src.find("_masa_mula_mine") < 0,
		"N1: tiada semakan had masa melombong dalam BotMine")
	_semak(src.find("klik_dunia") < 0,
		"N2: tiada panggilan klik_dunia dalam BotMine")
	_semak(src.find("balik_gate") < 0 and src.find("bahan_cukup") < 0
			and src.find("mine_di_angkasa") < 0 and src.find("pergi_dan_lombong") < 0,
		"N3: tiada fasa balik_gate/bahan_cukup atau fungsi lama mati")
	var f := _sedia_bot()
	var bot: BotUji = f["bot"]
	var host: HostMeteor = f["host"]
	var inp: FakeInput = f["inp"]
	var nav: FakeNav = f["nav"]
	var mine = f["mine"]
	var m1 := _meteor(host, Vector2(10.0, 0.0))
	host.kamus = {"1": m1}
	nav.gagal = false
	await mine.tick() # pilih sasaran -> navigate
	await mine.tick() # tiba -> mine_wait (tanpa klik)
	_semak(str(mine.get("_fasa")) == "mine_wait" and inp.klik_bil == 0,
		"N4: tiba di meteorit terus ke mine_wait tanpa klik (fasa=%s klik=%d)" % [
			str(mine.get("_fasa")), inp.klik_bil])
	# Kekal mine_wait tanpa tamat masa sementara meteor masih ada.
	for i in 5:
		await mine.tick()
	_semak(str(mine.get("_fasa")) == "mine_wait" and int(mine.get("_mine_dikira")) == 0
			and inp.klik_bil == 0 and inp.bil_tekan > 0,
		"N5: meteor wujud -> terus mine_wait, tiada klik, hadap ke meteorit (tekan=%d)" % inp.bil_tekan)
	# Meteor pecah/hilang -> kiraan naik dan blok entri meteor dibersihkan.
	host.kamus = {}
	await mine.tick()
	_semak(str(mine.get("_fasa")) == "mine_loop" and int(mine.get("_mine_dikira")) == 1
			and str(mine.get("_sasaran_kunci_id")) == ""
			and not (mine.get("_meteor_blok") as Dictionary).has("1")
			and nav.blok_dikeluarkan.size() >= 1,
		"N6: meteor pecah -> kiraan naik, kunci dan blok meteor/nav dibersihkan")
	m1.queue_free()
	await _lepas_fixture(f)

func _uji_tiada_balik_base() -> void:
	var f := _sedia_bot()
	var bot: BotUji = f["bot"]
	var host: HostMeteor = f["host"]
	var inp: FakeInput = f["inp"]
	var nav: FakeNav = f["nav"]
	var mine = f["mine"]
	# Bahan mentah cukup untuk 10 Steel; tenaga rendah tetapi masih > 0.
	bot.output_steel = 0
	bot.inv_besi = 99
	bot.inv_ais = 99
	bot.tenaga_nilai = 20.0
	nav.gagal = false
	var meteors: Array = []
	for i in 4:
		var m := _meteor(host, Vector2(80.0 + float(i) * 40.0, 0.0))
		host.kamus["%d" % (i + 1)] = m
		meteors.append(m)
	var tiada_balik := true
	for i in 4:
		await mine.tick() # mine_loop -> navigate
		await mine.tick() # navigate -> mine_wait
		var id_met := str(mine.get("_sasaran_met"))
		if id_met == "" or str(mine.get("_fasa")) == "balik_gate":
			tiada_balik = false
			break
		if host.kamus.has(id_met):
			host.kamus.erase(id_met)
		await mine.tick() # meteor hilang -> kira, mine_loop
		if str(mine.get("_fasa")) != "mine_loop":
			tiada_balik = false
			break
	_semak(tiada_balik and int(mine.get("_mine_dikira")) == 4 and bot.gate_panggilan == 0,
		"B1: 4 meteor pecah dengan bahan cukup/tenaga rendah -> terus cari seterusnya, tiada balik base (kira=%d gate=%d)" % [
			int(mine.get("_mine_dikira")), bot.gate_panggilan])
	_semak(str(mine.get("_fasa")) != "balik_gate" and str(mine.get("_fasa")) != "selesai",
		"B2: tiada fasa balik_gate/selesai selepas kiraan melebihi had lama (fasa=%s)" % str(mine.get("_fasa")))
	# Tenaga habis: berhenti dan lapor, bukan balik base.
	bot.tenaga_nilai = 0.0
	var hasil: String = await mine.tick()
	var lapor := false
	for l in bot.log:
		if str(l).find("Tenaga habis") >= 0:
			lapor = true
	_semak(hasil == "tenaga_habis" and lapor and bot.gate_panggilan == 0,
		"B3: tenaga habis berhenti dan lapor tanpa balik base (hasil=%s gate=%d)" % [hasil, bot.gate_panggilan])
	_semak(bot.kira_output_steel() == 0 and bot.kira_inventori(BotUji.ID_BESI) == 99,
		"B4: bahan cukup tidak lagi mencetuskan balik base")
	for m in meteors:
		m.queue_free()
	await _lepas_fixture(f)

func _uji_blacklist_maks() -> void:
	var f := _sedia_bot()
	var bot: BotUji = f["bot"]
	var nav: FakeNav = f["nav"]
	var mine = f["mine"]
	for id_met in ["a", "b", "c", "d"]:
		mine.call("_blok_meteor", id_met)
	var blok: Dictionary = mine.get("_meteor_blok")
	_semak(blok.size() == 3 and not blok.has("a") and blok.has("b") and blok.has("c") and blok.has("d"),
		"K1: blok meteorit simpan maksimum 3 entri; entri keempat buang paling lama (%s)" % str(blok.keys()))
	mine.call("_blok_meteor", "e")
	_semak(blok.size() == 3 and not blok.has("b") and blok.has("e"),
		"K2: entri keempat seterusnya buang entri paling lama (%s)" % str(blok.keys()))
	mine.call("_lepas_blok_meteor", "c", Vector2(120.0, 40.0))
	_semak(not blok.has("c") and nav.blok_dikeluarkan.has(Vector2(120.0, 40.0)),
		"K3: entri meteorit berkenaan dibersihkan bila meteor pecah")
	# Blacklist nav maksimum 3 dan clear semua.
	var e = BOT_NAV_SCRIPT.new(bot)
	for i in 4:
		var p := Vector2(100.0 + float(i) * 32.0, 0.0)
		e._catat_gagal_sasaran(p, "m%d" % i)
		e._catat_gagal_sasaran(p, "m%d" % i)
	var nav_blok: Dictionary = e.get("_blok_sasaran")
	var kunci_pertama: Vector2 = e._kunci_sasaran(Vector2(100.0, 0.0))
	var kunci_akhir: Vector2 = e._kunci_sasaran(Vector2(196.0, 0.0))
	_semak(nav_blok.size() == 3 and not nav_blok.has(kunci_pertama) and nav_blok.has(kunci_akhir),
		"K4: blacklist nav simpan maksimum 3 entri; entri keempat buang paling lama (%d)" % nav_blok.size())
	e.keluarkan_blok_sasaran(Vector2(196.0, 0.0))
	_semak(not nav_blok.has(kunci_akhir) and not (e.get("_cubaan_sasaran") as Dictionary).has(kunci_akhir),
		"K5: clear entri nav untuk meteorit berkenaan")
	e.kosongkan_blacklist()
	_semak(nav_blok.is_empty() and (e.get("_cubaan_sasaran") as Dictionary).is_empty(),
		"K6: kosongkan_blacklist clear semua blacklist nav")
	await _lepas_fixture(f)

func _uji_tiada_meteor_diam() -> void:
	var f := _sedia_bot()
	var bot: BotUji = f["bot"]
	var host: HostMeteor = f["host"]
	var nav: FakeNav = f["nav"]
	var inp: FakeInput = f["inp"]
	var mine = f["mine"]
	host.kamus = {}
	var hasil: String = await mine.tick()
	var ada_log := false
	for l in bot.log:
		if str(l).find("Tiada meteorit") >= 0:
			ada_log = true
			break
	_semak(hasil == "tiada_meteorit" and nav.panggilan.is_empty() and ada_log,
		"R1: tiada meteorit -> log dan kekal diam, tiada ronda (hasil=%s nav=%d log=%s)" % [hasil, nav.panggilan.size(), str(ada_log)])
	var tekan_awal := inp.bil_tekan
	await mine.tick()
	_semak(nav.panggilan.is_empty() and inp.bil_tekan == tekan_awal,
		"R2: tick seterusnya tanpa meteorit kekal diam tanpa perjalanan (nav=%d tekan=%d)" % [nav.panggilan.size(), inp.bil_tekan - tekan_awal])
	await _lepas_fixture(f)

func _jalan() -> void:
	await _uji_kunci_sasaran()
	await _uji_cubaan_penuh_blok()
	await _uji_tiada_had_masa_dan_klik()
	await _uji_tiada_balik_base()
	await _uji_blacklist_maks()
	await _uji_tiada_meteor_diam()
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
