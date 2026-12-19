extends Node2D

## Ujian headless BUG 002-5: ikon Board (kapal) dan ikon beg bertindih.
## SP: --mod=sp (default)
## MP: --mod=mp --url=ws://127.0.0.1:8899

const KAPAL := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const BEG_SCRIPT := preload("res://scene/level_3/build_system/beg/BegBarang.gd")

var MODE := "sp"
var URL := "ws://127.0.0.1:8899"
var lulus: bool = true
var _ws: WebSocketPeer = null
var _simp: Dictionary = {}
var _init := false
var _ket: Dictionary = {}
var _beg_n := 0

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mod="):
			MODE = arg.trim_prefix("--mod=")
		elif arg.begins_with("--url="):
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

func _item() -> Dictionary:
	return {"id": "item_0009", "nama": "Steel", "ikon_path": "", "scene_path": "", "kuantiti": 1}

# ==========================================================
# SP
# ==========================================================
func _sp_pemain(pos: Vector2) -> CharacterBody2D:
	var p := CharacterBody2D.new()
	p.name = "PemainUji"
	p.add_to_group("Player")
	p.set_meta("local", true)
	add_child(p)
	p.global_position = pos
	return p

func _sp_papar(kapal: Node2D, beg: Node2D, pemain: Node2D, pos: Vector2) -> void:
	pemain.global_position = pos
	await get_tree().process_frame
	kapal.call("_segarkan_butang")
	beg.call("_kemas_kini_butang")
	await get_tree().process_frame

func _uji_sp() -> void:
	_semak(float(BEG_SCRIPT.JARAK_IKON) < float(BEG_SCRIPT.JARAK_DEKAT)
		and float(BEG_SCRIPT.JARAK_IKON) <= 36.0,
		"SP0: jarak ikon beg lebih dekat daripada 56 px (%.0f px)" % float(BEG_SCRIPT.JARAK_IKON))
	_semak(absf(float(BEG_SCRIPT.JARAK_GABUNG) - 64.0) <= 0.001,
		"SP0b: julat drop/gabung beg tidak berubah (%.0f px)" % float(BEG_SCRIPT.JARAK_GABUNG))

	var pemain := _sp_pemain(Vector2(0.0, 30.0))
	pemain.get_node_or_null("StateMachine")
	await get_tree().process_frame
	var kapal: Node2D = KAPAL.instantiate()
	add_child(kapal)
	kapal.global_position = Vector2(0.0, 0.0)
	await get_tree().process_frame
	kapal.set_physics_process(false)
	kapal.set_process(false)
	var beg = BEG_SCRIPT.spawn(self, Vector2(0.0, 55.0), [_item()])
	await get_tree().process_frame
	var btn_kapal: Button = kapal.get("_butang_board")
	var btn_beg: Button = beg.get("_butang")
	_semak(btn_kapal != null and btn_beg != null, "SP1: butang Board dan butang beg wujud")

	# 1) Dua ikon dalam julat: pemain dekat beg (beg 25 px, kapal 30 px) -> beg menang.
	await _sp_papar(kapal, beg, pemain, Vector2(0.0, 30.0))
	_semak(btn_beg.visible and not btn_kapal.visible,
		"SP2: beg lebih dekat -> ikon beg sahaja muncul (beg=%s kapal=%s)" % [btn_beg.visible, btn_kapal.visible])

	# 2) Dua ikon dalam julat: pemain dekat kapal (kapal 25 px, beg 30 px) -> kapal menang.
	await _sp_papar(kapal, beg, pemain, Vector2(0.0, 25.0))
	_semak(btn_kapal.visible and not btn_beg.visible,
		"SP3: kapal lebih dekat -> ikon Board sahaja muncul (beg=%s kapal=%s)" % [btn_beg.visible, btn_kapal.visible])

	# 3) Beg dekat, kapal di luar julat -> beg muncul.
	await _sp_papar(kapal, beg, pemain, Vector2(0.0, 60.0))
	_semak(btn_beg.visible and not btn_kapal.visible,
		"SP4: kapal jauh, beg dekat -> ikon beg muncul")

	# 4) Kedua-dua di luar julat -> tiada ikon.
	await _sp_papar(kapal, beg, pemain, Vector2(0.0, 100.0))
	_semak(not btn_beg.visible and not btn_kapal.visible,
		"SP5: kedua-dua jauh -> tiada ikon")

	# 5) Had ikon beg: 32 px masih muncul, 33 px tidak.
	await _sp_papar(kapal, beg, pemain, Vector2(0.0, 55.0 + 32.0))
	_semak(btn_beg.visible, "SP6: beg 32 px dari pemain -> ikon beg muncul")
	await _sp_papar(kapal, beg, pemain, Vector2(0.0, 55.0 + 33.0))
	_semak(not btn_beg.visible, "SP7: beg 33 px dari pemain -> ikon beg tidak muncul (jauh)")

	# 6) Drop bergabung masih berfungsi: drop dekat (gerak 10 px) masuk beg sama.
	var beg_drop = BEG_SCRIPT.spawn_atau_gabung(self, Vector2(2000.0, 2000.0), [_item()])
	await get_tree().process_frame
	var id_awal: int = beg_drop.get_instance_id() if beg_drop != null else 0
	var beg_drop2 = BEG_SCRIPT.spawn_atau_gabung(self, Vector2(2010.0, 2000.0), [_item()])
	await get_tree().process_frame
	_semak(beg_drop != null and beg_drop2 == beg_drop
		and int(beg_drop.call("bilangan_simpanan", "item_0009")) == 2,
		"SP8: drop bergabung masih masuk beg sama (qty %s)" % str(beg_drop.call("bilangan_simpanan", "item_0009") if beg_drop != null else -1))
	if beg_drop != null and is_instance_valid(beg_drop):
		beg_drop.queue_free()
	if beg != null and is_instance_valid(beg):
		beg.queue_free()
	kapal.queue_free()
	pemain.queue_free()

