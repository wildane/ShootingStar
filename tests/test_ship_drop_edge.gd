extends Node2D

## Ujian regresi: drop manual dari inventori kapal (SP + MP).
## SP: --mod=sp
## MP: --mod=mp --url=ws://127.0.0.1:8899 --data-dir=/tmp/.../ShootingStar
## Fixture MP: kapal 1 kapal_kecil (140,250), kapal 2 kapal_lombong (300,250),
## kapal 3 kapal_kecil rosak (500,250), pemain dropedge@shootingstar.test.

const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const BEG_SCRIPT := preload("res://scene/level_3/build_system/beg/BegBarang.gd")
const SMALL_SCENE := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const MINING_SCENE := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")

const JARAK_MIN := 14.0
const JEJARI_LALAI := 16.0

var URL := "ws://127.0.0.1:8899"
var MODE := "sp"
var DATA_DIR := ""
var lulus: bool = true
var _ws: WebSocketPeer = null
var _simpan: Dictionary = {}
var _beg_n: int = 0
var _kapal_n: int = 0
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

func _item(id: String, nama: String, ikon_path: String, scene_path: String, q: int) -> Dictionary:
	return {"id": id, "nama": nama, "ikon": load(ikon_path), "ikon_path": ikon_path,
		"scene_path": scene_path, "kuantiti": q}

func _steel(q: int) -> Dictionary:
	return _item("item_0009", "Steel", "res://scene/Item/0009Steel/Image_steel.png",
		"res://scene/Item/0009Steel/Steel.tscn", q)

func _silica(q: int) -> Dictionary:
	return _item("item_0003", "Raw Silica", "res://scene/Item/0003RawSilica/Image_495.png",
		"res://scene/Item/0003RawSilica/0003RawSilica.tscn", q)

func _typed(senarai: Array) -> Array[Dictionary]:
	var hasil: Array[Dictionary] = []
	for e in senarai:
		hasil.append(e)
	return hasil

func _jumlah(senarai: Array, id: String) -> int:
	var n := 0
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n

func _pemain(pos: Vector2) -> CharacterBody2D:
	var p := CharacterBody2D.new()
	p.name = "PemainUjian"
	p.add_to_group("Player")
	p.set_meta("local", true)
	add_child(p)
	p.global_position = pos
	p.set_physics_process(false)
	return p

func _beg_di(pos: Vector2, radius: float = 100.0) -> Array:
	var hasil: Array = []
	for b in get_tree().get_nodes_in_group("BegBarang"):
		if b is Node2D and not b.is_queued_for_deletion() \
				and (b as Node2D).global_position.distance_to(pos) <= radius:
			hasil.append(b)
	return hasil

func _slot_grid(grid: GridContainer, id: String):
	for anak in grid.get_children():
		if anak.get("data") != null and typeof(anak.get("data")) == TYPE_DICTIONARY \
				and str(anak.data.get("id", "")) == id:
			return anak
	return null

func _drop_dari_panel(panel, kapal, id: String) -> void:
	var slot = _slot_grid(panel.get("grid_kapal"), id)
	assert(slot != null)
	panel.set("_slot_ditekan", slot)
	panel.set("_seret_aktif", false)
	panel.set("_slot_tap_terakhir", null)
	panel.set("_masa_tap_terakhir", 0.0)
	panel.call("_selesai_tekan", Vector2.ZERO)
	panel.butang_drop.pressed.emit()
	await get_tree().process_frame

