extends Node

## Pengurus sambungan WebSocket ke server multiplayer.
## Protokol JSON ringkas: {"type": ...} (init, world, pos).

signal world_update(players)
signal init_received(data)
signal sambungan_berjaya
signal sambungan_gagal
signal terputus

var socket: WebSocketPeer = null
var user_id := ""
var username := ""
var alamat := ""
var aktif := false
var is_ready := false

var _menyambung := false

func connect_server(url: String) -> Error:
	putuskan()
	alamat = url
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
			sambungan_berjaya.emit()
		while socket.get_available_packet_count() > 0:
			var msg := socket.get_packet().get_string_from_utf8()
			var data = JSON.parse_string(msg)
			if typeof(data) != TYPE_DICTIONARY:
				continue
			if str(data.get("type", "")) == "init":
				user_id = str(data.get("id", ""))
				init_received.emit(data)
			elif str(data.get("type", "")) == "world":
				if data.has("players"):
					world_update.emit(data["players"])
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
