extends Node

## Server WebSocket multiplayer SHOOTINGSTAR.
## Jalankan: godot --headless --path . res://server/server.tscn -- --port=8765 [--seed=N]
## Server ialah pemilik dunia: ia menjalankan simulasi dunia (level_3) dan
## menyiarkan benih dunia, meteorit dan posisi pemain kepada semua klien.

const PORT_LALAI := 8765
const JARAK_HANTAR := 0.05
const JARAK_DUNIA := 0.1
const JARAK_MUSUH := 0.1
const SCENE_DUNIA := "res://scene/level_3/level_3.tscn"
## Lokasi pemain terakhir disimpan supaya bila pemain masuk semula, dia
## terus muncul di lokasi terakhir (bukan posisi (0,0)).
const FAIL_LOKASI := "user://pemain_lokasi.json"
## Inventori pemain (ikut email) yang dimiliki server. Klien tidak boleh
## menghantar inventori penuh; server tambah item bila lulus drop, dan klien
## hanya hantar tindakan buang/pindah item.
const FAIL_INVENTORI := "user://pemain_inventori.json"
const JARAK_SIMPAN_LOKASI := 2.0
const SELANG_SIMPAN_LOKASI := 2.0
## Klien mesti hantar email sah dalam masa ini selepas bersambung.
const MASA_JOIN_MS := 10000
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
var _inventori_kotor := false
var _masa_simpan := 0.0
var _kotor := false
var _masa_musuh := 0.0
var _id_musuh := 1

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
		_klien[id] = {
			"ws": ws, "pos": Vector2.ZERO, "pos_dihantar": false,
			"lokasi": Vector2.ZERO, "nama": "", "state": "base",
			"rot": 0.0, "rot_visual": 0.0, "bergerak": false, "siap": false,
			"email": "", "masa_mula": Time.get_ticks_msec(),
			"lombong": {"hidup": false, "menyentuh": false, "warna": "", "warna_alur": ""},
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
				if str(klien.get("email", "")) != "":
					klien["siap"] = true
					var init := {"type": "init", "id": str(id), "seed": _seed_dunia}
					var email := str(klien.get("email", ""))
					if _lokasi_klien.has(email):
						init["pos_tersimpan"] = _lokasi_klien[email]
					_hantar(id, init)
					_hantar(id, _data_dunia())
					_hantar_world()
				elif Time.get_ticks_msec() - int(klien.get("masa_mula", 0)) > MASA_JOIN_MS:
					ws.close(1008, "Valid email required")
		elif keadaan == WebSocketPeer.STATE_CLOSED:
			print("[Server] Klien keluar id=%d" % id)
			_simpan_lokasi_klien(id)
			_klien.erase(id)
			_hantar_world()
			if _kotor:
				_simpan_lokasi()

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

	_masa_simpan += delta
	if _kotor and _masa_simpan >= SELANG_SIMPAN_LOKASI:
		_masa_simpan = 0.0
		_simpan_lokasi()

func _mesej_masuk(id: int, teks: String) -> void:
	var data = JSON.parse_string(teks)
	if typeof(data) != TYPE_DICTIONARY:
		return
	match str(data.get("type", "")):
		"join":
			if _klien.has(id):
				var email := str(data.get("email", "")).strip_edges()
				if SkripNetwork.email_sah(email):
					_klien[id]["email"] = email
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
		"pos":
			if _klien.has(id):
				var pos_baru := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
				_klien[id]["pos"] = pos_baru
				_klien[id]["pos_dihantar"] = true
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
			_lombong_musuh(int(data.get("id", 0)))
		"inventori_buang":
			_inventori_buang(id, data)
		"inventori_pindah":
			_inventori_pindah(id, data)
		"inventori_minta":
			_hantar_inventori(id)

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
	return {"type": "dunia", "seed": _seed_dunia, "meteorit": meteorit}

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
		if _benar(nod.get("sedang_mati")) or _benar(nod.get("is_dying")):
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
		var jenis := _jenis_musuh(nod)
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

## Klien menembak musuh: server yang tentukan HP dan kematian.
func _lombong_musuh(id_musuh: int) -> void:
	if _dunia == null or not is_instance_valid(_dunia) or id_musuh <= 0:
		return
	for nod in _dunia.find_children("*", "", true, false):
		if not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if int(nod.get_meta("id_net", 0)) != id_musuh:
			continue
		if nod.has_method("take_damage"):
			nod.call("take_damage", 1.0)
		elif nod.get_node_or_null("HealthComponent") != null:
			nod.get_node("HealthComponent").call("take_damage", 1.0)
		return

## Email klien yang sah, atau "" bila belum join / email tidak sah.
func _email_klien(id: int) -> String:
	if not _klien.has(id):
		return ""
	var email := str(_klien[id].get("email", ""))
	if email == "" or not SkripNetwork.email_sah(email):
		return ""
	return email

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

func _exit_tree() -> void:
	for id in _klien.keys():
		_simpan_lokasi_klien(id)
	_simpan_lokasi()
	_simpan_inventori()
	for id in _klien.keys():
		var ws: WebSocketPeer = _klien[id]["ws"]
		ws.close()
	_klien.clear()
	_tcp.stop()
