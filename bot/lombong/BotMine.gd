extends RefCounted

var bot: Node

const METEOR_BLOK_SAAT := 60.0
const METEOR_KELAJUAN_MIN := 10.0

var _sasaran_kunci_id := ""
var _sasaran_gagal_kali := 0
var _sasaran_tukar_gagal_masa := 0.0
var _meteor_blok: Dictionary = {}
var _kosong_kali := 0
var _fasa := "idle"
var _mine_dikira := 0
var _sasaran_met := ""
var _masa_mula_mine := 0
var _klik_seterusnya := 0
var _ronda_i := 0
var _hasil_mine := ""
var _ronda_sasaran := Vector2.ZERO

func _init(b: Node) -> void:
	bot = b

func jalankan_state() -> String:
	if bot._pemain == null:
		return "tiada_pemain"
	if bot._di_base():
		if bot.tenaga() <= 0.0:
			return "tenaga_habis"
		if bot.tenaga() <= bot.TENAGA_KE_CHARGER:
			return "tenaga_rendah"
		bot._log("State mine: keluar gate")
		await bot.gate_ke(true)
		if bot._di_base():
			bot._log("Masih base selepas cuba keluar gate")
			return "gagal_keluar_gate"
	if bot._di_base():
		return "masih_base"
	var hasil := await mine_di_angkasa()
	if hasil == "tenaga_rendah" or hasil == "bahan_cukup" or hasil == "mine_selesai":
		if not bot._di_base():
			bot._log("Belum masuk base (state=%s pos=(%.0f, %.0f)); cuba lagi" % [
				bot._nama_state(), bot._pemain.global_position.x, bot._pemain.global_position.y])
			return "belum_base"
	return hasil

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
	if nav != null and is_instance_valid(nav) and nav.has_method("dalam_base_tertutup"):
		return bool(nav.dalam_base_tertutup(bot._pemain.global_position))
	return false

func _bahan_steel_cukup() -> bool:
	var output2m: int = bot.kira_output_steel() + bot._steel_diminta
	var need2m := maxi(0, bot.SASARAN_STEEL - output2m)
	if need2m <= 0:
		return false
	var besi2m: int = bot.kira_inventori(bot.ID_BESI)
	var ais2m: int = bot.kira_inventori(bot.ID_AIS)
	var boleh2m := mini(int(floor(float(besi2m) / float(bot.BESI_PER_STEEL))), int(floor(float(ais2m) / float(bot.AIS_PER_STEEL))))
	if boleh2m >= need2m:
		bot._log("Cukup bahan %d Steel (besi=%d ais=%d, output %d/%d); balik ke base untuk top-up" % [need2m, besi2m, ais2m, output2m, bot.SASARAN_STEEL])
		return true
	return false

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
			_sasaran_kunci_id = ""
		else:
			# Kunci kekal sampai meteorit pecah atau hilang (tiada had 15s).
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
			_sasaran_gagal_kali = 0
			return terpilih
	return ""

