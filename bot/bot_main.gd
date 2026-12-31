extends Node

## Bot pemain PC (headless) untuk menguji sync animasi mine + gate.
## Modul: bot/ (BotInput, BotNav, BotMine, BotGate, BotEnergy, BotCraft).

const LEVEL := preload("res://scene/level_3/level_3.tscn")
const BotInputLombongScript := preload("res://bot/lombong/BotInputLombong.gd")
const BotNavLombongScript := preload("res://bot/lombong/BotNavLombong.gd")
const BotMineScript := preload("res://bot/lombong/BotMine.gd")
const BotGateScript := preload("res://bot/lombong/BotGate.gd")
const BotInputEnergiScript := preload("res://bot/energi/BotInputEnergi.gd")
const BotNavEnergiScript := preload("res://bot/energi/BotNavEnergi.gd")
const BotEnergyScript := preload("res://bot/energi/BotEnergy.gd")
const BotInputSmelterScript := preload("res://bot/smelter/BotInputSmelter.gd")
const BotNavSmelterScript := preload("res://bot/smelter/BotNavSmelter.gd")
const BotCraftScript := preload("res://bot/smelter/BotCraft.gd")
const BotInputPulihScript := preload("res://bot/pulih/BotInputPulih.gd")
const BotNavPulihScript := preload("res://bot/pulih/BotNavPulih.gd")
const BotPulihScript := preload("res://bot/pulih/BotPulih.gd")
const BotInputAsteroidScript := preload("res://bot/asteroid/BotInputAsteroid.gd")
const BotNavAsteroidScript := preload("res://bot/asteroid/BotNavAsteroid.gd")
const BotNavEngineScript := preload("res://bot/nav/BotNav.gd")
const BotNavPilihScript := preload("res://bot/asteroid/BotNavPilih.gd")
const BotInputStorageScript := preload("res://bot/storage/BotInputStorage.gd")
const BotNavStorageScript := preload("res://bot/storage/BotNavStorage.gd")
const BotGateStorageScript := preload("res://bot/storage/BotGateStorage.gd")
const BotStorageScript := preload("res://bot/storage/BotStorage.gd")
const BotModulOverweightScript := preload("res://bot/BotModulOverweight.gd")
const BotModulHungerScript := preload("res://bot/BotModulHunger.gd")
const BotModulThirstyScript := preload("res://bot/BotModulThirsty.gd")
const DurabilityRef := preload("res://scene/Item/Durability.gd")
const MODUL_PAKSA_SAH: Array = ["auto", "mine", "energi", "craft", "storage", "pulih", "hunger", "thirsty", "overweight"]
const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")
## Bot kembali ke zon oksigen base bila oxygen rendah.
const OXYGEN_CARI_BATAS := 45.0
const OXYGEN_SASAR := 80.0
const OXYGEN_JEDA_GAGAL_MS := 5000
## Hunger yang tidak maju (masak/ambil gagal) direhatkan sebelum cuba lagi.
const HUNGER_SEKAT_MS := 60000

## Berapa meteorit dilombong dalam satu lawatan ke angkasa.
const MET_MINE_PERLAWATAN := 3
## Tempoh melombong satu meteorit (saat).
const TEMPOH_MINE := 10.0
## Titik dekat tengah kawasan MeteoriteSpawner6 (144, -16) yang padat meteorit.
const KUNCI_AWAL := Vector2(144.0, 20.0)
## Titik berdiri di gate dari sisi base...
const TITIK_GATE_BASE := Vector2(129.0, 186.0)
const CALON_GATE_BASE := [
	Vector2(129.0, 186.0), Vector2(133.0, 186.0), Vector2(137.0, 188.0),
	Vector2(141.0, 197.0), Vector2(137.0, 195.0), Vector2(133.0, 160.0),
	Vector2(141.0, 158.0),
]
const TITIK_GATE_ANGKASA := Vector2(137.0, 162.0)
const CALON_GATE_ANGKASA := [
	Vector2(137.0, 162.0), Vector2(129.0, 166.0), Vector2(141.0, 158.0),
	Vector2(133.0, 170.0), Vector2(141.0, 197.0),
]
const JARAK_SENTUH := 36.0
const JARAK_LAWATAN := 140.0
const JARAK_SAMPAI := 3.0
const SELA_KLIK_MINE := 1.0
const JALAN_BASE_A := Vector2(120.0, 270.0)
const JALAN_BASE_B := Vector2(160.0, 270.0)
const TITIK_SMELTER := Vector2(165.0, 250.0)
const SASARAN_STEEL := 10
const ID_BESI := "item_0001"
const ID_AIS := "item_0002"
const ID_STEEL := "item_0009"
const RESIPI_STEEL := 0
const BESI_PER_STEEL := 3
const AIS_PER_STEEL := 1
const KUNCI_WASD := [KEY_W, KEY_A, KEY_S, KEY_D]
const MASK_HALANGAN := 2 | 4 | 8 | 16 | 128
const MASK_GRID := 2 | 4 | 16
const JEJARI_LALUAN := 18.0
const GATE_POS := Vector2(141.0, 186.0)
const SEL_GRID := 20.0
const HAD_GRID := 1600
const TENAGA_KE_CHARGER := 50.0
const TENAGA_PULIH_MIN := 30.0
const TENAGA_PENUH := 100.0
const NAMA_KUMPULAN_CAS := "StesenCas"
const NAMA_NOD_CAS := "ChargingStationNeutral"
const JARAK_CAS := 20.0
const GRID_SIZES := [16, 8, 4]
const GRID_X0 := -60
const GRID_Y0 := -140
const GRID_X1 := 340
const GRID_Y1 := 380
const KOTAK_BASE_MIN := Vector2(36.0, 116.0)
const KOTAK_BASE_MAKS := Vector2(252.0, 332.0)
## Pengawal anti-loop generik untuk semua state/modul.
const ANTI_LOOP_BIL_ULANG := 4
const ANTI_LOOP_SAAT_BUNTU := 45.0
const ANTI_LOOP_SAAT_SEKAT := 20.0
const ANTI_LOOP_JARAK_KEMAJUAN := 12.0

var _url := "ws://127.0.0.1:8765"
## Mod NPC: bot_main digerakkan oleh npc/NpcPesa.gd dalam dunia yang sama.
var mod_npc := false
var npc_host: Node = null
var _level: Node = null
var _pemain: Node2D = null
var _gate: Node2D = null
var _smelter: Node2D = null
var _steel_diminta := 0

var bot_input_lombong
var bot_nav_lombong
var bot_mine
var bot_gate
var bot_input_energi
var bot_nav_energi
var bot_energy
var bot_input_smelter
var bot_nav_smelter
var bot_craft
var bot_input_pulih
var bot_nav_pulih
var bot_pulih
var bot_input_asteroid
var bot_nav_asteroid
var bot_nav_engine
var bot_input_storage
var bot_nav_storage
var bot_nav_lombong_asal
var bot_gate_storage
var bot_storage
var bot_modul_overweight
var bot_modul_hunger
var bot_modul_thirsty
var _state_bot := "pilih"
var _batal_state := false
var _guard_state := ""
var _guard_pos := Vector2.ZERO
var _guard_state_pemain := ""
var _guard_masa_mula := 0
var _guard_masa_kemajuan := 0
var _guard_gagal_state := ""
var _guard_gagal_hasil := ""
var _guard_gagal_kali := 0
var _guard_sekat: Dictionary = {}
var _guard_paksa_pulih := false
## Pemboleh ubah anti-loop kemajuan bersih (generik).
var _guard_pos_awal := Vector2.ZERO
## Modul storage dimatikan sementara untuk ujian (fail modul kekal).
var _storage_aktif := true
var _guard_pos_sebelum := Vector2.ZERO
var _guard_jarak_laluan := 0.0
var _guard_masa_tetingkap := 0
## Mod debug bot (kekal collision dinding, tiada kerosakan/kelaparan/tenaga).
var debug_bot := false
## Debug Bot Path: hantar data laluan ke server untuk paparan klien.
var debug_path_on := true
var _debug_path_kotor := false
var _debug_path_masa_akhir := 0
var _debug_nav: Dictionary = {}
var _debug_sumber := ""
var _debug_ada_data := false
var _debug_state_berlalu := ""
## Generasi navigasi: dinaikkan bila teleport supaya loop lama berhenti serta-merta.
var _generasi_teleport := 0
## Mod debug bot: fasa keluar base fizikal ikut pintu sedia ada.
var _debug_keluar_aktif := false
var _debug_keluar_tunggu_hingga := 0
var _modul_paksa := "auto"
var _oksigen_gagal_hingga := 0
var _debug_grid_cache: Dictionary = {}
var _debug_grid_masa := 0
var _debug_grid_pos := Vector2.INF
var _debug_grid_ujian = null

