extends Node

## Bot pemain PC (headless) untuk menguji sync animasi mine + gate.
## Modul: tests/bot/ (BotInput, BotNav, BotMine, BotGate, BotEnergy, BotCraft).

const LEVEL := preload("res://scene/level_3/level_3.tscn")
const BotInputLombongScript := preload("res://tests/bot/lombong/BotInput.gd")
const BotNavLombongScript := preload("res://tests/bot/lombong/BotNav.gd")
const BotMineScript := preload("res://tests/bot/lombong/BotMine.gd")
const BotGateScript := preload("res://tests/bot/lombong/BotGate.gd")
const BotInputEnergiScript := preload("res://tests/bot/energi/BotInput.gd")
const BotNavEnergiScript := preload("res://tests/bot/energi/BotNav.gd")
const BotEnergyScript := preload("res://tests/bot/energi/BotEnergy.gd")
const BotInputSmelterScript := preload("res://tests/bot/smelter/BotInput.gd")
const BotNavSmelterScript := preload("res://tests/bot/smelter/BotNav.gd")
const BotCraftScript := preload("res://tests/bot/smelter/BotCraft.gd")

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
		if _nama_state() == "BaseState" or _nama_state() == "AstroBaseState":
			await _pusingan_base()
		else:
			await _pusingan_angkasa()

func _pusingan_base() -> void:
	if bot_energy.tenaga() <= 0.0:
		await bot_energy.urus_tenaga(true)
		return
	if bot_energy.tenaga() <= TENAGA_KE_CHARGER:
		await bot_energy.urus_tenaga(false)
		return
	bot_craft.sahkan_craft_siap()
	var output: int = bot_craft.kira_output_steel()
	var need: int = SASARAN_STEEL - output
	if need > 0:
		var besi: int = bot_craft.kira_inventori(ID_BESI)
		var ais: int = bot_craft.kira_inventori(ID_AIS)
		var boleh := mini(int(floor(float(besi) / float(BESI_PER_STEEL))), int(floor(float(ais) / float(AIS_PER_STEEL))))
		if boleh > 0:
			_log("Output Steel %d/%d; top-up sebelum keluar gate" % [output, SASARAN_STEEL])
			await bot_craft.craft_steel_di_base()
		else:
			_log("Output Steel %d/%d; bahan tak cukup (besi=%d/%d ais=%d/%d); keluar mine" % [output, SASARAN_STEEL, besi, BESI_PER_STEEL * need, ais, AIS_PER_STEEL * need])
	else:
		_log("Output Steel %d/%d; cukup, mine macam biasa" % [output, SASARAN_STEEL])
	_log("Semak output sebelum keluar gate: Steel=%d/%d tenaga=%.0f" % [bot_craft.kira_output_steel(), SASARAN_STEEL, bot_energy.tenaga()])

	_log("Pusingan base: keluar melalui gate")
	await bot_gate.pergi_dan_guna_gate(true)
	if _nama_state() == "BaseState" or _nama_state() == "AstroBaseState":
		await get_tree().physics_frame
		return
	await bot_mine.mine_di_angkasa()
	if bot_energy.tenaga() <= 0.0:
		await bot_energy.urus_tenaga(true)
	if bot_energy.tenaga() <= TENAGA_KE_CHARGER:
		await bot_gate.pergi_dan_guna_gate(false)
		return
	await bot_gate.pergi_dan_guna_gate(false)
	if not _di_base():
		_log("Belum masuk base (state=%s pos=(%.0f, %.0f)); cuba lagi" % [
			_nama_state(), _pemain.global_position.x, _pemain.global_position.y])
		await get_tree().physics_frame
		return
	bot_craft.sahkan_craft_siap()
	var output2: int = bot_craft.kira_output_steel()
	var need2: int = SASARAN_STEEL - output2
	if need2 > 0:
		var besi2: int = bot_craft.kira_inventori(ID_BESI)
		var ais2: int = bot_craft.kira_inventori(ID_AIS)
		var boleh2 := mini(int(floor(float(besi2) / float(BESI_PER_STEEL))), int(floor(float(ais2) / float(AIS_PER_STEEL))))
		if boleh2 > 0:
			_log("Balik base. Output Steel %d/%d; top-up" % [output2, SASARAN_STEEL])
			await bot_craft.craft_steel_di_base()
		else:
			_log("Balik base. Output Steel %d/%d; bahan tak cukup; akan mine lagi." % [output2, SASARAN_STEEL])

func _pusingan_angkasa() -> void:
	if bot_energy.tenaga() <= 0.0:
		await bot_energy.urus_tenaga(true)
	if bot_energy.tenaga() <= TENAGA_KE_CHARGER:
		_log("Tenaga <= 50 di angkasa; balik ke base untuk rehat/charge.")
		await bot_gate.pergi_dan_guna_gate(false)
		return
	await bot_gate.pergi_dan_guna_gate(false)
	if _di_base():
		return
	await bot_mine.mine_di_angkasa()
	if bot_energy.tenaga() <= 0.0:
		await bot_energy.urus_tenaga(true)
	if bot_energy.tenaga() <= TENAGA_KE_CHARGER:
		await bot_gate.pergi_dan_guna_gate(false)
		return
	await bot_gate.pergi_dan_guna_gate(false)