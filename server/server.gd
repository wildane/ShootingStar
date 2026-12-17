extends Node

## Server WebSocket multiplayer SHOOTINGSTAR.
## Jalankan: godot --headless --path . res://server/server.tscn -- --port=8765 [--seed=N]
## Server ialah pemilik dunia: ia menjalankan simulasi dunia (level_3) dan
## menyiarkan benih dunia, meteorit dan posisi pemain kepada semua klien.

const PORT_LALAI := 8765
const JARAK_HANTAR := 0.05
const JARAK_DUNIA := 0.1
const JARAK_MUSUH := 0.1
const JARAK_SMELTER := 0.1
const JARAK_POWER := 0.2
const SCENE_DUNIA := "res://scene/level_3/level_3.tscn"
const RepairStrukturRef := preload("res://scene/level_3/build_system/RepairStruktur.gd")
const InverterActualRef := preload("res://scene/level_3/build_system/PowerInverter/PowerInverterActual.gd")
const SolarActualRef := preload("res://scene/level_3/build_system/SolarModule/SolarModuleActual.gd")
const PowerGrid := preload("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
const SmelterActualRef := preload("res://scene/level_3/build_system/smelter/smelter_actual.gd")
const ChargingStationActualRef := preload("res://scene/level_3/build_system/ChargingStation/ChargingStationActual.gd")
const FabricatorActualRef := preload("res://scene/level_3/build_system/fabricator/fabricator_actual.gd")
const KitchenActualRef := preload("res://scene/level_3/build_system/kitchen_table/kitchen_table_actual.gd")
const StorageActualRef := preload("res://scene/level_3/build_system/storage/storage_actual.gd")
## Lokasi pemain terakhir disimpan supaya bila pemain masuk semula, dia
## terus muncul di lokasi terakhir (bukan posisi (0,0)).
const FAIL_LOKASI := "user://pemain_lokasi.json"
const FAIL_INVERTER := "user://inverter_state.json"
const FAIL_PLAN := "user://inverter_plan_state.json"
const FAIL_SOLAR := "user://solar_state.json"
const FAIL_SOLAR_PLAN := "user://solar_plan_state.json"
const FAIL_SMELTER_PEMAIN := "user://smelter_pemain_state.json"
const FAIL_SMELTER_PLAN := "user://smelter_plan_state.json"
const FAIL_CHARGER := "user://charging_station_state.json"
const FAIL_CHARGER_PLAN := "user://charging_station_plan_state.json"
const FAIL_FABRICATOR_PEMAIN := "user://fabricator_pemain_state.json"
const FAIL_FABRICATOR := "user://fabricator_pemain_state.json"
const FAIL_FABRICATOR_PLAN := "user://fabricator_plan_state.json"
const FAIL_KITCHEN_PEMAIN := "user://kitchen_pemain_state.json"
const FAIL_KITCHEN_PLAN := "user://kitchen_plan_state.json"
const FAIL_STORAGE := "user://storage_state.json"
const FAIL_STORAGE_PLAN := "user://storage_plan_state.json"
## Inventori pemain (ikut email) yang dimiliki server. Klien tidak boleh
## menghantar inventori penuh; server tambah item bila lulus drop, dan klien
## hanya hantar tindakan buang/pindah item.
const FAIL_INVENTORI := "user://pemain_inventori.json"
## HP dan tenaga setiap pemain/bot (ikut email). Nilai rasmi milik server:
## disimpan bila berubah dan bila disconnect, dihantar semula masa connect.
const FAIL_VITAL := "user://pemain_vital.json"
const HP_MAKS_LALAI := 10
const TENAGA_MAKS_LALAI := 100.0
const KOS_GERAK_SESAAT := 0.5
const PULIH_SESAAT := 0.1
const MASA_REHAT := 1.0
const KOS_TEMBAKAN := 6.0
const PEMULIHAN_PIL := 3
const PEMULIHAN_PROTEIN := 1
const COOLDOWN_PULIH := 5.0
const ID_HP_PILL := "item_0013"
const ID_PROTEIN_DRINK := "item_0012"
const ID_MAGNETIC_SHIELD := "item_0014"
const JARAK_VITAL := 0.25
const SELANG_SIMPAN_VITAL := 2.0
const JARAK_SIMPAN_LOKASI := 2.0
const SELANG_SIMPAN_LOKASI := 2.0
## Klien mesti hantar email sah dalam masa ini selepas bersambung.
const MASA_JOIN_MS := 10000
## Had masa senyap sebelum server hantar ping (ms).
const MASA_HEARTBEAT_MS := 5000
## Had masa senyap sebelum klien dianggap mati (ms).
const MASA_TIMEOUT_MS := 15000
const SkripNetwork := preload("res://NetworkManager.gd")

var _tcp := TCPServer.new()
var _klien: Dictionary = {} # id -> {ws, pos, nama, email, siap}
var _id_seterusnya := 1
var _masa_hantar := 0.0
var _masa_dunia := 0.0
var _seed_dunia := 0
var _dunia: Node = null
var _id_objek := 1
var _lokasi_klien: Dictionary = {} # email -> {x, y, state} (lokasi tersimpan)
var _inventori_klien: Dictionary = {} # email -> Array {id, nama, ikon_path, scene_path, kuantiti}
var _plan_inverter: Array = [] # Array of {x, y}
var _solar: Array = [] # Array of {x, y}
var _plan_solar: Array = [] # Array of {x, y}
var _smelter_pemain: Array = [] # Array of {x, y} (state kosong buat masa ini)
var _plan_smelter: Array = [] # Array of {x, y}
var _charging_station: Array = [] # Array of {x, y, hp}
var _plan_charging_station: Array = [] # Array of {x, y}
var _fabricator_pemain: Array = [] # Array of {x, y, hp}
var _plan_fabricator: Array = [] # Array of {x, y}
var _kitchen_pemain: Array = [] # Array of {x, y, hp, craft}
var _plan_kitchen: Array = [] # Array of {x, y}
## Storage dikongsi: Array {x, y, hp, simpanan: [{id, nama, ikon_path, scene_path, kuantiti}]}.
var _storage: Array = []
var _plan_storage: Array = [] # Array of {x, y}
var _inventori_kotor := false
var _masa_simpan := 0.0
var _kotor := false
var _masa_musuh := 0.0
var _id_musuh := 1
## Masa ikan yang sedang mati kekal dalam snapshot (sama dengan tempoh
## play_death_sequence: 0.9 s animasi + 0.3 s pudar).
const MASA_MATI_IKAN := 1.2
## Jarak sentuh pemain dengan mayat GalaxyFish (radius mayat 18 + badan 6).
const JARAK_HARVEST_MAYAT := 24.0
## Mayat GalaxyFish hilang sendiri 5 minit selepas muncul. Timer tetap ikut
## masa muncul dan tidak reset bila pemain melombong atau menyentuh mayat.
const MASA_LUPA_MAYAT := 300.0
var _id_mayat := 1
var _mayat_diumumkan: Dictionary = {}
# Smelter base dikongsi: keadaan milik server. _smelter = {ada, resipi, kuantiti,
# sedang, berhenti, baki, jumlah, unit_selesai, masa, hasil: Array}
var _smelter: Dictionary = {}
var _masa_smelter := 0.0
var _smelter_kotor := false
var _masa_simpan_craft := 0.0
var _masa_power := 0.0
## HP dan tenaga ikut email: {hp, max_hp, tenaga, max_energy, hantu, baki_rehat,
## cooldown_pulih} - nilai rasmi server, dimuat dari FAIL_VITAL.
var _vital_klien: Dictionary = {}
var _vital_kotor := false
var _masa_simpan_vital := 0.0
var _masa_vital := 0.0
var _grid_kotor := false
var _masa_grid := 0.0
var _grid_cetak_terakhir := ""
var _dummy_pemain: Node2D = null
## Proksi posisi pemain sebenar untuk AI ikan galaxy di dunia server.
## Kumpulan berasingan supaya mob lain tidak terjejas.
var _proksi_pemain: Dictionary = {}
## Soket klien yang sedang ditutup tetapi masih menunggu mesej/close frame dihantar.
var _klien_tutup: Array = []

func _ready() -> void:
	var port := PORT_LALAI
	var seed_arg := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--port="):
			port = int(arg.trim_prefix("--port="))
		elif arg.begins_with("--seed="):
			seed_arg = int(arg.trim_prefix("--seed="))
	if seed_arg != 0:
		_seed_dunia = seed_arg
	else:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		_seed_dunia = (int(rng.randi()) & 0x7fffffff) + 1
	var ralat := _tcp.listen(port, "*")
	if ralat != OK:
		push_error("[Server] Gagal listen di port %d (ralat %d)" % [port, ralat])
		get_tree().quit(1)
		return
	print("[Server] Mendengar di ws://0.0.0.0:%d" % port)
	_muat_lokasi()
	_muat_inventori()
	_muat_vital()
	_muat_smelter()
	# Mulakan simulasi dunia sebagai pemilik.
	NetworkManager.mod_server = true
	NetworkManager.seed_dunia = _seed_dunia
	seed(_seed_dunia)
	var scene_dunia := load(SCENE_DUNIA) as PackedScene
	if scene_dunia == null:
		push_error("[Server] Gagal muat %s" % SCENE_DUNIA)
		get_tree().quit(1)
		return
	_dunia = scene_dunia.instantiate()
	_dunia.name = "Dunia"
	add_child(_dunia)
	_muat_grid()
	var _g0 := _grid_nod()
	if _g0 != null:
		_grid_cetak_terakhir = JSON.stringify(_g0.call("dapatkan_data_save"))
	_muat_inverter()
	_muat_plan()
	_muat_solar()
	_muat_solar_plan()
	_muat_smelter_pemain()
	_muat_smelter_plan()
	_muat_charging_station()
	_muat_charging_station_plan()
	_muat_fabricator_pemain()
	_muat_fabricator_plan()
	_muat_kitchen_pemain()
	_muat_kitchen_plan()
	_muat_storage()
	_muat_storage_plan()
	print("[Server] Dunia dimulakan dengan benih %d" % _seed_dunia)

func _process(delta: float) -> void:
	_kemas_kini_ikan_mati()
	_kemas_kini_mayat_server()
	_kemas_kini_luput_mayat()
	# Poll soket yang ditutup supaya mesej tendang dan close frame sampai ke klien.
	var it := _klien_tutup.size() - 1
	while it >= 0:
		var entri: Dictionary = _klien_tutup[it]
		var w: WebSocketPeer = entri["ws"]
		w.poll()
		if w.get_ready_state() == WebSocketPeer.STATE_CLOSED or Time.get_ticks_msec() - int(entri.get("masa", 0)) > 3000:
			_klien_tutup.remove_at(it)
		else:
			if not bool(entri.get("ditutup", false)) and Time.get_ticks_msec() >= int(entri.get("tutup_pada", 0)):
				entri["ditutup"] = true
				w.close(4001, str(entri.get("sebab", "Disconnect")))
		it -= 1
	while _tcp.is_connection_available():
		var strim := _tcp.take_connection()
		if strim == null:
			continue
		var ws := WebSocketPeer.new()
		if ws.accept_stream(strim) != OK:
			continue
		var id := _id_seterusnya
		_id_seterusnya += 1
		_klien[id] = {
			"ws": ws, "pos": Vector2.ZERO, "pos_dihantar": false,
			"lokasi": Vector2.ZERO, "nama": "", "state": "base",
			"rot": 0.0, "rot_visual": 0.0, "bergerak": false, "siap": false,
			"email": "", "masa_mula": Time.get_ticks_msec(),
			"masa_aktiviti": Time.get_ticks_msec(), "menunggu_pong": false,
			"lombong": {"hidup": false, "menyentuh": false, "warna": "", "warna_alur": ""},
			"vital_masa": 0.0,
			"drone": -1,
			"drone_cooldown": 0.0,
			"dalam_kapal": false,
			"mayat_id": 0,
			"mayat_masa": 0.0,
		}
		print("[Server] Sambungan baharu id=%d" % id)

	for id in _klien.keys():
		if not _klien.has(id):
			continue
		var klien: Dictionary = _klien[id]
		var ws: WebSocketPeer = klien["ws"]
		ws.poll()
		var keadaan := ws.get_ready_state()
		if keadaan == WebSocketPeer.STATE_OPEN:
			while ws.get_available_packet_count() > 0:
				_klien[id]["masa_aktiviti"] = Time.get_ticks_msec()
				_klien[id]["menunggu_pong"] = false
				_mesej_masuk(id, ws.get_packet().get_string_from_utf8())
			# Semak had masa senyap: heartbeat / timeout.
			var senyap_ms := Time.get_ticks_msec() - int(_klien[id].get("masa_aktiviti", _klien[id].get("masa_mula", 0)))
			if senyap_ms > MASA_TIMEOUT_MS:
				print("[Server] Klien timeout id=%d" % id)
				_buang_klien(id, "heartbeat timeout")
				continue
			if senyap_ms > MASA_HEARTBEAT_MS and not bool(_klien[id].get("menunggu_pong", false)):
				_hantar(id, {"type": "ping"})
				_klien[id]["menunggu_pong"] = true
			if not _klien.has(id):
				continue
			klien = _klien[id]
			if not klien["siap"]:
				if str(klien.get("email", "")) != "":
					klien["siap"] = true
					var init := {"type": "init", "id": str(id), "seed": _seed_dunia}
					var grid_init2 := _grid_nod()
					if grid_init2 != null:
						init["grid"] = grid_init2.call("dapatkan_data_save")
					var email := str(klien.get("email", ""))
					if _lokasi_klien.has(email):
						init["pos_tersimpan"] = _lokasi_klien[email]
					init["inventori"] = _konteks_inventori_email(email)
					# HP dan tenaga tersimpan (nilai rasmi server) untuk email ini.
					init["vital"] = _vital_untuk(email)
					var vv: Dictionary = _vital_email(email)
					_klien[id]["vital_masa"] = Time.get_ticks_msec()
					_klien[id]["vital_tenaga"] = float(vv["tenaga"])
					_klien[id]["vital_hp"] = int(vv["hp"])
					_hantar(id, init)
					_hantar(id, _data_dunia())
					_hantar_world()
					_hantar_smelter_kepada(id)
					_hantar_power_kepada(id)
					_hantar_semua_drone_state(id)
					# State inverter/solar/plan tidak dihantar masa join; klien minta snapshot
					# selepas level multiplayer siap (minta_snapshot_binaan).
				var grid_init := _grid_nod()
				if grid_init != null:
					_hantar(id, {"type": "grid", "data": grid_init.call("dapatkan_data_save")})
				elif Time.get_ticks_msec() - int(klien.get("masa_mula", 0)) > MASA_JOIN_MS:
					ws.close(1008, "Valid email required")
					_buang_klien(id, "tiada email")
		elif keadaan == WebSocketPeer.STATE_CLOSED:
			if _klien.has(id):
				print("[Server] Klien keluar id=%d" % id)
				_buang_klien(id, "sambungan tertutup")

	_masa_hantar += delta
	if _masa_hantar >= JARAK_HANTAR:
		_masa_hantar = 0.0
		_hantar_world()

	_masa_dunia += delta
	if _masa_dunia >= JARAK_DUNIA:
		_masa_dunia = 0.0
		_hantar_dunia()

	_masa_musuh += delta
	if _masa_musuh >= JARAK_MUSUH:
		_masa_musuh = 0.0
		_hantar_musuh()

	_tick_smelter(delta)
	_tick_smelter_pemain(delta)
	_tick_fabricator_pemain(delta)
	_tick_kitchen_pemain(delta)
	_tick_drone_peluru(delta)
	_masa_smelter += delta
	if _smelter_kotor and _masa_smelter >= JARAK_SMELTER:
		_masa_smelter = 0.0
		_smelter_kotor = false
		_hantar_smelter()

	_masa_power += delta
	if _masa_power >= JARAK_POWER:
		_masa_power = 0.0
		if _dunia != null and is_instance_valid(_dunia):
			PowerGrid.proses(_dunia.get_tree())
		_hantar_power()

	_masa_simpan += delta
	if _kotor and _masa_simpan >= SELANG_SIMPAN_LOKASI:
		_masa_simpan = 0.0
		_simpan_lokasi()
	_tick_vital(delta)
	_kemas_kini_proksi_pemain()
	_masa_simpan_vital += delta
	if _vital_kotor and _masa_simpan_vital >= SELANG_SIMPAN_VITAL:
		_masa_simpan_vital = 0.0
		_simpan_vital()

	# Grid binaan: pacu pembinaan/nyahbina/baiki ikut pemain terdekat.
	# Hanya jalan bila ada kerja; ini elak tulis/sync grid setiap frame bila kosong.
	var grid_pacu := _grid_nod()
	if grid_pacu != null and not _klien.is_empty():
		var pending: Array = []
		var rancang = grid_pacu.get("_rancang")
		if typeof(rancang) == TYPE_DICTIONARY:
			for g in rancang.keys():
				pending.append(g)
		var padam = grid_pacu.get("_padam_tanda")
		if typeof(padam) == TYPE_DICTIONARY:
			for g in padam.keys():
				pending.append(g)
		var baiki = grid_pacu.get("_baiki_tanda")
		if typeof(baiki) == TYPE_DICTIONARY:
			for g in baiki.keys():
				pending.append(g)
		var bina_kemajuan = grid_pacu.get("_bina_kemajuan")
		var padam_kemajuan = grid_pacu.get("_padam_kemajuan")
		var baiki_kemajuan = grid_pacu.get("_baiki_kemajuan")
		var ada_kerja_grid: bool = not pending.is_empty() \
			or (typeof(bina_kemajuan) == TYPE_DICTIONARY and not bina_kemajuan.is_empty()) \
			or (typeof(padam_kemajuan) == TYPE_DICTIONARY and not padam_kemajuan.is_empty()) \
			or (typeof(baiki_kemajuan) == TYPE_DICTIONARY and not baiki_kemajuan.is_empty())
		if ada_kerja_grid:
			# Pilih klien yang paling dekat dengan mana-mana rancangan/tanda.
			var pilih_id := -1
			var pilih_pos := Vector2.ZERO
			var pilih_email := ""
			var best := INF
			for id in _klien.keys():
				if not _klien[id].get("siap", false):
					continue
				var pos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
				var dmin := INF
				for g in pending:
					var gc: Vector2 = grid_pacu.to_global(grid_pacu.call("_tengah_sel", g))
					dmin = minf(dmin, pos.distance_to(gc))
				if pending.is_empty():
					dmin = 0.0
				if dmin < best:
					best = dmin
					pilih_id = int(id)
					pilih_pos = pos
					pilih_email = str(_klien[id].get("email", ""))
			if pilih_id == -1:
				for id in _klien.keys():
					if _klien[id].get("siap", false):
						pilih_id = int(id)
						pilih_pos = _klien[id].get("pos", Vector2.ZERO)
						pilih_email = str(_klien[id].get("email", ""))
						break
			if pilih_id != -1:
				var inv := get_node_or_null("/root/InventoryManager")
				var inv_sebelum := ""
				if inv != null and SkripNetwork.email_sah(pilih_email):
					inv.set("senarai_barang", _konteks_inventori_email(pilih_email).duplicate(true))
					inv.set("_memulihkan", true)
					inv_sebelum = JSON.stringify(inv.get("senarai_barang"))
				if _dummy_pemain == null or not is_instance_valid(_dummy_pemain):
					_dummy_pemain = Node2D.new()
					_dummy_pemain.add_to_group("Player")
					if _dunia != null and is_instance_valid(_dunia):
						_dunia.add_child(_dummy_pemain)
				if is_instance_valid(_dummy_pemain):
					_dummy_pemain.global_position = pilih_pos
				grid_pacu.call("_kemas_kini_pembinaan", delta, pilih_pos)
				grid_pacu.call("_kemas_kini_nyahbina", delta, pilih_pos)
				grid_pacu.call("_kemas_kini_baiki", delta, pilih_pos)
				if inv != null and SkripNetwork.email_sah(pilih_email):
					var senarai: Variant = inv.get("senarai_barang")
					var inv_selepas := JSON.stringify(senarai)
					if inv_selepas != inv_sebelum:
						_inventori_klien[pilih_email] = senarai.duplicate(true) if typeof(senarai) == TYPE_ARRAY else _inventori_klien.get(pilih_email, [])
						_inventori_kotor = true
						_simpan_inventori()
						for id2 in _klien.keys():
							if str(_klien[id2].get("email", "")) == pilih_email and _klien[id2].get("siap", false):
								_hantar_inventori(id2)
				if inv != null:
					inv.set("_memulihkan", false)

	_masa_grid += delta
	if not _klien.is_empty() and _masa_grid >= 0.2:
		_masa_grid = 0.0
		_hantar_grid_semua_jika_berubah()

## Kemas kini proksi pemain (kumpulan "PemainServer") pada posisi rasmi
## setiap klien hidup. GalaxyFish membaca proksi ini sebagai target_player
## supaya lari/panik ikut logik single player yang sama.
func _kemas_kini_proksi_pemain() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var wujud := {}
	for id in _klien.keys():
		if not _klien.has(id):
			continue
		var klien: Dictionary = _klien[id]
		if not bool(klien.get("siap", false)) or not bool(klien.get("pos_dihantar", false)):
			continue
		var email := _email_klien(id)
		if email == "":
			continue
		var v := _vital_email(email)
		if bool(v.get("mati", false)):
			continue
		var id_s := str(id)
		wujud[id_s] = true
		var nod = _proksi_pemain.get(id_s)
		if nod == null or not is_instance_valid(nod):
			nod = Node2D.new()
			nod.name = "ProksiPemain_%s" % id_s
			nod.add_to_group("PemainServer")
			_dunia.add_child(nod)
			_proksi_pemain[id_s] = nod
		nod.global_position = klien.get("pos", Vector2.ZERO)
	for id_s in _proksi_pemain.keys():
		if not wujud.has(id_s):
			var n = _proksi_pemain[id_s]
			if n != null and is_instance_valid(n):
				n.queue_free()
			_proksi_pemain.erase(id_s)

func _mesej_masuk(id: int, teks: String) -> void:
	var data = JSON.parse_string(teks)
	if typeof(data) != TYPE_DICTIONARY:
		return
	match str(data.get("type", "")):
		"join":
			if _klien.has(id):
				var email := str(data.get("email", "")).strip_edges()
				if SkripNetwork.email_sah(email):
					# Buang klien lama yang memakai email sama (hanya satu watak per email).
					var ids_lama: Array = []
					for id_lain in _klien.keys():
						if int(id_lain) == id:
							continue
						if str(_klien[id_lain].get("email", "")) == email:
							ids_lama.append(id_lain)
					for id_lain in ids_lama:
						_buang_klien(int(id_lain), "email sama")
					_klien[id]["email"] = email
					_klien[id]["masa_aktiviti"] = Time.get_ticks_msec()
					# Nama dibersihkan; kosong atau terlalu panjang jadi "Player".
					var nama := SkripNetwork.nama_sah(str(data.get("name", data.get("nama", ""))))
					_klien[id]["nama"] = nama
					print("[Server] Klien id=%d email=%s nama=%s" % [id, email, nama])
					# Lokasi terakhir ikut email: pemain masuk semula di tempat sama.
					if _lokasi_klien.has(email):
						var rekod: Dictionary = _lokasi_klien[email]
						_klien[id]["lokasi"] = Vector2(float(rekod.get("x", 0.0)), float(rekod.get("y", 0.0)))
						_klien[id]["state"] = "angkasa" if str(rekod.get("state", "base")) == "angkasa" else "base"
				else:
					_hantar(id, {"type": "ralat", "mesej": "Valid email is required"})
					var ws: WebSocketPeer = _klien[id]["ws"]
					ws.close(1008, "Valid email is required")
		"ping":
			if _klien.has(id):
				_klien[id]["masa_aktiviti"] = Time.get_ticks_msec()
				_klien[id]["menunggu_pong"] = false
				_hantar(id, {"type": "pong"})
		"pong":
			if _klien.has(id):
				_klien[id]["masa_aktiviti"] = Time.get_ticks_msec()
				_klien[id]["menunggu_pong"] = false
		"pos":
			if _klien.has(id):
				var pos_baru := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
				_klien[id]["pos"] = pos_baru
				_klien[id]["pos_dihantar"] = true
				if data.has("dalam_kapal"):
					_klien[id]["dalam_kapal"] = bool(data.get("dalam_kapal", false))
				_reset_mayat_jika_jauh(id)
				# Simpan lokasi terakhir pemain (ikut email).
				var lokasi_lama: Vector2 = _klien[id]["lokasi"]
				if pos_baru.distance_to(lokasi_lama) >= JARAK_SIMPAN_LOKASI:
					_klien[id]["lokasi"] = pos_baru
					_kotor = true
				if data.has("state"):
					var state_baru := str(data.get("state", "base"))
					var state_bersih := "angkasa" if state_baru == "angkasa" else "base"
					if state_bersih != str(_klien[id]["state"]):
						_klien[id]["state"] = state_bersih
						_kotor = true
				if data.has("rot"):
					_klien[id]["rot"] = float(data.get("rot", 0.0))
				if data.has("rot_visual"):
					_klien[id]["rot_visual"] = float(data.get("rot_visual", 0.0))
				if data.has("bergerak"):
					_klien[id]["bergerak"] = bool(data.get("bergerak", false))
				if data.has("lombong") and typeof(data["lombong"]) == TYPE_DICTIONARY:
					var l: Dictionary = data["lombong"]
					_klien[id]["lombong"] = {
						"hidup": bool(l.get("hidup", false)),
						"menyentuh": bool(l.get("menyentuh", false)),
						"warna": str(l.get("warna", "")),
						"warna_alur": str(l.get("warna_alur", "")),
						"meteorit": int(l.get("meteorit", 0)),
						"x": float(l.get("x", 0.0)),
						"y": float(l.get("y", 0.0)),
					}
		"nama":
			if _klien.has(id):
				_klien[id]["nama"] = SkripNetwork.nama_sah(str(data.get("nama", "")))
		"kesan":
			if str(data.get("kesan", "")) == "gate":
				_hantar_kesan_gate(id, data)
		"lombong":
			_lombong_meteorit(id, int(data.get("id", 0)))
		"musuh":
			_lombong_musuh(id, int(data.get("id", 0)), float(data.get("damage", 1.0)))
		"mayat_harvest":
			_lombong_mayat(id, int(data.get("id", 0)))
		"drone_toggle":
			_drone_toggle(id, int(data.get("index", -1)))
		"drone_shot":
			_drone_shot(id, data)
		"inventori_buang":
			_inventori_buang(id, data)
		"inventori_pindah":
			_inventori_pindah(id, data)
		"inventori_minta":
			_hantar_inventori(id)
		"smelter_aksi":
			_smelter_aksi(id, data)
		"smelter_minta":
			_hantar_smelter_kepada(id)
		"vital_gerak":
			_vital_aksi(id, data)
		"vital_respawn":
			_vital_respawn(id, data)
		"build_tap":
			_build_tap(id, data)
		"build_cancel_padam":
			_build_cancel_padam(id)
		"build_cancel_rancang":
			_build_cancel_rancang(id)
		"inverter_demolish":
			_inverter_demolish(id, data)
		"inverter_bina":
			_inverter_bina(id, data)
		"inverter_plan":
			_inverter_plan(id, data)
		"solar_bina":
			_solar_bina(id, data)
		"solar_plan":
			_solar_plan(id, data)
		"smelter_plan":
			_smelter_plan(id, data)
		"solar_plan_hapus":
			_solar_plan_hapus(id, data)
		"smelter_plan_hapus":
			_smelter_plan_hapus(id, data)
		"smelter_bina":
			_smelter_bina(id, data)
		"charging_station_plan":
			_charging_station_plan(id, data)
		"charging_station_plan_hapus":
			_charging_station_plan_hapus(id, data)
		"charging_station_bina":
			_charging_station_bina(id, data)
		"fabricator_plan":
			_fabricator_plan(id, data)
		"fabricator_plan_hapus":
			_fabricator_plan_hapus(id, data)
		"fabricator_bina":
			_fabricator_bina(id, data)
		"fabricator_repair":
			_fabricator_repair(id, data)
		"fabricator_demolish":
			_fabricator_demolish(id, data)
		"fabricator_aksi":
			_fabricator_aksi(id, data)
		"kitchen_plan":
			_kitchen_plan(id, data)
		"kitchen_plan_hapus":
			_kitchen_plan_hapus(id, data)
		"kitchen_bina":
			_kitchen_bina(id, data)
		"kitchen_repair":
			_kitchen_repair(id, data)
		"kitchen_demolish":
			_kitchen_demolish(id, data)
		"kitchen_aksi":
			_kitchen_aksi(id, data)
		"storage_plan":
			_storage_plan(id, data)
		"storage_plan_hapus":
			_storage_plan_hapus(id, data)
		"storage_bina":
			_storage_bina(id, data)
		"storage_repair":
			_storage_repair(id, data)
		"storage_demolish":
			_storage_demolish(id, data)
		"storage_aksi":
			_storage_aksi(id, data)
		"charging_station_repair":
			_charging_station_repair(id, data)
		"charging_station_demolish":
			_charging_station_demolish(id, data)
		"smelter_demolish":
			_smelter_demolish(id, data)
		"smelter_repair":
			_smelter_repair(id, data)
		"solar_demolish":
			_solar_demolish(id, data)
		"solar_repair":
			_solar_repair(id, data)
		"inverter_plan_hapus":
			_inverter_plan_hapus(id, data)
		"inverter_repair":
			_inverter_repair(id, data)
		"minta_snapshot_binaan":
			_hantar_snapshot_binaan(id)

func _hantar(id: int, data: Dictionary) -> void:
	if not _klien.has(id):
		return
	var ws: WebSocketPeer = _klien[id]["ws"]
	if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify(data))