func _nav_dibatalkan(gen: int) -> bool:
	return gen != _generasi_teleport

func set_debug_bot(aktif: bool) -> void:
	debug_bot = aktif
	if aktif:
		_guard_sekat.clear()
		var q := _pilih_state()
		if _state_bot != q:
			_state_bot = q
	else:
		_modul_paksa = "auto"
	_log("Debug bot: %s" % ("ON" if aktif else "OFF"))

func _modul_paksa_aktif() -> String:
	if not debug_bot:
		return ""
	var m := str(_modul_paksa).to_lower()
	if m == "" or m == "auto" or not MODUL_PAKSA_SAH.has(m):
		return ""
	return m

func set_modul_paksa(modul: String) -> void:
	var m := str(modul).strip_edges().to_lower()
	if not MODUL_PAKSA_SAH.has(m):
		m = "auto"
	if not debug_bot:
		_modul_paksa = "auto"
		return
	_modul_paksa = m
	if m != "auto":
		_state_bot = m
		_reset_fasa_state(m)
	_debug_path_kotor = true
	_log("Modul paksa: %s" % _modul_paksa)

func _debug_nama_bot() -> String:
	if npc_host != null and is_instance_valid(npc_host):
		var n = npc_host.get("NAMA_NPC")
		if n != null and str(n) != "":
			return str(n)
	return "PesaTheBot"

func _debug_vital() -> Dictionary:
	var hasil := {
		"hp": 0, "max_hp": 100,
		"energy": 0.0, "max_energy": 100.0,
		"hunger": 0.0, "max_hunger": 100.0,
		"thirsty": 0.0, "max_thirsty": 100.0,
		"oxygen": 0.0, "max_oxygen": 100.0,
		"tool": 0, "tool_max": 0, "tool_nama": "",
	}
	var hc: Node = null
	var ec: Node = null
	var sp: Node = null
	if _pemain != null and is_instance_valid(_pemain):
		hc = _pemain.get_node_or_null("HealthComponent")
		ec = _pemain.get_node_or_null("EnergyComponent")
		sp = _pemain.get_node_or_null("StatusPemain")
	if hc != null:
		if hc.get("hp") != null:
			hasil["hp"] = int(hc.get("hp"))
		if hc.get("max_hp") != null:
			hasil["max_hp"] = int(hc.get("max_hp"))
	if ec != null:
		if ec.get("tenaga") != null:
			hasil["energy"] = float(ec.get("tenaga"))
		if ec.get("max_energy") != null:
			hasil["max_energy"] = float(ec.get("max_energy"))
	if sp != null:
		for pasangan in [["hunger", "hunger"], ["max_hunger", "max_hunger"], ["thirsty", "thirsty"], ["max_thirsty", "max_thirsty"], ["oxygen", "oxygen"], ["max_oxygen", "max_oxygen"]]:
			if sp.get(pasangan[0]) != null:
				hasil[pasangan[1]] = float(sp.get(pasangan[0]))
	var v = NetworkManager.vital_tersimpan
	if typeof(v) == TYPE_DICTIONARY and not (v as Dictionary).is_empty():
		var vd: Dictionary = v
		if hc == null and vd.has("hp"):
			hasil["hp"] = int(vd.get("hp", 0))
		if hc == null and vd.has("max_hp"):
			hasil["max_hp"] = int(vd.get("max_hp", 100))
		if ec == null and vd.has("tenaga"):
			hasil["energy"] = float(vd.get("tenaga", 0.0))
		if ec == null and vd.has("max_energy"):
			hasil["max_energy"] = float(vd.get("max_energy", 100.0))
		if sp == null:
			for pasangan in [["hunger", "hunger"], ["max_hunger", "max_hunger"], ["thirsty", "thirsty"], ["max_thirsty", "max_thirsty"], ["oxygen", "oxygen"], ["max_oxygen", "max_oxygen"]]:
				if vd.has(pasangan[0]):
					hasil[pasangan[1]] = float(vd.get(pasangan[0]))
	if mod_npc and npc_host != null and is_instance_valid(npc_host):
		var hp_n = int(npc_host.get("_hp_maks") if npc_host.get("_hp_maks") != null else 0)
		if hp_n > 0 and hc == null:
			hasil["max_hp"] = hp_n
	if _pemain != null and is_instance_valid(_pemain):
		for slot in ["right_hand", "left_hand"]:
			var d: Dictionary = DurabilityRef.data_alat(_pemain, slot)
			if not d.is_empty() and DurabilityRef.ada(str(d.get("id", ""))):
				hasil["tool"] = int(DurabilityRef.nilai(d))
				hasil["tool_max"] = int(DurabilityRef.maks(d))
				hasil["tool_nama"] = str(d.get("id", ""))
				break
	return hasil

func _debug_target_teks() -> String:
	match _state_bot:
		"mine":
			if bot_mine != null:
				var met = bot_mine.get("_sasaran_met")
				if met != null:
					var id := ""
					if typeof(met) == TYPE_DICTIONARY:
						id = str((met as Dictionary).get("id", ""))
					elif typeof(met) == TYPE_STRING or typeof(met) == TYPE_STRING_NAME:
						id = str(met)
					elif met is Object and met.get("id") != null:
						id = str(met.get("id"))
					if id != "":
						return "Meteorit #%s" % id
			return "Ronda Asteroid"
		"energi":
			return "Stesen Cas"
		"craft":
			return "Smelter"
		"storage":
			return "Storage"
		"pulih":
			return "Gate / Pulih"
		"hunger":
			return "Kitchen / Storage"
		"thirsty":
			return "Air / Storage"
		"overweight":
			return "Storage"
		"keluar_base":
			return "Pintu Keluar"
	return "-"

func _debug_kod_sel(sebab: String) -> String:
	match sebab:
		"":
			return "0"
		"batu_asteroid":
			return "1"
		"dinding":
			return "2"
		"pintu":
			return "3"
		"tiada_floor":
			return "4"
		"dinamik":
			return "5"
		"luar_asteroid":
			return "."
	return "6"

func _debug_grid_aktif():
	if _debug_grid_ujian != null and is_instance_valid(_debug_grid_ujian):
		return _debug_grid_ujian
	if is_inside_tree():
		var g = get_tree().get_first_node_in_group("GridNavigasi")
		if g != null and g.has_method("semak_sel"):
			return g
	return null

