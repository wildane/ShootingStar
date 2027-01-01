extends Node

const GunUpgradeRef := preload("res://scene/astro/GunUpgrade.gd")

## Pengurus sambungan multiplayer ke server: ENet (UDP) atau WebSocket/WSS.
## Protokol JSON ringkas yang sama: {"type": ...} (init, world, pos).
## Satu klien memilih satu pengangkutan sahaja; OS menentukan lalai.

signal world_update(players)
signal init_received(data)
signal identiti_diterima(data)
signal sambungan_berjaya
signal sambungan_gagal
signal terputus
signal dunia_update(data)
signal kesan_update(data)
signal snapshot_binaan_update(data)
signal musuh_update(data)
signal kapal_update(data)
signal beg_update(data)
signal drop_update(data)
signal inventori_update(data)
signal smelter_update(data)
signal vital_update(vital)
signal grid_update(data)
signal power_update(data)
signal ralat_server(mesej)
signal karakter_kosong
signal karakter_dicipta(data)
signal karakter_dipilih(data)
signal karakter_ralat(mesej)
signal drone_state_update(data)
signal radar_update(sel)
signal bot_path_update(data)
signal debug_state_update(state)
signal debug_modul_server_update(modul)
signal debug_teleport_diterima(pos, state)
signal debug_bot_server_update(aktif)
signal debug_path_server_update(aktif)

## Debug Bot Path (paparan klien, default off) dan mod debug bot (default on).
var bot_path_aktif: bool = false
var bot_debug_aktif: bool = true
var bot_modul_aktif: String = "auto"
const MODUL_DEBUG_SAH: Array = ["auto", "mine", "energi", "craft", "storage", "pulih", "hunger", "thirsty", "overweight"]
var bot_path_terakhir: Dictionary = {}

## Jenis mesej snapshot state dunia. Klien simpan yang terakhir dipakai dan
## buang snapshot lebih lama (latest-wins ikut seq).
const JENIS_SNAPSHOT := ["world", "dunia", "musuh", "musuh_laju", "kapal", "beg", "smelter", "power", "grid"]
var _snapshot_terakhir_seq: Dictionary = {}
var _snapshot_terkini: Dictionary = {}
## Buffer untuk cantum semula snapshot yang dihantar berkeping.
var _snap_chunk_buf: Dictionary = {}
## Buffer kepingan radar berasingan (mesej radar_chunk).
var _radar_chunk_buf: Dictionary = {}
## Buffer kepingan grid binaan (mesej grid_chunk).
var _grid_chunk_buf: Dictionary = {}
## Had selamat buffer WebSocket (bait). Data radar dihantar berkeping, tetapi
## buffer besar mengelak mesej besar gagal senyap (ERR_OUT_OF_MEMORY).
const WS_BUFFER_BAIT := 4 * 1024 * 1024
## Kiraan untuk ujian/diagnostik: snapshot dibuang (lama) dan diterapkan.
var snapshot_dibuang := 0
var snapshot_diterapkan := 0

## Alamat dan port lalai multiplayer. Klien memilih ikut OS secara automatik:
## iOS/Android/PC guna ENet (UDP 7777); Web guna WSS melalui Caddy (port 443).
const HOST_MULTIPLAYER := "shootingstar.ddns.net"
const PORT_ENET := 7777
const URL_WSS := "wss://shootingstar.ddns.net"
const URL_ENET := "udp://shootingstar.ddns.net:7777"

## OS yang dikesan untuk label skrin sambungan dan pemilihan pengangkutan.
static func os_dikesan() -> String:
	if OS.has_feature("web"):
		return "Web"
	if OS.has_feature("ios"):
		return "iOS"
	if OS.has_feature("android"):
		return "Android"
	var nama := OS.get_name()
	if nama == "iOS":
		return "iOS"
	if nama == "Android":
		return "Android"
	if nama == "Web" or nama == "HTML5":
		return "Web"
	return "PC"

## Normalisasi nama OS untuk paparan dan ujian (iOS/Android/PC/Web).
static func normal_os(nama_os: String = "") -> String:
	var os_n := nama_os.strip_edges()
	if os_n == "":
		return os_dikesan()
	match os_n.to_lower():
		"ios", "iphone", "ipad":
			return "iOS"
		"android":
			return "Android"
		"web", "html5", "browser":
			return "Web"
		"pc", "windows", "macos", "osx", "linux", "bsd", "freebsd", "desktop", "x11":
			return "PC"
	return os_n

## Pemetaan OS -> protokol: Web guna WSS; iOS/Android/PC guna ENet.
static func protokol_untuk_os(nama_os: String = "") -> String:
	return "WSS" if normal_os(nama_os) == "Web" else "ENet"

## Label skrin sambungan, contoh: "iOS - ENet", "Web - WSS".
static func label_os_protokol(nama_os: String = "") -> String:
	var os_n := normal_os(nama_os)
	return "%s - %s" % [os_n, protokol_untuk_os(os_n)]

## Alamat lalai untuk OS. Port dan host sudah tertanam dalam klien.
static func url_untuk_os(nama_os: String = "") -> String:
	return URL_WSS if protokol_untuk_os(nama_os) == "WSS" else URL_ENET

## Kenal pengangkutan daripada skema URL: udp:// atau enet:// = ENet.
static func pengangkutan_dari_url(url: String) -> String:
	var u := url.strip_edges().to_lower()
	if u.begins_with("udp://") or u.begins_with("enet://"):
		return "enet"
	return "ws"

## Pecahkan udp://host:port atau enet://host:port kepada host dan port.
static func pecah_url_enet(url: String) -> Dictionary:
	var s := url.strip_edges()
	if s.begins_with("udp://"):
		s = s.substr(6)
	elif s.begins_with("enet://"):
		s = s.substr(7)
	if s.contains("/"):
		s = s.split("/")[0]
	var host := s
	var port := PORT_ENET
	if s.contains(":"):
		var bh := s.rsplit(":", true, 1)
		host = bh[0]
		port = int(bh[1])
	return {"host": host, "port": port}

## Objek pengangkutan aktif: WebSocketPeer atau ENetMultiplayerPeer.
## Kekal bernama `socket` supaya bot dan kod lama yang semak null terus berfungsi.
var socket = null
var pengangkutan := "ws"
var _url_paksa := ""
var user_id := ""
var username := ""
var email := ""
var nama := ""
var alamat := ""

## Nama pemain: ruang di hujung dibuang, ruang berpanjangan jadi satu ruang,
## aksara kawalan dibuang. Kosong atau terlalu panjang jadi "Player".
const NAMA_LALAI := "Player"
const NAMA_MAKS := 16
static func nama_sah(nilai: String) -> String:
	var teks := ""
	for c in nilai.strip_edges():
		if c.unicode_at(0) < 32 or c.unicode_at(0) == 127:
			continue
		if c == " " or c == "\t":
			if teks != "" and not teks.ends_with(" "):
				teks += " "
			continue
		teks += c
	teks = teks.strip_edges()
	if teks.length() > NAMA_MAKS:
		teks = teks.substr(0, NAMA_MAKS).strip_edges()
	if teks == "":
		return NAMA_LALAI
	return teks

