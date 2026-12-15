extends Node

## Server WebSocket multiplayer SHOOTINGSTAR.
## Jalankan: godot --headless --path . res://server/server.tscn -- --port=8765 [--seed=N]
## Server ialah pemilik dunia: ia menjalankan simulasi dunia (level_3) dan
## menyiarkan benih dunia, meteorit dan posisi pemain kepada semua klien.

const PORT_LALAI := 8765
const JARAK_HANTAR := 0.05
const JARAK_DUNIA := 0.1
const SCENE_DUNIA := "res://scene/level_3/level_3.tscn"
## Lokasi pemain terakhir disimpan supaya bila pemain masuk semula, dia
## terus muncul di lokasi terakhir (bukan posisi (0,0)).
const FAIL_LOKASI := "user://pemain_lokasi.json"
const JARAK_SIMPAN_LOKASI := 2.0
const SELANG_SIMPAN_LOKASI := 5.0

var _tcp := TCPServer.new()
var _klien: Dictionary = {} # id -> {ws, pos, nama, siap}
var _id_seterusnya := 1
var _masa_hantar := 0.0
var _masa_dunia := 0.0
var _seed_dunia := 0
var _dunia: Node = null
var _id_objek := 1
var _lokasi_klien: Dictionary = {} # id -> Vector2 (lokasi tersimpan)
var _masa_simpan := 0.0
var _kotor := false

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
		var lokasi_simpan: Vector2 = _lokasi_klien.get(str(id), Vector2.ZERO)
		_klien[id] = {
			"ws": ws, "pos": Vector2.ZERO, "pos_dihantar": false,
			"lokasi": lokasi_simpan, "nama": "", "state": "base",
			"rot": 0.0, "rot_visual": 0.0, "siap": false,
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

	_masa_simpan += delta
	if _kotor and _masa_simpan >= SELANG_SIMPAN_LOKASI:
		_masa_simpan = 0.0
		_simpan_lokasi()

func _mesej_masuk(id: int, teks: String) -> void:
	var data = JSON.parse_string(teks)
	if typeof(data) != TYPE_DICTIONARY:
		return
	match str(data.get("type", "")):
		"pos":
			if _klien.has(id):
				var pos_baru := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
				_klien[id]["pos"] = pos_baru
				_klien[id]["pos_dihantar"] = true
				# Simpan lokasi terakhir pemain (ikut id klien).
				var lokasi_lama: Vector2 = _klien[id]["lokasi"]
				if pos_baru.distance_to(lokasi_lama) >= JARAK_SIMPAN_LOKASI:
					_klien[id]["lokasi"] = pos_baru
					_kotor = true
				if data.has("state"):
					var state_baru := str(data.get("state", "base"))
					if state_baru == "angkasa":
						_klien[id]["state"] = "angkasa"
					else:
						_klien[id]["state"] = "base"
				if data.has("rot"):
					_klien[id]["rot"] = float(data.get("rot", 0.0))
				if data.has("rot_visual"):
					_klien[id]["rot_visual"] = float(data.get("rot_visual", 0.0))
		"nama":
			if _klien.has(id):
				_klien[id]["nama"] = str(data.get("nama", ""))
		"kesan":
			if str(data.get("kesan", "")) == "gate":
				_hantar_kesan_gate(id, data)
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
		if not klien["pos_dihantar"]:
			continue
		var p: Vector2 = klien["pos"]
		players[str(id)] = {
			"x": p.x, "y": p.y, "nama": str(klien["nama"]), "state": str(klien["state"]),
			"rot": float(klien.get("rot", 0.0)), "rot_visual": float(klien.get("rot_visual", 0.0)),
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

## Simpan lokasi terakhir semua pemain ke fail (ikut id klien).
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
			_lokasi_klien[str(kunci)] = Vector2(float(v.get("x", 0.0)), float(v.get("y", 0.0)))
	print("[Server] %d lokasi pemain dimuatkan" % _lokasi_klien.size())

func _simpan_lokasi() -> void:
	_kotor = false
	var data := {}
	for kunci in _lokasi_klien.keys():
		var p: Vector2 = _lokasi_klien[kunci]
		data[kunci] = {"x": p.x, "y": p.y}
	# Juga simpan lokasi semasa klien yang masih bersambung.
	for id in _klien.keys():
		if _klien[id]["pos_dihantar"]:
			var p: Vector2 = _klien[id]["lokasi"]
			data[str(id)] = {"x": p.x, "y": p.y}
	var f := FileAccess.open(FAIL_LOKASI, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()

func _exit_tree() -> void:
	_simpan_lokasi()
	for id in _klien.keys():
		var ws: WebSocketPeer = _klien[id]["ws"]
		ws.close()
	_klien.clear()
	_tcp.stop()
