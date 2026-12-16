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
signal inventori_update(data)
signal smelter_update(data)
signal vital_update(vital)
signal grid_update(data)
signal power_update(data)
signal ralat_server(mesej)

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
## Cache inverter sedia ada (untuk klien yang join lewat / sebelum MultiplayerWorld siap).
var inverter_tersimpan: Array = []
## Cache plan inverter (untuk klien yang join lewat / sebelum MultiplayerWorld siap).
var plan_tersimpan: Array = []
## Cache solar panel (untuk klien yang join lewat).
var solar_tersimpan: Array = []
## Cache plan solar.
var solar_plan_tersimpan: Array = []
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

func connect_server(url: String, email_pemain: String = "", nama_pemain: String = "") -> Error:
	putuskan()
	alamat = url
	email = email_pemain.strip_edges()
	nama = nama_sah(nama_pemain)
	_menyambung = true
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

func putuskan() -> void:
	if socket != null:
		socket.close()
		socket = null
	is_ready = false
	_menyambung = false
	aktif = false
	user_id = ""
	pos_tersimpan = {}
	inventori_tersimpan = []
	smelter_tersimpan = {}
	vital_tersimpan = {}
	grid_tersimpan = {}
	power_tersimpan = {}
	inverter_tersimpan = []
	plan_tersimpan = []
	solar_tersimpan = []
	solar_plan_tersimpan = []
	_reset_penanda_sesi()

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
				vital_tersimpan = {}
				if data.has("vital") and typeof(data["vital"]) == TYPE_DICTIONARY:
					vital_tersimpan = data["vital"]
				grid_tersimpan = {}
				if data.has("grid") and typeof(data["grid"]) == TYPE_DICTIONARY:
					grid_tersimpan = data["grid"]
				# Reset cache plan/solar/inverter supaya snapshot server semasa join
				# menjadi sumber kebenaran (elak entri lama tersangkut).
				inverter_tersimpan = []
				plan_tersimpan = []
				solar_tersimpan = []
				solar_plan_tersimpan = []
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
				var _k := str(data.get("kesan", ""))
				if _k == "inverter_plan":
					var _pp := {"x": float(data.get("x", 0.0)), "y": float(data.get("y", 0.0))}
					var _dup := false
					for _e in plan_tersimpan:
						if abs(float(_e.get("x", 0.0)) - float(_pp["x"])) <= 8.0 and abs(float(_e.get("y", 0.0)) - float(_pp["y"])) <= 8.0:
							_dup = true
							break
					if not _dup:
						plan_tersimpan.append(_pp)
				elif _k == "inverter_plan_hapus":
					var _hp := {"x": float(data.get("x", 0.0)), "y": float(data.get("y", 0.0))}
					var _i := 0
					while _i < plan_tersimpan.size():
						if abs(float(plan_tersimpan[_i].get("x", 0.0)) - float(_hp["x"])) <= 8.0 and abs(float(plan_tersimpan[_i].get("y", 0.0)) - float(_hp["y"])) <= 8.0:
							plan_tersimpan.remove_at(_i)
						else:
							_i += 1
				elif _k == "solar_bina":
					var _sp := {"x": float(data.get("x", 0.0)), "y": float(data.get("y", 0.0)), "hp": int(data.get("hp", 2))}
					var _dup2 := false
					for _e2 in solar_tersimpan:
						if abs(float(_e2.get("x", 0.0)) - float(_sp["x"])) <= 8.0 and abs(float(_e2.get("y", 0.0)) - float(_sp["y"])) <= 8.0:
							_e2["hp"] = _sp["hp"]
							_dup2 = true
							break
					if not _dup2:
						solar_tersimpan.append(_sp)
				elif _k == "solar_plan":
					var _pp2 := {"x": float(data.get("x", 0.0)), "y": float(data.get("y", 0.0))}
					var _dup3 := false
					for _e3 in solar_plan_tersimpan:
						if abs(float(_e3.get("x", 0.0)) - float(_pp2["x"])) <= 8.0 and abs(float(_e3.get("y", 0.0)) - float(_pp2["y"])) <= 8.0:
							_dup3 = true
							break
					if not _dup3:
						solar_plan_tersimpan.append(_pp2)
				elif _k == "solar_plan_hapus":
					var _hp2 := {"x": float(data.get("x", 0.0)), "y": float(data.get("y", 0.0))}
					var _i2 := 0
					while _i2 < solar_plan_tersimpan.size():
						if abs(float(solar_plan_tersimpan[_i2].get("x", 0.0)) - float(_hp2["x"])) <= 8.0 and abs(float(solar_plan_tersimpan[_i2].get("y", 0.0)) - float(_hp2["y"])) <= 8.0:
							solar_plan_tersimpan.remove_at(_i2)
						else:
							_i2 += 1
				elif _k == "solar_hapus":
					var _hsp := {"x": float(data.get("x", 0.0)), "y": float(data.get("y", 0.0))}
					var _i3 := 0
					while _i3 < solar_tersimpan.size():
						if abs(float(solar_tersimpan[_i3].get("x", 0.0)) - float(_hsp["x"])) <= 8.0 and abs(float(solar_tersimpan[_i3].get("y", 0.0)) - float(_hsp["y"])) <= 8.0:
							solar_tersimpan.remove_at(_i3)
						else:
							_i3 += 1
				elif _k == "inverter_bina":
					var _ib := {"x": float(data.get("x", 0.0)), "y": float(data.get("y", 0.0)), "hp": int(data.get("hp", 5))}
					var _dup4 := false
					for _e4 in inverter_tersimpan:
						if abs(float(_e4.get("x", 0.0)) - float(_ib["x"])) <= 8.0 and abs(float(_e4.get("y", 0.0)) - float(_ib["y"])) <= 8.0:
							_dup4 = true
							break
					if not _dup4:
						inverter_tersimpan.append(_ib)
					# Inverter yang berjaya dibina bukan lagi plan.
					var _ii := 0
					while _ii < plan_tersimpan.size():
						if abs(float(plan_tersimpan[_ii].get("x", 0.0)) - float(_ib["x"])) <= 8.0 and abs(float(plan_tersimpan[_ii].get("y", 0.0)) - float(_ib["y"])) <= 8.0:
							plan_tersimpan.remove_at(_ii)
						else:
							_ii += 1
				elif _k == "inverter_hapus":
					var _ih := {"x": float(data.get("x", 0.0)), "y": float(data.get("y", 0.0))}
					var _i4 := 0
					while _i4 < inverter_tersimpan.size():
						if abs(float(inverter_tersimpan[_i4].get("x", 0.0)) - float(_ih["x"])) <= 8.0 and abs(float(inverter_tersimpan[_i4].get("y", 0.0)) - float(_ih["y"])) <= 8.0:
							inverter_tersimpan.remove_at(_i4)
						else:
							_i4 += 1
				# Solar bina juga padam plan di posisi sama (snapshot boleh sampai ikut urutan lain).
				if _k == "solar_bina":
					var _sbp := {"x": float(data.get("x", 0.0)), "y": float(data.get("y", 0.0))}
					var _is := 0
					while _is < solar_plan_tersimpan.size():
						if abs(float(solar_plan_tersimpan[_is].get("x", 0.0)) - float(_sbp["x"])) <= 8.0 and abs(float(solar_plan_tersimpan[_is].get("y", 0.0)) - float(_sbp["y"])) <= 8.0:
							solar_plan_tersimpan.remove_at(_is)
						else:
							_is += 1
				kesan_update.emit(data)
			elif str(data.get("type", "")) == "musuh":
				musuh_update.emit(data)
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
	elif keadaan == WebSocketPeer.STATE_CLOSED:
		var pernah_bersambung := is_ready
		socket = null
		is_ready = false
		aktif = false
		_reset_penanda_sesi()
		if pernah_bersambung:
			print("[Network] Terputus")
			terputus.emit()
		elif _menyambung:
			_menyambung = false
			sambungan_gagal.emit()