## Semak format email ringkas: ada @ dan domain dengan titik.
static func email_sah(nilai: String) -> bool:
	var e := nilai.strip_edges()
	if e == "" or e.contains(" ") or e.contains("\t"):
		return false
	var bahagian := e.split("@")
	if bahagian.size() != 2:
		return false
	var lokal := bahagian[0]
	var domain := bahagian[1]
	if lokal == "" or domain == "":
		return false
	if not domain.contains("."):
		return false
	for label in domain.split("."):
		if label == "":
			return false
	return true
var aktif := false
var is_ready := false
## Fail identiti multiplayer setempat (sama dengan main_menu).
const FAIL_IDENTITI := "user://multiplayer_identiti.cfg"
## Benih dunia daripada server (0 = belum ada / mod single player).
var seed_dunia := 0
## Lokasi terakhir pemain ini daripada server: {x, y, state} atau {} bila tiada.
var pos_tersimpan: Dictionary = {}
## Inventori pemain ini daripada server: Array {id, nama, ikon_path, scene_path, kuantiti}.
var inventori_tersimpan: Array = []
## Keadaan smelter base daripada server: {keadaan: {...}} atau {}.
var smelter_tersimpan: Dictionary = {}
## HP dan tenaga pemain ini daripada server (nilai rasmi):
## {hp, max_hp, tenaga, max_energy, mati, ...} atau {} bila tiada.
var vital_tersimpan: Dictionary = {}
## Rekod radar pemain (senarai [x,y,...] flat) dari init server (MP).
var radar_tersimpan: Array = []
var grid_tersimpan: Dictionary = {}
var power_tersimpan: Dictionary = {}
## Snapshot binaan terkini dari server (on-demand), bukan cache join lama.
var snapshot_binaan_tersimpan: Dictionary = {}
## Snapshot beg terakhir dari server (untuk pulihkan bila level dimuat lewat).
var beg_tersimpan: Dictionary = {}
## Nama server daripada mesej init (MP); "" bila tiada.
var nama_server := ""
## Profil karakter tunggal akaun ini daripada server ({} = belum ada karakter).
var karakter_tersimpan: Dictionary = {}
## true setelah server semak karakter akaun ini (ada / tiada).
var karakter_semakan_siap := false
## Profil karakter aktif untuk sesi MP.
var karakter_aktif: Dictionary = {}
## Profil terpilih untuk dipakai ke pemain MP (logik visual sama SP).
var profil_terpilih: Dictionary = {}
## true setelah mesej "init" diproses untuk sambungan ini (reset bila putus).
## MultiplayerWorld semak penanda ini supaya tidak bergantung pada signal
## init_received yang mungkin sudah terlepas sebelum ia bersedia.
var init_diterima := false
## true setelah mesej "pos_tersimpan" berasingan diterima untuk sesi ini.
var pos_tersimpan_diterima := false
## true bila pos_tersimpan ialah join pertama akaun (untuk animasi spawn).
var pos_spawn_pertama := false
## true bila init membawa medan "inventori" (walaupun kosong).
var inventori_dari_init := false
## true setelah mesej "inventori" berasingan diterima untuk sesi ini.
var inventori_diterima := false
## Identifier sambungan bertambah setiap connect_server (untuk simulasi).
var _sesi_sambungan := 0
## true dalam proses server headless yang memiliki simulasi dunia.
var mod_server := false
## Ping terkini pemain ke server (ms); -1 bila belum diukur/tiada sambungan.
var ping_ms: int = -1
## Kadar data masuk + keluar sambungan semasa (KB/s), dikemas kini setiap saat.
var kelajuan_data_kbs: float = 0.0
var _masa_ping_hantar_ms: int = 0
var _masa_ping_seterusnya_ms: int = 0
var _bait_interval: int = 0
var _masa_interval_kbs: int = 0

var _menyambung := false
## Kadar masa smelter server (sama seperti MASA_LEBUR_SMELTER_KADAR dalam
## server/server.gd). Klien guna untuk gerakkan bar kemajuan antara mesej.
const MASA_LEBUR_SMELTER_KADAR := 2.0
## Had masa senyap (ms) sebelum klien anggap sambungan terputus (sama dengan
## MASA_TIMEOUT_MS server: 15 saat). App di latar belakang tidak _process,
## jadi semakan masa dibuat sebaik app kembali aktif.
const MASA_TIMEOUT_KLIEN_MS := 15000
## Selepas app kembali dari latar belakang, klien mesti terima sekurang-
## kurangnya satu paket dalam tempoh ini (saat) atau dianggap terputus.
const MASA_TUNGGU_RESUME := 2.0
## Tempoh grace server (saat) sebelum char didespawn selepas putus.
## Dikemas kini daripada medan "masa_grace" dalam mesej init.
var masa_grace_putus: float = 30.0
## Sebab putus terakhir (contoh "sesi ditendang" atau "heartbeat timeout").
var sebab_terputus: String = ""
## Masa unix (saat) paket terakhir diterima dari server.
var _masa_paket_terakhir := 0.0
## Masa unix mula menunggu paket selepas app kembali dari latar belakang (-1 = tiada).
var _masa_semak_resume := -1.0
var _paket_selepas_resume := false

func _ready() -> void:
	# Kekal berjalan walaupun SceneTree dipause (menu simpan/peta).
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Ujian headless boleh guna alamat tempatan tanpa mengubah UI pemain.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mp-url="):
			_url_paksa = arg.trim_prefix("--mp-url=")

## Alamat sambungan lalai untuk sesi ini (OS atau override ujian --mp-url=).
func url_lalai() -> String:
	if _url_paksa != "":
		return _url_paksa
	return url_untuk_os()

func _notification(what: int) -> void:
	# iOS/Android menghentikan app di latar belakang; WebSocket mungkin sudah
	# ditutup atau digantung oleh sistem. Semak sebaik app kembali aktif.
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_mula_semak_resume()

func connect_server(url: String, email_pemain: String = "", nama_pemain: String = "") -> Error:
	putuskan()
	alamat = url
	email = email_pemain.strip_edges()
	nama = nama_sah(nama_pemain)
	_menyambung = true
	_masa_paket_terakhir = 0.0
	_masa_semak_resume = -1.0
	_paket_selepas_resume = false
	sebab_terputus = ""
	_sesi_sambungan += 1
	_reset_penanda_sesi()
	pengangkutan = pengangkutan_dari_url(url)
	var ralat := OK
	if pengangkutan == "enet":
		var info := pecah_url_enet(url)
		var enet := ENetMultiplayerPeer.new()
		ralat = enet.create_client(str(info["host"]), int(info["port"]))
		if ralat != OK:
			socket = null
			_menyambung = false
			sambungan_gagal.emit()
			return ralat
		enet.set_target_peer(1)
		enet.set_transfer_channel(0)
		enet.set_transfer_mode(MultiplayerPeer.TRANSFER_MODE_RELIABLE)
		socket = enet
	else:
		var ws := WebSocketPeer.new()
		ws.inbound_buffer_size = WS_BUFFER_BAIT
		ws.outbound_buffer_size = WS_BUFFER_BAIT
		ralat = ws.connect_to_url(url)
		if ralat != OK:
			socket = null
			_menyambung = false
			sambungan_gagal.emit()
			return ralat
		socket = ws
	return ralat

