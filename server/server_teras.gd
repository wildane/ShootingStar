extends Node

const DurabilityRef := preload("res://scene/Item/Durability.gd")
const GunUpgradeRef := preload("res://scene/astro/GunUpgrade.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const ItemDibuangRef := preload("res://scene/Item/ItemDibuang.gd")
const ProfilPemainRef := preload("res://scene/ui/ProfilPemain.gd")
const SkillRef := preload("res://scene/Skill/Skill.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")

## Equipment/Aurora/dron/weapon/tool tidak boleh stack: satu item satu slot.
func boleh_stack_item(id_item: String) -> bool:
	if DurabilityRef.ada(id_item):
		return false
	if id_item.begins_with("drone_"):
		return false
	if id_item in ["item_0038", "item_0039", "item_0040", "item_0041", "item_0042", "item_0043", "item_0044", "item_0045", "item_0047"]:
		return false
	return true

## Teras server multiplayer SHOOTINGSTAR (WebSocket/WSS dan ENet).
## Simpan semua const, state kongsi dan helper rangkaian asas.
## Modul lain mewarisi fail ini melalui rantaian extends.

const PORT_LALAI := 8765
const PORT_ENET_LALAI := 7777
const JARAK_HANTAR := 0.05
const JARAK_DUNIA := 0.1
const JARAK_MUSUH := 0.033
const JARAK_MUSUH_LAJU := 0.033 # 30 Hz: lebah dan ikan yang sedang lari
const JARAK_SMELTER := 0.1
const JARAK_POWER := 0.2
const SCENE_DUNIA := "res://scene/level_3/level_3.tscn"
const RepairStrukturRef := preload("res://scene/level_3/build_system/RepairStruktur.gd")
const InverterActualRef := preload("res://scene/level_3/build_system/PowerInverter/PowerInverterActual.gd")
const OxygenDiffuserActualRef := preload("res://scene/level_3/build_system/OxygenDiffuser/OxygenDiffuserActual.gd")
const SolarActualRef := preload("res://scene/level_3/build_system/SolarModule/SolarModuleActual.gd")
const PowerGrid := preload("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
const ChargingStationActualRef := preload("res://scene/level_3/build_system/ChargingStation/ChargingStationActual.gd")
const StorageActualRef := preload("res://scene/level_3/build_system/storage/storage_actual.gd")
## Lokasi pemain terakhir disimpan supaya bila pemain masuk semula, dia
## terus muncul di lokasi terakhir (bukan posisi (0,0)).
const FAIL_LOKASI := "user://pemain_lokasi.json"
## Karakter MP ikut akaun (email): {email: profil}. Satu email satu karakter.
## Disemak dan disimpan oleh server sahaja.
const FAIL_KARAKTER := "user://pemain_karakter.json"
const FAIL_KARAKTER_BAK := "user://pemain_karakter.json.bak"
## Inventori pemain (ikut email) yang dimiliki server. Klien tidak boleh
## menghantar inventori penuh; server tambah item bila lulus drop, dan klien
## hanya hantar tindakan buang/pindah item.
const FAIL_INVENTORI := "user://pemain_inventori.json"
## HP dan tenaga setiap pemain/bot (ikut email). Nilai rasmi milik server:
## disimpan bila berubah dan bila disconnect, dihantar semula masa connect.
const FAIL_VITAL := "user://pemain_vital.json"
## Rekod pasangan nama/email rawak yang sudah diberi kepada klien multiplayer.
## Disimpan supaya tidak diberi kepada klien lain dan kekal selepas restart server.
const FAIL_IDENTITI_MP := "user://identiti_multiplayer_terpakai.json"
## Rekod kawasan radar yang sudah discan (ikut nama server + email).
## Senarai flat [x,y,...]. Nama server mengasingkan map antara server yang
## berkongsi folder data yang sama.
const FAIL_RADAR := "user://pemain_radar.json"
## Nama lalai server bila tiada konfigurasi/argumen.
const NAMA_SERVER_LALAI := "Shooting Star"
## Fail konfigurasi nama server (boleh ditukar dengan --config=path).
const FAIL_KONFIG_SERVER := "res://server/server.cfg"
const SELANG_SIMPAN_RADAR := 10.0
const RADAR_SEL_MAKS := 50000
## Sel per keping mesej radar_chunk (kecil daripada had buffer WS 65535).
const RADAR_KEPING_SEL := 512
## Had keping radar dihantar setiap bingkai setiap klien.
const RADAR_KEPING_SEDUTAN_MAKS := 4
## Jangan tambah keping radar bila buffer WS sudah melebihi ambang ini (bait).
const RADAR_TIMBUNAN_WS_MAKS := 32768
## Saiz keping grid binaan (bait UTF-8) dan had hantar setiap bingkai.
const GRID_KEPING_BAIT := SNAPSHOT_KEPING_BAIT
const GRID_KEPING_SEDUTAN_MAKS := 4
const GRID_TIMBUNAN_WS_MAKS := 32768
## Had outbound/inbound buffer WebSocket (bait) sebagai jaring keselamatan.
const WS_BUFFER_BAIT := 4 * 1024 * 1024
const HP_MAKS_LALAI := 10
const TENAGA_MAKS_LALAI := 100.0
const KOS_GERAK_SESAAT := 0.5
const PULIH_SESAAT := 0.1
const MASA_REHAT := 1.0
const KOS_TEMBAKAN := 6.0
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
## Tempoh grace selepas sambungan putus sebelum char didespawn. Semasa grace,
## rekod klien dan proksi kekal hidup di dunia server.
const MASA_GRACE_INPUT := 30.0
var _masa_grace_putus := MASA_GRACE_INPUT
const SkripNetwork := preload("res://NetworkManager.gd")
## Channel ENet: 0 reliable/ordered untuk event penting, 1 unreliable untuk
## snapshot state dunia (latest-wins ikut seq di klien).
const CHANNEL_EVENT := 0
const CHANNEL_SNAPSHOT := 1
## Kadar hantar snapshot bagi setiap klien. Snapshot kecil 20 Hz, snapshot
## besar (> SNAPSHOT_SAIZ_BESAR bait) diperlahankan ke 10 Hz.
const SNAPSHOT_KADAR_HZ := 20.0
const SNAPSHOT_KADAR_BESAR_HZ := 10.0
const SNAPSHOT_SAIZ_BESAR := 4096
## Had outbound buffer WebSocket sebelum snapshot dilangkau (bait).
const SNAPSHOT_TIMBUNAN_WS_MAKS := 65536
## Jarak culling snapshot di server: objek lebih jauh daripada radius ini
## ditapis daripada snapshot berkala (join/rejoin tetap penuh).
const CULL_JARAK_SNAPSHOT := 1200.0
## Saiz kepingan snapshot (bait UTF-8). Di bawah MTU ENet (~1392) supaya
## tidak pecah di lapisan bawah dan tidak cetus amaran/packet loss.
const SNAPSHOT_KEPING_BAIT := 1100
## Had bilangan kepingan dihantar per klien setiap sedutan (elak burst).
const SNAPSHOT_KEPING_SEDUTAN_MAKS := 4

var _tcp := TCPServer.new()
var _enet: ENetMultiplayerPeer = null
var _enet_id_ke_klien: Dictionary = {} # peer_id ENet -> id dalaman klien
var _klien: Dictionary = {} # id -> {jenis_sambungan, ws/enet_id, pos, nama, email, siap}
var _id_seterusnya := 1
var _masa_hantar := 0.0
var _masa_dunia := 0.0
var _seed_dunia := 0
var _dunia: Node = null
var _id_objek := 1
var _lokasi_klien: Dictionary = {} # email -> {x, y, state} (lokasi tersimpan)
var _karakter_klien: Dictionary = {} # email -> Dictionary profil (tiada kunci = belum ada karakter)
var _karakter_kotor: bool = false
var _masa_simpan_karakter: float = 0.0
## Hanya true selepas semua data server selesai dimuatkan. Jika server gagal
## mengikat port atau keluar awal, _exit_tree tidak boleh menulis data kosong.
var _data_server_dimuat: bool = false
var _radar_klien: Dictionary = {} # email -> Array[int] flat [x,y,...] (nama server semasa)
var _radar_kotor := false
## Kepingan radar yang menunggu dihantar: id -> {seq, bahagian, indeks, jumlah}.
var _radar_hantar: Dictionary = {}
var _radar_seq := 0
## Kepingan grid awal yang menunggu dihantar: id -> {seq, bahagian, indeks, jumlah}.
var _grid_hantar: Dictionary = {}
## Nama server semasa (dihantar ke klien dan jadi kunci map radar).
var _nama_server := NAMA_SERVER_LALAI
var _masa_simpan_radar := 0.0
var _inventori_klien: Dictionary = {} # email -> Array {id, nama, ikon_path, scene_path, kuantiti}
## Storage dikongsi: Array {x, y, hp, simpanan: [{id, nama, ikon_path, scene_path, kuantiti}]}.
var _inventori_kotor := false
var _masa_simpan := 0.0
var _kotor := false
var _masa_musuh := 0.0
var _masa_musuh_laju := 0.0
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
var _masa_simpan_craft := 0.0
## HP dan tenaga ikut email: {hp, max_hp, tenaga, max_energy, hantu, baki_rehat}
## - nilai rasmi server, dimuat dari FAIL_VITAL.
var _vital_klien: Dictionary = {}
var _vital_kotor := false
var _masa_simpan_vital := 0.0
var _masa_vital := 0.0
## Proksi posisi pemain sebenar untuk AI ikan galaxy di dunia server.
## Kumpulan berasingan supaya mob lain tidak terjejas.
var _proksi_pemain: Dictionary = {}
## Soket klien yang sedang ditutup tetapi masih menunggu mesej/close frame dihantar.
var _klien_tutup: Array = []
## Bug 002-2: nombor urutan snapshot dan satu pending terbaru bagi setiap
## klien/jenis snapshot. Pending lama diganti, jadi queue tidak membesar.
var _seq_snapshot := 0
var _snap_pending: Dictionary = {} # id -> {jenis -> {teks, bait}}
var _snap_masa_akhir: Dictionary = {} # id -> ticks ms hantaran snapshot terakhir
var _snap_dihantar := 0
var _snap_diganti := 0
## Pasangan nama/email rawak multiplayer yang sudah diberi kepada klien.
var _identiti_terpakai: Array = []

func _hantar(id: int, data: Dictionary) -> void:
	if not _klien.has(id):
		return
	var klien: Dictionary = _klien[id]
	if bool(klien.get("putus", false)):
		return
	var teks := JSON.stringify(data)
	if str(klien.get("jenis_sambungan", "ws")) == "enet":
		if _enet == null:
			return
		var peer_id := int(klien.get("enet_id", 0))
		if peer_id <= 0:
			return
		_enet.set_target_peer(peer_id)
		# snap_chunk: data snapshot besar (join/penuh) boleh guna unreliable supaya
		# tidak blocking; kepingan hilang akan diganti oleh snapshot seterusnya.
		if str(data.get("type", "")) == "snap_chunk":
			_enet.set_transfer_channel(CHANNEL_SNAPSHOT)
			_enet.set_transfer_mode(MultiplayerPeer.TRANSFER_MODE_UNRELIABLE)
		else:
			_enet.set_transfer_channel(CHANNEL_EVENT)
			_enet.set_transfer_mode(MultiplayerPeer.TRANSFER_MODE_RELIABLE)
		_enet.put_packet(teks.to_utf8_buffer())
		return
	var ws = klien.get("ws", null)
	if ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		var kod: int = ws.send_text(teks)
		if kod != OK:
			print("[Server] Gagal hantar WS id=%d bait=%d kod=%d" % [id, teks.to_utf8_buffer().size(), kod])

## Beri nombor urutan pada satu snapshot state (salinan cetek + seq).
func _snap_berikut(data: Dictionary) -> Dictionary:
	_seq_snapshot += 1
	var d := data.duplicate()
	d["seq"] = _seq_snapshot
	return d

## Simpan satu snapshot pending terbaru untuk satu klien. Snapshot jenis sama
## yang belum dihantar diganti, jadi hanya yang terbaru dihantar.
## Snapshot besar dipecah kepada kepingan kecil untuk elak MTU/fragmentasi.
func _simpan_snapshot(id: int, jenis: String, teks: String, bait: PackedByteArray, seq: int = -1, boleh_chunk: bool = true) -> void:
	if not _snap_pending.has(id):
		_snap_pending[id] = {}
	var p: Dictionary = _snap_pending[id]
	if p.has(jenis):
		_snap_diganti += 1
		# Jangan ganti snapshot berkeping yang belum habis dihantar; kalau tidak
		# kepingan terakhir tidak pernah sampai semasa snapshot baharu datang
		# lebih cepat daripada kadar sedutan.
		var lama = p[jenis]
		if typeof(lama) == TYPE_DICTIONARY and bool(lama.get("keping", false)):
			var baki: Array = lama.get("bahagian", [])
			if int(lama.get("indeks", 0)) < baki.size():
				return
	# Chunk hanya untuk snapshot besar yang dibenarkan (join/penuh). Snapshot
	# berkala (musuh_sync dsb.) kekal satu mesej supaya pergerakan smooth.
	if not boleh_chunk or bait.size() <= SNAPSHOT_KEPING_BAIT:
		p[jenis] = {"teks": teks, "bait": bait, "seq": seq, "keping": false}
		return
	var keping: Array = []
	var mula := 0
	while mula < teks.length():
		var ambil := mini(SNAPSHOT_KEPING_BAIT, teks.length() - mula)
		var potong := teks.substr(mula, ambil)
		while potong.to_utf8_buffer().size() > SNAPSHOT_KEPING_BAIT and ambil > 1:
			ambil = int(ambil * 0.8) if ambil > 16 else ambil - 1
			potong = teks.substr(mula, ambil)
		keping.append(potong)
		mula += ambil
	p[jenis] = {"keping": true, "seq": seq, "jenis": jenis, "bahagian": keping, "indeks": 0, "jumlah": keping.size()}

## Hantar snapshot state ke semua klien siap (disimpan pending dahulu).
## Tapis ikut jarak pemain klien supaya data jauh tidak dihantar 20 Hz.
func _hantar_snapshot_semua(data: Dictionary) -> void:
	var d := _snap_berikut(data)
	var jenis := str(data.get("type", ""))
	for id in _klien.keys():
		if not bool(_klien[id].get("siap", false)) or bool(_klien[id].get("putus", false)):
			continue
		var pos := _pos_klien(id)
		var penuh := not bool(_klien[id].get("pos_dihantar", false))
		var salinan := _tapis_snapshot_jarak(d, pos, penuh)
		var teks := JSON.stringify(salinan)
		var bait := teks.to_utf8_buffer()
		_simpan_snapshot(int(id), jenis, teks, bait, int(d.get("seq", -1)), penuh)

## Hantar snapshot state kepada satu klien (pending latest-wins).
## penuh=true (join/rejoin) hantar semua objek tanpa tapis jarak.
func _hantar_snapshot_kepada(id: int, data: Dictionary, penuh: bool = false) -> void:
	if not _klien.has(id) or not bool(_klien[id].get("siap", false)) or bool(_klien[id].get("putus", false)):
		return
	var d := _snap_berikut(data)
	var pos := _pos_klien(id)
	var tapis_penuh := penuh or not bool(_klien[id].get("pos_dihantar", false))
	var salinan := _tapis_snapshot_jarak(d, pos, tapis_penuh)
	var teks := JSON.stringify(salinan)
	_simpan_snapshot(id, str(data.get("type", "")), teks, teks.to_utf8_buffer(), int(d.get("seq", -1)), penuh)

## Hantar satu snapshot melalui pengangkutan pantas: ENet channel 1
## unreliable (unsequenced), WS teks biasa (dibuang snapshot lama di klien).
func _hantar_snapshot_mentah(id: int, teks: String, bait: PackedByteArray) -> void:
	if not _klien.has(id):
		return
	var klien: Dictionary = _klien[id]
	if bool(klien.get("putus", false)):
		return
	if str(klien.get("jenis_sambungan", "ws")) == "enet":
		if _enet == null:
			return
		var peer_id := int(klien.get("enet_id", 0))
		if peer_id <= 0:
			return
		_enet.set_target_peer(peer_id)
		_enet.set_transfer_channel(CHANNEL_SNAPSHOT)
		_enet.set_transfer_mode(MultiplayerPeer.TRANSFER_MODE_UNRELIABLE)
		_enet.put_packet(bait)
		return
	var ws = klien.get("ws", null)
	if ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		# Jika TCP sudah tertimbun, langkau snapshot ini; snapshot baharu akan
		# menggantikannya pada giliran seterusnya (elak backlog).
		if ws.has_method("get_current_outbound_buffered_amount"):
			var timbunan := int(ws.call("get_current_outbound_buffered_amount"))
			if timbunan > SNAPSHOT_TIMBUNAN_WS_MAKS:
				return
		var kod_m: int = ws.send_text(teks)
		if kod_m != OK:
			print("[Server] Gagal hantar snapshot WS id=%d bait=%d kod=%d" % [id, teks.to_utf8_buffer().size(), kod_m])

## Posisi klien untuk culling snapshot.
func _pos_klien(id: int) -> Vector2:
	if _klien.has(id):
		return _klien[id].get("pos", Vector2.ZERO)
	return Vector2.ZERO

## Tapis snapshot ikut jarak pemain klien. penuh=true hantar semua (join).
func _tapis_snapshot_jarak(data: Dictionary, pos: Vector2, penuh: bool) -> Dictionary:
	if penuh:
		return data.duplicate(true)
	# Grid binaan guna koordinat sel (bukan posisi dunia), jadi jangan tapis
	# ikut jarak pemain: floor di pulau jauh (contoh Koloni Ant) mesti kekal.
	if str(data.get("type", "")) == "grid":
		return data.duplicate(true)
	var salinan := data.duplicate(true)
	_tapis_rekursif(salinan, pos)
	return salinan

## Tapis rekursif: buang objek jauh dalam array/dict yang ada x,y.
func _tapis_rekursif(v, pos: Vector2):
	if typeof(v) == TYPE_DICTIONARY:
		if v.has("players") and typeof(v["players"]) == TYPE_DICTIONARY:
			var baru := {}
			for k in v["players"].keys():
				var p: Dictionary = v["players"][k]
				if typeof(p) != TYPE_DICTIONARY:
					baru[k] = p
					continue
				var pp := Vector2(float(p.get("x", 0.0)), float(p.get("y", 0.0)))
				if pp.distance_to(pos) <= CULL_JARAK_SNAPSHOT:
					baru[k] = p
			v["players"] = baru
		for k in v.keys():
			v[k] = _tapis_rekursif(v[k], pos)
		return v
	if typeof(v) == TYPE_ARRAY:
		var semua_pos: bool = v.size() > 0
		for e in v:
			if typeof(e) != TYPE_DICTIONARY or not (e.has("x") and e.has("y")):
				semua_pos = false
				break
		if semua_pos:
			var baru := []
			for e in v:
				var pp := Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
				if pp.distance_to(pos) <= CULL_JARAK_SNAPSHOT:
					baru.append(e)
			return baru
		var baru2 := []
		for e in v:
			baru2.append(_tapis_rekursif(e, pos))
		return baru2
	return v

## Keluarkan semua snapshot pending ikut kadar terkawal (10-20 Hz).
func _sedut_snapshot() -> void:
	if _snap_pending.is_empty():
		return
	var kini := Time.get_ticks_msec()
	for id in _snap_pending.keys():
		if not _klien.has(id) or not bool(_klien[id].get("siap", false)) or bool(_klien[id].get("putus", false)):
			_snap_pending.erase(id)
			_snap_masa_akhir.erase(id)
			continue
		var p: Dictionary = _snap_pending[id]
		if p.is_empty():
			continue
		# Snapshot gerakan laju (lebah dan ikan lari): hantar setiap bingkai
		# tanpa tersekat kadar snapshot besar. Jenis ini kekal latest-wins.
		if p.has("musuh_laju"):
			var e_laju: Dictionary = p["musuh_laju"]
			if not bool(e_laju.get("keping", false)):
				_hantar_snapshot_mentah(int(id), str(e_laju.get("teks", "")),
						e_laju.get("bait", PackedByteArray()) as PackedByteArray)
				_snap_dihantar += 1
				p.erase("musuh_laju")
		if p.is_empty():
			continue
		var jumlah_bait := 0
		for jenis in p.keys():
			var e0: Dictionary = p[jenis]
			if bool(e0.get("keping", false)):
				# anggaran saiz baki kepingan
				var baki_k := maxi(0, (e0.get("bahagian", []) as Array).size() - int(e0.get("indeks", 0)))
				jumlah_bait += baki_k * SNAPSHOT_KEPING_BAIT
			else:
				jumlah_bait += (e0.get("bait", PackedByteArray()) as PackedByteArray).size()
		var kadar := SNAPSHOT_KADAR_BESAR_HZ if jumlah_bait > SNAPSHOT_SAIZ_BESAR else SNAPSHOT_KADAR_HZ
		var selang_ms := int(1000.0 / kadar)
		if kini - int(_snap_masa_akhir.get(id, -999999)) < selang_ms:
			continue
		_snap_masa_akhir[id] = kini
		var dihantar_giliran := 0
		for jenis in p.keys().duplicate():
			if dihantar_giliran >= SNAPSHOT_KEPING_SEDUTAN_MAKS:
				break
			var e: Dictionary = p[jenis]
			if bool(e.get("keping", false)):
				var bahagian: Array = e.get("bahagian", [])
				var idx := int(e.get("indeks", 0))
				var total := int(e.get("jumlah", bahagian.size()))
				var seq := int(e.get("seq", -1))
				while idx < bahagian.size() and dihantar_giliran < SNAPSHOT_KEPING_SEDUTAN_MAKS:
					var msg := {"type": "snap_chunk", "snap": str(jenis), "seq": seq, "i": idx, "n": total, "d": str(bahagian[idx])}
					_hantar(int(id), msg)
					idx += 1
					dihantar_giliran += 1
				e["indeks"] = idx
				if idx >= bahagian.size():
					p.erase(jenis)
					_snap_dihantar += 1
				continue
			_hantar_snapshot_mentah(int(id), str(e.get("teks", "")), e.get("bait", PackedByteArray()) as PackedByteArray)
			_snap_dihantar += 1
			dihantar_giliran += 1
			p.erase(jenis)
		# p mungkin masih ada kepingan baki; kekal untuk sedutan seterusnya.

## Pecahkan teks JSON kepada kepingan yang setiap satunya <= had_bait UTF-8.
func _pecah_teks_keping(teks: String, had_bait: int) -> Array:
	var keping: Array = []
	var mula := 0
	while mula < teks.length():
		var ambil := mini(had_bait, teks.length() - mula)
		var potong := teks.substr(mula, ambil)
		while potong.to_utf8_buffer().size() > had_bait and ambil > 1:
			ambil = int(ambil * 0.8) if ambil > 16 else ambil - 1
			potong = teks.substr(mula, ambil)
		keping.append(potong)
		mula += ambil
	return keping

## Hantar data grid binaan awal selepas init: satu mesej jika kecil, atau
## kepingan kecil jika besar supaya tidak melebihi had buffer WebSocket/MTU.
func _mula_hantar_grid_awal(id: int) -> void:
	if not _klien.has(id):
		return
	if bool(_klien[id].get("putus", false)) or not bool(_klien[id].get("siap", false)):
		return
	_grid_hantar.erase(id)
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var grid = _dunia.get_node_or_null("BuildGrid")
	if grid == null:
		return
	var data_grid: Dictionary = grid.call("dapatkan_data_save")
	var data := _snap_berikut({"type": "grid", "data": data_grid})
	var teks := JSON.stringify(data)
	if teks.to_utf8_buffer().size() <= GRID_KEPING_BAIT:
		_hantar(id, data)
		return
	var bahagian := _pecah_teks_keping(teks, GRID_KEPING_BAIT)
	_grid_hantar[id] = {"seq": int(data.get("seq", -1)), "bahagian": bahagian, "indeks": 0, "jumlah": bahagian.size()}

## Hantar kepingan grid awal secara berperingkat (reliable, tertib).
func _sedut_grid_chunk() -> void:
	if _grid_hantar.is_empty():
		return
	for id in _grid_hantar.keys().duplicate():
		var h: Dictionary = _grid_hantar[id]
		if not _klien.has(id) or bool(_klien[id].get("putus", false)) or not bool(_klien[id].get("siap", false)):
			_grid_hantar.erase(id)
			continue
		var klien: Dictionary = _klien[id]
		if str(klien.get("jenis_sambungan", "ws")) == "ws":
			var ws = klien.get("ws", null)
			if ws == null or ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
				continue
			if ws.has_method("get_current_outbound_buffered_amount"):
				if int(ws.call("get_current_outbound_buffered_amount")) > GRID_TIMBUNAN_WS_MAKS:
					continue
		var bahagian: Array = h["bahagian"]
		var dihantar := 0
		while int(h["indeks"]) < bahagian.size() and dihantar < GRID_KEPING_SEDUTAN_MAKS:
			var idx := int(h["indeks"])
			_hantar(int(id), {"type": "grid_chunk", "seq": int(h["seq"]), "i": idx,
				"n": int(h["jumlah"]), "d": bahagian[idx]})
			h["indeks"] = idx + 1
			dihantar += 1
		if int(h["indeks"]) >= bahagian.size():
			_grid_hantar.erase(id)

## Mula hantar radar pemain berkeping selepas init. Setiap mesej kecil supaya
## tidak melebihi had buffer WebSocket; klien cantum bila semua keping tiba.
func _mula_hantar_radar(id: int, email: String) -> void:
	if not _klien.has(id):
		return
	var sel: Array = _radar_klien.get(_kunci_radar(email), [])
	var bahagian: Array = []
	if sel.is_empty():
		bahagian.append([])
	else:
		var i := 0
		while i < sel.size():
			var hujung := mini(i + RADAR_KEPING_SEL * 2, sel.size())
			bahagian.append(sel.slice(i, hujung))
			i = hujung
	_radar_seq += 1
	_radar_hantar[id] = {"seq": _radar_seq, "bahagian": bahagian, "indeks": 0, "jumlah": bahagian.size()}

## Hantar kepingan radar secara berperingkat (had per bingkai + semak buffer WS).
func _sedut_radar() -> void:
	if _radar_hantar.is_empty():
		return
	for id in _radar_hantar.keys().duplicate():
		var h: Dictionary = _radar_hantar[id]
		if not _klien.has(id) or bool(_klien[id].get("putus", false)) or not bool(_klien[id].get("siap", false)):
			_radar_hantar.erase(id)
			continue
		var klien: Dictionary = _klien[id]
		if str(klien.get("jenis_sambungan", "ws")) == "ws":
			var ws = klien.get("ws", null)
			if ws == null or ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
				continue
			if ws.has_method("get_current_outbound_buffered_amount"):
				if int(ws.call("get_current_outbound_buffered_amount")) > RADAR_TIMBUNAN_WS_MAKS:
					continue
		var bahagian: Array = h["bahagian"]
		var dihantar := 0
		while int(h["indeks"]) < bahagian.size() and dihantar < RADAR_KEPING_SEDUTAN_MAKS:
			var idx := int(h["indeks"])
			_hantar(int(id), {"type": "radar_chunk", "seq": int(h["seq"]), "i": idx,
				"n": int(h["jumlah"]), "d": bahagian[idx]})
			h["indeks"] = idx + 1
			dihantar += 1
		if int(h["indeks"]) >= bahagian.size():
			_radar_hantar.erase(id)

## Slot tangan yang memegang alat sah untuk aksi ("lombong" = Drill,
## "harvest" = Pickaxe) mengikut rekod server, atau "" bila tiada.
func _klien_slot_alat_untuk_aksi(id_klien: int, aksi: String) -> String:
	if not _klien.has(id_klien):
		return ""
	var rekod = _klien[id_klien]
	if typeof(rekod) != TYPE_DICTIONARY:
		return ""
	if bool((rekod as Dictionary).get("dalam_kapal", false)):
		return ""
	if has_method("_kapal_klien_dalam_kapal") and bool(call("_kapal_klien_dalam_kapal", id_klien)):
		return ""
	var tw = (rekod as Dictionary).get("tool_weapon", {})
	if typeof(tw) != TYPE_DICTIONARY:
		return ""
	var id_alat := ""
	if aksi == "lombong":
		id_alat = "item_0045"
	elif aksi == "harvest":
		id_alat = "item_0044"
	else:
		return ""
	var slot_tangan := ""
	if str((tw as Dictionary).get("left_hand", "")) == id_alat:
		slot_tangan = "left_hand"
	elif str((tw as Dictionary).get("right_hand", "")) == id_alat:
		slot_tangan = "right_hand"
	if slot_tangan == "":
		return ""
	var peta = (rekod as Dictionary).get("tool_weapon_dura", {})
	if typeof(peta) == TYPE_DICTIONARY and DurabilityRef.ada(id_alat):
		if int((peta as Dictionary).get(slot_tangan, 100)) <= 0:
			return ""
	return slot_tangan

## Benar bila klien ada alat khusus untuk aksi dalam Left Hand atau Right Hand.
## Kekal alat-sahaja: digunakan untuk semakan yang tidak membenarkan tangan
## kosong (contoh ketukan gerudi ke mob); kapak tidak boleh lombong dan Drill
## tidak boleh harvest.
func _klien_ada_alat_untuk_aksi(id_klien: int, aksi: String) -> bool:
	return _klien_slot_alat_untuk_aksi(id_klien, aksi) != ""

## Benar bila klien boleh buat aksi tangan: ada alat betul ATAU satu tangan
## kosong. Dalam kapal sentiasa false. Sama dengan EquipSenjata.boleh_aksi_tangan.
func _klien_boleh_aksi_tangan(id_klien: int, aksi: String) -> bool:
	if aksi != "lombong" and aksi != "harvest":
		return false
	if _klien_slot_alat_untuk_aksi(id_klien, aksi) != "":
		return true
	return _klien_ada_tangan_kosong(id_klien)

## Benar bila klien berjalan kaki (bukan dalam kapal) dan sekurang-kurangnya
## satu tangan kosong mengikut rekod server. Logik sama dengan
## EquipSenjata.tangan_kosong untuk konsol dinding SP.
func _klien_ada_tangan_kosong(id_klien: int) -> bool:
	if not _klien.has(id_klien):
		return false
	var rekod = _klien[id_klien]
	if typeof(rekod) != TYPE_DICTIONARY:
		return false
	if bool((rekod as Dictionary).get("dalam_kapal", false)):
		return false
	if has_method("_kapal_klien_dalam_kapal") and bool(call("_kapal_klien_dalam_kapal", id_klien)):
		return false
	var tw = (rekod as Dictionary).get("tool_weapon", {})
	if typeof(tw) != TYPE_DICTIONARY:
		return false
	return EquipSenjataRef.tangan_kosong_dari_map(tw as Dictionary)

## Bersihkan peta equipment {slot: id_item} daripada data klien/fail.
func _normalis_peralatan_mp(mentah) -> Dictionary:
	var hasil: Dictionary = {}
	if typeof(mentah) != TYPE_DICTIONARY:
		return hasil
	for slot in ["body", "head", "leg", "hand", "backpack"]:
		var id_eq: String = str((mentah as Dictionary).get(slot, "")).strip_edges().substr(0, 40)
		if id_eq != "":
			hasil[slot] = id_eq
	return hasil

## Bersihkan peta equipment tiga slot {left_hand, right_hand, drone} daripada
## data klien/fail. Data lama {tool, weapon} dimigrasi: tool/Gun -> tangan,
## dron -> Drone.
func _normalis_tool_weapon_mp(mentah) -> Dictionary:
	var hasil: Dictionary = {}
	if typeof(mentah) != TYPE_DICTIONARY:
		return hasil
	var d: Dictionary = mentah
	var tangan_sah: Array = ["item_0043", "item_0044", "item_0045", "item_0047"]
	var dron_sah: Array = ["drone_ringan", "drone_sederhana", "drone_berat"]
	var id_drone: String = str(d.get("drone", "")).strip_edges().substr(0, 40)
	for slot in ["left_hand", "right_hand"]:
		var id_tw: String = str(d.get(slot, "")).strip_edges().substr(0, 40)
		if tangan_sah.has(id_tw) and not hasil.has(slot):
			hasil[slot] = id_tw
	# Migrasi data lama.
	var lama_tool: String = str(d.get("tool", "")).strip_edges().substr(0, 40)
	if tangan_sah.has(lama_tool):
		if not hasil.has("right_hand"):
			hasil["right_hand"] = lama_tool
		elif not hasil.has("left_hand"):
			hasil["left_hand"] = lama_tool
	var lama_weapon: String = str(d.get("weapon", "")).strip_edges().substr(0, 40)
	if dron_sah.has(lama_weapon) and id_drone == "":
		id_drone = lama_weapon
	elif tangan_sah.has(lama_weapon):
		if not hasil.has("right_hand"):
			hasil["right_hand"] = lama_weapon
		elif not hasil.has("left_hand"):
			hasil["left_hand"] = lama_weapon
	if dron_sah.has(id_drone):
		hasil["drone"] = id_drone
	# Magnetic Shield dalam slot Attachment.
	if str(d.get("attachment", "")).strip_edges().substr(0, 40) == "item_0014":
		hasil["attachment"] = "item_0014"
	return hasil

## Rekod kekal (lokasi + equipment dipakai) untuk satu klien ikut email.
func _rekod_lokasi_dari_klien(klien: Dictionary, equip_dipindah: bool = true) -> Dictionary:
	var p: Vector2 = klien.get("lokasi", Vector2.ZERO)
	var kepala := int(klien.get("kepala", 87))
	if kepala < 81 or kepala > 90:
		kepala = 87
	var dalam_kapal := bool(klien.get("dalam_kapal", false))
	var kapal_id := maxi(int(klien.get("kapal_id", 0)), 0) if dalam_kapal else 0
	var hasil: Dictionary = {
		"x": p.x, "y": p.y,
		"state": "angkasa" if str(klien.get("state", "base")) == "angkasa" else "base",
		"dalam_kapal": dalam_kapal,
		"kapal_id": kapal_id,
		"aurora": int(klien.get("aurora", 0)),
		"peralatan": _normalis_peralatan_mp(klien.get("peralatan", {})),
		"tool_weapon": _normalis_tool_weapon_mp(klien.get("tool_weapon", {})),
		"peralatan_dura": klien.get("peralatan_dura", {}) if typeof(klien.get("peralatan_dura", {})) == TYPE_DICTIONARY else {},
		"tool_weapon_dura": klien.get("tool_weapon_dura", {}) if typeof(klien.get("tool_weapon_dura", {})) == TYPE_DICTIONARY else {},
		"tool_weapon_upgrade": klien.get("tool_weapon_upgrade", {}) if typeof(klien.get("tool_weapon_upgrade", {})) == TYPE_DICTIONARY else {},
		"peralatan_uid": klien.get("peralatan_uid", {}) if typeof(klien.get("peralatan_uid", {})) == TYPE_DICTIONARY else {},
		"tool_weapon_uid": klien.get("tool_weapon_uid", {}) if typeof(klien.get("tool_weapon_uid", {})) == TYPE_DICTIONARY else {},
		"equip_dipindah": equip_dipindah,
		"jantina": "perempuan" if str(klien.get("jantina", "lelaki")).to_lower() == "perempuan" else "lelaki",
		"kepala": kepala,
	}
	if klien.has("gaya_rambut"):
		var gaya := int(klien.get("gaya_rambut", 0))
		if gaya >= 1 and gaya <= 100:
			hasil["gaya_rambut"] = gaya
	if klien.has("warna_kulit"):
		hasil["warna_kulit"] = clampi(int(klien.get("warna_kulit", 0)), 0, 5)
	if klien.has("warna_rambut"):
		hasil["warna_rambut"] = clampi(int(klien.get("warna_rambut", 0)), 0, 23)
	return hasil

## Kunci email untuk storan karakter (huruf kecil supaya akaun sama konsisten).
func _kunci_email_karakter(email: String) -> String:
	return email.strip_edges().to_lower()

## Normalisasi satu profil karakter menggunakan logik player creation SP.
## Pulangkan null jika data rosak atau nama kosong.
func _normalis_karakter(nilai) -> Variant:
	if typeof(nilai) != TYPE_DICTIONARY:
		return null
	var d: Dictionary = nilai
	var mentah_nama := str(d.get("nama_pemain", d.get("nama", ""))).strip_edges()
	if mentah_nama == "":
		return null
	var profil: Dictionary = ProfilPemainRef.normalisasi(d)
	if str(profil.get("nama_pemain", "")).strip_edges() == "":
		return null
	# Skill disimpan dalam profil karakter; profil lama tanpa skill -> default.
	profil["skill"] = SkillRef.normalis_data(d.get("skill", {}))
	return profil

## Profil karakter untuk satu akaun, atau null jika belum ada karakter.
func _karakter_untuk_email(email: String) -> Variant:
	var kunci := _kunci_email_karakter(email)
	if not _karakter_klien.has(kunci):
		return null
	var profil = _karakter_klien[kunci]
	if typeof(profil) != TYPE_DICTIONARY:
		return null
	return profil

## Semakan nama unik di server: banding tanpa mengira huruf besar/kecil
## merentas semua akaun. Dipanggil dalam _mesej_masuk yang berurutan supaya
## dua klien serentak tidak boleh cipta nama sama.
func _nama_karakter_wujud(nama_kunci: String) -> bool:
	var kunci := nama_kunci.strip_edges().to_lower()
	if kunci == "":
		return true
	for email in _karakter_klien.keys():
		var profil = _karakter_klien[email]
		if typeof(profil) != TYPE_DICTIONARY:
			continue
		var nama := str((profil as Dictionary).get("nama_pemain", "")).strip_edges().to_lower()
		if nama != "" and nama == kunci:
			return true
	return false

## Huraikan data karakter (format {email: profil} atau format lama).
## Pulangkan profil yang sah dan sama ada fail perlu ditulis semula.
func _huraikan_karakter(data: Dictionary) -> Dictionary:
	var profil_klien: Dictionary = {}
	var perlu_tulis := false
	for kunci in data.keys():
		var email := str(kunci).strip_edges()
		if not SkripNetwork.email_sah(email):
			continue
		var mentah = data[kunci]
		var mentah_profil = null
		if typeof(mentah) == TYPE_ARRAY:
			perlu_tulis = true
			for v in mentah:
				if _normalis_karakter(v) != null:
					mentah_profil = v
					break
		elif typeof(mentah) == TYPE_DICTIONARY:
			mentah_profil = mentah
			if not (mentah_profil as Dictionary).has("skill"):
				perlu_tulis = true
		if mentah_profil == null:
			continue
		var profil = _normalis_karakter(mentah_profil)
		if typeof(profil) != TYPE_DICTIONARY:
			continue
		profil_klien[_kunci_email_karakter(email)] = profil
	return {"profil": profil_klien, "perlu_tulis": perlu_tulis}

## Baca dan sahkan satu fail karakter. Pulangkan sah=false jika tiada fail,
## JSON rosak, bukan objek, atau tiada satu pun profil sah (termasuk {}).
func _cuba_muat_fail_karakter(laluan: String) -> Dictionary:
	var gagal := {"sah": false, "profil": {}, "perlu_tulis": false}
	if not FileAccess.file_exists(laluan):
		return gagal
	var f := FileAccess.open(laluan, FileAccess.READ)
	if f == null:
		push_error("[Server] Gagal buka fail karakter %s (kod %d)" % [laluan, FileAccess.get_open_error()])
		return gagal
	var teks := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(teks) != OK or typeof(j.data) != TYPE_DICTIONARY:
		push_error("[Server] Fail karakter rosak atau bukan JSON objek: %s" % laluan)
		return gagal
	var h := _huraikan_karakter(j.data)
	var profil: Dictionary = h["profil"]
	if profil.is_empty():
		return gagal
	return {"sah": true, "profil": profil, "perlu_tulis": bool(h["perlu_tulis"])}

## Semak sama ada fail backup mempunyai sekurang-kurangnya satu profil sah.
func _fail_karakter_backup_sah() -> bool:
	if not FileAccess.file_exists(FAIL_KARAKTER_BAK):
		return false
	var f := FileAccess.open(FAIL_KARAKTER_BAK, FileAccess.READ)
	if f == null:
		return false
	var teks := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(teks) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return false
	var h := _huraikan_karakter(j.data)
	return not (h["profil"] as Dictionary).is_empty()

## Muat karakter semua akaun daripada fail server. Jika fail utama kosong
## atau rosak, cuba pulih daripada fail backup .bak. Format lama 3 slot per
## akaun diambil slot pertama yang berisi (atau kosong jika tiada).
func _muat_karakter() -> void:
	_karakter_klien.clear()
	var laluan := ProjectSettings.globalize_path(FAIL_KARAKTER)
	var laluan_bak := ProjectSettings.globalize_path(FAIL_KARAKTER_BAK)
	var hasil := _cuba_muat_fail_karakter(FAIL_KARAKTER)
	var perlu_pulih := false
	if not bool(hasil["sah"]):
		var ada_utama := FileAccess.file_exists(FAIL_KARAKTER)
		var hasil_bak := _cuba_muat_fail_karakter(FAIL_KARAKTER_BAK)
		if bool(hasil_bak["sah"]):
			hasil = hasil_bak
			perlu_pulih = true
			if ada_utama:
				push_warning("[Server] Fail karakter utama kosong/rosak; pulih daripada backup %s" % laluan_bak)
			else:
				print("[Server] Fail karakter utama tiada; pulih daripada backup %s" % laluan_bak)
		else:
			if not ada_utama:
				print("[Server] Tiada fail karakter: %s" % laluan)
			else:
				push_error("[Server] Fail karakter utama kosong/rosak dan backup tidak sah: %s" % laluan)
			return
	_karakter_klien = (hasil["profil"] as Dictionary).duplicate(true)
	print("[Server] %d akaun karakter dimuatkan dari %s" % [_karakter_klien.size(), laluan])
	if perlu_pulih:
		print("[Server] %d akaun karakter dipulihkan daripada backup %s" % [_karakter_klien.size(), laluan_bak])
	var perlu_tulis := perlu_pulih or bool(hasil["perlu_tulis"])
	if not perlu_tulis and not _fail_karakter_backup_sah():
		perlu_tulis = true
	if perlu_tulis:
		# Migrasi/pulih selamat: tulis main dan backup dengan data sah.
		_simpan_karakter()

func _tulis_fail_karakter_tmp(laluan_tmp: String, teks: String) -> int:
	var f := FileAccess.open(laluan_tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(teks)
	var ralat := f.get_error()
	f.close()
	return ralat

## Simpan karakter semua akaun ke fail server (atomik melalui .tmp) dan
## salinan backup .bak. Pulangkan true hanya bila kedua-duanya berjaya.
## Senarai kosong ditolak supaya fail sedia ada tidak dipadam secara tidak sengaja.
func _simpan_karakter() -> bool:
	var data := {}
	for kunci in _karakter_klien.keys():
		var profil = _karakter_untuk_email(str(kunci))
		if typeof(profil) == TYPE_DICTIONARY:
			data[_kunci_email_karakter(str(kunci))] = (profil as Dictionary).duplicate(true)
	var laluan := ProjectSettings.globalize_path(FAIL_KARAKTER)
	if data.is_empty():
		push_warning("[Server] Simpan karakter dibatalkan: senarai akaun kosong, fail sedia ada dikekalkan: %s" % laluan)
		return false
	var teks := JSON.stringify(data)
	var semak = JSON.parse_string(teks)
	if typeof(semak) != TYPE_DICTIONARY or (semak as Dictionary).is_empty():
		push_error("[Server] Gagal simpan karakter: data siri tidak sah")
		return false
	var tmp := FAIL_KARAKTER + ".tmp"
	var laluan_tmp := ProjectSettings.globalize_path(tmp)
	var ralat_tulis := _tulis_fail_karakter_tmp(laluan_tmp, teks)
	if ralat_tulis != OK:
		if FileAccess.file_exists(tmp):
			DirAccess.remove_absolute(laluan_tmp)
		push_error("[Server] Gagal simpan karakter: tulis %s gagal (kod %d)" % [laluan_tmp, ralat_tulis])
		return false
	var tmp_bak := FAIL_KARAKTER_BAK + ".tmp"
	var laluan_tmp_bak := ProjectSettings.globalize_path(tmp_bak)
	var ralat_bak := _tulis_fail_karakter_tmp(laluan_tmp_bak, teks)
	if ralat_bak != OK:
		if FileAccess.file_exists(tmp):
			DirAccess.remove_absolute(laluan_tmp)
		if FileAccess.file_exists(tmp_bak):
			DirAccess.remove_absolute(laluan_tmp_bak)
		push_error("[Server] Gagal simpan karakter: tulis backup %s gagal (kod %d)" % [laluan_tmp_bak, ralat_bak])
		return false
	var laluan_bak := ProjectSettings.globalize_path(FAIL_KARAKTER_BAK)
	var ralat_rename_bak := DirAccess.rename_absolute(laluan_tmp_bak, laluan_bak)
	if ralat_rename_bak != OK:
		if FileAccess.file_exists(tmp):
			DirAccess.remove_absolute(laluan_tmp)
		if FileAccess.file_exists(tmp_bak):
			DirAccess.remove_absolute(laluan_tmp_bak)
		push_error("[Server] Gagal simpan karakter: rename backup %s -> %s gagal (kod %d)" % [laluan_tmp_bak, laluan_bak, ralat_rename_bak])
		return false
	var ralat_rename := DirAccess.rename_absolute(laluan_tmp, laluan)
	if ralat_rename != OK:
		if FileAccess.file_exists(tmp):
			DirAccess.remove_absolute(laluan_tmp)
		push_error("[Server] Gagal simpan karakter: rename %s -> %s gagal (kod %d)" % [laluan_tmp, laluan, ralat_rename])
		return false
	_karakter_kotor = false
	_masa_simpan_karakter = 0.0
	print("[Server] %d karakter akaun disimpan ke %s" % [data.size(), laluan])
	return true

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
			var rekod_masuk: Dictionary = {
				"lokasi": Vector2(float(v.get("x", 0.0)), float(v.get("y", 0.0))),
				"state": str(v.get("state", "base")),
				"dalam_kapal": bool(v.get("dalam_kapal", false)),
				"kapal_id": maxi(int(v.get("kapal_id", 0)), 0),
				"aurora": v.get("aurora", 0),
				"peralatan": v.get("peralatan", {}),
				"tool_weapon": v.get("tool_weapon", {}),
				"peralatan_dura": v.get("peralatan_dura", {}),
				"tool_weapon_dura": v.get("tool_weapon_dura", {}),
				"tool_weapon_upgrade": v.get("tool_weapon_upgrade", {}),
				"peralatan_uid": v.get("peralatan_uid", {}),
				"tool_weapon_uid": v.get("tool_weapon_uid", {}),
				"jantina": v.get("jantina", "lelaki"),
				"kepala": v.get("kepala", 87),
			}
			for k_profil in ["gaya_rambut", "warna_kulit", "warna_rambut"]:
				if v.has(k_profil):
					rekod_masuk[k_profil] = v[k_profil]
			_lokasi_klien[str(kunci)] = _rekod_lokasi_dari_klien(rekod_masuk, bool(v.get("equip_dipindah", false)))
	print("[Server] %d lokasi pemain dimuatkan" % _lokasi_klien.size())

## Salin lokasi semasa satu klien ke rekod ikut email (sebelum klien dibuang).
func _simpan_lokasi_klien(id: int) -> void:
	if not _klien.has(id):
		return
	var klien: Dictionary = _klien[id]
	if str(klien.get("jenis_sambungan", "ws")) == "npc":
		return
	var email := str(klien.get("email", ""))
	if email == "" or not SkripNetwork.email_sah(email):
		return
	if not klien["pos_dihantar"]:
		return
	_lokasi_klien[email] = _rekod_lokasi_dari_klien(klien)
	_kotor = true

func _simpan_lokasi() -> void:
	_kotor = false
	# Simpan lokasi semasa klien yang masih bersambung (ikut email).
	for id in _klien.keys():
		var klien: Dictionary = _klien[id]
		if str(klien.get("jenis_sambungan", "ws")) == "npc":
			continue
		var email := str(klien.get("email", ""))
		if email == "" or not SkripNetwork.email_sah(email) or not klien["pos_dihantar"]:
			continue
		_lokasi_klien[email] = _rekod_lokasi_dari_klien(klien)
	var data := {}
	for email in _lokasi_klien.keys():
		data[email] = _lokasi_klien[email]
	var f := FileAccess.open(FAIL_LOKASI, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()

## Normalisasi senarai sel radar daripada fail/klien. Data rosak -> kosong.
## Buang pendua dan hadkan
## kepada RADAR_SEL_MAKS sel supaya saiz tidak membesar tanpa had.
func _normalis_radar(nilai) -> Array:
	var hasil: Array = []
	if typeof(nilai) != TYPE_ARRAY:
		return hasil
	if nilai.size() % 2 != 0:
		return hasil
	var unik := {}
	for i in range(0, nilai.size(), 2):
		var x = nilai[i]
		var y = nilai[i + 1]
		if not ((typeof(x) == TYPE_INT or typeof(x) == TYPE_FLOAT) \
				and (typeof(y) == TYPE_INT or typeof(y) == TYPE_FLOAT)):
			return []
		var fx := float(x)
		var fy := float(y)
		if not is_finite(fx) or not is_finite(fy) or absf(fx) > 100000.0 or absf(fy) > 100000.0:
			return []
		var sel := Vector2i(int(fx), int(fy))
		if unik.has(sel):
			continue
		if unik.size() >= RADAR_SEL_MAKS:
			continue
		unik[sel] = true
		hasil.append(sel.x)
		hasil.append(sel.y)
	return hasil


## Baca nama server: fail konfigurasi (--config= atau lalai
## res://server/server.cfg), kemudian argumen --nama-server= menang.
func _muat_nama_server() -> void:
	var nama := NAMA_SERVER_LALAI
	var laluan_konfig := FAIL_KONFIG_SERVER
	var nama_arg := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--config="):
			laluan_konfig = arg.trim_prefix("--config=")
		elif arg.begins_with("--nama-server="):
			nama_arg = arg.trim_prefix("--nama-server=")
	var cfg := ConfigFile.new()
	if cfg.load(laluan_konfig) == OK:
		var n = cfg.get_value("server", "nama", nama)
		if typeof(n) == TYPE_STRING and str(n).strip_edges() != "":
			nama = str(n)
	nama = nama_arg if nama_arg.strip_edges() != "" else nama
	_nama_server = _bersih_nama_server(nama)
	print("[Server] Nama server: %s" % _nama_server)


## Nama server bersih: buang ruang hujung dan aksara pemisah kunci map (|).
func _bersih_nama_server(nilai: String) -> String:
	var teks := nilai.replace("|", " ").strip_edges()
	if teks == "":
		return NAMA_SERVER_LALAI
	return teks


## Kunci simpanan radar untuk satu email di bawah nama server semasa.
func _kunci_radar(email: String) -> String:
	return "%s|%s" % [_nama_server, email]


func _muat_radar() -> void:
	_radar_klien.clear()
	if not FileAccess.file_exists(FAIL_RADAR):
		return
	var f := FileAccess.open(FAIL_RADAR, FileAccess.READ)
	if f == null:
		return
	var j := JSON.new()
	var ok := j.parse(f.get_as_text()) == OK
	f.close()
	if not ok or typeof(j.data) != TYPE_DICTIONARY:
		return
	var data: Dictionary = j.data
	var ada_lama := false
	for kunci in data.keys():
		var k := str(kunci)
		var email := ""
		if k.contains("|"):
			var bh := k.split("|", true, 1)
			if str(bh[0]) != _nama_server:
				continue
			email = str(bh[1])
		else:
			# Format lama (email sahaja): milik server asal bernama lalai.
			# Pindah ke bawah nama lalai supaya pemain tidak hilang map;
			# server bernama lain tidak mengambil map ini.
			if _nama_server != NAMA_SERVER_LALAI:
				continue
			email = k
			ada_lama = true
		var bersih := _normalis_radar(data[kunci])
		if SkripNetwork.email_sah(email) and not bersih.is_empty():
			_radar_klien[_kunci_radar(email)] = bersih
	print("[Server] %d radar pemain dimuatkan (%s)" % [_radar_klien.size(), _nama_server])
	if ada_lama:
		# Tulis semula fail dalam format baharu (map lama kekal di bawah nama ini).
		_simpan_radar()


func _simpan_radar() -> void:
	_radar_kotor = false
	_masa_simpan_radar = 0.0
	# Kekalkan rekod nama server lain dalam fail yang dikongsi.
	var data: Dictionary = {}
	if FileAccess.file_exists(FAIL_RADAR):
		var f0 := FileAccess.open(FAIL_RADAR, FileAccess.READ)
		if f0 != null:
			var j0 := JSON.new()
			var ok0 := j0.parse(f0.get_as_text()) == OK
			f0.close()
			if ok0 and typeof(j0.data) == TYPE_DICTIONARY:
				for kunci in (j0.data as Dictionary).keys():
					var k := str(kunci)
					if k.contains("|"):
						if str(k.split("|", true, 1)[0]) != _nama_server:
							data[k] = j0.data[kunci]
					elif _nama_server != NAMA_SERVER_LALAI:
						# Map format lama kekal menunggu server asal membacanya.
						data[k] = j0.data[kunci]
	for kunci in _radar_klien.keys():
		data[str(kunci)] = _radar_klien[kunci]
	var f := FileAccess.open(FAIL_RADAR, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()



## Nilai boleh jadi null bila properti tiada pada nod; anggap false.
func _benar(nilai) -> bool:
	if nilai == null:
		return false
	return bool(nilai)

## Email klien yang sah, atau "" bila belum join / email tidak sah.
func _email_klien(id: int) -> String:
	if not _klien.has(id):
		return ""
	var email := str(_klien[id].get("email", ""))
	if email == "" or not SkripNetwork.email_sah(email):
		return ""
	return email

## Muat rekod pasangan nama/email rawak yang sudah diberi (kekal selepas restart).
func _muat_identiti_server() -> void:
	_identiti_terpakai.clear()
	if not FileAccess.file_exists(FAIL_IDENTITI_MP):
		return
	var f := FileAccess.open(FAIL_IDENTITI_MP, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	for e in data:
		if typeof(e) == TYPE_DICTIONARY:
			_identiti_terpakai.append({
				"nama": str(e.get("nama", "")),
				"email": str(e.get("email", "")),
			})
	print("[Server] %d pasangan identiti multiplayer terpakai dimuatkan" % _identiti_terpakai.size())

## Simpan rekod pasangan nama/email rawak yang sudah diberi.
func _simpan_identiti_server() -> void:
	var f := FileAccess.open(FAIL_IDENTITI_MP, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_identiti_terpakai))
	f.close()

## Semak sama ada email sudah pernah diberi kepada klien lain.
func _identiti_email_terpakai(email: String) -> bool:
	for e in _identiti_terpakai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("email", "")) == email:
			return true
	return false

## Jana satu pasangan nama/email rawak yang belum pernah diberi.
func _jana_pasangan_identiti() -> Dictionary:
	var nama_pool := [
		"Aisyah", "Badrul", "Chandra", "Diana", "Ehsan", "Farah", "Gopal",
		"Hazim", "Irfan", "Jasmine", "Kamal", "Laila", "Muthu", "Nadia",
		"Omar", "Priya", "Qistina", "Razak", "Siti", "Tan", "Umar", "Vijay",
		"Wan", "Xinyi", "Yusof", "Zainab", "Amir", "Bella", "Cikgu", "Danial",
		"Elina", "Firdaus", "Gina", "Hafiz", "Izzat", "Julia", "Khalid",
		"Lina", "Mira", "Naufal", "Putri", "Qamar", "Rina", "Syafiq",
		"Tasha", "Umi", "Vikram", "Wati", "Yana", "Zulkifli",
	]
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var percubaan := 0
	while percubaan < 10000:
		percubaan += 1
		var nama_asas: String = str(nama_pool[rng.randi() % nama_pool.size()])
		var nombor := rng.randi_range(100, 999)
		var nama_penuh := "%s%d" % [nama_asas, nombor]
		var email := "%s%d@shootingstar.test" % [nama_asas.to_lower(), nombor]
		if not _identiti_email_terpakai(email):
			return {"nama": nama_penuh, "email": email}
	# Sandaran: nama unik berdasarkan masa.
	var sandaran := "Pemain%d" % Time.get_ticks_msec()
	return {"nama": sandaran, "email": "%s@shootingstar.test" % sandaran.to_lower()}


## Skill MP: nilai rasmi disimpan dalam profil karakter (email -> profil["skill"]).
func _skill_untuk_email(email: String) -> Dictionary:
	var profil = _karakter_untuk_email(email)
	if typeof(profil) != TYPE_DICTIONARY:
		return SkillRef.lalai()
	var d: Dictionary = profil
	d["skill"] = SkillRef.normalis_data(d.get("skill", {}))
	return d["skill"]

func _skill_nilai_email(email: String, kunci: String) -> float:
	return SkillRef.nilai(_skill_untuk_email(email), kunci)

func _skill_darab_email(email: String, kunci: String) -> float:
	return SkillRef.darab(_skill_untuk_email(email), kunci)

func _skill_kadar_masa_email(email: String, kunci: String) -> float:
	return SkillRef.kadar_masa(_skill_untuk_email(email), kunci)

## Faktor kecekapan Power Systems pemain pertama yang siap (dipakai PowerGrid).
func _faktor_power_server() -> float:
	for id_k in _klien.keys():
		if _klien.has(id_k) and bool(_klien[id_k].get("siap", false)):
			var e := _email_klien(int(id_k))
			if e != "":
				return _skill_darab_email(e, "power_usage")
	return 1.0

func _faktor_repair_struktur_email(email: String) -> float:
	if email == "":
		return 1.0
	return clampf(_skill_darab_email(email, "construction_repair_cost") / maxf(1.0,
		_skill_darab_email(email, "mechanic_repair")), 0.1, 1.0)

func _hantar_skill(id: int) -> void:
	if not _klien.has(id):
		return
	var email := _email_klien(id)
	if email == "":
		return
	_hantar(id, {"type": "skill_sync", "skill": _skill_untuk_email(email)})

## Catat satu aksi skill di server melalui fungsi kongsi SkillRef.catat.
func _skill_catat_klien(id: int, aksi: String, jumlah: int = 1, kunci_tambahan: String = "") -> bool:
	if not _klien.has(id) or jumlah <= 0:
		return false
	var email := _email_klien(id)
	if email == "":
		return false
	var profil = _karakter_untuk_email(email)
	if typeof(profil) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = profil
	var data_skill: Dictionary = SkillRef.normalis_data(d.get("skill", {}))
	if not SkillRef.catat(data_skill, aksi, jumlah, kunci_tambahan):
		return false
	d["skill"] = data_skill
	_karakter_klien[_kunci_email_karakter(email)] = d
	_karakter_kotor = true
	_hantar_skill(id)
	return true

func _simpan_karakter_kotor(delta: float) -> void:
	if not _karakter_kotor:
		return
	_masa_simpan_karakter += delta
	if _masa_simpan_karakter >= 2.0:
		_simpan_karakter()

# ---- DEBUG BOT: mod debug NPC, paparan Bot Path, teleport ----
var _debug_bot_aktif: bool = true
var _debug_bot_path_global: bool = false
var _debug_bot_path_masa: Dictionary = {}
var _debug_modul_aktif: String = "auto"
const DEBUG_MODUL_SAH: Array = ["auto", "mine", "energi", "craft", "storage", "pulih", "hunger", "thirsty", "overweight"]

func _klien_ialah_bot(id: int) -> bool:
	if not _klien.has(id):
		return false
	var k = _klien[id]
	if str(k.get("jenis_sambungan", "")) == "npc":
		return true
	var em := str(k.get("email", "")).strip_edges().to_lower()
	return em == "npc.pesa@shootingstar.test" or em == "bot@shootingstar.test"

func _klien_boleh_hantar_debug_path(id: int) -> bool:
	if not _klien.has(id):
		return false
	if _klien_ialah_bot(id):
		return true
	return str(_klien[id].get("email", "")).strip_edges().to_lower() == "bot@shootingstar.test"

func _klien_debug_bot(id: int) -> bool:
	if not _klien_ialah_bot(id):
		return false
	return bool(_klien[id].get("debug_bot", false)) or _debug_bot_aktif

func _debug_id_bot() -> int:
	var npc_h = get("_npc_host")
	var npc_id: int = int(get("_npc_id")) if get("_npc_id") != null else 0
	# Utamakan NPC dunia yang hidup walaupun id bukan 900001 atau dihidupkan kemudian.
	if npc_id > 0 and _klien.has(npc_id):
		if (npc_h != null and is_instance_valid(npc_h)) or str(_klien[npc_id].get("jenis_sambungan", "")) == "npc":
			return npc_id
	# NPC dalam rekod klien (hidup atau belum siap).
	for id in _klien.keys():
		if str(_klien[id].get("jenis_sambungan", "")) == "npc" and not bool(_klien[id].get("putus", false)):
			return int(id)
	# Bot rangkaian (ws/enet) termasuk bot@shootingstar.test.
	for id in _klien.keys():
		if _klien_ialah_bot(int(id)):
			return int(id)
	for id in _klien.keys():
		var k = _klien[id]
		if bool(k.get("putus", false)):
			continue
		if str(k.get("nama", "")) == "PesaTheBot":
			return int(id)
	return 0

func _debug_set_bot_path_aktif(aktif: bool) -> void:
	_debug_bot_path_global = aktif
	var npc_h = get("_npc_host")
	if npc_h != null and is_instance_valid(npc_h) and npc_h.has_method("set_debug_path_on"):
		npc_h.call("set_debug_path_on", aktif)
	for id in _klien.keys():
		if _klien_ialah_bot(int(id)) and str(_klien[id].get("jenis_sambungan", "")) != "npc":
			_hantar(int(id), {"type": "debug_state", "bot_path": aktif, "bot_debug": _debug_bot_aktif, "bot_modul": _debug_modul_aktif})

func _debug_kemas_path_aktif() -> void:
	var ada := false
	for id in _klien.keys():
		if _klien_ialah_bot(int(id)):
			continue
		var k = _klien[id]
		if not bool(k.get("siap", false)) or bool(k.get("putus", false)):
			continue
		if bool(k.get("bot_path", false)):
			ada = true
			break
	if ada != _debug_bot_path_global:
		_debug_set_bot_path_aktif(ada)

func _debug_sanit_modul(raw) -> String:
	var m := str(raw).strip_edges().to_lower()
	return m if DEBUG_MODUL_SAH.has(m) else "auto"

func _debug_hantar_modul_ke_bot(modul: String) -> void:
	var npc_h = get("_npc_host")
	if npc_h != null and is_instance_valid(npc_h) and npc_h.has_method("set_modul_paksa"):
		npc_h.call("set_modul_paksa", modul)
	for id in _klien.keys():
		if _klien_ialah_bot(int(id)) and str(_klien[int(id)].get("jenis_sambungan", "")) != "npc":
			_hantar(int(id), {"type": "debug_modul_set", "modul": modul})

func _debug_set_modul_aktif(modul: String) -> void:
	var m := _debug_sanit_modul(modul)
	if not _debug_bot_aktif:
		m = "auto"
	_debug_modul_aktif = m
	_debug_hantar_modul_ke_bot(m)
	for id in _klien.keys():
		if not _klien_ialah_bot(int(id)) and bool(_klien[int(id)].get("siap", false)):
			_hantar(int(id), {"type": "debug_state", "bot_debug": _debug_bot_aktif, "bot_modul": _debug_modul_aktif, "bot_path": bool(_klien[int(id)].get("bot_path", false))})

func _debug_set_bot_aktif(aktif: bool) -> void:
	_debug_bot_aktif = aktif
	if not aktif:
		_debug_modul_aktif = "auto"
		_debug_hantar_modul_ke_bot("auto")
	for id in _klien.keys():
		if _klien_ialah_bot(int(id)):
			_klien[id]["debug_bot"] = aktif
			if str(_klien[id].get("jenis_sambungan", "")) != "npc":
				_hantar(int(id), {"type": "debug_bot_set", "aktif": aktif})
	var npc_h = get("_npc_host")
	if npc_h != null and is_instance_valid(npc_h) and npc_h.has_method("set_debug_bot"):
		npc_h.call("set_debug_bot", aktif)
	var id_bot := _debug_id_bot()
	if id_bot > 0:
		var email_b := _email_klien(id_bot)
		if email_b != "":
			var v: Dictionary = call("_vital_email", email_b)
			if aktif:
				v["hp"] = int(v.get("max_hp", 100))
				v["mati"] = false
				v["masa_mati"] = 0
				v["hunger"] = 100.0
				v["thirsty"] = 100.0
				v["oxygen"] = 100.0
				v["baki_oxygen"] = 0.0
				v["baki_lapar"] = 0.0
				v["baki_dahaga"] = 0.0
				v["tenaga"] = float(v.get("max_energy", 100.0))
				_vital_kotor = true
				vital_update_bot_server(id_bot, v)
	for id in _klien.keys():
		if not _klien_ialah_bot(int(id)) and bool(_klien[id].get("siap", false)):
			_hantar(int(id), {"type": "debug_state", "bot_debug": aktif, "bot_modul": _debug_modul_aktif, "bot_path": bool(_klien[id].get("bot_path", false))})

func vital_update_bot_server(id_bot: int, v: Dictionary) -> void:
	if not _klien.has(id_bot) or not bool(_klien[id_bot].get("siap", false)):
		return
	_klien[id_bot]["vital_masa"] = Time.get_ticks_msec()
	_klien[id_bot]["vital_tenaga"] = float(v.get("tenaga", 0.0))
	_klien[id_bot]["vital_hp"] = int(v.get("hp", 0))
	_klien[id_bot]["vital_oxygen"] = float(v.get("oxygen", 0.0))
	_hantar(id_bot, {"type": "vital", "vital": call("_vital_untuk", _email_klien(id_bot))})

func _debug_teleport_bot(pos: Vector2, state: String = "auto") -> bool:
	var id_bot := _debug_id_bot()
	if id_bot <= 0:
		return false
	var pos_dalam := false
	if _dunia != null and is_instance_valid(_dunia):
		var ast := _dunia.get_node_or_null("Asteroid")
		if ast != null and ast.has_method("dalam_asteroid"):
			pos_dalam = bool(ast.call("dalam_asteroid", pos))
	var state_baru := state
	if state_baru != "base" and state_baru != "angkasa":
		state_baru = "base" if pos_dalam else "angkasa"
	var k: Dictionary = _klien[id_bot]
	var ialah_npc := str(k.get("jenis_sambungan", "")) == "npc"
	if ialah_npc:
		var npc_h = get("_npc_host")
		if npc_h != null and is_instance_valid(npc_h) and npc_h.has_method("debug_teleport"):
			npc_h.call("debug_teleport", pos, state_baru)
	else:
		# Bot rangkaian (ws/enet): suruh klien bot pindah serta-merta dan reset nav.
		_hantar(id_bot, {"type": "debug_teleport_bot", "x": pos.x, "y": pos.y, "state": state_baru})
	k["pos"] = pos
	k["lokasi"] = pos
	k["state"] = state_baru
	k["id_lapisan_kawasan"] = 0
	k["pos_dihantar"] = true
	k["bergerak"] = false
	k["paksa_snap_hingga"] = Time.get_ticks_msec() + 500
	_kotor = true
	print("[Server] Teleport bot id=%d ke (%.1f, %.1f) state=%s" % [id_bot, pos.x, pos.y, state_baru])
	if has_method("_hantar_world"):
		call("_hantar_world")
	return true

func _debug_sanit_titik(raw) -> Variant:
	if typeof(raw) != TYPE_ARRAY:
		return null
	var arr: Array = raw
	if arr.size() < 2:
		return null
	var x = arr[0]
	var y = arr[1]
	if typeof(x) != TYPE_FLOAT and typeof(x) != TYPE_INT:
		return null
	if typeof(y) != TYPE_FLOAT and typeof(y) != TYPE_INT:
		return null
	var fx := float(x)
	var fy := float(y)
	if not is_finite(fx) or not is_finite(fy):
		return null
	return [clampf(fx, -1000000.0, 1000000.0), clampf(fy, -1000000.0, 1000000.0)]

func _debug_sanit_bot_path(raw) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = raw
	var keluaran := {}
	keluaran["fasa"] = str(d.get("fasa", "")).substr(0, 32)
	keluaran["fasa_bot"] = str(d.get("fasa_bot", "")).substr(0, 32)
	var wp: Array = []
	var wp_mentah = d.get("waypoint", [])
	if typeof(wp_mentah) == TYPE_ARRAY:
		for p in wp_mentah:
			if wp.size() >= 96:
				break
			var t = _debug_sanit_titik(p)
			if t != null:
				wp.append(t)
	keluaran["waypoint"] = wp
	var sel: Array = []
	var sel_mentah = d.get("sel", [])
	if typeof(sel_mentah) == TYPE_ARRAY:
		for p in sel_mentah:
			if sel.size() >= 96:
				break
			var t = _debug_sanit_titik(p)
			if t != null:
				sel.append(t)
	keluaran["sel"] = sel
	var pintu := {}
	if typeof(d.get("pintu", null)) == TYPE_DICTIONARY:
		var pm: Dictionary = d["pintu"]
		for k in ["luar", "tengah", "dalam"]:
			if pm.has(k):
				var t = _debug_sanit_titik(pm[k])
				if t != null:
					pintu[k] = t
	keluaran["pintu"] = pintu
	for k in ["modul", "fasa_bot", "modul_paksa", "target", "pintu_arah", "bot"]:
		keluaran[k] = str(d.get(k, "")).substr(0, 48)
	var pos = _debug_sanit_titik(d.get("pos", null))
	if pos != null:
		keluaran["pos"] = pos
	var v := {}
	if typeof(d.get("vital", null)) == TYPE_DICTIONARY:
		var vm: Dictionary = d["vital"]
		for k in ["hp", "max_hp", "tool", "tool_max"]:
			v[k] = int(clampf(float(vm.get(k, 0)), 0.0, 1000000.0))
		for k in ["energy", "max_energy", "hunger", "max_hunger", "thirsty", "max_thirsty", "oxygen", "max_oxygen"]:
			v[k] = clampf(float(vm.get(k, 0.0)), 0.0, 1000000.0)
		v["tool_nama"] = str(vm.get("tool_nama", "")).substr(0, 32)
	keluaran["vital"] = v
	var grid_k := {}
	if typeof(d.get("grid", null)) == TYPE_DICTIONARY:
		var gm: Dictionary = d["grid"]
		var r := clampi(int(gm.get("r", 20)), 0, 24)
		var rows: Array = []
		var rm = gm.get("rows", [])
		var had := 2 * r + 1
		if typeof(rm) == TYPE_ARRAY:
			for baris in rm:
				if rows.size() >= had:
					break
				var teks := ""
				for ch in str(baris):
					if teks.length() >= had:
						break
					if "0123456.".contains(ch):
						teks += ch
				while teks.length() < had:
					teks += "."
				rows.append(teks)
		while rows.size() < had:
			rows.append(".".repeat(had))
		grid_k = {
			"cx": clampi(int(gm.get("cx", 0)), -100000, 100000),
			"cy": clampi(int(gm.get("cy", 0)), -100000, 100000),
			"r": r,
			"tile": clampf(float(gm.get("tile", 16.0)), 4.0, 64.0),
			"rows": rows,
		}
	keluaran["grid"] = grid_k
	return keluaran

func _debug_terima_bot_path(id: int, raw) -> void:
	if not _klien_boleh_hantar_debug_path(id):
		return
	if not _debug_bot_path_global:
		return
	var kini := Time.get_ticks_msec()
	if kini - int(_debug_bot_path_masa.get(id, 0)) < 100:
		return
	_debug_bot_path_masa[id] = kini
	var bersih := _debug_sanit_bot_path(raw)
	if bersih.is_empty():
		return
	var mesej := {"type": "bot_path", "data": bersih}
	for id_lain in _klien.keys():
		if int(id_lain) == id:
			continue
		var k = _klien[id_lain]
		if _klien_ialah_bot(int(id_lain)) or not bool(k.get("siap", false)) or bool(k.get("putus", false)):
			continue
		if not bool(k.get("bot_path", false)):
			continue
		_hantar(int(id_lain), mesej)

func terima_bot_path_npc(id_npc: int, data: Dictionary) -> void:
	_debug_terima_bot_path(id_npc, data)
