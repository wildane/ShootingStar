extends Node2D

## Ujian penempatan beg drop (SP + MP).
## SP: --mod=sp
## MP: --mod=mp --url=ws://127.0.0.1:8899

const BEG_SCRIPT := preload("res://scene/level_3/build_system/beg/BegBarang.gd")
const PLAYER_INV := preload("res://scene/Inventory/PlayerInventory.gd")
const STORAGE_SCENE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const SHIP_SCENE := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const HEALTH_SCRIPT := preload("res://scene/astro/HealthComponent.gd")
const JEJARI_BEG := 5.0

var URL := "ws://127.0.0.1:8899"
var MODE := "sp"
var lulus: bool = true
var _ws: WebSocketPeer = null
var _simpan: Dictionary = {}
var _init: bool = false
var _beg_n: int = 0
var _inv_n: int = 0
var _kapal_n: int = 0
var _storage_state: Dictionary = {}

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			URL = arg.trim_prefix("--url=")
		elif arg.begins_with("--mod="):
			MODE = arg.trim_prefix("--mod=")
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _item(id: String, nama: String, ikon_path: String, scene_path: String, q: int) -> Dictionary:
	return {
		"id": id, "nama": nama, "ikon": load(ikon_path), "ikon_path": ikon_path,
		"scene_path": scene_path, "kuantiti": q,
	}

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

func _set_inv(senarai: Array) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)
	inv.emit_signal("inventory_dikemaskini")

func _inv_count(id: String) -> int:
	var inv := get_node("/root/InventoryManager")
	return _jumlah(inv.get("senarai_barang"), id)

func _pemain(pos: Vector2, shape: bool = true) -> CharacterBody2D:
	var p := CharacterBody2D.new()
	p.name = "PemainUji"
	p.add_to_group("Player")
	p.set_meta("local", true)
	p.collision_layer = 1
	p.collision_mask = 0
	if shape:
		var c := CollisionShape2D.new()
		var bulat := CircleShape2D.new()
		bulat.radius = 6.0
		c.shape = bulat
		p.add_child(c)
	add_child(p)
	p.global_position = pos
	p.set_physics_process(false)
	return p

func _kotak_badan(pos: Vector2, saiz: Vector2, lapisan: int = 3, ibu: Node = null) -> StaticBody2D:
	var b := StaticBody2D.new()
	b.collision_layer = lapisan
	b.collision_mask = 0
	var c := CollisionShape2D.new()
	var bentuk := RectangleShape2D.new()
	bentuk.size = saiz
	c.shape = bentuk
	b.add_child(c)
	(ibu if ibu != null else self).add_child(b)
	b.global_position = pos
	return b

func _slot_grid(grid: GridContainer, id: String):
	for anak in grid.get_children():
		var data = anak.get("data")
		if data != null and typeof(data) == TYPE_DICTIONARY and str(data.get("id", "")) == id:
			return anak
	return null

func _pilih_dan_drop(panel, id: String, dari_kapal: bool = false) -> void:
	var grid = panel.get("grid_kapal") if dari_kapal else panel.get("grid_beg")
	if grid == null:
		grid = panel.get("grid_simpanan")
	var slot = _slot_grid(grid, id)
	assert(slot != null)
	panel.set("_slot_ditekan", slot)
	panel.set("_seret_aktif", false)
	panel.set("_slot_tap_terakhir", null)
	panel.set("_masa_tap_terakhir", 0.0)
	panel.call("_selesai_tekan", Vector2.ZERO)
	await get_tree().process_frame
	var butang = panel.get("butang_drop")
	butang.pressed.emit()
	await get_tree().process_frame

func _beg_terdekat(pos: Vector2, radius: float = 100.0):
	var terbaik = null
	var terbaik_j := radius
	for b in get_tree().get_nodes_in_group("BegBarang"):
		if not is_instance_valid(b) or not (b is Node2D) or b.is_queued_for_deletion():
			continue
		var j: float = (b as Node2D).global_position.distance_to(pos)
		if j <= terbaik_j:
			terbaik_j = j
			terbaik = b
	return terbaik

