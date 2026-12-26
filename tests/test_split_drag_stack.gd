extends Node2D

## Ujian headless Split Half kemudian drag stack ke inventori lain (SP & MP):
## - Player <-> Ship, Player <-> Bag, Player <-> Storage.
## - Stack hasil Split Half (genap 5+5, ganjil 5+4) dibawa dengan kuantiti
##   stack yang dipilih sahaja; baki separuh kekal di sumber.
## - Item bukan hasil split kekal tingkah laku lama (ujian regresi berasingan).
## - MP: panel klien -> server sebenar -> sync semula ke klien & fail server.
## Jalankan: --mod=sp (default) atau -- --mod=mp

const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const STORAGE_SCENE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const SUSUN := preload("res://scene/Inventory/InventoriSusun.gd")
const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")

const ID_STEEL := "item_0009"
const ID_SILICA := "item_0003"
const ID_ORE := "item_0001"
const ID_ICE := "item_0002"
const IKON_STEEL := "res://scene/Item/0009Steel/Image_steel.png"
const IKON_SILICA := "res://scene/Item/0003RawSilica/Image_495.png"
const IKON_ORE := "res://scene/Item/0001BasicIronOre/Image_959.png"
const IKON_ICE := "res://scene/Item/0002MeteoriteIce/Image_393.png"

const DATA_DIR := "/tmp/ss_split_drag_mp_test"
const PORT := 8907
const PORT_ENET := 8906
const EMAIL := "split.drag@shootingstar.test"
const POS_KAPAL := Vector2(141.0, 180.0)
const POS_STOR := Vector2(205.0, 180.0)
const POS_BEG := Vector2(175.0, 205.0)
const POS_PEMAIN := Vector2(175.0, 200.0)

class KapalPalsu extends Node2D:
	var simpanan: Array[Dictionary] = []
	var nama_kapal: String = "Ship"
	func boleh_simpan(_id: String) -> bool: return true
	func bilangan_simpanan(id: String) -> int:
		var n := 0
		for e in simpanan:
			if str(e.get("id", "")) == id:
				n += int(e.get("kuantiti", 0))
		return n
	func tambah_simpanan(data: Dictionary, banyak: int = 1) -> int:
		var id_item := str(data.get("id", ""))
		if not SUSUN.boleh_stack(id_item):
			for _i in banyak:
				simpanan.append({"id": id_item, "nama": str(data.get("nama", "Item")),
					"ikon": data.get("ikon"), "ikon_path": str(data.get("ikon_path", "")),
					"scene_path": str(data.get("scene_path", "")), "kuantiti": 1})
			return banyak
		for e in simpanan:
			if str(e.get("id", "")) == id_item:
				e["kuantiti"] = int(e.get("kuantiti", 0)) + banyak
				return banyak
		simpanan.append({"id": id_item, "nama": str(data.get("nama", "Item")),
			"ikon": data.get("ikon"), "ikon_path": str(data.get("ikon_path", "")),
			"scene_path": str(data.get("scene_path", "")), "kuantiti": banyak})
		return banyak
	func tolak_simpanan(id: String, banyak: int) -> int:
		var diambil := 0
		var baki := banyak
		for i in range(simpanan.size() - 1, -1, -1):
			if baki <= 0:
				break
			var e: Dictionary = simpanan[i]
			if str(e.get("id", "")) != id:
				continue
			var ada := int(e.get("kuantiti", 0))
			var ambil := mini(ada, baki)
			if ambil <= 0:
				continue
			e["kuantiti"] = ada - ambil
			baki -= ambil
			diambil += ambil
			if int(e.get("kuantiti", 0)) <= 0:
				simpanan.remove_at(i)
		return diambil

var MODE := "sp"
var URL := "ws://127.0.0.1:%d" % PORT
var lulus: bool = true
var _pid: int = -1
var _init := false
var _level: Node = null

func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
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

func _tunggu_syarat(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())

func _laluan_ikon(id: String) -> String:
	match id:
		ID_STEEL: return IKON_STEEL
		ID_SILICA: return IKON_SILICA
		ID_ORE: return IKON_ORE
		ID_ICE: return IKON_ICE
	return IKON_STEEL

func _nama(id: String) -> String:
	match id:
		ID_STEEL: return "Steel"
		ID_SILICA: return "Raw Silica"
		ID_ORE: return "Basic Iron Ore"
		ID_ICE: return "Meteorite Ice"
	return "Item"