func _debug_snapshot_grid(radius: int = 20) -> Dictionary:
	var r := clampi(radius, 1, 24)
	var g = _debug_grid_aktif()
	if g == null or not g.has_method("semak_sel") or not g.has_method("sel_untuk"):
		return {}
	var pos := Vector2.ZERO
	if _pemain != null and is_instance_valid(_pemain):
		pos = (_pemain as Node2D).global_position
	var kini := Time.get_ticks_msec()
	if not _debug_grid_cache.is_empty() and int(_debug_grid_cache.get("r", 0)) == r and pos.distance_to(_debug_grid_pos) < 12.0 and kini - _debug_grid_masa < 250:
		return _debug_grid_cache.duplicate(true)
	var pusat: Vector2i = g.call("sel_untuk", pos)
	var rows: Array = []
	for dy in range(-r, r + 1):
		var baris := ""
		for dx in range(-r, r + 1):
			var hasil = g.call("semak_sel", Vector2i(pusat.x + dx, pusat.y + dy))
			var sebab := ""
			if hasil is Dictionary:
				sebab = str((hasil as Dictionary).get("sebab", ""))
			baris += _debug_kod_sel(sebab)
		rows.append(baris)
	var keluar := {"cx": pusat.x, "cy": pusat.y, "r": r, "tile": 16.0, "rows": rows}
	_debug_grid_cache = keluar
	_debug_grid_masa = kini
	_debug_grid_pos = pos
	return keluar.duplicate(true)

func _debug_bina_data(snap: Dictionary, kosong: bool) -> Dictionary:
	var data: Dictionary = {}
	if not snap.is_empty():
		data = snap.duplicate(true)
	if kosong:
		data["waypoint"] = []
		data["sel"] = []
		data["pintu"] = {}
		data["fasa"] = ""
		data["pintu_arah"] = ""
	elif not data.has("waypoint"):
		data["waypoint"] = []
		data["sel"] = data.get("sel", [])
		data["pintu"] = data.get("pintu", {})
		data["fasa"] = str(data.get("fasa", ""))
		data["pintu_arah"] = str(data.get("pintu_arah", ""))
	data["fasa_bot"] = _state_bot
	data["modul"] = _state_bot
	data["modul_paksa"] = _modul_paksa if _modul_paksa != "" else "auto"
	data["target"] = _debug_target_teks()
	var pos := Vector2.ZERO
	if _pemain != null and is_instance_valid(_pemain):
		pos = (_pemain as Node2D).global_position
	data["pos"] = [float(pos.x), float(pos.y)]
	data["bot"] = _debug_nama_bot()
	data["vital"] = _debug_vital()
	data["grid"] = _debug_snapshot_grid()
	return data

func debug_data_lengkap() -> Dictionary:
	var snap := debug_snapshot_semasa()
	var wp = snap.get("waypoint", [])
	var pintu = snap.get("pintu", {})
	var kosong: bool = (wp is Array and (wp as Array).is_empty()) and (pintu is Dictionary and (pintu as Dictionary).is_empty())
	return _debug_bina_data(snap, kosong)

func set_debug_path_on(aktif: bool) -> void:
	debug_path_on = aktif
	_debug_path_kotor = true
	if not aktif:
		_debug_bersih_semua()
	_log("Debug Bot Path: %s" % ("ON" if aktif else "OFF"))

func lapor_debug_path(sumber: String = "") -> void:
	if sumber != "":
		_debug_sumber = sumber
	_debug_path_kotor = true

func _debug_bersih_semua() -> void:
	for k in _debug_nav.keys():
		var nav = _debug_nav[k]
		if nav != null and is_instance_valid(nav) and nav.has_method("debug_bersih"):
			nav.call("debug_bersih")

func debug_snapshot_semasa() -> Dictionary:
	var sumber := _debug_sumber
	if sumber == "" or not _debug_nav.has(sumber):
		sumber = "storage" if _debug_nav.has("storage") else ""
	if sumber == "":
		return {}
	var nav = _debug_nav.get(sumber, null)
	if nav == null or not is_instance_valid(nav) or not nav.has_method("debug_snapshot"):
		return {}
	var d = nav.call("debug_snapshot")
	return d if d is Dictionary else {}

func debug_reset_teleport() -> void:
	_generasi_teleport += 1
	_hentikan_semua_wasd()
	if _pemain != null and is_instance_valid(_pemain) and _pemain is CharacterBody2D:
		(_pemain as CharacterBody2D).velocity = Vector2.ZERO
	_guard_state = ""
	_guard_state_pemain = ""
	_guard_pos = Vector2.ZERO
	_guard_pos_awal = Vector2.ZERO
	_guard_pos_sebelum = Vector2.ZERO
	_guard_masa_mula = 0
	_guard_masa_kemajuan = 0
	_guard_gagal_state = ""
	_guard_gagal_hasil = ""
	_guard_gagal_kali = 0
	_guard_paksa_pulih = false
	_guard_sekat.clear()
	_guard_jarak_laluan = 0.0
	_guard_masa_tetingkap = 0
	_batal_state = false
	_state_bot = "pilih"
	_debug_keluar_aktif = false
	_debug_keluar_tunggu_hingga = 0
	_oksigen_gagal_hingga = 0
	_debug_state_berlalu = ""
	_debug_path_kotor = true
	for nav_key in _debug_nav.keys():
		var nav = _debug_nav[nav_key]
		if nav != null and is_instance_valid(nav) and nav.has_method("reset_selepas_teleport"):
			nav.call("reset_selepas_teleport")
	if bot_nav_lombong != null and is_instance_valid(bot_nav_lombong) and bot_nav_lombong.has_method("reset_selepas_teleport"):
		bot_nav_lombong.call("reset_selepas_teleport")
	_debug_bersih_semua()
	for modul in [bot_mine, bot_energy, bot_craft, bot_pulih, bot_storage, bot_modul_overweight, bot_modul_hunger, bot_modul_thirsty, bot_gate_storage]:
		if modul != null and is_instance_valid(modul) and modul.has_method("reset_fasa"):
			modul.call("reset_fasa")
	_log("Teleport reset: pos=(%.0f, %.0f) gen=%d" % [
		_pemain.global_position.x if _pemain != null and is_instance_valid(_pemain) else 0.0,
		_pemain.global_position.y if _pemain != null and is_instance_valid(_pemain) else 0.0,
		_generasi_teleport])

func _hantar_debug_path_jika_perlu(paksa: bool = false) -> void:
	if not debug_path_on:
		return
	if not mod_npc and not NetworkManager.bot_path_aktif:
		return
	var kini := Time.get_ticks_msec()
	if not paksa and kini - _debug_path_masa_akhir < 120:
		return
	if not paksa and not _debug_path_kotor and kini - _debug_path_masa_akhir < 500:
		return
	var snap := debug_snapshot_semasa()
	var wp = snap.get("waypoint", [])
	var pintu = snap.get("pintu", {})
	var kosong: bool = (wp is Array and (wp as Array).is_empty()) and (pintu is Dictionary and (pintu as Dictionary).is_empty())
	var ada_panel: bool = _pemain != null and is_instance_valid(_pemain)
	if kosong and not _debug_ada_data and not ada_panel:
		_debug_path_kotor = false
		return
	var data := _debug_bina_data(snap, kosong)
	_debug_path_masa_akhir = kini
	_debug_path_kotor = false
	_debug_ada_data = not kosong
	if mod_npc and npc_host != null:
		if npc_host.has_method("hantar_debug_path"):
			npc_host.call("hantar_debug_path", data)
		return
	if NetworkManager.is_ready and NetworkManager.socket != null:
		NetworkManager.send({"type": "bot_path", "data": data})

func _process(_delta: float) -> void:
	# Semasa fasa pintu (await dalam tick), data debug path tetap dihantar.
	if debug_bot:
		_hantar_debug_path_jika_perlu()

