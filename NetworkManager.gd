extends Node

## Pengurus sambungan WebSocket ke server multiplayer.
## Protokol JSON ringkas: {"type": ...} (init, world, pos).

signal world_update(players)
signal init_received(data)
signal sambungan_berjaya
signal sambungan_gagal
signal terputus
signal dunia_update(data)
signal kesan_update(data)
signal snapshot_binaan_update(data)
signal musuh_update(data)
signal kapal_update(data)
signal drop_update(data)
signal inventori_update(data)
signal smelter_update(data)
signal vital_update(vital)
signal grid_update(data)
signal power_update(data)
signal ralat_server(mesej)
signal drone_state_update(data)

var socket: WebSocketPeer = null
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
var grid_tersimpan: Dictionary = {}
var power_tersimpan: Dictionary = {}
## Snapshot binaan terkini dari server (on-demand), bukan cache join lama.
var snapshot_binaan_tersimpan: Dictionary = {}
## true setelah mesej "init" diproses untuk sambungan ini (reset bila putus).
## MultiplayerWorld semak penanda ini supaya tidak bergantung pada signal
## init_received yang mungkin sudah terlepas sebelum ia bersedia.
var init_diterima := false
## true bila init membawa medan "inventori" (walaupun kosong).
var inventori_dari_init := false
## Identifier sambungan bertambah setiap connect_server (untuk simulasi).
var _sesi_sambungan := 0
## true dalam proses server headless yang memiliki simulasi dunia.
var mod_server := false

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
## Masa unix (saat) paket terakhir diterima dari server.
var _masa_paket_terakhir := 0.0
## Masa unix mula menunggu paket selepas app kembali dari latar belakang (-1 = tiada).
var _masa_semak_resume := -1.0
var _paket_selepas_resume := false

func _ready() -> void:
	# Kekal berjalan walaupun SceneTree dipause (menu simpan/peta).
	process_mode = Node.PROCESS_MODE_ALWAYS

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
	socket = WebSocketPeer.new()
	var ralat := socket.connect_to_url(url)
	_sesi_sambungan += 1
	_reset_penanda_sesi()
	if ralat != OK:
		socket = null
		_menyambung = false
		sambungan_gagal.emit()
	return ralat

func _reset_penanda_sesi() -> void:
	init_diterima = false
	inventori_dari_init = false

## Kosongkan semua cache state sesi (data dari server) supaya sesi lama
## tidak terbawa ke sambungan/join seterusnya.
func _kosongkan_state_sesi() -> void:
	seed_dunia = 0
	pos_tersimpan = {}
	inventori_tersimpan = []
	smelter_tersimpan = {}
	vital_tersimpan = {}
	grid_tersimpan = {}
	power_tersimpan = {}
	snapshot_binaan_tersimpan = {}
	_reset_penanda_sesi()

func putuskan() -> void:
	if socket != null:
		socket.close()
		socket = null
	is_ready = false
	_menyambung = false
	aktif = false
	user_id = ""
	_masa_paket_terakhir = 0.0
	_masa_semak_resume = -1.0
	_paket_selepas_resume = false
	_kosongkan_state_sesi()

## App kembali dari latar belakang: jika soket sudah tertutup, putus sekarang;
## jika masih terbuka, tunggu paket pertama dalam MASA_TUNGGU_RESUME supaya
## sambungan yang digantung sistem tidak kelihatan masih hidup.
func _mula_semak_resume() -> void:
	if socket == null or not is_ready:
		return
	socket.poll()
	if socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		_putus_paksa("soket tertutup selepas latar belakang")
		return
	_masa_semak_resume = Time.get_unix_time_from_system()
	_paket_selepas_resume = false

## Tutup soket secara paksa dan maklumkan pemain sambungan terputus.
func _putus_paksa(sebab: String) -> void:
	var pernah_bersambung := is_ready
	if socket != null:
		var s := socket
		socket = null
		if s.get_ready_state() == WebSocketPeer.STATE_OPEN or s.get_ready_state() == WebSocketPeer.STATE_CONNECTING:
			s.close()
	is_ready = false
	_menyambung = false
	aktif = false
	user_id = ""
	_masa_paket_terakhir = 0.0
	_masa_semak_resume = -1.0
	_paket_selepas_resume = false
	_kosongkan_state_sesi()
	if pernah_bersambung:
		print("[Network] Terputus (%s)" % sebab)
		terputus.emit()

func send(data: Dictionary) -> void:
	if not is_ready or socket == null:
		return
	if socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	socket.send_text(JSON.stringify(data))

