extends Node

## Server WebSocket multiplayer SHOOTINGSTAR.
## Jalankan: godot --headless --path . res://server/server.tscn -- --port=8765 [--seed=N]
## Server ialah pemilik dunia: ia menjalankan simulasi dunia (level_3) dan
## menyiarkan benih dunia, meteorit dan posisi pemain kepada semua klien.

const PORT_LALAI := 8765
const JARAK_HANTAR := 0.05
const JARAK_DUNIA := 0.1
const SCENE_DUNIA := "res://scene/level_3/level_3.tscn"

var _tcp := TCPServer.new()
var _klien: Dictionary = {} # id -> {ws, pos, nama, siap}
var _id_seterusnya := 1
var _masa_hantar := 0.0
var _masa_dunia := 0.0
var _seed_dunia := 0
var _dunia: Node = null
var _id_objek := 1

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
	print("[Server] Dunia dimulakan dengan benih %d" % _seed_dunia)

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
				_hantar(id, {"type": "init", "id": str(id), "seed": _seed_dunia})
				_hantar(id, _data_dunia())
				_hantar_world()
		elif keadaan == WebSocketPeer.STATE_CLOSED:
			print("[Server] Klien keluar id=%d" % id)
			_klien.erase(id)
			_hantar_world()

	_masa_hantar += delta
	if _masa_hantar >= JARAK_HANTAR:
		_masa_hantar = 0.0
		_hantar_world()

	_masa_dunia += delta
	if _masa_dunia >= JARAK_DUNIA:
		_masa_dunia = 0.0
		_hantar_dunia()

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
		"lombong":
			_lombong_meteorit(int(data.get("id", 0)))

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
	return {"type": "dunia", "seed": _seed_dunia, "meteorit": meteorit}

func _hantar_dunia() -> void:
	var data := _data_dunia()
	for id in _klien.keys():
		if _klien[id]["siap"]:
			_hantar(id, data)

## Klien melombong meteorit: server yang tentukan HP, pecah dan respawn.
func _lombong_meteorit(id_met: int) -> void:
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
			if int(m.get_meta("id_net", 0)) == id_met:
				m.call("take_damage", false)
				return

func _exit_tree() -> void:
	for id in _klien.keys():
		var ws: WebSocketPeer = _klien[id]["ws"]
		ws.close()
	_klien.clear()
	_tcp.stop()
