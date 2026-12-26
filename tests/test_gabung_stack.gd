extends Node2D

## Ujian headless: gabung stack bila drag ke slot sasaran id sama (SP & MP).
## - Ship, Bag, Storage, Player (termasuk same-grid) dan semua arah panel.
## - Item non-stack (Tool/Weapon/Drone/Equipment) tidak digabung.
## - Had berat destinasi dihormati; lebihan kekal di slot sumber.
## - Timer makanan aktif/beku dikekalkan ikut logik gabung sedia ada.
## - Sasaran id lain/kosong kekal tingkah laku drag sedia ada.
## - MP: server simpan stack dan sync; fail server dikemas kini.
## Jalankan: --mod=sp (default) atau -- --mod=mp

const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const STORAGE_SCENE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const SUSUN := preload("res://scene/Inventory/InventoriSusun.gd")
const STATUS := preload("res://scene/astro/StatusPemain.gd")
const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")

const IKON_STEEL := "res://scene/Item/0009Steel/Image_steel.png"
const IKON_SILICA := "res://scene/Item/0003RawSilica/Image_495.png"
const IKON_IRON := "res://scene/Item/0001BasicIronOre/Image_959.png"
const IKON_ICE := "res://scene/Item/0002MeteoriteIce/Image_393.png"
const IKON_WATER := "res://scene/Item/0010BottleOfWater/Image_water_bottle.png"
const IKON_FISH := "res://scene/Item/0034IkanMasak/Image_ikan_masak.png"
const IKON_DRILL := "res://scene/Item/0045Drill/Image_drill.png"

const DATA_DIR := "/tmp/ss_gabung_stack_mp_test"
const PORT := 8899
const PORT_ENET := 8898
const EMAIL := "gabung.stack@shootingstar.test"
const POS_KAPAL := Vector2(141.0, 220.0)
const POS_STOR := Vector2(205.0, 180.0)
const POS_BEG := Vector2(175.0, 205.0)
const POS_PEMAIN := Vector2(175.0, 200.0)

const FAIL_SERVER := [
	"user://pemain_inventori.json",
	"user://kapal_server.json",
	"user://storage_state.json",
	"user://beg_server.json",
]

class KapalPalsu extends Node2D:
	var simpanan: Array[Dictionary] = []
	func _cari(id: String):
		for e in simpanan:
			if str(e.get("id", "")) == id:
				return e
		return null
	func boleh_simpan(_id: String) -> bool:
		return true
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
				simpanan.append({
					"id": id_item, "nama": str(data.get("nama", "Item")),
					"ikon": data.get("ikon"), "ikon_path": str(data.get("ikon_path", "")),
					"scene_path": str(data.get("scene_path", "")), "kuantiti": 1,
				})
			return banyak
		var e = _cari(id_item)
		if e == null:
			var baru: Dictionary = {
				"id": id_item, "nama": str(data.get("nama", "Item")),
				"ikon": data.get("ikon"), "ikon_path": str(data.get("ikon_path", "")),
				"scene_path": str(data.get("scene_path", "")), "kuantiti": 0,
			}
			simpanan.append(baru)
			e = baru
		var ed: Dictionary = e
		ed["kuantiti"] = int(ed.get("kuantiti", 0)) + banyak
		return banyak
	func tolak_simpanan(id: String, banyak: int) -> int:
		var e = _cari(id)
		if e == null:
			return 0
		var ed: Dictionary = e
		var ambil := mini(int(ed.get("kuantiti", 0)), banyak)
		ed["kuantiti"] = int(ed.get("kuantiti", 0)) - ambil
		if int(ed.get("kuantiti", 0)) <= 0:
			simpanan.erase(ed)
		return ambil

var MODE := "sp"
var URL := "ws://127.0.0.1:%d" % PORT
var lulus: bool = true
var _pid: int = -1
var _init := false
var _level: Node = null
var _sandaran: Dictionary = {}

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
		"item_0009": return IKON_STEEL
		"item_0003": return IKON_SILICA
		"item_0001": return IKON_IRON
		"item_0002": return IKON_ICE
		"item_0010": return IKON_WATER
		"item_0034": return IKON_FISH
		"item_0045": return IKON_DRILL
	return ""

func _nama(id: String) -> String:
	match id:
		"item_0009": return "Steel"
		"item_0003": return "Raw Silica"
		"item_0001": return "Basic Iron Ore"
		"item_0002": return "Meteorite Ice"
		"item_0010": return "Bottle of Water"
		"item_0034": return "Cooked Fish"
		"item_0045": return "Drill"
		"item_0043": return "Gun"
		"item_0044": return "Pickaxe"
		"item_0037": return "Space Suit"
		"drone_ringan": return "Light Drone"
	return "Item"

func _item(id: String, qty: int = 1) -> Dictionary:
	var ip := _laluan_ikon(id)
	var tex: Texture2D = load(ip) as Texture2D if ip != "" and ResourceLoader.exists(ip) else null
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

func _kuantiti_entri(senarai, id: String) -> Array:
	var hasil: Array = []
	if typeof(senarai) != TYPE_ARRAY:
		return hasil
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			hasil.append(int(e.get("kuantiti", 0)))
	return hasil

func _total_id(senarai, id: String) -> int:
	var n := 0
	for q in _kuantiti_entri(senarai, id):
		n += int(q)
	return n

func _berat(senarai) -> float:
	return STATUS.berat_senarai(senarai if typeof(senarai) == TYPE_ARRAY else [])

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

