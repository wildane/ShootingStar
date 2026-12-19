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
const BotInputStorageScript := preload("res://bot/storage/BotInputStorage.gd")
const BotNavStorageScript := preload("res://bot/storage/BotNavStorage.gd")
const BotGateStorageScript := preload("res://bot/storage/BotGateStorage.gd")
const BotStorageScript := preload("res://bot/storage/BotStorage.gd")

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

var _url := "ws://127.0.0.1:8765"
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
var bot_input_storage
var bot_nav_storage
var bot_gate_storage
var bot_storage
var _state_bot := "pilih"
var _batal_state := false

func _ready() -> void:
	bot_input_lombong = BotInputLombongScript.new(self)
	bot_nav_lombong = BotNavLombongScript.new(self)
	bot_mine = BotMineScript.new(self)
	bot_gate = BotGateScript.new(self)
	bot_input_energi = BotInputEnergiScript.new(self)
	bot_nav_energi = BotNavEnergiScript.new(self)
	bot_energy = BotEnergyScript.new(self)
	bot_input_smelter = BotInputSmelterScript.new(self)
	bot_nav_smelter = BotNavSmelterScript.new(self)
	bot_craft = BotCraftScript.new(self)
	bot_input_pulih = BotInputPulihScript.new(self)
	bot_nav_pulih = BotNavPulihScript.new(self)
	bot_pulih = BotPulihScript.new(self)
	bot_input_storage = BotInputStorageScript.new(self)
	bot_nav_storage = BotNavStorageScript.new(self)
	bot_gate_storage = BotGateStorageScript.new(self)
	bot_storage = BotStorageScript.new(self)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			_url = arg.trim_prefix("--url=")
		elif arg == "--debug-grid":
			bot_nav_lombong._debug_grid = true
	_jalan()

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
	var st := _state_pemain()
	return str(st.name) if st != null else "?"

func tenaga() -> float:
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
	await _kitaran()

func _kitaran() -> void:
	while true:
		if NetworkManager.socket == null:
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
	if bot_input_storage != null:
		bot_input_storage.lepas_semua_wasd()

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

func _tick_bot() -> void:
	# 1. Respawn/death sentiasa didahulukan.
	if bot_pulih != null and bot_pulih._perlu_respawn():
		_state_bot = "respawn"
		_hentikan_semua_wasd()
		_batal_state = true
		var done: bool = await bot_pulih.tick_respawn()
		if done:
			_state_bot = "pilih"
			_batal_state = false
		return
	# 1b. Jika bot dikesan dalam kapal, masuk state pulih untuk keluar kapal.
	if bot_pulih != null and bot_pulih.bot_dalam_kapal():
		_state_bot = "pulih"
		_hentikan_semua_wasd()
		_batal_state = true
	# 2. Pulih state jika perlu, tetapi bukan bila tenaga kosong.
	if bot_pulih != null and bot_pulih.perlu_pulih() and tenaga() > 0.0:
		_state_bot = "pulih"
		var done2: bool = await bot_pulih.tick_pulih()
		if done2:
			_state_bot = "pilih"
		return
	# Jika state masih pulih tetapi tenaga kosong, tukar ke pilih supaya energi diutamakan.
	if _state_bot == "pulih" and tenaga() <= 0.0:
		_state_bot = "pilih"
	_batal_state = false
	# 3. Pilih state baru jika perlu.
	if _state_bot == "pilih" or _state_bot == "siap" or _state_bot == "respawn":
		_state_bot = _pilih_state()
		_reset_fasa_state(_state_bot)
	# 4. Jalankan satu langkah state.
	match _state_bot:
		"energi":
			var r: String = await bot_energy.tick()
			if r == "siap" or r == "perlu_mine" or r == "belum_base" or r == "tenaga_cukup":
				_state_bot = "pilih"
		"craft":
			var r2: String = await bot_craft.tick()
			if r2 == "siap" or r2 == "cukup" or r2 == "bahan_tak_cukup" or r2 == "bukan_base":
				_state_bot = "pilih"
		"storage":
			var r4: String = await bot_storage.tick()
			if r4 == "siap" or r4 == "cukup" or r4 == "tak_cukup" or r4 == "gagal_jalan" or r4 == "tiada_storage" or r4 == "storage_hilang" or r4 == "perlu_lagi":
				_state_bot = "pilih"
		_:
			var r3: String = await bot_mine.tick()
			if r3 == "jalan" and not _di_base() and bot_storage != null and bot_storage.perlu_storage():
				_state_bot = "storage"
				_reset_fasa_state("storage")
			elif r3 == "siap" or r3 == "perlu_energi" or r3 == "tenaga_habis" or r3 == "tenaga_rendah" or r3 == "bahan_cukup" or r3 == "mine_selesai" or r3 == "gagal_keluar_gate" or r3 == "masih_base":
				_state_bot = "pilih"

func _pilih_state() -> String:
	if tenaga() <= 0.0:
		return "energi"
	if tenaga() <= TENAGA_KE_CHARGER:
		return "energi"
	if _di_base():
		var output := kira_output_steel()
		var need := SASARAN_STEEL - output
		if need > 0:
			var besi := kira_inventori(ID_BESI)
			var ais := kira_inventori(ID_AIS)
			var boleh := mini(int(floor(float(besi) / float(BESI_PER_STEEL))), int(floor(float(ais) / float(AIS_PER_STEEL))))
			if boleh > 0 and not smelter_sedang():
				_log("Pilih craft: output=%d/%d besi=%d ais=%d boleh=%d smelter_sedang=%s pos=(%.0f,%.0f)" % [output, SASARAN_STEEL, besi, ais, boleh, str(smelter_sedang()), _pemain.global_position.x if _pemain != null else 0.0, _pemain.global_position.y if _pemain != null else 0.0])
				return "craft"
	if bot_storage != null and bot_storage.perlu_storage():
		_log("Pilih storage: storage asteroid perlu top-up")
		return "storage"
	_log("Pilih mine: di_base=%s tenaga=%.0f output=%d/%d pos=(%.0f,%.0f)" % [_di_base(), tenaga(), kira_output_steel(), SASARAN_STEEL, _pemain.global_position.x if _pemain != null else 0.0, _pemain.global_position.y if _pemain != null else 0.0])
	return "mine"

func gate_ke(ke_angkasa: bool) -> void:
	await bot_gate.pergi_dan_guna_gate(ke_angkasa)

func di_base() -> bool:
	return _di_base()

func nama_state() -> String:
	return _nama_state()

func tenaga_maks() -> float:
	return bot_energy.tenaga_maks()

func smelter_sedang() -> bool:
	return bot_craft.smelter_sedang()
