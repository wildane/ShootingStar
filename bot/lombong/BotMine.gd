extends RefCounted

var bot: Node

const METEOR_BLOK_SAAT := 60.0
const METEOR_BLOK_MAKS := 3
const METEOR_KELAJUAN_MIN := 10.0
## Titik ronda semua di angkasa, jauh di luar kotak base utama dan asteroid.
const TITIK_RONDA: Array[Vector2] = [
	Vector2(-260.0, -180.0),
	Vector2(40.0, -300.0),
	Vector2(380.0, -200.0),
	Vector2(420.0, 60.0),
]

var _sasaran_kunci_id := ""
var _sasaran_gagal_kali := 0
var _meteor_blok: Dictionary = {}
var _fasa := "idle"
var _mine_dikira := 0
var _sasaran_met := ""
var _sasaran_pos := Vector2.INF
var _ronda_i := 0
var _ronda_sasaran := Vector2.ZERO

func _init(b: Node) -> void:
	bot = b

func kamus_meteorit() -> Dictionary:
	if bool(bot.get("mod_npc")) and bot.get("npc_host") != null:
		return bot.npc_host.npc_kamus_meteorit()
	var mw: Node = bot._level.get_node_or_null("MultiplayerWorld") if bot._level != null else null
	if mw == null:
		return {}
	var d = mw.get("_meteorit")
	return d if typeof(d) == TYPE_DICTIONARY else {}

func meteorit(id_met: String) -> Node2D:
	var m = kamus_meteorit().get(id_met)
	if m is Node2D and is_instance_valid(m) and not m.is_queued_for_deletion():
		return m
	return null

func masa_laluan(jarak: float) -> float:
	return clampf(jarak / METEOR_KELAJUAN_MIN + 12.0, 20.0, 180.0)

func _dalam_base_bot() -> bool:
	if bot._di_base():
		return true
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	var nav = bot.get("bot_nav_storage")
	if nav != null and is_instance_valid(nav) and nav.has_method("dalam_asteroid_fizik"):
		return bool(nav.dalam_asteroid_fizik(bot._pemain.global_position))
	return false

func _kosongkan_blacklist_nav_lombong() -> void:
	var nav = bot.get("bot_nav_lombong")
	if nav != null and is_instance_valid(nav) and nav.has_method("kosongkan_blacklist"):
		nav.call("kosongkan_blacklist")

func _blok_meteor(id_met: String) -> void:
	if id_met == "":
		return
	var kini := Time.get_ticks_msec() / 1000.0
	for k in _meteor_blok.keys():
		if kini >= float(_meteor_blok[k]):
			_meteor_blok.erase(k)
	if not _meteor_blok.has(id_met):
		while _meteor_blok.size() >= METEOR_BLOK_MAKS:
			var k_lama = _meteor_blok.keys()[0]
			_meteor_blok.erase(k_lama)
	_meteor_blok[id_met] = kini + METEOR_BLOK_SAAT

func _lepas_blok_meteor(id_met: String, pos: Vector2 = Vector2.INF) -> void:
	_meteor_blok.erase(id_met)
	if bot._pemain != null and is_instance_valid(bot._pemain):
		if str(bot._pemain.get_meta("meteorit_gagal", "")) == id_met:
			bot._pemain.set_meta("meteorit_gagal", "")
			bot._pemain.set_meta("meteorit_gagal_masa", 0.0)
	if pos != Vector2.INF:
		var nav = bot.get("bot_nav_lombong")
		if nav != null and is_instance_valid(nav) and nav.has_method("keluarkan_blok_sasaran"):
			nav.call("keluarkan_blok_sasaran", pos)