func _reset_penanda_sesi() -> void:
	init_diterima = false
	karakter_tersimpan = {}
	karakter_semakan_siap = false
	karakter_aktif = {}
	profil_terpilih = {}
	pos_tersimpan_diterima = false
	pos_spawn_pertama = false
	inventori_dari_init = false
	inventori_diterima = false
	ping_ms = -1
	kelajuan_data_kbs = 0.0
	_masa_ping_hantar_ms = 0
	_masa_ping_seterusnya_ms = 0
	_bait_interval = 0
	_masa_interval_kbs = Time.get_ticks_msec()
	# Cache snapshot ikut sesi/akaun; jangan bawa state akaun lama.
	snapshot_binaan_tersimpan = {}
	_snapshot_terakhir_seq = {}
	_snapshot_terkini = {}
	_radar_chunk_buf.clear()
	_grid_chunk_buf.clear()
	snapshot_dibuang = 0
	snapshot_diterapkan = 0

## Kosongkan semua cache state sesi (data dari server) supaya sesi lama
## tidak terbawa ke sambungan/join seterusnya.
func _rtt_enet_ms() -> int:
	var enet := socket as ENetMultiplayerPeer
	if enet == null:
		return -1
	if not enet.has_method("get_peer"):
		return -1
	var peer = enet.get_peer(1)
	if peer == null:
		return -1
	if not peer.has_method("get_statistic"):
		return -1
	# Godot 4: PEER_ROUND_TRIP_TIME.
	return int(peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))

func _kosongkan_state_sesi() -> void:
	seed_dunia = 0
	nama_server = ""
	karakter_tersimpan = {}
	karakter_semakan_siap = false
	karakter_aktif = {}
	profil_terpilih = {}
	pos_tersimpan = {}
	pos_tersimpan_diterima = false
	pos_spawn_pertama = false
	inventori_tersimpan = []
	smelter_tersimpan = {}
	vital_tersimpan = {}
	radar_tersimpan = []
	grid_tersimpan = {}
	power_tersimpan = {}
	snapshot_binaan_tersimpan = {}
	beg_tersimpan = {}
	_reset_penanda_sesi()

func putuskan() -> void:
	var sm: Node = get_node_or_null("/root/SaveManager")
	var perlu_bersih_mp: bool = aktif or (sm != null and bool(sm.get("sesi_mp")))
	sebab_terputus = ""
	if socket != null:
		var s = socket
		socket = null
		if s is WebSocketPeer:
			(s as WebSocketPeer).close()
		elif s is ENetMultiplayerPeer:
			(s as ENetMultiplayerPeer).close()
	is_ready = false
	_menyambung = false
	aktif = false
	user_id = ""
	_masa_paket_terakhir = 0.0
	_masa_semak_resume = -1.0
	_paket_selepas_resume = false
	pengangkutan = "ws"
	_kosongkan_state_sesi()
	# Keluar MP: buang state sesi MP daripada autoload SP (inventori, slot,
	# data_player). Fail save single player tidak disentuh.
	if perlu_bersih_mp and sm != null and sm.has_method("bersihkan_sesi_mp"):
		sm.call("bersihkan_sesi_mp")

## App kembali dari latar belakang: jika soket sudah tertutup, putus sekarang;
## jika masih terbuka, tunggu paket pertama dalam MASA_TUNGGU_RESUME supaya
## sambungan yang digantung sistem tidak kelihatan masih hidup.
func _mula_semak_resume() -> void:
	if socket == null or not is_ready:
		return
	if pengangkutan == "enet":
		var enet := socket as ENetMultiplayerPeer
		if enet == null or enet.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
			_putus_paksa("soket tertutup selepas latar belakang")
			return
		_masa_semak_resume = Time.get_unix_time_from_system()
		_paket_selepas_resume = false
		return
	var ws := socket as WebSocketPeer
	if ws == null:
		return
	ws.poll()
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		_putus_paksa("soket tertutup selepas latar belakang")
		return
	_masa_semak_resume = Time.get_unix_time_from_system()
	_paket_selepas_resume = false

## Tutup soket secara paksa dan maklumkan pemain sambungan terputus.
func _putus_paksa(sebab: String) -> void:
	var pernah_bersambung := is_ready
	var sm: Node = get_node_or_null("/root/SaveManager")
	var perlu_bersih_mp: bool = aktif or (sm != null and bool(sm.get("sesi_mp")))
	sebab_terputus = sebab
	if socket != null:
		var s = socket
		socket = null
		if s is WebSocketPeer:
			var ws := s as WebSocketPeer
			if ws.get_ready_state() == WebSocketPeer.STATE_OPEN or ws.get_ready_state() == WebSocketPeer.STATE_CONNECTING:
				ws.close()
		elif s is ENetMultiplayerPeer:
			(s as ENetMultiplayerPeer).close()
	is_ready = false
	_menyambung = false
	aktif = false
	user_id = ""
	_masa_paket_terakhir = 0.0
	_masa_semak_resume = -1.0
	_paket_selepas_resume = false
	pengangkutan = "ws"
	_kosongkan_state_sesi()
	if perlu_bersih_mp and sm != null and sm.has_method("bersihkan_sesi_mp"):
		sm.call("bersihkan_sesi_mp")
	if pernah_bersambung:
		print("[Network] Terputus (%s)" % sebab)
		terputus.emit()

## Togol paparan Bot Path. Bila off, tiada data dihantar dan garisan dilukis.
func set_bot_path(aktif: bool) -> void:
	bot_path_aktif = aktif
	if not aktif:
		bot_path_terakhir = {}
		bot_path_update.emit({})
	if is_ready:
		send({"type": "debug_set", "bot_path": aktif})

## Togol mod debug bot NPC di server (kebal, tiada lapar/tenaga/dura turun).
func set_bot_debug(aktif: bool) -> void:
	bot_debug_aktif = aktif
	if not aktif:
		bot_modul_aktif = "auto"
	var mesej := {"type": "debug_set", "bot_debug": aktif}
	if not aktif:
		mesej["bot_modul"] = "auto"
	if is_ready:
		send(mesej)
	debug_state_update.emit({"bot_path": bot_path_aktif, "bot_debug": bot_debug_aktif, "bot_modul": bot_modul_aktif})

func set_bot_modul(modul: String) -> void:
	var m := str(modul).strip_edges().to_lower()
	if not MODUL_DEBUG_SAH.has(m) or not bot_debug_aktif:
		m = "auto"
	bot_modul_aktif = m
	if is_ready:
		send({"type": "debug_set", "bot_modul": m})
	debug_state_update.emit({"bot_path": bot_path_aktif, "bot_debug": bot_debug_aktif, "bot_modul": bot_modul_aktif})

