extends Node2D

## Ujian Bug 002-1: ikon beg lebih kecil + despawn beg kosong bila inventory ditutup.
## SP: --mod=sp
## MP (server ujian port 8899 + salinan JSON /tmp): --mod=mp --url=ws://127.0.0.1:8899 --data-dir=/tmp/.../ShootingStar

const BEG_SCRIPT := preload("res://scene/level_3/build_system/beg/BegBarang.gd")
const BEG_PNG := preload("res://ikon/bag_kapsul/bag_kapsul_atas_v2_256.png")
const SHIP_SCENE := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")

var URL := "ws://127.0.0.1:8899"
var MODE := "sp"
var DATA_DIR := ""
var lulus: bool = true
var _ws: WebSocketPeer = null
var _simpan: Dictionary = {}
var _beg_n: int = 0
var _inv_n: int = 0
var _init: bool = false

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			URL = arg.trim_prefix("--url=")
		elif arg.begins_with("--mod="):
			MODE = arg.trim_prefix("--mod=")
		elif arg.begins_with("--data-dir="):
			DATA_DIR = arg.trim_prefix("--data-dir=")
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _item(id: String, nama: String, ikon_path: String, scene_path: String, kuantiti: int) -> Dictionary:
	return {
		"id": id, "nama": nama, "ikon": load(ikon_path), "ikon_path": ikon_path,
		"scene_path": scene_path, "kuantiti": kuantiti,
	}

func _steel(q: int) -> Dictionary:
	return _item("item_0009", "Steel", "res://scene/Item/0009Steel/Image_steel.png",
		"res://scene/Item/0009Steel/Steel.tscn", q)

func _silica(q: int) -> Dictionary:
	return _item("item_0003", "Raw Silica", "res://scene/Item/0003RawSilica/Image_495.png",
		"res://scene/Item/0003RawSilica/0003RawSilica.tscn", q)

func _pemain(pos: Vector2) -> CharacterBody2D:
	var p := CharacterBody2D.new()
	p.name = "PemainUjian"
	p.add_to_group("Player")
	p.set_meta("local", true)
	add_child(p)
	p.global_position = pos
	return p

func _set_inv(senarai: Array) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)