func _ready() -> void:
	add_to_group("BotPemain")
	if not NetworkManager.debug_teleport_diterima.is_connected(_on_debug_teleport_diterima):
		NetworkManager.debug_teleport_diterima.connect(_on_debug_teleport_diterima)
	if not NetworkManager.debug_bot_server_update.is_connected(_on_debug_bot_server_update):
		NetworkManager.debug_bot_server_update.connect(_on_debug_bot_server_update)
	if not NetworkManager.debug_path_server_update.is_connected(_on_debug_path_server_update):
		NetworkManager.debug_path_server_update.connect(_on_debug_path_server_update)
	if not NetworkManager.debug_modul_server_update.is_connected(_on_debug_modul_server_update):
		NetworkManager.debug_modul_server_update.connect(_on_debug_modul_server_update)
	bot_input_lombong = BotInputLombongScript.new(self)
	bot_nav_engine = BotNavEngineScript.new(self)
	bot_nav_lombong = BotNavLombongScript.new(self, bot_nav_engine)
	bot_mine = BotMineScript.new(self)
	bot_gate = BotGateScript.new(self)
	bot_input_energi = BotInputEnergiScript.new(self)
	bot_nav_energi = BotNavEnergiScript.new(self, bot_nav_engine)
	bot_energy = BotEnergyScript.new(self)
	bot_input_smelter = BotInputSmelterScript.new(self)
	bot_nav_smelter = BotNavSmelterScript.new(self, bot_nav_engine)
	bot_craft = BotCraftScript.new(self)
	bot_input_pulih = BotInputPulihScript.new(self)
	bot_nav_pulih = BotNavPulihScript.new(self, bot_nav_engine)
	bot_pulih = BotPulihScript.new(self)
	bot_input_asteroid = BotInputAsteroidScript.new(self)
	bot_nav_asteroid = BotNavAsteroidScript.new(self, bot_nav_engine)
	# Guna pemilih nav: asteroid bila grid ada, jika tidak kekalkan lombong.
	bot_nav_lombong_asal = bot_nav_lombong
	bot_nav_lombong = BotNavPilihScript.new(self, bot_nav_lombong_asal, bot_nav_asteroid)
	bot_input_storage = BotInputStorageScript.new(self)
	bot_nav_storage = BotNavStorageScript.new(self, bot_nav_engine)
	_debug_nav = {
		"lombong": bot_nav_lombong_asal,
		"asteroid": bot_nav_asteroid,
		"storage": bot_nav_storage,
		"energi": bot_nav_energi,
		"smelter": bot_nav_smelter,
		"pulih": bot_nav_pulih,
	}
	bot_gate_storage = BotGateStorageScript.new(self)
	bot_storage = BotStorageScript.new(self)
	bot_modul_overweight = BotModulOverweightScript.new(self)
	bot_modul_hunger = BotModulHungerScript.new(self)
	bot_modul_thirsty = BotModulThirstyScript.new(self)
	if mod_npc:
		_jalan_npc()
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			_url = arg.trim_prefix("--url=")
		elif arg == "--debug-grid":
			bot_nav_asteroid._debug_grid = true
			bot_nav_lombong._set_debug(true)
	_jalan()

func _jalan_npc() -> void:
	if npc_host != null:
		_level = npc_host.level()
		_pemain = npc_host.pemain_npc()
	_log("NPC: mula dalam dunia (mod NPC, tanpa rangkaian)")
	await get_tree().process_frame
	bot_gate.cari_gate()
	bot_gate_storage.cari_gate()
	bot_craft.cari_smelter()
	bot_nav_lombong.grid_ready()
	bot_nav_asteroid.grid_ready()
	bot_nav_storage.grid_ready()
	await _kitaran()

func _on_debug_teleport_diterima(pos: Vector2, state: String) -> void:
	if _pemain == null or not is_instance_valid(_pemain):
		return
	_pemain.global_position = pos
	if _pemain is CharacterBody2D:
		(_pemain as CharacterBody2D).velocity = Vector2.ZERO
	if state == "base" or state == "angkasa":
		var sm = _pemain.get_node_or_null("StateMachine")
		if sm != null and sm.has_method("tukar_state"):
			var sas = sm.get_node_or_null("BaseState" if state == "base" else "AngkasaState")
			if sas != null and sm.get("state_sekarang") != sas:
				sm.call("tukar_state", sas)
	debug_reset_teleport()
	_log("Teleport debug diterima ke (%.0f, %.0f) state=%s" % [pos.x, pos.y, state])

func _on_debug_bot_server_update(aktif: bool) -> void:
	set_debug_bot(aktif)

func _on_debug_modul_server_update(modul: String) -> void:
	set_modul_paksa(modul)

func _on_debug_path_server_update(aktif: bool) -> void:
	set_debug_path_on(aktif)

func _debug_tetapkan_state(state: String) -> void:
	if state != "base" and state != "angkasa":
		return
	if mod_npc and npc_host != null and npc_host.has_method("debug_set_state"):
		npc_host.call("debug_set_state", state)
		return
	if _pemain == null or not is_instance_valid(_pemain):
		return
	var sm = _pemain.get_node_or_null("StateMachine")
	if sm != null and sm.has_method("tukar_state"):
		var sas = sm.get_node_or_null("BaseState" if state == "base" else "AngkasaState")
		if sas != null and sm.get("state_sekarang") != sas:
			sm.call("tukar_state", sas)

func _debug_dalam_base_fizikal() -> bool:
	if _pemain == null or not is_instance_valid(_pemain):
		return false
	if bot_nav_storage == null:
		return false
	var pos: Vector2 = _pemain.global_position
	if bot_nav_storage.has_method("dalam_base_fizikal") and bool(bot_nav_storage.dalam_base_fizikal(pos)):
		return true
	if bot_nav_storage.has_method("dalam_base_tertutup") and bool(bot_nav_storage.dalam_base_tertutup(pos)):
		return true
	return false

func _debug_selesai_keluar_base(pos: Vector2) -> void:
	_debug_keluar_aktif = false
	_debug_keluar_tunggu_hingga = 0
	# Clear data debug fasa pintu serta-merta (sebelum laluan mine baharu).
	_debug_bersih_semua()
	if bot_nav_storage != null and bot_nav_storage.has_method("debug_selesai_pintu"):
		bot_nav_storage.debug_selesai_pintu()
	_debug_path_kotor = true
	# State game mungkin masih BaseState walaupun fizikal sudah di luar base pemain.
	if _di_base():
		_debug_tetapkan_state("angkasa")
	_state_bot = "mine"
	_hantar_debug_path_jika_perlu(true)
	_log("Debug bot: keluar base selesai di (%.0f, %.0f); sambung mine." % [pos.x, pos.y])