func _beg_di(pos: Vector2, radius: float = 100.0) -> Array:
	var hasil: Array = []
	for b in get_tree().get_nodes_in_group("BegBarang"):
		if is_instance_valid(b) and b is Node2D and not b.is_queued_for_deletion() \
				and (b as Node2D).global_position.distance_to(pos) <= radius:
			hasil.append(b)
	return hasil

func _jarak_ke_kotak(titik: Vector2, pusat: Vector2, separuh: Vector2) -> float:
	var dx: float = maxf(absf(titik.x - pusat.x) - separuh.x, 0.0)
	var dy: float = maxf(absf(titik.y - pusat.y) - separuh.y, 0.0)
	return sqrt(dx * dx + dy * dy)

func _tindih_objek_pejal(pos: Vector2, node_dikecuali: Array = []) -> bool:
	var ruang: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	if ruang != null:
		var q := PhysicsShapeQueryParameters2D.new()
		var bentuk := CircleShape2D.new()
		bentuk.radius = JEJARI_BEG - 0.2
		q.shape = bentuk
		q.transform = Transform2D(0.0, pos)
		q.collision_mask = 1 | 2 | 8 | 16 | 128
		q.collide_with_bodies = true
		q.collide_with_areas = false
		var kecuali_rid: Array[RID] = []
		for n in node_dikecuali:
			if n is CollisionObject2D:
				kecuali_rid.append((n as CollisionObject2D).get_rid())
		q.exclude = kecuali_rid
		if not ruang.intersect_shape(q, 1).is_empty():
			return true
	return false

func _tindih_entiti(pos: Vector2, kecuali_beg = null) -> bool:
	for p in get_tree().get_nodes_in_group("Player"):
		if is_instance_valid(p) and p is Node2D and not p.is_queued_for_deletion():
			if (p as Node2D).global_position.distance_to(pos) < 17.9:
				return true
	for s in get_tree().get_nodes_in_group("Spaceship"):
		if is_instance_valid(s) and s is Node2D and not s.is_queued_for_deletion():
			if (s as Node2D).global_position.distance_to(pos) < 16.0 + 9.9:
				return true
	for b in get_tree().get_nodes_in_group("BegBarang"):
		if b == kecuali_beg or not is_instance_valid(b) or not (b is Node2D) or b.is_queued_for_deletion():
			continue
		if (b as Node2D).global_position.distance_to(pos) < 17.9:
			return true
	for g in ["enemy", "enemy_mp", "Raider", "Lebah"]:
		for m in get_tree().get_nodes_in_group(g):
			if is_instance_valid(m) and m is Node2D and not m.is_queued_for_deletion():
				if (m as Node2D).global_position.distance_to(pos) < 19.9:
					return true
	return false

func _ambil_dari_beg(beg, id: String) -> bool:
	if beg == null or not is_instance_valid(beg):
		return false
	if not bool(beg.get("_panel").visible if beg.get("_panel") != null else false):
		beg.call("_togol_panel")
		await get_tree().process_frame
	var panel = beg.get("_panel")
	var entri = beg.call("_cari_entri", id)
	if panel == null or entri == null:
		return false
	panel.call("_pindah_satu", entri, true)
	await get_tree().process_frame
	return true

func _bersih_beg() -> void:
	for b in get_tree().get_nodes_in_group("BegBarang"):
		if is_instance_valid(b):
			b.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