# ==========================================================
# MP
# ==========================================================
func _proses_ws() -> void:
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
		if jenis == "beg":
			_beg_n += 1
		_simp[jenis] = d
		if jenis == "init":
			_init = true

func _tunggu_ws(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		_proses_ws()
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())

func _senarai_beg() -> Array:
	var d = _simp.get("beg", {})
	if typeof(d) != TYPE_DICTIONARY:
		return []
	var s = d.get("beg", [])
	return s if typeof(s) == TYPE_ARRAY else []

func _cari_beg_klien(id_srv: int) -> Node:
	for b in get_tree().get_nodes_in_group("BegBarang"):
		if is_instance_valid(b) and int(b.get_meta("id_server", 0)) == id_srv:
			return b
	return null

func _cari_kapal_klien(id_srv: int) -> Node:
	for k in get_tree().get_nodes_in_group("Spaceship"):
		if is_instance_valid(k) and int(k.get_meta("id_server", 0)) == id_srv:
			return k
	return null

func _pemain_tempatan() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and bool(p.get_meta("local", false)):
			return p as Node2D
	return null

func _mp_join(email: String) -> bool:
	_ws = WebSocketPeer.new()
	_ws.connect_to_url(URL)
	var akhir := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < akhir and _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		_proses_ws()
		await get_tree().process_frame
	if _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return false
	_ws.send_text(JSON.stringify({"type": "join", "email": email, "name": "C"}))
	return await _tunggu_ws(5000, func(): return _init)

func _on_init(_d: Dictionary) -> void:
	_ket["init"] = true