func _debug_keluar_base_tick(gen_tick: int) -> bool:
	# Mod debug bot: bila bot fizikal dalam base dan sasaran mine di luar, guna
	# logik pintu sedia ada (BotNavStorage lintas_pintu/cari_pintu) untuk keluar.
	# Bot biasa (bukan debug) tidak melalui fungsi ini.
	if not debug_bot or _pemain == null or not is_instance_valid(_pemain):
		return false
	# Base utama (botbase) kekalkan gate sedia ada.
	if _di_base() and bot_gate != null and bot_gate.has_method("_bot_di_botbase") and bool(bot_gate.call("_bot_di_botbase")):
		return false
	var pos: Vector2 = _pemain.global_position
	var di_dalam: bool = _debug_dalam_base_fizikal()
	if not di_dalam:
		if _state_bot == "keluar_base" or _debug_keluar_aktif:
			_debug_selesai_keluar_base(pos)
		return false
	if _state_bot != "keluar_base":
		_state_bot = "keluar_base"
		_log("Debug bot: bot dalam base fizikal di (%.0f, %.0f); cuba keluar ikut pintu." % [pos.x, pos.y])
	_debug_keluar_aktif = true
	if Time.get_ticks_msec() < _debug_keluar_tunggu_hingga:
		return true
	var nav = bot_nav_storage
	var ok := false
	var ada_pintu := false
	if nav != null:
		var info: Dictionary = nav.cari_pintu(Vector2.INF, false)
		ada_pintu = bool(info.get("ok", false))
		if ada_pintu:
			ok = await nav.lintas_pintu(Vector2.INF, false, 12.0)
			if _nav_dibatalkan(gen_tick):
				_hentikan_semua_wasd()
				return true
	if not ok and not _nav_dibatalkan(gen_tick):
		if ada_pintu:
			_log("Debug bot: lintas pintu gagal; cuba laluan lain keluar base.")
		else:
			_log("Debug bot: tiada pintu sah untuk keluar base di (%.0f, %.0f); cuba laluan lain." % [pos.x, pos.y])
		if nav != null and nav.has_method("laluan_keluar_alt"):
			ok = await nav.laluan_keluar_alt(KUNCI_AWAL, 8.0)
			if _nav_dibatalkan(gen_tick):
				_hentikan_semua_wasd()
				return true
	pos = _pemain.global_position if _pemain != null and is_instance_valid(_pemain) else pos
	di_dalam = _debug_dalam_base_fizikal()
	if not di_dalam:
		_debug_selesai_keluar_base(pos)
		return false
	# Tiada pintu/celah sah atau gagal: jangan tersangkut senyap. Log jelas,
	# kekal di posisi dan cuba semula selepas jeda (tiada crash/loop rapat).
	_hentikan_semua_wasd()
	if nav != null and nav.has_method("debug_selesai_pintu"):
		nav.debug_selesai_pintu()
	_debug_keluar_tunggu_hingga = Time.get_ticks_msec() + 1000
	_log("Debug bot: gagal keluar base di (%.0f, %.0f) (tiada pintu/celah sah); bot kekal di posisi, cuba lagi." % [pos.x, pos.y])
	return true

func _log(teks: String) -> void:
	print("[Bot %s] %s" % [Time.get_time_string_from_system(), teks])

func _tunggu(saat: float) -> void:
	await get_tree().create_timer(saat).timeout

func _di_base() -> bool:
	var n := _nama_state()
	return n == "BaseState" or n == "AstroBaseState"

func _state_pemain() -> Node:
	if _pemain == null:
		return null
	var sm = _pemain.get_node_or_null("StateMachine")
	if sm == null:
		return null
	return sm.get("state_sekarang")

func _nama_state() -> String:
	if mod_npc and npc_host != null:
		return str(npc_host.npc_nama_state())
	var st := _state_pemain()
	return str(st.name) if st != null else "?"

func tenaga() -> float:
	if mod_npc and npc_host != null:
		return float(npc_host.npc_tenaga())
	return bot_energy.tenaga()

func kamus_meteorit() -> Dictionary:
	return bot_mine.kamus_meteorit()

func kira_output_steel() -> int:
	return bot_craft.kira_output_steel()

func kira_inventori(id_item: String) -> int:
	return bot_craft.kira_inventori(id_item)

func _sedia_pemain() -> void:
	_pemain = null
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and p.get_meta("local", false):
			_pemain = p
			break
	if _pemain == null:
		_log("Pemain tempatan tidak wujud; tunggu")
		await _tunggu(0.5)
		await _sedia_pemain()
		return
	_log("Pemain dijumpai di (%.0f, %.0f) state=%s" % [
		_pemain.global_position.x, _pemain.global_position.y, _nama_state()])
	bot_gate.cari_gate()
	bot_gate_storage.cari_gate()
	bot_craft.cari_smelter()

func _sambung() -> bool:
	const EMAIL_BOT := "bot@shootingstar.test"
	const NAMA_BOT := "PesaTheBot"
	_log("Sambung ke %s (email %s, nama %s)" % [_url, EMAIL_BOT, NAMA_BOT])
	if NetworkManager.connect_server(_url, EMAIL_BOT, NAMA_BOT) != OK:
		return false
	var akhir := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < akhir and NetworkManager.user_id == "":
		await get_tree().process_frame
	return NetworkManager.user_id != ""

func _jalan() -> void:
	while not await _sambung():
		_log("Tiada sambungan; cuba lagi 2 saat")
		NetworkManager.putuskan()
		await _tunggu(2.0)
	_log("Bersambung id=%s benih=%d" % [NetworkManager.user_id, NetworkManager.seed_dunia])
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	_level = LEVEL.instantiate()
	add_child(_level)
	await _tunggu(1.0)
	await _sedia_pemain()
	bot_nav_lombong.grid_ready()
	bot_nav_storage.grid_ready()
	bot_nav_asteroid.grid_ready()
	await _kitaran()

func _kitaran() -> void:
	while true:
		if not mod_npc and NetworkManager.socket == null:
			_log("Terputus dari server; sambung semula")
			NetworkManager.aktif = false
			if _level != null and is_instance_valid(_level):
				_level.queue_free()
			await _tunggu(1.0)
			await _jalan()
			return
		if not is_instance_valid(_gate):
			bot_gate.cari_gate()
		await _tick_bot()
		_hantar_debug_path_jika_perlu()
		await get_tree().physics_frame

func _hentikan_semua_wasd() -> void:
	if bot_input_lombong != null:
		bot_input_lombong.lepas_semua_wasd()
	if bot_input_energi != null:
		bot_input_energi.lepas_semua_wasd()
	if bot_input_smelter != null:
		bot_input_smelter.lepas_semua_wasd()
	if bot_input_pulih != null:
		bot_input_pulih.lepas_semua_wasd()
	if bot_input_asteroid != null:
		bot_input_asteroid.lepas_semua_wasd()
	if bot_input_storage != null:
		bot_input_storage.lepas_semua_wasd()

func _guard_state_disekat(state: String) -> bool:
	var now := Time.get_ticks_msec()
	var hingga := int(_guard_sekat.get(state, 0))
	if hingga <= now:
		if _guard_sekat.has(state):
			_guard_sekat.erase(state)
		return false
	return true

func _guard_hasil_gagal(hasil: String) -> bool:
	return hasil.begins_with("gagal") or hasil.begins_with("belum") or hasil.begins_with("masih") or hasil.begins_with("tiada") or hasil == "bukan_base" or hasil == "tak_cukup" or hasil == "bahan_tak_cukup" or hasil == "storage_hilang"