func mine_di_angkasa() -> String:
	var dikira := 0
	var sasaran: int = bot.MET_MINE_PERLAWATAN
	bot._log("Mula mine di angkasa: sasaran %d meteorit (tanpa had masa)" % sasaran)
	_sasaran_kunci_id = ""
	_sasaran_gagal_kali = 0
	_meteor_blok.clear()
	var titik_ronda := [bot.KUNCI_AWAL, Vector2(80.0, -20.0), Vector2(220.0, 40.0), Vector2(144.0, 90.0), bot.KUNCI_AWAL]
	var ronda_i := 0
	while dikira < sasaran:
		if _fasa == "balik_gate":
			break
		if bot.tenaga() <= 0.0:
			bot._log("Tenaga kosong semasa mine; berhenti gerak.")
			return "tenaga_habis"
		if bot.tenaga() <= bot.TENAGA_KE_CHARGER:
			bot._log("Tenaga <= 50 semasa mine; balik base untuk rehat/charge.")
			return "tenaga_rendah"
		var output2m: int = bot.kira_output_steel() + bot._steel_diminta
		var need2m := maxi(0, bot.SASARAN_STEEL - output2m)
		if need2m > 0:
			var besi2m: int = bot.kira_inventori(bot.ID_BESI)
			var ais2m: int = bot.kira_inventori(bot.ID_AIS)
			var boleh2m := mini(int(floor(float(besi2m) / float(bot.BESI_PER_STEEL))), int(floor(float(ais2m) / float(bot.AIS_PER_STEEL))))
			if boleh2m >= need2m:
				bot._log("Cukup bahan %d Steel (besi=%d ais=%d, output %d/%d); balik ke base untuk top-up" % [need2m, besi2m, ais2m, output2m, bot.SASARAN_STEEL])
				return "bahan_cukup"
		var id_met := cari_meteorit(false)
		if id_met == "":
			_kosong_kali += 1
			id_met = cari_meteorit(true)
			if id_met == "":
				var sas_ronda: Vector2 = titik_ronda[ronda_i % titik_ronda.size()]
				ronda_i += 1
				bot._log("Tiada meteorit; bergerak ronda cari meteorit (%.0f, %.0f)" % [sas_ronda.x, sas_ronda.y])
				var jarak_ronda: float = bot._pemain.global_position.distance_to(sas_ronda)
				await bot.bot_nav_lombong.pergi_ke(sas_ronda, {"julat": 18.0, "maks": masa_laluan(jarak_ronda), "label": "ronda meteorit"})
				await bot.get_tree().physics_frame
				continue
		else:
			_kosong_kali = 0
		var pecah := await pergi_dan_lombong(id_met)
		if pecah:
			dikira += 1
	bot._log("Lawatan angkasa tamat: %d meteorit pecah; balik ke gate" % dikira)
	return "mine_selesai"

func pergi_dan_lombong(id_met: String) -> bool:
	var met := meteorit(id_met)
	if met == null:
		return false
	var titik_mine := met.global_position
	var jarak_mine: float = bot._pemain.global_position.distance_to(titik_mine)
	var tiba: bool = await bot.bot_nav_lombong.pergi_ke(titik_mine, {"julat": bot.JARAK_SENTUH, "maks": masa_laluan(jarak_mine), "label": "meteorit %s" % id_met})
	if not tiba:
		met = meteorit(id_met)
		if met == null or not is_instance_valid(met) or met.is_queued_for_deletion():
			bot._log("Meteorit %s hilang/pecah semasa laluan; pilih semula" % id_met)
			_sasaran_kunci_id = ""
			return false
		if bot._pemain != null and is_instance_valid(bot._pemain):
			bot._log("Belum sampai meteorit %s (jarak %.0f); cuba lagi" % [
				id_met, bot._pemain.global_position.distance_to(met.global_position)])
			bot._pemain.set_meta("meteorit_gagal", id_met)
			bot._pemain.set_meta("meteorit_gagal_masa", Time.get_ticks_msec() / 1000.0)
		_sasaran_gagal_kali += 1
		if _sasaran_gagal_kali >= 2:
			bot._log("Laluan ke %s gagal %d kali; tukar sasaran sekali" % [id_met, _sasaran_gagal_kali])
			_meteor_blok[id_met] = Time.get_ticks_msec() / 1000.0 + METEOR_BLOK_SAAT
			_sasaran_kunci_id = ""
		return false
	bot.bot_input_lombong.lepas_semua_wasd()
	met = meteorit(id_met)
	if met == null or not is_instance_valid(met) or met.is_queued_for_deletion():
		bot._log("Meteorit %s pecah semasa ketibaan; terus cari meteorit seterusnya" % id_met)
		_sasaran_kunci_id = ""
		return true
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		_sasaran_kunci_id = ""
		return false
	bot._log("Tiba dekat meteorit %s (%.0f, %.0f) pemain=(%.0f, %.0f); klik untuk melombong" % [
		id_met, met.global_position.x, met.global_position.y,
		bot._pemain.global_position.x, bot._pemain.global_position.y])
	await bot.bot_input_lombong.klik_dunia(met.global_position)
	var akhir := Time.get_ticks_msec() + int(bot.TEMPOH_MINE * 1000.0)
	var klik_seterusnya := Time.get_ticks_msec() + int(bot.SELA_KLIK_MINE * 1000.0)
	while Time.get_ticks_msec() < akhir:
		met = meteorit(id_met)
		if met == null or not is_instance_valid(met) or met.is_queued_for_deletion():
			bot._log("Meteorit %s pecah; terus cari meteorit seterusnya" % id_met)
			bot.bot_input_lombong.lepas_semua_wasd()
			_sasaran_kunci_id = ""
			return true
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			bot.bot_input_lombong.lepas_semua_wasd()
			_sasaran_kunci_id = ""
			return false
		var ke: Vector2 = met.global_position - bot._pemain.global_position
		if ke.length() > bot.JARAK_SENTUH:
			bot.bot_input_lombong.tekan_wasd(bot.bot_input_lombong.kunci_untuk_arah(ke))
		else:
			bot.bot_input_lombong.tekan_wasd(bot.bot_input_lombong.kunci_untuk_arah(ke if ke.length() > 0.01 else Vector2.RIGHT))
		if Time.get_ticks_msec() >= klik_seterusnya:
			klik_seterusnya += int(bot.SELA_KLIK_MINE * 1000.0)
			if met != null and is_instance_valid(met) and not met.is_queued_for_deletion():
				await bot.bot_input_lombong.klik_dunia(met.global_position)
		await bot.get_tree().physics_frame
	bot.bot_input_lombong.lepas_semua_wasd()
	bot._log("Mine tamat tanpa pecah; teruskan")
	_sasaran_kunci_id = ""
	return false