func _lepas_seret(panel, grid_src: GridContainer, id_src: String, qty_src: int,
		grid_tgt: GridContainer, id_tgt: String, qty_tgt: int) -> bool:
	var src = _cari_slot(grid_src, id_src, qty_src)
	var tgt = _cari_slot(grid_tgt, id_tgt, qty_tgt)
	if src == null or tgt == null:
		print("[DEBUG] slot tidak jumpa: src=%s tgt=%s" % [str(src != null), str(tgt != null)])
		return false
	panel.call("_lepas_seret_slot", src, (tgt as Control).get_global_rect().get_center(), true)
	return true

func _lepas_seret_kosong(panel, grid_src: GridContainer, id_src: String, qty_src: int,
		grid_tgt: GridContainer) -> bool:
	var src = _cari_slot(grid_src, id_src, qty_src)
	var tgt = _cari_slot_kosong(grid_tgt)
	if src == null or tgt == null:
		return false
	panel.call("_lepas_seret_slot", src, (tgt as Control).get_global_rect().get_center(), true)
	return true

# ==========================================================
# HELPER KONGSI + TIMER
# ==========================================================
func _uji_helper() -> void:
	_semak(not SUSUN.boleh_stack("item_0037") and not SUSUN.boleh_stack("item_0043")
			and not SUSUN.boleh_stack("item_0044") and not SUSUN.boleh_stack("item_0045")
			and not SUSUN.boleh_stack("drone_ringan") and SUSUN.boleh_stack("item_0009")
			and SUSUN.boleh_stack("item_0034"),
		"H1: Tool/Weapon/Drone/Equipment tidak boleh stack; bahan/makanan boleh")
	var a := _item("item_0009", 10)
	var b := _item("item_0009", 6)
	_semak(SUSUN.boleh_gabung_entri(a, b) and not SUSUN.boleh_gabung_entri(a, a)
			and not SUSUN.boleh_gabung_entri(a, _item("item_0003", 5))
			and not SUSUN.boleh_gabung_entri(_item("item_0045", 1), _item("item_0045", 1)),
		"H2: boleh_gabung_entri ikut id sama + boleh stack")
	var n: int = SUSUN.gabung_ke_entri(a, b, 7, false)
	_semak(n == 7 and int(a.get("kuantiti", 0)) == 3 and int(b.get("kuantiti", 0)) == 13,
		"H3: gabung separa 7 unit, lebihan kekal sumber")
	_semak(SUSUN.gabung_ke_entri(a, b, 10, false) == 3 and int(a.get("kuantiti", 0)) == 0
			and int(b.get("kuantiti", 0)) == 16,
		"H4: gabung baki 3 unit sehingga sumber habis")

	# Timer aktif -> aktif (tiada reset).
	var kini: float = Time.get_unix_time_from_system()
	var src = _item("item_0034", 3)
	src["masa_tamat"] = [kini + 100.0, kini + 200.0, kini + 300.0]
	var tgt = _item("item_0034", 2)
	tgt["masa_tamat"] = [kini + 400.0, kini + 500.0]
	var n2: int = SUSUN.gabung_ke_entri(src, tgt, 2, false)
	var caps_t: Array = tgt.get("masa_tamat", [])
	_semak(n2 == 2 and int(src.get("kuantiti", 0)) == 1
			and int(tgt.get("kuantiti", 0)) == 4 and caps_t.size() == 4
			and not tgt.has(STATUS.KUNCI_JEDA_TAMAT)
			and float(caps_t[0]) <= kini + 400.1 and float(caps_t[3]) <= kini + 500.1,
		"H5: timer aktif digabung tanpa reset cap masa")

	# Timer aktif -> sasaran beku (pause dikekalkan, bukan reset).
	var pause: float = kini - 50.0
	var src2 = _item("item_0034", 3)
	src2["masa_tamat"] = [kini + 100.0, kini + 200.0, kini + 300.0]
	var tgt2 = _item("item_0034", 2)
	tgt2["masa_tamat"] = [pause + 100.0, pause + 200.0]
	tgt2[STATUS.KUNCI_JEDA_TAMAT] = pause
	var n3: int = SUSUN.gabung_ke_entri(src2, tgt2, 2, true)
	var caps_t2: Array = tgt2.get("masa_tamat", [])
	_semak(n3 == 2 and int(tgt2.get("kuantiti", 0)) == 4 and caps_t2.size() == 4
			and tgt2.has(STATUS.KUNCI_JEDA_TAMAT)
			and is_equal_approx(float(tgt2.get(STATUS.KUNCI_JEDA_TAMAT, 0.0)), pause)
			and float(caps_t2[0]) <= pause + 100.1,
		"H6: timer sasaran beku dikekalkan selepas gabung")
	_semak(SUSUN.gabung_ke_entri(_item("item_0045", 1), _item("item_0045", 1), 1, false) == 0,
		"H7: helper enggan gabung item non-stack")