# ==========================================================
# SP
# ==========================================================
func _uji_sp() -> void:
	var inv := get_node("/root/InventoryManager")
	# 1) Player Inventory drop di lantai padat: gelang pertama (radius 20)
	#    disekat semua, jadi beg mesti cari radius lebih jauh dan tidak tindih.
	var pos_p: Vector2 = Vector2(2000.0, 2000.0)
	var pemain := _pemain(pos_p)
	_set_inv([_steel(3), _silica(1)])
	var penghalang: Array = []
	for i in 16:
		var sudut: float = TAU * float(i) / 16.0
		penghalang.append(_kotak_badan(pos_p + Vector2(cos(sudut), sin(sudut)) * 20.0,
			Vector2(12.0, 12.0), 3))
	# Perabot, batu dan entiti lain di sekeliling tapak padat.
	var storage_dekat = STORAGE_SCENE.instantiate()
	add_child(storage_dekat)
	storage_dekat.global_position = pos_p + Vector2(0.0, -80.0)
	var batu := _kotak_badan(pos_p + Vector2(-80.0, 0.0), Vector2(30.0, 30.0), 8)
	var gerbang: Area2D = null
	var ui = PLAYER_INV.new()
	add_child(ui)
	await get_tree().process_frame
	ui.call("show_inventory")
	await get_tree().process_frame
	await _tunggu(60)
	var panel_p = ui.get("_panel")
	panel_p.call("segarkan")
	await get_tree().process_frame
	await _pilih_dan_drop(panel_p, "item_0009")
	await get_tree().process_frame
	var beg = _beg_di(pos_p, 130.0)[0] if _beg_di(pos_p, 130.0).size() > 0 else null
	var j: float = (beg as Node2D).global_position.distance_to(pos_p) if beg != null else -1.0
	_semak(beg != null and j >= 18.0 and j > 30.0,
		"SP1: drop Player Inventory cari radius lebih jauh, bukan bawah player (jarak %.1f)" % j)
	_semak(beg != null and not _tindih_objek_pejal((beg as Node2D).global_position, [beg])
		and not _tindih_entiti((beg as Node2D).global_position, beg),
		"SP2: beg tidak bertindih dinding/perabot/batu/pemain/kapal/musuh/beg lain")
	var sebelum := _inv_count("item_0009")
	await _ambil_dari_beg(beg, "item_0009")
	_semak(_inv_count("item_0009") == sebelum + 1,
		"SP3: beg yang dijana masih boleh diambil (Steel +1)")
	ui.queue_free()
	for n in penghalang:
		n.queue_free()
	storage_dekat.queue_free()
	batu.queue_free()
	if gerbang != null:
		gerbang.queue_free()
	pemain.queue_free()
	await get_tree().process_frame
	await _bersih_beg()

	# 2) Drop dari inventory Storage: beg di tepi storage, tidak tindih storage.
	var pos_st: Vector2 = Vector2(4000.0, 4000.0)
	var pemain2 := _pemain(pos_st + Vector2(0.0, 35.0))
	var storage = STORAGE_SCENE.instantiate()
	add_child(storage)
	storage.global_position = pos_st
	storage.set("simpanan", _typed([_steel(3), _silica(2)]))
	_set_inv([])
	await get_tree().process_frame
	await _tunggu(50)
	storage.call("_kemas_kini_senarai")
	await get_tree().process_frame
	var butang_drop = storage.get("butang_drop")
	var grid_st = storage.get("grid_simpanan")
	var slot_st = _slot_grid(grid_st, "item_0003")
	assert(slot_st != null)
	storage.set("_slot_ditekan", slot_st)
	storage.set("_seret_aktif", false)
	storage.set("_slot_tap_terakhir", null)
	storage.set("_masa_tap_terakhir", 0.0)
	storage.call("_selesai_tekan", Vector2.ZERO)
	await get_tree().process_frame
	butang_drop.pressed.emit()
	await get_tree().process_frame
	var beg_st = _beg_terdekat(pos_st, 100.0)
	var pos_beg_st: Vector2 = (beg_st as Node2D).global_position if beg_st != null else Vector2.ZERO
	_semak(beg_st != null and pos_beg_st.distance_to(pos_st) >= 18.0
		and pos_beg_st.distance_to(pos_st) <= 80.0
		and _jarak_ke_kotak(pos_beg_st, pos_st, Vector2(15.0, 15.0)) >= JEJARI_BEG - 0.05,
		"SP4: drop Storage di tempat kosong berdekatan, tidak bertindih storage (jarak %.1f)" % pos_beg_st.distance_to(pos_st))
	_semak(beg_st != null and not _tindih_objek_pejal(pos_beg_st, [beg_st])
		and not _tindih_entiti(pos_beg_st, beg_st),
		"SP5: beg Storage tidak bertindih perabot/pemain/beg lain")
	var sebelum_st := _inv_count("item_0003")
	await _ambil_dari_beg(beg_st, "item_0003")
	_semak(_inv_count("item_0003") == sebelum_st + 1,
		"SP6: beg drop Storage masih boleh diambil (Silica +1)")
	storage.queue_free()
	pemain2.queue_free()
	await get_tree().process_frame
	await _bersih_beg()

	# 3) Ruang langsung tiada: fallback tepat bawah player.
	var pos_penuh: Vector2 = Vector2(7000.0, 7000.0)
	var pemain3 := _pemain(pos_penuh)
	_set_inv([_steel(1)])
	var dinding: Array = []
	# Empat blok tebal membentuk ruang tertutup kecil di sekeliling player;
	# semua calon sehingga radius maksimum berada dalam blok pejal.
	dinding.append(_kotak_badan(pos_penuh + Vector2(0.0, -354.0), Vector2(1400.0, 692.0), 2))
	dinding.append(_kotak_badan(pos_penuh + Vector2(0.0, 354.0), Vector2(1400.0, 692.0), 2))
	dinding.append(_kotak_badan(pos_penuh + Vector2(-354.0, 0.0), Vector2(692.0, 16.0), 2))
	dinding.append(_kotak_badan(pos_penuh + Vector2(354.0, 0.0), Vector2(692.0, 16.0), 2))
	var ui3 = PLAYER_INV.new()
	add_child(ui3)
	await get_tree().process_frame
	ui3.call("show_inventory")
	await get_tree().process_frame
	await _tunggu(60)
	var panel3 = ui3.get("_panel")
	panel3.call("segarkan")
	await get_tree().process_frame
	await _pilih_dan_drop(panel3, "item_0009")
	await get_tree().process_frame
	var beg3 = _beg_terdekat(pos_penuh, 20.0)
	_semak(beg3 != null and (beg3 as Node2D).global_position.distance_to(pos_penuh) <= 0.01,
		"SP7: tiada ruang langsung -> beg fallback tepat bawah player")
	var sebelum3 := _inv_count("item_0009")
	await _ambil_dari_beg(beg3, "item_0009")
	_semak(_inv_count("item_0009") == sebelum3 + 1,
		"SP8: beg fallback bawah player masih boleh diambil")
	ui3.queue_free()
	for n in dinding:
		n.queue_free()
	pemain3.queue_free()
	await get_tree().process_frame
	await _bersih_beg()

	# 4) Pemain mati: beg di coordinate tepat lokasi mati.
	var pos_mati: Vector2 = Vector2(9000.0, 9000.0)
	var pemain_mati := _pemain(pos_mati)
	_set_inv([_steel(2), _silica(1)])
	await get_tree().process_frame
	var hp := HEALTH_SCRIPT.new()
	hp.name = "HealthComponent"
	pemain_mati.add_child(hp)
	await get_tree().process_frame
	inv.set("_memulihkan", false)
	hp.call("play_player_death_sequence")
	await _tunggu(80)
	var beg_mati = _beg_terdekat(pos_mati, 40.0)
	_semak(beg_mati != null and (beg_mati as Node2D).global_position.distance_to(pos_mati) <= 0.01
		and _jumlah(beg_mati.get("simpanan"), "item_0009") == 2,
		"SP9: pemain mati -> beg tepat di coordinate lokasi mati")
	await _tunggu(650)
	if beg_mati != null and is_instance_valid(beg_mati):
		beg_mati.queue_free()
	pemain_mati.queue_free()
	await get_tree().process_frame
	await _bersih_beg()

	# 5) Kapal musnah: beg di coordinate tepat lokasi kapal.
	var pos_kapal: Vector2 = Vector2(11000.0, 9000.0)
	var kapal = SHIP_SCENE.instantiate()
	add_child(kapal)
	kapal.global_position = pos_kapal
	await get_tree().process_frame
	kapal.set_physics_process(false)
	kapal.set_process(false)
	kapal.set("simpanan", _typed([_steel(2)]))
	kapal.set("_rosak", true)
	kapal.set("hp", 0.0)
	await get_tree().process_frame
	kapal.call("_selesai_scrap")
	await get_tree().process_frame
	var beg_kapal = _beg_terdekat(pos_kapal, 40.0)
	_semak(beg_kapal != null and (beg_kapal as Node2D).global_position.distance_to(pos_kapal) <= 0.01
		and _jumlah(beg_kapal.get("simpanan"), "item_0009") == 2,
		"SP10: kapal musnah -> beg tepat di coordinate lokasi kapal")
	if beg_kapal != null and is_instance_valid(beg_kapal):
		beg_kapal.queue_free()
	await get_tree().process_frame
	await _bersih_beg()

	# 6) Perabot musnah: beg di coordinate tepat lokasi perabot.
	var pos_perabot: Vector2 = Vector2(13000.0, 9000.0)
	var pemain4 := _pemain(pos_perabot + Vector2(0.0, 25.0))
	var storage_musnah = STORAGE_SCENE.instantiate()
	add_child(storage_musnah)
	storage_musnah.global_position = pos_perabot
	storage_musnah.set("simpanan", _typed([_steel(2), _silica(1)]))
	_set_inv([])
	await get_tree().process_frame
	storage_musnah.call("_roboh_sekarang")
	await get_tree().process_frame
	var beg_perabot = _beg_terdekat(pos_perabot, 40.0)
	_semak(beg_perabot != null and (beg_perabot as Node2D).global_position.distance_to(pos_perabot) <= 0.01
		and _jumlah(beg_perabot.get("simpanan"), "item_0009") == 2,
		"SP11: perabot musnah -> beg tepat di coordinate lokasi perabot")
	if beg_perabot != null and is_instance_valid(beg_perabot):
		beg_perabot.queue_free()
	pemain4.queue_free()
	await get_tree().process_frame
	await _bersih_beg()

