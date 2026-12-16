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
signal musuh_update(data)
signal drop_update(data)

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
## true dalam proses server headless yang memiliki simulasi dunia.
var mod_server := false

var _menyambung := false

func connect_server(url: String, email_pemain: String = "", nama_pemain: String = "") -> Error:
	putuskan()
	alamat = url
	email = email_pemain.strip_edges()
	nama = nama_sah(nama_pemain)
	_menyambung = true
	socket = WebSocketPeer.new()
	var ralat := socket.connect_to_url(url)
	if ralat != OK:
		socket = null
		_menyambung = false
		sambungan_gagal.emit()
	return ralat

func putuskan() -> void:
	if socket != null:
		socket.close()
		socket = null
	is_ready = false
	_menyambung = false
	aktif = false
	user_id = ""
	pos_tersimpan = {}

func send(data: Dictionary) -> void:
	if not is_ready or socket == null:
		return
	if socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	socket.send_text(JSON.stringify(data))

func _process(_delta):
	if socket == null:
		return
	socket.poll()
	var keadaan := socket.get_ready_state()
	if keadaan == WebSocketPeer.STATE_OPEN:
		if not is_ready:
			is_ready = true
			_menyambung = false
			print("[Network] READY")
			# Hantar email dan nama pemain dahulu; server hanya hantar init selepas ini.
			socket.send_text(JSON.stringify({"type": "join", "email": email, "name": nama}))
			sambungan_berjaya.emit()
		while socket.get_available_packet_count() > 0:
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
				init_received.emit(data)
			elif str(data.get("type", "")) == "world":
				if data.has("players"):
					world_update.emit(data["players"])
			elif str(data.get("type", "")) == "dunia":
				dunia_update.emit(data)
			elif str(data.get("type", "")) == "kesan":
				kesan_update.emit(data)
			elif str(data.get("type", "")) == "musuh":
				musuh_update.emit(data)
			elif str(data.get("type", "")) == "drop":
				drop_update.emit(data)
			elif str(data.get("type", "")) == "ralat":
				print("[Network] Ralat: ", str(data.get("mesej", "")))
				sambungan_gagal.emit()
	elif keadaan == WebSocketPeer.STATE_CLOSED:
		var pernah_bersambung := is_ready
		socket = null
		is_ready = false
		if pernah_bersambung:
			print("[Network] Terputus")
			terputus.emit()
		elif _menyambung:
			_menyambung = false
			sambungan_gagal.emit()