# ==========================================================
# SP
# ==========================================================
func _uji_sp() -> void:
	var pemain := _pemain(Vector2(980.0, 1000.0))
	await get_tree().process_frame

	# --- Kapal kecil: pemain di kiri kapal -> beg di tepi kanan ---
	var kapal := SMALL_SCENE.instantiate()
	add_child(kapal)
	kapal.global_position = Vector2(1000.0, 1000.0)
	await get_tree().process_frame
	kapal.set_physics_process(false)
	kapal.set_process(false)
	kapal.set("simpanan", _typed([_steel(3), _silica(2)]))
	var panel = SHIP_PANEL.new()
	add_child(panel)
	panel.sediakan(kapal, "kapal")
	await get_tree().process_frame
	await _drop_dari_panel(panel, kapal, "item_0009")
	var bags := _beg_di(Vector2(1000.0, 1000.0))
	var beg = bags[0] if bags.size() > 0 else null
	var r: float = BegBarangRad(kapal)
	var pos_beg: Vector2 = (beg as Node2D).global_position if beg != null else Vector2.ZERO
	var jarak_kapal := pos_beg.distance_to(Vector2(1000.0, 1000.0))
	_semak(beg != null and jarak_kapal >= r + JARAK_MIN - 0.05 and jarak_kapal > r + 8.0,
		"SP1: kapal kecil drop manual -> beg di tepi luar badan (jarak %.1f, min %.1f)" % [jarak_kapal, r + JARAK_MIN])
	_semak(pos_beg.x > 1000.0 and pos_beg.distance_to(pemain.global_position) >= 18.0 - 0.05,
		"SP2: beg di sisi jauh dari pemain dan tidak bertindih pemain (x %.1f)" % pos_beg.x)
	_semak(int(kapal.call("bilangan_simpanan", "item_0009")) == 2 \
		and int(kapal.call("bilangan_simpanan", "item_0003")) == 2 \
		and beg != null and int(beg.call("bilangan_simpanan", "item_0009")) == 1,
		"SP3: kandungan inventori kapal kecil betul selepas drop (Steel 2, Silica 2, beg Steel 1)")
	if beg != null:
		beg.queue_free()
	panel.queue_free()
	kapal.queue_free()
	await get_tree().process_frame

	# --- Mining Ship: pemain di bawah kapal -> beg di tepi atas ---
	pemain.global_position = Vector2(1300.0, 1022.0)
	var lombong := MINING_SCENE.instantiate()
	add_child(lombong)
	lombong.global_position = Vector2(1300.0, 1000.0)
	await get_tree().process_frame
	lombong.set_physics_process(false)
	lombong.set_process(false)
	lombong.set("simpanan", _typed([_steel(2), _silica(1)]))
	var panel2 = SHIP_PANEL.new()
	add_child(panel2)
	panel2.sediakan(lombong, "kapal")
	await get_tree().process_frame
	await _drop_dari_panel(panel2, lombong, "item_0009")
	bags = _beg_di(Vector2(1300.0, 1000.0))
	beg = bags[0] if bags.size() > 0 else null
	var r2: float = BegBarangRad(lombong)
	pos_beg = (beg as Node2D).global_position if beg != null else Vector2.ZERO
	var jarak_lombong := pos_beg.distance_to(Vector2(1300.0, 1000.0))
	_semak(beg != null and jarak_lombong >= r2 + JARAK_MIN - 0.05 and jarak_lombong > r2 + 8.0,
		"SP4: Mining Ship drop manual -> beg di tepi luar badan (jarak %.1f, min %.1f)" % [jarak_lombong, r2 + JARAK_MIN])
	_semak(pos_beg.y < 1000.0 and pos_beg.distance_to(pemain.global_position) >= 18.0 - 0.05,
		"SP5: beg Mining Ship di sisi jauh dari pemain dan tidak bertindih pemain (y %.1f)" % pos_beg.y)
	_semak(int(lombong.call("bilangan_simpanan", "item_0009")) == 1 \
		and int(lombong.call("bilangan_simpanan", "item_0003")) == 1 \
		and beg != null and int(beg.call("bilangan_simpanan", "item_0009")) == 1,
		"SP6: kandungan inventori Mining Ship betul selepas drop")
	if beg != null:
		beg.queue_free()
	panel2.queue_free()
	lombong.queue_free()
	await get_tree().process_frame

	# --- Kapal rosak discrap: beg masih di tepi kapal ---
	pemain.global_position = Vector2(1580.0, 1000.0)
	var rosak = SMALL_SCENE.instantiate()
	add_child(rosak)
	rosak.global_position = Vector2(1600.0, 1000.0)
	await get_tree().process_frame
	rosak.set_physics_process(false)
	rosak.set_process(false)
	rosak.set("simpanan", _typed([_steel(2)]))
	rosak.set("_rosak", true)
	rosak.set("hp", 0.0)
	await get_tree().process_frame
	rosak.call("_selesai_scrap")
	await get_tree().process_frame
	bags = _beg_di(Vector2(1600.0, 1000.0))
	beg = bags[0] if bags.size() > 0 else null
	pos_beg = (beg as Node2D).global_position if beg != null else Vector2.ZERO
	var jarak_rosak := pos_beg.distance_to(Vector2(1600.0, 1000.0))
	_semak(beg != null and jarak_rosak >= JEJARI_LALAI + JARAK_MIN - 0.05 \
		and pos_beg.x > 1600.0 and pos_beg.distance_to(pemain.global_position) >= 18.0 - 0.05 \
		and int(beg.call("bilangan_simpanan", "item_0009")) == 2,
		"SP7: kapal rosak discrap -> beg masih di tepi kapal, bukan bawah pusat (jarak %.1f)" % jarak_rosak)
	if beg != null:
		beg.queue_free()
	pemain.queue_free()
	await get_tree().process_frame