func _item(id: String, qty: int = 1) -> Dictionary:
	var ip := _laluan_ikon(id)
	var tex: Texture2D = load(ip) as Texture2D if ResourceLoader.exists(ip) else null
	return {"id": id, "nama": _nama(id), "ikon": tex, "ikon_path": ip,
		"scene_path": "", "kuantiti": qty}

func _entri_data(id: String, qty: int) -> Dictionary:
	return {"id": id, "nama": _nama(id), "ikon_path": _laluan_ikon(id),
		"scene_path": "", "kuantiti": qty}

func _typed(senarai: Array) -> Array[Dictionary]:
	var hasil: Array[Dictionary] = []
	for e in senarai:
		hasil.append(e)
	return hasil

func _set_inv(senarai: Array) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)

func _senarai_inv() -> Array:
	var inv := get_node("/root/InventoryManager")
	var s = inv.get("senarai_barang")
	return s if typeof(s) == TYPE_ARRAY else []

func _entri_id(senarai, id: String):
	if typeof(senarai) != TYPE_ARRAY:
		return null
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			return e
	return null

func _kuantiti_entri(senarai, id: String) -> Array:
	var hasil: Array = []
	if typeof(senarai) != TYPE_ARRAY:
		return hasil
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			hasil.append(int(e.get("kuantiti", 0)))
	return hasil

func _slot_q(grid: GridContainer) -> Array:
	var hasil: Array = []
	if grid == null or not is_instance_valid(grid):
		return hasil
	for s in grid.get_children():
		var d = s.get("data")
		if typeof(d) == TYPE_DICTIONARY and not (d as Dictionary).is_empty():
			hasil.append("%s:%d" % [str(d.get("id", "")), int(d.get("kuantiti", 0))])
	return hasil

func _cari_slot(grid: GridContainer, id_item: String, qty: int = -1):
	if grid == null or not is_instance_valid(grid):
		return null
	for s in grid.get_children():
		var d = s.get("data")
		if typeof(d) == TYPE_DICTIONARY and not (d as Dictionary).is_empty() \
				and str(d.get("id", "")) == id_item \
				and (qty < 0 or int(d.get("kuantiti", 0)) == qty):
			return s
	return null

func _cari_slot_kosong(grid: GridContainer):
	if grid == null or not is_instance_valid(grid):
		return null
	for s in grid.get_children():
		if not (s is Control) or not s.visible:
			continue
		var d = s.get("data")
		if typeof(d) == TYPE_DICTIONARY and (d as Dictionary).is_empty():
			return s
	return null

func _lepas_seret_kosong(panel, grid_src: GridContainer, id_src: String, qty_src: int,
		grid_tgt: GridContainer) -> bool:
	var src = _cari_slot(grid_src, id_src, qty_src)
	var tgt = _cari_slot_kosong(grid_tgt)
	if src == null or tgt == null:
		print("[DEBUG] slot tidak jumpa: src=%s tgt=%s" % [str(src != null), str(tgt != null)])
		return false
	var paksa: Vector2 = (tgt as Control).get_global_rect().get_center()
	panel.call("_lepas_seret_slot", src, paksa, true)
	return true

func _tekan_belah(panel, data: Variant, dari_atas: bool) -> void:
	if data == null:
		return
	panel.call("_papar_keterangan", data, dari_atas)
	await get_tree().process_frame
	panel.butang_belah.pressed.emit()
	await get_tree().process_frame