func _hantar_world() -> void:
	var players := {}
	for id in _klien.keys():
		var klien: Dictionary = _klien[id]
		if not klien["siap"]:
			continue
		if not klien["pos_dihantar"]:
			continue
		var p: Vector2 = klien["pos"]
		players[str(id)] = {
			"x": p.x, "y": p.y, "nama": str(klien["nama"]), "state": str(klien["state"]),
			"rot": float(klien.get("rot", 0.0)), "rot_visual": float(klien.get("rot_visual", 0.0)),
			"bergerak": bool(klien.get("bergerak", false)),
			"lombong": klien.get("lombong", {}),
		}
	var data := {"type": "world", "players": players}
	for id in _klien.keys():
		if _klien[id]["siap"]:
			_hantar(id, data)

## Kesan gate: hantar kedudukan lama dan baharu kepada semua klien supaya
## animasi teleport kelihatan di peranti lain.
func _hantar_kesan_gate(id: int, data: Dictionary) -> void:
	var kesan := {
		"type": "kesan",
		"kesan": "gate",
		"id": str(id),
		"x": float(data.get("x", 0.0)),
		"y": float(data.get("y", 0.0)),
		"nx": float(data.get("nx", 0.0)),
		"ny": float(data.get("ny", 0.0)),
	}
	for id_lain in _klien.keys():
		if _klien[id_lain]["siap"]:
			_hantar(id_lain, kesan)

## Snapshot objek dunia yang dimiliki server. Meteorit diberi id stabil
## supaya klien boleh spawn/buang mengikut keadaan server.
func _data_dunia() -> Dictionary:
	var meteorit: Array = []
	if _dunia != null and is_instance_valid(_dunia):
		var bekas := _dunia.get_node_or_null("MeteoriteSpawnerContainer")
		if bekas != null:
			for spawner in bekas.get_children():
				var kandungan := spawner.get_node_or_null("Container")
				if kandungan == null:
					continue
				for m in kandungan.get_children():
					if not is_instance_valid(m) or m.is_queued_for_deletion():
						continue
					if not (m is Node2D) or not m.is_in_group("Meteorit"):
						continue
					if not m.has_meta("id_net"):
						m.set_meta("id_net", _id_objek)
						_id_objek += 1
					var hp_nilai = m.get("hp")
					meteorit.append({
						"id": int(m.get_meta("id_net")),
						"x": (m as Node2D).global_position.x,
						"y": (m as Node2D).global_position.y,
						"rot": (m as Node2D).global_rotation,
						"hp": int(hp_nilai) if hp_nilai != null else 10,
					})
	return {"type": "dunia", "seed": _seed_dunia, "meteorit": meteorit, "mayat": _senarai_mayat_server()}

func _hantar_dunia() -> void:
	var data := _data_dunia()
	for id in _klien.keys():
		if _klien[id]["siap"]:
			_hantar(id, data)

## Klien melombong meteorit: server yang tentukan HP, pecah dan respawn.
## Setiap ketukan sah tolak 2 HP pada meteorit server. Klien pengirim
## dapat satu drop ikut komponen drop meteorit itu (atau tiada bila HP 0 /
## meteorit tiada / meteorit tiada drop).
func _lombong_meteorit(id_klien: int, id_met: int) -> void:
	if _dunia == null or not is_instance_valid(_dunia) or id_met <= 0:
		return
	var bekas := _dunia.get_node_or_null("MeteoriteSpawnerContainer")
	if bekas == null:
		return
	for spawner in bekas.get_children():
		var kandungan := spawner.get_node_or_null("Container")
		if kandungan == null:
			continue
		for m in kandungan.get_children():
			if not is_instance_valid(m) or m.is_queued_for_deletion():
				continue
			if int(m.get_meta("id_net", 0)) != id_met:
				continue
			var hp_sebelum := int(m.get("hp"))
			if hp_sebelum <= 0:
				return
			# Drop dipilih sebelum HP 0 (destroy() buang nod dari pokok).
			var drop := _pilih_drop_server(m)
			m.call("take_damage", false)
			# Siar kesan lombong kepada klien lain (bunyi + kesan ketukan).
			var kesan_met := {"type": "kesan", "kesan": "lombong", "id": id_met}
			for id_lain in _klien.keys():
				if id_lain == id_klien:
					continue
				if _klien[id_lain]["siap"]:
					_hantar(id_lain, kesan_met)
			if drop.is_empty():
				return
			var jumlah_drop := 1
			# Server pemilik inventori: sebagai tambahan kpd drop, item juga
			# disimpan dalam inventori pemilik email (ikut join), kemudian
			# inventori baharu dihantar supaya paparan klien segerak.
			var email := _email_klien(id_klien)
			if email != "":
				_inventori_tambah(email, drop, jumlah_drop)
				_hantar_inventori(id_klien)
			_hantar(id_klien, {"type": "drop", "item": drop, "jumlah": jumlah_drop, "id": id_met})
			return

## Cari mayat GalaxyFish milik server ikut id_mayat.
func _cari_mayat_server(id_mayat: int) -> Node2D:
	if _dunia == null or not is_instance_valid(_dunia) or id_mayat <= 0:
		return null
	for nod in get_tree().get_nodes_in_group("Mayat"):
		if not (nod is Node2D) or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if nod != _dunia and not _dunia.is_ancestor_of(nod):
			continue
		if not _ialah_mayat_galaxy(nod):
			continue
		if bool(nod.get_meta("dari_server", false)):
			continue
		if _pastikan_id_mayat(nod) != id_mayat:
			continue
		if _mayat_telah_luput(nod as Node2D):
			return null
		return nod as Node2D
	return null

## Reset sentuhan mayat pemain bila dia bergerak jauh dari mayat, supaya
## menyentuh semula memberi ketukan pertama serta-merta macam singleplayer.
func _reset_mayat_jika_jauh(id: int) -> void:
	if not _klien.has(id):
		return
	var klien: Dictionary = _klien[id]
	var id_mayat := int(klien.get("mayat_id", 0))
	if id_mayat <= 0:
		return
	var mayat := _cari_mayat_server(id_mayat)
	if mayat == null:
		klien["mayat_id"] = 0
		klien["mayat_masa"] = 0.0
		return
	var pos: Vector2 = klien.get("pos", Vector2.ZERO)
	if pos.distance_to(mayat.global_position) > JARAK_HARVEST_MAYAT:
		klien["mayat_id"] = 0
		klien["mayat_masa"] = 0.0

## Klien minta harvest mayat GalaxyFish. Server semak jarak, masa antara
## ketukan, baki harvest dan status pemain ikut logik singleplayer
## (MayatMob). Setiap ketukan sah tolak baki, siar kesan ketuk, pilih drop
## ikut DropComponent dan simpan dalam inventori pemain.
func _lombong_mayat(id_klien: int, id_mayat: int) -> void:
	if not _klien.has(id_klien) or id_mayat <= 0:
		return
	var klien: Dictionary = _klien[id_klien]
	if not bool(klien.get("siap", false)):
		return
	var email := _email_klien(id_klien)
	if email == "":
		return
	if not bool(klien.get("pos_dihantar", false)):
		return
	if bool(klien.get("dalam_kapal", false)):
		return
	var vital: Dictionary = _vital_email(email)
	if bool(vital.get("mati", false)):
		return
	var mayat := _cari_mayat_server(id_mayat)
	if mayat == null:
		return
	var pos: Vector2 = klien.get("pos", Vector2.ZERO)
	if pos.distance_to(mayat.global_position) > JARAK_HARVEST_MAYAT:
		return
	var sekarang := Time.get_ticks_msec() / 1000.0
	var sela := 1.0
	if mayat.get("sela_harvest") != null:
		sela = float(mayat.get("sela_harvest"))
	if int(klien.get("mayat_id", 0)) == id_mayat:
		var masa_lepas := sekarang - float(klien.get("mayat_masa", 0.0))
		if masa_lepas < sela:
			return
	var baki_sebelum := 0
	if mayat.has_method("baki_harvest"):
		baki_sebelum = int(mayat.call("baki_harvest"))
	elif mayat.get("jumlah_harvest") != null:
		baki_sebelum = int(mayat.get("jumlah_harvest"))
	if baki_sebelum <= 0:
		return
	var drop := _pilih_drop_server(mayat)
	if not mayat.has_method("harvest_server"):
		return
	mayat.call("harvest_server")
	klien["mayat_id"] = id_mayat
	klien["mayat_masa"] = sekarang
	var baki_baru := maxi(baki_sebelum - 1, 0)
	if mayat.has_method("baki_harvest"):
		baki_baru = int(mayat.call("baki_harvest"))
	var pos_mayat: Vector2 = mayat.global_position
	_siar_kesan({
		"type": "kesan", "kesan": "mayat_harvest",
		"id": id_mayat, "baki": baki_baru,
		"x": pos_mayat.x, "y": pos_mayat.y,
		"oleh": id_klien, "sela_harvest": sela,
	})
	if drop.is_empty():
		return
	_inventori_tambah(email, drop, 1)
	_hantar_inventori(id_klien)
	_hantar(id_klien, {
		"type": "drop", "item": drop, "jumlah": 1, "id": id_mayat,
		"x": pos_mayat.x, "y": pos_mayat.y,
	})

## Pilih satu item drop daripada DropComponent objek (jadual peratus sama
## seperti klien). Pulangkan {} bila objek tiada drop atau senarai kosong.
func _pilih_drop_server(objek: Node) -> Dictionary:
	var komponen := objek.find_child("DropComponent", true, false)
	if komponen == null:
		return {}
	# Klien perlukan laluan ikon PNG yang sah, bukan objek tekstur (tidak
	# dapat dihantar dalam JSON). Ikon hanya diambil dari scene item sendiri.
	# (lihat _data_drop_server di bawah)
	var senarai = komponen.get("drop_scenes")
	if senarai == null or typeof(senarai) != TYPE_ARRAY or senarai.is_empty():
		return {}
	var peratus = komponen.get("drop_percentages")
	var jumlah: float = 0.0
	for i in senarai.size():
		jumlah += float(peratus[i]) if peratus != null and i < peratus.size() else 10.0
	var baling: float = randf() * jumlah
	var jalan: float = 0.0
	var pilih: PackedScene = null
	for i in senarai.size():
		jalan += float(peratus[i]) if peratus != null and i < peratus.size() else 10.0
		if baling <= jalan:
			pilih = senarai[i]
			break
	if pilih == null:
		pilih = senarai[0]
	if pilih == null:
		return {}
	var barang = pilih.instantiate()
	if barang == null:
		return {}
	var data := _data_drop_server(barang, pilih.resource_path)
	barang.free()
	if data["id"] == "" or data["id"] == "<null>":
		return {}
	return data

func _data_drop_server(barang: Node, laluan_scene: String) -> Dictionary:
	var ikon_tex = barang.get("ikon_barang")
	var ikon_path := ""
	if ikon_tex is Texture2D:
		var rp: String = (ikon_tex as Texture2D).resource_path
		if rp.begins_with("res://") and ResourceLoader.exists(rp):
			ikon_path = rp
	if ikon_path == "":
		# Simpan sumber ikon: nama fail PNG/tekstur dalam scene item.
		return {
			"id": str(barang.get("id_barang")),
			"nama": str(barang.get("nama_barang")),
			"ikon_path": "",
			"scene_path": laluan_scene,
		}
	return {
		"id": str(barang.get("id_barang")),
		"nama": str(barang.get("nama_barang")),
		"ikon_path": ikon_path,
		"scene_path": laluan_scene,
	}