# ==========================================================
# MP (WebSocket ke server ujian)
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
		elif jenis == "kapal":
			_kapal_n += 1
		elif jenis == "kesan" and str(d.get("kesan", "")) == "storage_state":
			_storage_state = d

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

func _beg_dengan_item(id_item: String) -> Dictionary:
	for b in _senarai_beg():
		if typeof(b) == TYPE_DICTIONARY and _jumlah(b.get("simpanan", []), id_item) > 0:
			return b
	return {}

func _pos_beg(b: Dictionary) -> Vector2:
	return Vector2(float(b.get("x", 0.0)), float(b.get("y", 0.0)))

func _senarai_inv() -> Array:
	var d = _simpan.get("inventori", {})
	if typeof(d) != TYPE_DICTIONARY:
		return []
	var s = d.get("items", [])
	return s if typeof(s) == TYPE_ARRAY else []

func _sambung(email: String) -> String:
	_ws = WebSocketPeer.new()
	_ws.connect_to_url(URL)
	var akhir := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < akhir and _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		_proses_ws()
		await get_tree().process_frame
	if _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return ""
	_ws.send_text(JSON.stringify({"type": "join", "email": email, "name": "BegDrop"}))
	if not await _tunggu_mp(6000, func(): return _init):
		return ""
	return str((_simpan["init"] as Dictionary).get("id", ""))