# ==========================================================
# SP: SEMUA INVENTORI
# ==========================================================
func _uji_sp() -> void:
	# ---------- Ship panel: Player <-> Ship ----------
	var kapal := KapalPalsu.new()
	add_child(kapal)
	var ship = SHIP_PANEL.new()
	add_child(ship)
	ship.sediakan(kapal, "kapal")
	ship.visible = true
	await _tunggu(100)

	# Player genap 10 -> 5+5; drag satu separuh ke Ship: hanya 5 berpindah.
	_set_inv([_item(ID_STEEL, 10)])
	kapal.simpanan = _typed([])
	ship.segarkan()
	await _tunggu(80)
	await _tekan_belah(ship, _entri_id(_senarai_inv(), ID_STEEL), false)
	_semak(_kuantiti_entri(_senarai_inv(), ID_STEEL) == [5, 5],
		"SP SHIP: Player 10 -> 5+5")
	_semak(_lepas_seret_kosong(ship, ship.grid_beg, ID_STEEL, 5, ship.grid_kapal),
		"SP SHIP: cari slot Player->Ship")
	await _tunggu(80)
	_semak(_kuantiti_entri(_senarai_inv(), ID_STEEL) == [5]
			and _kuantiti_entri(kapal.simpanan, ID_STEEL) == [5],
		"SP SHIP: Player->Ship pindah 5 sahaja; baki 5 kekal (%s / %s)"
		% [str(_kuantiti_entri(_senarai_inv(), ID_STEEL)),
			str(_kuantiti_entri(kapal.simpanan, ID_STEEL))])
	_semak(_slot_q(ship.grid_beg) == ["%s:5" % ID_STEEL]
			and _slot_q(ship.grid_kapal) == ["%s:5" % ID_STEEL],
		"SP SHIP: grid papar 5 + 5 (%s / %s)"
		% [str(_slot_q(ship.grid_beg)), str(_slot_q(ship.grid_kapal))])

	# Player ganjil 9 -> 5+4; drag stack kecil 4: baki 5 tepat.
	_set_inv([_item(ID_SILICA, 9)])
	kapal.simpanan = _typed([])
	ship.segarkan()
	await _tunggu(80)
	await _tekan_belah(ship, _entri_id(_senarai_inv(), ID_SILICA), false)
	_semak(_kuantiti_entri(_senarai_inv(), ID_SILICA) == [5, 4],
		"SP SHIP: Player 9 -> 5+4")
	_semak(_lepas_seret_kosong(ship, ship.grid_beg, ID_SILICA, 4, ship.grid_kapal),
		"SP SHIP: cari slot stack 4 Player->Ship")
	await _tunggu(80)
	_semak(_kuantiti_entri(_senarai_inv(), ID_SILICA) == [5]
			and _kuantiti_entri(kapal.simpanan, ID_SILICA) == [4],
		"SP SHIP: stack 4 digerak; baki 5 kekal (%s / %s)"
		% [str(_kuantiti_entri(_senarai_inv(), ID_SILICA)),
			str(_kuantiti_entri(kapal.simpanan, ID_SILICA))])

	# Ship ganjil 9 -> 5+4; drag stack kecil 4 ke Player.
	_set_inv([])
	kapal.simpanan = _typed([_item(ID_ICE, 9)])
	ship.segarkan()
	await _tunggu(80)
	await _tekan_belah(ship, _entri_id(kapal.simpanan, ID_ICE), true)
	_semak(_kuantiti_entri(kapal.simpanan, ID_ICE) == [5, 4],
		"SP SHIP: Ship 9 -> 5+4")
	_semak(_lepas_seret_kosong(ship, ship.grid_kapal, ID_ICE, 4, ship.grid_beg),
		"SP SHIP: cari slot stack 4 Ship->Player")
	await _tunggu(80)
	_semak(_kuantiti_entri(kapal.simpanan, ID_ICE) == [5]
			and _kuantiti_entri(_senarai_inv(), ID_ICE) == [4],
		"SP SHIP: Ship->Player pindah 4; baki 5 kekal (%s / %s)"
		% [str(_kuantiti_entri(kapal.simpanan, ID_ICE)),
			str(_kuantiti_entri(_senarai_inv(), ID_ICE))])
	ship.queue_free()
	kapal.queue_free()
	await _tunggu(60)

	# ---------- Bag panel: Player <-> Bag ----------
	var beg := KapalPalsu.new()
	add_child(beg)
	var bag = SHIP_PANEL.new()
	add_child(bag)
	bag.sediakan(beg, "beg")
	bag.visible = true
	await _tunggu(100)

	_set_inv([_item(ID_STEEL, 10)])
	beg.simpanan = _typed([_item(ID_ORE, 9)])
	bag.segarkan()
	await _tunggu(80)
	# Bag ganjil 9 -> 5+4; drag stack 4 ke Player.
	await _tekan_belah(bag, _entri_id(beg.simpanan, ID_ORE), true)
	_semak(_kuantiti_entri(beg.simpanan, ID_ORE) == [5, 4],
		"SP BAG: Bag 9 -> 5+4")
	_semak(_lepas_seret_kosong(bag, bag.grid_kapal, ID_ORE, 4, bag.grid_beg),
		"SP BAG: cari slot stack 4 Bag->Player")
	await _tunggu(80)
	_semak(_kuantiti_entri(beg.simpanan, ID_ORE) == [5]
			and _kuantiti_entri(_senarai_inv(), ID_ORE) == [4],
		"SP BAG: Bag->Player pindah 4; baki 5 kekal (%s / %s)"
		% [str(_kuantiti_entri(beg.simpanan, ID_ORE)),
			str(_kuantiti_entri(_senarai_inv(), ID_ORE))])
	# Player genap 10 -> 5+5; drag separuh ke Bag.
	await _tekan_belah(bag, _entri_id(_senarai_inv(), ID_STEEL), false)
	_semak(_kuantiti_entri(_senarai_inv(), ID_STEEL) == [5, 5],
		"SP BAG: Player 10 -> 5+5")
	_semak(_lepas_seret_kosong(bag, bag.grid_beg, ID_STEEL, 5, bag.grid_kapal),
		"SP BAG: cari slot Player->Bag")
	await _tunggu(80)
	_semak(_kuantiti_entri(_senarai_inv(), ID_STEEL) == [5]
			and _kuantiti_entri(beg.simpanan, ID_STEEL) == [5],
		"SP BAG: Player->Bag pindah 5 sahaja; baki 5 kekal (%s / %s)"
		% [str(_kuantiti_entri(_senarai_inv(), ID_STEEL)),
			str(_kuantiti_entri(beg.simpanan, ID_STEEL))])
	bag.queue_free()
	beg.queue_free()
	await _tunggu(60)

	# ---------- Storage panel: Player <-> Storage ----------
	var storage = STORAGE_SCENE.instantiate()
	add_child(storage)
	await _tunggu(100)
	storage.menu_ui.show()
	await _tunggu(80)
	_set_inv([_item(ID_STEEL, 10)])
	storage.simpanan = _typed([_item(ID_SILICA, 9)])
	storage.call("_kemas_kini_senarai")
	await _tunggu(80)
	# Storage ganjil 9 -> 5+4; drag stack 4 ke Player.
	await _tekan_belah(storage, _entri_id(storage.simpanan, ID_SILICA), true)
	_semak(_kuantiti_entri(storage.simpanan, ID_SILICA) == [5, 4],
		"SP STORAGE: Storage 9 -> 5+4")
	_semak(_lepas_seret_kosong(storage, storage.grid_simpanan, ID_SILICA, 4, storage.grid_beg),
		"SP STORAGE: cari slot stack 4 Storage->Player")
	await _tunggu(80)
	_semak(_kuantiti_entri(storage.simpanan, ID_SILICA) == [5]
			and _kuantiti_entri(_senarai_inv(), ID_SILICA) == [4],
		"SP STORAGE: Storage->Player pindah 4; baki 5 kekal (%s / %s)"
		% [str(_kuantiti_entri(storage.simpanan, ID_SILICA)),
			str(_kuantiti_entri(_senarai_inv(), ID_SILICA))])
	# Player genap 10 -> 5+5; drag separuh ke Storage.
	await _tekan_belah(storage, _entri_id(_senarai_inv(), ID_STEEL), false)
	_semak(_kuantiti_entri(_senarai_inv(), ID_STEEL) == [5, 5],
		"SP STORAGE: Player 10 -> 5+5")
	_semak(_lepas_seret_kosong(storage, storage.grid_beg, ID_STEEL, 5, storage.grid_simpanan),
		"SP STORAGE: cari slot Player->Storage")
	await _tunggu(80)
	_semak(_kuantiti_entri(_senarai_inv(), ID_STEEL) == [5]
			and _kuantiti_entri(storage.simpanan, ID_STEEL) == [5],
		"SP STORAGE: Player->Storage pindah 5 sahaja; baki 5 kekal (%s / %s)"
		% [str(_kuantiti_entri(_senarai_inv(), ID_STEEL)),
			str(_kuantiti_entri(storage.simpanan, ID_STEEL))])
	storage.queue_free()
	await _tunggu(60)