func _guard_lapor(state: String, hasil: String) -> void:
	var now := Time.get_ticks_msec()
	var pos := Vector2.ZERO
	if _pemain != null and is_instance_valid(_pemain):
		pos = _pemain.global_position
	var state_pemain := _nama_state()
	var maju := false
	if _guard_state == "":
		_guard_state = state
		_guard_pos = pos
		_guard_pos_awal = pos
		_guard_pos_sebelum = pos
		_guard_jarak_laluan = 0.0
		_guard_masa_tetingkap = now
		_guard_state_pemain = state_pemain
		_guard_masa_mula = now
		_guard_masa_kemajuan = now
	if state != _guard_state:
		_guard_state = state
		_guard_pos = pos
		_guard_pos_awal = pos
		_guard_pos_sebelum = pos
		_guard_jarak_laluan = 0.0
		_guard_masa_tetingkap = now
		_guard_masa_mula = now
		_guard_masa_kemajuan = now
		maju = true
	# Kira jarak laluan kumulatif untuk kesan gerakan tanpa kemajuan bersih.
	if _pemain != null and is_instance_valid(_pemain):
		var gerak_tick: float = _guard_pos_sebelum.distance_to(pos)
		if gerak_tick > 0.5:
			_guard_jarak_laluan += gerak_tick
		_guard_pos_sebelum = pos
	if state_pemain != _guard_state_pemain:
		_guard_state_pemain = state_pemain
		maju = true
	if _pemain != null and is_instance_valid(_pemain) and pos.distance_to(_guard_pos) >= ANTI_LOOP_JARAK_KEMAJUAN:
		_guard_pos = pos
		maju = true
	# Semak kemajuan bersih setiap 15 saat: jika banyak bergerak tetapi net
	# displacement kecil, anggap ulang-alik/tiada kemajuan.
	if _pemain != null and is_instance_valid(_pemain) and now - _guard_masa_tetingkap >= 15000:
		var net: float = _guard_pos_awal.distance_to(pos)
		if _guard_jarak_laluan >= 60.0 and net < (ANTI_LOOP_JARAK_KEMAJUAN * 2.0):
			_guard_cetus(state, hasil, "bergerak tanpa kemajuan bersih (laluan=%.0f net=%.0f)" % [_guard_jarak_laluan, net])
			return
		# Reset tetingkap untuk tempoh berikutnya.
		_guard_pos_awal = pos
		_guard_pos = pos
		_guard_jarak_laluan = 0.0
		_guard_masa_tetingkap = now
	var gagal := _guard_hasil_gagal(hasil)
	if maju:
		_guard_masa_kemajuan = now
	if maju or not gagal:
		_guard_gagal_state = ""
		_guard_gagal_hasil = ""
		_guard_gagal_kali = 0
	if gagal:
		if state == _guard_gagal_state and hasil == _guard_gagal_hasil:
			_guard_gagal_kali += 1
		else:
			_guard_gagal_state = state
			_guard_gagal_hasil = hasil
			_guard_gagal_kali = 1
		if _guard_gagal_kali >= ANTI_LOOP_BIL_ULANG:
			_guard_cetus(state, hasil, "hasil gagal berulang %dx" % _guard_gagal_kali)
			return
	if state != "respawn" and not _guard_state_disekat(state) and now - _guard_masa_kemajuan >= int(ANTI_LOOP_SAAT_BUNTU * 1000.0):
		_guard_cetus(state, hasil, "buntu %.0fs tanpa kemajuan" % ANTI_LOOP_SAAT_BUNTU)

func _guard_cetus(state: String, hasil: String, sebab: String) -> void:
	var now := Time.get_ticks_msec()
	var pos_teks := "(0, 0)"
	if _pemain != null and is_instance_valid(_pemain):
		pos_teks = "(%.0f, %.0f)" % [_pemain.global_position.x, _pemain.global_position.y]
	_log("Anti-loop: state=%s hasil=%s sebab=%s pos=%s; tukar langkah" % [state, hasil, sebab, pos_teks])
	_hentikan_semua_wasd()
	_guard_sekat[state] = now + int(ANTI_LOOP_SAAT_SEKAT * 1000.0)
	_guard_gagal_state = ""
	_guard_gagal_hasil = ""
	_guard_gagal_kali = 0
	_guard_masa_kemajuan = now
	_guard_masa_mula = now
	_guard_pos_awal = Vector2.ZERO
	_guard_pos_sebelum = Vector2.ZERO
	_guard_jarak_laluan = 0.0
	_guard_masa_tetingkap = 0
	_guard_state = ""
	_reset_fasa_state(state)
	_guard_paksa_pulih = false
	# Jangan paksa pulih jika tiada isu; pilih semula state relevan terus.
	_state_bot = "pilih"
	_batal_state = true

func _reset_fasa_state(state: String) -> void:
	match state:
		"mine":
			if bot_mine != null:
				bot_mine.reset_fasa()
		"energi":
			if bot_energy != null:
				bot_energy.reset_fasa()
		"craft":
			if bot_craft != null:
				bot_craft.reset_fasa()
		"pulih":
			if bot_pulih != null:
				bot_pulih.reset_fasa()
		"storage":
			if bot_storage != null:
				bot_storage.reset_fasa()
		"overweight":
			if bot_modul_overweight != null:
				bot_modul_overweight.reset_fasa()
		"hunger":
			if bot_modul_hunger != null:
				bot_modul_hunger.reset_fasa()
		"thirsty":
			if bot_modul_thirsty != null:
				bot_modul_thirsty.reset_fasa()

func _nilai_vital_semasa(kunci: String) -> float:
	if _pemain != null and is_instance_valid(_pemain):
		var sp = _pemain.get_node_or_null("StatusPemain")
		if sp != null and sp.get(kunci) != null:
			return float(sp.get(kunci))
	var v = NetworkManager.vital_tersimpan
	if typeof(v) == TYPE_DICTIONARY and (v as Dictionary).has(kunci):
		return float((v as Dictionary).get(kunci, -1.0))
	return -1.0

func _perlu_hunger_bot() -> bool:
	if bot_modul_hunger == null or not bot_modul_hunger.perlu_hunger():
		return false
	# Guna nilai StatusPemain semasa jika ada; vital tersimpan boleh lapuk.
	var h := _nilai_vital_semasa("hunger")
	if h >= 0.0 and h > 30.0:
		return false
	return true

func _kira_makanan_bot() -> int:
	var jumlah := 0
	for e in NetworkManager.inventori_tersimpan:
		if typeof(e) == TYPE_DICTIONARY:
			var id := str((e as Dictionary).get("id", ""))
			if id == "item_0034" or id == "item_0035" or id == "item_0012":
				jumlah += int((e as Dictionary).get("kuantiti", 0))
	return jumlah

func _dalam_zon_oksigen() -> bool:
	if _pemain == null or not is_instance_valid(_pemain) or _level == null or not is_instance_valid(_level):
		return true
	return bool(StatusPemainRef.kawasan_beroksigen((_pemain as Node2D).global_position, _level))

func _perlu_oksigen_base() -> bool:
	if mod_npc or debug_bot or _pemain == null or not is_instance_valid(_pemain):
		return false
	if Time.get_ticks_msec() < _oksigen_gagal_hingga:
		return false
	if _dalam_zon_oksigen():
		return false
	var o2 := _nilai_vital_semasa("oxygen")
	return o2 >= 0.0 and o2 <= OXYGEN_CARI_BATAS

func _titik_oksigen_base() -> Vector2:
	if _level != null and is_instance_valid(_level):
		var gw = _level.get_node_or_null("Y_Sort_Container/GateWalls")
		if gw == null:
			gw = _level.find_child("GateWalls", true, false)
		if gw is Node2D:
			var pusat: Vector2 = (gw as Node2D).global_position
			if bot_energy != null and bot_energy.has_method("cari_stesen_cas"):
				var st = bot_energy.cari_stesen_cas()
				if st is Node2D and is_instance_valid(st) and (st as Node2D).global_position.distance_to(pusat) <= 140.0:
					return (st as Node2D).global_position
			return pusat + Vector2(0.0, 20.0)
	return Vector2(141.0, 223.0)