## Minta server teleport bot NPC ke titik ujian (state "auto"/"base"/"angkasa").
func hantar_teleport_bot(pos: Vector2, state: String = "auto") -> void:
	if is_ready:
		send({"type": "debug_teleport_bot", "x": pos.x, "y": pos.y, "state": state})

func minta_debug_state() -> void:
	if is_ready:
		send({"type": "debug_minta"})

func send(data: Dictionary) -> void:
	if not is_ready or socket == null:
		return
	if pengangkutan == "enet":
		_hantar_enet(data)
		return
	var ws := socket as WebSocketPeer
	if ws == null or ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var teks := JSON.stringify(data)
	ws.send_text(teks)
	_bait_interval += teks.to_utf8_buffer().size()

func _hantar_enet(data: Dictionary) -> void:
	var enet := socket as ENetMultiplayerPeer
	if enet == null or enet.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	enet.set_target_peer(1)
	enet.set_transfer_channel(0)
	enet.set_transfer_mode(MultiplayerPeer.TRANSFER_MODE_RELIABLE)
	var bait := JSON.stringify(data).to_utf8_buffer()
	enet.put_packet(bait)
	_bait_interval += bait.size()

## Proses satu mesej snapshot: pulangkan true jika jenis snapshot (diqueue
## atau dibuang kerana lebih lama). Snapshot terkini dihantar melalui
## _sedut_snapshot_klien selepas semua paket bingkai dibaca.
func _masuk_snapshot(data: Dictionary) -> bool:
	var jenis := str(data.get("type", ""))
	if not JENIS_SNAPSHOT.has(jenis):
		return false
	var seq := int(data.get("seq", -1))
	var seq_lama := int(_snapshot_terakhir_seq.get(jenis, -1))
	if seq >= 0 and seq <= seq_lama:
		snapshot_dibuang += 1
		return true
	if seq >= 0:
		_snapshot_terakhir_seq[jenis] = seq
	_snapshot_terkini[jenis] = data
	return true

## Cantum semula snapshot yang dihantar berkeping. Hanya dipakai bila semua
## kepingan diterima; snapshot lama (seq <= seq terakhir) dibuang.
func _terima_snap_chunk(data: Dictionary) -> void:
	var jenis := str(data.get("snap", ""))
	if jenis == "" or not JENIS_SNAPSHOT.has(jenis):
		return
	var seq := int(data.get("seq", -1))
	var seq_lama := int(_snapshot_terakhir_seq.get(jenis, -1))
	if seq >= 0 and seq <= seq_lama:
		snapshot_dibuang += 1
		return
	var total := int(data.get("n", 0))
	var idx := int(data.get("i", 0))
	if total <= 0 or idx < 0 or idx >= total:
		return
	# Buang buffer lama untuk jenis ini (seq lebih kecil).
	for k in _snap_chunk_buf.keys():
		var b: Dictionary = _snap_chunk_buf[k]
		if str(b.get("jenis", "")) == jenis and int(b.get("seq", -1)) < seq:
			_snap_chunk_buf.erase(k)
	var key := "%s|%d" % [jenis, seq]
	if not _snap_chunk_buf.has(key):
		_snap_chunk_buf[key] = {"jenis": jenis, "seq": seq, "total": total, "parts": [], "diterima": 0, "masa": Time.get_ticks_msec()}
		for _i in range(total):
			(_snap_chunk_buf[key]["parts"] as Array).append(null)
	# Buang buffer lama (>2 s) supaya kepingan hilang tidak tersangkut selamanya.
	var kini_ms := Time.get_ticks_msec()
	for k in _snap_chunk_buf.keys().duplicate():
		var b: Dictionary = _snap_chunk_buf[k]
		if kini_ms - int(b.get("masa", kini_ms)) > 2000:
			_snap_chunk_buf.erase(k)
	var buf: Dictionary = _snap_chunk_buf[key]
	if not buf.has("masa"):
		buf["masa"] = kini_ms
	if int(buf.get("total", 0)) != total:
		return
	var parts: Array = buf["parts"]
	if parts[idx] == null:
		parts[idx] = str(data.get("d", ""))
		buf["diterima"] = int(buf.get("diterima", 0)) + 1
	if int(buf.get("diterima", 0)) < total:
		return
	var teks := ""
	for p in parts:
		teks += str(p)
	var parsed = JSON.parse_string(teks)
	if typeof(parsed) != TYPE_DICTIONARY:
		_snap_chunk_buf.erase(key)
		return
	if seq >= 0:
		_snapshot_terakhir_seq[jenis] = seq
	_snapshot_terkini[jenis] = parsed
	_snap_chunk_buf.erase(key)

## Cantum kepingan grid binaan. Bila semua keping tiba, jadikan snapshot grid
## terkini supaya _sedut_snapshot_klien memaparkannya melalui grid_update.
func _terima_grid_chunk(data: Dictionary) -> void:
	var seq := int(data.get("seq", -1))
	var idx := int(data.get("i", -1))
	var total := int(data.get("n", 0))
	var bahagian = data.get("d", null)
	if seq < 0 or total <= 0 or total > 100000 or idx < 0 or idx >= total or typeof(bahagian) != TYPE_STRING:
		return
	var seq_lama := int(_snapshot_terakhir_seq.get("grid", -1))
	if seq <= seq_lama:
		snapshot_dibuang += 1
		return
	for k in _grid_chunk_buf.keys():
		var b: Dictionary = _grid_chunk_buf[k]
		if int(b.get("seq", -1)) < seq:
			_grid_chunk_buf.erase(k)
	var key := str(seq)
	if not _grid_chunk_buf.has(key):
		var parts: Array = []
		for _i in range(total):
			parts.append(null)
		_grid_chunk_buf[key] = {"seq": seq, "total": total, "parts": parts, "diterima": 0, "masa": Time.get_ticks_msec()}
	var buf: Dictionary = _grid_chunk_buf[key]
	if int(buf.get("total", 0)) != total:
		_grid_chunk_buf.erase(key)
		return
	var parts2: Array = buf["parts"]
	if parts2[idx] == null:
		parts2[idx] = str(bahagian)
		buf["diterima"] = int(buf.get("diterima", 0)) + 1
	# Buang buffer lama (>30 s) supaya kepingan grid tidak menimbun.
	var kini_ms := Time.get_ticks_msec()
	for k in _grid_chunk_buf.keys().duplicate():
		var b: Dictionary = _grid_chunk_buf[k]
		if kini_ms - int(b.get("masa", kini_ms)) > 30000:
			_grid_chunk_buf.erase(k)
	if int(buf.get("diterima", 0)) < total:
		return
	var teks := ""
	for p in parts2:
		teks += str(p)
	var parsed = JSON.parse_string(teks)
	_grid_chunk_buf.erase(key)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	if str(parsed.get("type", "")) != "grid" or typeof(parsed.get("data", null)) != TYPE_DICTIONARY:
		return
	var seq_hantar := int(parsed.get("seq", seq))
	if seq_hantar <= int(_snapshot_terakhir_seq.get("grid", -1)):
		snapshot_dibuang += 1
		return
	_snapshot_terakhir_seq["grid"] = seq_hantar
	_snapshot_terkini["grid"] = parsed