# ==========================================================
# MP: KLIEN + SERVER SEBENAR
# ==========================================================
func _dir_data() -> String:
	return DATA_DIR + "/godot/app_userdata/ShootingStar"

func _baca_json(nama: String):
	var f := FileAccess.open(_dir_data() + "/" + nama, FileAccess.READ)
	if f == null:
		return null
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	return data

func _qty_json(senarai, id: String) -> Array:
	var hasil: Array = []
	if typeof(senarai) != TYPE_ARRAY:
		return hasil
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			hasil.append(int(e.get("kuantiti", 0)))
	return hasil

func _tulis_json(nama: String, data) -> void:
	var dir := _dir_data()
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir + "/" + nama, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()

func _tulis_fixture_mp() -> void:
	_tulis_json("pemain_lokasi.json", {})
	_tulis_json("pemain_vital.json", {})
	_tulis_json("pemain_inventori.json", {EMAIL: [_entri_data(ID_STEEL, 10)]})
	_tulis_json("kapal_server.json", {
		"id_seterusnya": 2,
		"kapal": {"1": {
			"id": 1, "jenis": "kapal_kecil", "nama": "UjiSplitDrag", "pemilik": EMAIL,
			"x": POS_KAPAL.x, "y": POS_KAPAL.y, "rot": 0.0,
			"hp": 50.0, "hp_maks": 50.0, "tenaga": 100.0, "tenaga_maks": 100.0,
			"rosak": false, "railgun_aktif": false, "alat_aktif": false,
			"penunggang": 0, "upgrade": {},
			"simpanan": [_entri_data(ID_ICE, 9)],
		}},
	})
	_tulis_json("storage_state.json", [{
		"x": POS_STOR.x, "y": POS_STOR.y, "hp": 2,
		"simpanan": [_entri_data(ID_SILICA, 9)],
	}])
	_tulis_json("beg_server.json", {
		"id_seterusnya": 2,
		"beg": {"1": {
			"id": 1, "x": POS_BEG.x, "y": POS_BEG.y, "baki": 600.0,
			"simpanan": [_entri_data(ID_ORE, 9)],
		}},
	})