# ==========================================================
# SP: PANEL SHIP / BAG / STORAGE / PLAYER
# ==========================================================
func _uji_sp() -> void:
	var inv_asal = _senarai_inv().duplicate(true)

	# ---------- Ship panel ----------
	var kapal := KapalPalsu.new()
	add_child(kapal)
	_set_inv([_item("item_0009", 10), _item("item_0003", 3),
		_item("item_0045", 1), _item("item_0010", 1)])
	kapal.simpanan = _typed([_item("item_0009", 4), _item("item_0009", 6),
		_item("item_0003", 5), _item("item_0045", 1)])
	var ship = SHIP_PANEL.new()
	add_child(ship)
	ship.sediakan(kapal, "kapal")
	ship.visible = true
	await _tunggu(100)

	# Player -> Ship (slot sasaran steel 6).
	_semak(_lepas_seret(ship, ship.grid_beg, "item_0009", 10,
		ship.grid_kapal, "item_0009", 6), "SP1: cari slot source/target Ship")
	await _tunggu(80)
	_semak(_kuantiti_entri(kapal.simpanan, "item_0009") == [4, 16]
			and _kuantiti_entri(_senarai_inv(), "item_0009").is_empty()
			and _slot_q(ship.grid_kapal).has("item_0009:16")
			and _slot_q(ship.grid_kapal).has("item_0009:4"),
		"SP2: Player->Ship merge ke slot steel 6 jadi 16 (%s)"
		% str(_kuantiti_entri(kapal.simpanan, "item_0009")))

	# Ship same-grid: steel 4 ke steel 16.
	_semak(_lepas_seret(ship, ship.grid_kapal, "item_0009", 4,
		ship.grid_kapal, "item_0009", 16), "SP3: cari slot same-grid Ship")
	await _tunggu(80)
	_semak(_kuantiti_entri(kapal.simpanan, "item_0009") == [20]
			and _slot_q(ship.grid_kapal).count("item_0009:20") == 1,
		"SP4: Ship same-grid merge 4+16 = 20 (%s)"
		% str(_kuantiti_entri(kapal.simpanan, "item_0009")))

	# Sasaran id lain: tingkah laku lama (_simpan) kekal (merge ikut id ke entri sedia ada).
	_semak(_lepas_seret(ship, ship.grid_beg, "item_0003", 3,
		ship.grid_kapal, "item_0009", 20), "SP5: cari slot id lain")
	await _tunggu(80)
	_semak(_kuantiti_entri(kapal.simpanan, "item_0009") == [20]
			and _kuantiti_entri(kapal.simpanan, "item_0003") == [8]
			and _kuantiti_entri(_senarai_inv(), "item_0003").is_empty(),
		"SP6: sasaran id lain kekal tingkah laku drag lama (%s)"
		% str(_kuantiti_entri(kapal.simpanan, "item_0003")))

	# Non-stack Tool: tidak digabung; fallback pindah satu unit jadi slot berasingan.
	_semak(_lepas_seret(ship, ship.grid_beg, "item_0045", 1,
		ship.grid_kapal, "item_0045", 1), "SP7: cari slot Drill")
	await _tunggu(80)
	_semak(_kuantiti_entri(kapal.simpanan, "item_0045") == [1, 1]
			and _kuantiti_entri(_senarai_inv(), "item_0045").is_empty(),
		"SP8: Tool tidak digabung; kekal satu slot satu unit (%s)"
		% str(_kuantiti_entri(kapal.simpanan, "item_0045")))

	# Sasaran slot kosong: tingkah laku lama pindah ke kapal.
	_semak(_lepas_seret_kosong(ship, ship.grid_beg, "item_0010", 1, ship.grid_kapal),
		"SP9: cari slot kosong Ship")
	await _tunggu(80)
	_semak(_kuantiti_entri(kapal.simpanan, "item_0010") == [1]
			and _kuantiti_entri(_senarai_inv(), "item_0010").is_empty(),
		"SP10: sasaran kosong pindah macam biasa")

	# Had berat Player: baki 10, ore 2/unit -> 5 unit sahaja digabung.
	_set_inv([_item("item_0009", 300), _item("item_0001", 45)])
	kapal.simpanan = _typed([_item("item_0001", 5), _item("item_0001", 10)])
	ship.segarkan()
	await _tunggu(80)
	_semak(_lepas_seret(ship, ship.grid_kapal, "item_0001", 10,
		ship.grid_beg, "item_0001", 45), "SP11: cari slot ore berat")
	await _tunggu(80)
	_semak(_kuantiti_entri(_senarai_inv(), "item_0001") == [50]
			and _kuantiti_entri(kapal.simpanan, "item_0001") == [5, 5]
			and is_equal_approx(_berat(_senarai_inv()), 1000.0),
		"SP12: had berat Player dihormati; 5 unit bergabung, 5 kekal asal (%s, berat %.1f)"
		% [str(_kuantiti_entri(kapal.simpanan, "item_0001")), _berat(_senarai_inv())])

	# Timer makanan: sumber aktif -> sasaran kapal beku.
	var kini: float = Time.get_unix_time_from_system()
	var pause: float = kini - 50.0
	var ikan_src = _item("item_0034", 3)
	ikan_src["masa_tamat"] = [kini + 100.0, kini + 200.0, kini + 300.0]
	var ikan_tgt = _item("item_0034", 2)
	ikan_tgt["masa_tamat"] = [pause + 100.0, pause + 200.0]
	ikan_tgt[STATUS.KUNCI_JEDA_TAMAT] = pause
	_set_inv([ikan_src])
	kapal.simpanan = _typed([ikan_tgt])
	ship.segarkan()
	await _tunggu(80)
	_semak(_lepas_seret(ship, ship.grid_beg, "item_0034", 3,
		ship.grid_kapal, "item_0034", 2), "SP13: cari slot ikan")
	await _tunggu(80)
	var ikan_hasil = kapal.simpanan[0] if not kapal.simpanan.is_empty() else {}
	_semak(int(ikan_hasil.get("kuantiti", 0)) == 5
			and (ikan_hasil.get("masa_tamat", []) as Array).size() == 5
			and ikan_hasil.has(STATUS.KUNCI_JEDA_TAMAT)
			and is_equal_approx(float(ikan_hasil.get(STATUS.KUNCI_JEDA_TAMAT, 0.0)), pause)
			and _kuantiti_entri(_senarai_inv(), "item_0034").is_empty(),
		"SP14: timer beku kapal dikekalkan selepas merge")
	ship.queue_free()
	kapal.queue_free()
	await _tunggu(60)

	# ---------- Bag panel ----------
	var beg := KapalPalsu.new()
	add_child(beg)
	_set_inv([_item("item_0003", 9)])
	beg.simpanan = _typed([_item("item_0003", 3), _item("item_0003", 5)])
	var bag = SHIP_PANEL.new()
	add_child(bag)
	bag.sediakan(beg, "beg")
	bag.visible = true
	await _tunggu(100)
	_semak(_lepas_seret(bag, bag.grid_beg, "item_0003", 9,
		bag.grid_kapal, "item_0003", 5), "SP15: cari slot Bag")
	await _tunggu(80)
	_semak(_kuantiti_entri(beg.simpanan, "item_0003") == [3, 14]
			and _kuantiti_entri(_senarai_inv(), "item_0003").is_empty(),
		"SP16: Player->Bag merge jadi 14 (%s)"
		% str(_kuantiti_entri(beg.simpanan, "item_0003")))
	_semak(_lepas_seret(bag, bag.grid_kapal, "item_0003", 3,
		bag.grid_kapal, "item_0003", 14), "SP17: cari slot same-grid Bag")
	await _tunggu(80)
	_semak(_kuantiti_entri(beg.simpanan, "item_0003") == [17],
		"SP18: Bag same-grid merge 3+14 = 17")
	bag.queue_free()
	beg.queue_free()
	await _tunggu(60)

	# ---------- Player panel (same-grid) ----------
	_set_inv([_item("item_0002", 2), _item("item_0002", 3), _item("item_0009", 1)])
	var player = SHIP_PANEL.new()
	add_child(player)
	player.sediakan(null, "pemain")
	player.visible = true
	await _tunggu(100)
	_semak(_lepas_seret(player, player.grid_beg, "item_0002", 2,
		player.grid_beg, "item_0002", 3), "SP19: cari slot Player")
	await _tunggu(80)
	_semak(_kuantiti_entri(_senarai_inv(), "item_0002") == [5]
			and _kuantiti_entri(_senarai_inv(), "item_0009") == [1],
		"SP20: Player same-grid merge 2+3 = 5")
	# Sasaran id lain dalam same-grid: tiada perubahan (tingkah laku lama).
	_semak(_lepas_seret(player, player.grid_beg, "item_0002", 5,
		player.grid_beg, "item_0009", 1), "SP21: cari slot id lain Player")
	await _tunggu(80)
	_semak(_kuantiti_entri(_senarai_inv(), "item_0002") == [5]
			and _kuantiti_entri(_senarai_inv(), "item_0009") == [1],
		"SP22: same-grid id lain tiada tindakan")
	player.queue_free()
	await _tunggu(60)

	# ---------- Storage panel ----------
	var storage = STORAGE_SCENE.instantiate()
	add_child(storage)
	await _tunggu(100)
	storage.menu_ui.show()
	await _tunggu(80)
	_set_inv([_item("item_0001", 8)])
	storage.simpanan = _typed([_item("item_0001", 5), _item("item_0001", 6)])
	storage.call("_kemas_kini_senarai")
	await _tunggu(100)
	_semak(_lepas_seret(storage, storage.grid_beg, "item_0001", 8,
		storage.grid_simpanan, "item_0001", 6), "SP23: cari slot Storage")
	await _tunggu(80)
	_semak(_kuantiti_entri(storage.simpanan, "item_0001") == [5, 14]
			and _kuantiti_entri(_senarai_inv(), "item_0001").is_empty(),
		"SP24: Player->Storage merge jadi 14 (%s)"
		% str(_kuantiti_entri(storage.simpanan, "item_0001")))
	_semak(_lepas_seret(storage, storage.grid_simpanan, "item_0001", 5,
		storage.grid_simpanan, "item_0001", 14), "SP25: cari slot same-grid Storage")
	await _tunggu(80)
	_semak(_kuantiti_entri(storage.simpanan, "item_0001") == [19],
		"SP26: Storage same-grid merge 5+14 = 19")
	storage.queue_free()
	await _tunggu(60)

	_set_inv(inv_asal)
	_uji_server_unit()