func _tick_oksigen(gen_tick: int) -> bool:
	if _pemain == null or not is_instance_valid(_pemain):
		return false
	var o2_awal := _nilai_vital_semasa("oxygen")
	if o2_awal > OXYGEN_SASAR or _dalam_zon_oksigen():
		return true
	_log("Oksigen %.0f/100 rendah; kembali ke base untuk oksigen (pos=(%.0f, %.0f))." % [
		o2_awal, _pemain.global_position.x, _pemain.global_position.y])
	_hentikan_semua_wasd()
	var masuk := 0
	while not _dalam_zon_oksigen() and masuk < 3:
		if _nav_dibatalkan(gen_tick):
			_hentikan_semua_wasd()
			return false
		masuk += 1
		if bot_gate_storage != null and bot_gate_storage.has_method("pergi_ke_base_utama"):
			await bot_gate_storage.pergi_ke_base_utama(false)
		elif bot_gate_storage != null:
			await bot_gate_storage.pergi_dan_guna_gate(false)
		else:
			await gate_ke(false)
		_hentikan_semua_wasd()
		if _nav_dibatalkan(gen_tick):
			return false
		if _dalam_zon_oksigen():
			break
	if _nav_dibatalkan(gen_tick):
		return false
	var titik := _titik_oksigen_base()
	var cuba := 0
	while cuba < 3 and not _dalam_zon_oksigen():
		if _nav_dibatalkan(gen_tick):
			_hentikan_semua_wasd()
			return false
		cuba += 1
		if cuba == 1:
			await bot_nav_lombong.jalan_grid(titik, 18.0, 18.0, "balik oksigen")
		else:
			await bot_nav_lombong.jalan_ke(titik, 18.0, 12.0, "balik oksigen")
		_hentikan_semua_wasd()
		await get_tree().physics_frame
	if _nav_dibatalkan(gen_tick):
		return false
	if not _dalam_zon_oksigen():
		_log("Oksigen: gagal capai zon oksigen base (pos=(%.0f, %.0f))." % [
			_pemain.global_position.x if _pemain != null and is_instance_valid(_pemain) else 0.0,
			_pemain.global_position.y if _pemain != null and is_instance_valid(_pemain) else 0.0])
		_oksigen_gagal_hingga = Time.get_ticks_msec() + OXYGEN_JEDA_GAGAL_MS
		return false
	var akhir := Time.get_ticks_msec() + 12000
	while Time.get_ticks_msec() < akhir and not _nav_dibatalkan(gen_tick):
		var o2 := _nilai_vital_semasa("oxygen")
		if o2 >= OXYGEN_SASAR or o2 < 0.0:
			break
		if not _dalam_zon_oksigen():
			await bot_nav_lombong.jalan_ke(titik, 16.0, 4.0, "kekal oksigen")
			_hentikan_semua_wasd()
		await _tunggu(0.5)
	var o2_akhir := _nilai_vital_semasa("oxygen")
	var ok := _dalam_zon_oksigen() and (o2_akhir >= OXYGEN_SASAR or o2_akhir >= o2_awal)
	if ok:
		_log("Oksigen: selamat di zon oksigen base (%.0f -> %.0f)." % [o2_awal, o2_akhir])
	else:
		_log("Oksigen: masih rendah (%.0f/100) selepas kembali ke base." % o2_akhir)
		_oksigen_gagal_hingga = Time.get_ticks_msec() + OXYGEN_JEDA_GAGAL_MS
	return ok

func _pilih_semula_anti_loop() -> String:
	var now := Time.get_ticks_msec()
	var pilihan := ""
	if tenaga() <= TENAGA_KE_CHARGER and _guard_sekat.has("energi"):
		pilihan = "energi"
	elif bot_pulih != null and bot_pulih.perlu_pulih() and _guard_sekat.has("pulih"):
		pilihan = "pulih"
	elif _guard_sekat.has("mine"):
		pilihan = "mine"
	if pilihan == "":
		var terbaik := now + 999999
		for s in ["pulih", "energi", "mine", "storage", "craft", "hunger", "thirsty", "overweight"]:
			if _guard_sekat.has(s) and int(_guard_sekat[s]) < terbaik:
				terbaik = int(_guard_sekat[s])
				pilihan = str(s)
	if pilihan == "":
		pilihan = "mine"
	_guard_sekat.erase(pilihan)
	_guard_state = ""
	_guard_gagal_state = ""
	_guard_gagal_hasil = ""
	_guard_gagal_kali = 0
	_guard_masa_kemajuan = now
	_guard_masa_mula = now
	var pos := Vector2.ZERO
	if _pemain != null and is_instance_valid(_pemain):
		pos = _pemain.global_position
	_log("Anti-loop: semua state disekat; cuba semula state=%s pos=(%.0f, %.0f)" % [pilihan, pos.x, pos.y])
	return pilihan

func _tick_bot() -> void:
	var gen_tick := _generasi_teleport
	# 1. Respawn/death sentiasa didahulukan.
	if not mod_npc and bot_pulih != null and bot_pulih._perlu_respawn():
		_state_bot = "respawn"
		_hentikan_semua_wasd()
		_batal_state = true
		var done: bool = await bot_pulih.tick_respawn()
		if _nav_dibatalkan(gen_tick):
			_hentikan_semua_wasd()
			_state_bot = "pilih"
			return
		if done:
			_state_bot = "pilih"
			_batal_state = false
		return
	# 1b. Jika bot dikesan dalam kapal, masuk state pulih untuk keluar kapal.
	if not mod_npc and bot_pulih != null and bot_pulih.bot_dalam_kapal() and not _guard_state_disekat("pulih"):
		_state_bot = "pulih"
		_hentikan_semua_wasd()
		_batal_state = true
	# 2. Pulih state jika perlu/paksa anti-loop, tetapi bukan bila tenaga kosong,
	# state pulih sedang disekat anti-loop, atau mod debug bot.
	if not mod_npc and not debug_bot and bot_pulih != null and tenaga() > 0.0 and not _guard_state_disekat("pulih") and (bot_pulih.perlu_pulih() or _guard_paksa_pulih):
		_state_bot = "pulih"
		_hentikan_semua_wasd()
		var paksa := _guard_paksa_pulih
		_guard_paksa_pulih = false
		var perlu: bool = bot_pulih.perlu_pulih()
		var done2 := false
		if perlu:
			done2 = await bot_pulih.tick_pulih()
		else:
			_log("Anti-loop: pulih paksa tiada isu state; tukar langkah")
		if _nav_dibatalkan(gen_tick):
			_hentikan_semua_wasd()
			_state_bot = "pilih"
			return
		_guard_lapor("pulih", "selesai" if (done2 or not perlu) else "gagal_pulih")
		if done2 or paksa or not perlu:
			_state_bot = "pilih"
		return
	# Jika state masih pulih tetapi tenaga kosong, tukar ke pilih supaya energi diutamakan.
	if _state_bot == "pulih" and tenaga() <= 0.0:
		_state_bot = "pilih"
	# 2b. Oksigen rendah: kembali ke base/zon oksigen sebelum state lain.
	if _perlu_oksigen_base():
		_state_bot = "oksigen"
		_hentikan_semua_wasd()
		var ok_o2: bool = await _tick_oksigen(gen_tick)
		if _nav_dibatalkan(gen_tick):
			_hentikan_semua_wasd()
			_state_bot = "pilih"
			return
		if ok_o2:
			_state_bot = "pilih"
		return
	_batal_state = false
	# 3. Pilih state baru jika perlu.
	if _state_bot == "pilih" or _state_bot == "siap" or _state_bot == "respawn" or _state_bot == "menunggu":
		_state_bot = _pilih_state()
		_reset_fasa_state(_state_bot)
	# 4. Jalankan satu langkah state.
	if debug_bot:
		var paksa: String = _modul_paksa_aktif()
		if paksa != "":
			if _state_bot != paksa and _state_bot != "keluar_base":
				_state_bot = paksa
				_reset_fasa_state(paksa)
		else:
			if _state_bot == "energi" or _state_bot == "pulih" or _state_bot == "respawn":
				_state_bot = "pilih"
			if _state_bot == "pilih":
				_state_bot = "mine"
	# 4b. Mod debug: keluar base fizikal ikut pintu sebelum sambung mining.
	if debug_bot and (_state_bot == "mine" or _state_bot == "keluar_base"):
		var dikendali: bool = await _debug_keluar_base_tick(gen_tick)
		if _nav_dibatalkan(gen_tick):
			_hentikan_semua_wasd()
			_state_bot = "pilih"
			return
		if dikendali:
			return
	# Tukar state: bersihkan laluan debug state lama supaya overlay tiada garis lama.
	if _state_bot != _debug_state_berlalu:
		_debug_state_berlalu = _state_bot
		_debug_bersih_semua()
	match _state_bot:
		"energi":
			var r: String = await bot_energy.tick()
			if _nav_dibatalkan(gen_tick):
				_hentikan_semua_wasd()
				_state_bot = "pilih"
				return
			_guard_lapor("energi", r)
			if r == "siap" or r == "perlu_mine" or r == "belum_base" or r == "tenaga_cukup":
				_state_bot = "pilih"
		"craft":
			var r2: String = await bot_craft.tick()
			if _nav_dibatalkan(gen_tick):
				_hentikan_semua_wasd()
				_state_bot = "pilih"
				return
			_guard_lapor("craft", r2)
			if r2 == "siap" or r2 == "cukup" or r2 == "bahan_tak_cukup" or r2 == "bukan_base":
				_state_bot = "pilih"
		"storage":
			var r4: String = await bot_storage.tick()
			if _nav_dibatalkan(gen_tick):
				_hentikan_semua_wasd()
				_state_bot = "pilih"
				return
			_guard_lapor("storage", r4)
			if r4 == "siap" or r4 == "cukup" or r4 == "tak_cukup" or r4 == "gagal_jalan" or r4 == "gagal_keluar_gate" or r4 == "tiada_storage" or r4 == "storage_hilang" or r4 == "perlu_lagi":
				_state_bot = "pilih"
		"overweight":
			var ro: String = await bot_modul_overweight.tick()
			if _nav_dibatalkan(gen_tick):
				_hentikan_semua_wasd()
				_state_bot = "pilih"
				return
			_guard_lapor("overweight", ro)
			if ro == "siap" or ro == "perlu_lagi" or ro == "gagal_jalan" or ro == "gagal_keluar_gate" or ro == "tiada_storage" or ro == "storage_hilang":
				_state_bot = "pilih"
		"hunger":
			var hunger_awal := _nilai_vital_semasa("hunger")
			var makanan_awal := _kira_makanan_bot()
			var rh: String = await bot_modul_hunger.tick()
			if _nav_dibatalkan(gen_tick):
				_hentikan_semua_wasd()
				_state_bot = "pilih"
				return
			_guard_lapor("hunger", rh)
			var hunger_akhir := _nilai_vital_semasa("hunger")
			var makanan_akhir := _kira_makanan_bot()
			var hunger_maju: bool = makanan_akhir > makanan_awal or hunger_akhir > hunger_awal + 0.5 or not _perlu_hunger_bot()
			if rh == "siap" and not hunger_maju:
				_guard_sekat["hunger"] = Time.get_ticks_msec() + HUNGER_SEKAT_MS
				_log("Hunger: tiada kemajuan (hunger %.0f->%.0f, makanan %d->%d); sekat hunger %ds" % [
					hunger_awal, hunger_akhir, makanan_awal, makanan_akhir, int(HUNGER_SEKAT_MS / 1000)])
			if rh == "siap" or rh == "tiada_fillet" or rh == "gagal_jalan" or rh == "gagal_keluar_gate" or rh == "gagal_ambil" or rh == "tiada_kitchen" or rh == "gagal_masuk_gate" or rh == "storage_hilang":
				_state_bot = "pilih"
		"thirsty":
			var rt: String = await bot_modul_thirsty.tick()
			if _nav_dibatalkan(gen_tick):
				_hentikan_semua_wasd()
				_state_bot = "pilih"
				return
			_guard_lapor("thirsty", rt)
			if rt == "siap" or rt == "tiada_air" or rt == "gagal_jalan" or rt == "gagal_keluar_gate" or rt == "gagal_ambil" or rt == "storage_hilang":
				_state_bot = "pilih"
		"menunggu":
			# Anti-loop ringkas: jangan tunggu; pilih state/target lain terus.
			_state_bot = "pilih"
			_guard_state = ""
			_log("Anti-loop: lompat state menunggu; cuba state/target lain.")
		_:
			var r3: String = await bot_mine.tick()
			if _nav_dibatalkan(gen_tick):
				_hentikan_semua_wasd()
				_state_bot = "pilih"
				return
			_guard_lapor("mine", r3)
			if _storage_aktif and r3 == "jalan" and not _di_base() and bot_storage != null and bot_storage.perlu_storage() and not _guard_state_disekat("storage"):
				_state_bot = "storage"
				_reset_fasa_state("storage")
			elif r3 == "siap" or r3 == "perlu_energi" or r3 == "tenaga_habis" or r3 == "tenaga_rendah" or r3 == "bahan_cukup" or r3 == "mine_selesai" or r3 == "gagal_keluar_gate":
				_state_bot = "pilih"