func reset_fasa() -> void:
	_fasa = "idle"
	_mine_dikira = 0
	_sasaran_met = ""
	_hasil_mine = ""
	_sasaran_kunci_id = ""
	_sasaran_gagal_kali = 0
	_meteor_blok.clear()
	_kosong_kali = 0
	_ronda_i = 0

func tick() -> String:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return "tiada_pemain"
	var gen := int(bot.get("_generasi_teleport")) if "_generasi_teleport" in bot else 0
	# Jika dalam base, keluar gate dulu.
	if _dalam_base_bot():
		if bot.tenaga() <= 0.0:
			return "tenaga_habis"
		if bot.tenaga() <= bot.TENAGA_KE_CHARGER:
			return "tenaga_rendah"
		# Sudah dalam base dan bahan cukup: tidak perlu keluar gate lagi.
		if _bahan_steel_cukup():
			_fasa = "idle"
			_hasil_mine = ""
			return "bahan_cukup"
		if _fasa != "keluar_gate":
			_fasa = "keluar_gate"
		await bot.gate_ke(true)
		if "_generasi_teleport" in bot and gen != int(bot.get("_generasi_teleport")):
			bot.bot_input_lombong.lepas_semua_wasd()
			return "dibatalkan"
		if _dalam_base_bot():
			_fasa = "idle"
			return "gagal_keluar_gate"
		_fasa = "mine_loop"
		_mine_dikira = 0
		_sasaran_met = ""
		_hasil_mine = ""
		_kosong_kali = 0
		_ronda_i = 0
		_meteor_blok.clear()
		_sasaran_kunci_id = ""
		_sasaran_gagal_kali = 0
		return "jalan"
	if _fasa == "idle":
		_fasa = "mine_loop"
		_mine_dikira = 0
		_sasaran_met = ""
		_hasil_mine = ""
		_kosong_kali = 0
		_ronda_i = 0
		_meteor_blok.clear()
		_sasaran_kunci_id = ""
		_sasaran_gagal_kali = 0
	# Semakan tenaga/bahan setiap tick. Jangan ulang bila sudah dalam fasa balik_gate.
	if _fasa != "balik_gate":
		if bot.tenaga() <= 0.0:
			_hasil_mine = "tenaga_habis"
			_fasa = "balik_gate"
			return "jalan"
		if bot.tenaga() <= bot.TENAGA_KE_CHARGER:
			_hasil_mine = "tenaga_rendah"
			_fasa = "balik_gate"
			return "jalan"
		if _bahan_steel_cukup():
			_hasil_mine = "bahan_cukup"
			_fasa = "balik_gate"
			return "jalan"
	# Fasa navigasi ke meteorit.
	if _fasa == "mine_loop":
		var id_met := cari_meteorit(false)
		if id_met == "":
			_kosong_kali += 1
			id_met = cari_meteorit(true)
			if id_met == "":
				_ronda_sasaran = [bot.KUNCI_AWAL, Vector2(80.0, -20.0), Vector2(220.0, 40.0), Vector2(144.0, 90.0), bot.KUNCI_AWAL][_ronda_i % 5]
				_ronda_i += 1
				bot._log("Tiada meteorit; bergerak ronda cari meteorit (%.0f, %.0f)" % [_ronda_sasaran.x, _ronda_sasaran.y])
				_fasa = "ronda"
				return "jalan"
			else:
				_kosong_kali = 0
		_sasaran_met = id_met
		_fasa = "navigate"
		return "jalan"
	if _fasa == "navigate":
		var met := meteorit(_sasaran_met)
		if met == null or not is_instance_valid(met) or met.is_queued_for_deletion():
			bot._log("Meteorit %s hilang/pecah semasa laluan; pilih semula" % _sasaran_met)
			_sasaran_kunci_id = ""
			_fasa = "mine_loop"
			_sasaran_met = ""
			return "jalan"
		var jarak_met: float = bot._pemain.global_position.distance_to(met.global_position)
		var tiba: bool = await bot.bot_nav_lombong.pergi_ke(met.global_position, {"julat": bot.JARAK_SENTUH, "maks": masa_laluan(jarak_met), "label": "meteorit %s" % _sasaran_met})
		bot.bot_input_lombong.lepas_semua_wasd()
		if "_generasi_teleport" in bot and gen != int(bot.get("_generasi_teleport")):
			return "dibatalkan"
		if tiba:
			met = meteorit(_sasaran_met)
			if met == null or not is_instance_valid(met) or met.is_queued_for_deletion():
				bot._log("Meteorit %s pecah semasa ketibaan; terus cari meteorit seterusnya" % _sasaran_met)
				_sasaran_kunci_id = ""
				_fasa = "mine_loop"
				_sasaran_met = ""
				_mine_dikira += 1
				if _mine_dikira >= bot.MET_MINE_PERLAWATAN:
					_hasil_mine = "mine_selesai"
					_fasa = "balik_gate"
				return "jalan"
			if bot._pemain == null or not is_instance_valid(bot._pemain):
				_sasaran_kunci_id = ""
				_fasa = "mine_loop"
				_sasaran_met = ""
				return "jalan"
			bot._log("Tiba dekat meteorit %s (%.0f, %.0f) pemain=(%.0f, %.0f); klik untuk melombong" % [
				_sasaran_met, met.global_position.x, met.global_position.y,
				bot._pemain.global_position.x, bot._pemain.global_position.y])
			await bot.bot_input_lombong.klik_dunia(met.global_position)
			if "_generasi_teleport" in bot and gen != int(bot.get("_generasi_teleport")):
				bot.bot_input_lombong.lepas_semua_wasd()
				return "dibatalkan"
			_fasa = "mine_wait"
			_masa_mula_mine = Time.get_ticks_msec()
			_klik_seterusnya = Time.get_ticks_msec() + int(bot.SELA_KLIK_MINE * 1000.0)
			return "jalan"
		else:
			met = meteorit(_sasaran_met)
			if met == null or not is_instance_valid(met) or met.is_queued_for_deletion():
				bot._log("Meteorit %s hilang/pecah semasa laluan; pilih semula" % _sasaran_met)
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
				_meteor_blok[_sasaran_met] = Time.get_ticks_msec() / 1000.0 + METEOR_BLOK_SAAT
				_sasaran_kunci_id = ""
				_fasa = "mine_loop"
				_sasaran_met = ""
			return "jalan"
	if _fasa == "mine_wait":
		var met2 := meteorit(_sasaran_met)
		if met2 == null or not is_instance_valid(met2) or met2.is_queued_for_deletion():
			bot._log("Meteorit %s pecah; terus cari meteorit seterusnya" % _sasaran_met)
			bot.bot_input_lombong.lepas_semua_wasd()
			_sasaran_kunci_id = ""
			_mine_dikira += 1
			_sasaran_met = ""
			if _mine_dikira >= bot.MET_MINE_PERLAWATAN:
				_hasil_mine = "mine_selesai"
				_fasa = "balik_gate"
			else:
				_fasa = "mine_loop"
			return "jalan"
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			bot.bot_input_lombong.lepas_semua_wasd()
			_sasaran_kunci_id = ""
			_fasa = "mine_loop"
			_sasaran_met = ""
			return "jalan"
		var ke: Vector2 = met2.global_position - bot._pemain.global_position
		if ke.length() > bot.JARAK_SENTUH:
			bot.bot_input_lombong.tekan_wasd(bot.bot_input_lombong.kunci_untuk_arah(ke))
		else:
			bot.bot_input_lombong.tekan_wasd(bot.bot_input_lombong.kunci_untuk_arah(ke if ke.length() > 0.01 else Vector2.RIGHT))
		if Time.get_ticks_msec() >= _klik_seterusnya:
			_klik_seterusnya += int(bot.SELA_KLIK_MINE * 1000.0)
			if met2 != null and is_instance_valid(met2) and not met2.is_queued_for_deletion():
				await bot.bot_input_lombong.klik_dunia(met2.global_position)
				if "_generasi_teleport" in bot and gen != int(bot.get("_generasi_teleport")):
					bot.bot_input_lombong.lepas_semua_wasd()
					return "dibatalkan"
		if Time.get_ticks_msec() >= _masa_mula_mine + int(bot.TEMPOH_MINE * 1000.0):
			bot.bot_input_lombong.lepas_semua_wasd()
			bot._log("Mine tamat tanpa pecah; teruskan")
			_sasaran_kunci_id = ""
			_mine_dikira += 1
			_sasaran_met = ""
			if _mine_dikira >= bot.MET_MINE_PERLAWATAN:
				_hasil_mine = "mine_selesai"
				_fasa = "balik_gate"
			else:
				_fasa = "mine_loop"
			return "jalan"
		return "jalan"
	if _fasa == "ronda":
		var jarak_ronda2: float = bot._pemain.global_position.distance_to(_ronda_sasaran)
		var tiba2: bool = await bot.bot_nav_lombong.pergi_ke(_ronda_sasaran, {"julat": 18.0, "maks": masa_laluan(jarak_ronda2), "label": "ronda meteorit"})
		bot.bot_input_lombong.lepas_semua_wasd()
		if "_generasi_teleport" in bot and gen != int(bot.get("_generasi_teleport")):
			return "dibatalkan"
		if tiba2:
			_fasa = "mine_loop"
		return "jalan"
	if _fasa == "balik_gate":
		if not _dalam_base_bot():
			await bot.gate_ke(false)
		if "_generasi_teleport" in bot and gen != int(bot.get("_generasi_teleport")):
			bot.bot_input_lombong.lepas_semua_wasd()
			return "dibatalkan"
		if not _dalam_base_bot():
			return "belum_base"
		_fasa = "selesai"
		var hasil := _hasil_mine if _hasil_mine != "" else "mine_selesai"
		_hasil_mine = ""
		_fasa = "idle"
		return hasil
	return "jalan"