# ==========================================================
# SERVER MP: LOGIK YANG SAMA (UNIT TANPA RANGKAIAN)
# ==========================================================
func _sandaran_fail_server() -> void:
	for p in FAIL_SERVER:
		if FileAccess.file_exists(p):
			_sandaran[p] = FileAccess.get_file_as_bytes(p)
		else:
			_sandaran[p] = null

func _pulih_fail_server() -> void:
	for p in FAIL_SERVER:
		var data = _sandaran.get(p, null)
		if data == null:
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
			continue
		var f := FileAccess.open(p, FileAccess.WRITE)
		if f != null:
			f.store_buffer(data)
			f.close()

func _srv_item(id: String, nama: String, q: int) -> Dictionary:
	return {"id": id, "nama": nama, "ikon_path": _laluan_ikon(id),
		"scene_path": "", "kuantiti": q}

func _srv_pasang(srv, email: String, inv_senarai: Array) -> void:
	srv.set("_klien", {7: {"email": email, "pos": Vector2.ZERO,
		"dalam_kapal": false, "siap": false, "putus": false,
		"jenis_sambungan": "ws", "ws": null}})
	srv.set("_inventori_klien", {email: inv_senarai})

func _srv_set_kapal(srv, email: String, simpanan_kapal: Array, penunggang: int = 7) -> void:
	var k = srv.call("_kapal_norm", {
		"jenis": "kapal_kecil", "pemilik": email, "x": 0.0, "y": 0.0,
		"penunggang": penunggang, "simpanan": simpanan_kapal,
	}, 1)
	srv.set("_kapal", {1: k})
	srv.set("_kapal_id_seterusnya", 2)

func _srv_set_beg(srv, simpanan_beg: Array) -> void:
	var b = srv.call("_beg_norm", {
		"x": 0.0, "y": 0.0, "simpanan": simpanan_beg,
	}, 1)
	srv.set("_beg", {"1": b})