func _uji_mp() -> void:
	# Klien B sebenar masuk level_3; fixture server ada kapal 1 dan beg 7.
	_ket = {"init": false}
	if not NetworkManager.init_received.is_connected(_on_init):
		NetworkManager.init_received.connect(_on_init)
	NetworkManager.connect_server(URL, "bug0025.b@shootingstar.test", "B")
	var akhir := Time.get_ticks_msec() + 7000
	while Time.get_ticks_msec() < akhir and not bool(_ket["init"]):
		await get_tree().process_frame
	_semak(bool(_ket["init"]), "MP0: klien B bersambung ke server ujian dan terima init")
	if not bool(_ket["init"]):
		return
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	var level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(level)
	await _tunggu(1000)
	var pemain := _pemain_tempatan()
	_semak(pemain != null, "MP1: pemain tempatan klien B wujud")
	if pemain == null:
		return
	# Bekukan fizik pemain ujian supaya jarak ikon deterministik.
	pemain.process_mode = Node.PROCESS_MODE_DISABLED
	var tunggu_nod := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < tunggu_nod and (_cari_kapal_klien(1) == null or _cari_beg_klien(7) == null):
		await get_tree().process_frame
	var kapal := _cari_kapal_klien(1)
	var beg := _cari_beg_klien(7)
	_semak(kapal != null and beg != null, "MP2: kapal 1 dan beg 7 dari server wujud dalam klien B")
	if kapal == null or beg == null:
		return
	var btn_kapal: Button = kapal.get("_butang_board")
	var btn_beg: Button = beg.get("_butang")
	if btn_kapal == null or btn_beg == null:
		_semak(false, "MP3: butang Board dan butang beg wujud")
		return
	# Kapal (141,200), beg (141,255).
	pemain.global_position = Vector2(141.0, 225.0)  # kapal 25 px, beg 30 px
	await _tunggu(250)
	_semak(btn_kapal.visible and not btn_beg.visible,
		"MP3: kapal lebih dekat -> ikon Board sahaja muncul (beg=%s kapal=%s)" % [btn_beg.visible, btn_kapal.visible])
	pemain.global_position = Vector2(141.0, 235.0)  # kapal 35 px, beg 20 px
	await _tunggu(250)
	_semak(btn_beg.visible and not btn_kapal.visible,
		"MP4: beg lebih dekat -> ikon beg sahaja muncul (beg=%s kapal=%s)" % [btn_beg.visible, btn_kapal.visible])
	pemain.global_position = Vector2(141.0, 300.0)  # kapal 100 px, beg 45 px
	await _tunggu(250)
	_semak(not btn_beg.visible and not btn_kapal.visible,
		"MP5: kedua-dua jauh -> tiada ikon (beg=%s kapal=%s)" % [btn_beg.visible, btn_kapal.visible])
	pemain.global_position = Vector2(141.0, 255.0 + 31.0)
	await _tunggu(250)
	_semak(btn_beg.visible, "MP6: beg 31 px dari pemain -> ikon beg muncul")
	pemain.global_position = Vector2(141.0, 255.0 + 33.0)
	await _tunggu(250)
	_semak(not btn_beg.visible, "MP7: beg 33 px dari pemain -> ikon beg tidak muncul")

	# Klien mentah C: drop 1 barang, gerak 9 px, drop lagi -> satu beg (gabung).
	_init = false
	_simp.clear()
	_beg_n = 0
	var ok_c := await _mp_join("bug0025.c@shootingstar.test")
	_semak(ok_c, "MP8: klien C bersambung ke server ujian")
	if not ok_c:
		return
	_ws.send_text(JSON.stringify({"type": "pos", "x": 300.0, "y": 300.0, "state": "base", "dalam_kapal": false}))
	await _tunggu_ws(300, func(): return true)
	var bil_awal := _senarai_beg().size()
	_ws.send_text(JSON.stringify({"type": "inventori_drop", "sumber": "pemain", "id": "item_0001", "jumlah": 1}))
	var dapat1 := await _tunggu_ws(3000, func(): return _senarai_beg().size() == bil_awal + 1)
	var id_beg_baru := 0
	if dapat1:
		for b in _senarai_beg():
			if typeof(b) == TYPE_DICTIONARY and int(b.get("id", 0)) != 7:
				id_beg_baru = int(b.get("id", 0))
	_semak(dapat1 and id_beg_baru > 0, "MP9: drop pertama mencipta beg baharu (id %d)" % id_beg_baru)
	_ws.send_text(JSON.stringify({"type": "pos", "x": 309.0, "y": 300.0, "state": "base", "dalam_kapal": false}))
	await _tunggu_ws(300, func(): return true)
	_ws.send_text(JSON.stringify({"type": "inventori_drop", "sumber": "pemain", "id": "item_0001", "jumlah": 1}))
	var qty_gabung := 0
	var bil_akhir := 0
	var akhir2 := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < akhir2:
		_proses_ws()
		bil_akhir = _senarai_beg().size()
		for b in _senarai_beg():
			if typeof(b) == TYPE_DICTIONARY and int(b.get("id", 0)) == id_beg_baru:
				for e in b.get("simpanan", []):
					if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == "item_0001":
						qty_gabung = int(e.get("kuantiti", 0))
		if qty_gabung == 2:
			break
		await get_tree().process_frame
	_semak(qty_gabung == 2 and bil_akhir == bil_awal + 1,
		"MP10: drop kedua selepas gerak 9 px bergabung dalam beg sama (qty %d, bil beg %d)" % [qty_gabung, bil_akhir])

func _jalan() -> void:
	if MODE == "mp":
		await _uji_mp()
	else:
		await _uji_sp()
	if _ws != null:
		_ws.close()
	if MODE == "mp":
		NetworkManager.putuskan()
		if NetworkManager.init_received.is_connected(_on_init):
			NetworkManager.init_received.disconnect(_on_init)
	await get_tree().process_frame
	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