## Cantum kepingan radar berasingan. Bila semua keping tiba, isi radar_tersimpan
## dan maklumkan MapOverlay melalui signal radar_update.
func _terima_radar_chunk(data: Dictionary) -> void:
	var seq := int(data.get("seq", -1))
	var idx := int(data.get("i", -1))
	var total := int(data.get("n", 0))
	var bahagian = data.get("d", null)
	if seq < 0 or total <= 0 or total > 100000 or idx < 0 or idx >= total or typeof(bahagian) != TYPE_ARRAY:
		return
	var key: int = seq
	# Buang buffer urutan lama supaya tidak menimbun (hanya satu seq aktif).
	if not _radar_chunk_buf.is_empty() and not _radar_chunk_buf.has(key):
		_radar_chunk_buf.clear()
	if not _radar_chunk_buf.has(key):
		var parts: Array = []
		for _i in range(total):
			parts.append(null)
		_radar_chunk_buf[key] = {"total": total, "parts": parts, "diterima": 0}
	var buf: Dictionary = _radar_chunk_buf[key]
	if int(buf["total"]) != total:
		_radar_chunk_buf.erase(key)
		return
	var parts2: Array = buf["parts"]
	if parts2[idx] == null:
		parts2[idx] = bahagian
		buf["diterima"] = int(buf["diterima"]) + 1
	if int(buf["diterima"]) < total:
		return
	var hasil: Array = []
	for p in parts2:
		if typeof(p) != TYPE_ARRAY:
			_radar_chunk_buf.erase(key)
			return
		hasil.append_array(p)
	_radar_chunk_buf.erase(key)
	# Data rosak (bilangan ganjil atau terlalu besar) diabaikan.
	if hasil.size() % 2 != 0 or hasil.size() > 100000:
		return
	radar_tersimpan = hasil
	radar_update.emit(hasil)

## Terapkan snapshot terkini yang dikumpul dalam bingkai ini (satu per jenis).
func _sedut_snapshot_klien() -> void:
	if _snapshot_terkini.is_empty():
		return
	for jenis in _snapshot_terkini.keys():
		_pakai_snapshot(_snapshot_terkini[jenis])
	_snapshot_terkini.clear()

func _pakai_snapshot(data: Dictionary) -> void:
	match str(data.get("type", "")):
		"world":
			if data.has("players"):
				world_update.emit(data["players"])
		"dunia":
			dunia_update.emit(data)
		"musuh", "musuh_laju":
			musuh_update.emit(data)
		"kapal":
			kapal_update.emit(data)
		"beg":
			beg_tersimpan = data
			beg_update.emit(data)
		"smelter":
			if data.has("keadaan") and typeof(data["keadaan"]) == TYPE_DICTIONARY:
				smelter_tersimpan = data["keadaan"]
			smelter_update.emit(data)
		"grid":
			if data.has("data") and typeof(data["data"]) == TYPE_DICTIONARY:
				grid_tersimpan = data["data"]
			grid_update.emit(data)
		"power":
			if data.has("data") and typeof(data["data"]) == TYPE_DICTIONARY:
				power_tersimpan = data["data"]
			power_update.emit(data)
	snapshot_diterapkan += 1

## Label protokol sambungan untuk paparan prestasi (ENet/WS/WSS).
func label_protokol_semasa() -> String:
	if pengangkutan == "enet":
		return "ENet"
	if alamat.strip_edges().to_lower().begins_with("wss://"):
		return "WSS"
	return "WS"

## Ikon fallback ikut id item (sama seperti scene/Item dan server).
const IKON_ITEM_IKUT_ID := {
	"item_0038": "res://assets/aurora/icon_baju.png",
	"item_0039": "res://assets/aurora/icon_helmet.png",
	"item_0040": "res://assets/aurora/icon_shoe.png",
	"item_0041": "res://assets/aurora/icon_glove.png",
	"item_0042": "res://assets/aurora/icon_backpack.png",
	"item_0043": "res://scene/Item/0043Pistol/Image_pistol.png",
	"item_0044": "res://scene/Item/0044Pickaxe/Image_pickaxe.png",
	"item_0045": "res://scene/Item/0045Drill/Image_drill.png",
	"item_0046": "res://scene/Item/0046Oxyfuel/Image_oxyfuel.png",
	"item_0047": "res://scene/Item/0047Flashlight/flashlight_256.png",
	"item_0048": "res://scene/Item/0048ElectronicComponent/electronic_component_256.png",
	"item_0049": "res://scene/Item/0049Cable/cable_256.png",
	"item_0050": "res://scene/Item/0050Fuse/fuse_256.png",
	"item_0051": "res://scene/Item/0051Battery/battery_256.png",
}

## Laluan ikon untuk mesej drop: server hantar ikon_path (PNG/tekstur).
static func laluan_ikon_item(data_barang: Dictionary) -> String:
	if GunUpgradeRef.adalah_gun(data_barang):
		return GunUpgradeRef.laluan_ikon(data_barang)
	var ikon = data_barang.get("ikon", null)
	if ikon is Texture2D:
		var rp: String = (ikon as Texture2D).resource_path
		if rp.begins_with("res://"):
			return rp
	var p := str(data_barang.get("ikon_path", ""))
	if p.begins_with("res://"):
		return p
	if typeof(ikon) == TYPE_STRING:
		var s := str(ikon).strip_edges()
		if s.begins_with("res://"):
			return s
	var id_item := str(data_barang.get("id", ""))
	if IKON_ITEM_IKUT_ID.has(id_item):
		return str(IKON_ITEM_IKUT_ID[id_item])
	return ""

## Baca semula ikon daripada scene item bila ikon_path hilang/tak sah.
static func ikon_dari_scene(scene_path: String) -> Texture2D:
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return null
	var scene := load(scene_path) as PackedScene
	if scene == null:
		return null
	var item := scene.instantiate()
	if item == null:
		return null
	var ikon = item.get("ikon_barang") if "ikon_barang" in item else null
	item.free()
	return ikon as Texture2D

## Ikon drop yang betul untuk beg/popup: PNG sah dahulu, kemudian scene item.
static func ikon_item(data_barang: Dictionary) -> Texture2D:
	var laluan := laluan_ikon_item(data_barang)
	if laluan != "" and ResourceLoader.exists(laluan):
		var t := load(laluan) as Texture2D
		if t != null:
			return t
	return ikon_dari_scene(str(data_barang.get("scene_path", "")))

## Hantar tindakan buang item ke server: server yang sahkan stok.
func inventori_buang(id_barang: String, jumlah: int = 1, uid_item: String = "") -> void:
	if id_barang == "" or jumlah <= 0:
		return
	var mesej := {"type": "inventori_buang", "id": id_barang, "jumlah": jumlah}
	if uid_item != "":
		mesej["uid"] = uid_item
	send(mesej)

