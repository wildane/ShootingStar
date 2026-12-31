extends Node

## Ujian kunci sasaran dan balas sasaran meteorit BotMine:
## - S1-S3: Kunci sasaran tiada had 15s; kekal sampai meteorit pecah/hilang.
## - M1-M5: Satu cubaan guna A* penuh dengan masa cukup (bukan 2s); tukar
##   sasaran hanya selepas dua cubaan gagal; meteorit gagal diblok >= 60s dan
##   tidak dipilih semula sebagai sasaran.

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
	func tekan_wasd(_k: Array) -> void:
		bil_tekan += 1
	func lepas_semua_wasd() -> void:
		pass
	func kunci_untuk_arah(_a: Vector2) -> Array:
		return []

class FakeNav extends RefCounted:
	var gagal := false
	var panggilan: Array = []
	func pergi_ke(sasaran: Vector2, opsyen: Dictionary = {}) -> bool:
		panggilan.append({"sasaran": sasaran, "maks": float(opsyen.get("maks", 0.0)), "label": str(opsyen.get("label", ""))})
		return not gagal
	func di_base() -> bool:
		return false
	func dalam_kotak_base(_p: Vector2) -> bool:
		return false
	func dalam_lubang_gate_maya(_p: Vector2) -> bool:
		return false
	func boleh_capai(_p: Vector2) -> bool:
		return true

class BotUji extends Node:
	const KUNCI_AWAL := Vector2(144.0, 20.0)
	const SASARAN_STEEL := 10
	const ID_BESI := "item_0001"
	const ID_AIS := "item_0002"
	const BESI_PER_STEEL := 3
	const AIS_PER_STEEL := 1
	const MET_MINE_PERLAWATAN := 3
	const JARAK_SENTUH := 36.0
	const TENAGA_KE_CHARGER := 50.0
	const TEMPOH_MINE := 10.0
	const SELA_KLIK_MINE := 1.0
	var mod_npc := true
	var npc_host = null
	var _pemain: Node2D = null
	var bot_nav_lombong = null
	var bot_input_lombong = null
	var _generasi_teleport := 0
	var _steel_diminta := 0
	var log: Array = []
	func _di_base() -> bool:
		return false
	func tenaga() -> float:
		return 100.0
	func kira_output_steel() -> int:
		return 10
	func kira_inventori(_id: String) -> int:
		return 10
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
	bot.queue_free()
	host.queue_free()
	await get_tree().process_frame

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
	_semak(nav.panggilan.size() == 1 and float(nav.panggilan[0]["maks"]) >= 20.0,
		"M2: cubaan pertama guna A* penuh dengan masa cukup (maks=%.1fs)" % (
			float(nav.panggilan[0]["maks"]) if nav.panggilan.size() > 0 else 0.0))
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
		"M4: tukar sasaran selepas dua cubaan penuh; meteorit gagal diblok %.0fs" % baki)
	# Selepas blok, meteorit gagal tidak dipilih semula walaupun lebih dekat.
	var id_setelah: String = mine.cari_meteorit(false)
	_semak(id_setelah == "1",
		"M5: meteorit gagal tidak dipilih semula dalam tempoh blok (%s)" % id_setelah)
	var nav_blok_ms: int = int(BOT_NAV_SCRIPT.NAV_BLOK_MS)
	_semak(nav_blok_ms >= 60000,
		"M6: blacklist enjin nav >= 60s (%d ms)" % nav_blok_ms)
	m1.queue_free()
	m2.queue_free()
	bot.queue_free()
	host.queue_free()
	await get_tree().process_frame

func _jalan() -> void:
	await _uji_kunci_sasaran()
	await _uji_cubaan_penuh_blok()
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