func _pilih_state() -> String:
	if debug_bot:
		var paksa: String = _modul_paksa_aktif()
		if paksa != "":
			return paksa
		_guard_sekat.erase("mine")
		return "mine"
	if mod_npc:
		if tenaga() <= 0.0:
			return "energi"
		if tenaga() <= TENAGA_KE_CHARGER and not _guard_state_disekat("energi"):
			return "energi"
		if not _guard_state_disekat("mine"):
			_log("NPC pilih mine: tenaga=%.0f pos=(%.0f,%.0f)" % [
				tenaga(), _pemain.global_position.x if _pemain != null else 0.0, _pemain.global_position.y if _pemain != null else 0.0])
			return "mine"
		return _pilih_semula_anti_loop()
	if tenaga() <= 0.0:
		return "energi"
	if tenaga() <= TENAGA_KE_CHARGER and not _guard_state_disekat("energi"):
		return "energi"
	if bot_modul_overweight != null and bot_modul_overweight.perlu_overweight() and not _guard_state_disekat("overweight"):
		_log("Pilih overweight: berat bot melebihi had")
		return "overweight"
	if _perlu_hunger_bot() and not _guard_state_disekat("hunger"):
		_log("Pilih hunger: bot lapar")
		return "hunger"
	if bot_modul_thirsty != null and bot_modul_thirsty.perlu_thirsty() and not _guard_state_disekat("thirsty"):
		_log("Pilih thirsty: bot dahaga")
		return "thirsty"
	if _di_base():
		var output := kira_output_steel()
		var need := SASARAN_STEEL - output
		if need > 0 and not _guard_state_disekat("craft"):
			var besi := kira_inventori(ID_BESI)
			var ais := kira_inventori(ID_AIS)
			var boleh := mini(int(floor(float(besi) / float(BESI_PER_STEEL))), int(floor(float(ais) / float(AIS_PER_STEEL))))
			if boleh > 0 and not smelter_sedang():
				_log("Pilih craft: output=%d/%d besi=%d ais=%d boleh=%d smelter_sedang=%s pos=(%.0f,%.0f)" % [output, SASARAN_STEEL, besi, ais, boleh, str(smelter_sedang()), _pemain.global_position.x if _pemain != null else 0.0, _pemain.global_position.y if _pemain != null else 0.0])
				return "craft"
	if _storage_aktif and bot_storage != null and bot_storage.perlu_storage() and not _guard_state_disekat("storage"):
		_log("Pilih storage: storage asteroid perlu top-up")
		return "storage"
	if not _guard_state_disekat("mine"):
		_log("Pilih mine: di_base=%s tenaga=%.0f output=%d/%d pos=(%.0f,%.0f)" % [_di_base(), tenaga(), kira_output_steel(), SASARAN_STEEL, _pemain.global_position.x if _pemain != null else 0.0, _pemain.global_position.y if _pemain != null else 0.0])
		return "mine"
	# Semua state sebenar disekat sementara oleh anti-loop: jangan duduk diam,
	# cuba semula state yang relevan (pulih/energi/mine). Tiada state "menunggu".
	if _guard_sekat.is_empty():
		return "mine"
	return _pilih_semula_anti_loop()

func gate_ke(ke_angkasa: bool) -> void:
	await bot_gate.pergi_dan_guna_gate(ke_angkasa)

func di_base() -> bool:
	return _di_base()

func nama_state() -> String:
	return _nama_state()

func tenaga_maks() -> float:
	if mod_npc and npc_host != null:
		return float(npc_host.npc_tenaga_maks())
	return bot_energy.tenaga_maks()

func smelter_sedang() -> bool:
	return bot_craft.smelter_sedang()