# ==========================================================
# SP
# ==========================================================
func _uji_sp() -> void:
	var pemain := _pemain(Vector2(1000.0, 1020.0))
	var sm = pemain.get_node_or_null("StateMachine")
	if sm != null:
		sm.set_physics_process(false)
	_set_inv([])
	await get_tree().process_frame

	_semak(BEG_PNG.get_size() == Vector2(256.0, 256.0),
		"SP1: PNG beg kapsul 256x256 (%dx%d)" % [BEG_PNG.get_size().x, BEG_PNG.get_size().y])
	var beg = BEG_SCRIPT.spawn(self, Vector2(1000.0, 1000.0), [_steel(2), _silica(1)])
	await get_tree().process_frame
	await get_tree().process_frame
	var sprite: Sprite2D = beg.get("_sprite")
	var saiz_visual: float = (sprite.scale.x * BEG_PNG.get_size().x) if sprite != null else -1.0
	_semak(sprite != null and is_equal_approx(saiz_visual, 19.2),
		"SP2: saiz visual beg kekal 19.2 px (skala %.3f, saiz %.1f)" % [sprite.scale.x if sprite != null else -1.0, saiz_visual])
	var butang: Button = beg.get("_butang")
	var gaya = butang.get_theme_stylebox("normal") if butang != null else null
	var jidar := 0.0
	if gaya is StyleBoxFlat:
		jidar = (gaya as StyleBoxFlat).content_margin_left
	_semak(jidar >= 10.0 and butang.custom_minimum_size == Vector2(46.0, 46.0),
		"SP3: ikon butang inventory beg dikecilkan, saiz butang kekal 46 (jidar %.1f)" % jidar)

	# Kapal rosak: butang inventory juga guna ikon lebih kecil.
	var kapal = SHIP_SCENE.instantiate()
	add_child(kapal)
	await get_tree().process_frame
	kapal.set_physics_process(false)
	kapal.set_process(false)
	await get_tree().process_frame
	var btn_kapal: Button = kapal.get("_butang_inventori")
	var gaya_kapal = btn_kapal.get_theme_stylebox("normal") if btn_kapal != null else null
	var jidar_kapal := 0.0
	if gaya_kapal is StyleBoxFlat:
		jidar_kapal = (gaya_kapal as StyleBoxFlat).content_margin_left
	_semak(jidar_kapal >= 10.0 and btn_kapal.custom_minimum_size == Vector2(46.0, 46.0),
		"SP4: ikon butang inventory kapal rosak dikecilkan, saiz butang kekal 46 (jidar %.1f)" % jidar_kapal)
	kapal.queue_free()

	# Beg berisi: tutup inventory -> beg kekal.
	beg.call("_togol_panel")
	await get_tree().process_frame
	var panel = beg.get("_panel")
	_semak(panel != null and panel.visible, "SP5: panel inventori beg terbuka")
	panel.call("_pindah_satu", beg.call("_cari_entri", "item_0003"), true)
	await get_tree().process_frame
	_semak(beg.call("bilangan_simpanan", "item_0009") == 2 and beg.call("bilangan_simpanan", "item_0003") == 0,
		"SP6: ambil Raw Silica; Steel 2 masih dalam beg")
	panel.call("_on_tutup")
	await get_tree().process_frame
	_semak(is_instance_valid(beg) and not beg.is_queued_for_deletion(),
		"SP7: beg masih ada barang -> tutup inventory tidak despawn")

	# Ambil semua barang, tutup inventory -> beg terus despawn.
	beg.call("_togol_panel")
	await get_tree().process_frame
	panel.call("_pindah_satu", beg.call("_cari_entri", "item_0009"), true)
	panel.call("_pindah_satu", beg.call("_cari_entri", "item_0009"), true)
	await get_tree().process_frame
	_semak((beg.get("simpanan") as Array).is_empty() and is_instance_valid(beg),
		"SP8: beg kosong kekal sementara inventory masih terbuka")
	panel.call("_on_tutup")
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(not is_instance_valid(beg), "SP9: beg kosong terus despawn bila inventory ditutup")

	# Beg berisi yang tidak diambil: kekal sampai timer 600 s tamat.
	var beg2 = BEG_SCRIPT.spawn(self, Vector2(1020.0, 1000.0), [_steel(1)])
	await get_tree().process_frame
	beg2.call("_togol_panel")
	await get_tree().process_frame
	beg2.call("_tutup_panel")
	await get_tree().process_frame
	_semak(is_instance_valid(beg2) and not beg2.is_queued_for_deletion(),
		"SP10: beg berisi kekal selepas inventory ditutup")
	_semak(absf(float(beg2.get("_baki_despawn")) - 600.0) <= 5.0,
		"SP11: timer despawn 10 minit (600 s) kekal untuk beg berisi (baki %.1f)" % float(beg2.get("_baki_despawn")))
	beg2.set("_baki_despawn", 0.05)
	await _tunggu(250)
	_semak(not is_instance_valid(beg2), "SP12: beg berisi despawn bila timer 600 s tamat")

	# Data simpan/muat: hanya beg berisi (beg kosong tidak disimpan).
	var beg3 = BEG_SCRIPT.spawn(self, Vector2(1200.0, 1200.0), [_steel(4)], 123.0)
	await get_tree().process_frame
	var data_beg: Dictionary = beg3.call("ke_data")
	var beg_muat = BEG_SCRIPT.dari_data(self, data_beg)
	await get_tree().process_frame
	_semak(beg_muat != null and beg_muat.call("bilangan_simpanan", "item_0009") == 4
		and absf(float(beg_muat.get("_baki_despawn")) - 123.0) < 0.2,
		"SP13: simpan/muat beg SP kekal berfungsi")
	beg3.queue_free()
	beg_muat.queue_free()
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
		_simpan[jenis] = d
		if jenis == "init":
			_init = true
		elif jenis == "beg":
			_beg_n += 1
		elif jenis == "inventori":
			_inv_n += 1