func _mula_server() -> void:
	var exe := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://")
	_pid = OS.create_process("env", PackedStringArray([
		"XDG_DATA_HOME=" + DATA_DIR, exe, "--headless", "--path", proj,
		"res://server/server.tscn", "--", "--port=%d" % PORT,
		"--enet-port=%d" % PORT_ENET, "--seed=12345", "--grace-putus=1.0",
	]), false)

func _henti_server() -> void:
	if _pid > 0:
		OS.kill(_pid)
		_pid = -1

func _on_init(_d) -> void:
	_init = true

func _pemain_tempatan() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and is_instance_valid(p) and bool(p.get_meta("local", false)):
			return p as Node2D
	return null

func _kapal_server_id(id: int) -> Node2D:
	for k in get_tree().get_nodes_in_group("Spaceship"):
		if k is Node2D and is_instance_valid(k) and int(k.get_meta("id_server", 0)) == id:
			return k as Node2D
	return null

func _beg_server_id(id: int) -> Node2D:
	for b in get_tree().get_nodes_in_group("BegBarang"):
		if b is Node2D and is_instance_valid(b) and int(b.get_meta("id_server", 0)) == id:
			return b as Node2D
	return null

func _storage_dekat(pos: Vector2) -> Node2D:
	for s in get_tree().get_nodes_in_group("Storage"):
		if s is Node2D and is_instance_valid(s) and bool(s.get_meta("server_spawned", false)) \
				and (s as Node2D).global_position.distance_to(pos) <= 8.0:
			return s as Node2D
	return null

func _sambung_dan_muat_level() -> bool:
	if not NetworkManager.init_received.is_connected(_on_init):
		NetworkManager.init_received.connect(_on_init)
	for _cubaan in 3:
		_init = false
		NetworkManager.aktif = false
		var ralat := NetworkManager.connect_server(URL, EMAIL, "SplitDrag")
		if ralat == OK:
			var akhir := Time.get_ticks_msec() + 15000
			while Time.get_ticks_msec() < akhir and not _init:
				await get_tree().process_frame
		if _init:
			break
		NetworkManager.putuskan()
		await _tunggu(800)
	if not _init:
		return false
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	_level = LEVEL_SCENE.instantiate()
	add_child(_level)
	return await _tunggu_syarat(9000, func(): return _level != null and _level.get_node_or_null("MultiplayerWorld") != null and _pemain_tempatan() != null)