## Simpan lokasi terakhir semua pemain ke fail (ikut email).
func _muat_lokasi() -> void:
	_lokasi_klien.clear()
	if not FileAccess.file_exists(FAIL_LOKASI):
		return
	var f := FileAccess.open(FAIL_LOKASI, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return
	for kunci in data.keys():
		var v = data[kunci]
		if typeof(v) == TYPE_DICTIONARY:
			_lokasi_klien[str(kunci)] = {
				"x": float(v.get("x", 0.0)),
				"y": float(v.get("y", 0.0)),
				"state": "angkasa" if str(v.get("state", "base")) == "angkasa" else "base",
			}
	print("[Server] %d lokasi pemain dimuatkan" % _lokasi_klien.size())

## Salin lokasi semasa satu klien ke rekod ikut email (sebelum klien dibuang).
func _simpan_lokasi_klien(id: int) -> void:
	if not _klien.has(id):
		return
	var klien: Dictionary = _klien[id]
	var email := str(klien.get("email", ""))
	if email == "" or not SkripNetwork.email_sah(email):
		return
	if not klien["pos_dihantar"]:
		return
	var p: Vector2 = klien["lokasi"]
	_lokasi_klien[email] = {"x": p.x, "y": p.y, "state": str(klien["state"])}
	_kotor = true

func _simpan_lokasi() -> void:
	_kotor = false
	# Simpan lokasi semasa klien yang masih bersambung (ikut email).
	for id in _klien.keys():
		var klien: Dictionary = _klien[id]
		var email := str(klien.get("email", ""))
		if email == "" or not SkripNetwork.email_sah(email) or not klien["pos_dihantar"]:
			continue
		var p: Vector2 = klien["lokasi"]
		_lokasi_klien[email] = {"x": p.x, "y": p.y, "state": str(klien["state"])}
	var data := {}
	for email in _lokasi_klien.keys():
		data[email] = _lokasi_klien[email]
	var f := FileAccess.open(FAIL_LOKASI, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()

## Nilai boleh jadi null bila properti tiada pada nod; anggap false.
func _benar(nilai) -> bool:
	if nilai == null:
		return false
	return bool(nilai)

## Semua musuh hidup yang dimiliki server: husk, boss dan lebah biome.
func _senarai_musuh() -> Array:
	var senarai: Array = []
	if _dunia == null or not is_instance_valid(_dunia):
		return senarai
	for nod in _dunia.find_children("*", "", true, false):
		if not (nod is Node2D) or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if not (nod.is_in_group("enemy") or nod.is_in_group("Lebah")):
			continue
		var jenis := _jenis_musuh(nod)
		# Ikan Galaxy yang sedang mati kekal dalam snapshot sehingga animasi
		# mati habis supaya semua klien main animasi yang sama. Mob lain kekal
		# seperti sebelum ini (dibuang sebaik sedang mati).
		if (_benar(nod.get("sedang_mati")) or _benar(nod.get("is_dying"))) and jenis != "fish":
			continue
		var hp_nilai = nod.get("hp")
		if hp_nilai == null:
			var hc := nod.get_node_or_null("HealthComponent")
			if hc != null:
				hp_nilai = hc.get("hp")
		if hp_nilai == null:
			continue
		if not nod.has_meta("id_net"):
			nod.set_meta("id_net", _id_musuh)
			_id_musuh += 1
		var n: Node2D = nod
		senarai.append({
			"id": int(nod.get_meta("id_net")),
			"jenis": jenis,
			"x": n.global_position.x,
			"y": n.global_position.y,
			"rot": n.global_rotation,
			"hp": int(hp_nilai),
		})
	return senarai

## Jenis mob yang dihantar ke klien. Ikut scene sebenar mob (sama macam
## single player): fish (GalaxyFish), piranha, putter, husk, raider, boss,
## atau lebah:<laluan scene>. Klien memuat scene daripada nama jenis ini.
func _jenis_musuh(nod: Node) -> String:
	if nod.is_in_group("Lebah"):
		var laluan_lebah: String = str(nod.scene_file_path)
		if laluan_lebah != "":
			return "lebah:" + laluan_lebah
		return "lebah"
	var laluan: String = str(nod.scene_file_path)
	if laluan.contains("Piranha"):
		return "piranha"
	if laluan.contains("PutterFish"):
		return "putter"
	if laluan.contains("GalaxyFish"):
		return "fish"
	if laluan.contains("AquaHuskMiniBoss"):
		return "boss"
	var skrip = nod.get_script()
	if skrip != null and str(skrip.resource_path).contains("AquaHuskMiniBoss"):
		return "boss"
	if nod.is_in_group("Raider") or str(nod.get("mod_penyerang")) == "true" or laluan.contains("HuskLurkerRaider"):
		return "raider"
	return "husk"

func _hantar_musuh() -> void:
	var data := {"type": "musuh", "musuh": _senarai_musuh()}
	for id in _klien.keys():
		if _klien[id]["siap"]:
			_hantar(id, data)

## Siar satu mesej kesan kepada semua klien yang sudah siap.
func _siar_kesan(data: Dictionary) -> void:
	for id in _klien.keys():
		if _klien[id]["siap"]:
			_hantar(id, data)

## Ikan Galaxy yang mula mati: siar peristiwa mula mati sekali kepada semua
## klien dengan posisi, rotasi dan arah renang terakhir yang sama dengan
## animasi server. Server sendiri terus jalankan play_death_sequence().
func _kemas_kini_ikan_mati() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	for nod in get_tree().get_nodes_in_group("enemy"):
		if not (nod is Node2D) or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if nod != _dunia and not _dunia.is_ancestor_of(nod):
			continue
		if _jenis_musuh(nod) != "fish":
			continue
		if not _benar(nod.get("is_dying")):
			continue
		if nod.has_meta("mati_event_dihantar"):
			continue
		nod.set_meta("mati_event_dihantar", true)
		if not nod.has_meta("id_net"):
			nod.set_meta("id_net", _id_musuh)
			_id_musuh += 1
		var id := int(nod.get_meta("id_net"))
		var pos: Vector2 = nod.global_position
		var rot: float = nod.global_rotation
		var arah := Vector2.RIGHT
		var anim = nod.get_meta("mati_anim", {})
		if typeof(anim) == TYPE_DICTIONARY:
			if anim.has("pos_awal"):
				pos = anim["pos_awal"]
			if anim.has("rot_awal"):
				rot = float(anim["rot_awal"])
			if anim.has("arah") and anim["arah"] is Vector2:
				arah = anim["arah"]
		var max_hp := 5
		var hc := nod.get_node_or_null("HealthComponent")
		if hc != null and "max_hp" in hc:
			max_hp = int(hc.get("max_hp"))
		_siar_kesan({
			"type": "kesan", "kesan": "ikan_mati_mula",
			"id": id, "x": pos.x, "y": pos.y, "rot": rot,
			"arah_x": arah.x, "arah_y": arah.y, "max_hp": max_hp,
		})

func _ialah_mayat_galaxy(nod: Node) -> bool:
	return str(nod.scene_file_path).contains("MayatGalaxyFish")

func _pastikan_id_mayat(nod: Node2D) -> int:
	if not nod.has_meta("id_mayat"):
		nod.set_meta("id_mayat", _id_mayat)
		_id_mayat += 1
		nod.set_meta("milik_server", true)
	if not nod.has_meta("masa_mula_server"):
		nod.set_meta("masa_mula_server", Time.get_ticks_msec() / 1000.0)
	return int(nod.get_meta("id_mayat"))

func _mayat_telah_luput(nod: Node2D) -> bool:
	var mula := float(nod.get_meta("masa_mula_server", Time.get_ticks_msec() / 1000.0))
	return Time.get_ticks_msec() / 1000.0 - mula >= MASA_LUPA_MAYAT

## Mayat GalaxyFish yang dimiliki server dan masih ada di dunia (untuk klien
## yang join lewat atau reconnect).
func _senarai_mayat_server() -> Array:
	var senarai: Array = []
	if _dunia == null or not is_instance_valid(_dunia):
		return senarai
	for nod in get_tree().get_nodes_in_group("Mayat"):
		if not (nod is Node2D) or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if nod != _dunia and not _dunia.is_ancestor_of(nod):
			continue
		if not _ialah_mayat_galaxy(nod):
			continue
		var n2: Node2D = nod
		var id := _pastikan_id_mayat(n2)
		if _mayat_telah_luput(n2):
			continue
		var pos: Vector2 = n2.get_meta("posisi_asas", n2.global_position)
		var rot: float = float(n2.get_meta("rotasi_asas", n2.global_rotation))
		var baki := 0
		if n2.has_method("baki_harvest"):
			baki = int(n2.call("baki_harvest"))
		elif n2.get("jumlah_harvest") != null:
			baki = int(n2.get("jumlah_harvest"))
		var sela := 1.0
		if n2.get("sela_harvest") != null:
			sela = float(n2.get("sela_harvest"))
		senarai.append({
			"id": id, "x": pos.x, "y": pos.y, "rot": rot,
			"jumlah_harvest": int(n2.get("jumlah_harvest")) if n2.get("jumlah_harvest") != null else 0,
			"baki": baki, "sela_harvest": sela,
		})
	return senarai

## Siar mayat baharu yang sudah muncul di server kepada semua klien.
func _kemas_kini_mayat_server() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	for nod in get_tree().get_nodes_in_group("Mayat"):
		if not (nod is Node2D) or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if nod != _dunia and not _dunia.is_ancestor_of(nod):
			continue
		if not _ialah_mayat_galaxy(nod):
			continue
		var n2: Node2D = nod
		var id := _pastikan_id_mayat(n2)
		if _mayat_diumumkan.has(id):
			continue
		_mayat_diumumkan[id] = true
		var pos: Vector2 = n2.get_meta("posisi_asas", n2.global_position)
		var rot: float = float(n2.get_meta("rotasi_asas", n2.global_rotation))
		var baki := 0
		if n2.has_method("baki_harvest"):
			baki = int(n2.call("baki_harvest"))
		elif n2.get("jumlah_harvest") != null:
			baki = int(n2.get("jumlah_harvest"))
		var sela := 1.0
		if n2.get("sela_harvest") != null:
			sela = float(n2.get("sela_harvest"))
		_siar_kesan({
			"type": "kesan", "kesan": "mayat_muncul",
			"id": id, "x": pos.x, "y": pos.y, "rot": rot,
			"jumlah_harvest": int(n2.get("jumlah_harvest")) if n2.get("jumlah_harvest") != null else 0,
			"baki": baki, "sela_harvest": sela,
		})

## Buang mayat GalaxyFish yang sudah 5 minit muncul. Timer dikira daripada
## `masa_mula_server` dan tidak reset bila mayat di-harvest atau disentuh.
func _kemas_kini_luput_mayat() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	for nod in get_tree().get_nodes_in_group("Mayat"):
		if not (nod is Node2D) or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if nod != _dunia and not _dunia.is_ancestor_of(nod):
			continue
		if not _ialah_mayat_galaxy(nod):
			continue
		var n2: Node2D = nod
		var id := _pastikan_id_mayat(n2)
		if not _mayat_telah_luput(n2):
			continue
		var pos: Vector2 = n2.get_meta("posisi_asas", n2.global_position)
		_siar_kesan({
			"type": "kesan", "kesan": "mayat_luput",
			"id": id, "x": pos.x, "y": pos.y,
		})
		_mayat_diumumkan.erase(id)
		n2.queue_free()

# ==========================================================
# DRONE (server-authoritative)
# ==========================================================
# Index ikut DroneDeployer: 0=Light,1=Medium,2=Heavy.
# Nilai (cooldown, kos tenaga, jarak, damage) dibaca daripada scene dron dan
# peluru sebenar yang sama dengan single player.
const DRONE_SCENES := [
	"res://scene/WeaponAttachment/Drone/DroneRingan.tscn",
	"res://scene/WeaponAttachment/Drone/DroneSederhana.tscn",
	"res://scene/WeaponAttachment/Drone/DroneBerat.tscn",
]
const DRONE_ITEM_IDS := ["drone_ringan", "drone_sederhana", "drone_berat"]
## Jarak sentuh peluru dron dengan badan ikan (sama seperti peluru Area2D).
const JARAK_HIT_DRON := 12.0
var _drone_cache: Dictionary = {}
var _drone_peluru: Array = []
var _id_peluru_dron := 1

func _drone_data(index: int) -> Dictionary:
	if index < 0 or index >= DRONE_SCENES.size():
		return {}
	if _drone_cache.has(index):
		return _drone_cache[index]
	var packed := load(DRONE_SCENES[index]) as PackedScene
	if packed == null:
		return {}
	var dron = packed.instantiate()
	if dron == null:
		return {}
	var hasil := {
		"id_item": DRONE_ITEM_IDS[index],
		"cooldown": float(dron.get("shoot_cooldown")),
		"kos_tenaga": float(dron.get("kos_tenaga_tembakan")),
		"jarak": float(dron.get("detection_range")),
		"damage": 10.0,
		"speed": 600.0,
	}
	var peluru_packed = dron.get("bullet_scene") as PackedScene
	if peluru_packed != null:
		var peluru = peluru_packed.instantiate()
		if peluru != null:
			if "damage" in peluru:
				hasil["damage"] = float(peluru.damage)
			if "speed" in peluru:
				hasil["speed"] = float(peluru.speed)
			peluru.free()
	dron.free()
	_drone_cache[index] = hasil
	return hasil

func _hantar_drone_state(id_pemain: int, index: int) -> void:
	var data := {"type": "drone_state", "id": str(id_pemain), "index": index}
	for id_lain in _klien.keys():
		if _klien[id_lain]["siap"]:
			_hantar(id_lain, data)

func _hantar_semua_drone_state(id_penerima: int) -> void:
	for id_lain in _klien.keys():
		if not _klien[id_lain]["siap"]:
			continue
		var idx := int(_klien[id_lain].get("drone", -1))
		if idx < 0:
			continue
		_hantar(id_penerima, {"type": "drone_state", "id": str(id_lain), "index": idx})

func _drone_toggle(id: int, index: int) -> void:
	if not _klien.has(id):
		return
	var klien: Dictionary = _klien[id]
	# Toggle off bila index sama atau -1.
	if index < 0 or int(klien.get("drone", -1)) == index:
		klien["drone"] = -1
		_hantar_drone_state(id, -1)
		return
	var d := _drone_data(index)
	if d.is_empty():
		_hantar(id, {"type": "ralat", "mesej": "Drone tidak sah"})
		return
	# Sahkan item dron ada dalam beg (sama seperti DroneDeployer).
	var email := _email_klien(id)
	if email == "" or _inventori_bilangan(email, str(d["id_item"])) <= 0:
		_hantar(id, {"type": "ralat", "mesej": "Dron belum dibuat"})
		_hantar_drone_state(id, -1)
		return
	# Tidak boleh aktif semasa pemain mati.
	var v := _vital_email(email)
	if bool(v.get("mati", false)):
		_hantar_drone_state(id, -1)
		return
	klien["drone"] = index
	_hantar_drone_state(id, index)

## Nod mob hidup yang dimiliki server. Tapisan kumpulan penting kerana
## meteorit juga menyimpan meta "id_net" (ruang id berasingan); tanpa tapisan
## carian id boleh memulangkan meteorit, bukan musuh.
func _nod_musuh_hidup(nod) -> bool:
	if not is_instance_valid(nod) or nod.is_queued_for_deletion():
		return false
	if not (nod is Node2D):
		return false
	if not (nod.is_in_group("enemy") or nod.is_in_group("Lebah")):
		return false
	if _benar(nod.get("sedang_mati")) or _benar(nod.get("is_dying")):
		return false
	return true

func _cari_musuh_node(id_musuh: int) -> Node:
	if _dunia == null or not is_instance_valid(_dunia) or id_musuh <= 0:
		return null
	for nod in _dunia.find_children("*", "", true, false):
		if not _nod_musuh_hidup(nod):
			continue
		if int(nod.get_meta("id_net", 0)) == id_musuh:
			return nod
	return null

func _drone_line_of_sight(jarak_asal: Vector2, musuh: Node2D) -> bool:
	if _dunia == null or not is_instance_valid(_dunia):
		return false
	var space: PhysicsDirectSpaceState2D = _dunia.get_world_2d().direct_space_state
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(jarak_asal, musuh.global_position)
	q.collision_mask = 2 | 8 | 1
	q.collide_with_bodies = true
	q.collide_with_areas = false
	var hasil: Dictionary = space.intersect_ray(q)
	if hasil.is_empty():
		return true
	var collider = hasil.get("collider", null)
	if collider == musuh:
		return true
	if collider is Node and musuh.is_ancestor_of(collider):
		return true
	return false

func _drone_shot(id: int, data: Dictionary) -> void:
	if not _klien.has(id):
		return
	var klien: Dictionary = _klien[id]
	var index := int(klien.get("drone", -1))
	var d := _drone_data(index)
	if d.is_empty():
		return
	var email := _email_klien(id)
	if email == "":
		return
	var v := _vital_email(email)
	if bool(v.get("mati", false)):
		return
	# Cooldown server (sama seperti Drone.gd shoot_cooldown).
	var kini := Time.get_ticks_msec() / 1000.0
	var sedia := float(klien.get("drone_cooldown", 0.0))
	if kini < sedia:
		return
	var id_musuh := int(data.get("id_musuh", data.get("id", 0)))
	var musuh := _cari_musuh_node(id_musuh)
	if musuh == null or not (musuh is Node2D):
		return
	var musuh2d := musuh as Node2D
	var pos_pemain: Vector2 = klien.get("pos", Vector2.ZERO)
	if pos_pemain.distance_to(musuh2d.global_position) > float(d["jarak"]):
		return
	# Tenaga server (sama seperti guna_tembakan).
	if float(v.get("tenaga", 0.0)) < float(d["kos_tenaga"]):
		return
	if not _drone_line_of_sight(pos_pemain, musuh2d):
		return
	# Lulus: set cooldown dan mula peluru yang disimulasikan server.
	# HP TIDAK diturunkan sekarang; ia diturunkan bila peluru sampai ke ikan.
	klien["drone_cooldown"] = kini + float(d["cooldown"])
	var pos_dron := Vector2(float(data.get("dx", pos_pemain.x)), float(data.get("dy", pos_pemain.y)))
	var arah := musuh2d.global_position - pos_dron
	if arah.length() <= 0.001:
		arah = Vector2.RIGHT
	arah = arah.normalized()
	var pid := _id_peluru_dron
	_id_peluru_dron += 1
	_drone_peluru.append({
		"pid": pid, "owner": str(id), "musuh": id_musuh, "index": index,
		"pos": pos_dron, "mula": pos_dron, "speed": float(d.get("speed", 600.0)),
		"max_range": float(d["jarak"]), "jarak": 0.0,
		"damage": float(d["damage"]), "arah": arah,
	})
	# Siar peluru visual permulaan ke semua klien pada masa yang sama.
	var tembak := {
		"type": "kesan", "kesan": "drone_shot",
		"pid": pid, "owner": str(id), "musuh": id_musuh,
		"dx": pos_dron.x, "dy": pos_dron.y,
		"mx": musuh2d.global_position.x, "my": musuh2d.global_position.y,
		"index": index, "speed": float(d.get("speed", 600.0)),
		"range": float(d["jarak"]),
	}
	for id_lain in _klien.keys():
		if _klien[id_lain]["siap"]:
			_hantar(id_lain, tembak)

func _hantar_drone_peluru_pos(p: Dictionary) -> void:
	var pos: Vector2 = p["pos"]
	var mesej := {"type": "kesan", "kesan": "drone_peluru", "pid": int(p["pid"]), "x": pos.x, "y": pos.y}
	for id_lain in _klien.keys():
		if _klien[id_lain]["siap"]:
			_hantar(id_lain, mesej)

func _hantar_drone_luput(p: Dictionary) -> void:
	var mesej := {"type": "kesan", "kesan": "drone_luput", "pid": int(p["pid"])}
	for id_lain in _klien.keys():
		if _klien[id_lain]["siap"]:
			_hantar(id_lain, mesej)

func _tick_drone_peluru(delta: float) -> void:
	if _drone_peluru.is_empty():
		return
	var i := 0
	while i < _drone_peluru.size():
		var p: Dictionary = _drone_peluru[i]
		var musuh := _cari_musuh_node(int(p["musuh"]))
		if musuh == null or not (musuh is Node2D):
			_hantar_drone_luput(p)
			_drone_peluru.remove_at(i)
			continue
		var musuh2d := musuh as Node2D
		var pos: Vector2 = p["pos"]
		var ke: Vector2 = musuh2d.global_position - pos
		var langkah := float(p["speed"]) * delta
		var jarak_ke := ke.length()
		if jarak_ke <= langkah + JARAK_HIT_DRON:
			p["pos"] = musuh2d.global_position
			_hantar_drone_peluru_pos(p)
			_drone_peluru_hit(p, musuh2d)
			_drone_peluru.remove_at(i)
			continue
		var gerak := minf(langkah, jarak_ke)
		if jarak_ke > 0.001:
			p["pos"] = pos + (ke / jarak_ke) * gerak
		else:
			var arah_simpan: Vector2 = p.get("arah", Vector2.RIGHT)
			p["pos"] = pos + arah_simpan * gerak
		p["jarak"] = float(p["jarak"]) + gerak
		if float(p["jarak"]) >= float(p["max_range"]):
			_hantar_drone_peluru_pos(p)
			_hantar_drone_luput(p)
			_drone_peluru.remove_at(i)
			continue
		_hantar_drone_peluru_pos(p)
		i += 1

func _drone_peluru_hit(p: Dictionary, musuh: Node2D) -> void:
	var damage := float(p["damage"])
	if musuh.has_method("take_damage"):
		musuh.call("take_damage", damage)
	elif musuh.get_node_or_null("HealthComponent") != null:
		var hc: Node = musuh.get_node("HealthComponent")
		if hc.has_method("take_damage"):
			hc.call("take_damage", damage)
	var sumber_hp: Node = musuh
	if not ("hp" in musuh) and musuh.get_node_or_null("HealthComponent") != null:
		sumber_hp = musuh.get_node("HealthComponent")
	var hp_sekarang: int = int(sumber_hp.get("hp")) if ("hp" in sumber_hp) else 0
	var hp_maks: int = int(sumber_hp.get("max_hp")) if ("max_hp" in sumber_hp) else 0
	var pos := musuh.global_position
	var kesan := {
		"type": "kesan", "kesan": "drone_hit",
		"pid": int(p["pid"]), "owner": str(p["owner"]), "musuh": int(p["musuh"]),
		"x": pos.x, "y": pos.y, "mx": pos.x, "my": pos.y,
		"index": int(p["index"]), "damage": damage,
		"hp": hp_sekarang, "max_hp": hp_maks,
	}
	for id_lain in _klien.keys():
		if _klien[id_lain]["siap"]:
			_hantar(id_lain, kesan)

## Klien menembak musuh: server yang tentukan HP dan kematian.
func _lombong_musuh(id_klien: int, id_musuh: int, damage: float = 1.0) -> void:
	if _dunia == null or not is_instance_valid(_dunia) or id_musuh <= 0:
		return
	damage = clampf(damage, 0.0, 20.0)
	if damage <= 0.0:
		damage = 1.0
	for nod in _dunia.find_children("*", "", true, false):
		if not _nod_musuh_hidup(nod):
			continue
		if int(nod.get_meta("id_net", 0)) != id_musuh:
			continue
		if nod.has_method("take_damage"):
			nod.call("take_damage", damage)
		elif nod.get_node_or_null("HealthComponent") != null:
			nod.get_node("HealthComponent").call("take_damage", damage)
		# Siar kesan lombong kepada klien lain supaya bunyi ketukan didengar.
		var kesan := {"type": "kesan", "kesan": "lombong", "musuh": id_musuh}
		for id_lain in _klien.keys():
			if id_lain == id_klien:
				continue
			if _klien[id_lain]["siap"]:
				_hantar(id_lain, kesan)
		return

## Buang klien: simpan lokasi/vital, tutup soket, keluarkan dari senarai,
## siar world baharu supaya tidak kekal dalam snapshot.
func _buang_klien(id: int, sebab: String = "") -> void:
	if not _klien.has(id):
		return
	if sebab != "":
		print("[Server] Buang klien id=%d (%s)" % [id, sebab])
	_simpan_lokasi_klien(id)
	_simpan_vital_klien(id)
	var ws: WebSocketPeer = _klien[id]["ws"]
	if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify({"type": "sesi_ditendang", "mesej": sebab}))
		_klien_tutup.append({"ws": ws, "masa": Time.get_ticks_msec(), "tutup_pada": Time.get_ticks_msec() + 100, "ditutup": false, "sebab": sebab if sebab != "" else "Disconnect"})
	elif ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		ws.close(4001, sebab if sebab != "" else "Disconnect")
		_klien_tutup.append({"ws": ws, "masa": Time.get_ticks_msec(), "tutup_pada": Time.get_ticks_msec(), "ditutup": true, "sebab": sebab})
	_klien.erase(id)
	_hantar_world()
	if _kotor:
		_simpan_lokasi()
	if _vital_kotor:
		_simpan_vital()
	_simpan_smelter_pemain()
	_simpan_fabricator_pemain()
	_simpan_kitchen_pemain()

## Email klien yang sah, atau "" bila belum join / email tidak sah.
func _email_klien(id: int) -> String:
	if not _klien.has(id):
		return ""
	var email := str(_klien[id].get("email", ""))
	if email == "" or not SkripNetwork.email_sah(email):
		return ""
	return email

func _inventori_bilangan(email: String, id_item: String) -> int:
	var total := 0
	for e in _konteks_inventori_email(email):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			total += int(e.get("kuantiti", 0))
	return total

func _konteks_inventori_email(email: String) -> Array:
	if _inventori_klien.has(email) and typeof(_inventori_klien[email]) == TYPE_ARRAY:
		return (_inventori_klien[email] as Array).duplicate(true)
	return []

## Server tambah item ke inventori pemilik email (hanya dari drop yang lulus).
func _inventori_tambah(email: String, item: Dictionary, jumlah: int = 1) -> void:
	if jumlah <= 0:
		return
	var senarai: Array = _konteks_inventori_email(email)
	var id_item := str(item.get("id", ""))
	if id_item == "" or id_item == "<null>":
		return
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			e["kuantiti"] = int(e.get("kuantiti", 1)) + jumlah
			if str(item.get("nama", "")) != "" and str(item.get("nama", "")) != id_item:
				e["nama"] = str(item.get("nama", ""))
			if str(item.get("ikon_path", "")) != "" and str(e.get("ikon_path", "")) == "":
				e["ikon_path"] = str(item.get("ikon_path", ""))
			if str(item.get("scene_path", "")) != "" and str(e.get("scene_path", "")) == "":
				e["scene_path"] = str(item.get("scene_path", ""))
			_inventori_klien[email] = senarai
			_inventori_kotor = true
			_simpan_inventori()
			return
	senarai.append({
		"id": id_item,
		"nama": str(item.get("nama", "Item")),
		"ikon_path": str(item.get("ikon_path", "")),
		"scene_path": str(item.get("scene_path", "")),
		"kuantiti": jumlah,
	})
	_inventori_klien[email] = senarai
	_inventori_kotor = true
	_simpan_inventori()

## Hantar inventori semasa (server-authoritative) kepada klien pemilik.
func _hantar_inventori(id: int) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	_hantar(id, {"type": "inventori", "items": _konteks_inventori_email(email)})

## Klien minta buang item (cth buang 1). Server semak stok dahulu.
func _inventori_buang(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var id_item := str(data.get("id", ""))
	var jumlah := int(data.get("jumlah", 1))
	if id_item == "" or jumlah <= 0:
		_hantar_inventori(id)
		return
	var senarai: Array = _konteks_inventori_email(email)
	for i in senarai.size():
		var e = senarai[i]
		if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != id_item:
			continue
		var ada := int(e.get("kuantiti", 0))
		if ada < jumlah:
			_hantar_inventori(id)
			return
		e["kuantiti"] = ada - jumlah
		if int(e["kuantiti"]) <= 0:
			senarai.remove_at(i)
		_inventori_klien[email] = senarai
		_inventori_kotor = true
		_simpan_inventori()
		_hantar_inventori(id)
		return
	_hantar_inventori(id)

## Klien minta pindah item antara beg dan kapal: {id, jumlah, arah}.
## Arah "ke_kapal" tolak dari beg jika stok cukup. Arah "ke_beg" hanya jika
## ada sumber stok di kapal; klien tidak hantar inventori kapal penuh, jadi
## server tolak (dan hantar inventori semula) jika tiada bukti stok.
func _inventori_pindah(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var id_item := str(data.get("id", ""))
	var jumlah := int(data.get("jumlah", 1))
	var arah := str(data.get("arah", ""))
	if id_item == "" or jumlah <= 0 or not (arah == "ke_kapal" or arah == "ke_beg"):
		_hantar_inventori(id)
		return
	var senarai: Array = _konteks_inventori_email(email)
	if arah == "ke_kapal":
		for i in senarai.size():
			var e = senarai[i]
			if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != id_item:
				continue
			var ada := int(e.get("kuantiti", 0))
			if ada < jumlah:
				_hantar_inventori(id)
				return
			e["kuantiti"] = ada - jumlah
			if int(e["kuantiti"]) <= 0:
				senarai.remove_at(i)
			_inventori_klien[email] = senarai
			_inventori_kotor = true
			_simpan_inventori()
			_hantar_inventori(id)
			return
	# ke_beg (atau tiada stok): tolak dan pulangkan inventori baharu.
	_hantar_inventori(id)

## Simpan inventori ke fail (ikut email).
func _simpan_inventori() -> void:
	_inventori_kotor = false
	var data := {}
	for email in _inventori_klien.keys():
		data[email] = _inventori_klien[email]
	var f := FileAccess.open(FAIL_INVENTORI, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()

func _muat_inventori() -> void:
	_inventori_klien.clear()
	if not FileAccess.file_exists(FAIL_INVENTORI):
		return
	var f := FileAccess.open(FAIL_INVENTORI, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return
	for kunci in data.keys():
		var email := str(kunci)
		var v = data[kunci]
		if not SkripNetwork.email_sah(email) or typeof(v) != TYPE_ARRAY:
			continue
		var senarai: Array = []
		for e in v:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var id_item := str(e.get("id", ""))
			var kuantiti := int(e.get("kuantiti", 0))
			if id_item == "" or id_item == "<null>" or kuantiti <= 0:
				continue
			senarai.append({
				"id": id_item,
				"nama": str(e.get("nama", "Item")),
				"ikon_path": str(e.get("ikon_path", "")),
				"scene_path": str(e.get("scene_path", "")),
				"kuantiti": kuantiti,
			})
		_inventori_klien[email] = senarai
	print("[Server] %d inventori pemain dimuatkan" % _inventori_klien.size())

# ==========================================================
# SMELTER BASE DIKONGSI (server-authoritative)
# ==========================================================
# Peraturan sama seperti single player (smelter_actual.gd): 1 unit siap
# selepas MASA_LEBUR = 3.0 s; semua bahan untuk batch diambil sekali gus dari
# inventori pemain yang mula craft; unit yang sedang dilebur tetap disiapkan
# walaupun Cancel ditekan; ambil output menambah item ke inventori pengambil.
const MASA_LEBUR_FABRICATOR := 3.0
const MASA_LEBUR_FABRICATOR_KADAR := 2.0
const MASA_LEBUR_SMELTER := 3.0
const MASA_LEBUR_SMELTER_KADAR := 2.0
const SAIZ_SLOT_SMELTER := 10
const FABRICATOR_RESIPI: Array = [
	{
		"nama": "Light Drone",
		"bahan": [
			{"id": "item_0001", "nama": "Basic Iron Ore", "kuantiti": 5, "ikon": "", "scene_path": ""},
		],
		"keluaran": [
			{"id": "drone_ringan", "nama": "Light Drone", "kuantiti": 1, "ikon": "res://scene/WeaponAttachment/Drone/Image_836.png", "scene_path": "res://scene/WeaponAttachment/Drone/item/DroneRinganItem.tscn"},
		],
	},
	{
		"nama": "Medium Drone",
		"bahan": [
			{"id": "item_0001", "nama": "Basic Iron Ore", "kuantiti": 8, "ikon": "", "scene_path": ""},
			{"id": "item_0003", "nama": "Raw Silica", "kuantiti": 3, "ikon": "", "scene_path": ""},
		],
		"keluaran": [
			{"id": "drone_sederhana", "nama": "Medium Drone", "kuantiti": 1, "ikon": "res://scene/WeaponAttachment/Drone/Image_836.png", "scene_path": "res://scene/WeaponAttachment/Drone/item/DroneSederhanaItem.tscn"},
		],
	},
	{
		"nama": "Heavy Drone",
		"bahan": [
			{"id": "item_0001", "nama": "Basic Iron Ore", "kuantiti": 12, "ikon": "", "scene_path": ""},
			{"id": "item_0003", "nama": "Raw Silica", "kuantiti": 5, "ikon": "", "scene_path": ""},
		],
		"keluaran": [
			{"id": "drone_berat", "nama": "Heavy Drone", "kuantiti": 1, "ikon": "res://scene/WeaponAttachment/Drone/Image_836.png", "scene_path": "res://scene/WeaponAttachment/Drone/item/DroneBeratItem.tscn"},
		],
	},
	{
		"nama": "Magnetic Shield",
		"bahan": [
			{"id": "item_0007", "nama": "Cosmic Scale", "kuantiti": 1, "ikon": "", "scene_path": ""},
			{"id": "item_0009", "nama": "Steel", "kuantiti": 2, "ikon": "", "scene_path": ""},
		],
		"keluaran": [
			{"id": "item_0014", "nama": "Magnetic Shield", "kuantiti": 1, "ikon": "res://scene/Item/0014MagneticShield/Image_shield.png", "scene_path": "res://scene/Item/0014MagneticShield/MagneticShield.tscn"},
		],
	},
]

const SMELTER_RESIPI: Array = [
	{
		"nama": "Steel",
		"bahan": [
			{"id": "item_0001", "nama": "Basic Iron Ore", "kuantiti": 3, "ikon": "", "scene_path": ""},
			{"id": "item_0002", "nama": "Meteorite Ice", "kuantiti": 1, "ikon": "", "scene_path": ""},
		],
		"keluaran": [
			{"id": "item_0009", "nama": "Steel", "kuantiti": 1, "ikon": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn"},
		],
	},
	{
		"nama": "Water + Oxygen",
		"bahan": [
			{"id": "item_0002", "nama": "Meteorite Ice", "kuantiti": 2, "ikon": "", "scene_path": ""},
		],
		"keluaran": [
			{"id": "item_0010", "nama": "Bottle of Water", "kuantiti": 1, "ikon": "res://scene/Item/0010BottleOfWater/Image_water_bottle.png", "scene_path": "res://scene/Item/0010BottleOfWater/BottleOfWater.tscn"},
			{"id": "item_0011", "nama": "Oxygen Can", "kuantiti": 1, "ikon": "res://scene/Item/0011OxygenCan/Image_oxygen_can.png", "scene_path": "res://scene/Item/0011OxygenCan/OxygenCan.tscn"},
		],
	},
	{
		"nama": "Magnetic Shield",
		"bahan": [
			{"id": "item_0009", "nama": "Steel", "kuantiti": 3, "ikon": "", "scene_path": ""},
			{"id": "item_0007", "nama": "Cosmic Scale", "kuantiti": 1, "ikon": "", "scene_path": ""},
		],
		"keluaran": [
			{"id": "item_0014", "nama": "Magnetic Shield", "kuantiti": 1, "ikon": "res://scene/Item/0014MagneticShield/Image_shield.png", "scene_path": "res://scene/Item/0014MagneticShield/MagneticShield.tscn"},
		],
	},
	{
		"nama": "HP Pill",
		"bahan": [
			{"id": "item_0011", "nama": "Oxygen Can", "kuantiti": 2, "ikon": "", "scene_path": ""},
			{"id": "item_0015", "nama": "Starlight Honey", "kuantiti": 1, "ikon": "", "scene_path": ""},
		],
		"keluaran": [
			{"id": "item_0013", "nama": "HP Pill", "kuantiti": 1, "ikon": "res://scene/Item/0013HPPill/Image_hp_pill.png", "scene_path": "res://scene/Item/0013HPPill/HPPill.tscn"},
		],
	},
]
const MASA_LEBUR_KITCHEN := 3.0
const MASA_LEBUR_KITCHEN_KADAR := 2.0
const KITCHEN_RESIPI: Array = [
	{
		"nama": "Protein Drink",
		"bahan": [
			{"id": "item_0010", "nama": "Bottle of Water", "kuantiti": 1, "ikon": "", "scene_path": ""},
			{"id": "item_0005", "nama": "Space Fish Fillet", "kuantiti": 1, "ikon": "", "scene_path": ""},
		],
		"keluaran": [
			{"id": "item_0012", "nama": "Protein Drink", "kuantiti": 1, "ikon": "res://scene/Item/0012ProteinDrink/Image_protein_drink.png", "scene_path": "res://scene/Item/0012ProteinDrink/ProteinDrink.tscn"},
		],
	},
	{
		"nama": "HP Pill",
		"bahan": [
			{"id": "item_0008", "nama": "Husk Slime", "kuantiti": 1, "ikon": "", "scene_path": ""},
			{"id": "item_0007", "nama": "Cosmic Scale", "kuantiti": 1, "ikon": "", "scene_path": ""},
		],
		"keluaran": [
			{"id": "item_0013", "nama": "HP Pill", "kuantiti": 1, "ikon": "res://scene/Item/0013HPPill/Image_hp_pill.png", "scene_path": "res://scene/Item/0013HPPill/HPPill.tscn"},
		],
	},
	{
		"nama": "Royal Jelly",
		"bahan": [
			{"id": "item_0015", "nama": "Starlight Honey", "kuantiti": 3, "ikon": "", "scene_path": ""},
			{"id": "item_0016", "nama": "Bee Pollen", "kuantiti": 2, "ikon": "", "scene_path": ""},
		],
		"keluaran": [
			{"id": "item_0018", "nama": "Royal Jelly", "kuantiti": 1, "ikon": "res://scene/Item/0018RoyalJelly/Image_royal_jelly.png", "scene_path": "res://scene/Item/0018RoyalJelly/0018RoyalJelly.tscn"},
		],
	},
	{
		"nama": "Starlight Honey",
		"bahan": [
			{"id": "item_0016", "nama": "Bee Pollen", "kuantiti": 2, "ikon": "", "scene_path": ""},
			{"id": "item_0010", "nama": "Bottle of Water", "kuantiti": 1, "ikon": "", "scene_path": ""},
		],
		"keluaran": [
			{"id": "item_0015", "nama": "Starlight Honey", "kuantiti": 1, "ikon": "res://scene/Item/0015StarlightHoney/Image_starlight_honey.png", "scene_path": "res://scene/Item/0015StarlightHoney/0015StarlightHoney.tscn"},
		],
	},
]
const FAIL_SMELTER := "user://smelter_base.json"
const FAIL_GRID := "user://grid_binaan.json"

func _smelter_kosong() -> Dictionary:
	return {"resipi": 0, "kuantiti": 1, "sedang": false, "berhenti": false, "baki": 0, "jumlah": 0, "unit_selesai": 0, "masa": 0.0, "hasil": []}

func _fabricator_resipi_sah(indeks: int) -> int:
	return clampi(indeks, 0, FABRICATOR_RESIPI.size() - 1)

func _kitchen_resipi_sah(indeks: int) -> int:
	return clampi(indeks, 0, KITCHEN_RESIPI.size() - 1)

func _smelter_resipi_sah(indeks: int) -> int:
	return clampi(indeks, 0, SMELTER_RESIPI.size() - 1)

func _smelter_bersihkan() -> void:
	var r: int = _smelter_resipi_sah(int(_smelter.get("resipi", 0)))
	_smelter["resipi"] = r
	_smelter["kuantiti"] = clampi(int(_smelter.get("kuantiti", 1)), 1, 99)
	_smelter["sedang"] = bool(_smelter.get("sedang", false))
	_smelter["berhenti"] = bool(_smelter.get("berhenti", false))
	_smelter["baki"] = maxi(0, int(_smelter.get("baki", 0)))
	_smelter["jumlah"] = maxi(0, int(_smelter.get("jumlah", 0)))
	_smelter["unit_selesai"] = maxi(0, int(_smelter.get("unit_selesai", 0)))
	_smelter["masa"] = clampf(float(_smelter.get("masa", 0.0)), 0.0, MASA_LEBUR_SMELTER)
	var hasil: Array = []
	var mentah = _smelter.get("hasil", [])
	if typeof(mentah) == TYPE_ARRAY:
		for e in mentah:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var id := str(e.get("id", ""))
			var k := int(e.get("kuantiti", 0))
			if id == "" or id == "<null>" or k <= 0:
				continue
			var sedia := false
			for g in hasil:
				if str(g.get("id", "")) == id:
					g["kuantiti"] = int(g.get("kuantiti", 0)) + k
					sedia = true
					break
			if not sedia and hasil.size() < SAIZ_SLOT_SMELTER:
				hasil.append({"id": id, "nama": str(e.get("nama", "Item")), "ikon": str(e.get("ikon", "")), "scene_path": str(e.get("scene_path", "")), "kuantiti": k})
	_smelter["hasil"] = hasil
	if not bool(_smelter.get("sedang", false)):
		_smelter["baki"] = 0
		_smelter["jumlah"] = 0
		_smelter["unit_selesai"] = 0
		_smelter["masa"] = 0.0

func _muat_smelter() -> void:
	_smelter = _smelter_kosong()
	if FileAccess.file_exists(FAIL_SMELTER):
		var f := FileAccess.open(FAIL_SMELTER, FileAccess.READ)
		if f != null:
			var data = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(data) == TYPE_DICTIONARY:
				for k in data.keys():
					_smelter[k] = data[k]
	_smelter_bersihkan()

func _grid_nod() -> Node:
	if _dunia == null or not is_instance_valid(_dunia):
		return null
	return _dunia.get_node_or_null("BuildGrid")

func _muat_grid() -> void:
	var grid := _grid_nod()
	if grid == null:
		return
	if not FileAccess.file_exists(FAIL_GRID):
		return
	var f := FileAccess.open(FAIL_GRID, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return
	grid.call("muat_data_save", data)
	_grid_cetak_terakhir = JSON.stringify(grid.call("dapatkan_data_save"))
	print("[Server] Grid binaan dimuatkan")

func _simpan_grid() -> void:
	_grid_kotor = false
	var grid := _grid_nod()
	if grid == null:
		return
	var data = grid.call("dapatkan_data_save")
	_simpan_grid_data(data)
	_grid_cetak_terakhir = JSON.stringify(data)

func _simpan_grid_data(data: Dictionary) -> void:
	var f := FileAccess.open(FAIL_GRID, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()

func _simpan_smelter() -> void:
	var data := _smelter.duplicate(true)
	var f := FileAccess.open(FAIL_SMELTER, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()

func _data_smelter() -> Dictionary:
	_smelter_bersihkan()
	var keadaan := _smelter.duplicate(true)
	# Kemajuan satu unit untuk bar/cincin klien: masa (0..3 saat) / MASA_LEBUR_SMELTER.
	var masa: float = clampf(float(keadaan.get("masa", 0.0)), 0.0, MASA_LEBUR_SMELTER)
	keadaan["progres"] = clampf(masa / MASA_LEBUR_SMELTER, 0.0, 1.0)
	return {"type": "smelter", "keadaan": keadaan}

func _hantar_smelter() -> void:
	var data := _data_smelter()
	for id in _klien.keys():
		if _klien[id]["siap"]:
			_hantar(id, data)

func _data_power() -> Dictionary:
	var senarai: Array = []
	if _dunia != null and is_instance_valid(_dunia):
		for nod in _dunia.get_tree().get_nodes_in_group("PowerInverter"):
			if not is_instance_valid(nod):
				continue
			if not (nod is Node2D):
				continue
			senarai.append({
				"x": (nod as Node2D).global_position.x,
				"y": (nod as Node2D).global_position.y,
				"supply": float(nod.get("total_power_supply")) if "total_power_supply" in nod else 0.0,
				"req": float(nod.get("total_power_requirement")) if "total_power_requirement" in nod else 0.0,
				"baki": float(nod.get("baki_tenaga")) if "baki_tenaga" in nod else 0.0,
			})
	return {"type": "power", "data": {"inverters": senarai}}

func _hantar_power() -> void:
	var data := _data_power()
	for id in _klien.keys():
		if _klien[id]["siap"]:
			_hantar(id, data)

func _muat_inverter() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	if not FileAccess.file_exists(FAIL_INVERTER):
		return
	var f := FileAccess.open(FAIL_INVERTER, FileAccess.READ)
	if f == null:
		return
	var teks := f.get_as_text()
	f.close()
	var data = JSON.parse_string(teks)
	if typeof(data) != TYPE_ARRAY:
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var scene := load("res://scene/level_3/build_system/PowerInverter/PowerInverterActual.tscn") as PackedScene
	if scene == null:
		return
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var inv := scene.instantiate() as Node2D
		induk.add_child(inv)
		inv.global_position = Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		inv.set_meta("server_spawned", true)

func _simpan_inverter() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var senarai: Array = []
	for n in _dunia.get_tree().get_nodes_in_group("PowerInverter"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if n.is_queued_for_deletion():
			continue
		senarai.append({"x": (n as Node2D).global_position.x, "y": (n as Node2D).global_position.y})
	var f := FileAccess.open(FAIL_INVERTER, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(senarai))
	f.close()

func _muat_plan() -> void:
	_plan_inverter.clear()
	if not FileAccess.file_exists(FAIL_PLAN):
		return
	var f := FileAccess.open(FAIL_PLAN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		_plan_inverter.append({"x": float(e.get("x", 0.0)), "y": float(e.get("y", 0.0))})
	print("[Server] %d plan inverter dimuatkan" % _plan_inverter.size())

func _simpan_plan() -> void:
	var f := FileAccess.open(FAIL_PLAN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_plan_inverter))
	f.close()

func _muat_solar() -> void:
	_solar.clear()
	if not FileAccess.file_exists(FAIL_SOLAR):
		return
	var f := FileAccess.open(FAIL_SOLAR, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var scene := load("res://scene/level_3/build_system/SolarModule/SolarModuleActual.tscn") as PackedScene
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		var hp_val := int(e.get("hp", 2))
		_solar.append({"x": pos.x, "y": pos.y, "hp": hp_val})
		if scene == null or induk == null:
			continue
		var solar := scene.instantiate() as Node2D
		induk.add_child(solar)
		solar.global_position = pos
		solar.set_meta("server_spawned", true)
		solar.set_meta("hp_serangan", hp_val)
		var hpmax := hp_val
		if hpmax < 1:
			hpmax = 2
		solar.set_meta("hp_sasaran_maks", hpmax)
	print("[Server] %d solar dimuatkan" % _solar.size())

func _simpan_solar() -> void:
	var f := FileAccess.open(FAIL_SOLAR, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_solar))
	f.close()

func _muat_solar_plan() -> void:
	_plan_solar.clear()
	if not FileAccess.file_exists(FAIL_SOLAR_PLAN):
		return
	var f := FileAccess.open(FAIL_SOLAR_PLAN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		_plan_solar.append({"x": float(e.get("x", 0.0)), "y": float(e.get("y", 0.0))})

func _simpan_solar_plan() -> void:
	var f := FileAccess.open(FAIL_SOLAR_PLAN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_plan_solar))
	f.close()

func _muat_smelter_pemain() -> void:
	_smelter_pemain.clear()
	if not FileAccess.file_exists(FAIL_SMELTER_PEMAIN):
		return
	var f := FileAccess.open(FAIL_SMELTER_PEMAIN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var scene := load("res://scene/level_3/build_system/smelter/Smelter_Actual.tscn") as PackedScene
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		var hp_val := int(e.get("hp", RepairStrukturRef.HP_LALAI))
		var craft: Dictionary = _smelter_pemain_default()
		if typeof(e.get("craft", null)) == TYPE_DICTIONARY:
			for k in (e.get("craft", {}) as Dictionary).keys():
				craft[k] = (e.get("craft", {}) as Dictionary)[k]
		var entry := {"x": pos.x, "y": pos.y, "hp": hp_val, "craft": craft}
		for k in craft.keys():
			entry[k] = craft[k]
		_smelter_pemain.append(entry)
		if scene == null or induk == null:
			continue
		var smelter := scene.instantiate() as Node2D
		induk.add_child(smelter)
		smelter.global_position = pos
		smelter.set_meta("server_spawned", true)
		smelter.set_meta("hp_serangan", hp_val)
		var hpmax := hp_val
		if hpmax < 1:
			hpmax = RepairStrukturRef.HP_LALAI
		smelter.set_meta("hp_sasaran_maks", hpmax)
	print("[Server] %d smelter pemain dimuatkan" % _smelter_pemain.size())

func _simpan_smelter_pemain() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var senarai: Array = []
	for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if n.is_queued_for_deletion():
			continue
		if str(n.get("nama_stesen")) != "Smelter":
			continue
		var hp_val := int(n.get_meta("hp_serangan", RepairStrukturRef.HP_LALAI))
		# cari entry sedia ada untuk craft
		var craft: Dictionary = _smelter_pemain_default()
		for se in _smelter_pemain:
			if typeof(se) != TYPE_DICTIONARY:
				continue
			if Vector2(float(se.get("x", 0.0)), float(se.get("y", 0.0))).distance_to((n as Node2D).global_position) <= 8.0:
				_smelter_pemain_bersihkan(se)
				craft = (se.get("craft", _smelter_pemain_default()) as Dictionary).duplicate(true)
				break
		senarai.append({"x": (n as Node2D).global_position.x, "y": (n as Node2D).global_position.y, "hp": hp_val, "craft": craft})
	var f := FileAccess.open(FAIL_SMELTER_PEMAIN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(senarai))
	f.close()


func _muat_smelter_plan() -> void:
	_plan_smelter.clear()
	if not FileAccess.file_exists(FAIL_SMELTER_PLAN):
		return
	var f := FileAccess.open(FAIL_SMELTER_PLAN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		_plan_smelter.append({"x": float(e.get("x", 0.0)), "y": float(e.get("y", 0.0))})

func _simpan_smelter_plan() -> void:
	var f := FileAccess.open(FAIL_SMELTER_PLAN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_plan_smelter))
	f.close()


func _muat_charging_station() -> void:
	_charging_station.clear()
	if not FileAccess.file_exists(FAIL_CHARGER):
		return
	var f := FileAccess.open(FAIL_CHARGER, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var scene := load("res://scene/level_3/build_system/ChargingStation/ChargingStationActual.tscn") as PackedScene
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		var hp_val := int(e.get("hp", RepairStrukturRef.HP_LALAI))
		_charging_station.append({"x": pos.x, "y": pos.y, "hp": hp_val})
		if scene == null or induk == null:
			continue
		var charger := scene.instantiate() as Node2D
		induk.add_child(charger)
		charger.global_position = pos
		charger.set_meta("server_spawned", true)
		charger.set_meta(RepairStrukturRef.KUNCI_HP, hp_val)
		var hpmax := RepairStrukturRef.hp_maks(charger)
		if hpmax < 1:
			hpmax = RepairStrukturRef.HP_LALAI
		if hp_val > hpmax:
			hpmax = hp_val
		charger.set_meta(RepairStrukturRef.KUNCI_MAKS, hpmax)
	print("[Server] %d charging station dimuatkan" % _charging_station.size())

func _simpan_charging_station() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var senarai: Array = []
	for n in _dunia.get_tree().get_nodes_in_group("StesenCas"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if n.is_queued_for_deletion():
			continue
		var hp_val := int(n.get_meta("hp_serangan", RepairStrukturRef.HP_LALAI))
		senarai.append({"x": (n as Node2D).global_position.x, "y": (n as Node2D).global_position.y, "hp": hp_val})
	var f := FileAccess.open(FAIL_CHARGER, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(senarai))
	f.close()

func _muat_charging_station_plan() -> void:
	_plan_charging_station.clear()
	if not FileAccess.file_exists(FAIL_CHARGER_PLAN):
		return
	var f := FileAccess.open(FAIL_CHARGER_PLAN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		_plan_charging_station.append({"x": float(e.get("x", 0.0)), "y": float(e.get("y", 0.0))})

func _simpan_charging_station_plan() -> void:
	var f := FileAccess.open(FAIL_CHARGER_PLAN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_plan_charging_station))
	f.close()


func _muat_fabricator_pemain() -> void:
	_fabricator_pemain.clear()
	if not FileAccess.file_exists(FAIL_FABRICATOR_PEMAIN):
		return
	var f := FileAccess.open(FAIL_FABRICATOR_PEMAIN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var scene := load("res://scene/level_3/build_system/fabricator/Fabricator_Actual.tscn") as PackedScene
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		var hp_val := int(e.get("hp", RepairStrukturRef.HP_LALAI))
		var entry := {"x": pos.x, "y": pos.y, "hp": hp_val, "craft": _fabricator_pemain_default()}
		if typeof(e.get("craft", null)) == TYPE_DICTIONARY:
			entry["craft"] = (e.get("craft", {}) as Dictionary).duplicate(true)
		_fabricator_pemain_bersihkan(entry)
		_fabricator_pemain.append(entry)
		if scene == null or induk == null:
			continue
		var fab := scene.instantiate() as Node2D
		induk.add_child(fab)
		fab.global_position = pos
		fab.set_meta("server_spawned", true)
		fab.set_meta(RepairStrukturRef.KUNCI_HP, hp_val)
		var hpmax := RepairStrukturRef.hp_maks(fab)
		if hpmax < 1:
			hpmax = RepairStrukturRef.HP_LALAI
		if hp_val > hpmax:
			hpmax = hp_val
		fab.set_meta(RepairStrukturRef.KUNCI_MAKS, hpmax)
	print("[Server] %d fabrikator pemain dimuatkan" % _fabricator_pemain.size())

func _simpan_fabricator_pemain() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var senarai: Array = []
	var craft_map: Dictionary = {}
	for se in _fabricator_pemain:
		if typeof(se) != TYPE_DICTIONARY:
			continue
		_fabricator_pemain_bersihkan(se)
		var k := "%.1f,%.1f" % [float(se.get("x", 0.0)), float(se.get("y", 0.0))]
		craft_map[k] = (se.get("craft", _fabricator_pemain_default()) as Dictionary).duplicate(true)
	for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if n.is_queued_for_deletion():
			continue
		if str(n.get("nama_stesen")) != "Fabricator":
			continue
		var hp_val := int(n.get_meta(RepairStrukturRef.KUNCI_HP, RepairStrukturRef.HP_LALAI))
		var k2 := "%.1f,%.1f" % [(n as Node2D).global_position.x, (n as Node2D).global_position.y]
		var craft: Dictionary = craft_map.get(k2, _fabricator_pemain_default())
		senarai.append({"x": (n as Node2D).global_position.x, "y": (n as Node2D).global_position.y, "hp": hp_val, "craft": craft})
	var f := FileAccess.open(FAIL_FABRICATOR_PEMAIN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(senarai))
	f.close()

func _muat_fabricator_plan() -> void:
	_plan_fabricator.clear()
	if not FileAccess.file_exists(FAIL_FABRICATOR_PLAN):
		return
	var f := FileAccess.open(FAIL_FABRICATOR_PLAN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		_plan_fabricator.append({"x": float(e.get("x", 0.0)), "y": float(e.get("y", 0.0))})

func _simpan_fabricator_plan() -> void:
	var f := FileAccess.open(FAIL_FABRICATOR_PLAN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_plan_fabricator))
	f.close()


func _muat_kitchen_pemain() -> void:
	_kitchen_pemain.clear()
	if not FileAccess.file_exists(FAIL_KITCHEN_PEMAIN):
		return
	var f := FileAccess.open(FAIL_KITCHEN_PEMAIN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var scene := load("res://scene/level_3/build_system/kitchen_table/KitchenTable_Actual.tscn") as PackedScene
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		var hp_val := int(e.get("hp", RepairStrukturRef.HP_LALAI))
		var entry := {"x": pos.x, "y": pos.y, "hp": hp_val, "craft": _kitchen_pemain_default()}
		if typeof(e.get("craft", null)) == TYPE_DICTIONARY:
			entry["craft"] = (e.get("craft", {}) as Dictionary).duplicate(true)
		_kitchen_pemain_bersihkan(entry)
		_kitchen_pemain.append(entry)
		if scene == null or induk == null:
			continue
		var kc := scene.instantiate() as Node2D
		induk.add_child(kc)
		kc.global_position = pos
		kc.set_meta("server_spawned", true)
		kc.set_meta(RepairStrukturRef.KUNCI_HP, hp_val)
		var hpmax := RepairStrukturRef.hp_maks(kc)
		if hpmax < 1:
			hpmax = RepairStrukturRef.HP_LALAI
		if hp_val > hpmax:
			hpmax = hp_val
		kc.set_meta(RepairStrukturRef.KUNCI_MAKS, hpmax)
	print("[Server] %d kitchen pemain dimuatkan" % _kitchen_pemain.size())

func _simpan_kitchen_pemain() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var senarai: Array = []
	var craft_map: Dictionary = {}
	for se in _kitchen_pemain:
		if typeof(se) != TYPE_DICTIONARY:
			continue
		_kitchen_pemain_bersihkan(se)
		var k := "%.1f,%.1f" % [float(se.get("x", 0.0)), float(se.get("y", 0.0))]
		craft_map[k] = (se.get("craft", _kitchen_pemain_default()) as Dictionary).duplicate(true)
	for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if n.is_queued_for_deletion():
			continue
		if str(n.get("nama_stesen")) != "Kitchen":
			continue
		var hp_val := int(n.get_meta(RepairStrukturRef.KUNCI_HP, RepairStrukturRef.HP_LALAI))
		var k2 := "%.1f,%.1f" % [(n as Node2D).global_position.x, (n as Node2D).global_position.y]
		var craft: Dictionary = craft_map.get(k2, _kitchen_pemain_default())
		senarai.append({"x": (n as Node2D).global_position.x, "y": (n as Node2D).global_position.y, "hp": hp_val, "craft": craft})
	var f := FileAccess.open(FAIL_KITCHEN_PEMAIN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(senarai))
	f.close()

func _muat_kitchen_plan() -> void:
	_plan_kitchen.clear()
	if not FileAccess.file_exists(FAIL_KITCHEN_PLAN):
		return
	var f := FileAccess.open(FAIL_KITCHEN_PLAN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		_plan_kitchen.append({"x": float(e.get("x", 0.0)), "y": float(e.get("y", 0.0))})

func _simpan_kitchen_plan() -> void:
	var f := FileAccess.open(FAIL_KITCHEN_PLAN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_plan_kitchen))
	f.close()

func _charging_station_repair(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var charger: Node = null
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("StesenCas"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if not bool(n.get_meta("server_spawned", false)):
				continue
			if (n as Node2D).global_position.distance_to(pos) <= 8.0:
				charger = n
				break
	if charger == null:
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((charger as Node2D).global_position) > 200.0:
			return
	if not RepairStrukturRef.rosak(charger):
		return
	var kos := RepairStrukturRef.kos_repair(charger)
	for d in kos:
		if _inventori_bilangan(email, str(d.get("id", ""))) < int(d.get("diperlukan", 0)):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup"})
			return
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d.get("id", "")), int(d.get("diperlukan", 0))):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik.get("diperlukan", 0)))
			_hantar_inventori(id)
			return
	var hp_maks := RepairStrukturRef.hp_maks(charger)
	charger.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	for s in _charging_station:
		if Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to(pos) <= 8.0:
			s["hp"] = hp_maks
	_simpan_charging_station()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid]["siap"]:
			_hantar(cid, {"type": "kesan", "kesan": "charging_station_hp", "x": pos.x, "y": pos.y, "hp": hp_maks})


func _charging_station_hancur_server(pos: Vector2) -> void:
	var charger: Node = null
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("StesenCas"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if not bool(n.get_meta("server_spawned", false)):
				continue
			if (n as Node2D).global_position.distance_to(pos) <= 8.0:
				charger = n
				break
	if charger != null:
		PowerGrid.nyahdaftar_perabot(charger)
		if not charger.is_queued_for_deletion():
			charger.queue_free()
	var i := 0
	while i < _charging_station.size():
		if Vector2(float(_charging_station[i]["x"]), float(_charging_station[i]["y"])).distance_to(pos) <= 8.0:
			_charging_station.remove_at(i)
		else:
			i += 1
	_simpan_charging_station()
	PowerGrid.tanda_kotor_semua("charging_station_hancur")
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "charging_station_hapus", "x": pos.x, "y": pos.y, "rosak": true})

func _charging_station_demolish(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var charger: Node = null
	var tanpa_meta := false
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("StesenCas"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if (n as Node2D).global_position.distance_to(pos) > 8.0:
				continue
			if not bool(n.get_meta("server_spawned", false)):
				tanpa_meta = true
				continue
			charger = n
			break
	if charger == null:
		_hantar(id, {"type": "ralat", "mesej": "bukan struktur server" if tanpa_meta else "nod tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((charger as Node2D).global_position) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var damaged := RepairStrukturRef.rosak(charger)
	if not damaged:
		var kos := ChargingStationActualRef.kos_bina_data()
		for bahan in kos:
			var item := {
				"id": str(bahan.get("id", "")),
				"nama": str(bahan.get("nama", "")),
				"ikon_path": str(bahan.get("ikon_path", "")),
				"scene_path": str(bahan.get("scene_path", "")),
			}
			_inventori_tambah(email, item, int(bahan.get("jumlah", 0)))
	PowerGrid.nyahdaftar_perabot(charger)
	var spos := (charger as Node2D).global_position
	charger.queue_free()
	var i := 0
	while i < _charging_station.size():
		if Vector2(float(_charging_station[i]["x"]), float(_charging_station[i]["y"])).distance_to(spos) <= 8.0:
			_charging_station.remove_at(i)
		else:
			i += 1
	_simpan_charging_station()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid]["siap"]:
			_hantar(int(cid), {"type": "kesan", "kesan": "charging_station_hapus", "x": spos.x, "y": spos.y, "rosak": damaged})
	PowerGrid.tanda_kotor_semua("charging_station_demolish")


func _charging_station_plan(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for p in _plan_charging_station:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			return
	_plan_charging_station.append({"x": pos.x, "y": pos.y})
	_simpan_charging_station_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "charging_station_plan", "x": pos.x, "y": pos.y})


func _charging_station_plan_hapus(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var i := 0
	while i < _plan_charging_station.size():
		if Vector2(float(_plan_charging_station[i]["x"]), float(_plan_charging_station[i]["y"])).distance_to(pos) <= 8.0:
			_plan_charging_station.remove_at(i)
		else:
			i += 1
	_simpan_charging_station_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "charging_station_plan_hapus", "x": pos.x, "y": pos.y})


func _charging_station_bina(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		_hantar(id, {"type": "ralat", "mesej": "email kosong"})
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	if _dunia == null or not is_instance_valid(_dunia):
		_hantar(id, {"type": "ralat", "mesej": "dunia tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(pos) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	# plan mesti wujud
	var ada_plan := false
	for p in _plan_charging_station:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			ada_plan = true
			break
	if not ada_plan:
		_hantar(id, {"type": "ralat", "mesej": "plan tiada"})
		return
	for s in _charging_station:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			_hantar(id, {"type": "ralat", "mesej": "tempat diduduki"})
			return
	var kos: Array = ChargingStationActualRef.kos_bina_data()
	for d in kos:
		if _inventori_bilangan(email, str(d["id"])) < int(d["jumlah"]):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup: " + str(d["id"])})
			return
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d["id"]), int(d["jumlah"])):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik["jumlah"]))
			_hantar_inventori(id)
			return
	var scene := load("res://scene/level_3/build_system/ChargingStation/ChargingStationActual.tscn") as PackedScene
	if scene == null:
		for d in kos:
			_inventori_tambah(email, d, int(d["jumlah"]))
		_hantar_inventori(id)
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var charger := scene.instantiate() as Node2D
	induk.add_child(charger)
	charger.global_position = pos
	charger.set_meta("server_spawned", true)
	var hp_maks := RepairStrukturRef.hp_maks(charger)
	charger.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	charger.set_meta(RepairStrukturRef.KUNCI_MAKS, hp_maks)
	# buang plan
	var i := 0
	while i < _plan_charging_station.size():
		if Vector2(float(_plan_charging_station[i]["x"]), float(_plan_charging_station[i]["y"])).distance_to(pos) <= 8.0:
			_plan_charging_station.remove_at(i)
		else:
			i += 1
	_simpan_charging_station_plan()
	_charging_station.append({"x": pos.x, "y": pos.y, "hp": hp_maks})
	_simpan_charging_station()
	_hantar_inventori(id)
	for kid in _klien.keys():
		var cid := int(kid)
		if _klien[cid].get("siap", false):
			_hantar(cid, {"type": "kesan", "kesan": "charging_station_bina", "x": pos.x, "y": pos.y, "hp": hp_maks})
			_hantar(cid, {"type": "kesan", "kesan": "charging_station_plan_hapus", "x": pos.x, "y": pos.y})

func _fabricator_plan(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for p in _plan_fabricator:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			return
	_plan_fabricator.append({"x": pos.x, "y": pos.y})
	_simpan_fabricator_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "fabricator_plan", "x": pos.x, "y": pos.y})


func _fabricator_plan_hapus(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var i := 0
	while i < _plan_fabricator.size():
		if Vector2(float(_plan_fabricator[i]["x"]), float(_plan_fabricator[i]["y"])).distance_to(pos) <= 8.0:
			_plan_fabricator.remove_at(i)
		else:
			i += 1
	_simpan_fabricator_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "fabricator_plan_hapus", "x": pos.x, "y": pos.y})


func _fabricator_pemain_cari(pos: Vector2) -> Dictionary:
	for s in _fabricator_pemain:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		if Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to(pos) <= 8.0:
			return s
	return {}

func _fabricator_pemain_default() -> Dictionary:
	return {"resipi": 0, "kuantiti": 1, "sedang": false, "berhenti": false, "baki": 0, "jumlah": 0, "unit_selesai": 0, "masa": 0.0, "hasil": []}

func _fabricator_pemain_bersihkan(s: Dictionary) -> void:
	# Gabung craft nested -> top-level (untuk entry lama/baru dimuat).
	if typeof(s.get("craft", null)) == TYPE_DICTIONARY:
		for k in (s.get("craft", {}) as Dictionary).keys():
			if not s.has(k) or (k == "hasil" and typeof(s.get(k, null)) != TYPE_ARRAY):
				s[k] = (s.get("craft", {}) as Dictionary)[k]
	var def := _fabricator_pemain_default()
	for k in def.keys():
		if not s.has(k):
			s[k] = def[k]
	if not s.has("has_power"):
		s["has_power"] = true
	var r: int = _fabricator_resipi_sah(int(s.get("resipi", 0)))
	s["resipi"] = r
	s["kuantiti"] = clampi(int(s.get("kuantiti", 1)), 1, 99)
	s["sedang"] = bool(s.get("sedang", false))
	s["berhenti"] = bool(s.get("berhenti", false))
	s["baki"] = maxi(0, int(s.get("baki", 0)))
	s["jumlah"] = maxi(0, int(s.get("jumlah", 0)))
	s["unit_selesai"] = maxi(0, int(s.get("unit_selesai", 0)))
	s["masa"] = clampf(float(s.get("masa", 0.0)), 0.0, MASA_LEBUR_FABRICATOR)
	var hasil: Array = []
	var mentah = s.get("hasil", [])
	if typeof(mentah) == TYPE_ARRAY:
		for e in mentah:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var id := str(e.get("id", ""))
			var k2 := int(e.get("kuantiti", 0))
			if id == "" or id == "<null>" or k2 <= 0:
				continue
			var sedia := false
			for g in hasil:
				if str(g.get("id", "")) == id:
					g["kuantiti"] = int(g.get("kuantiti", 0)) + k2
					sedia = true
					break
			if not sedia and hasil.size() < SAIZ_SLOT_SMELTER:
				hasil.append({"id": id, "nama": str(e.get("nama", "Item")), "ikon": str(e.get("ikon", "")), "scene_path": str(e.get("scene_path", "")), "kuantiti": k2})
	s["hasil"] = hasil
	if not bool(s.get("sedang", false)):
		s["baki"] = 0
		s["jumlah"] = 0
		s["unit_selesai"] = 0
		s["masa"] = 0.0
	# Kekal selari nested craft untuk simpan/snapshot.
	var craft := _fabricator_pemain_default()
	for k in craft.keys():
		craft[k] = s.get(k, craft[k])
	s["craft"] = craft

func _fabricator_pemain_data(s: Dictionary) -> Dictionary:
	_fabricator_pemain_bersihkan(s)
	var keadaan := {
		"resipi": int(s.get("resipi", 0)),
		"kuantiti": int(s.get("kuantiti", 1)),
		"sedang": bool(s.get("sedang", false)),
		"berhenti": bool(s.get("berhenti", false)),
		"baki": int(s.get("baki", 0)),
		"jumlah": int(s.get("jumlah", 0)),
		"unit_selesai": int(s.get("unit_selesai", 0)),
		"hasil": (s.get("hasil", []) as Array).duplicate(true),
		"has_power": bool(s.get("has_power", true)),
	}
	var masa: float = clampf(float(s.get("masa", 0.0)), 0.0, MASA_LEBUR_FABRICATOR)
	keadaan["progres"] = clampf(masa / MASA_LEBUR_FABRICATOR, 0.0, 1.0)
	return {"type": "kesan", "kesan": "fabricator_state", "x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "keadaan": keadaan}

func _hantar_fabricator_pemain_state(s: Dictionary) -> void:
	var data := _fabricator_pemain_data(s)
	for id in _klien.keys():
		if _klien[id].get("siap", false):
			_hantar(int(id), data)

func _hantar_fabricator_pemain_state_kepada(id: int, s: Dictionary) -> void:
	_hantar(id, _fabricator_pemain_data(s))

func _mula_unit_fabricator_pemain(s: Dictionary) -> bool:
	# Sama seperti base smelter: tolak SATU unit bahan daripada slot output
	# supaya bahan yang dipotong ikut kuantiti sebenar yang diminta.
	return _mula_unit_fabricator(s)

func _fabricator_pemain_nod(s: Dictionary) -> Node2D:
	if _dunia == null or not is_instance_valid(_dunia):
		return null
	var pos := Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0)))
	for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if str(n.get("nama_stesen")) != "Fabricator":
			continue
		if (n as Node2D).global_position.distance_to(pos) <= 8.0:
			return n as Node2D
	return null

func _fabricator_pemain_ada_kuasa(s: Dictionary) -> bool:
	var nod := _fabricator_pemain_nod(s)
	if nod == null:
		return true
	if "has_power" in nod:
		return bool(nod.has_power)
	return true

func _tick_fabricator_pemain(delta: float) -> void:
	if _dunia != null and is_instance_valid(_dunia):
		PowerGrid.proses(_dunia.get_tree())
	var ada_perubahan := false
	var ada_sedang := false
	for s in _fabricator_pemain:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		_fabricator_pemain_bersihkan(s)
		if bool(s.get("sedang", false)) and not _fabricator_pemain_ada_kuasa(s):
			s["sedang"] = false
			s["berhenti"] = false
			s["baki"] = 0
			s["jumlah"] = 0
			s["unit_selesai"] = 0
			s["masa"] = 0.0
			ada_perubahan = true
			continue
		if not bool(s.get("sedang", false)):
			continue
		var resipi: Dictionary = FABRICATOR_RESIPI[_fabricator_resipi_sah(int(s.get("resipi", 0)))]
		var masa_lalu: float = float(s.get("masa", 0.0)) + delta * MASA_LEBUR_FABRICATOR_KADAR
		while masa_lalu >= MASA_LEBUR_FABRICATOR and bool(s.get("sedang", false)):
			masa_lalu -= MASA_LEBUR_FABRICATOR
			var siap := true
			for produk in resipi.get("keluaran", []):
				if not _masukkan_hasil_smelter(s, produk):
					siap = false
					break
			if not siap:
				s["sedang"] = false
				s["berhenti"] = false
				s["baki"] = 0
				s["jumlah"] = 0
				s["unit_selesai"] = 0
				s["masa"] = 0.0
				ada_perubahan = true
				break
			s["baki"] = maxi(0, int(s.get("baki", 0)) - 1)
			s["unit_selesai"] = int(s.get("unit_selesai", 0)) + 1
			if int(s["baki"]) > 0:
				if bool(s.get("berhenti", false)):
					s["baki"] = 0
				elif _mula_unit_fabricator(s):
					ada_perubahan = true
					continue
				else:
					s["baki"] = 0
			s["sedang"] = false
			s["berhenti"] = false
			s["masa"] = 0.0
			s["jumlah"] = 0
			s["unit_selesai"] = 0
			masa_lalu = 0.0
			ada_perubahan = true
			break
		if bool(s.get("sedang", false)):
			s["masa"] = clampf(masa_lalu, 0.0, MASA_LEBUR_FABRICATOR)
			ada_sedang = true
			# jangan siar setiap frame; snapshot/kesan berkala cukup
		else:
			s["masa"] = 0.0
	for s in _fabricator_pemain:
		if typeof(s) == TYPE_DICTIONARY:
			s["has_power"] = _fabricator_pemain_ada_kuasa(s)
			_fabricator_pemain_bersihkan(s)
	var perlu_simpan := ada_perubahan
	if ada_sedang:
		_masa_simpan_craft += delta
		if _masa_simpan_craft >= 1.0:
			_masa_simpan_craft = 0.0
			perlu_simpan = true
	else:
		_masa_simpan_craft = 0.0
	if perlu_simpan:
		_simpan_fabricator_pemain()
	if ada_perubahan:
		for s in _fabricator_pemain:
			if typeof(s) == TYPE_DICTIONARY:
				_hantar_fabricator_pemain_state(s)

func _fabricator_pemain_aksi(id: int, data: Dictionary, pos: Vector2, s: Dictionary, email: String) -> void:
	_fabricator_pemain_bersihkan(s)
	var aksi := str(data.get("aksi", ""))
	if aksi == "sync":
		_hantar_fabricator_pemain_state_kepada(id, s)
		return
	var resipi: int = _fabricator_resipi_sah(int(data.get("resipi", s.get("resipi", 0))))
	if aksi == "pilih_resipi" or aksi == "kuantiti":
		if not bool(s.get("sedang", false)):
			if resipi != int(s.get("resipi", 0)):
				s["resipi"] = resipi
				s["kuantiti"] = 1
			elif aksi == "kuantiti":
				s["kuantiti"] = clampi(int(data.get("kuantiti", s.get("kuantiti", 1))), 1, 99)
		_simpan_fabricator_pemain()
		_hantar_fabricator_pemain_state(s)
		return
	if aksi == "cancel":
		if bool(s.get("sedang", false)) and not bool(s.get("berhenti", false)):
			s["berhenti"] = true
		_simpan_fabricator_pemain()
		_hantar_fabricator_pemain_state(s)
		return
	if aksi == "ambil":
		var id_ambil := str(data.get("id", ""))
		var hasil: Array = s.get("hasil", [])
		for i in hasil.size():
			var e = hasil[i]
			if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != id_ambil:
				continue
			var banyak := int(e.get("kuantiti", 0))
			hasil.remove_at(i)
			s["hasil"] = hasil
			if banyak > 0:
				_inventori_tambah(email, {"id": id_ambil, "nama": str(e.get("nama", "Item")), "ikon_path": str(e.get("ikon", "")), "scene_path": str(e.get("scene_path", ""))}, banyak)
				_hantar_inventori(id)
		_simpan_fabricator_pemain()
		_hantar_fabricator_pemain_state(s)
		return
		_hantar_fabricator_pemain_state_kepada(id, s)
		return
	if aksi == "craft":
		if bool(s.get("sedang", false)):
			return
		if resipi != int(s.get("resipi", 0)):
			s["resipi"] = resipi
			s["kuantiti"] = 1
		if not _fabricator_pemain_ada_kuasa(s):
			_simpan_fabricator_pemain()
			_hantar_fabricator_pemain_state(s)
			return
		var minta: int = clampi(int(data.get("kuantiti", s.get("kuantiti", 1))), 1, 99)
		s["kuantiti"] = minta
		var r: Dictionary = FABRICATOR_RESIPI[resipi]
		# Kira bahan dalam kotak output dahulu, kemudian tambah beg pemain.
		var unit_kotak := 99
		for b in r.get("bahan", []):
			var perlu := maxi(1, int(b.get("kuantiti", 1)))
			unit_kotak = mini(unit_kotak, int(floor(float(_bilangan_jumlah(s, str(b.get("id", "")))) / float(perlu))))
		unit_kotak = maxi(0, unit_kotak)
		var unit_beg := 99
		for b in r.get("bahan", []):
			var perlu := maxi(1, int(b.get("kuantiti", 1)))
			unit_beg = mini(unit_beg, int(floor(float(_stok_inventori(email, str(b.get("id", "")))) / float(perlu))))
		unit_beg = maxi(0, unit_beg)
		var dapat: int = mini(minta, unit_kotak + unit_beg)
		if dapat <= 0 or not _ada_ruang_untuk(s, r.get("keluaran", [])):
			_simpan_fabricator_pemain()
			_hantar_fabricator_pemain_state(s)
			return
		# Guna bahan yang sudah ada dalam kotak dahulu; tarik baki dari beg.
		var perlu_beg: int = maxi(0, dapat - unit_kotak)
		var semua_cukup := true
		for b in r.get("bahan", []):
			if _stok_inventori(email, str(b.get("id", ""))) < int(b.get("kuantiti", 1)) * perlu_beg:
				semua_cukup = false
				break
		if not semua_cukup:
			_hantar_inventori(id)
			_simpan_fabricator_pemain()
			_hantar_fabricator_pemain_state(s)
			return
		var ditolak: Array = []
		var perlu_jenis := 0
		for b in r.get("bahan", []):
			var id_b := str(b.get("id", ""))
			var jum := int(b.get("kuantiti", 1)) * perlu_beg
			if jum <= 0:
				continue
			perlu_jenis += 1
			if _tolak_bahan_inventori(email, id_b, jum):
				ditolak.append({"id": id_b, "jum": jum})
		if ditolak.size() < perlu_jenis:
			for b in r.get("bahan", []):
				var id_b := str(b.get("id", ""))
				if id_b == "":
					continue
				for d in ditolak:
					if str(d["id"]) == id_b and int(d["jum"]) > 0:
						_inventori_tambah(email, {"id": id_b, "nama": str(b.get("nama", "Item")), "ikon_path": str(b.get("ikon", "")), "scene_path": str(b.get("scene_path", ""))}, int(d["jum"]))
			_hantar_inventori(id)
			_simpan_fabricator_pemain()
			_hantar_fabricator_pemain_state(s)
			return
		for b in r.get("bahan", []):
			var id_b := str(b.get("id", ""))
			var jum := int(b.get("kuantiti", 1)) * perlu_beg
			if jum <= 0:
				continue
			_masukkan_hasil_smelter(s, {"id": id_b, "nama": str(b.get("nama", "Item")), "ikon": str(b.get("ikon", "")), "scene_path": str(b.get("scene_path", "")), "kuantiti": jum})
		s["jumlah"] = dapat
		s["baki"] = dapat
		s["unit_selesai"] = 0
		s["masa"] = 0.0
		if not _mula_unit_fabricator(s):
			s["baki"] = 0
			s["jumlah"] = 0
			s["sedang"] = false
		_hantar_inventori(id)
		_simpan_fabricator_pemain()
		_hantar_fabricator_pemain_state(s)
		return
	_hantar_fabricator_pemain_state_kepada(id, s)


func _fabricator_bina(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		_hantar(id, {"type": "ralat", "mesej": "email kosong"})
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	if _dunia == null or not is_instance_valid(_dunia):
		_hantar(id, {"type": "ralat", "mesej": "dunia tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(pos) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var ada_plan := false
	for p in _plan_fabricator:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			ada_plan = true
			break
	if not ada_plan:
		_hantar(id, {"type": "ralat", "mesej": "plan tiada"})
		return
	for s in _fabricator_pemain:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			_hantar(id, {"type": "ralat", "mesej": "tempat diduduki"})
			return
	var kos: Array = FabricatorActualRef.kos_bina_data()
	for d in kos:
		if _inventori_bilangan(email, str(d["id"])) < int(d["jumlah"]):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup: " + str(d["id"])})
			return
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d["id"]), int(d["jumlah"])):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik["jumlah"]))
			_hantar_inventori(id)
			return
	var scene := load("res://scene/level_3/build_system/fabricator/Fabricator_Actual.tscn") as PackedScene
	if scene == null:
		for d in kos:
			_inventori_tambah(email, d, int(d["jumlah"]))
		_hantar_inventori(id)
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var fab := scene.instantiate() as Node2D
	induk.add_child(fab)
	fab.global_position = pos
	fab.set_meta("server_spawned", true)
	var hp_maks := RepairStrukturRef.hp_maks(fab)
	fab.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	fab.set_meta(RepairStrukturRef.KUNCI_MAKS, hp_maks)
	var i := 0
	while i < _plan_fabricator.size():
		if Vector2(float(_plan_fabricator[i]["x"]), float(_plan_fabricator[i]["y"])).distance_to(pos) <= 8.0:
			_plan_fabricator.remove_at(i)
		else:
			i += 1
	_simpan_fabricator_plan()
	var entry_fab := {"x": pos.x, "y": pos.y, "hp": hp_maks, "craft": _fabricator_pemain_default()}
	_fabricator_pemain_bersihkan(entry_fab)
	_fabricator_pemain.append(entry_fab)
	_simpan_fabricator_pemain()
	_hantar_inventori(id)
	for kid in _klien.keys():
		var cid := int(kid)
		if _klien[cid].get("siap", false):
			_hantar(cid, {"type": "kesan", "kesan": "fabricator_bina", "x": pos.x, "y": pos.y, "hp": hp_maks})
			_hantar(cid, {"type": "kesan", "kesan": "fabricator_plan_hapus", "x": pos.x, "y": pos.y})
	_hantar_fabricator_pemain_state(entry_fab)


func _fabricator_repair(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var fab: Node = null
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if not bool(n.get_meta("server_spawned", false)):
				continue
			if str(n.get("nama_stesen")) != "Fabricator":
				continue
			if (n as Node2D).global_position.distance_to(pos) <= 8.0:
				fab = n
				break
	if fab == null:
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((fab as Node2D).global_position) > 200.0:
			return
	if not RepairStrukturRef.rosak(fab):
		return
	var kos := RepairStrukturRef.kos_repair(fab)
	for d in kos:
		if _inventori_bilangan(email, str(d.get("id", ""))) < int(d.get("diperlukan", 0)):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup"})
			return
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d.get("id", "")), int(d.get("diperlukan", 0))):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik.get("diperlukan", 0)))
			_hantar_inventori(id)
			return
	var hp_maks := RepairStrukturRef.hp_maks(fab)
	fab.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	for s in _fabricator_pemain:
		if Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to(pos) <= 8.0:
			s["hp"] = hp_maks
	_simpan_fabricator_pemain()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "fabricator_hp", "x": pos.x, "y": pos.y, "hp": hp_maks})


func _fabricator_demolish(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var fab: Node = null
	var tanpa_meta := false
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if str(n.get("nama_stesen")) != "Fabricator":
				continue
			if (n as Node2D).global_position.distance_to(pos) > 8.0:
				continue
			if not bool(n.get_meta("server_spawned", false)):
				tanpa_meta = true
				continue
			fab = n
			break
	if fab == null:
		_hantar(id, {"type": "ralat", "mesej": "bukan struktur server" if tanpa_meta else "nod tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((fab as Node2D).global_position) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var damaged := RepairStrukturRef.rosak(fab)
	if not damaged:
		var kos := FabricatorActualRef.kos_bina_data()
		for bahan in kos:
			var item := {
				"id": str(bahan.get("id", "")),
				"nama": str(bahan.get("nama", "")),
				"ikon_path": str(bahan.get("ikon_path", "")),
				"scene_path": str(bahan.get("scene_path", "")),
			}
			_inventori_tambah(email, item, int(bahan.get("jumlah", 0)))
	PowerGrid.nyahdaftar_perabot(fab)
	var spos := (fab as Node2D).global_position
	fab.queue_free()
	var i := 0
	while i < _fabricator_pemain.size():
		if Vector2(float(_fabricator_pemain[i]["x"]), float(_fabricator_pemain[i]["y"])).distance_to(spos) <= 8.0:
			_fabricator_pemain.remove_at(i)
		else:
			i += 1
	_simpan_fabricator_pemain()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "fabricator_hapus", "x": spos.x, "y": spos.y, "rosak": damaged})
	PowerGrid.tanda_kotor_semua("fabricator_demolish")


func _fabricator_aksi(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	if data.has("x") and data.has("y"):
		var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
		var s := _fabricator_pemain_cari(pos)
		if not s.is_empty():
			_fabricator_pemain_aksi(id, data, pos, s, email)
			return
	_hantar(id, {"type": "ralat", "mesej": "fabrikator tiada"})


# ==========================================================
# KITCHEN DIKONGSI (server-authoritative)
# ==========================================================
func _kitchen_plan(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for p in _plan_kitchen:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			return
	_plan_kitchen.append({"x": pos.x, "y": pos.y})
	_simpan_kitchen_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "kitchen_plan", "x": pos.x, "y": pos.y})

func _kitchen_plan_hapus(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var i := 0
	while i < _plan_kitchen.size():
		if Vector2(float(_plan_kitchen[i]["x"]), float(_plan_kitchen[i]["y"])).distance_to(pos) <= 8.0:
			_plan_kitchen.remove_at(i)
		else:
			i += 1
	_simpan_kitchen_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "kitchen_plan_hapus", "x": pos.x, "y": pos.y})

func _kitchen_pemain_cari(pos: Vector2) -> Dictionary:
	for s in _kitchen_pemain:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		if Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to(pos) <= 8.0:
			return s
	return {}

func _kitchen_pemain_default() -> Dictionary:
	return {"resipi": 0, "kuantiti": 1, "sedang": false, "berhenti": false, "baki": 0, "jumlah": 0, "unit_selesai": 0, "masa": 0.0, "hasil": []}

func _kitchen_pemain_bersihkan(s: Dictionary) -> void:
	if typeof(s.get("craft", null)) == TYPE_DICTIONARY:
		for k in (s.get("craft", {}) as Dictionary).keys():
			if not s.has(k) or (k == "hasil" and typeof(s.get(k, null)) != TYPE_ARRAY):
				s[k] = (s.get("craft", {}) as Dictionary)[k]
	var def := _kitchen_pemain_default()
	for k in def.keys():
		if not s.has(k):
			s[k] = def[k]
	if not s.has("has_power"):
		s["has_power"] = true
	var r: int = _kitchen_resipi_sah(int(s.get("resipi", 0)))
	s["resipi"] = r
	s["kuantiti"] = clampi(int(s.get("kuantiti", 1)), 1, 99)
	s["sedang"] = bool(s.get("sedang", false))
	s["berhenti"] = bool(s.get("berhenti", false))
	s["baki"] = maxi(0, int(s.get("baki", 0)))
	s["jumlah"] = maxi(0, int(s.get("jumlah", 0)))
	s["unit_selesai"] = maxi(0, int(s.get("unit_selesai", 0)))
	s["masa"] = clampf(float(s.get("masa", 0.0)), 0.0, MASA_LEBUR_KITCHEN)
	var hasil: Array = []
	var mentah = s.get("hasil", [])
	if typeof(mentah) == TYPE_ARRAY:
		for e in mentah:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var id := str(e.get("id", ""))
			var k2 := int(e.get("kuantiti", 0))
			if id == "" or id == "<null>" or k2 <= 0:
				continue
			var sedia := false
			for g in hasil:
				if str(g.get("id", "")) == id:
					g["kuantiti"] = int(g.get("kuantiti", 0)) + k2
					sedia = true
					break
			if not sedia and hasil.size() < SAIZ_SLOT_SMELTER:
				hasil.append({"id": id, "nama": str(e.get("nama", "Item")), "ikon": str(e.get("ikon", "")), "scene_path": str(e.get("scene_path", "")), "kuantiti": k2})
	s["hasil"] = hasil
	if not bool(s.get("sedang", false)):
		s["baki"] = 0
		s["jumlah"] = 0
		s["unit_selesai"] = 0
		s["masa"] = 0.0
	var craft := _kitchen_pemain_default()
	for k in craft.keys():
		craft[k] = s.get(k, craft[k])
	s["craft"] = craft

func _kitchen_pemain_data(s: Dictionary) -> Dictionary:
	_kitchen_pemain_bersihkan(s)
	var keadaan := {
		"resipi": int(s.get("resipi", 0)),
		"kuantiti": int(s.get("kuantiti", 1)),
		"sedang": bool(s.get("sedang", false)),
		"berhenti": bool(s.get("berhenti", false)),
		"baki": int(s.get("baki", 0)),
		"jumlah": int(s.get("jumlah", 0)),
		"unit_selesai": int(s.get("unit_selesai", 0)),
		"hasil": (s.get("hasil", []) as Array).duplicate(true),
		"has_power": bool(s.get("has_power", true)),
	}
	var masa: float = clampf(float(s.get("masa", 0.0)), 0.0, MASA_LEBUR_KITCHEN)
	keadaan["progres"] = clampf(masa / MASA_LEBUR_KITCHEN, 0.0, 1.0)
	return {"type": "kesan", "kesan": "kitchen_state", "x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "keadaan": keadaan}

func _hantar_kitchen_pemain_state(s: Dictionary) -> void:
	var data := _kitchen_pemain_data(s)
	for id in _klien.keys():
		if _klien[id].get("siap", false):
			_hantar(int(id), data)

func _hantar_kitchen_pemain_state_kepada(id: int, s: Dictionary) -> void:
	_hantar(id, _kitchen_pemain_data(s))

func _mula_unit_kitchen(keadaan: Dictionary) -> bool:
	var resipi: Dictionary = KITCHEN_RESIPI[_kitchen_resipi_sah(int(keadaan.get("resipi", 0)))]
	if not _ada_ruang_untuk(keadaan, resipi.get("keluaran", [])):
		return false
	if not _tolak_bahan_satu_unit_smelter(keadaan, resipi):
		return false
	keadaan["sedang"] = true
	keadaan["masa"] = 0.0
	return true

func _kitchen_pemain_nod(s: Dictionary) -> Node2D:
	if _dunia == null or not is_instance_valid(_dunia):
		return null
	var pos := Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0)))
	for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if str(n.get("nama_stesen")) != "Kitchen":
			continue
		if (n as Node2D).global_position.distance_to(pos) <= 8.0:
			return n as Node2D
	return null