## Laluan ikon untuk mesej drop: server hantar ikon_path (PNG/tekstur).
static func laluan_ikon_item(data_barang: Dictionary) -> String:
	var ikon = data_barang.get("ikon", null)
	if ikon is Texture2D:
		return (ikon as Texture2D).resource_path
	var p := str(data_barang.get("ikon_path", ""))
	if p.begins_with("res://"):
		return p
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
func inventori_buang(id_barang: String, jumlah: int = 1) -> void:
	if id_barang == "" or jumlah <= 0:
		return
	send({"type": "inventori_buang", "id": id_barang, "jumlah": jumlah})

## Hantar tindakan pindah item: arah "ke_kapal" atau "ke_beg".
func inventori_pindah(id_barang: String, jumlah: int, arah: String) -> void:
	if id_barang == "" or jumlah <= 0:
		return
	send({"type": "inventori_pindah", "id": id_barang, "jumlah": jumlah, "arah": arah})

## Minta server hantar semula inventori (selepas beg tempatan ubah).
func inventori_minta() -> void:
	send({"type": "inventori_minta"})

## Hantar satu tindakan smelter base ke server (server yang sahkan).
func smelter_aksi(data: Dictionary) -> void:
	var mesej := data.duplicate()
	mesej["type"] = "smelter_aksi"
	send(mesej)

func _process(_delta):
	if socket == null:
		return
	socket.poll()
	var keadaan := socket.get_ready_state()
	if keadaan == WebSocketPeer.STATE_OPEN:
		if not is_ready:
			is_ready = true
			_menyambung = false
			_masa_paket_terakhir = Time.get_unix_time_from_system()
			print("[Network] READY")
			# Hantar email dan nama pemain dahulu; server hanya hantar init selepas ini.
			socket.send_text(JSON.stringify({"type": "join", "email": email, "name": nama}))
			sambungan_berjaya.emit()
		var ada_paket := false
		while socket.get_available_packet_count() > 0:
			ada_paket = true
			var msg := socket.get_packet().get_string_from_utf8()
			var data = JSON.parse_string(msg)
			if typeof(data) != TYPE_DICTIONARY:
				continue
			if str(data.get("type", "")) == "init":
				user_id = str(data.get("id", ""))
				if data.has("seed"):
					seed_dunia = int(data["seed"])
				pos_tersimpan = {}
				if data.has("pos_tersimpan") and typeof(data["pos_tersimpan"]) == TYPE_DICTIONARY:
					pos_tersimpan = data["pos_tersimpan"]
				vital_tersimpan = {}
				if data.has("vital") and typeof(data["vital"]) == TYPE_DICTIONARY:
					vital_tersimpan = data["vital"]
				grid_tersimpan = {}
				if data.has("grid") and typeof(data["grid"]) == TYPE_DICTIONARY:
					grid_tersimpan = data["grid"]
				# Snapshot server semasa join ialah sumber kebenaran (elak entri lama tersangkut).
				snapshot_binaan_tersimpan = {}
				inventori_tersimpan = []
				inventori_dari_init = false
				if data.has("inventori") and typeof(data["inventori"]) == TYPE_ARRAY:
					inventori_tersimpan = data["inventori"]
					inventori_dari_init = true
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
			elif str(data.get("type", "")) == "musuh":
				musuh_update.emit(data)
			elif str(data.get("type", "")) == "kapal":
				kapal_update.emit(data)
			elif str(data.get("type", "")) == "drone_state":
				drone_state_update.emit(data)
			elif str(data.get("type", "")) == "drop":
				drop_update.emit(data)
			elif str(data.get("type", "")) == "inventori":
				if data.has("items") and typeof(data["items"]) == TYPE_ARRAY:
					inventori_tersimpan = data["items"]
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
			elif str(data.get("type", "")) == "vital":
				# Nilai rasmi HP/tenaga daripada server (hanya ke klien pemilik).
				var v = data.get("vital", data)
				if typeof(v) == TYPE_DICTIONARY:
					vital_tersimpan = v
					vital_update.emit(v)
			elif str(data.get("type", "")) == "ping":
				if socket != null and socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
					socket.send_text(JSON.stringify({"type": "pong"}))
			elif str(data.get("type", "")) == "pong":
				pass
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
	elif keadaan == WebSocketPeer.STATE_CLOSED or keadaan == WebSocketPeer.STATE_CLOSING:
		var pernah_bersambung := is_ready
		var sedang_menyambung := _menyambung
		socket = null
		is_ready = false
		_menyambung = false
		aktif = false
		user_id = ""
		_masa_paket_terakhir = 0.0
		_masa_semak_resume = -1.0
		_paket_selepas_resume = false
		_kosongkan_state_sesi()
		if pernah_bersambung:
			print("[Network] Terputus")
			terputus.emit()
		elif sedang_menyambung:
			sambungan_gagal.emit()