func _letak_pemain(pemain: Node2D, pos: Vector2) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	pemain.global_position = pos
	if pemain is CharacterBody2D:
		(pemain as CharacterBody2D).velocity = Vector2.ZERO
	await _tunggu(350)

func _uji_mp() -> void:
	OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	_tulis_fixture_mp()
	_mula_server()
	await _tunggu(8000)
	_semak(await _sambung_dan_muat_level(), "MP1: sambung dan muat level berjaya")
	var pemain := _pemain_tempatan()
	if pemain == null:
		return
	pemain.global_position = POS_PEMAIN
	var ok_data: bool = await _tunggu_syarat(8000, func(): return _kapal_server_id(1) != null and _beg_server_id(1) != null and _storage_dekat(POS_STOR) != null and _kuantiti_entri(_senarai_inv(), ID_STEEL) == [10])
	_semak(ok_data, "MP2: kapal, beg, storage dan inventori fixture diterima")
	if not ok_data:
		return
	await _tunggu(700)
	pemain.global_position = POS_PEMAIN
	await _tunggu(600)

	# ---------- MP SHIP: split Player->Ship dan Ship->Player ----------
	await _letak_pemain(pemain, POS_KAPAL + Vector2(0.0, 20.0))
	var kapal := _kapal_server_id(1)
	kapal.call("buka_panel_inventori")
	await _tunggu(150)
	var ship_panel = kapal.get("_panel_inventori")
	_semak(ship_panel != null and ship_panel.visible, "MP3: panel Ship Inventory terbuka")
	if ship_panel == null:
		return
	await _tekan_belah(ship_panel, _entri_id(_senarai_inv(), ID_STEEL), false)
	var ok_sp_p: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(_senarai_inv(), ID_STEEL) == [5, 5])
	_semak(ok_sp_p, "MP4: split Player steel 10 -> 5+5")
	_semak(_lepas_seret_kosong(ship_panel, ship_panel.grid_beg, ID_STEEL, 5, ship_panel.grid_kapal),
		"MP5: cari slot Player->Ship")
	var ok_ship_drag: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(_senarai_inv(), ID_STEEL) == [5] and _kuantiti_entri(kapal.get("simpanan"), ID_STEEL) == [5])
	_semak(ok_ship_drag, "MP6: Player->Ship pindah 5; baki 5 kekal (%s / %s)"
		% [str(_kuantiti_entri(_senarai_inv(), ID_STEEL)),
			str(_kuantiti_entri(kapal.get("simpanan"), ID_STEEL))])
	await _tunggu(400)
	_semak(_slot_q(ship_panel.grid_beg) == ["%s:5" % ID_STEEL]
			and _slot_q(ship_panel.grid_kapal).has("%s:5" % ID_STEEL),
		"MP7: grid Ship/Player papar stack 5 selepas sync (%s / %s)"
		% [str(_slot_q(ship_panel.grid_beg)), str(_slot_q(ship_panel.grid_kapal))])
	var dp = _baca_json("pemain_inventori.json")
	var sp_json = dp.get(EMAIL, []) if typeof(dp) == TYPE_DICTIONARY else []
	var dk = _baca_json("kapal_server.json")
	var sk_kapal = dk.get("kapal", {}).get("1", {}).get("simpanan", []) if typeof(dk) == TYPE_DICTIONARY else []
	_semak(_qty_json(sp_json, ID_STEEL) == [5] and _qty_json(sk_kapal, ID_STEEL) == [5],
		"MP8: fail server simpan Player [5] & Ship [5] (%s / %s)"
		% [str(_qty_json(sp_json, ID_STEEL)), str(_qty_json(sk_kapal, ID_STEEL))])

	# Ship ice 9 -> 5+4; drag 4 ke Player.
	await _tekan_belah(ship_panel, _entri_id(kapal.get("simpanan"), ID_ICE), true)
	var ok_ice_split: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(kapal.get("simpanan"), ID_ICE) == [5, 4])
	_semak(ok_ice_split, "MP9: split Ship ice 9 -> 5+4")
	_semak(_lepas_seret_kosong(ship_panel, ship_panel.grid_kapal, ID_ICE, 4, ship_panel.grid_beg),
		"MP10: cari slot Ship->Player")
	var ok_ice_drag: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(kapal.get("simpanan"), ID_ICE) == [5] and _kuantiti_entri(_senarai_inv(), ID_ICE) == [4])
	_semak(ok_ice_drag, "MP11: Ship->Player pindah 4; baki 5 kekal (%s / %s)"
		% [str(_kuantiti_entri(kapal.get("simpanan"), ID_ICE)),
			str(_kuantiti_entri(_senarai_inv(), ID_ICE))])
	await _tunggu(300)
	kapal.call("_tutup_panel_inventori")
	await _tunggu(150)

	# ---------- MP BAG: split Bag->Player dan Player->Bag ----------
	await _letak_pemain(pemain, POS_BEG + Vector2(0.0, -10.0))
	var beg := _beg_server_id(1)
	beg.call("_togol_panel")
	await _tunggu(150)
	var bag_panel = beg.get("_panel")
	_semak(bag_panel != null and bag_panel.visible, "MP12: panel BAG INVENTORY terbuka")
	if bag_panel == null:
		return
	await _tekan_belah(bag_panel, _entri_id(beg.get("simpanan"), ID_ORE), true)
	var ok_ore_split: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(beg.get("simpanan"), ID_ORE) == [5, 4])
	_semak(ok_ore_split, "MP13: split Bag ore 9 -> 5+4")
	_semak(_lepas_seret_kosong(bag_panel, bag_panel.grid_kapal, ID_ORE, 4, bag_panel.grid_beg),
		"MP14: cari slot Bag->Player")
	var ok_ore_drag: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(beg.get("simpanan"), ID_ORE) == [5] and _kuantiti_entri(_senarai_inv(), ID_ORE) == [4])
	_semak(ok_ore_drag, "MP15: Bag->Player pindah 4; baki 5 kekal (%s / %s)"
		% [str(_kuantiti_entri(beg.get("simpanan"), ID_ORE)),
			str(_kuantiti_entri(_senarai_inv(), ID_ORE))])
	# Player steel 5 -> 3+2; drag 2 ke Bag.
	await _tekan_belah(bag_panel, _entri_id(_senarai_inv(), ID_STEEL), false)
	var ok_steel_split: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(_senarai_inv(), ID_STEEL) == [3, 2])
	_semak(ok_steel_split, "MP16: split Player steel 5 -> 3+2")
	_semak(_lepas_seret_kosong(bag_panel, bag_panel.grid_beg, ID_STEEL, 2, bag_panel.grid_kapal),
		"MP17: cari slot Player->Bag")
	var ok_steel_bag: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(_senarai_inv(), ID_STEEL) == [3] and _kuantiti_entri(beg.get("simpanan"), ID_STEEL) == [2])
	_semak(ok_steel_bag, "MP18: Player->Bag pindah 2; baki 3 kekal (%s / %s)"
		% [str(_kuantiti_entri(_senarai_inv(), ID_STEEL)),
			str(_kuantiti_entri(beg.get("simpanan"), ID_STEEL))])
	await _tunggu(300)
	beg.call("_tutup_panel")
	await _tunggu(150)

	# ---------- MP STORAGE: split Storage->Player dan Player->Storage ----------
	var storage := _storage_dekat(POS_STOR)
	if storage == null:
		_semak(false, "MP19: node storage server wujud")
		return
	storage.menu_ui.show()
	await _letak_pemain(pemain, POS_STOR + Vector2(-25.0, 25.0))
	await _tunggu(150)
	storage.call("_kemas_kini_senarai")
	await _tunggu(100)
	await _tekan_belah(storage, _entri_id(storage.simpanan, ID_SILICA), true)
	var ok_silica_split: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(storage.simpanan, ID_SILICA) == [5, 4])
	_semak(ok_silica_split, "MP19: split Storage silica 9 -> 5+4")
	_semak(_lepas_seret_kosong(storage, storage.grid_simpanan, ID_SILICA, 4, storage.grid_beg),
		"MP20: cari slot Storage->Player")
	var ok_silica_drag: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(storage.simpanan, ID_SILICA) == [5] and _kuantiti_entri(_senarai_inv(), ID_SILICA) == [4])
	_semak(ok_silica_drag, "MP21: Storage->Player pindah 4; baki 5 kekal (%s / %s)"
		% [str(_kuantiti_entri(storage.simpanan, ID_SILICA)),
			str(_kuantiti_entri(_senarai_inv(), ID_SILICA))])
	# Player steel 3 -> 2+1; drag 1 ke Storage.
	await _tekan_belah(storage, _entri_id(_senarai_inv(), ID_STEEL), false)
	var ok_steel3_split: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(_senarai_inv(), ID_STEEL) == [2, 1])
	_semak(ok_steel3_split, "MP22: split Player steel 3 -> 2+1")
	_semak(_lepas_seret_kosong(storage, storage.grid_beg, ID_STEEL, 1, storage.grid_simpanan),
		"MP23: cari slot Player->Storage")
	var ok_steel_storage: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(_senarai_inv(), ID_STEEL) == [2] and _kuantiti_entri(storage.simpanan, ID_STEEL) == [1])
	_semak(ok_steel_storage, "MP24: Player->Storage pindah 1; baki 2 kekal (%s / %s)"
		% [str(_kuantiti_entri(_senarai_inv(), ID_STEEL)),
			str(_kuantiti_entri(storage.simpanan, ID_STEEL))])
	await _tunggu(400)

	# Semak semua fail server sepadan dengan keadaan akhir.
	dp = _baca_json("pemain_inventori.json")
	sp_json = dp.get(EMAIL, []) if typeof(dp) == TYPE_DICTIONARY else []
	_semak(_qty_json(sp_json, ID_STEEL) == [2] and _qty_json(sp_json, ID_ICE) == [4]
			and _qty_json(sp_json, ID_ORE) == [4] and _qty_json(sp_json, ID_SILICA) == [4],
		"MP25: fail pemain simpan semua stack tepat (%s)"
		% str([_qty_json(sp_json, ID_STEEL), _qty_json(sp_json, ID_ICE),
			_qty_json(sp_json, ID_ORE), _qty_json(sp_json, ID_SILICA)]))
	dk = _baca_json("kapal_server.json")
	sk_kapal = dk.get("kapal", {}).get("1", {}).get("simpanan", []) if typeof(dk) == TYPE_DICTIONARY else []
	_semak(_qty_json(sk_kapal, ID_STEEL) == [5] and _qty_json(sk_kapal, ID_ICE) == [5],
		"MP26: fail kapal simpan [5] steel & [5] ice (%s)"
		% str([_qty_json(sk_kapal, ID_STEEL), _qty_json(sk_kapal, ID_ICE)]))
	var db = _baca_json("beg_server.json")
	var sb = db.get("beg", {}).get("1", {}).get("simpanan", []) if typeof(db) == TYPE_DICTIONARY else []
	_semak(_qty_json(sb, ID_ORE) == [5] and _qty_json(sb, ID_STEEL) == [2],
		"MP27: fail beg simpan [5] ore & [2] steel (%s)"
		% str([_qty_json(sb, ID_ORE), _qty_json(sb, ID_STEEL)]))
	var ds = _baca_json("storage_state.json")
	var ss_st = []
	if typeof(ds) == TYPE_ARRAY and not (ds as Array).is_empty() and typeof(ds[0]) == TYPE_DICTIONARY:
		ss_st = (ds[0] as Dictionary).get("simpanan", [])
	_semak(_qty_json(ss_st, ID_SILICA) == [5] and _qty_json(ss_st, ID_STEEL) == [1],
		"MP28: fail storage simpan [5] silica & [1] steel (%s)"
		% str([_qty_json(ss_st, ID_SILICA), _qty_json(ss_st, ID_STEEL)]))

	storage.menu_ui.hide()
	NetworkManager.putuskan()
	NetworkManager.aktif = false
	await _tunggu(300)
	if is_instance_valid(_level):
		_level.queue_free()
		_level = null

func _jalan() -> void:
	await _tunggu(80)
	var net_aktif: bool = bool(NetworkManager.aktif)
	if MODE == "mp":
		await _uji_mp()
		_henti_server()
		if NetworkManager.init_received.is_connected(_on_init):
			NetworkManager.init_received.disconnect(_on_init)
		OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	else:
		await _uji_sp()
	NetworkManager.aktif = net_aktif
	print("MOD=%s LULUS=%s" % [MODE.to_upper(), str(lulus)])
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