func _kitchen_pemain_ada_kuasa(s: Dictionary) -> bool:
	var nod := _kitchen_pemain_nod(s)
	if nod == null:
		return true
	if "has_power" in nod:
		return bool(nod.has_power)
	return true

func _tick_kitchen_pemain(delta: float) -> void:
	if _dunia != null and is_instance_valid(_dunia):
		PowerGrid.proses(_dunia.get_tree())
	var ada_perubahan := false
	var ada_sedang := false
	for s in _kitchen_pemain:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		_kitchen_pemain_bersihkan(s)
		if bool(s.get("sedang", false)) and not _kitchen_pemain_ada_kuasa(s):
			s["sedang"] = false
			s["berhenti"] = false
			s["baki"] = 0
			s["jumlah"] = 0
			s["unit_selesai"] = 0
			s["masa"] = 0.0
			ada_perubahan = true
			continue
		if not bool(s.get("sedang", false)):
			continue
		var resipi: Dictionary = KITCHEN_RESIPI[_kitchen_resipi_sah(int(s.get("resipi", 0)))]
		var masa_lalu: float = float(s.get("masa", 0.0)) + delta * MASA_LEBUR_KITCHEN_KADAR
		while masa_lalu >= MASA_LEBUR_KITCHEN and bool(s.get("sedang", false)):
			masa_lalu -= MASA_LEBUR_KITCHEN
			var siap := true
			for produk in resipi.get("keluaran", []):
				if not _masukkan_hasil_smelter(s, produk):
					siap = false
					break
			if not siap:
				s["sedang"] = false
				s["berhenti"] = false
				s["baki"] = 0
				s["jumlah"] = 0
				s["unit_selesai"] = 0
				s["masa"] = 0.0
				ada_perubahan = true
				break
			s["baki"] = maxi(0, int(s.get("baki", 0)) - 1)
			s["unit_selesai"] = int(s.get("unit_selesai", 0)) + 1
			if int(s["baki"]) > 0:
				if bool(s.get("berhenti", false)):
					s["baki"] = 0
				elif _mula_unit_kitchen(s):
					ada_perubahan = true
					continue
				else:
					s["baki"] = 0
			s["sedang"] = false
			s["berhenti"] = false
			s["masa"] = 0.0
			s["jumlah"] = 0
			s["unit_selesai"] = 0
			masa_lalu = 0.0
			ada_perubahan = true
			break
		if bool(s.get("sedang", false)):
			s["masa"] = clampf(masa_lalu, 0.0, MASA_LEBUR_KITCHEN)
			ada_sedang = true
		else:
			s["masa"] = 0.0
	for s in _kitchen_pemain:
		if typeof(s) == TYPE_DICTIONARY:
			s["has_power"] = _kitchen_pemain_ada_kuasa(s)
			_kitchen_pemain_bersihkan(s)
	var perlu_simpan := ada_perubahan
	if ada_sedang:
		_masa_simpan_craft += delta
		if _masa_simpan_craft >= 1.0:
			_masa_simpan_craft = 0.0
			perlu_simpan = true
	else:
		_masa_simpan_craft = 0.0
	if perlu_simpan:
		_simpan_kitchen_pemain()
	if ada_perubahan:
		for s in _kitchen_pemain:
			if typeof(s) == TYPE_DICTIONARY:
				_hantar_kitchen_pemain_state(s)