func _srv_jumlah(srv, email: String, id: String) -> Array:
	return _kuantiti_entri(srv.call("_konteks_inventori_email", email), id)

func _srv_kapal_q(srv, id: String) -> Array:
	var k = (srv.get("_kapal") as Dictionary).get(1, {})
	return _kuantiti_entri(k.get("simpanan", []), id)

func _srv_beg_q(srv, id: String) -> Array:
	var b = (srv.get("_beg") as Dictionary).get("1", {})
	return _kuantiti_entri(b.get("simpanan", []), id)

func _srv_storage_q(srv, id: String) -> Array:
	var arr: Array = srv.get("_storage") as Array
	if arr.is_empty():
		return []
	return _kuantiti_entri((arr[0] as Dictionary).get("simpanan", []), id)

func _uji_server_unit() -> void:
	_sandaran_fail_server()
	var srv = load("res://server/server_storage.gd").new()
	var email := "ujigabung@shootingstar.test"
	var steel := "item_0009"
	var silica := "item_0003"
	var ore := "item_0001"
	var ice := "item_0002"

	# Pemain -> Kapal (slot sasaran spesifik).
	_srv_pasang(srv, email, [_srv_item(steel, "Steel", 10)])
	_srv_set_kapal(srv, email, [_srv_item(steel, "Steel", 4), _srv_item(steel, "Steel", 6)])
	srv.call("_inventori_gabung", 7, {"id": steel, "sumber": "pemain", "sumber_indeks": 0,
		"sasaran": "kapal", "sasaran_indeks": 1, "kapal": 1})
	_semak(_srv_kapal_q(srv, steel) == [4, 16] and _srv_jumlah(srv, email, steel).is_empty(),
		"MS1: server merge Pemain->Kapal ke slot sasaran (4,16)")

	# Kapal same-grid.
	srv.call("_inventori_gabung", 7, {"id": steel, "sumber": "kapal", "sumber_indeks": 0,
		"sasaran": "kapal", "sasaran_indeks": 1, "kapal": 1})
	_semak(_srv_kapal_q(srv, steel) == [20],
		"MS2: server merge Kapal same-grid 4+16 = 20")

	# Kapal -> Pemain dengan had berat separa.
	_srv_pasang(srv, email, [_srv_item(steel, "Steel", 300), _srv_item(ore, "Basic Iron Ore", 45)])
	_srv_set_kapal(srv, email, [_srv_item(ore, "Basic Iron Ore", 5), _srv_item(ore, "Basic Iron Ore", 10)])
	srv.call("_inventori_gabung", 7, {"id": ore, "sumber": "kapal", "sumber_indeks": 1,
		"sasaran": "pemain", "sasaran_indeks": 1, "kapal": 1})
	_semak(_srv_jumlah(srv, email, ore) == [50] and _srv_kapal_q(srv, ore) == [5, 5],
		"MS3: server had berat Pemain; 5 unit bergabung, 5 kekal kapal (%s)"
		% str(_srv_kapal_q(srv, ore)))

	# Pemain -> Beg.
	_srv_pasang(srv, email, [_srv_item(silica, "Raw Silica", 9)])
	_srv_set_beg(srv, [_srv_item(silica, "Raw Silica", 3), _srv_item(silica, "Raw Silica", 5)])
	srv.call("_inventori_gabung", 7, {"id": silica, "sumber": "pemain", "sumber_indeks": 0,
		"sasaran": "beg", "sasaran_indeks": 1, "kapal": 1})
	_semak(_srv_beg_q(srv, silica) == [3, 14] and _srv_jumlah(srv, email, silica).is_empty(),
		"MS4: server merge Pemain->Beg jadi (3,14)")

	# Beg -> Pemain dengan had berat separa.
	_srv_pasang(srv, email, [_srv_item(steel, "Steel", 300), _srv_item(ore, "Basic Iron Ore", 45)])
	_srv_set_beg(srv, [_srv_item(ore, "Basic Iron Ore", 5), _srv_item(ore, "Basic Iron Ore", 10)])
	srv.call("_inventori_gabung", 7, {"id": ore, "sumber": "beg", "sumber_indeks": 1,
		"sasaran": "pemain", "sasaran_indeks": 1, "kapal": 1})
	_semak(_srv_jumlah(srv, email, ore) == [50] and _srv_beg_q(srv, ore) == [5, 5],
		"MS5: server had berat Pemain dari Beg; 5 bergabung, 5 kekal")

	# Pemain -> Storage, same-grid, Storage -> Pemain separa.
	_srv_pasang(srv, email, [_srv_item(ore, "Basic Iron Ore", 8)])
	srv.set("_storage", [{"x": 0.0, "y": 0.0, "hp": 10,
		"simpanan": [_srv_item(ore, "Basic Iron Ore", 5), _srv_item(ore, "Basic Iron Ore", 6)]}])
	srv.call("_inventori_gabung", 7, {"id": ore, "sumber": "pemain", "sumber_indeks": 0,
		"sasaran": "storan", "sasaran_indeks": 1, "x": 0.0, "y": 0.0})
	_semak(_srv_storage_q(srv, ore) == [5, 14] and _srv_jumlah(srv, email, ore).is_empty(),
		"MS6: server merge Pemain->Storage jadi (5,14)")
	srv.call("_inventori_gabung", 7, {"id": ore, "sumber": "storan", "sumber_indeks": 0,
		"sasaran": "storan", "sasaran_indeks": 1, "x": 0.0, "y": 0.0})
	_semak(_srv_storage_q(srv, ore) == [19],
		"MS7: server merge Storage same-grid 5+14 = 19")
	_srv_pasang(srv, email, [_srv_item(steel, "Steel", 300), _srv_item(ore, "Basic Iron Ore", 45)])
	srv.set("_storage", [{"x": 0.0, "y": 0.0, "hp": 10,
		"simpanan": [_srv_item(ore, "Basic Iron Ore", 5), _srv_item(ore, "Basic Iron Ore", 10)]}])
	srv.call("_inventori_gabung", 7, {"id": ore, "sumber": "storan", "sumber_indeks": 1,
		"sasaran": "pemain", "sasaran_indeks": 1, "x": 0.0, "y": 0.0})
	_semak(_srv_jumlah(srv, email, ore) == [50] and _srv_storage_q(srv, ore) == [5, 5],
		"MS8: server had berat Pemain dari Storage; 5 bergabung, 5 kekal")

	# Pemain same-grid.
	_srv_pasang(srv, email, [_srv_item(ice, "Meteorite Ice", 2), _srv_item(ice, "Meteorite Ice", 3)])
	srv.call("_inventori_gabung", 7, {"id": ice, "sumber": "pemain", "sumber_indeks": 0,
		"sasaran": "pemain", "sasaran_indeks": 1})
	_semak(_srv_jumlah(srv, email, ice) == [5],
		"MS9: server merge Pemain same-grid 2+3 = 5")

	# Non-stack: Tool/Weapon/Drone/Equipment ditolak.
	for id_ns in ["item_0043", "item_0044", "item_0045", "drone_ringan", "item_0037", "item_0039", "item_0042"]:
		_srv_pasang(srv, email, [_srv_item(id_ns, "Item", 1)])
		_srv_set_kapal(srv, email, [_srv_item(id_ns, "Item", 1)])
		srv.call("_inventori_gabung", 7, {"id": id_ns, "sumber": "pemain", "sumber_indeks": 0,
			"sasaran": "kapal", "sasaran_indeks": 0, "kapal": 1})
		_semak(_srv_kapal_q(srv, id_ns) == [1] and _srv_jumlah(srv, email, id_ns) == [1],
			"MS10: server tolak merge non-stack %s" % id_ns)

	# Sasaran id lain, indeks sama, indeks tak sah: tiada perubahan.
	_srv_pasang(srv, email, [_srv_item(steel, "Steel", 10)])
	_srv_set_kapal(srv, email, [_srv_item(silica, "Raw Silica", 5)])
	srv.call("_inventori_gabung", 7, {"id": steel, "sumber": "pemain", "sumber_indeks": 0,
		"sasaran": "kapal", "sasaran_indeks": 0, "kapal": 1})
	_semak(_srv_kapal_q(srv, silica) == [5] and _srv_jumlah(srv, email, steel) == [10],
		"MS11: server tolak sasaran id lain")
	_srv_pasang(srv, email, [_srv_item(steel, "Steel", 10), _srv_item(steel, "Steel", 4)])
	srv.call("_inventori_gabung", 7, {"id": steel, "sumber": "pemain", "sumber_indeks": 0,
		"sasaran": "pemain", "sasaran_indeks": 0})
	_semak(_srv_jumlah(srv, email, steel) == [10, 4],
		"MS12: server tolak indeks sumber == sasaran")
	srv.call("_inventori_gabung", 7, {"id": steel, "sumber": "pemain", "sumber_indeks": 0,
		"sasaran": "pemain", "sasaran_indeks": 9})
	_semak(_srv_jumlah(srv, email, steel) == [10, 4],
		"MS13: server tolak indeks sasaran tak sah")

	# Timer: aktif -> beku, kemudian beku -> aktif.
	var kini: float = Time.get_unix_time_from_system()
	var pause: float = kini - 50.0
	var src_f = _srv_item("item_0034", "Cooked Fish", 3)
	src_f["masa_tamat"] = [kini + 100.0, kini + 200.0, kini + 300.0]
	_srv_pasang(srv, email, [src_f])
	var tgt_f = _srv_item("item_0034", "Cooked Fish", 2)
	tgt_f["masa_tamat"] = [pause + 100.0, pause + 200.0]
	tgt_f["timer_pause_mula"] = pause
	_srv_set_kapal(srv, email, [tgt_f])
	srv.call("_inventori_gabung", 7, {"id": "item_0034", "sumber": "pemain", "sumber_indeks": 0,
		"sasaran": "kapal", "sasaran_indeks": 0, "kapal": 1})
	var kf: Dictionary = ((srv.get("_kapal") as Dictionary).get(1, {}) as Dictionary).get("simpanan", [{}])[0]
	_semak(_srv_kapal_q(srv, "item_0034") == [5]
			and (kf.get("masa_tamat", []) as Array).size() == 5
			and kf.has("timer_pause_mula")
			and is_equal_approx(float(kf.get("timer_pause_mula", 0.0)), pause)
			and _srv_jumlah(srv, email, "item_0034").is_empty(),
		"MS14: server merge timer aktif ke kapal beku; pause dikekalkan")

	_srv_pasang(srv, email, [_srv_item("item_0034", "Cooked Fish", 1)])
	((srv.get("_inventori_klien") as Dictionary)[email] as Array)[0]["masa_tamat"] = [kini + 50.0]
	_srv_set_kapal(srv, email, [tgt_f])
	srv.call("_inventori_gabung", 7, {"id": "item_0034", "sumber": "kapal", "sumber_indeks": 0,
		"sasaran": "pemain", "sasaran_indeks": 0, "kapal": 1})
	var p_f: Dictionary = (srv.call("_konteks_inventori_email", email) as Array)[0]
	_semak(int(p_f.get("kuantiti", 0)) == 3
			and (p_f.get("masa_tamat", []) as Array).size() == 3
			and not p_f.has("timer_pause_mula")
			and _srv_kapal_q(srv, "item_0034").is_empty(),
		"MS15: server merge timer beku ke pemain aktif; cap dicairkan")

	srv.free()
	_pulih_fail_server()