## Hantar tindakan pindah item: arah "ke_kapal" atau "ke_beg".
func inventori_pindah(id_barang: String, jumlah: int, arah: String, uid_item: String = "") -> void:
	if id_barang == "" or jumlah <= 0:
		return
	var mesej := {"type": "inventori_pindah", "id": id_barang, "jumlah": jumlah, "arah": arah}
	if uid_item != "":
		mesej["uid"] = uid_item
	send(mesej)

## Minta server hantar semula inventori (selepas beg tempatan ubah).
func inventori_minta() -> void:
	send({"type": "inventori_minta"})

## Pindah 1 unit equipment antara inventori pemain dan slot equipment (MP).
func equip_aksi(id_barang: String, slot: String, pakai: bool, durability: int = -1, uid_item: String = "") -> void:
	if id_barang == "" or slot == "":
		return
	var mesej := {"type": "equip_aksi", "id": id_barang, "slot": slot, "pakai": pakai}
	if durability >= 0:
		mesej["durability"] = durability
	if uid_item != "":
		mesej["uid"] = uid_item
	send(mesej)

## Hantar durability peralatan yang dipakai ke server MP.
func dur_sync(data: Dictionary) -> void:
	send({"type": "dur_sync", "data": data})

## Minta server kurangkan durability alat/Aurora untuk aksi kongsi (SP & MP).
func dur_guna(slot: String, jenis: String, n: int = 1) -> void:
	if slot == "" or jenis == "" or n <= 0:
		return
	send({"type": "dur_guna", "slot": slot, "jenis": jenis, "n": n})

## Beritahu server item dipakai sudah patah (durability 0) dan perlu
## dipulangkan ke inventori dengan durability yang sama.
func dur_patah(id_barang: String, slot: String, jenis: String, data: Dictionary) -> void:
	if id_barang == "":
		return
	send({"type": "dur_patah", "id": id_barang, "slot": slot, "jenis": jenis,
		"durability": int(data.get("durability", 0))})

## Minta server guna (makan/minum) satu item makanan/minuman dari inventori.
func inventori_guna(id_barang: String) -> void:
	if id_barang == "":
		return
	send({"type": "item_guna", "id": id_barang})

## Minta server guna (makan/minum) satu item dari beg barang di dunia.
func beg_guna(id_beg: int, id_barang: String) -> void:
	if id_beg <= 0 or id_barang == "":
		return
	send({"type": "beg_guna", "beg": id_beg, "id": id_barang})

## Minta server guna (makan/minum) satu item dari inventori kapal.
func kapal_guna(id_kapal: int, id_barang: String) -> void:
	if id_kapal <= 0 or id_barang == "":
		return
	send({"type": "kapal_guna", "kapal": id_kapal, "id": id_barang})

## Hantar satu tindakan smelter base ke server (server yang sahkan).
func smelter_aksi(data: Dictionary) -> void:
	var mesej := data.duplicate()
	mesej["type"] = "smelter_aksi"
	send(mesej)

## Semakan tamat sambungan (WS tertutup atau ENet terputus) tanpa panggil
## balik terputus untuk cubaan sambungan yang gagal sebelum ready.
func _tamat_sambungan_tenang() -> void:
	var pernah_bersambung := is_ready
	var sedang_menyambung := _menyambung
	var sm: Node = get_node_or_null("/root/SaveManager")
	var perlu_bersih_mp: bool = aktif or (sm != null and bool(sm.get("sesi_mp")))
	socket = null
	is_ready = false
	_menyambung = false
	aktif = false
	user_id = ""
	_masa_paket_terakhir = 0.0
	_masa_semak_resume = -1.0
	_paket_selepas_resume = false
	pengangkutan = "ws"
	_kosongkan_state_sesi()
	if perlu_bersih_mp and sm != null and sm.has_method("bersihkan_sesi_mp"):
		sm.call("bersihkan_sesi_mp")
	if pernah_bersambung:
		sebab_terputus = "sambungan tertutup"
		print("[Network] Terputus")
		terputus.emit()
	elif sedang_menyambung:
		sambungan_gagal.emit()

## Pakai data skill daripada mesej server MP. skill_sync menghantar "skill"
## di aras atas; karakter_dicipta/karakter_dipilih menghantar skill dalam
## "profil". Guna logik SkillManager yang sama dengan SP.
func _pakai_skill_data(data: Dictionary) -> bool:
	if not has_node("/root/SkillManager"):
		return false
	var sk = data.get("skill", null)
	if typeof(sk) != TYPE_DICTIONARY:
		var profil = data.get("profil", null)
		if typeof(profil) == TYPE_DICTIONARY:
			sk = (profil as Dictionary).get("skill", null)
	if typeof(sk) != TYPE_DICTIONARY:
		return false
	SkillManager.pakai(sk)
	return true

## Baca paket WS untuk satu bingkai. Pulangkan true bila sambungan terbuka.
func _proses_ws_klien() -> bool:
	var ws := socket as WebSocketPeer
	if ws == null:
		return false
	ws.poll()
	var keadaan := ws.get_ready_state()
	if keadaan == WebSocketPeer.STATE_OPEN:
		if not is_ready:
			is_ready = true
			_menyambung = false
			_masa_paket_terakhir = Time.get_unix_time_from_system()
			print("[Network] READY")
			# Hantar email dan nama pemain dahulu; server hanya hantar init selepas ini.
			var teks_join := JSON.stringify({"type": "join", "email": email, "name": nama})
			ws.send_text(teks_join)
			_bait_interval += teks_join.to_utf8_buffer().size()
			sambungan_berjaya.emit()
		_paket_masuk_semasa.clear()
		while ws.get_available_packet_count() > 0:
			_paket_masuk_semasa.append(ws.get_packet().get_string_from_utf8())
		return true
	if keadaan == WebSocketPeer.STATE_CLOSED or keadaan == WebSocketPeer.STATE_CLOSING:
		_tamat_sambungan_tenang()
	return false

## Baca paket ENet untuk satu bingkai. Pulangkan true bila sambungan terbuka.
func _proses_enet_klien() -> bool:
	var enet := socket as ENetMultiplayerPeer
	if enet == null:
		return false
	var keadaan := enet.get_connection_status()
	if keadaan == MultiplayerPeer.CONNECTION_DISCONNECTED:
		_tamat_sambungan_tenang()
		return false
	enet.poll()
	keadaan = enet.get_connection_status()
	if keadaan == MultiplayerPeer.CONNECTION_DISCONNECTED:
		_tamat_sambungan_tenang()
		return false
	if keadaan != MultiplayerPeer.CONNECTION_CONNECTED:
		return false
	if not is_ready:
		is_ready = true
		_menyambung = false
		_masa_paket_terakhir = Time.get_unix_time_from_system()
		print("[Network] READY (ENet)")
		# Protokol JSON sama: join dengan emel dan nama dahulu.
		_hantar_enet({"type": "join", "email": email, "name": nama})
		sambungan_berjaya.emit()
	_paket_masuk_semasa.clear()
	while enet.get_available_packet_count() > 0:
		_paket_masuk_semasa.append(enet.get_packet().get_string_from_utf8())
	return true