func _kitchen_pemain_aksi(id: int, data: Dictionary, pos: Vector2, s: Dictionary, email: String) -> void:
	_kitchen_pemain_bersihkan(s)
	var aksi := str(data.get("aksi", ""))
	if aksi == "sync":
		_hantar_kitchen_pemain_state_kepada(id, s)
		return
	var resipi: int = _kitchen_resipi_sah(int(data.get("resipi", s.get("resipi", 0))))
	if aksi == "pilih_resipi" or aksi == "kuantiti":
		if not bool(s.get("sedang", false)):
			if resipi != int(s.get("resipi", 0)):
				s["resipi"] = resipi
				s["kuantiti"] = 1
			elif aksi == "kuantiti":
				s["kuantiti"] = clampi(int(data.get("kuantiti", s.get("kuantiti", 1))), 1, 99)
		_simpan_kitchen_pemain()
		_hantar_kitchen_pemain_state(s)
		return
	if aksi == "cancel":
		if bool(s.get("sedang", false)) and not bool(s.get("berhenti", false)):
			s["berhenti"] = true
		_simpan_kitchen_pemain()
		_hantar_kitchen_pemain_state(s)
		return
	if aksi == "ambil":
		var id_ambil := str(data.get("id", ""))
		var hasil: Array = s.get("hasil", [])
		for i in hasil.size():
			var e = hasil[i]
			if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != id_ambil:
				continue
			var banyak := int(e.get("kuantiti", 0))
			hasil.remove_at(i)
			s["hasil"] = hasil
			if banyak > 0:
				_inventori_tambah(email, {"id": id_ambil, "nama": str(e.get("nama", "Item")), "ikon_path": str(e.get("ikon", "")), "scene_path": str(e.get("scene_path", ""))}, banyak)
				_hantar_inventori(id)
		_simpan_kitchen_pemain()
		_hantar_kitchen_pemain_state(s)
		return
	if aksi == "craft":
		if bool(s.get("sedang", false)):
			return
		if resipi != int(s.get("resipi", 0)):
			s["resipi"] = resipi
			s["kuantiti"] = 1
		if not _kitchen_pemain_ada_kuasa(s):
			_simpan_kitchen_pemain()
			_hantar_kitchen_pemain_state(s)
			return
		var minta: int = clampi(int(data.get("kuantiti", s.get("kuantiti", 1))), 1, 99)
		s["kuantiti"] = minta
		var r: Dictionary = KITCHEN_RESIPI[resipi]
		var unit_kotak := 99
		for b in r.get("bahan", []):
			var perlu := maxi(1, int(b.get("kuantiti", 1)))
			unit_kotak = mini(unit_kotak, int(floor(float(_bilangan_jumlah(s, str(b.get("id", "")))) / float(perlu))))
		unit_kotak = maxi(0, unit_kotak)
		var unit_beg := 99
		for b in r.get("bahan", []):
			var perlu := maxi(1, int(b.get("kuantiti", 1)))
			unit_beg = mini(unit_beg, int(floor(float(_stok_inventori(email, str(b.get("id", "")))) / float(perlu))))
		unit_beg = maxi(0, unit_beg)
		var dapat: int = mini(minta, unit_kotak + unit_beg)
		if dapat <= 0 or not _ada_ruang_untuk(s, r.get("keluaran", [])):
			_simpan_kitchen_pemain()
			_hantar_kitchen_pemain_state(s)
			return
		var perlu_beg: int = maxi(0, dapat - unit_kotak)
		var semua_cukup := true
		for b in r.get("bahan", []):
			if _stok_inventori(email, str(b.get("id", ""))) < int(b.get("kuantiti", 1)) * perlu_beg:
				semua_cukup = false
				break
		if not semua_cukup:
			_hantar_inventori(id)
			_simpan_kitchen_pemain()
			_hantar_kitchen_pemain_state(s)
			return
		var ditolak: Array = []
		var perlu_jenis := 0
		for b in r.get("bahan", []):
			var id_b := str(b.get("id", ""))
			var jum := int(b.get("kuantiti", 1)) * perlu_beg
			if jum <= 0:
				continue
			perlu_jenis += 1
			if _tolak_bahan_inventori(email, id_b, jum):
				ditolak.append({"id": id_b, "jum": jum})
		if ditolak.size() < perlu_jenis:
			for b in r.get("bahan", []):
				var id_b := str(b.get("id", ""))
				if id_b == "":
					continue
				for d in ditolak:
					if str(d["id"]) == id_b and int(d["jum"]) > 0:
						_inventori_tambah(email, {"id": id_b, "nama": str(b.get("nama", "Item")), "ikon_path": str(b.get("ikon", "")), "scene_path": str(b.get("scene_path", ""))}, int(d["jum"]))
			_hantar_inventori(id)
			_simpan_kitchen_pemain()
			_hantar_kitchen_pemain_state(s)
			return
		for b in r.get("bahan", []):
			var id_b := str(b.get("id", ""))
			var jum := int(b.get("kuantiti", 1)) * perlu_beg
			if jum <= 0:
				continue
			_masukkan_hasil_smelter(s, {"id": id_b, "nama": str(b.get("nama", "Item")), "ikon": str(b.get("ikon", "")), "scene_path": str(b.get("scene_path", "")), "kuantiti": jum})
		s["jumlah"] = dapat
		s["baki"] = dapat
		s["unit_selesai"] = 0
		s["masa"] = 0.0
		if not _mula_unit_kitchen(s):
			s["baki"] = 0
			s["jumlah"] = 0
			s["sedang"] = false
		_hantar_inventori(id)
		_simpan_kitchen_pemain()
		_hantar_kitchen_pemain_state(s)
		return
	_hantar_kitchen_pemain_state_kepada(id, s)

func _kitchen_bina(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		_hantar(id, {"type": "ralat", "mesej": "email kosong"})
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	if _dunia == null or not is_instance_valid(_dunia):
		_hantar(id, {"type": "ralat", "mesej": "dunia tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(pos) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var ada_plan := false
	for p in _plan_kitchen:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			ada_plan = true
			break
	if not ada_plan:
		_hantar(id, {"type": "ralat", "mesej": "plan tiada"})
		return
	for s in _kitchen_pemain:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			_hantar(id, {"type": "ralat", "mesej": "tempat diduduki"})
			return
	var kos: Array = KitchenActualRef.kos_bina_data()
	for d in kos:
		if _inventori_bilangan(email, str(d["id"])) < int(d["jumlah"]):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup: " + str(d["id"])})
			return
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d["id"]), int(d["jumlah"])):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik["jumlah"]))
			_hantar_inventori(id)
			return
	var scene := load("res://scene/level_3/build_system/kitchen_table/KitchenTable_Actual.tscn") as PackedScene
	if scene == null:
		for d in kos:
			_inventori_tambah(email, d, int(d["jumlah"]))
		_hantar_inventori(id)
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var kc := scene.instantiate() as Node2D
	induk.add_child(kc)
	kc.global_position = pos
	kc.set_meta("server_spawned", true)
	var hp_maks := RepairStrukturRef.hp_maks(kc)
	kc.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	kc.set_meta(RepairStrukturRef.KUNCI_MAKS, hp_maks)
	var i := 0
	while i < _plan_kitchen.size():
		if Vector2(float(_plan_kitchen[i]["x"]), float(_plan_kitchen[i]["y"])).distance_to(pos) <= 8.0:
			_plan_kitchen.remove_at(i)
		else:
			i += 1
	_simpan_kitchen_plan()
	var entry_kc := {"x": pos.x, "y": pos.y, "hp": hp_maks, "craft": _kitchen_pemain_default()}
	_kitchen_pemain_bersihkan(entry_kc)
	_kitchen_pemain.append(entry_kc)
	_simpan_kitchen_pemain()
	_hantar_inventori(id)
	for kid in _klien.keys():
		var cid := int(kid)
		if _klien[cid].get("siap", false):
			_hantar(cid, {"type": "kesan", "kesan": "kitchen_bina", "x": pos.x, "y": pos.y, "hp": hp_maks})
			_hantar(cid, {"type": "kesan", "kesan": "kitchen_plan_hapus", "x": pos.x, "y": pos.y})
	_hantar_kitchen_pemain_state(entry_kc)

func _kitchen_repair(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var kc: Node = null
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if not bool(n.get_meta("server_spawned", false)):
				continue
			if str(n.get("nama_stesen")) != "Kitchen":
				continue
			if (n as Node2D).global_position.distance_to(pos) <= 8.0:
				kc = n
				break
	if kc == null:
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((kc as Node2D).global_position) > 200.0:
			return
	if not RepairStrukturRef.rosak(kc):
		return
	var kos := RepairStrukturRef.kos_repair(kc)
	for d in kos:
		if _inventori_bilangan(email, str(d.get("id", ""))) < int(d.get("diperlukan", 0)):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup"})
			return
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d.get("id", "")), int(d.get("diperlukan", 0))):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik.get("diperlukan", 0)))
			_hantar_inventori(id)
			return
	var hp_maks := RepairStrukturRef.hp_maks(kc)
	kc.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	for s in _kitchen_pemain:
		if Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to(pos) <= 8.0:
			s["hp"] = hp_maks
	_simpan_kitchen_pemain()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "kitchen_hp", "x": pos.x, "y": pos.y, "hp": hp_maks})