func _uji_mp() -> void:
	var id := await _sambung("begdrop@shootingstar.test")
	_semak(id != "", "MP0: klien bersambung ke server ujian")
	if id == "":
		return
	await _pump(200)
	var pos_p: Vector2 = Vector2(160.0, 250.0)
	_hantar({"type": "pos", "x": pos_p.x, "y": pos_p.y})
	await _pump(200)
	# 1) Drop dari Player Inventory di kawasan base padat (storage + kapal dekat).
	var n_beg := _beg_n
	var n_inv := _inv_n
	_hantar({"type": "inventori_drop", "sumber": "pemain", "id": "item_0009", "jumlah": 1})
	var dapat := await _tunggu_mp(3000, func(): return _beg_n > n_beg and _inv_n > n_inv)
	await _pump(100)
	var b := _beg_dengan_item("item_0009")
	var pos_b := _pos_beg(b)
	_semak(dapat and not b.is_empty() and pos_b.distance_to(pos_p) >= 18.0
		and pos_b.distance_to(pos_p) <= 120.0,
		"MP1: drop Player Inventory dari server di tepi player (jarak %.1f)" % pos_b.distance_to(pos_p))
	_semak(not b.is_empty() and _jarak_ke_kotak(pos_b, Vector2(160.0, 250.0), Vector2(15.0, 15.0)) >= JEJARI_BEG - 0.05
		and pos_b.distance_to(Vector2(140.0, 250.0)) >= 16.0 + JEJARI_BEG - 0.05,
		"MP2: beg server tidak bertindih storage atau kapal berdekatan")
	if not b.is_empty():
		var id_b := int(b.get("id", 0))
		var inv_st := _jumlah(_senarai_inv(), "item_0009")
		_inv_n = 0
		_hantar({"type": "beg_ambil", "beg": id_b, "id": "item_0009", "jumlah": 1})
		var ambil := await _tunggu_mp(3000, func(): return _inv_n > 0 \
			and _jumlah(_senarai_inv(), "item_0009") == inv_st + 1)
		_semak(ambil, "MP3: beg Player Inventory MP masih boleh diambil")
	# 2) Drop dari Storage: beg di tepi storage, tidak tindih storage.
	n_beg = _beg_n
	_hantar({"type": "inventori_drop", "sumber": "storan", "x": 160.0, "y": 250.0,
		"id": "item_0003", "jumlah": 1})
	var drop_st := await _tunggu_mp(3000, func(): return not _beg_dengan_item("item_0003").is_empty())
	await _pump(100)
	var b_st := _beg_dengan_item("item_0003")
	var pos_bst := _pos_beg(b_st)
	_semak(drop_st and pos_bst.distance_to(pos_p) >= 18.0
		and pos_bst.distance_to(Vector2(160.0, 250.0)) <= 120.0
		and _jarak_ke_kotak(pos_bst, Vector2(160.0, 250.0), Vector2(15.0, 15.0)) >= JEJARI_BEG - 0.05,
		"MP4: drop Storage dari server di tempat kosong tepi storage, tidak bertindih (jarak %.1f)" % pos_bst.distance_to(Vector2(160.0, 250.0)))
	if not b_st.is_empty():
		var id_bst := int(b_st.get("id", 0))
		var inv_si := _jumlah(_senarai_inv(), "item_0003")
		_inv_n = 0
		_hantar({"type": "beg_ambil", "beg": id_bst, "id": "item_0003", "jumlah": 1})
		var ambil_st := await _tunggu_mp(3000, func(): return _inv_n > 0 \
			and _jumlah(_senarai_inv(), "item_0003") == inv_si + 1)
		_semak(ambil_st, "MP5: beg drop Storage MP masih boleh diambil")
	# 3) Perabot musnah (storage) -> beg tepat di coordinate storage.
	var ids_sebelum: Array = []
	for x in _senarai_beg():
		ids_sebelum.append(int(x.get("id", 0)))
	_hantar({"type": "storage_demolish", "x": 160.0, "y": 250.0})
	var musnah_st := await _tunggu_mp(3000, func():
		for x in _senarai_beg():
			if not ids_sebelum.has(int(x.get("id", 0))):
				return true
		return false)
	var baru := {}
	for x in _senarai_beg():
		if not ids_sebelum.has(int(x.get("id", 0))):
			baru = x
			break
	_semak(musnah_st and not baru.is_empty() and _pos_beg(baru).distance_to(Vector2(160.0, 250.0)) <= 0.01,
		"MP6: perabot musnah -> beg tepat di coordinate lokasi perabot")
	# 4) Pemain mati -> beg tepat di coordinate mati.
	var pos_mati: Vector2 = Vector2(420.0, 250.0)
	_hantar({"type": "pos", "x": pos_mati.x, "y": pos_mati.y})
	await _pump(200)
	ids_sebelum.clear()
	for x in _senarai_beg():
		ids_sebelum.append(int(x.get("id", 0)))
	var n_inv_mati := _inv_n
	_hantar({"type": "vital_gerak", "aksi": "kerosakan", "jumlah": 100.0})
	var mati := await _tunggu_mp(3000, func():
		for x in _senarai_beg():
			if not ids_sebelum.has(int(x.get("id", 0))):
				return true
		return false)
	await _pump(80)
	var baru_mati := {}
	for x in _senarai_beg():
		if not ids_sebelum.has(int(x.get("id", 0))):
			baru_mati = x
			break
	_semak(mati and not baru_mati.is_empty()
		and _pos_beg(baru_mati).distance_to(pos_mati) <= 0.01,
		"MP7: pemain mati -> beg tepat di coordinate lokasi mati")
	# 5) Kapal musnah (scrap) -> beg tepat di coordinate kapal.
	var pos_kapal: Vector2 = Vector2(500.0, 250.0)
	_hantar({"type": "pos", "x": 473.0, "y": 250.0})
	await _pump(200)
	ids_sebelum.clear()
	for x in _senarai_beg():
		ids_sebelum.append(int(x.get("id", 0)))
	_hantar({"type": "kapal_scrap", "kapal": 3})
	var kapal_musnah := await _tunggu_mp(5000, func():
		if not _kapal_id(3).is_empty():
			return false
		for x in _senarai_beg():
			if not ids_sebelum.has(int(x.get("id", 0))):
				return true
		return false)
	await _pump(100)
	var baru_kapal := {}
	for x in _senarai_beg():
		if not ids_sebelum.has(int(x.get("id", 0))):
			baru_kapal = x
			break
	_semak(kapal_musnah and not baru_kapal.is_empty()
		and _pos_beg(baru_kapal).distance_to(pos_kapal) <= 0.01
		and _jumlah(baru_kapal.get("simpanan", []), "item_0009") == 2,
		"MP8: kapal musnah -> beg tepat di coordinate lokasi kapal")
	if not baru_kapal.is_empty():
		var id_bk := int(baru_kapal.get("id", 0))
		var inv_k := _jumlah(_senarai_inv(), "item_0009")
		_inv_n = 0
		_hantar({"type": "beg_ambil", "beg": id_bk, "id": "item_0009", "jumlah": 1})
		var ambil_k := await _tunggu_mp(3000, func(): return _inv_n > 0 \
			and _jumlah(_senarai_inv(), "item_0009") == inv_k + 1)
		_semak(ambil_k, "MP9: beg kapal musnah masih boleh diambil")

func _kapal_id(id: int) -> Dictionary:
	var d = _simpan.get("kapal", {})
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("kapal", null)) != TYPE_ARRAY:
		return {}
	for k in d["kapal"]:
		if typeof(k) == TYPE_DICTIONARY and int(k.get("id", 0)) == id:
			return k
	return {}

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