var _paket_masuk_semasa: Array[String] = []

func _process(_delta):
	if socket == null:
		return
	var boleh := _proses_enet_klien() if pengangkutan == "enet" else _proses_ws_klien()
	if boleh and socket != null:
		var ada_paket := not _paket_masuk_semasa.is_empty()
		for msg in _paket_masuk_semasa:
			_bait_interval += msg.to_utf8_buffer().size()
			var data = JSON.parse_string(msg)
			if typeof(data) != TYPE_DICTIONARY:
				continue
			if str(data.get("type", "")) == "snap_chunk":
				_terima_snap_chunk(data)
				continue
			if str(data.get("type", "")) == "grid_chunk":
				_terima_grid_chunk(data)
				continue
			if str(data.get("type", "")) == "radar_chunk":
				_terima_radar_chunk(data)
				continue
			if _masuk_snapshot(data):
				continue
			if str(data.get("type", "")) == "init":
				user_id = str(data.get("id", ""))
				nama_server = str(data.get("nama_server", "")).strip_edges()
				if data.has("seed"):
					seed_dunia = int(data["seed"])
				if data.has("masa_grace"):
					masa_grace_putus = clampf(float(data["masa_grace"]), 0.1, 120.0)
				pos_tersimpan = {}
				pos_tersimpan_diterima = false
				if data.has("pos_tersimpan") and typeof(data["pos_tersimpan"]) == TYPE_DICTIONARY:
					pos_tersimpan = data["pos_tersimpan"]
					# Keserasian server lama yang masih bawa pos dalam init.
					pos_tersimpan_diterima = true
				vital_tersimpan = {}
				if data.has("vital") and typeof(data["vital"]) == TYPE_DICTIONARY:
					vital_tersimpan = data["vital"]
				radar_tersimpan = []
				_radar_chunk_buf.clear()
				_grid_chunk_buf.clear()
				# Keserasian server lama: init masih boleh bawa radar_dilalui.
				if data.has("radar_dilalui") and typeof(data["radar_dilalui"]) == TYPE_ARRAY:
					radar_tersimpan = data["radar_dilalui"]
				grid_tersimpan = {}
				if data.has("grid") and typeof(data["grid"]) == TYPE_DICTIONARY:
					grid_tersimpan = data["grid"]
				# Snapshot server semasa join ialah sumber kebenaran (elak entri lama tersangkut).
				snapshot_binaan_tersimpan = {}
				beg_tersimpan = {}
				inventori_tersimpan = []
				inventori_dari_init = false
				inventori_diterima = false
				if data.has("inventori") and typeof(data["inventori"]) == TYPE_ARRAY:
					inventori_tersimpan = data["inventori"]
					inventori_dari_init = true
					inventori_diterima = true
				# Tanda sebelum signal: listener yang sambung lewat tetap nampak.
				init_diterima = true
				init_received.emit(data)
			elif str(data.get("type", "")) == "world":
				if data.has("players"):
					world_update.emit(data["players"])
			elif str(data.get("type", "")) == "dunia":
				dunia_update.emit(data)
			elif str(data.get("type", "")) == "kesan":
				# Kesan bina/plan/hapus disiarkan terus (real-time).
				# State penuh inverter/solar/plan dipulihkan melalui snapshot_binaan on-demand.
				kesan_update.emit(data)
			elif str(data.get("type", "")) == "snapshot_binaan":
				snapshot_binaan_tersimpan = data.duplicate(true)
				snapshot_binaan_update.emit(data)
			elif str(data.get("type", "")) == "musuh" or str(data.get("type", "")) == "musuh_laju":
				musuh_update.emit(data)
			elif str(data.get("type", "")) == "kapal":
				kapal_update.emit(data)
			elif str(data.get("type", "")) == "beg":
				beg_update.emit(data)
			elif str(data.get("type", "")) == "drone_state":
				drone_state_update.emit(data)
			elif str(data.get("type", "")) == "drop":
				drop_update.emit(data)
			elif str(data.get("type", "")) == "pos_tersimpan":
				if typeof(data.get("pos_tersimpan", null)) == TYPE_DICTIONARY:
					pos_tersimpan = data["pos_tersimpan"]
					pos_spawn_pertama = bool(data.get("spawn_pertama", false))
					pos_tersimpan_diterima = true
			elif str(data.get("type", "")) == "inventori":
				if data.has("items") and typeof(data["items"]) == TYPE_ARRAY:
					inventori_tersimpan = data["items"]
					inventori_diterima = true
					inventori_update.emit(data)
			elif str(data.get("type", "")) == "smelter":
				if data.has("keadaan") and typeof(data["keadaan"]) == TYPE_DICTIONARY:
					smelter_tersimpan = data["keadaan"]
				smelter_update.emit(data)
			elif str(data.get("type", "")) == "grid":
				if data.has("data") and typeof(data["data"]) == TYPE_DICTIONARY:
					grid_tersimpan = data["data"]
				grid_update.emit(data)
			elif str(data.get("type", "")) == "power":
				if data.has("data") and typeof(data["data"]) == TYPE_DICTIONARY:
					power_tersimpan = data["data"]
				power_update.emit(data)
			elif str(data.get("type", "")) == "skill_sync":
				# Data skill rasmi daripada server MP (sama bentuk dengan save SP).
				_pakai_skill_data(data)
			elif str(data.get("type", "")) == "vital":
				# Nilai rasmi HP/tenaga daripada server (hanya ke klien pemilik).
				var v = data.get("vital", data)
				if typeof(v) == TYPE_DICTIONARY:
					vital_tersimpan = v
					vital_update.emit(v)
			elif str(data.get("type", "")) == "bot_path":
				if bool(bot_path_aktif):
					var data_path = data.get("data", {})
					if typeof(data_path) == TYPE_DICTIONARY:
						bot_path_terakhir = data_path
						bot_path_update.emit(data_path)
			elif str(data.get("type", "")) == "debug_teleport_bot":
				var tx = data.get("x", null)
				var ty = data.get("y", null)
				if (typeof(tx) == TYPE_FLOAT or typeof(tx) == TYPE_INT) and (typeof(ty) == TYPE_FLOAT or typeof(ty) == TYPE_INT):
					var fx := float(tx)
					var fy := float(ty)
					if is_finite(fx) and is_finite(fy):
						debug_teleport_diterima.emit(Vector2(fx, fy), str(data.get("state", "auto")))
			elif str(data.get("type", "")) == "debug_bot_set":
				var aktif_bot := bool(data.get("aktif", false))
				bot_debug_aktif = aktif_bot
				debug_bot_server_update.emit(aktif_bot)
			elif str(data.get("type", "")) == "debug_path_set":
				var aktif_path := bool(data.get("aktif", false))
				bot_path_aktif = aktif_path
				debug_path_server_update.emit(aktif_path)
			elif str(data.get("type", "")) == "debug_modul_set":
				var mm := str(data.get("modul", "auto")).strip_edges().to_lower()
				if not MODUL_DEBUG_SAH.has(mm):
					mm = "auto"
				bot_modul_aktif = mm
				debug_modul_server_update.emit(bot_modul_aktif)
				debug_state_update.emit({"bot_path": bot_path_aktif, "bot_debug": bot_debug_aktif, "bot_modul": bot_modul_aktif})
			elif str(data.get("type", "")) == "debug_state":
				if data.has("bot_path"):
					var bp_on := bool(data.get("bot_path", false))
					var bp_berubah := bp_on != bot_path_aktif
					bot_path_aktif = bp_on
					if not bp_on:
						bot_path_terakhir = {}
						bot_path_update.emit({})
					if bp_berubah:
						debug_path_server_update.emit(bp_on)
				if data.has("bot_debug"):
					bot_debug_aktif = bool(data.get("bot_debug", false))
				if data.has("bot_modul"):
					var mb := str(data.get("bot_modul", "auto")).strip_edges().to_lower()
					bot_modul_aktif = mb if MODUL_DEBUG_SAH.has(mb) else "auto"
					debug_modul_server_update.emit(bot_modul_aktif)
				debug_state_update.emit({"bot_path": bot_path_aktif, "bot_debug": bot_debug_aktif, "bot_modul": bot_modul_aktif})
			elif str(data.get("type", "")) == "ping":
				send({"type": "pong"})
			elif str(data.get("type", "")) == "pong":
				# WSS: guna ping/pong sendiri. ENet: ping_ms diisi dari RTT terbina.
				if pengangkutan != "enet" and _masa_ping_hantar_ms > 0:
					ping_ms = maxi(0, Time.get_ticks_msec() - _masa_ping_hantar_ms)
					_masa_ping_hantar_ms = 0
			elif str(data.get("type", "")) == "identiti":
				var e_ident := str(data.get("email", ""))
				var n_ident := str(data.get("nama", data.get("name", "")))
				if e_ident != "":
					email = e_ident
					if n_ident != "":
						nama = nama_sah(n_ident)
					_simpan_identiti_local(nama, email)
					identiti_diterima.emit({"nama": nama, "email": email})
			elif str(data.get("type", "")) == "karakter_kosong":
				karakter_tersimpan = {}
				karakter_semakan_siap = true
				karakter_kosong.emit()
			elif str(data.get("type", "")) == "karakter_dicipta" or str(data.get("type", "")) == "karakter_dipilih":
				_pakai_skill_data(data)
				var profil_k := _normalis_profil_karakter(data.get("profil", {}))
				karakter_tersimpan = profil_k.duplicate(true)
				karakter_aktif = profil_k.duplicate(true)
				profil_terpilih = karakter_aktif.duplicate(true)
				karakter_semakan_siap = true
				var nama_k := str(karakter_aktif.get("nama_pemain", "")).strip_edges()
				if nama_k != "":
					nama = nama_sah(nama_k)
				if str(data.get("type", "")) == "karakter_dicipta":
					karakter_dicipta.emit(data)
				else:
					karakter_dipilih.emit(data)
			elif str(data.get("type", "")) == "karakter_ralat":
				var mesej_k := str(data.get("mesej", ""))
				print("[Network] Ralat karakter: ", mesej_k)
				karakter_ralat.emit(mesej_k)
			elif str(data.get("type", "")) == "ralat":
				var mesej := str(data.get("mesej", ""))
				print("[Network] Ralat: ", mesej)
				ralat_server.emit(mesej)
			elif str(data.get("type", "")) == "sesi_ditendang":
				# Akaun ini log masuk di sesi/peranti lain: putus serta-merta
				# supaya dialog CONNECTION LOST dipaparkan oleh dunia.
				print("[Network] Sesi ditendang: ", str(data.get("mesej", "login di tempat lain")))
				_putus_paksa("sesi ditendang")
				return
		_sedut_snapshot_klien()
		if ada_paket:
			_masa_paket_terakhir = Time.get_unix_time_from_system()
			_paket_selepas_resume = true
			_masa_semak_resume = -1.0
		var sekarang := Time.get_unix_time_from_system()
		if _masa_semak_resume >= 0.0 and not _paket_selepas_resume and sekarang - _masa_semak_resume >= MASA_TUNGGU_RESUME:
			_putus_paksa("tiada respons selepas latar belakang")
			return
		if _masa_paket_terakhir > 0.0 and (sekarang - _masa_paket_terakhir) * 1000.0 > MASA_TIMEOUT_KLIEN_MS:
			_putus_paksa("heartbeat timeout")
			return
		var kini_ms := Time.get_ticks_msec()
		if is_ready and socket != null:
			# Ping custom kekal untuk heartbeat/keepalive (WSS dan ENet).
			if _masa_ping_hantar_ms == 0 and kini_ms >= _masa_ping_seterusnya_ms:
				_masa_ping_hantar_ms = kini_ms
				_masa_ping_seterusnya_ms = kini_ms + 1000
				send({"type": "ping"})
			elif _masa_ping_hantar_ms > 0 and kini_ms - _masa_ping_hantar_ms > 3000:
				_masa_ping_hantar_ms = 0
				if pengangkutan != "enet":
					ping_ms = -1
				_masa_ping_seterusnya_ms = kini_ms + 1000
			# ENet: guna RTT terbina dalam (lebih stabil, tidak tersekat mesej main thread).
			if pengangkutan == "enet":
				var rtt := _rtt_enet_ms()
				if rtt >= 0:
					ping_ms = rtt
		var dt_kbs := kini_ms - _masa_interval_kbs
		if dt_kbs >= 1000:
			kelajuan_data_kbs = float(_bait_interval) / 1024.0 / (float(dt_kbs) / 1000.0)
			_bait_interval = 0
			_masa_interval_kbs = kini_ms

## Simpan nama dan email multiplayer yang diberi server ke storan setempat.
## Minta server semak karakter akaun ini (ada -> karakter_dipilih, tiada -> karakter_kosong).
func minta_karakter() -> void:
	send({"type": "minta_karakter"})

## Hantar karakter baharu untuk disemak dan disimpan oleh server (satu karakter satu email).
func cipta_karakter(profil: Dictionary) -> void:
	send({"type": "cipta_karakter", "profil": profil})

func _normalis_profil_karakter(nilai) -> Dictionary:
	if typeof(nilai) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = nilai
	var nama_kar := str(d.get("nama_pemain", d.get("nama", ""))).strip_edges()
	if nama_kar == "":
		return {}
	return d.duplicate(true)

func _simpan_identiti_local(nama_pemain: String, email_pemain: String) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("multiplayer", "nama", nama_pemain)
	cfg.set_value("multiplayer", "email", email_pemain)
	cfg.save(FAIL_IDENTITI)