func BegBarangRad(kapal: Node) -> float:
	return float(BEG_SCRIPT.jejari_kapal(kapal))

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
		elif jenis == "kapal":
			_kapal_n += 1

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

func _kapal_id(id: int) -> Dictionary:
	var d = _simpan.get("kapal", {})
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("kapal", null)) != TYPE_ARRAY:
		return {}
	for k in d["kapal"]:
		if typeof(k) == TYPE_DICTIONARY and int(k.get("id", 0)) == id:
			return k
	return {}

func _pos_beg(b: Dictionary) -> Vector2:
	return Vector2(float(b.get("x", 0.0)), float(b.get("y", 0.0)))

func _sambung(email: String) -> String:
	_ws = WebSocketPeer.new()
	_ws.connect_to_url(URL)
	var akhir := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < akhir and _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		_proses_ws()
		await get_tree().process_frame
	if _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return ""
	_ws.send_text(JSON.stringify({"type": "join", "email": email, "name": "DropEdge"}))
	if not await _tunggu_mp(6000, func(): return _init):
		return ""
	return str((_simpan["init"] as Dictionary).get("id", ""))

func _uji_mp() -> void:
	var id := await _sambung("dropedge@shootingstar.test")
	_semak(id != "", "MP0: klien bersambung ke server ujian dan terima init")
	if id == "":
		return
	await _pump(200)
	# Kapal kecil id 1 di (140,250); pemain diletak di kiri kapal.
	_hantar({"type": "pos", "x": 120.0, "y": 250.0})
	await _pump(150)
	_hantar({"type": "kapal_naik", "id": 1})
	var naik1 := await _tunggu_mp(3000, func(): return int(_kapal_id(1).get("penunggang", 0)) != 0)
	_semak(naik1, "MP1: pemain naik kapal kecil id 1")
	_hantar({"type": "pos", "x": 120.0, "y": 250.0})
	await _pump(150)
	_beg_n = 0
	_kapal_n = 0
	_hantar({"type": "inventori_drop", "sumber": "kapal", "kapal": 1, "id": "item_0009", "jumlah": 1})
	var drop1 := await _tunggu_mp(3000, func(): return _beg_n > 0 and _kapal_n > 0 \
		and _jumlah(_kapal_id(1).get("simpanan", []), "item_0009") == 2)
	await _pump(100)
	var b1 := {}
	for b in _senarai_beg():
		if typeof(b) == TYPE_DICTIONARY and _jumlah(b.get("simpanan", []), "item_0009") == 1:
			b1 = b
			break
	var pos1 := _pos_beg(b1)
	var jarak1 := pos1.distance_to(Vector2(140.0, 250.0))
	_semak(drop1 and not b1.is_empty() \
		and jarak1 >= JEJARI_LALAI + JARAK_MIN - 0.05 and jarak1 > JEJARI_LALAI + 8.0,
		"MP2: kapal kecil drop manual -> beg server di tepi badan (jarak %.1f, min %.1f)" % [jarak1, JEJARI_LALAI + JARAK_MIN])
	_semak(pos1.x > 140.0 and pos1.distance_to(Vector2(120.0, 250.0)) >= 18.0 - 0.05 \
		and pos1.distance_to(Vector2(300.0, 250.0)) >= JEJARI_LALAI + 10.0,
		"MP3: beg server di sisi jauh pemain dan tidak bertindih kapal lain (pos %.1f,%.1f)" % [pos1.x, pos1.y])
	_semak(_jumlah(_kapal_id(1).get("simpanan", []), "item_0003") == 2 \
		and int(b1.get("id", 0)) > 0,
		"MP4: inventori kapal kecil kekal betul selepas drop (Silica 2)")
	var id_b1 := int(b1.get("id", 0))
	# Drop semua Steel dari kapal kecil -> bergabung ke beg SAMA.
	_kapal_n = 0
	_hantar({"type": "inventori_drop", "sumber": "kapal", "kapal": 1, "id": "item_0009", "jumlah": -1})
	var drop1b := await _tunggu_mp(3000, func(): return _kapal_n > 0 \
		and _jumlah(_kapal_id(1).get("simpanan", []), "item_0009") == 0 \
		and id_b1 > 0 and _jumlah(_beg_id(id_b1).get("simpanan", []), "item_0009") == 3)
	_semak(drop1b and _senarai_beg().size() == 1 and _pos_beg(_beg_id(id_b1)) == pos1,
		"MP5: drop berulang dari kapal kecil bergabung ke beg SAMA tanpa ubah posisi")
	# Turun kapal kecil, naik Mining Ship id 2 di (300,250).
	_hantar({"type": "kapal_keluar"})
	await _pump(250)
	_hantar({"type": "pos", "x": 300.0, "y": 280.0})
	await _pump(150)
	_hantar({"type": "kapal_naik", "id": 2})
	var naik2 := await _tunggu_mp(3000, func(): return int(_kapal_id(2).get("penunggang", 0)) != 0)
	_semak(naik2, "MP6: pemain naik Mining Ship id 2")
	_hantar({"type": "pos", "x": 300.0, "y": 280.0})
	await _pump(150)
	_beg_n = 0
	_kapal_n = 0
	_hantar({"type": "inventori_drop", "sumber": "kapal", "kapal": 2, "id": "item_0009", "jumlah": 1})
	var drop2 := await _tunggu_mp(3000, func(): return _beg_n > 0 and _kapal_n > 0 \
		and _jumlah(_kapal_id(2).get("simpanan", []), "item_0009") == 1 \
		and _senarai_beg().size() >= 2)
	await _pump(100)
	var b2 := {}
	for b in _senarai_beg():
		if typeof(b) == TYPE_DICTIONARY and int(b.get("id", 0)) != id_b1 \
				and int(b.get("id", 0)) > 0:
			b2 = b
			break
	var pos2 := _pos_beg(b2)
	var jarak2 := pos2.distance_to(Vector2(300.0, 250.0))
	_semak(drop2 and not b2.is_empty() \
		and jarak2 >= JEJARI_LALAI + JARAK_MIN - 0.05 and jarak2 > JEJARI_LALAI + 8.0,
		"MP7: Mining Ship drop manual -> beg server di tepi badan (jarak %.1f, min %.1f)" % [jarak2, JEJARI_LALAI + JARAK_MIN])
	_semak(pos2.distance_to(Vector2(300.0, 250.0)) >= JEJARI_LALAI + JARAK_MIN - 0.05 \
		and pos2.distance_to(Vector2(300.0, 250.0)) >= 18.0 - 0.05 \
		and pos2.distance_to(pos1) >= 18.0 - 0.05,
		"MP8: beg Mining Ship tidak bertindih pemain (di pusat kapal), kapal atau beg lain (pos %.1f,%.1f)" % [pos2.x, pos2.y])
	_semak(_jumlah(_kapal_id(2).get("simpanan", []), "item_0003") == 1 \
		and int(b2.get("id", 0)) > 0,
		"MP9: inventori Mining Ship kekal betul selepas drop (Silica 1)")
	# Kapal rosak id 3 di (500,250): scrap -> beg masih di tepi kapal.
	_hantar({"type": "kapal_keluar"})
	await _pump(250)
	# 27 px dari pusat kapal rosak: cukup dekat untuk scrap (<=28),
	# tidak bertindih dengan badan kapal (jejari 16 + kapsul pemain 6).
	_hantar({"type": "pos", "x": 473.0, "y": 250.0})
	await _pump(200)
	_beg_n = 0
	_kapal_n = 0
	_hantar({"type": "kapal_scrap", "kapal": 3})
	var scrap_ok := await _tunggu_mp(4000, func(): return _kapal_id(3).is_empty() \
		and _senarai_beg().size() >= 3)
	await _pump(100)
	var b3 := {}
	for b in _senarai_beg():
		if typeof(b) == TYPE_DICTIONARY and int(b.get("id", 0)) != id_b1 \
				and int(b.get("id", 0)) != int(b2.get("id", -1)) \
				and _jumlah(b.get("simpanan", []), "item_0009") == 1:
			b3 = b
			break
	var pos3 := _pos_beg(b3)
	var jarak3 := pos3.distance_to(Vector2(500.0, 250.0))
	_semak(scrap_ok and not b3.is_empty() \
		and jarak3 >= JEJARI_LALAI + JARAK_MIN - 0.05 and jarak3 > JEJARI_LALAI + 8.0,
		"MP10: kapal rosak discrap -> beg server masih di tepi kapal (jarak %.1f, min %.1f)" % [jarak3, JEJARI_LALAI + JARAK_MIN])
	_semak(pos3.x > 500.0 and pos3.distance_to(Vector2(473.0, 250.0)) >= 18.0 - 0.05,
		"MP11: beg kapal rosak di sisi jauh pemain dan tidak bertindih pemain (pos %.1f,%.1f)" % [pos3.x, pos3.y])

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