func _pump(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		_proses_ws()
		await get_tree().process_frame

func _tunggu_mp(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		_proses_ws()
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())

func _hantar(d: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(d))

func _senarai_beg() -> Array:
	var d = _simpan.get("beg", {})
	if typeof(d) != TYPE_DICTIONARY:
		return []
	var s = d.get("beg", [])
	return s if typeof(s) == TYPE_ARRAY else []

func _beg_id(id: int) -> Dictionary:
	for b in _senarai_beg():
		if typeof(b) == TYPE_DICTIONARY and int(b.get("id", 0)) == id:
			return b
	return {}

func _senarai_inv() -> Array:
	var d = _simpan.get("inventori", {})
	if typeof(d) != TYPE_DICTIONARY:
		return []
	var s = d.get("items", [])
	return s if typeof(s) == TYPE_ARRAY else []

func _jumlah(senarai: Array, id: String) -> int:
	var n := 0
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n

func _mp_sambung(email: String) -> String:
	_ws = WebSocketPeer.new()
	_ws.connect_to_url(URL)
	var akhir := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < akhir and _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		_proses_ws()
		await get_tree().process_frame
	if _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return ""
	_ws.send_text(JSON.stringify({"type": "join", "email": email, "name": "Bug002"}))
	if not await _tunggu_mp(6000, func(): return _init):
		return ""
	return str((_simpan["init"] as Dictionary).get("id", ""))

func _uji_mp() -> void:
	# Fixture: beg 7 (Steel 1) dan beg 8 (Silica 1), kedua-dua dekat pemain.
	var id := await _mp_sambung("bug002@shootingstar.test")
	_semak(id != "", "MP0: klien bersambung ke server ujian dan terima init")
	if id == "":
		return
	var ada := await _tunggu_mp(3000, func(): return not _beg_id(7).is_empty() and not _beg_id(8).is_empty())
	_semak(ada, "MP1: beg 7 dan beg 8 dimuat dari fail JSON")
	if not ada:
		return
	_hantar({"type": "pos", "x": 141.0, "y": 250.0})
	await _pump(200)
	var n_beg := _beg_n
	var n_inv := _inv_n
	_hantar({"type": "beg_ambil", "beg": 7, "id": "item_0009", "jumlah": 1})
	var dapat := await _tunggu_mp(3000, func(): return _beg_n > n_beg and _inv_n > n_inv)
	_semak(dapat and _jumlah(_senarai_inv(), "item_0009") == 1 and _jumlah(_beg_id(7).get("simpanan", []), "item_0009") == 0,
		"MP2: ambil Steel 1 -> beg 7 kosong tetapi masih wujud sebelum ditutup")
	_semak(not _beg_id(7).is_empty(), "MP3: beg 7 kosong belum despawn semasa inventory terbuka")
	n_beg = _beg_n
	_hantar({"type": "beg_tutup", "beg": 7})
	var hilang := await _tunggu_mp(3000, func(): return _beg_n > n_beg and _beg_id(7).is_empty())
	_semak(hilang, "MP4: beg_tutup beg kosong -> server despawn beg dan hantar senarai baharu")
	# Beg berisi: beg_tutup diabaikan server, beg kekal.
	n_beg = _beg_n
	_hantar({"type": "beg_tutup", "beg": 8})
	await _pump(400)
	_semak(_beg_n >= n_beg and not _beg_id(8).is_empty() and _jumlah(_beg_id(8).get("simpanan", []), "item_0003") == 1,
		"MP5: beg_tutup beg berisi -> beg 8 kekal dengan Silica 1")
	# Fail server dikemas kini.
	if DATA_DIR != "":
		var path := DATA_DIR.path_join("beg_server.json")
		var f := FileAccess.open(path, FileAccess.READ)
		_semak(f != null, "MP6: fail beg_server.json wujud (%s)" % path)
		if f != null:
			var data = JSON.parse_string(f.get_as_text())
			f.close()
			var senarai = data.get("beg", {}) if typeof(data) == TYPE_DICTIONARY else {}
			_semak(typeof(senarai) == TYPE_DICTIONARY and not senarai.has("7") and senarai.has("8"),
				"MP7: fail JSON server buang beg 7 dan kekalkan beg 8")

func _jalan() -> void:
	if MODE == "mp":
		await _uji_mp()
	else:
		await _uji_sp()
	if _ws != null:
		_ws.close()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