func _kitchen_demolish(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var kc: Node = null
	var tanpa_meta := false
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if str(n.get("nama_stesen")) != "Kitchen":
				continue
			if (n as Node2D).global_position.distance_to(pos) > 8.0:
				continue
			if not bool(n.get_meta("server_spawned", false)):
				tanpa_meta = true
				continue
			kc = n
			break
	if kc == null:
		_hantar(id, {"type": "ralat", "mesej": "bukan struktur server" if tanpa_meta else "nod tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((kc as Node2D).global_position) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var damaged := RepairStrukturRef.rosak(kc)
	if not damaged:
		var kos := KitchenActualRef.kos_bina_data()
		for bahan in kos:
			var item := {
				"id": str(bahan.get("id", "")),
				"nama": str(bahan.get("nama", "")),
				"ikon_path": str(bahan.get("ikon_path", "")),
				"scene_path": str(bahan.get("scene_path", "")),
			}
			_inventori_tambah(email, item, int(bahan.get("jumlah", 0)))
	PowerGrid.nyahdaftar_perabot(kc)
	var spos := (kc as Node2D).global_position
	kc.queue_free()
	var i := 0
	while i < _kitchen_pemain.size():
		if Vector2(float(_kitchen_pemain[i]["x"]), float(_kitchen_pemain[i]["y"])).distance_to(spos) <= 8.0:
			_kitchen_pemain.remove_at(i)
		else:
			i += 1
	_simpan_kitchen_pemain()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "kitchen_hapus", "x": spos.x, "y": spos.y, "rosak": damaged, "email": email})
	PowerGrid.tanda_kotor_semua("kitchen_demolish")

func _kitchen_aksi(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	if data.has("x") and data.has("y"):
		var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
		var s := _kitchen_pemain_cari(pos)
		if not s.is_empty():
			_kitchen_pemain_aksi(id, data, pos, s, email)
			return
	_hantar(id, {"type": "ralat", "mesej": "kitchen tiada"})

func _kitchen_set_hp(pos: Vector2, hp: int) -> void:
	for s in _kitchen_pemain:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			s["hp"] = hp
	var kc := _kitchen_pemain_nod({"x": pos.x, "y": pos.y})
	if kc != null:
		kc.set_meta(RepairStrukturRef.KUNCI_HP, hp)
	_simpan_kitchen_pemain()
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "kitchen_hp", "x": pos.x, "y": pos.y, "hp": hp})

func _kitchen_hancur_server(pos: Vector2) -> void:
	var nod: Node = null
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if not bool(n.get_meta("server_spawned", false)):
				continue
			if str(n.get("nama_stesen")) != "Kitchen":
				continue
			if (n as Node2D).global_position.distance_to(pos) <= 8.0:
				nod = n
				break
	if nod != null:
		PowerGrid.nyahdaftar_perabot(nod)
		if not nod.is_queued_for_deletion():
			nod.queue_free()
	var i := 0
	while i < _kitchen_pemain.size():
		if Vector2(float(_kitchen_pemain[i]["x"]), float(_kitchen_pemain[i]["y"])).distance_to(pos) <= 8.0:
			_kitchen_pemain.remove_at(i)
		else:
			i += 1
	_simpan_kitchen_pemain()
	PowerGrid.tanda_kotor_semua("kitchen_hancur")
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "kitchen_hapus", "x": pos.x, "y": pos.y, "rosak": true})

func _smelter_plan(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for p in _plan_smelter:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			return
	_plan_smelter.append({"x": pos.x, "y": pos.y})
	_simpan_smelter_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "smelter_plan", "x": pos.x, "y": pos.y})

func _smelter_plan_hapus(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var i := 0
	while i < _plan_smelter.size():
		if Vector2(float(_plan_smelter[i]["x"]), float(_plan_smelter[i]["y"])).distance_to(pos) <= 8.0:
			_plan_smelter.remove_at(i)
		else:
			i += 1
	_simpan_smelter_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "smelter_plan_hapus", "x": pos.x, "y": pos.y})


func _smelter_pemain_cari(pos: Vector2) -> Dictionary:
	for s in _smelter_pemain:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		if Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to(pos) <= 8.0:
			return s
	return {}

func _smelter_pemain_default() -> Dictionary:
	return {"resipi": 0, "kuantiti": 1, "sedang": false, "berhenti": false, "baki": 0, "jumlah": 0, "unit_selesai": 0, "masa": 0.0, "hasil": []}

func _smelter_pemain_bersihkan(s: Dictionary) -> void:
	# Gabung craft nested -> top-level (untuk entry lama/baru dimuat).
	if typeof(s.get("craft", null)) == TYPE_DICTIONARY:
		for k in (s.get("craft", {}) as Dictionary).keys():
			if not s.has(k) or (k == "hasil" and typeof(s.get(k, null)) != TYPE_ARRAY):
				s[k] = (s.get("craft", {}) as Dictionary)[k]
	var def := _smelter_pemain_default()
	for k in def.keys():
		if not s.has(k):
			s[k] = def[k]
	if not s.has("has_power"):
		s["has_power"] = true
	var r: int = _smelter_resipi_sah(int(s.get("resipi", 0)))
	s["resipi"] = r
	s["kuantiti"] = clampi(int(s.get("kuantiti", 1)), 1, 99)
	s["sedang"] = bool(s.get("sedang", false))
	s["berhenti"] = bool(s.get("berhenti", false))
	s["baki"] = maxi(0, int(s.get("baki", 0)))
	s["jumlah"] = maxi(0, int(s.get("jumlah", 0)))
	s["unit_selesai"] = maxi(0, int(s.get("unit_selesai", 0)))
	s["masa"] = clampf(float(s.get("masa", 0.0)), 0.0, MASA_LEBUR_SMELTER)
	var hasil: Array = []
	var mentah = s.get("hasil", [])
	if typeof(mentah) == TYPE_ARRAY:
		for e in mentah:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var id := str(e.get("id", ""))
			var k2 := int(e.get("kuantiti", 0))
			if id == "" or id == "<null>" or k2 <= 0:
				continue
			var sedia := false
			for g in hasil:
				if str(g.get("id", "")) == id:
					g["kuantiti"] = int(g.get("kuantiti", 0)) + k2
					sedia = true
					break
			if not sedia and hasil.size() < SAIZ_SLOT_SMELTER:
				hasil.append({"id": id, "nama": str(e.get("nama", "Item")), "ikon": str(e.get("ikon", "")), "scene_path": str(e.get("scene_path", "")), "kuantiti": k2})
	s["hasil"] = hasil
	if not bool(s.get("sedang", false)):
		s["baki"] = 0
		s["jumlah"] = 0
		s["unit_selesai"] = 0
		s["masa"] = 0.0
	# Kekal selari nested craft untuk simpan/snapshot.
	var craft := _smelter_pemain_default()
	for k in craft.keys():
		craft[k] = s.get(k, craft[k])
	s["craft"] = craft

func _smelter_pemain_data(s: Dictionary) -> Dictionary:
	_smelter_pemain_bersihkan(s)
	var keadaan := {
		"resipi": int(s.get("resipi", 0)),
		"kuantiti": int(s.get("kuantiti", 1)),
		"sedang": bool(s.get("sedang", false)),
		"berhenti": bool(s.get("berhenti", false)),
		"baki": int(s.get("baki", 0)),
		"jumlah": int(s.get("jumlah", 0)),
		"unit_selesai": int(s.get("unit_selesai", 0)),
		"hasil": (s.get("hasil", []) as Array).duplicate(true),
		"has_power": bool(s.get("has_power", true)),
	}
	var masa: float = clampf(float(s.get("masa", 0.0)), 0.0, MASA_LEBUR_SMELTER)
	keadaan["progres"] = clampf(masa / MASA_LEBUR_SMELTER, 0.0, 1.0)
	return {"type": "kesan", "kesan": "smelter_state", "x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "keadaan": keadaan}

func _hantar_smelter_pemain_state(s: Dictionary) -> void:
	var data := _smelter_pemain_data(s)
	for id in _klien.keys():
		if _klien[id].get("siap", false):
			_hantar(int(id), data)

func _hantar_smelter_pemain_state_kepada(id: int, s: Dictionary) -> void:
	_hantar(id, _smelter_pemain_data(s))

func _mula_unit_smelter_pemain(s: Dictionary) -> bool:
	# Sama seperti base smelter: tolak SATU unit bahan daripada slot output
	# supaya bahan yang dipotong ikut kuantiti sebenar yang diminta.
	return _mula_unit_smelter(s)

func _smelter_pemain_nod(s: Dictionary) -> Node2D:
	if _dunia == null or not is_instance_valid(_dunia):
		return null
	var pos := Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0)))
	for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if (n as Node2D).global_position.distance_to(pos) <= 8.0:
			return n as Node2D
	return null

func _smelter_pemain_ada_kuasa(s: Dictionary) -> bool:
	var nod := _smelter_pemain_nod(s)
	if nod == null:
		return true
	if "has_power" in nod:
		return bool(nod.has_power)
	return true

func _tick_smelter_pemain(delta: float) -> void:
	if _dunia != null and is_instance_valid(_dunia):
		PowerGrid.proses(_dunia.get_tree())
	var ada_perubahan := false
	var ada_sedang := false
	for s in _smelter_pemain:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		_smelter_pemain_bersihkan(s)
		if bool(s.get("sedang", false)) and not _smelter_pemain_ada_kuasa(s):
			s["sedang"] = false
			s["berhenti"] = false
			s["baki"] = 0
			s["jumlah"] = 0
			s["unit_selesai"] = 0
			s["masa"] = 0.0
			ada_perubahan = true
			continue
		if not bool(s.get("sedang", false)):
			continue
		var resipi: Dictionary = SMELTER_RESIPI[_smelter_resipi_sah(int(s.get("resipi", 0)))]
		var masa_lalu: float = float(s.get("masa", 0.0)) + delta * MASA_LEBUR_SMELTER_KADAR
		while masa_lalu >= MASA_LEBUR_SMELTER and bool(s.get("sedang", false)):
			masa_lalu -= MASA_LEBUR_SMELTER
			var siap := true
			for produk in resipi.get("keluaran", []):
				if not _masukkan_hasil_smelter(s, produk):
					siap = false
					break
			if not siap:
				s["sedang"] = false
				s["berhenti"] = false
				s["baki"] = 0
				s["jumlah"] = 0
				s["unit_selesai"] = 0
				s["masa"] = 0.0
				ada_perubahan = true
				break
			s["baki"] = maxi(0, int(s.get("baki", 0)) - 1)
			s["unit_selesai"] = int(s.get("unit_selesai", 0)) + 1
			if int(s["baki"]) > 0:
				if bool(s.get("berhenti", false)):
					s["baki"] = 0
				elif _mula_unit_smelter(s):
					ada_perubahan = true
					continue
				else:
					s["baki"] = 0
			s["sedang"] = false
			s["berhenti"] = false
			s["masa"] = 0.0
			s["jumlah"] = 0
			s["unit_selesai"] = 0
			masa_lalu = 0.0
			ada_perubahan = true
			break
		if bool(s.get("sedang", false)):
			s["masa"] = clampf(masa_lalu, 0.0, MASA_LEBUR_SMELTER)
			ada_sedang = true
			# jangan siar setiap frame; snapshot/kesan berkala cukup
		else:
			s["masa"] = 0.0
	for s in _smelter_pemain:
		if typeof(s) == TYPE_DICTIONARY:
			s["has_power"] = _smelter_pemain_ada_kuasa(s)
			_smelter_pemain_bersihkan(s)
	var perlu_simpan := ada_perubahan
	if ada_sedang:
		_masa_simpan_craft += delta
		if _masa_simpan_craft >= 1.0:
			_masa_simpan_craft = 0.0
			perlu_simpan = true
	else:
		_masa_simpan_craft = 0.0
	if perlu_simpan:
		_simpan_smelter_pemain()
	if ada_perubahan:
		for s in _smelter_pemain:
			if typeof(s) == TYPE_DICTIONARY:
				_hantar_smelter_pemain_state(s)

func _smelter_pemain_aksi(id: int, data: Dictionary, pos: Vector2, s: Dictionary, email: String) -> void:
	_smelter_pemain_bersihkan(s)
	var aksi := str(data.get("aksi", ""))
	if aksi == "sync":
		_hantar_smelter_pemain_state_kepada(id, s)
		return
	var resipi: int = _smelter_resipi_sah(int(data.get("resipi", s.get("resipi", 0))))
	if aksi == "pilih_resipi" or aksi == "kuantiti":
		if not bool(s.get("sedang", false)):
			if resipi != int(s.get("resipi", 0)):
				s["resipi"] = resipi
				s["kuantiti"] = 1
			elif aksi == "kuantiti":
				s["kuantiti"] = clampi(int(data.get("kuantiti", s.get("kuantiti", 1))), 1, 99)
		_simpan_smelter_pemain()
		_hantar_smelter_pemain_state(s)
		return
	if aksi == "cancel":
		if bool(s.get("sedang", false)) and not bool(s.get("berhenti", false)):
			s["berhenti"] = true
		_simpan_smelter_pemain()
		_hantar_smelter_pemain_state(s)
		return
	if aksi == "ambil":
		var id_ambil := str(data.get("id", ""))
		var hasil: Array = s.get("hasil", [])
		for i in hasil.size():
			var e = hasil[i]
			if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != id_ambil:
				continue
			var banyak := int(e.get("kuantiti", 0))
			hasil.remove_at(i)
			s["hasil"] = hasil
			if banyak > 0:
				_inventori_tambah(email, {"id": id_ambil, "nama": str(e.get("nama", "Item")), "ikon_path": str(e.get("ikon", "")), "scene_path": str(e.get("scene_path", ""))}, banyak)
				_hantar_inventori(id)
		_simpan_smelter_pemain()
		_hantar_smelter_pemain_state(s)
		return
		_hantar_smelter_pemain_state_kepada(id, s)
		return
	if aksi == "craft":
		if bool(s.get("sedang", false)):
			return
		if resipi != int(s.get("resipi", 0)):
			s["resipi"] = resipi
			s["kuantiti"] = 1
		if not _smelter_pemain_ada_kuasa(s):
			_simpan_smelter_pemain()
			_hantar_smelter_pemain_state(s)
			return
		var minta: int = clampi(int(data.get("kuantiti", s.get("kuantiti", 1))), 1, 99)
		s["kuantiti"] = minta
		var r: Dictionary = SMELTER_RESIPI[resipi]
		# Kira bahan dalam kotak output dahulu, kemudian tambah beg pemain.
		var unit_kotak := 99
		for b in r.get("bahan", []):
			var perlu := maxi(1, int(b.get("kuantiti", 1)))
			unit_kotak = mini(unit_kotak, int(floor(float(_bilangan_jumlah(s, str(b.get("id", "")))) / float(perlu))))
		unit_kotak = maxi(0, unit_kotak)
		var unit_beg := 99
		for b in r.get("bahan", []):
			var perlu := maxi(1, int(b.get("kuantiti", 1)))
			unit_beg = mini(unit_beg, int(floor(float(_stok_inventori(email, str(b.get("id", "")))) / float(perlu))))
		unit_beg = maxi(0, unit_beg)
		var dapat: int = mini(minta, unit_kotak + unit_beg)
		if dapat <= 0 or not _ada_ruang_untuk(s, r.get("keluaran", [])):
			_simpan_smelter_pemain()
			_hantar_smelter_pemain_state(s)
			return
		# Guna bahan yang sudah ada dalam kotak dahulu; tarik baki dari beg.
		var perlu_beg: int = maxi(0, dapat - unit_kotak)
		var semua_cukup := true
		for b in r.get("bahan", []):
			if _stok_inventori(email, str(b.get("id", ""))) < int(b.get("kuantiti", 1)) * perlu_beg:
				semua_cukup = false
				break
		if not semua_cukup:
			_hantar_inventori(id)
			_simpan_smelter_pemain()
			_hantar_smelter_pemain_state(s)
			return
		var ditolak: Array = []
		var perlu_jenis := 0
		for b in r.get("bahan", []):
			var id_b := str(b.get("id", ""))
			var jum := int(b.get("kuantiti", 1)) * perlu_beg
			if jum <= 0:
				continue
			perlu_jenis += 1
			if _tolak_bahan_inventori(email, id_b, jum):
				ditolak.append({"id": id_b, "jum": jum})
		if ditolak.size() < perlu_jenis:
			for b in r.get("bahan", []):
				var id_b := str(b.get("id", ""))
				if id_b == "":
					continue
				for d in ditolak:
					if str(d["id"]) == id_b and int(d["jum"]) > 0:
						_inventori_tambah(email, {"id": id_b, "nama": str(b.get("nama", "Item")), "ikon_path": str(b.get("ikon", "")), "scene_path": str(b.get("scene_path", ""))}, int(d["jum"]))
			_hantar_inventori(id)
			_simpan_smelter_pemain()
			_hantar_smelter_pemain_state(s)
			return
		for b in r.get("bahan", []):
			var id_b := str(b.get("id", ""))
			var jum := int(b.get("kuantiti", 1)) * perlu_beg
			if jum <= 0:
				continue
			_masukkan_hasil_smelter(s, {"id": id_b, "nama": str(b.get("nama", "Item")), "ikon": str(b.get("ikon", "")), "scene_path": str(b.get("scene_path", "")), "kuantiti": jum})
		s["jumlah"] = dapat
		s["baki"] = dapat
		s["unit_selesai"] = 0
		s["masa"] = 0.0
		if not _mula_unit_smelter(s):
			s["baki"] = 0
			s["jumlah"] = 0
			s["sedang"] = false
		_hantar_inventori(id)
		_simpan_smelter_pemain()
		_hantar_smelter_pemain_state(s)
		return
	_hantar_smelter_pemain_state_kepada(id, s)

func _smelter_bina(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		_hantar(id, {"type": "ralat", "mesej": "email kosong"})
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	if _dunia == null or not is_instance_valid(_dunia):
		_hantar(id, {"type": "ralat", "mesej": "dunia tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(pos) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	# plan mesti wujud
	var ada_plan := false
	for p in _plan_smelter:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			ada_plan = true
			break
	if not ada_plan:
		_hantar(id, {"type": "ralat", "mesej": "plan tiada"})
		return
	for s in _smelter_pemain:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			_hantar(id, {"type": "ralat", "mesej": "tempat diduduki"})
			return
	var kos: Array = SmelterActualRef.kos_bina_data()
	for d in kos:
		if _inventori_bilangan(email, str(d["id"])) < int(d["jumlah"]):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup: " + str(d["id"])})
			return
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d["id"]), int(d["jumlah"])):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik["jumlah"]))
			_hantar_inventori(id)
			return
	var scene := load("res://scene/level_3/build_system/smelter/Smelter_Actual.tscn") as PackedScene
	if scene == null:
		for d in kos:
			_inventori_tambah(email, d, int(d["jumlah"]))
		_hantar_inventori(id)
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var smelter := scene.instantiate() as Node2D
	induk.add_child(smelter)
	smelter.global_position = pos
	smelter.set_meta("server_spawned", true)
	var hp_maks := RepairStrukturRef.hp_maks(smelter)
	smelter.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	smelter.set_meta(RepairStrukturRef.KUNCI_MAKS, hp_maks)
	# buang plan
	var i := 0
	while i < _plan_smelter.size():
		if Vector2(float(_plan_smelter[i]["x"]), float(_plan_smelter[i]["y"])).distance_to(pos) <= 8.0:
			_plan_smelter.remove_at(i)
		else:
			i += 1
	_simpan_smelter_plan()
	_smelter_pemain.append({"x": pos.x, "y": pos.y, "hp": hp_maks, "craft": _smelter_pemain_default()})
	var entry_smelter: Dictionary = _smelter_pemain[_smelter_pemain.size() - 1]
	_smelter_pemain_bersihkan(entry_smelter)
	_simpan_smelter_pemain()
	_hantar_inventori(id)
	for kid in _klien.keys():
		var cid := int(kid)
		if _klien[cid].get("siap", false):
			_hantar(cid, {"type": "kesan", "kesan": "smelter_bina", "x": pos.x, "y": pos.y, "hp": hp_maks, "email": email, "craft": entry_smelter.get("craft", _smelter_pemain_default())})
			_hantar(cid, {"type": "kesan", "kesan": "smelter_plan_hapus", "x": pos.x, "y": pos.y})
	# Tolak state awal supaya klien nampak paparan betul serta-merta.
	_hantar_smelter_pemain_state(entry_smelter)


func _smelter_demolish(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var smelter: Node = null
	var tanpa_meta := false
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if str(n.get("nama_stesen")) != "Smelter":
				continue
			if (n as Node2D).global_position.distance_to(pos) > 8.0:
				continue
			if not bool(n.get_meta("server_spawned", false)):
				tanpa_meta = true
				continue
			smelter = n
			break
	if smelter == null:
		_hantar(id, {"type": "ralat", "mesej": "bukan struktur server" if tanpa_meta else "nod tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((smelter as Node2D).global_position) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var damaged := RepairStrukturRef.rosak(smelter)
	if not damaged:
		var kos := SmelterActualRef.kos_bina_data()
		for bahan in kos:
			var item := {
				"id": str(bahan.get("id", "")),
				"nama": str(bahan.get("nama", "")),
				"ikon_path": str(bahan.get("ikon_path", "")),
				"scene_path": str(bahan.get("scene_path", "")),
			}
			_inventori_tambah(email, item, int(bahan.get("jumlah", 0)))
	PowerGrid.nyahdaftar_perabot(smelter)
	var spos := (smelter as Node2D).global_position
	smelter.queue_free()
	var i := 0
	while i < _smelter_pemain.size():
		if Vector2(float(_smelter_pemain[i]["x"]), float(_smelter_pemain[i]["y"])).distance_to(spos) <= 8.0:
			_smelter_pemain.remove_at(i)
		else:
			i += 1
	_simpan_smelter_pemain()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "smelter_hapus", "x": spos.x, "y": spos.y, "rosak": damaged, "email": email})
	PowerGrid.tanda_kotor_semua("smelter_demolish")

func _solar_plan(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for p in _plan_solar:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			return
	_plan_solar.append({"x": pos.x, "y": pos.y})
	_simpan_solar_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "solar_plan", "x": pos.x, "y": pos.y})

func _solar_set_hp(pos: Vector2, hp: int) -> void:
	for s in _solar:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			s["hp"] = hp
	_simpan_solar()
	for cid in _klien.keys():
		if _klien[cid]["siap"]:
			_hantar(cid, {"type": "kesan", "kesan": "solar_hp", "x": pos.x, "y": pos.y, "hp": hp})

func _solar_hancur_server(pos: Vector2) -> void:
	# Buang dari state.
	var i := 0
	while i < _solar.size():
		if Vector2(float(_solar[i]["x"]), float(_solar[i]["y"])).distance_to(pos) <= 8.0:
			_solar.remove_at(i)
		else:
			i += 1
	_simpan_solar()
	PowerGrid.tanda_kotor_semua("solar_hancur")
	_hantar_power()
	for cid in _klien.keys():
		if _klien[cid]["siap"]:
			_hantar(cid, {"type": "kesan", "kesan": "solar_hapus", "x": pos.x, "y": pos.y, "rosak": true})

func _solar_repair(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var solar: Node = null
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("SolarModule"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if (n as Node2D).global_position.distance_to(pos) <= 8.0:
				solar = n
				break
	if solar == null:
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((solar as Node2D).global_position) > 200.0:
			return
	if not RepairStrukturRef.rosak(solar):
		return
	var kos := RepairStrukturRef.kos_repair(solar)
	for d in kos:
		if _inventori_bilangan(email, str(d.get("id", ""))) < int(d.get("diperlukan", 0)):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup"})
			return
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d.get("id", "")), int(d.get("diperlukan", 0))):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik.get("diperlukan", 0)))
			_hantar_inventori(id)
			return
	var hp_maks := RepairStrukturRef.hp_maks(solar)
	solar.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	# Simpan HP ke state.
	for s in _solar:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			s["hp"] = hp_maks
	_simpan_solar()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid]["siap"]:
			_hantar(cid, {"type": "kesan", "kesan": "solar_hp", "x": pos.x, "y": pos.y, "hp": hp_maks})

func _solar_demolish(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var solar: Node = null
	var tanpa_meta := false
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("SolarModule"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if (n as Node2D).global_position.distance_to(pos) > 8.0:
				continue
			if not bool(n.get_meta("server_spawned", false)):
				tanpa_meta = true
				continue
			solar = n
			break
	if solar == null:
		_hantar(id, {"type": "ralat", "mesej": "bukan struktur server" if tanpa_meta else "nod tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((solar as Node2D).global_position) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var damaged := RepairStrukturRef.rosak(solar)
	if not damaged:
		var kos := BahanBinaan.bahan_binaan(solar)
		for bahan in kos:
			if typeof(bahan) != TYPE_DICTIONARY:
				continue
			var item := {
				"id": str(bahan.get("id", "")),
				"nama": str(bahan.get("nama", "")),
				"ikon_path": "",
				"scene_path": str(bahan.get("scene_path", "")),
			}
			var d2 := {}
			for kd in SolarActualRef.kos_bina_data():
				if str(kd.get("id", "")) == str(bahan.get("id", "")):
					d2 = kd
					break
			if not d2.is_empty():
				item["ikon_path"] = str(d2.get("ikon_path", ""))
			_inventori_tambah(email, item, int(bahan.get("diperlukan", 0)))
	PowerGrid.nyahdaftar_solar(solar)
	var spos := (solar as Node2D).global_position
	solar.queue_free()
	# Buang dari state.
	var i := 0
	while i < _solar.size():
		if Vector2(float(_solar[i]["x"]), float(_solar[i]["y"])).distance_to(spos) <= 8.0:
			_solar.remove_at(i)
		else:
			i += 1
	_simpan_solar()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid]["siap"]:
			_hantar(cid, {"type": "kesan", "kesan": "solar_hapus", "x": spos.x, "y": spos.y, "rosak": damaged})
	PowerGrid.tanda_kotor_semua("solar_demolish")
	_hantar_power()

func _solar_plan_hapus(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var i := 0
	while i < _plan_solar.size():
		if Vector2(float(_plan_solar[i]["x"]), float(_plan_solar[i]["y"])).distance_to(pos) <= 8.0:
			_plan_solar.remove_at(i)
		else:
			i += 1
	_simpan_solar_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "solar_plan_hapus", "x": pos.x, "y": pos.y})

func _solar_bina(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		_hantar(id, {"type": "ralat", "mesej": "email kosong"})
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	if _dunia == null or not is_instance_valid(_dunia):
		_hantar(id, {"type": "ralat", "mesej": "dunia tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(pos) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	for s in _solar:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			_hantar(id, {"type": "ralat", "mesej": "tempat diduduki"})
			return
	var kos: Array = SolarActualRef.kos_bina_data()
	for d in kos:
		if _inventori_bilangan(email, str(d["id"])) < int(d["jumlah"]):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup: " + str(d["id"])})
			return
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d["id"]), int(d["jumlah"])):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik["jumlah"]))
			_hantar_inventori(id)
			return
	var scene := load("res://scene/level_3/build_system/SolarModule/SolarModuleActual.tscn") as PackedScene
	if scene == null:
		for d in kos:
			_inventori_tambah(email, d, int(d["jumlah"]))
		_hantar_inventori(id)
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var solar := scene.instantiate() as Node2D
	induk.add_child(solar)
	solar.global_position = pos
	solar.set_meta("server_spawned", true)
	var hp_maks := 2
	if RepairStrukturRef != null:
		hp_maks = RepairStrukturRef.hp_maks(solar)
	solar.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	solar.set_meta(RepairStrukturRef.KUNCI_MAKS, hp_maks)
	for cid in _klien.keys():
		if _klien[cid]["siap"]:
			_hantar(cid, {"type": "kesan", "kesan": "solar_bina", "x": pos.x, "y": pos.y, "hp": hp_maks})
	_hantar_inventori(id)
	_solar.append({"x": pos.x, "y": pos.y, "hp": hp_maks})
	_simpan_solar()
	# Buang plan solar jika ada pada posisi ini.
	var i := 0
	while i < _plan_solar.size():
		if Vector2(float(_plan_solar[i]["x"]), float(_plan_solar[i]["y"])).distance_to(pos) <= 8.0:
			_plan_solar.remove_at(i)
		else:
			i += 1
	_simpan_solar_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "solar_plan_hapus", "x": pos.x, "y": pos.y})
	PowerGrid.tanda_kotor_semua("solar_bina")
	_hantar_power()

