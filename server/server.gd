extends Node

## Server relay WebSocket untuk multiplayer SHOOTINGSTAR.
## Jalankan: godot --headless --path . res://server/server.tscn -- --port=8765
## Server hanya menyimpan posisi pemain dan menyiarkan senarai pemain.

const PORT_LALAI := 8765
const JARAK_HANTAR := 0.05

var _tcp := TCPServer.new()
var _klien: Dictionary = {} # id -> {ws, pos, nama, siap}
var _id_seterusnya := 1
var _masa_hantar := 0.0

func _ready() -> void:
	var port := PORT_LALAI
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--port="):
			port = int(arg.trim_prefix("--port="))
	var ralat := _tcp.listen(port, "*")
	if ralat != OK:
		push_error("[Server] Gagal listen di port %d (ralat %d)" % [port, ralat])
		get_tree().quit(1)
		return
	print("[Server] Mendengar di ws://0.0.0.0:%d" % port)

func _process(delta: float) -> void:
	while _tcp.is_connection_available():
		var strim := _tcp.take_connection()
		if strim == null:
			continue
		var ws := WebSocketPeer.new()
		if ws.accept_stream(strim) != OK:
			continue
		var id := _id_seterusnya
		_id_seterusnya += 1
		_klien[id] = {"ws": ws, "pos": Vector2.ZERO, "nama": "", "siap": false}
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
				_mesej_masuk(id, ws.get_packet().get_string_from_utf8())
			if not klien["siap"]:
				klien["siap"] = true
				_hantar(id, {"type": "init", "id": str(id)})
				_hantar_world()
		elif keadaan == WebSocketPeer.STATE_CLOSED:
			print("[Server] Klien keluar id=%d" % id)
			_klien.erase(id)
			_hantar_world()

	_masa_hantar += delta
	if _masa_hantar >= JARAK_HANTAR:
		_masa_hantar = 0.0
		_hantar_world()

func _mesej_masuk(id: int, teks: String) -> void:
	var data = JSON.parse_string(teks)
	if typeof(data) != TYPE_DICTIONARY:
		return
	match str(data.get("type", "")):
		"pos":
			if _klien.has(id):
				_klien[id]["pos"] = Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
		"nama":
			if _klien.has(id):
				_klien[id]["nama"] = str(data.get("nama", ""))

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
		var p: Vector2 = klien["pos"]
		players[str(id)] = {"x": p.x, "y": p.y, "nama": str(klien["nama"])}
	var data := {"type": "world", "players": players}
	for id in _klien.keys():
		if _klien[id]["siap"]:
			_hantar(id, data)

func _exit_tree() -> void:
	for id in _klien.keys():
		var ws: WebSocketPeer = _klien[id]["ws"]
		ws.close()
	_klien.clear()
	_tcp.stop()