# ==========================================================
# MP: RANGKAIAN PENUH (server sebenar + klien)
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
	return _kuantiti_entri(senarai, id)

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
	_tulis_json("pemain_inventori.json", {EMAIL: [
		_entri_data("item_0009", 10), _entri_data("item_0003", 9),
		_entri_data("item_0001", 8), _entri_data("item_0002", 2),
		_entri_data("item_0002", 3), _entri_data("item_0010", 1),
	]})
	_tulis_json("kapal_server.json", {
		"id_seterusnya": 2,
		"kapal": {"1": {
			"id": 1, "jenis": "kapal_kecil", "nama": "UjiGabung", "pemilik": EMAIL,
			"x": POS_KAPAL.x, "y": POS_KAPAL.y, "rot": 0.0,
			"hp": 50.0, "hp_maks": 50.0, "tenaga": 100.0, "tenaga_maks": 100.0,
			"rosak": false, "railgun_aktif": false, "alat_aktif": false,
			"penunggang": 0, "upgrade": {},
			"simpanan": [_entri_data("item_0009", 4), _entri_data("item_0009", 6)],
		}},
	})
	_tulis_json("storage_state.json", [{
		"x": POS_STOR.x, "y": POS_STOR.y, "hp": 2,
		"simpanan": [_entri_data("item_0001", 5), _entri_data("item_0001", 6)],
	}])
	_tulis_json("beg_server.json", {
		"id_seterusnya": 2,
		"beg": {"1": {
			"id": 1, "x": POS_BEG.x, "y": POS_BEG.y, "baki": 600.0,
			"simpanan": [_entri_data("item_0003", 3), _entri_data("item_0003", 5)],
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
	for cubaan in 3:
		_init = false
		NetworkManager.aktif = false
		var ralat := NetworkManager.connect_server(URL, EMAIL, "Gabung")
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
	var ok_data: bool = await _tunggu_syarat(8000, func(): return _kapal_server_id(1) != null and _beg_server_id(1) != null and _storage_dekat(POS_STOR) != null and _total_id(_senarai_inv(), "item_0009") == 10 and _total_id(_senarai_inv(), "item_0003") == 9 and _total_id(_senarai_inv(), "item_0001") == 8 and _kuantiti_entri(_senarai_inv(), "item_0002") == [2, 3])
	_semak(ok_data, "MP2: kapal, beg, storage dan inventori fixture diterima")
	if not ok_data:
		return
	await _tunggu(700)

	# --- SHIP panel MP ---
	await _letak_pemain(pemain, POS_KAPAL + Vector2(0.0, 20.0))
	await _tunggu(700)
	var kapal := _kapal_server_id(1)
	kapal.call("buka_panel_inventori")
	await _tunggu(150)
	var ship_panel = kapal.get("_panel_inventori")
	_semak(ship_panel != null and ship_panel.visible, "MP3: panel Ship Inventory terbuka")
	if ship_panel == null:
		return
	_semak(_lepas_seret(ship_panel, ship_panel.grid_beg, "item_0009", 10,
		ship_panel.grid_kapal, "item_0009", 6), "MP4: cari slot Ship MP")
	var ok_ship: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(kapal.get("simpanan"), "item_0009") == [4, 16] and _kuantiti_entri(_senarai_inv(), "item_0009").is_empty())
	_semak(ok_ship, "MP5: Player->Ship merge ke slot steel 6 jadi 16")
	await _tunggu(150)
	var dk = _baca_json("kapal_server.json")
	var sk_kapal = dk.get("kapal", {}).get("1", {}).get("simpanan", []) if typeof(dk) == TYPE_DICTIONARY else []
	_semak(_qty_json(sk_kapal, "item_0009") == [4, 16],
		"MP6: fail kapal_server.json simpan [4,16] (%s)" % str(_qty_json(sk_kapal, "item_0009")))
	var dp = _baca_json("pemain_inventori.json")
	var sp_json = dp.get(EMAIL, []) if typeof(dp) == TYPE_DICTIONARY else []
	_semak(_qty_json(sp_json, "item_0009").is_empty(),
		"MP7: fail pemain_inventori.json tolak steel yang digabung")
	_semak(_lepas_seret(ship_panel, ship_panel.grid_kapal, "item_0009", 4,
		ship_panel.grid_kapal, "item_0009", 16), "MP8: cari slot same-grid Ship MP")
	var ok_ship2: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(kapal.get("simpanan"), "item_0009") == [20])
	_semak(ok_ship2, "MP9: Ship same-grid merge 4+16 = 20")
	await _tunggu(150)
	dk = _baca_json("kapal_server.json")
	sk_kapal = dk.get("kapal", {}).get("1", {}).get("simpanan", []) if typeof(dk) == TYPE_DICTIONARY else []
	_semak(_qty_json(sk_kapal, "item_0009") == [20],
		"MP10: fail kapal_server.json simpan [20]")
	kapal.call("_tutup_panel_inventori")
	await _tunggu(120)

	# --- BAG panel MP ---
	await _letak_pemain(pemain, POS_BEG + Vector2(0.0, -10.0))
	var beg := _beg_server_id(1)
	beg.call("_togol_panel")
	await _tunggu(150)
	var bag_panel = beg.get("_panel")
	_semak(bag_panel != null and bag_panel.visible, "MP11: panel BAG INVENTORY terbuka")
	if bag_panel == null:
		return
	_semak(_lepas_seret(bag_panel, bag_panel.grid_beg, "item_0003", 9,
		bag_panel.grid_kapal, "item_0003", 5), "MP12: cari slot Bag MP")
	var ok_bag: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(beg.get("simpanan"), "item_0003") == [3, 14] and _kuantiti_entri(_senarai_inv(), "item_0003").is_empty())
	_semak(ok_bag, "MP13: Player->Bag merge jadi [3,14]")
	await _tunggu(150)
	var db = _baca_json("beg_server.json")
	var sb = db.get("beg", {}).get("1", {}).get("simpanan", []) if typeof(db) == TYPE_DICTIONARY else []
	_semak(_qty_json(sb, "item_0003") == [3, 14],
		"MP14: fail beg_server.json simpan [3,14]")
	dp = _baca_json("pemain_inventori.json")
	sp_json = dp.get(EMAIL, []) if typeof(dp) == TYPE_DICTIONARY else []
	_semak(_qty_json(sp_json, "item_0003").is_empty(),
		"MP15: fail pemain_inventori.json tolak silica yang digabung")
	_semak(_lepas_seret(bag_panel, bag_panel.grid_kapal, "item_0003", 3,
		bag_panel.grid_kapal, "item_0003", 14), "MP16: cari slot same-grid Bag MP")
	var ok_bag2: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(beg.get("simpanan"), "item_0003") == [17])
	_semak(ok_bag2, "MP17: Bag same-grid merge 3+14 = 17")
	beg.call("_tutup_panel")
	await _tunggu(120)

	# --- STORAGE panel MP ---
	var storage := _storage_dekat(POS_STOR)
	if storage == null:
		_semak(false, "MP18: node storage server wujud")
		return
	storage.menu_ui.show()
	await _letak_pemain(pemain, POS_STOR + Vector2(-25.0, 25.0))
	await _tunggu(150)
	storage.call("_kemas_kini_senarai")
	await _tunggu(100)
	_semak(_lepas_seret(storage, storage.grid_beg, "item_0001", 8,
		storage.grid_simpanan, "item_0001", 6), "MP18: cari slot Storage MP")
	var ok_st: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(storage.simpanan, "item_0001") == [5, 14] and _kuantiti_entri(_senarai_inv(), "item_0001").is_empty())
	_semak(ok_st, "MP19: Player->Storage merge jadi [5,14]")
	await _tunggu(150)
	var ds = _baca_json("storage_state.json")
	var ss_st = []
	if typeof(ds) == TYPE_ARRAY and not (ds as Array).is_empty() and typeof(ds[0]) == TYPE_DICTIONARY:
		ss_st = (ds[0] as Dictionary).get("simpanan", [])
	_semak(_qty_json(ss_st, "item_0001") == [5, 14],
		"MP20: fail storage_state.json simpan [5,14]")
	dp = _baca_json("pemain_inventori.json")
	sp_json = dp.get(EMAIL, []) if typeof(dp) == TYPE_DICTIONARY else []
	_semak(_qty_json(sp_json, "item_0001").is_empty(),
		"MP21: fail pemain_inventori.json tolak ore yang digabung")
	_semak(_lepas_seret(storage, storage.grid_simpanan, "item_0001", 5,
		storage.grid_simpanan, "item_0001", 14), "MP22: cari slot same-grid Storage MP")
	var ok_st2: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(storage.simpanan, "item_0001") == [19])
	_semak(ok_st2, "MP23: Storage same-grid merge 5+14 = 19")
	storage.menu_ui.hide()
	await _tunggu(120)

	# --- PLAYER panel MP (same-grid) ---
	var player_panel = SHIP_PANEL.new()
	add_child(player_panel)
	player_panel.sediakan(null, "pemain")
	player_panel.visible = true
	await _tunggu(120)
	_semak(_lepas_seret(player_panel, player_panel.grid_beg, "item_0002", 2,
		player_panel.grid_beg, "item_0002", 3), "MP24: cari slot Player MP")
	var ok_player: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(_senarai_inv(), "item_0002") == [5])
	_semak(ok_player, "MP25: Player same-grid merge 2+3 = 5")
	await _tunggu(150)
	dp = _baca_json("pemain_inventori.json")
	sp_json = dp.get(EMAIL, []) if typeof(dp) == TYPE_DICTIONARY else []
	_semak(_qty_json(sp_json, "item_0002") == [5],
		"MP26: fail pemain_inventori.json simpan [5]")
	player_panel.queue_free()
	await _tunggu(100)

	# --- Fallback: sasaran kosong kekal tingkah laku pindah lama ---
	await _letak_pemain(pemain, POS_KAPAL + Vector2(0.0, 20.0))
	await _tunggu(700)
	kapal.call("buka_panel_inventori")
	await _tunggu(150)
	ship_panel = kapal.get("_panel_inventori")
	if ship_panel != null:
		_semak(_lepas_seret_kosong(ship_panel, ship_panel.grid_beg, "item_0010", 1, ship_panel.grid_kapal),
			"MP27: cari slot kosong Ship MP")
		var ok_empty: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(kapal.get("simpanan"), "item_0010") == [1] and _kuantiti_entri(_senarai_inv(), "item_0010").is_empty())
		_semak(ok_empty, "MP28: sasaran kosong pindah macam biasa")
		await _tunggu(150)
		dk = _baca_json("kapal_server.json")
		sk_kapal = dk.get("kapal", {}).get("1", {}).get("simpanan", []) if typeof(dk) == TYPE_DICTIONARY else []
		_semak(_qty_json(sk_kapal, "item_0010") == [1],
			"MP29: fail kapal_server.json simpan item fallback")
		kapal.call("_tutup_panel_inventori")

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
		_uji_helper()
		await _uji_sp()
	NetworkManager.aktif = net_aktif
	print("MOD=%s LULUS=%s" % [MODE.to_upper(), str(lulus)])
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