func _inverter_plan(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	# Elak duplikat
	for p in _plan_inverter:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			return
	_plan_inverter.append({"x": pos.x, "y": pos.y})
	_simpan_plan()
	# Siar ke semua klien
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "inverter_plan", "x": pos.x, "y": pos.y})

func _hapus_plan_pada(pos: Vector2) -> void:
	var i := 0
	var buang := false
	while i < _plan_inverter.size():
		if Vector2(float(_plan_inverter[i]["x"]), float(_plan_inverter[i]["y"])).distance_to(pos) <= 8.0:
			_plan_inverter.remove_at(i)
			buang = true
		else:
			i += 1
	if buang:
		_simpan_plan()
		for cid in _klien.keys():
			if _klien[cid]["siap"]:
				_hantar(int(cid), {"type": "kesan", "kesan": "inverter_plan_hapus", "x": pos.x, "y": pos.y})

func _inverter_plan_hapus(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var i := 0
	while i < _plan_inverter.size():
		if Vector2(float(_plan_inverter[i]["x"]), float(_plan_inverter[i]["y"])).distance_to(pos) <= 8.0:
			_plan_inverter.remove_at(i)
		else:
			i += 1
	_simpan_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "inverter_plan_hapus", "x": pos.x, "y": pos.y})

func _inverter_bina(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		_hantar(id, {"type": "ralat", "mesej": "email kosong"})
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	if _dunia == null or not is_instance_valid(_dunia):
		_hantar(id, {"type": "ralat", "mesej": "dunia tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(pos) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	for n in _dunia.get_tree().get_nodes_in_group("PowerInverter"):
		if is_instance_valid(n) and n is Node2D and (n as Node2D).global_position.distance_to(pos) <= 8.0:
			_hantar(id, {"type": "ralat", "mesej": "tempat diduduki"})
			return
	var kos: Array = InverterActualRef.kos_bina_data()
	# Semak bahan dulu
	for d in kos:
		if _inventori_bilangan(email, str(d["id"])) < int(d["jumlah"]):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup: " + str(d["id"])})
			return
	# Tolak bahan (sumber kos sama dengan singleplayer)
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d["id"]), int(d["jumlah"])):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik["jumlah"]))
			_hantar_inventori(id)
			return
	var scene := load("res://scene/level_3/build_system/PowerInverter/PowerInverterActual.tscn") as PackedScene
	if scene == null:
		for d in kos:
			_inventori_tambah(email, d, int(d["jumlah"]))
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var inv := scene.instantiate() as Node2D
	induk.add_child(inv)
	inv.global_position = pos
	inv.set_meta("server_spawned", true)
	for cid in _klien.keys():
		if _klien[cid]["siap"]:
			_hantar(cid, {"type": "kesan", "kesan": "inverter_bina", "x": pos.x, "y": pos.y})
	_hantar_inventori(id)
	_hapus_plan_pada(pos)
	_simpan_inverter()

func _inverter_repair(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var inv: Node = null
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("PowerInverter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if (n as Node2D).global_position.distance_to(pos) <= 8.0:
				inv = n
				break
	if inv == null:
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((inv as Node2D).global_position) > 200.0:
			return
	if not RepairStrukturRef.rosak(inv):
		return
	var kos := RepairStrukturRef.kos_repair(inv)
	for d in kos:
		if _inventori_bilangan(email, str(d.get("id", ""))) < int(d.get("diperlukan", 0)):
			return
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d.get("id", "")), int(d.get("diperlukan", 0))):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik.get("diperlukan", 0)))
			_hantar_inventori(id)
			return
	var hp_maks := RepairStrukturRef.hp_maks(inv)
	inv.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	for cid in _klien.keys():
		if _klien[cid]["siap"]:
			_hantar(cid, {"type": "kesan", "kesan": "inverter_hp", "x": pos.x, "y": pos.y, "hp": hp_maks})

func _inverter_hancur_server(pos: Vector2) -> void:
	var inv: Node = null
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("PowerInverter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if not bool(n.get_meta("server_spawned", false)):
				continue
			if (n as Node2D).global_position.distance_to(pos) <= 8.0:
				inv = n
				break
	if inv != null:
		PowerGrid.nyahdaftar_inverter(inv)
		if not inv.is_queued_for_deletion():
			inv.queue_free()
	_simpan_inverter()
	PowerGrid.tanda_kotor_semua("inverter_hancur")
	_hantar_power()
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "inverter_hapus", "x": pos.x, "y": pos.y, "rosak": true})

func _inverter_demolish(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var inv: Node = null
	var tanpa_meta := false
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("PowerInverter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if (n as Node2D).global_position.distance_to(pos) > 8.0:
				continue
			if not bool(n.get_meta("server_spawned", false)):
				tanpa_meta = true
				continue
			inv = n
			break
	if inv == null:
		_hantar(id, {"type": "ralat", "mesej": "bukan struktur server" if tanpa_meta else "nod tiada"})
		return
	# Semak jarak pemain ke inverter.
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((inv as Node2D).global_position) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var damaged := RepairStrukturRef.rosak(inv)
	if not damaged:
		var kos := BahanBinaan.bahan_binaan(inv)
		for bahan in kos:
			if typeof(bahan) != TYPE_DICTIONARY:
				continue
			var item := {
				"id": str(bahan.get("id", "")),
				"nama": str(bahan.get("nama", "")),
				"ikon_path": "",
				"scene_path": str(bahan.get("scene_path", "")),
			}
			# ikon_path dari kos_bina_data jika ada
			var d2 := {}
			for kd in InverterActualRef.kos_bina_data():
				if str(kd.get("id", "")) == str(bahan.get("id", "")):
					d2 = kd
					break
			if not d2.is_empty():
				item["ikon_path"] = str(d2.get("ikon_path", ""))
			_inventori_tambah(email, item, int(bahan.get("diperlukan", 0)))
	PowerGrid.nyahdaftar_inverter(inv)
	var ipos := (inv as Node2D).global_position
	inv.queue_free()
	_simpan_inverter()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid]["siap"]:
			_hantar(cid, {"type": "kesan", "kesan": "inverter_hapus", "x": ipos.x, "y": ipos.y, "rosak": damaged})

# ==========================================================
# HP DAN TENAGA PEMAIN/BOT (NILAI RASMI SERVER, IKUT EMAIL)
# Formula sama dengan single player:
# - EnergyComponent.guna_gerak/guna_tembakan/langkah_regenerasi.
# - HealthComponent: HP Pill (+3), Protein Drink (+1), cooldown 5 s,
#   serap serangan dengan Magnetic Shield dahulu sebelum HP dikurangkan.
# Semua klien (pemain dan bot) hanya minta; server yang ubah dan simpan.
# ==========================================================

func _vital_lalai() -> Dictionary:
	return {
		"hp": HP_MAKS_LALAI, "max_hp": HP_MAKS_LALAI,
		"tenaga": TENAGA_MAKS_LALAI, "max_energy": TENAGA_MAKS_LALAI,
		"masa": 0, "baki_rehat": 0.0, "cooldown_pulih": 0.0,
		"gerak_tertunda": 0.0, "tembakan": 0, "mati": false,
	}

## Rekod vital untuk email (cipta baru jika tiada), sebagai rujukan kamus.
func _vital_email(email: String) -> Dictionary:
	if not _vital_klien.has(email) or typeof(_vital_klien[email]) != TYPE_DICTIONARY:
		var baru := _vital_lalai()
		baru["masa"] = Time.get_ticks_msec()
		_vital_klien[email] = baru
	var v: Dictionary = _vital_klien[email]
	v["hp"] = clampi(int(v.get("hp", HP_MAKS_LALAI)), 0, maxi(int(v.get("max_hp", HP_MAKS_LALAI)), 1))
	v["max_hp"] = maxi(int(v.get("max_hp", HP_MAKS_LALAI)), 1)
	v["tenaga"] = clampf(float(v.get("tenaga", TENAGA_MAKS_LALAI)), 0.0, maxf(float(v.get("max_energy", TENAGA_MAKS_LALAI)), 1.0))
	v["max_energy"] = maxf(float(v.get("max_energy", TENAGA_MAKS_LALAI)), 1.0)
	v["mati"] = int(v["hp"]) <= 0
	return v

func _vital_untuk(email: String) -> Dictionary:
	var v: Dictionary = _vital_email(email)
	return {
		"hp": int(v["hp"]), "max_hp": int(v["max_hp"]), "mati": bool(v["mati"]),
		"tenaga": float(v["tenaga"]), "max_energy": float(v["max_energy"]),
		"masa": int(v.get("masa", 0)),
	}

func _hantar_vital(id: int) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var v: Dictionary = _vital_email(email)
	_hantar(id, {"type": "vital", "vital": _vital_untuk(email)})
	# Gerak tertunda (kumpul 0.1 s di klien) dihantar serta-merta.
	if _klien.has(id):
		_klien[id]["vital_masa"] = int(v.get("masa", 0))

func _vital_kirim_bila_berubah(id: int, v: Dictionary) -> void:
	var baru := Time.get_ticks_msec()
	v["masa"] = baru
	_vital_kotor = true
	if not _klien.has(id) or not _klien[id].get("siap", false):
		return
	var klien: Dictionary = _klien[id]
	var lama := int(klien.get("vital_masa", 0))
	var tenaga_lama := float(klien.get("vital_tenaga", -999.0))
	var hp_lama := int(klien.get("vital_hp", -1))
	var perlu := baru - lama >= int(JARAK_VITAL * 1000.0) or absf(float(v["tenaga"]) - tenaga_lama) >= 0.05 or int(v["hp"]) != hp_lama
	if perlu:
		klien["vital_masa"] = baru
		klien["vital_tenaga"] = float(v["tenaga"])
		klien["vital_hp"] = int(v["hp"])
		_hantar(id, {"type": "vital", "vital": _vital_untuk(str(klien.get("email", "")))})

## Kadar cas tenaga untuk satu klien (sama dengan EnergyComponent._kira_kadar_cas).
## Asas PULIH_SESAAT; jika dekat Charging Station berkuasa (dalam radius_cas),
## guna kadar_cas stesen (5.0) — logik single player, tiada formula berasingan.
func _kadar_cas_untuk(id: int) -> float:
	var kadar := PULIH_SESAAT
	if not _klien.has(id):
		return kadar
	var pos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
	for stesen in get_tree().get_nodes_in_group("StesenCas"):
		if not is_instance_valid(stesen):
			continue
		if not bool(stesen.get("has_power")):
			continue
		var radius: float = float(stesen.get("radius_cas")) if stesen.get("radius_cas") != null else 30.0
		if pos.distance_to(stesen.global_position) <= radius:
			var kadar_stesen: float = float(stesen.get("kadar_cas")) if stesen.get("kadar_cas") != null else 5.0
			if kadar_stesen > kadar:
				kadar = kadar_stesen
	return kadar

func _tick_vital(delta: float) -> void:
	_masa_vital += delta
	if _masa_vital < 0.05:
		return
	var dt := _masa_vital
	_masa_vital = 0.0
	for id in _klien.keys():
		if not _klien.has(id):
			continue
		var email := _email_klien(id)
		if email == "" or not _klien[id].get("siap", false):
			continue
		var v: Dictionary = _vital_email(email)
		# Kumpul permintaan gerak tertunda (0.1 s di klien).
		var tertunda: float = float(v.get("gerak_tertunda", 0.0))
		if tertunda > 0.0:
			_vital_gerak(v, tertunda)
			v["gerak_tertunda"] = 0.0
		# Regen tenaga: formula EnergyComponent single player.
		if not bool(v.get("mati", false)) and float(v["tenaga"]) < float(v["max_energy"]):
			var rehat: float = float(v.get("baki_rehat", 0.0))
			if rehat > 0.0:
				rehat = maxf(rehat - dt, 0.0)
				v["baki_rehat"] = rehat
			else:
				var kadar := _kadar_cas_untuk(id)
				v["tenaga"] = minf(float(v["max_energy"]), float(v["tenaga"]) + kadar * dt)
		# Cooldown HP Pill / Protein Drink (5 s single player).
		if float(v.get("cooldown_pulih", 0.0)) > 0.0:
			v["cooldown_pulih"] = maxf(float(v["cooldown_pulih"]) - dt, 0.0)
		if _klien[id].get("siap", false):
			_vital_kirim_bila_berubah(id, v)

## Tolak tenaga gerak mengikut formula EnergyComponent.guna_gerak.
func _vital_gerak(v: Dictionary, delta: float) -> void:
	if bool(v.get("mati", false)):
		return
	var d: float = clampf(delta, 0.0, 1.0)
	if float(v["tenaga"]) <= 0.0:
		return
	v["tenaga"] = maxf(0.0, float(v["tenaga"]) - KOS_GERAK_SESAAT * d)
	v["baki_rehat"] = MASA_REHAT

func _vital_aksi(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var v: Dictionary = _vital_email(email)
	var aksi := str(data.get("aksi", ""))
	match aksi:
		"gerak":
			# Kumpul di server (0.1 s) untuk jimat mesej; had 0.15 s setiap batch.
			var d: float = clampf(float(data.get("delta", 0.0)), 0.0, 0.15)
			v["gerak_tertunda"] = float(v.get("gerak_tertunda", 0.0)) + d
		"tembakan":
			# Server sahkan tenaga; pulang nilai rasmi.
			var kos: float = float(data.get("kos", KOS_TEMBAKAN))
			if kos <= 0.0 or kos > 100.0:
				kos = KOS_TEMBAKAN
			if not bool(v.get("mati", false)) and float(v["tenaga"]) >= kos:
				v["tenaga"] = float(v["tenaga"]) - kos
				v["baki_rehat"] = MASA_REHAT
				v["tembakan"] = int(v.get("tembakan", 0)) + 1
			_vital_kirim_bila_berubah(id, v)
		"kerosakan":
			var jumlah: float = clampf(float(data.get("jumlah", 0.0)), 0.0, 100.0)
			if jumlah <= 0.0 or bool(v.get("mati", false)):
				return
			# Perisai magnetik: satu item menyerap satu serangan penuh (single player).
			var senarai: Array = _konteks_inventori_email(email)
			for i in senarai.size():
				var e = senarai[i]
				if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_MAGNETIC_SHIELD and int(e.get("kuantiti", 0)) > 0:
					e["kuantiti"] = int(e["kuantiti"]) - 1
					if int(e["kuantiti"]) <= 0:
						senarai.remove_at(i)
					_inventori_klien[email] = senarai
					_inventori_kotor = true
					_simpan_inventori()
					_hantar_inventori(id)
					_vital_kirim_bila_berubah(id, v)
					return
			v["hp"] = maxi(int(v["hp"]) - int(jumlah), 0)
			v["mati"] = int(v["hp"]) <= 0
			if not bool(v["mati"]):
				_vital_cuba_pulih(email, id, v)
			_vital_kirim_bila_berubah(id, v)
		"makan_pil":
			_vital_cuba_pulih_paksa(email, id, v, ID_HP_PILL, PEMULIHAN_PIL)
		"minum_protein":
			_vital_cuba_pulih_paksa(email, id, v, ID_PROTEIN_DRINK, PEMULIHAN_PROTEIN)
		"respawn":
			_vital_respawn(id, data)

## Makan HP Pill (+3) atau Protein Drink (+1), cooldown 5 s, tolak 1 item.
func _vital_cuba_pulih_paksa(email: String, id: int, v: Dictionary, id_item: String, pulih: int) -> void:
	if bool(v.get("mati", false)):
		return
	if int(v["hp"]) <= 0 or int(v["hp"]) >= int(v["max_hp"]):
		return
	if float(v.get("cooldown_pulih", 0.0)) > 0.0:
		return
	if id_item == ID_HP_PILL and int(v["max_hp"]) - int(v["hp"]) < PEMULIHAN_PIL:
		return
	var senarai: Array = _konteks_inventori_email(email)
	var ada := false
	for i in senarai.size():
		var e = senarai[i]
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item and int(e.get("kuantiti", 0)) > 0:
			e["kuantiti"] = int(e["kuantiti"]) - 1
			if int(e["kuantiti"]) <= 0:
				senarai.remove_at(i)
			_inventori_klien[email] = senarai
			_inventori_kotor = true
			_simpan_inventori()
			_hantar_inventori(id)
			ada = true
			break
	if not ada:
		return
	v["hp"] = mini(int(v["hp"]) + pulih, int(v["max_hp"]))
	v["cooldown_pulih"] = COOLDOWN_PULIH
	_vital_kirim_bila_berubah(id, v)

## Auto-pulih selepas kerosakan: HP Pill untuk luka >= 3, Protein Drink untuk
## luka kecil (single player: _cuba_makan_pil -> _cuba_minum_protein).
func _vital_cuba_pulih(email: String, id: int, v: Dictionary) -> void:
	if int(v["max_hp"]) - int(v["hp"]) >= PEMULIHAN_PIL:
		if _vital_mempunyai_item(email, ID_HP_PILL):
			_vital_cuba_pulih_paksa(email, id, v, ID_HP_PILL, PEMULIHAN_PIL)
			return
	if _vital_mempunyai_item(email, ID_PROTEIN_DRINK):
		_vital_cuba_pulih_paksa(email, id, v, ID_PROTEIN_DRINK, PEMULIHAN_PROTEIN)

func _vital_mempunyai_item(email: String, id_item: String) -> bool:
	var senarai: Array = _konteks_inventori_email(email)
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item and int(e.get("kuantiti", 0)) > 0:
			return true
	return false

## Klien minta respawn: HP penuh, mati false (single player: RespawnComponent).
func _vital_respawn(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var v: Dictionary = _vital_email(email)
	v["hp"] = int(v["max_hp"])
	v["mati"] = false
	v["cooldown_pulih"] = 0.0
	v["baki_rehat"] = 0.0
	_vital_kirim_bila_berubah(id, v)

## Salin vital semasa satu klien ke rekod ikut email (sebelum klien dibuang).
func _simpan_vital_klien(id: int) -> void:
	if not _klien.has(id):
		return
	var email := _email_klien(id)
	if email == "":
		return
	var v: Dictionary = _vital_email(email)
	_vital_kotor = true
	var data := {}
	for e in _vital_klien.keys():
		data[e] = _vital_untuk_header(_vital_klien[e])
	var f := FileAccess.open(FAIL_VITAL, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()
	_vital_kotor = false

## Simpan HP dan tenaga semua pemain/bot (ikut email) ke fail berasingan.
func _simpan_vital() -> void:
	_vital_kotor = false
	var data := {}
	for email in _vital_klien.keys():
		var v: Dictionary = _vital_klien[email]
		data[email] = _vital_untuk_header(v)
	var f := FileAccess.open(FAIL_VITAL, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()

func _vital_untuk_header(v: Dictionary) -> Dictionary:
	return {
		"hp": int(v.get("hp", HP_MAKS_LALAI)), "max_hp": int(v.get("max_hp", HP_MAKS_LALAI)),
		"mati": bool(v.get("mati", false)),
		"tenaga": float(v.get("tenaga", TENAGA_MAKS_LALAI)), "max_energy": float(v.get("max_energy", TENAGA_MAKS_LALAI)),
		"masa": int(v.get("masa", 0)),
		"baki_rehat": float(v.get("baki_rehat", 0.0)),
		"cooldown_pulih": float(v.get("cooldown_pulih", 0.0)),
	}

func _muat_vital() -> void:
	_vital_klien.clear()
	if not FileAccess.file_exists(FAIL_VITAL):
		print("[Server] 0 vital pemain dimuatkan")
		return
	var f := FileAccess.open(FAIL_VITAL, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return
	for kunci in data.keys():
		var email := str(kunci)
		var v = data[kunci]
		if not SkripNetwork.email_sah(email) or typeof(v) != TYPE_DICTIONARY:
			continue
		var rekod := _vital_lalai()
		rekod["hp"] = clampi(int(v.get("hp", HP_MAKS_LALAI)), 0, maxi(int(v.get("max_hp", HP_MAKS_LALAI)), 1))
		rekod["max_hp"] = maxi(int(v.get("max_hp", HP_MAKS_LALAI)), 1)
		rekod["tenaga"] = clampf(float(v.get("tenaga", TENAGA_MAKS_LALAI)), 0.0, maxf(float(v.get("max_energy", TENAGA_MAKS_LALAI)), 1.0))
		rekod["max_energy"] = maxf(float(v.get("max_energy", TENAGA_MAKS_LALAI)), 1.0)
		rekod["mati"] = int(rekod["hp"]) <= 0
		rekod["baki_rehat"] = float(v.get("baki_rehat", 0.0))
		rekod["cooldown_pulih"] = float(v.get("cooldown_pulih", 0.0))
		rekod["masa"] = int(v.get("masa", 0))
		_vital_klien[email] = rekod
	print("[Server] %d vital pemain dimuatkan" % _vital_klien.size())

func _hantar_smelter_kepada(id: int) -> void:
	_hantar(id, _data_smelter())

func _hantar_power_kepada(id: int) -> void:
	_hantar(id, _data_power())

func _hantar_snapshot_binaan(id: int) -> void:
	if not _klien.has(id) or not bool(_klien[id].get("siap", false)):
		return
	var inv := []
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("PowerInverter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if not bool(n.get_meta("server_spawned", false)):
				continue
			if n.is_queued_for_deletion():
				continue
			inv.append({"x": (n as Node2D).global_position.x, "y": (n as Node2D).global_position.y})
	var solar := []
	for s in _solar:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		solar.append({"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "hp": int(s.get("hp", 2))})
	var plan_inv := []
	for p in _plan_inverter:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		plan_inv.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))})
	var plan_sol := []
	for p in _plan_solar:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		plan_sol.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))})
	var smelter_pemain := []
	for s in _smelter_pemain:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		_smelter_pemain_bersihkan(s)
		smelter_pemain.append({"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "hp": int(s.get("hp", RepairStrukturRef.HP_LALAI)), "craft": s.get("craft", _smelter_pemain_default()).duplicate(true)})
	var plan_smelter := []
	for p in _plan_smelter:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		plan_smelter.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))})
	var charging_station := []
	for s in _charging_station:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		charging_station.append({"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "hp": int(s.get("hp", RepairStrukturRef.HP_LALAI))})
	var plan_charging_station := []
	for p in _plan_charging_station:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		plan_charging_station.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))})
	var fabricator_pemain := []
	for s in _fabricator_pemain:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		_fabricator_pemain_bersihkan(s)
		fabricator_pemain.append({"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "hp": int(s.get("hp", RepairStrukturRef.HP_LALAI)), "craft": s.get("craft", _fabricator_pemain_default()).duplicate(true)})
	var plan_fabricator := []
	for p in _plan_fabricator:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		plan_fabricator.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))})
	var kitchen_pemain := []
	for s in _kitchen_pemain:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		_kitchen_pemain_bersihkan(s)
		kitchen_pemain.append({"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "hp": int(s.get("hp", RepairStrukturRef.HP_LALAI)), "craft": s.get("craft", _kitchen_pemain_default()).duplicate(true)})
	var plan_kitchen := []
	for p in _plan_kitchen:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		plan_kitchen.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))})
	var storage := []
	for s in _storage:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		storage.append({
			"x": float(s.get("x", 0.0)),
			"y": float(s.get("y", 0.0)),
			"hp": int(s.get("hp", RepairStrukturRef.HP_LALAI)),
			"simpanan": _storage_bersih_simpanan(s.get("simpanan", [])),
		})
	var plan_storage := []
	for p in _plan_storage:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		plan_storage.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))})
	_hantar(id, {"type": "snapshot_binaan", "inverter": inv, "solar": solar, "plan_inverter": plan_inv, "plan_solar": plan_sol, "smelter_pemain": smelter_pemain, "plan_smelter": plan_smelter, "charging_station": charging_station, "plan_charging_station": plan_charging_station, "fabricator_pemain": fabricator_pemain, "plan_fabricator": plan_fabricator, "kitchen_pemain": kitchen_pemain, "plan_kitchen": plan_kitchen, "storage": storage, "plan_storage": plan_storage})

func _bilangan_jumlah(keadaan: Dictionary, id_item: String) -> int:
	var jumlah := 0
	for e in keadaan.get("hasil", []):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			jumlah += int(e.get("kuantiti", 0))
	return jumlah

func _stok_inventori(email: String, id_item: String) -> int:
	for e in _konteks_inventori_email(email):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			return int(e.get("kuantiti", 0))
	return 0

func _ada_ruang_untuk(keadaan: Dictionary, senarai: Array) -> bool:
	var jenis: Array = []
	for e in keadaan.get("hasil", []):
		jenis.append(str(e.get("id", "")))
	for d in senarai:
		var id := str(d.get("id", ""))
		if id in jenis:
			continue
		if jenis.size() >= SAIZ_SLOT_SMELTER:
			return false
		jenis.append(id)
	return true

func _tolak_bahan_inventori(email: String, id_item: String, jumlah: int) -> bool:
	if jumlah <= 0:
		return true
	var senarai: Array = _konteks_inventori_email(email)
	for i in senarai.size():
		var e = senarai[i]
		if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != id_item:
			continue
		var ada := int(e.get("kuantiti", 0))
		if ada < jumlah:
			return false
		e["kuantiti"] = ada - jumlah
		if int(e["kuantiti"]) <= 0:
			senarai.remove_at(i)
		_inventori_klien[email] = senarai
		_inventori_kotor = true
		_simpan_inventori()
		return true
	return false

func _masukkan_hasil_smelter(keadaan: Dictionary, produk: Dictionary) -> bool:
	var id := str(produk.get("id", ""))
	if id == "":
		return false
	var banyak: int = maxi(1, int(produk.get("kuantiti", 1)))
	var hasil: Array = keadaan.get("hasil", [])
	for e in hasil:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			e["kuantiti"] = int(e.get("kuantiti", 0)) + banyak
			return true
	if hasil.size() >= SAIZ_SLOT_SMELTER:
		return false
	hasil.append({"id": id, "nama": str(produk.get("nama", "Item")), "ikon": str(produk.get("ikon", "")), "scene_path": str(produk.get("scene_path", "")), "kuantiti": banyak})
	keadaan["hasil"] = hasil
	return true

func _tolak_bahan_satu_unit_smelter(keadaan: Dictionary, resipi: Dictionary) -> bool:
	for b in resipi.get("bahan", []):
		if _bilangan_jumlah(keadaan, str(b.get("id", ""))) < int(b.get("kuantiti", 1)):
			return false
	var hasil: Array = keadaan.get("hasil", [])
	for b in resipi.get("bahan", []):
		var id := str(b.get("id", ""))
		var perlu := int(b.get("kuantiti", 1))
		for i in range(hasil.size() - 1, -1, -1):
			var e = hasil[i]
			if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != id:
				continue
			var baki := int(e.get("kuantiti", 0)) - perlu
			if baki > 0:
				e["kuantiti"] = baki
			else:
				hasil.remove_at(i)
			break
	keadaan["hasil"] = hasil
	return true

func _mula_unit_fabricator(keadaan: Dictionary) -> bool:
	var resipi: Dictionary = FABRICATOR_RESIPI[_fabricator_resipi_sah(int(keadaan.get("resipi", 0)))]
	if not _ada_ruang_untuk(keadaan, resipi.get("keluaran", [])):
		return false
	if not _tolak_bahan_satu_unit_smelter(keadaan, resipi):
		return false
	keadaan["sedang"] = true
	keadaan["masa"] = 0.0
	return true

func _mula_unit_smelter(keadaan: Dictionary) -> bool:
	var resipi: Dictionary = SMELTER_RESIPI[_smelter_resipi_sah(int(keadaan.get("resipi", 0)))]
	if not _ada_ruang_untuk(keadaan, resipi.get("keluaran", [])):
		return false
	if not _tolak_bahan_satu_unit_smelter(keadaan, resipi):
		return false
	keadaan["sedang"] = true
	keadaan["masa"] = 0.0
	return true

