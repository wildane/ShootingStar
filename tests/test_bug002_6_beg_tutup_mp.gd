extends Node

## Ujian headless BUG 002-6: beg kosong dalam MP despawn bila inventory ditutup
## oleh mana-mana pemain. Klien A (mentah WS) ambil semua barang; klien B
## (NetworkManager + level_3 sebenar) tutup inventory -> beg despawn.
## Beg berisi kekal; beg kosong yang ditutup dari jauh tidak dibuang.

var URL := "ws://127.0.0.1:8899"
var lulus: bool = true
var _ws: WebSocketPeer = null
var _simp: Dictionary = {}
var _init := false
var _ket: Dictionary = {}

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			URL = arg.trim_prefix("--url=")
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _proses() -> void:
	if _ws == null:
		return
	_ws.poll()
	while _ws.get_available_packet_count() > 0:
		var d = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
		if typeof(d) != TYPE_DICTIONARY:
			continue
		var jenis := str(d.get("type", ""))
		if jenis == "ping":
			_ws.send_text(JSON.stringify({"type": "pong"}))
			continue
		_simp[jenis] = d
		if jenis == "init":
			_init = true

func _pump(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		_proses()
		await get_tree().process_frame

func _tunggu_syarat(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		_proses()
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())

func _hantar(d: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(d))

func _senarai_beg() -> Array:
	var d = _simp.get("beg", {})
	if typeof(d) != TYPE_DICTIONARY:
		return []
	var s = d.get("beg", [])
	return s if typeof(s) == TYPE_ARRAY else []

func _beg_id(id: int) -> Dictionary:
	for b in _senarai_beg():
		if typeof(b) == TYPE_DICTIONARY and int(b.get("id", 0)) == id:
			return b
	return {}

func _join_mentah(email: String) -> bool:
	_ws = WebSocketPeer.new()
	_ws.connect_to_url(URL)
	var akhir := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < akhir and _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		_proses()
		await get_tree().process_frame
	if _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return false
	_ws.send_text(JSON.stringify({"type": "join", "email": email, "name": "A"}))
	return await _tunggu_syarat(5000, func(): return _init)

func _cari_beg_klien(id_srv: int) -> Node:
	for b in get_tree().get_nodes_in_group("BegBarang"):
		if is_instance_valid(b) and int(b.get_meta("id_server", 0)) == id_srv:
			return b
	return null

func _pemain_tempatan() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and bool(p.get_meta("local", false)):
			return p as Node2D
	return null

func _tutup_beg_klien(id_srv: int) -> void:
	var beg := _cari_beg_klien(id_srv)
	if beg == null:
		return
	beg.call("_togol_panel")
	await get_tree().process_frame
	var panel = beg.get("_panel")
	if panel != null and panel.visible:
		panel.call("_on_tutup")
	await get_tree().process_frame

func _jalan() -> void:
	# 1) Klien B sebenar masuk dunia dahulu (pemain lain sudah berada di dunia).
	_ket = {"init": false}
	if not NetworkManager.init_received.is_connected(_on_init):
		NetworkManager.init_received.connect(_on_init)
	NetworkManager.connect_server(URL, "bug0026.b@shootingstar.test", "B")
	var akhir := Time.get_ticks_msec() + 7000
	while Time.get_ticks_msec() < akhir and not bool(_ket["init"]):
		await get_tree().process_frame
	_semak(bool(_ket["init"]), "klien B (NetworkManager) bersambung dan terima init")
	if not bool(_ket["init"]):
		await _selesai()
		return
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	var level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(level)
	await _tunggu(900)
	var pemain := _pemain_tempatan()
	_semak(pemain != null, "pemain tempatan klien B wujud")
	if pemain == null:
		await _selesai()
		return
	# Klien lewat join mesti nampak beg sedia ada (cache beg_tersimpan).
	var nampak_awal := await _tunggu_syarat(2000, func(): return _cari_beg_klien(8) != null)
	_semak(nampak_awal, "klien B lewat join nampak beg 8 sedia ada")

	# 2) Klien mentah A: ambil semua barang beg 7 (Steel 1 + Silica 1).
	var ok_a := await _join_mentah("bug0026.a@shootingstar.test")
	_semak(ok_a, "klien A (mentah) bersambung dan terima init")
	if not ok_a:
		await _selesai()
		return
	_hantar({"type": "pos", "x": 141.0, "y": 250.0, "state": "base", "dalam_kapal": false})
	var ada := await _tunggu_syarat(3000, func(): return _beg_id(7).size() > 0 and (_beg_id(7).get("simpanan", []) as Array).size() == 2)
	_semak(ada, "klien A nampak beg 7 berisi 2 jenis barang")
	if not ada:
		await _selesai()
		return
	_hantar({"type": "beg_ambil", "beg": 7, "id": "item_0009", "jumlah": 1})
	_hantar({"type": "beg_ambil", "beg": 7, "id": "item_0003", "jumlah": 1})
	var kosong := await _tunggu_syarat(3000, func(): return _beg_id(7).size() > 0 and (_beg_id(7).get("simpanan", []) as Array).is_empty())
	_semak(kosong, "klien A ambil semua barang -> beg 7 kosong (belum despawn)")

	# 3) Klien B nampak beg 7 kosong, buka/tutup inventory -> beg despawn.
	var beg7 := await _tunggu_syarat(3000, func(): return _cari_beg_klien(7) != null)
	_semak(beg7, "klien B nampak beg 7 dari server")
	var kosong_b := await _tunggu_syarat(3000, func():
		var b := _cari_beg_klien(7)
		return b != null and (b.get("simpanan") as Array).is_empty())
	var nod7 := _cari_beg_klien(7)
	_semak(kosong_b and nod7 != null and (nod7.get("simpanan") as Array).is_empty(),
		"cermin beg 7 klien B kosong")
	if nod7 != null:
		pemain.global_position = (nod7 as Node2D).global_position
		await _tunggu(400)
		# Simulasi cermin tempatan lapuk (masih nampak berisi walaupun server
		# sudah kosong): Close mesti tetap hantar beg_tutup ke server.
		nod7.call("tambah_simpanan", {"id": "item_0009", "nama": "Steel", "kuantiti": 1}, 1)
		await _tutup_beg_klien(7)
		var hilang_b := await _tunggu_syarat(3000, func(): return _cari_beg_klien(7) == null)
		var hilang_srv := await _tunggu_syarat(3000, func(): return _beg_id(7).is_empty())
		_semak(hilang_b, "klien B: beg 7 hilang dari dunia selepas B tekan Close")
		_semak(hilang_srv, "server: beg 7 kosong dibuang selepas B tekan Close")

	# 4) Beg 8 berisi: B buka/tutup -> beg kekal.
	var nod8 := await _tunggu_syarat(3000, func(): return _cari_beg_klien(8) != null)
	_semak(nod8, "klien B nampak beg 8 berisi")
	var beg8 := _cari_beg_klien(8)
	if beg8 != null:
		pemain.global_position = (beg8 as Node2D).global_position
		await _tunggu(400)
		await _tutup_beg_klien(8)
		await _tunggu(600)
		_semak(_cari_beg_klien(8) != null and not _beg_id(8).is_empty()
			and (_beg_id(8).get("simpanan", []) as Array).size() == 1,
			"beg 8 berisi kekal selepas B tekan Close")

	# 5) Jarak: beg kosong yang ditutup dari jauh tidak dibuang.
	# Kosongkan beg 8 pada server melalui A, kemudian B (jauh) hantar tutup.
	_hantar({"type": "beg_ambil", "beg": 8, "id": "item_0003", "jumlah": 1})
	await _tunggu_syarat(3000, func(): return (_beg_id(8).get("simpanan", []) as Array).is_empty())
	if beg8 != null:
		pemain.global_position = Vector2(1000.0, 1000.0)
		await _tunggu(400)
		await _tutup_beg_klien(8)
		await _tunggu(600)
		_semak(_beg_id(8).size() > 0, "beg kosong ditutup dari jauh tidak dibuang (semakan jarak server)")
	await _selesai()
	return

func _on_init(_d: Dictionary) -> void:
	_ket["init"] = true

func _selesai() -> void:
	if _ws != null:
		_ws.close()
	NetworkManager.putuskan()
	if NetworkManager.init_received.is_connected(_on_init):
		NetworkManager.init_received.disconnect(_on_init)
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