func cari_meteorit(julat_jauh: bool = false) -> String:
	if bot._pemain == null:
		return ""
	if _sasaran_kunci_id != "" and _meteor_blok.has(_sasaran_kunci_id):
		if Time.get_ticks_msec() / 1000.0 < float(_meteor_blok[_sasaran_kunci_id]):
			_sasaran_kunci_id = ""
		else:
			_meteor_blok.erase(_sasaran_kunci_id)
	if _sasaran_kunci_id != "":
		var mk = meteorit(_sasaran_kunci_id)
		if mk == null or (mk.get("hp") != null and int(mk.get("hp")) <= 0):
			bot._log("Kunci sasaran %s hilang/pecah; pilih semula" % _sasaran_kunci_id)
			_lepas_blok_meteor(_sasaran_kunci_id, _sasaran_pos)
			_sasaran_kunci_id = ""
		else:
			# Kunci kekal sampai meteorit pecah atau hilang (tiada had masa).
			return _sasaran_kunci_id
	var pusat: Vector2 = bot._pemain.global_position
	var gagal_id := str(bot._pemain.get_meta("meteorit_gagal", ""))
	var gagal_masa := float(bot._pemain.get_meta("meteorit_gagal_masa", 0.0))
	var calon: Array = []
	for id_k in kamus_meteorit().keys():
		var m = kamus_meteorit()[id_k]
		if not (m is Node2D) or not is_instance_valid(m) or m.is_queued_for_deletion():
			continue
		var id_str := str(id_k)
		if _meteor_blok.has(id_str):
			if Time.get_ticks_msec() / 1000.0 < float(_meteor_blok[id_str]):
				continue
			else:
				_meteor_blok.erase(id_str)
		if id_str == gagal_id and Time.get_ticks_msec() / 1000.0 - gagal_masa < METEOR_BLOK_SAAT:
			continue
		var hp = m.get("hp")
		if hp != null and int(hp) <= 0:
			continue
		var pos: Vector2 = (m as Node2D).global_position
		if pos.y > 285.0 and pos.x > 78.0 and pos.x < 202.0:
			continue
		if not bot.bot_nav_lombong.di_base() and bot.bot_nav_lombong.dalam_kotak_base(pos) and not bot.bot_nav_lombong.dalam_lubang_gate_maya(pos):
			continue
		var d: float = pusat.distance_to(pos)
		calon.append({"id": id_str, "pos": pos, "d": d})
	if not calon.is_empty():
		calon.sort_custom(func(a, b): return a["d"] < b["d"])
		var terpilih := ""
		for c in calon:
			if bot.bot_nav_lombong.boleh_capai(c["pos"]):
				terpilih = c["id"]
				break
		if terpilih == "":
			terpilih = calon[0]["id"]
		var m2 := meteorit(terpilih)
		if m2 != null:
			var jarak_terpilih := 0.0
			for c in calon:
				if c["id"] == terpilih:
					jarak_terpilih = c["d"]
					break
			bot._log("%s %s (%.0f, %.0f) jarak %.0f" % [
				"Meteorit jauh sasaran" if julat_jauh else "Meteorit sasaran",
				terpilih, m2.global_position.x, m2.global_position.y, jarak_terpilih])
			_sasaran_kunci_id = terpilih
			_sasaran_pos = m2.global_position
			_sasaran_gagal_kali = 0
			return terpilih
	return ""

func reset_fasa() -> void:
	_fasa = "idle"
	_mine_dikira = 0
	_sasaran_met = ""
	_sasaran_pos = Vector2.INF
	_sasaran_kunci_id = ""
	_sasaran_gagal_kali = 0
	_meteor_blok.clear()
	_ronda_i = 0
	_kosongkan_blacklist_nav_lombong()