func _tick_smelter(delta: float) -> void:
	if _klien.is_empty() or not bool(_smelter.get("sedang", false)):
		_masa_smelter_lalu = 0.0
		return
	var resipi: Dictionary = SMELTER_RESIPI[_smelter_resipi_sah(int(_smelter.get("resipi", 0)))]
	_masa_smelter_lalu = float(_smelter.get("masa", 0.0)) + delta * MASA_LEBUR_SMELTER_KADAR
	while _masa_smelter_lalu >= MASA_LEBUR_SMELTER and bool(_smelter.get("sedang", false)):
		_masa_smelter_lalu -= MASA_LEBUR_SMELTER
		var siap := true
		for produk in resipi.get("keluaran", []):
			if not _masukkan_hasil_smelter(_smelter, produk):
				siap = false
				break
		if not siap:
			_masa_smelter_lalu = 0.0
			_smelter["sedang"] = false
			_smelter["berhenti"] = false
			_smelter["baki"] = 0
			_smelter["jumlah"] = 0
			_smelter["unit_selesai"] = 0
			_smelter["masa"] = 0.0
			_smelter_kotor = true
			break
		_smelter["baki"] = maxi(0, int(_smelter.get("baki", 0)) - 1)
		_smelter["unit_selesai"] = int(_smelter.get("unit_selesai", 0)) + 1
		if int(_smelter["baki"]) > 0:
			if bool(_smelter.get("berhenti", false)):
				_smelter["baki"] = 0
			elif _mula_unit_smelter(_smelter):
				_smelter_kotor = true
				continue
			else:
				_smelter["baki"] = 0
		_smelter["sedang"] = false
		_smelter["berhenti"] = false
		_smelter["masa"] = 0.0
		_smelter["jumlah"] = 0
		_smelter["unit_selesai"] = 0
		_masa_smelter_lalu = 0.0
		_smelter_kotor = true
		break
	if bool(_smelter.get("sedang", false)):
		_smelter["masa"] = clampf(_masa_smelter_lalu, 0.0, MASA_LEBUR_SMELTER)
		_smelter_kotor = true
	else:
		_smelter["masa"] = 0.0

var _masa_smelter_lalu := 0.0

func _smelter_aksi(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	if data.has("x") and data.has("y"):
		var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
		var s := _smelter_pemain_cari(pos)
		if not s.is_empty():
			_smelter_pemain_aksi(id, data, pos, s, email)
			return
	_smelter_bersihkan()
	var aksi := str(data.get("aksi", ""))
	var resipi: int = _smelter_resipi_sah(int(data.get("resipi", _smelter.get("resipi", 0))))
	# Smelter base hanya ada resipi Steel (indeks 0), sama seperti single player.
	if resipi != 0:
		_hantar_smelter()
		return
	if aksi == "pilih_resipi" or aksi == "kuantiti":
		if not bool(_smelter.get("sedang", false)):
			if resipi != int(_smelter.get("resipi", 0)):
				_smelter["resipi"] = resipi
				_smelter["kuantiti"] = 1
			elif aksi == "kuantiti":
				_smelter["kuantiti"] = clampi(int(data.get("kuantiti", _smelter.get("kuantiti", 1))), 1, 99)
			_smelter_kotor = true
		_hantar_smelter()
		return
	if aksi == "cancel":
		if bool(_smelter.get("sedang", false)) and not bool(_smelter.get("berhenti", false)):
			_smelter["berhenti"] = true
			_smelter_kotor = true
		_hantar_smelter()
		return
	if aksi == "ambil":
		var id_ambil := str(data.get("id", ""))
		var hasil: Array = _smelter.get("hasil", [])
		for i in hasil.size():
			var e = hasil[i]
			if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != id_ambil:
				continue
			var banyak := int(e.get("kuantiti", 0))
			hasil.remove_at(i)
			_smelter["hasil"] = hasil
			if banyak > 0:
				_inventori_tambah(email, {"id": id_ambil, "nama": str(e.get("nama", "Item")), "ikon_path": str(e.get("ikon", "")), "scene_path": str(e.get("scene_path", ""))}, banyak)
				_hantar_inventori(id)
			_smelter_kotor = true
			_hantar_smelter()
			return
		_hantar_smelter_kepada(id)
		return
	if aksi == "craft":
		if bool(_smelter.get("sedang", false)):
			return
		if resipi != int(_smelter.get("resipi", 0)):
			_smelter["resipi"] = resipi
			_smelter["kuantiti"] = 1
		var minta: int = clampi(int(data.get("kuantiti", _smelter.get("kuantiti", 1))), 1, 99)
		_smelter["kuantiti"] = minta
		var r: Dictionary = SMELTER_RESIPI[resipi]
		# Kira bahan dalam kotak output dahulu, kemudian tambah beg pemain.
		var unit_kotak := 99
		for b in r.get("bahan", []):
			var perlu := maxi(1, int(b.get("kuantiti", 1)))
			unit_kotak = mini(unit_kotak, int(floor(float(_bilangan_jumlah(_smelter, str(b.get("id", "")))) / float(perlu))))
		unit_kotak = maxi(0, unit_kotak)
		var unit_beg := 99
		for b in r.get("bahan", []):
			var perlu := maxi(1, int(b.get("kuantiti", 1)))
			unit_beg = mini(unit_beg, int(floor(float(_stok_inventori(email, str(b.get("id", "")))) / float(perlu))))
		unit_beg = maxi(0, unit_beg)
		var dapat: int = mini(minta, unit_kotak + unit_beg)
		if dapat <= 0 or not _ada_ruang_untuk(_smelter, r.get("keluaran", [])):
			_hantar_smelter()
			return
		# Guna bahan yang sudah ada dalam kotak dahulu; tarik baki dari beg.
		var perlu_beg: int = maxi(0, dapat - unit_kotak)
		var semua_cukup := true
		for b in r.get("bahan", []):
			if _stok_inventori(email, str(b.get("id", ""))) < int(b.get("kuantiti", 1)) * perlu_beg:
				semua_cukup = false
				break
		if not semua_cukup:
			_hantar_inventori(id)
			_hantar_smelter()
			return
		var ditolak: Array = []
		var perlu_jenis := 0
		for b in r.get("bahan", []):
			var id_b := str(b.get("id", ""))
			var jum := int(b.get("kuantiti", 1)) * perlu_beg
			if jum <= 0:
				continue
			perlu_jenis += 1
			if _tolak_bahan_inventori(email, id_b, jum):
				ditolak.append({"id": id_b, "jum": jum})
		# Kalau ada bahan gagal ditolak (jarang), pulangkan semua yang ditolak.
		if ditolak.size() < perlu_jenis:
			for b in r.get("bahan", []):
				var id_b := str(b.get("id", ""))
				if id_b == "":
					continue
				# Pulangkan jumlah penuh yang sudah ditolak (nama asal resipi).
				for d in ditolak:
					if str(d["id"]) == id_b and int(d["jum"]) > 0:
						_inventori_tambah(email, {"id": id_b, "nama": str(b.get("nama", "Item")), "ikon_path": str(b.get("ikon", "")), "scene_path": str(b.get("scene_path", ""))}, int(d["jum"]))
			_hantar_inventori(id)
			_hantar_smelter()
			return
		for b in r.get("bahan", []):
			var id_b := str(b.get("id", ""))
			var jum := int(b.get("kuantiti", 1)) * perlu_beg
			if jum <= 0:
				continue
			_masukkan_hasil_smelter(_smelter, {"id": id_b, "nama": str(b.get("nama", "Item")), "ikon": str(b.get("ikon", "")), "scene_path": str(b.get("scene_path", "")), "kuantiti": jum})
		_smelter["jumlah"] = dapat
		_smelter["baki"] = dapat
		_smelter["unit_selesai"] = 0
		_smelter_kotor = true
		_masa_smelter_lalu = 0.0
		if not _mula_unit_smelter(_smelter):
			_smelter["baki"] = 0
			_smelter["jumlah"] = 0
			_smelter["sedang"] = false
		_hantar_inventori(id)
		_hantar_smelter()
		return
	_hantar_smelter_kepada(id)

## Sediakan InventoryManager tempatan dengan inventori pemain email ini,
## supaya BuildGrid (BahanBinaan) boleh semak/tolak bahan seperti single player.
func _grid_sediakan_inventori(email: String) -> Node:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return null
	if SkripNetwork.email_sah(email):
		inv.set("senarai_barang", _konteks_inventori_email(email).duplicate(true))
		inv.set("_memulihkan", true)
	return inv

func _grid_simpan_inventori(email: String, inv: Node, id_klien: int) -> void:
	if inv == null or not SkripNetwork.email_sah(email):
		return
	var senarai: Variant = inv.get("senarai_barang")
	_inventori_klien[email] = senarai.duplicate(true) if typeof(senarai) == TYPE_ARRAY else _inventori_klien.get(email, [])
	_inventori_kotor = true
	_simpan_inventori()
	_hantar_inventori(id_klien)

func _build_tap(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var grid := _grid_nod()
	if grid == null:
		return
	var jenis := int(data.get("jenis", 0))
	var g := Vector2i(int(data.get("x", 0)), int(data.get("y", 0)))
	var inv := _grid_sediakan_inventori(email)
	if _dummy_pemain == null or not is_instance_valid(_dummy_pemain):
		_dummy_pemain = Node2D.new()
		_dummy_pemain.add_to_group("Player")
		if _dunia != null and is_instance_valid(_dunia):
			_dunia.add_child(_dummy_pemain)
	if _klien.has(id):
		_dummy_pemain.global_position = _klien[id].get("pos", Vector2.ZERO)
	grid.set("_mod", jenis)
	grid.set("mod_aktif", true)
	var ok := bool(grid.call("letak", g))
	grid.set("_mod", -1)
	grid.set("mod_aktif", false)
	_grid_simpan_inventori(email, inv, id)
	if inv != null:
		inv.set("_memulihkan", false)
	if ok:
		_hantar_grid_semua()
		_simpan_grid()

func _build_cancel_padam(id: int) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var grid := _grid_nod()
	if grid == null:
		return
	var inv := _grid_sediakan_inventori(email)
	if _klien.has(id) and (_dummy_pemain == null or not is_instance_valid(_dummy_pemain)):
		_dummy_pemain = Node2D.new()
		_dummy_pemain.add_to_group("Player")
		if _dunia != null and is_instance_valid(_dunia):
			_dunia.add_child(_dummy_pemain)
	if _klien.has(id) and is_instance_valid(_dummy_pemain):
		_dummy_pemain.global_position = _klien[id].get("pos", Vector2.ZERO)
	var ok := bool(grid.call("batal_semua_padam"))
	_grid_simpan_inventori(email, inv, id)
	if inv != null:
		inv.set("_memulihkan", false)
	if ok:
		_hantar_grid_semua()
		_simpan_grid()

func _build_cancel_rancang(id: int) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var grid := _grid_nod()
	if grid == null:
		return
	var inv := _grid_sediakan_inventori(email)
	if _klien.has(id) and (_dummy_pemain == null or not is_instance_valid(_dummy_pemain)):
		_dummy_pemain = Node2D.new()
		_dummy_pemain.add_to_group("Player")
		if _dunia != null and is_instance_valid(_dunia):
			_dunia.add_child(_dummy_pemain)
	if _klien.has(id) and is_instance_valid(_dummy_pemain):
		_dummy_pemain.global_position = _klien[id].get("pos", Vector2.ZERO)
	var ok := bool(grid.call("batal_semua_rancang"))
	_grid_simpan_inventori(email, inv, id)
	if inv != null:
		inv.set("_memulihkan", false)
	if ok:
		_hantar_grid_semua()
		_simpan_grid()

func _hantar_grid_semua() -> void:
	var grid := _grid_nod()
	if grid == null:
		return
	var data_grid: Dictionary = grid.call("dapatkan_data_save")
	_grid_cetak_terakhir = JSON.stringify(data_grid)
	_hantar_grid_data(data_grid)

func _hantar_grid_data(data_grid: Dictionary) -> void:
	var data := {"type": "grid", "data": data_grid}
	for id in _klien.keys():
		if _klien[id]["siap"]:
			_hantar(id, data)

func _hantar_grid_semua_jika_berubah() -> void:
	var grid := _grid_nod()
	if grid == null:
		return
	var data_grid: Dictionary = grid.call("dapatkan_data_save")
	var cetak := JSON.stringify(data_grid)
	if cetak == _grid_cetak_terakhir:
		return
	_grid_cetak_terakhir = cetak
	_hantar_grid_data(data_grid)
	_simpan_grid_data(data_grid)

func _exit_tree() -> void:
	for id in _klien.keys():
		_simpan_lokasi_klien(id)
	_simpan_lokasi()
	_simpan_inventori()
	_simpan_smelter()
	_simpan_grid()
	_simpan_kitchen_pemain()
	_simpan_kitchen_plan()
	_simpan_storage()
	_simpan_storage_plan()
	for id in _klien.keys():
		var ws: WebSocketPeer = _klien[id]["ws"]
		ws.close()
	_klien.clear()
	for entri in _klien_tutup:
		if typeof(entri) == TYPE_DICTIONARY:
			var wt: WebSocketPeer = entri.get("ws", null)
			if wt != null and wt.get_ready_state() != WebSocketPeer.STATE_CLOSED:
				wt.close()
	_klien_tutup.clear()
	_tcp.stop()

func _smelter_repair(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var smelter: Node = null
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if str(n.get("nama_stesen")) != "Smelter":
				continue
			if (n as Node2D).global_position.distance_to(pos) <= 8.0:
				smelter = n
				break
	if smelter == null:
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((smelter as Node2D).global_position) > 200.0:
			return
	if not RepairStrukturRef.rosak(smelter):
		return
	var kos := RepairStrukturRef.kos_repair(smelter)
	for d in kos:
		if _inventori_bilangan(email, str(d.get("id", ""))) < int(d.get("diperlukan", 0)):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup"})
			return
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d.get("id", "")), int(d.get("diperlukan", 0))):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik.get("diperlukan", 0)))
			_hantar_inventori(id)
			return
	var hp_maks := RepairStrukturRef.hp_maks(smelter)
	smelter.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	for s in _smelter_pemain:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			s["hp"] = hp_maks
	_simpan_smelter_pemain()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "smelter_hp", "x": pos.x, "y": pos.y, "hp": hp_maks})

func _smelter_set_hp(pos: Vector2, hp: int) -> void:
	for s in _smelter_pemain:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			s["hp"] = hp
	_simpan_smelter_pemain()
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "smelter_hp", "x": pos.x, "y": pos.y, "hp": hp})

func _smelter_hancur_server(pos: Vector2) -> void:
	var nod: Node = null
	var is_fabricator := false
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if not bool(n.get_meta("server_spawned", false)):
				continue
			var nama_n := str(n.get("nama_stesen"))
			if nama_n != "Smelter" and nama_n != "Fabricator":
				continue
			if (n as Node2D).global_position.distance_to(pos) <= 8.0:
				nod = n
				is_fabricator = nama_n == "Fabricator"
				break
	if nod == null:
		for f in _fabricator_pemain:
			if typeof(f) == TYPE_DICTIONARY and Vector2(float(f.get("x", 0.0)), float(f.get("y", 0.0))).distance_to(pos) <= 8.0:
				is_fabricator = true
				break
	if nod != null:
		PowerGrid.nyahdaftar_perabot(nod)
		if not nod.is_queued_for_deletion():
			nod.queue_free()
	if is_fabricator:
		var i := 0
		while i < _fabricator_pemain.size():
			if Vector2(float(_fabricator_pemain[i]["x"]), float(_fabricator_pemain[i]["y"])).distance_to(pos) <= 8.0:
				_fabricator_pemain.remove_at(i)
			else:
				i += 1
		_simpan_fabricator_pemain()
		PowerGrid.tanda_kotor_semua("fabricator_hancur")
		for cid in _klien.keys():
			if _klien[cid].get("siap", false):
				_hantar(int(cid), {"type": "kesan", "kesan": "fabricator_hapus", "x": pos.x, "y": pos.y, "rosak": true})
		return
	var j := 0
	while j < _smelter_pemain.size():
		if Vector2(float(_smelter_pemain[j]["x"]), float(_smelter_pemain[j]["y"])).distance_to(pos) <= 8.0:
			_smelter_pemain.remove_at(j)
		else:
			j += 1
	_simpan_smelter_pemain()
	PowerGrid.tanda_kotor_semua("smelter_hancur")
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "smelter_hapus", "x": pos.x, "y": pos.y, "rosak": true})

# ==========================================================
# STORAGE DIKONGSI (server-authoritative)
# ==========================================================
# Peraturan sama seperti single player (storage_actual.gd): kandungan dikumpul
# ikut id barang, tiada had jenis, kuantiti integer positif, buang item apabila
# habis. Klien hanya hantar tindakan; server yang sahkan beg dan peti.
func _storage_bersih_simpanan(mentah) -> Array:
	var hasil: Array = []
	if typeof(mentah) != TYPE_ARRAY:
		return hasil
	for e in mentah:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var id := str(e.get("id", ""))
		var k := int(e.get("kuantiti", 0))
		if id == "" or id == "<null>" or k <= 0:
			continue
		var jumpa := false
		for g in hasil:
			if str(g.get("id", "")) == id:
				g["kuantiti"] = int(g.get("kuantiti", 0)) + k
				jumpa = true
				break
		if not jumpa:
			hasil.append({
				"id": id,
				"nama": str(e.get("nama", "Item")),
				"ikon_path": str(e.get("ikon_path", "")),
				"scene_path": str(e.get("scene_path", "")),
				"kuantiti": k,
			})
	return hasil

func _storage_cari(pos: Vector2) -> Dictionary:
	for s in _storage:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		if Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to(pos) <= 8.0:
			return s
	return {}

func _storage_nod(pos: Vector2) -> Node2D:
	if _dunia == null or not is_instance_valid(_dunia):
		return null
	for n in _dunia.get_tree().get_nodes_in_group("Storage"):
		if not is_instance_valid(n) or not (n is Node2D) or n.is_queued_for_deletion():
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if (n as Node2D).global_position.distance_to(pos) <= 8.0:
			return n as Node2D
	return null

func _muat_storage_plan() -> void:
	_plan_storage.clear()
	if not FileAccess.file_exists(FAIL_STORAGE_PLAN):
		return
	var f := FileAccess.open(FAIL_STORAGE_PLAN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		_plan_storage.append({"x": float(e.get("x", 0.0)), "y": float(e.get("y", 0.0))})

func _simpan_storage_plan() -> void:
	var f := FileAccess.open(FAIL_STORAGE_PLAN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_plan_storage))
	f.close()

func _muat_storage() -> void:
	_storage.clear()
	if not FileAccess.file_exists(FAIL_STORAGE):
		return
	var f := FileAccess.open(FAIL_STORAGE, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var scene := load("res://scene/level_3/build_system/storage/Storage_Actual.tscn") as PackedScene
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		var hp_val := int(e.get("hp", RepairStrukturRef.HP_LALAI))
		var simpanan: Array = _storage_bersih_simpanan(e.get("simpanan", []))
		_storage.append({"x": pos.x, "y": pos.y, "hp": hp_val, "simpanan": simpanan})
		if scene == null or induk == null:
			continue
		var peti := scene.instantiate() as Node2D
		induk.add_child(peti)
		peti.global_position = pos
		peti.set_meta("server_spawned", true)
		peti.set_meta(RepairStrukturRef.KUNCI_HP, hp_val)
		var hpmax := RepairStrukturRef.hp_maks(peti)
		if hpmax < 1:
			hpmax = RepairStrukturRef.HP_LALAI
		if hp_val > hpmax:
			hpmax = hp_val
		peti.set_meta(RepairStrukturRef.KUNCI_MAKS, hpmax)
	print("[Server] %d storage dimuatkan" % _storage.size())

func _simpan_storage() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var senarai: Array = []
	for s in _storage:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		var bersih: Array = _storage_bersih_simpanan(s.get("simpanan", []))
		s["simpanan"] = bersih
		senarai.append({
			"x": float(s.get("x", 0.0)),
			"y": float(s.get("y", 0.0)),
			"hp": int(s.get("hp", RepairStrukturRef.HP_LALAI)),
			"simpanan": bersih.duplicate(true),
		})
	var f := FileAccess.open(FAIL_STORAGE, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(senarai))
	f.close()

func _storage_data(state: Dictionary) -> Dictionary:
	return {
		"type": "kesan",
		"kesan": "storage_state",
		"x": float(state.get("x", 0.0)),
		"y": float(state.get("y", 0.0)),
		"simpanan": _storage_bersih_simpanan(state.get("simpanan", [])),
	}

func _hantar_storage_state(pos: Vector2) -> void:
	var state := _storage_cari(pos)
	if state.is_empty():
		return
	var data := _storage_data(state)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), data)

func _storage_plan(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for p in _plan_storage:
		if typeof(p) == TYPE_DICTIONARY and Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			return
	_plan_storage.append({"x": pos.x, "y": pos.y})
	_simpan_storage_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "storage_plan", "x": pos.x, "y": pos.y})

func _storage_plan_hapus(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var i := 0
	while i < _plan_storage.size():
		if Vector2(float(_plan_storage[i]["x"]), float(_plan_storage[i]["y"])).distance_to(pos) <= 8.0:
			_plan_storage.remove_at(i)
		else:
			i += 1
	_simpan_storage_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "storage_plan_hapus", "x": pos.x, "y": pos.y})

func _storage_bina(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		_hantar(id, {"type": "ralat", "mesej": "email kosong"})
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	if _dunia == null or not is_instance_valid(_dunia):
		_hantar(id, {"type": "ralat", "mesej": "dunia tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(pos) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var ada_plan := false
	for p in _plan_storage:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			ada_plan = true
			break
	if not ada_plan:
		_hantar(id, {"type": "ralat", "mesej": "plan tiada"})
		return
	for s in _storage:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			_hantar(id, {"type": "ralat", "mesej": "tempat diduduki"})
			return
	var kos: Array = StorageActualRef.kos_bina_data()
	for d in kos:
		if _inventori_bilangan(email, str(d["id"])) < int(d["jumlah"]):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup: " + str(d["id"])})
			return
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d["id"]), int(d["jumlah"])):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik["jumlah"]))
			_hantar_inventori(id)
			return
	var scene := load("res://scene/level_3/build_system/storage/Storage_Actual.tscn") as PackedScene
	if scene == null:
		for d in kos:
			_inventori_tambah(email, d, int(d["jumlah"]))
		_hantar_inventori(id)
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var peti := scene.instantiate() as Node2D
	induk.add_child(peti)
	peti.global_position = pos
	peti.set_meta("server_spawned", true)
	var hp_maks := RepairStrukturRef.hp_maks(peti)
	peti.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	peti.set_meta(RepairStrukturRef.KUNCI_MAKS, hp_maks)
	var i := 0
	while i < _plan_storage.size():
		if Vector2(float(_plan_storage[i]["x"]), float(_plan_storage[i]["y"])).distance_to(pos) <= 8.0:
			_plan_storage.remove_at(i)
		else:
			i += 1
	_simpan_storage_plan()
	_storage.append({"x": pos.x, "y": pos.y, "hp": hp_maks, "simpanan": []})
	_simpan_storage()
	_hantar_inventori(id)
	for kid in _klien.keys():
		var cid := int(kid)
		if _klien[cid].get("siap", false):
			_hantar(cid, {"type": "kesan", "kesan": "storage_bina", "x": pos.x, "y": pos.y, "hp": hp_maks, "simpanan": []})
			_hantar(cid, {"type": "kesan", "kesan": "storage_plan_hapus", "x": pos.x, "y": pos.y})
	print("[Server] Storage dibina di ", pos)

func _storage_repair(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var peti := _storage_nod(pos)
	if peti == null:
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(peti.global_position) > 200.0:
			return
	if not RepairStrukturRef.rosak(peti):
		return
	var kos: Array = RepairStrukturRef.kos_repair(peti)
	for d in kos:
		if _inventori_bilangan(email, str(d.get("id", ""))) < int(d.get("diperlukan", 0)):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup"})
			return
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d.get("id", "")), int(d.get("diperlukan", 0))):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik.get("diperlukan", 0)))
			_hantar_inventori(id)
			return
	var hp_maks := RepairStrukturRef.hp_maks(peti)
	peti.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	for s in _storage:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			s["hp"] = hp_maks
	_simpan_storage()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "storage_hp", "x": pos.x, "y": pos.y, "hp": hp_maks})

func _storage_set_hp(pos: Vector2, hp: int) -> void:
	for s in _storage:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			s["hp"] = hp
	var peti := _storage_nod(pos)
	if peti != null:
		peti.set_meta(RepairStrukturRef.KUNCI_HP, hp)
	_simpan_storage()
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "storage_hp", "x": pos.x, "y": pos.y, "hp": hp})

func _storage_hapus_state(pos: Vector2) -> void:
	var i := 0
	while i < _storage.size():
		if Vector2(float(_storage[i]["x"]), float(_storage[i]["y"])).distance_to(pos) <= 8.0:
			_storage.remove_at(i)
		else:
			i += 1
	_simpan_storage()

func _storage_hancur_server(pos: Vector2) -> void:
	var peti := _storage_nod(pos)
	if peti != null and not peti.is_queued_for_deletion():
		peti.queue_free()
	_storage_hapus_state(pos)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "storage_hapus", "x": pos.x, "y": pos.y, "rosak": true})
	print("[Server] Storage musnah di ", pos)

func _storage_demolish(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var peti := _storage_nod(pos)
	if peti == null:
		_hantar(id, {"type": "ralat", "mesej": "nod tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(peti.global_position) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var damaged := RepairStrukturRef.rosak(peti)
	if not damaged:
		var kos: Array = StorageActualRef.kos_bina_data()
		for bahan in kos:
			_inventori_tambah(email, {
				"id": str(bahan.get("id", "")),
				"nama": str(bahan.get("nama", "")),
				"ikon_path": str(bahan.get("ikon_path", "")),
				"scene_path": str(bahan.get("scene_path", "")),
			}, int(bahan.get("jumlah", 0)))
	var spos := peti.global_position
	if not peti.is_queued_for_deletion():
		peti.queue_free()
	_storage_hapus_state(spos)
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "storage_hapus", "x": spos.x, "y": spos.y, "rosak": damaged})

func _storage_aksi(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var state := _storage_cari(pos)
	if state.is_empty():
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(Vector2(float(state["x"]), float(state["y"]))) > 200.0:
			_hantar(id, _storage_data(state))
			_hantar_inventori(id)
			return
	var aksi := str(data.get("aksi", ""))
	var id_item := str(data.get("id", ""))
	var jumlah_raw := int(data.get("jumlah", 1))
	if id_item == "" or id_item == "<null>" or jumlah_raw == 0 or jumlah_raw < -1:
		_hantar(id, _storage_data(state))
		_hantar_inventori(id)
		return
	var ambil_semua := jumlah_raw == -1
	if aksi == "simpan":
		var senarai: Array = _konteks_inventori_email(email)
		var indeks := -1
		for i in senarai.size():
			if typeof(senarai[i]) == TYPE_DICTIONARY and str(senarai[i].get("id", "")) == id_item:
				indeks = i
				break
		if indeks < 0:
			_hantar(id, _storage_data(state))
			_hantar_inventori(id)
			return
		var sumber: Dictionary = senarai[indeks]
		var ada := int(sumber.get("kuantiti", 0))
		var pindah := ada if ambil_semua else jumlah_raw
		if pindah <= 0 or pindah > ada:
			_hantar(id, _storage_data(state))
			_hantar_inventori(id)
			return
		if pindah >= ada:
			senarai.remove_at(indeks)
		else:
			sumber["kuantiti"] = ada - pindah
		_inventori_klien[email] = senarai
		_inventori_kotor = true
		_simpan_inventori()
		var simpanan: Array = _storage_bersih_simpanan(state.get("simpanan", []))
		var ketemu := false
		for e in simpanan:
			if str(e.get("id", "")) == id_item:
				e["kuantiti"] = int(e.get("kuantiti", 0)) + pindah
				ketemu = true
				break
		if not ketemu:
			simpanan.append({
				"id": id_item,
				"nama": str(sumber.get("nama", "Item")),
				"ikon_path": str(sumber.get("ikon_path", "")),
				"scene_path": str(sumber.get("scene_path", "")),
				"kuantiti": pindah,
			})
		state["simpanan"] = simpanan
		_simpan_storage()
		_hantar_storage_state(pos)
		_hantar_inventori(id)
		return
	if aksi == "ambil":
		var simpanan2: Array = _storage_bersih_simpanan(state.get("simpanan", []))
		var indeks2 := -1
		for i in simpanan2.size():
			if str(simpanan2[i].get("id", "")) == id_item:
				indeks2 = i
				break
		if indeks2 < 0:
			_hantar(id, _storage_data(state))
			_hantar_inventori(id)
			return
		var entri: Dictionary = simpanan2[indeks2]
		var ada2 := int(entri.get("kuantiti", 0))
		var pindah2 := ada2 if ambil_semua else jumlah_raw
		if pindah2 <= 0 or pindah2 > ada2:
			_hantar(id, _storage_data(state))
			_hantar_inventori(id)
			return
		if pindah2 >= ada2:
			simpanan2.remove_at(indeks2)
		else:
			entri["kuantiti"] = ada2 - pindah2
		state["simpanan"] = simpanan2
		_inventori_tambah(email, {
			"id": id_item,
			"nama": str(entri.get("nama", "Item")),
			"ikon_path": str(entri.get("ikon_path", "")),
			"scene_path": str(entri.get("scene_path", "")),
		}, pindah2)
		_simpan_storage()
		_hantar_storage_state(pos)
		_hantar_inventori(id)
		return
	_hantar(id, _storage_data(state))
	_hantar_inventori(id)