func tick() -> String:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return "tiada_pemain"
	var gen := int(bot.get("_generasi_teleport")) if "_generasi_teleport" in bot else 0
	if bot.tenaga() <= 0.0:
		bot.bot_input_lombong.lepas_semua_wasd()
		if _fasa != "tenaga_habis":
			_fasa = "tenaga_habis"
			bot._log("Tenaga habis; berhenti melombong tanpa balik base.")
		return "tenaga_habis"
	if _fasa == "tenaga_habis":
		_fasa = "mine_loop"
	# Jika dalam base, keluar gate dulu.
	if _dalam_base_bot():
		if _fasa != "keluar_gate":
			_fasa = "keluar_gate"
		var keluar: bool = await bot.gate_ke(true)
		if "_generasi_teleport" in bot and gen != int(bot.get("_generasi_teleport")):
			bot.bot_input_lombong.lepas_semua_wasd()
			return "dibatalkan"
		if not keluar:
			_fasa = "idle"
			return "gagal_keluar_gate"
		_fasa = "mine_loop"
		_mine_dikira = 0
		_sasaran_met = ""
		_sasaran_pos = Vector2.INF
		_ronda_i = 0
		_meteor_blok.clear()
		_sasaran_kunci_id = ""
		_sasaran_gagal_kali = 0
		return "jalan"
	if _fasa == "idle":
		_fasa = "mine_loop"
		_mine_dikira = 0
		_sasaran_met = ""
		_sasaran_pos = Vector2.INF
		_ronda_i = 0
		_meteor_blok.clear()
		_sasaran_kunci_id = ""
		_sasaran_gagal_kali = 0
	# Fasa navigasi ke meteorit.
	if _fasa == "mine_loop":
		var id_met := cari_meteorit(false)
		if id_met == "":
			id_met = cari_meteorit(true)
			if id_met == "":
				_ronda_sasaran = TITIK_RONDA[_ronda_i % TITIK_RONDA.size()]
				_ronda_i += 1
				bot._log("Tiada meteorit; bergerak ronda cari meteorit (%.0f, %.0f)" % [_ronda_sasaran.x, _ronda_sasaran.y])
				_fasa = "ronda"
				return "jalan"
		_sasaran_met = id_met
		_fasa = "navigate"
		return "jalan"
	if _fasa == "navigate":
		var met := meteorit(_sasaran_met)
		if met == null or not is_instance_valid(met) or met.is_queued_for_deletion():
			bot._log("Meteorit %s hilang/pecah semasa laluan; pilih semula" % _sasaran_met)
			_lepas_blok_meteor(_sasaran_met, _sasaran_pos)
			_sasaran_kunci_id = ""
			_fasa = "mine_loop"
			_sasaran_met = ""
			return "jalan"
		_sasaran_pos = met.global_position
		var jarak_met: float = bot._pemain.global_position.distance_to(met.global_position)
		var tiba: bool = await bot.bot_nav_lombong.pergi_ke(met.global_position, {"julat": bot.JARAK_SENTUH, "maks": masa_laluan(jarak_met), "label": "meteorit %s" % _sasaran_met})
		bot.bot_input_lombong.lepas_semua_wasd()
		if "_generasi_teleport" in bot and gen != int(bot.get("_generasi_teleport")):
			return "dibatalkan"
		if tiba:
			met = meteorit(_sasaran_met)
			if met == null or not is_instance_valid(met) or met.is_queued_for_deletion():
				bot._log("Meteorit %s pecah semasa ketibaan; terus cari meteorit seterusnya" % _sasaran_met)
				_lepas_blok_meteor(_sasaran_met, _sasaran_pos)
				_sasaran_kunci_id = ""
				_fasa = "mine_loop"
				_sasaran_met = ""
				_mine_dikira += 1
				return "jalan"
			if bot._pemain == null or not is_instance_valid(bot._pemain):
				_sasaran_kunci_id = ""
				_fasa = "mine_loop"
				_sasaran_met = ""
				return "jalan"
			_sasaran_pos = met.global_position
			bot._log("Tiba dekat meteorit %s (%.0f, %.0f) pemain=(%.0f, %.0f); halakan ke meteorit" % [
				_sasaran_met, met.global_position.x, met.global_position.y,
				bot._pemain.global_position.x, bot._pemain.global_position.y])
			_fasa = "mine_wait"
			return "jalan"
		else:
			met = meteorit(_sasaran_met)
			if met == null or not is_instance_valid(met) or met.is_queued_for_deletion():
				bot._log("Meteorit %s hilang/pecah semasa laluan; pilih semula" % _sasaran_met)
				_lepas_blok_meteor(_sasaran_met, _sasaran_pos)
				_sasaran_kunci_id = ""
				_fasa = "mine_loop"
				_sasaran_met = ""
				return "jalan"
			if bot._pemain != null and is_instance_valid(bot._pemain):
				bot._log("Belum sampai meteorit %s (jarak %.0f); cuba lagi" % [
					_sasaran_met, bot._pemain.global_position.distance_to(met.global_position)])
				bot._pemain.set_meta("meteorit_gagal", _sasaran_met)
				bot._pemain.set_meta("meteorit_gagal_masa", Time.get_ticks_msec() / 1000.0)
			_sasaran_gagal_kali += 1
			if _sasaran_gagal_kali >= 2:
				bot._log("Laluan ke %s gagal %d kali; tukar sasaran sekali" % [_sasaran_met, _sasaran_gagal_kali])
				_blok_meteor(_sasaran_met)
				_sasaran_kunci_id = ""
				_fasa = "mine_loop"
				_sasaran_met = ""
			return "jalan"
	if _fasa == "mine_wait":
		var met2 := meteorit(_sasaran_met)
		if met2 == null or not is_instance_valid(met2) or met2.is_queued_for_deletion():
			bot._log("Meteorit %s pecah; terus cari meteorit seterusnya" % _sasaran_met)
			bot.bot_input_lombong.lepas_semua_wasd()
			_lepas_blok_meteor(_sasaran_met, _sasaran_pos)
			_sasaran_kunci_id = ""
			_mine_dikira += 1
			_sasaran_met = ""
			_fasa = "mine_loop"
			return "jalan"
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			bot.bot_input_lombong.lepas_semua_wasd()
			_sasaran_kunci_id = ""
			_fasa = "mine_loop"
			_sasaran_met = ""
			return "jalan"
		_sasaran_pos = met2.global_position
		# Tiada klik: cukup dekat dalam JARAK_SENTUH dan hadap ke meteorit.
		var ke: Vector2 = met2.global_position - bot._pemain.global_position
		if ke.length() > 0.01:
			bot.bot_input_lombong.tekan_wasd(bot.bot_input_lombong.kunci_untuk_arah(ke))
		else:
			bot.bot_input_lombong.lepas_semua_wasd()
		return "jalan"
	if _fasa == "ronda":
		var jarak_ronda: float = bot._pemain.global_position.distance_to(_ronda_sasaran)
		var tiba2: bool = await bot.bot_nav_lombong.pergi_ke(_ronda_sasaran, {"julat": 18.0, "maks": masa_laluan(jarak_ronda), "label": "ronda meteorit"})
		bot.bot_input_lombong.lepas_semua_wasd()
		if "_generasi_teleport" in bot and gen != int(bot.get("_generasi_teleport")):
			return "dibatalkan"
		if tiba2:
			_fasa = "mine_loop"
		return "jalan"
	return "jalan"
