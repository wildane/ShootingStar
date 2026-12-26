extends Node2D

## Ujian headless: semua pindah inventori ikut baki berat destinasi.
## Player had 1000; Ship had 10000 termasuk inventori pemain.
## Meliputi kes tepat, pecahan (2.5 -> 2), baki 0 dan sudah lebih had untuk
## Ship <-> Player, Storage <-> Player dan Shipping Bag -> Player (SP),
## serta logik server MP yang sama (_kapal_pindah, _beg_ambil, _storage_aksi).
## Setiap drag (termasuk selepas UI ditutup dan dibuka semula) dihadkan oleh
## had berat destinasi; lebihan kekal di sumber.
## Fail data server sebenar disandarkan dan dipulihkan di akhir ujian.

const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const STORAGE_SCENE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")

const ID_ORE := "item_0001"   # Basic Iron Ore, berat 2
const ID_STEEL := "item_0009" # Steel, berat 3
const ID_SILICA := "item_0003" # Raw Silica, berat 1
const ID_DRONE := "drone_ringan" # Mk I Combat Drone, non-stack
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
		var e = _cari(id)
		return int(e.get("kuantiti", 0)) if e != null else 0
	func tambah_simpanan(data: Dictionary, banyak: int = 1) -> int:
		var e = _cari(str(data.get("id", "")))
		if e == null:
			var baru: Dictionary = {"id": str(data.get("id", "")), "nama": str(data.get("nama", "Item")),
				"ikon": data.get("ikon"), "ikon_path": str(data.get("ikon_path", "")),
				"scene_path": str(data.get("scene_path", "")), "kuantiti": 0}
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
		var ada := int(ed.get("kuantiti", 0))
		var ambil := mini(ada, banyak)
		ed["kuantiti"] = ada - ambil
		if int(ed["kuantiti"]) <= 0:
			simpanan.erase(ed)
		return ambil

var lulus: bool = true
var _sandaran: Dictionary = {}

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _item(id: String, nama: String, q: int) -> Dictionary:
	return {"id": id, "nama": nama, "ikon": null, "ikon_path": "",
		"scene_path": "", "kuantiti": q}

func _ore(q: int) -> Dictionary:
	return _item(ID_ORE, "Basic Iron Ore", q)

func _steel(q: int) -> Dictionary:
	return _item(ID_STEEL, "Steel", q)

func _silica(q: int) -> Dictionary:
	return _item(ID_SILICA, "Raw Silica", q)

func _typed(senarai: Array) -> Array[Dictionary]:
	var hasil: Array[Dictionary] = []
	for e in senarai:
		hasil.append(e)
	return hasil

func _inv() -> Node:
	return get_node("/root/InventoryManager")

func _set_inv(senarai: Array) -> void:
	var inv := _inv()
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))

func _jumlah(senarai: Array, id: String) -> int:
	var n := 0
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n

func _berat_inv() -> float:
	return StatusPemainRef.berat_senarai(_inv().senarai_barang)

func _srv_item(id: String, nama: String, q: int) -> Dictionary:
	return {"id": id, "nama": nama, "ikon_path": "", "scene_path": "", "kuantiti": q}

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

func _jalan() -> void:
	await get_tree().process_frame
	_semak_helper()
	await _uji_kapal_pemain_sp()
	await _uji_beg_pemain_sp()
	await _uji_storage_pemain_sp()
	await _uji_tutup_buka_berulang()
	await _uji_server_mp()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)

# ==========================================================
# HELPER KONGSI
# ==========================================================
func _semak_helper() -> void:
	var K := Callable(StatusPemainRef, "kuantiti_ikut_baki_berat")
	_semak(int(K.call(90.0, 100.0, ID_ORE, 10)) == 5,
		"H1: tepat - pemain 90/100, ore 2/unit -> 5 unit")
	_semak(int(K.call(95.0, 100.0, ID_ORE, 10)) == 2,
		"H2: pecahan - baki 10 kira 2.5 unit -> 2 unit sahaja")
	_semak(int(K.call(100.0, 100.0, ID_ORE, 10)) == 0,
		"H3: baki 0 -> tiada unit dipindah")
	_semak(int(K.call(105.0, 100.0, ID_ORE, 10)) == 0,
		"H4: sudah lebih had -> tiada unit dipindah")
	_semak(int(K.call(10.0, 100.0, ID_ORE, 10)) == 10,
		"H5: baki cukup -> semua diminta dipindah")
	_semak(int(K.call(999.0, 0.0, ID_ORE, 10)) == 10,
		"H6: destinasi tiada had (Storage/Bag) -> semua dipindah")
	_semak(int(K.call(495.0, 500.0, ID_ORE, 10)) == 2,
		"H7: kapal 495/500, baki 5 -> 2 unit (2.5 dibundar bawah)")

# ==========================================================
# SP: SHIP <-> PLAYER
# ==========================================================
func _uji_kapal_pemain_sp() -> void:
	var kapal := KapalPalsu.new()
	add_child(kapal)
	var panel = SHIP_PANEL.new()
	add_child(panel)
	panel.sediakan(kapal, "kapal")
	await get_tree().process_frame

	# Ship -> Player: semua muat.
	_set_inv([_steel(10)]) # 30
	kapal.simpanan = _typed([_ore(10)])
	panel.call("_ambil", kapal.simpanan[0])
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 10
		and kapal.bilangan_simpanan(ID_ORE) == 0
		and is_equal_approx(_berat_inv(), 50.0),
		"K1: Ship->Player semua muat -> 10 ore penuh")

	# Ship -> Player: pecahan (baki 100, ore 2/unit -> 50).
	_set_inv([_steel(300)]) # 900
	kapal.simpanan = _typed([_ore(50)])
	panel.call("_ambil", kapal.simpanan[0])
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 50
		and kapal.bilangan_simpanan(ID_ORE) == 0
		and is_equal_approx(_berat_inv(), 1000.0),
		"K2: Ship->Player semua muat bila baki 100 -> 50 ore")

	# Ship -> Player: baki cukup 25 unit -> 25 unit sahaja.
	_set_inv([_steel(310), _ore(10)]) # 930 + 20 = 950
	kapal.simpanan = _typed([_ore(50)])
	panel.call("_ambil", kapal.simpanan[0])
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 35
		and kapal.bilangan_simpanan(ID_ORE) == 25
		and is_equal_approx(_berat_inv(), 1000.0),
		"K3: Ship->Player baki 50 -> 25 ore, 25 kekal di kapal")
	# Drag kedua stack yang sama: had berat kekal dikenakan.
	panel.call("_ambil", kapal.simpanan[0])
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 35
		and kapal.bilangan_simpanan(ID_ORE) == 25
		and is_equal_approx(_berat_inv(), 1000.0),
		"K3b: drag kedua Ship->Player terhad pada had, baki 25 kekal di kapal")

	# Ship -> Player: baki 0.
	_set_inv([_steel(300), _ore(50)]) # 1000
	kapal.simpanan = _typed([_ore(50)])
	panel.call("_ambil", kapal.simpanan[0])
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 50
		and kapal.bilangan_simpanan(ID_ORE) == 50,
		"K4: Ship->Player baki 0 -> tiada transfer")
	panel.call("_ambil", kapal.simpanan[0])
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 50
		and kapal.bilangan_simpanan(ID_ORE) == 50
		and is_equal_approx(_berat_inv(), 1000.0),
		"K4b: drag kedua Ship->Player bila penuh -> tiada transfer")

	# Ship -> Player: sudah lebih had.
	_set_inv([_steel(300), _ore(70)]) # 1040
	kapal.simpanan = _typed([_ore(50)])
	panel.call("_ambil", kapal.simpanan[0])
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 70
		and kapal.bilangan_simpanan(ID_ORE) == 50,
		"K5: Ship->Player lebih had -> tiada transfer")
	panel.call("_ambil", kapal.simpanan[0])
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 70
		and kapal.bilangan_simpanan(ID_ORE) == 50
		and is_equal_approx(_berat_inv(), 1040.0),
		"K5b: drag kedua Ship->Player lebih had -> tiada transfer")

	# Double-tap 1 unit: muat 1 bila baki cukup, 0 bila penuh.
	_set_inv([_steel(330), _silica(8)]) # 990 + 8 = 998
	kapal.simpanan = _typed([_ore(10)])
	panel.call("_pindah_satu", kapal.simpanan[0], true)
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 1
		and kapal.bilangan_simpanan(ID_ORE) == 9 and is_equal_approx(_berat_inv(), 1000.0),
		"K6: double-tap 1 unit muat -> 1 ore berpindah (998 -> 1000)")
	panel.call("_pindah_satu", kapal.simpanan[0], true)
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 1
		and kapal.bilangan_simpanan(ID_ORE) == 9,
		"K7: double-tap 1 unit bila penuh 1000 -> tiada transfer")

	# Player -> Ship: semua muat (kapal kosong).
	_set_inv([_ore(10)]) # 20
	kapal.simpanan = _typed([])
	panel.call("_simpan", {"id": ID_ORE})
	_semak(kapal.bilangan_simpanan(ID_ORE) == 10
		and _jumlah(_inv().senarai_barang, ID_ORE) == 0,
		"K8: Player->Ship semua muat -> 10 ore penuh")

	# Player -> Ship: pecahan. Ship 7800 + player 1900 = 9700, baki 300 -> 150 ore.
	_set_inv([_steel(500), _ore(200)]) # 1500 + 400 = 1900
	kapal.simpanan = _typed([_steel(2600)]) # 7800
	panel.call("_simpan", {"id": ID_ORE})
	_semak(kapal.bilangan_simpanan(ID_ORE) == 150
		and _jumlah(_inv().senarai_barang, ID_ORE) == 50,
		"K9: Player->Ship baki 300 (10000 termasuk pemain) -> 150 ore sahaja")
	panel.call("_simpan", {"id": ID_ORE})
	_semak(kapal.bilangan_simpanan(ID_ORE) == 200
		and _jumlah(_inv().senarai_barang, ID_ORE) == 0
		and is_equal_approx(_berat_inv() + StatusPemainRef.berat_senarai(kapal.simpanan), 9700.0),
		"K9b: drag kedua Player->Ship baki 50 masih muat -> 200 ore, jumlah 9700")

	# Player -> Ship: baki 0 (ship 8000 + player 2000).
	_set_inv([_steel(600), _ore(100)]) # 1800 + 200 = 2000
	kapal.simpanan = _typed([_steel(2666), _silica(2)]) # 7998 + 2 = 8000
	panel.call("_simpan", {"id": ID_ORE})
	_semak(kapal.bilangan_simpanan(ID_ORE) == 0
		and _jumlah(_inv().senarai_barang, ID_ORE) == 100,
		"K10: Player->Ship baki 0 -> tiada transfer")
	panel.call("_simpan", {"id": ID_ORE})
	_semak(kapal.bilangan_simpanan(ID_ORE) == 0
		and _jumlah(_inv().senarai_barang, ID_ORE) == 100,
		"K10b: drag kedua Player->Ship bila penuh -> tiada transfer")

	# Player -> Ship: sudah lebih had (kapal 9600 + pemain 620).
	_set_inv([_steel(200), _ore(10)]) # 600 + 20 = 620
	kapal.simpanan = _typed([_steel(3200)]) # 9600 -> 10220
	panel.call("_simpan", {"id": ID_ORE})
	_semak(kapal.bilangan_simpanan(ID_ORE) == 0
		and _jumlah(_inv().senarai_barang, ID_ORE) == 10,
		"K11: Player->Ship lebih had -> tiada transfer")
	panel.call("_simpan", {"id": ID_ORE})
	_semak(kapal.bilangan_simpanan(ID_ORE) == 0
		and _jumlah(_inv().senarai_barang, ID_ORE) == 10,
		"K11b: drag kedua Player->Ship lebih had -> tiada transfer")

	# Drop All tidak terjejas walaupun pemain penuh (beg dunia tiada had berat).
	_set_inv([_steel(330), _ore(5)]) # 1000
	kapal.simpanan = _typed([_steel(4)])
	panel.call("segarkan")
	await get_tree().process_frame
	var grid = panel.get("grid_kapal")
	var slot = null
	for anak in grid.get_children():
		if anak is PanelContainer and str(anak.data.get("id", "")) == ID_STEEL:
			slot = anak
			break
	panel.set("_slot_ditekan", slot)
	panel.set("_seret_aktif", false)
	panel.set("_slot_tap_terakhir", null)
	panel.set("_masa_tap_terakhir", 0.0)
	panel.call("_selesai_tekan", Vector2.ZERO)
	panel.butang_drop_semua.pressed.emit()
	await get_tree().process_frame
	_semak(kapal.bilangan_simpanan(ID_STEEL) == 0,
		"K12: Drop All masih buang semua stack walaupun berat pemain 1000")
	panel.queue_free()
	kapal.queue_free()
	await get_tree().process_frame

# ==========================================================
# SP: SHIPPING BAG -> PLAYER
# ==========================================================
func _uji_beg_pemain_sp() -> void:
	var beg := KapalPalsu.new()
	add_child(beg)
	var panel = SHIP_PANEL.new()
	add_child(panel)
	panel.sediakan(beg, "beg")
	await get_tree().process_frame

	_set_inv([_steel(300)]) # 900
	beg.simpanan = _typed([_ore(50)])
	panel.call("_ambil", beg.simpanan[0])
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 50
		and beg.bilangan_simpanan(ID_ORE) == 0,
		"B1: Bag->Player semua muat -> 50 ore")

	_set_inv([_steel(310), _ore(10)]) # 950
	beg.simpanan = _typed([_ore(50)])
	panel.call("_ambil", beg.simpanan[0])
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 35
		and beg.bilangan_simpanan(ID_ORE) == 25,
		"B2: Bag->Player baki 50 -> 25 ore sahaja")
	panel.call("_ambil", beg.simpanan[0])
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 35
		and beg.bilangan_simpanan(ID_ORE) == 25
		and is_equal_approx(_berat_inv(), 1000.0),
		"B2b: drag kedua Bag->Player terhad pada had, baki 25 kekal")

	_set_inv([_steel(300), _ore(50)]) # 1000
	beg.simpanan = _typed([_ore(50)])
	panel.call("_ambil", beg.simpanan[0])
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 50
		and beg.bilangan_simpanan(ID_ORE) == 50,
		"B3: Bag->Player baki 0 -> tiada transfer")
	panel.call("_ambil", beg.simpanan[0])
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 50
		and beg.bilangan_simpanan(ID_ORE) == 50,
		"B3b: drag kedua Bag->Player bila penuh -> tiada transfer")

	_set_inv([_steel(300), _ore(70)]) # 1040
	beg.simpanan = _typed([_ore(50)])
	panel.call("_ambil", beg.simpanan[0])
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 70
		and beg.bilangan_simpanan(ID_ORE) == 50,
		"B4: Bag->Player lebih had -> tiada transfer")
	panel.call("_ambil", beg.simpanan[0])
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 70
		and beg.bilangan_simpanan(ID_ORE) == 50,
		"B4b: drag kedua Bag->Player lebih had -> tiada transfer")
	panel.queue_free()
	beg.queue_free()
	await get_tree().process_frame

# ==========================================================
# SP: STORAGE <-> PLAYER
# ==========================================================
func _uji_storage_pemain_sp() -> void:
	var storage = STORAGE_SCENE.instantiate()
	add_child(storage)
	storage.global_position = Vector2(2000.0, 2000.0)
	await get_tree().process_frame

	_set_inv([_steel(300)]) # 900
	storage.set("simpanan", _typed([_ore(50)]))
	storage.call("_ambil", ID_ORE)
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 50
		and int(storage.call("bilangan_storan", ID_ORE)) == 0,
		"S1: Storage->Player semua muat -> 50 ore")

	_set_inv([_steel(310), _ore(10)]) # 950
	storage.set("simpanan", _typed([_ore(50)]))
	storage.call("_ambil", ID_ORE)
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 35
		and int(storage.call("bilangan_storan", ID_ORE)) == 25,
		"S2: Storage->Player baki 50 -> 25 ore sahaja")
	storage.call("_ambil", ID_ORE)
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 35
		and int(storage.call("bilangan_storan", ID_ORE)) == 25
		and is_equal_approx(_berat_inv(), 1000.0),
		"S2b: drag kedua Storage->Player terhad pada had, baki 25 kekal")

	_set_inv([_steel(300), _ore(50)]) # 1000
	storage.set("simpanan", _typed([_ore(50)]))
	storage.call("_ambil", ID_ORE)
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 50
		and int(storage.call("bilangan_storan", ID_ORE)) == 50,
		"S3: Storage->Player baki 0 -> tiada transfer")
	storage.call("_ambil", ID_ORE)
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 50
		and int(storage.call("bilangan_storan", ID_ORE)) == 50,
		"S3b: drag kedua Storage->Player bila penuh -> tiada transfer")

	_set_inv([_steel(300), _ore(70)]) # 1040
	storage.set("simpanan", _typed([_ore(50)]))
	storage.call("_ambil", ID_ORE)
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 70
		and int(storage.call("bilangan_storan", ID_ORE)) == 50,
		"S4: Storage->Player lebih had -> tiada transfer")
	storage.call("_ambil", ID_ORE)
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 70
		and int(storage.call("bilangan_storan", ID_ORE)) == 50,
		"S4b: drag kedua Storage->Player lebih had -> tiada transfer")

	# Player -> Storage: tiada had berat storage, semua berpindah.
	_set_inv([_ore(10)]) # 20
	storage.set("simpanan", _typed([]))
	storage.call("_simpan", ID_ORE)
	_semak(int(storage.call("bilangan_storan", ID_ORE)) == 10
		and _jumlah(_inv().senarai_barang, ID_ORE) == 0,
		"S5: Player->Storage tiada had -> 10 ore penuh")

	# Single tap storage -> player ikut had sama.
	_set_inv([_steel(330), _silica(8)]) # 998
	storage.set("simpanan", _typed([_ore(10)]))
	storage.call("_pindah_satu", storage.get("simpanan")[0], true)
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 1
		and int(storage.call("bilangan_storan", ID_ORE)) == 9,
		"S6: Storage->Player double-tap 1 unit muat -> 1 ore")
	_set_inv([_steel(300), _ore(50)]) # 1000
	storage.set("simpanan", _typed([_ore(10)]))
	storage.call("_pindah_satu", storage.get("simpanan")[0], true)
	_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 50
		and int(storage.call("bilangan_storan", ID_ORE)) == 10,
		"S7: Storage->Player double-tap bila penuh -> tiada transfer")
	storage.queue_free()
	await get_tree().process_frame

# ==========================================================
# SP: TUTUP/BUKA UI BERULANG KALI (Storage, Ship, Bag)
# ==========================================================
## Setiap drag mesti ikut had berat walaupun UI ditutup, item dipindah dan UI
## dibuka semula beberapa kali. Tiada state drag lama yang terkumpul.
func _uji_tutup_buka_berulang() -> void:
	# Storage -> Player: buka/tutup UI 3 kali, drag setiap kali.
	var storage = STORAGE_SCENE.instantiate()
	add_child(storage)
	storage.global_position = Vector2(2500.0, 2500.0)
	await get_tree().process_frame
	var menu_ui := storage.get_node_or_null("CanvasLayer/MenuUI") as CanvasItem
	_semak(menu_ui != null, "R0: menu UI Storage ada")
	for kitaran in 3:
		if menu_ui != null:
			menu_ui.show()
		_set_inv([_steel(310), _ore(10)]) # 930 + 20 = 950
		storage.set("simpanan", _typed([_ore(50)]))
		storage.call("_ambil", storage.get("simpanan")[0], true)
		_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 35
			and int(storage.call("bilangan_storan", ID_ORE)) == 25
			and is_equal_approx(_berat_inv(), 1000.0),
			"R1.%d: Storage->Player drag ikut had -> 25 ore, baki 25" % kitaran)
		storage.call("_ambil", storage.get("simpanan")[0], true)
		_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 35
			and int(storage.call("bilangan_storan", ID_ORE)) == 25
			and is_equal_approx(_berat_inv(), 1000.0),
			"R2.%d: drag kedua bila penuh -> tiada transfer" % kitaran)
		# Pindah item ke tempat lain dan tutup UI.
		_set_inv([_ore(35)])
		if menu_ui != null:
			menu_ui.hide()
		await get_tree().process_frame
		# Buka semula dan drag bila pemain penuh: masih tidak boleh melebihi had.
		if menu_ui != null:
			menu_ui.show()
		_set_inv([_steel(300), _ore(50)]) # 900 + 100 = 1000
		storage.call("_ambil", storage.get("simpanan")[0], true)
		_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 50
			and int(storage.call("bilangan_storan", ID_ORE)) == 25
			and is_equal_approx(_berat_inv(), 1000.0),
			"R3.%d: buka semula UI drag bila penuh -> tiada transfer" % kitaran)
		if menu_ui != null:
			menu_ui.hide()
		await get_tree().process_frame
	storage.queue_free()
	await get_tree().process_frame

	# Ship -> Player: buka/tutup panel 3 kali.
	var kapal := KapalPalsu.new()
	add_child(kapal)
	var panel = SHIP_PANEL.new()
	add_child(panel)
	panel.sediakan(kapal, "kapal")
	await get_tree().process_frame
	for kitaran in 3:
		panel.show_inventory()
		_set_inv([_steel(310), _ore(10)])
		kapal.simpanan = _typed([_ore(50)])
		panel.call("_ambil", kapal.simpanan[0], true)
		_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 35
			and kapal.bilangan_simpanan(ID_ORE) == 25
			and is_equal_approx(_berat_inv(), 1000.0),
			"R4.%d: Ship->Player drag ikut had -> 25 ore, baki 25" % kitaran)
		panel.call("_ambil", kapal.simpanan[0], true)
		_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 35
			and kapal.bilangan_simpanan(ID_ORE) == 25
			and is_equal_approx(_berat_inv(), 1000.0),
			"R5.%d: Ship->Player drag kedua bila penuh -> tiada transfer" % kitaran)
		panel.call("_on_tutup")
		panel.hide()
		await get_tree().process_frame
	panel.queue_free()
	await get_tree().process_frame

	# Bag -> Player: buka/tutup panel 3 kali.
	var beg := KapalPalsu.new()
	add_child(beg)
	var panel_beg = SHIP_PANEL.new()
	add_child(panel_beg)
	panel_beg.sediakan(beg, "beg")
	await get_tree().process_frame
	for kitaran in 3:
		panel_beg.show_inventory()
		_set_inv([_steel(310), _ore(10)])
		beg.simpanan = _typed([_ore(50)])
		panel_beg.call("_ambil", beg.simpanan[0], true)
		_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 35
			and beg.bilangan_simpanan(ID_ORE) == 25
			and is_equal_approx(_berat_inv(), 1000.0),
			"R6.%d: Bag->Player drag ikut had -> 25 ore, baki 25" % kitaran)
		panel_beg.call("_ambil", beg.simpanan[0], true)
		_semak(_jumlah(_inv().senarai_barang, ID_ORE) == 35
			and beg.bilangan_simpanan(ID_ORE) == 25
			and is_equal_approx(_berat_inv(), 1000.0),
			"R7.%d: Bag->Player drag kedua bila penuh -> tiada transfer" % kitaran)
		panel_beg.call("_on_tutup")
		panel_beg.hide()
		await get_tree().process_frame
	panel_beg.queue_free()
	beg.queue_free()
	await get_tree().process_frame

# ==========================================================
# MP: LOGIK SERVER YANG SAMA
# ==========================================================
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

func _srv_jumlah(srv, email: String, id: String) -> int:
	return _jumlah(srv.call("_konteks_inventori_email", email), id)

func _srv_kapal_jumlah(srv, id: String) -> int:
	var k = (srv.get("_kapal") as Dictionary).get(1, {})
	return _jumlah(k.get("simpanan", []), id)

## Item non-stack MP: drag jumlah=1 hanya pindah 1 slot, bukan semua unit sama
## jenis. Double-tap (drag=false) juga 1 unit.
func _uji_server_mp_nonstack(srv, email: String) -> void:
	# Ship -> Player: 2 slot Mk I Combat Drone, drag 1 pindah 1 sahaja.
	_srv_pasang(srv, email, [])
	_srv_set_kapal(srv, email, [_srv_item(ID_DRONE, "Mk I Combat Drone", 1), _srv_item(ID_DRONE, "Mk I Combat Drone", 1)])
	srv.call("_kapal_pindah", 7, {"kapal": 1, "id": ID_DRONE, "jumlah": 1, "arah": "ke_beg", "drag": true})
	_semak(_srv_jumlah(srv, email, ID_DRONE) == 1 and _srv_kapal_jumlah(srv, ID_DRONE) == 1,
		"MN1: MP drag Ship->Player non-stack pindah 1 unit sahaja")
	srv.call("_kapal_pindah", 7, {"kapal": 1, "id": ID_DRONE, "jumlah": 1, "arah": "ke_beg", "drag": true})
	_semak(_srv_jumlah(srv, email, ID_DRONE) == 2 and _srv_kapal_jumlah(srv, ID_DRONE) == 0,
		"MN2: MP drag kedua Ship->Player non-stack pindah baki 1 unit")
	_srv_pasang(srv, email, [])
	_srv_set_kapal(srv, email, [_srv_item(ID_DRONE, "Mk I Combat Drone", 1), _srv_item(ID_DRONE, "Mk I Combat Drone", 1)])
	srv.call("_kapal_pindah", 7, {"kapal": 1, "id": ID_DRONE, "jumlah": 1, "arah": "ke_beg", "drag": false})
	_semak(_srv_jumlah(srv, email, ID_DRONE) == 1 and _srv_kapal_jumlah(srv, ID_DRONE) == 1,
		"MN3: MP double-tap Ship->Player non-stack pindah 1 unit")

	# Player -> Ship: 2 slot Mk I Combat Drone, drag 1 pindah 1 sahaja.
	_srv_pasang(srv, email, [_srv_item(ID_DRONE, "Mk I Combat Drone", 1), _srv_item(ID_DRONE, "Mk I Combat Drone", 1)])
	_srv_set_kapal(srv, email, [])
	srv.call("_kapal_pindah", 7, {"kapal": 1, "id": ID_DRONE, "jumlah": 1, "arah": "ke_kapal", "drag": true})
	_semak(_srv_jumlah(srv, email, ID_DRONE) == 1 and _srv_kapal_jumlah(srv, ID_DRONE) == 1,
		"MN4: MP drag Player->Ship non-stack pindah 1 unit sahaja")

	# Storage: drag simpan & ambil non-stack 1 unit.
	_srv_pasang(srv, email, [_srv_item(ID_DRONE, "Mk I Combat Drone", 1), _srv_item(ID_DRONE, "Mk I Combat Drone", 1)])
	srv.set("_storage", [{"x": 0.0, "y": 0.0, "hp": 10, "simpanan": []}])
	srv.call("_storage_aksi", 7, {"x": 0.0, "y": 0.0, "aksi": "simpan", "id": ID_DRONE, "jumlah": 1, "drag": true})
	var st_simpan: Array = ((srv.get("_storage") as Array)[0] as Dictionary).get("simpanan", [])
	_semak(_srv_jumlah(srv, email, ID_DRONE) == 1 and _jumlah(st_simpan, ID_DRONE) == 1,
		"MN5: MP drag Player->Storage non-stack pindah 1 unit sahaja")
	_srv_pasang(srv, email, [])
	srv.set("_storage", [{"x": 0.0, "y": 0.0, "hp": 10,
		"simpanan": [_srv_item(ID_DRONE, "Mk I Combat Drone", 1), _srv_item(ID_DRONE, "Mk I Combat Drone", 1)]}])
	srv.call("_storage_aksi", 7, {"x": 0.0, "y": 0.0, "aksi": "ambil", "id": ID_DRONE, "jumlah": 1, "drag": true})
	st_simpan = ((srv.get("_storage") as Array)[0] as Dictionary).get("simpanan", [])
	_semak(_srv_jumlah(srv, email, ID_DRONE) == 1 and _jumlah(st_simpan, ID_DRONE) == 1,
		"MN6: MP drag Storage->Player non-stack pindah 1 unit sahaja")

	# Bag -> Player: drag 1 unit daripada 2 slot Mk I Combat Drone.
	_srv_pasang(srv, email, [])
	var beg_satu = srv.call("_beg_norm", {
		"x": 0.0, "y": 0.0,
		"simpanan": [_srv_item(ID_DRONE, "Mk I Combat Drone", 1), _srv_item(ID_DRONE, "Mk I Combat Drone", 1)]}, 1)
	srv.set("_beg", {"1": beg_satu})
	srv.call("_beg_ambil", 7, {"beg": 1, "id": ID_DRONE, "jumlah": 1, "drag": true})
	var beg_simpan = ((srv.get("_beg") as Dictionary)["1"] as Dictionary).get("simpanan", [])
	_semak(_srv_jumlah(srv, email, ID_DRONE) == 1 and _jumlah(beg_simpan, ID_DRONE) == 1,
		"MN7: MP drag Bag->Player non-stack pindah 1 unit sahaja")

func _uji_server_mp() -> void:
	_sandaran_fail_server()
	var srv = load("res://server/server_storage.gd").new()
	var email := "ujiberat@shootingstar.test"

	# --- Ship -> Player (ke_beg) ---
	_srv_pasang(srv, email, [_srv_item(ID_STEEL, "Steel", 300)])
	_srv_set_kapal(srv, email, [_srv_item(ID_ORE, "Basic Iron Ore", 50)])
	srv.call("_kapal_pindah", 7, {"kapal": 1, "id": ID_ORE, "jumlah": 50, "arah": "ke_beg"})
	_semak(_srv_jumlah(srv, email, ID_ORE) == 50 and _srv_kapal_jumlah(srv, ID_ORE) == 0,
		"M1: MP Ship->Player semua muat -> 50 ore")

	_srv_pasang(srv, email, [_srv_item(ID_STEEL, "Steel", 310), _srv_item(ID_ORE, "Basic Iron Ore", 10)])
	_srv_set_kapal(srv, email, [_srv_item(ID_ORE, "Basic Iron Ore", 50)])
	srv.call("_kapal_pindah", 7, {"kapal": 1, "id": ID_ORE, "jumlah": 50, "arah": "ke_beg"})
	_semak(_srv_jumlah(srv, email, ID_ORE) == 35 and _srv_kapal_jumlah(srv, ID_ORE) == 25,
		"M2: MP Ship->Player baki 50 -> 25 ore")
	srv.call("_kapal_pindah", 7, {"kapal": 1, "id": ID_ORE, "jumlah": 50, "arah": "ke_beg"})
	_semak(_srv_jumlah(srv, email, ID_ORE) == 35 and _srv_kapal_jumlah(srv, ID_ORE) == 25,
		"M2b: drag kedua MP Ship->Player terhad pada had, baki 25 kekal")

	_srv_pasang(srv, email, [_srv_item(ID_STEEL, "Steel", 300), _srv_item(ID_ORE, "Basic Iron Ore", 50)])
	_srv_set_kapal(srv, email, [_srv_item(ID_ORE, "Basic Iron Ore", 50)])
	srv.call("_kapal_pindah", 7, {"kapal": 1, "id": ID_ORE, "jumlah": 50, "arah": "ke_beg"})
	_semak(_srv_jumlah(srv, email, ID_ORE) == 50 and _srv_kapal_jumlah(srv, ID_ORE) == 50,
		"M3: MP Ship->Player baki 0 -> tiada transfer")
	srv.call("_kapal_pindah", 7, {"kapal": 1, "id": ID_ORE, "jumlah": 50, "arah": "ke_beg"})
	_semak(_srv_jumlah(srv, email, ID_ORE) == 50 and _srv_kapal_jumlah(srv, ID_ORE) == 50,
		"M3b: drag kedua MP Ship->Player bila penuh -> tiada transfer")

	_srv_pasang(srv, email, [_srv_item(ID_STEEL, "Steel", 300), _srv_item(ID_ORE, "Basic Iron Ore", 70)])
	_srv_set_kapal(srv, email, [_srv_item(ID_ORE, "Basic Iron Ore", 50)])
	srv.call("_kapal_pindah", 7, {"kapal": 1, "id": ID_ORE, "jumlah": 50, "arah": "ke_beg"})
	_semak(_srv_jumlah(srv, email, ID_ORE) == 70 and _srv_kapal_jumlah(srv, ID_ORE) == 50,
		"M4: MP Ship->Player lebih had -> tiada transfer")
	srv.call("_kapal_pindah", 7, {"kapal": 1, "id": ID_ORE, "jumlah": 50, "arah": "ke_beg"})
	_semak(_srv_jumlah(srv, email, ID_ORE) == 70 and _srv_kapal_jumlah(srv, ID_ORE) == 50,
		"M4b: drag kedua MP Ship->Player lebih had -> tiada transfer")

	# --- Player -> Ship (ke_kapal) ---
	_srv_pasang(srv, email, [_srv_item(ID_ORE, "Basic Iron Ore", 10)])
	_srv_set_kapal(srv, email, [])
	srv.call("_kapal_pindah", 7, {"kapal": 1, "id": ID_ORE, "jumlah": 10, "arah": "ke_kapal"})
	_semak(_srv_jumlah(srv, email, ID_ORE) == 0 and _srv_kapal_jumlah(srv, ID_ORE) == 10,
		"M5: MP Player->Ship semua muat -> 10 ore")

	_srv_pasang(srv, email, [_srv_item(ID_STEEL, "Steel", 500), _srv_item(ID_ORE, "Basic Iron Ore", 200)])
	_srv_set_kapal(srv, email, [_srv_item(ID_STEEL, "Steel", 2600)])
	srv.call("_kapal_pindah", 7, {"kapal": 1, "id": ID_ORE, "jumlah": 200, "arah": "ke_kapal"})
	_semak(_srv_jumlah(srv, email, ID_ORE) == 50 and _srv_kapal_jumlah(srv, ID_ORE) == 150,
		"M6: MP Player->Ship baki 300 -> 150 ore sahaja")
	srv.call("_kapal_pindah", 7, {"kapal": 1, "id": ID_ORE, "jumlah": 50, "arah": "ke_kapal"})
	_semak(_srv_jumlah(srv, email, ID_ORE) == 0 and _srv_kapal_jumlah(srv, ID_ORE) == 200,
		"M6b: drag kedua MP Player->Ship baki 50 masih muat -> 200 ore")

	_srv_pasang(srv, email, [_srv_item(ID_STEEL, "Steel", 600), _srv_item(ID_ORE, "Basic Iron Ore", 100)])
	_srv_set_kapal(srv, email, [_srv_item(ID_STEEL, "Steel", 2666), _srv_item(ID_SILICA, "Raw Silica", 2)])
	srv.call("_kapal_pindah", 7, {"kapal": 1, "id": ID_ORE, "jumlah": 100, "arah": "ke_kapal"})
	_semak(_srv_jumlah(srv, email, ID_ORE) == 100 and _srv_kapal_jumlah(srv, ID_ORE) == 0,
		"M7: MP Player->Ship baki 0 -> tiada transfer")
	srv.call("_kapal_pindah", 7, {"kapal": 1, "id": ID_ORE, "jumlah": 100, "arah": "ke_kapal"})
	_semak(_srv_jumlah(srv, email, ID_ORE) == 100 and _srv_kapal_jumlah(srv, ID_ORE) == 0,
		"M7b: drag kedua MP Player->Ship bila penuh -> tiada transfer")

	_srv_pasang(srv, email, [_srv_item(ID_STEEL, "Steel", 200), _srv_item(ID_ORE, "Basic Iron Ore", 10)])
	_srv_set_kapal(srv, email, [_srv_item(ID_STEEL, "Steel", 3200)])
	srv.call("_kapal_pindah", 7, {"kapal": 1, "id": ID_ORE, "jumlah": 10, "arah": "ke_kapal"})
	_semak(_srv_jumlah(srv, email, ID_ORE) == 10 and _srv_kapal_jumlah(srv, ID_ORE) == 0,
		"M8: MP Player->Ship lebih had -> tiada transfer")
	srv.call("_kapal_pindah", 7, {"kapal": 1, "id": ID_ORE, "jumlah": 10, "arah": "ke_kapal"})
	_semak(_srv_jumlah(srv, email, ID_ORE) == 10 and _srv_kapal_jumlah(srv, ID_ORE) == 0,
		"M8b: drag kedua MP Player->Ship lebih had -> tiada transfer")

	# --- Shipping Bag -> Player ---
	var beg_satu: Dictionary = srv.call("_beg_norm", {
		"x": 0.0, "y": 0.0, "simpanan": [_srv_item(ID_ORE, "Basic Iron Ore", 50)]}, 1)
	_srv_pasang(srv, email, [_srv_item(ID_STEEL, "Steel", 300)])
	srv.set("_beg", {"1": beg_satu})
	srv.call("_beg_ambil", 7, {"beg": 1, "id": ID_ORE, "jumlah": 50})
	var beg_simpan: Array = ((srv.get("_beg") as Dictionary)["1"] as Dictionary).get("simpanan", [])
	_semak(_srv_jumlah(srv, email, ID_ORE) == 50 and _jumlah(beg_simpan, ID_ORE) == 0,
		"M9: MP Bag->Player semua muat -> 50 ore")

	beg_satu = srv.call("_beg_norm", {
		"x": 0.0, "y": 0.0, "simpanan": [_srv_item(ID_ORE, "Basic Iron Ore", 50)]}, 1)
	_srv_pasang(srv, email, [_srv_item(ID_STEEL, "Steel", 310), _srv_item(ID_ORE, "Basic Iron Ore", 10)])
	srv.set("_beg", {"1": beg_satu})
	srv.call("_beg_ambil", 7, {"beg": 1, "id": ID_ORE, "jumlah": 50})
	beg_simpan = ((srv.get("_beg") as Dictionary)["1"] as Dictionary).get("simpanan", [])
	_semak(_srv_jumlah(srv, email, ID_ORE) == 35 and _jumlah(beg_simpan, ID_ORE) == 25,
		"M10: MP Bag->Player baki 50 -> 25 ore")
	srv.call("_beg_ambil", 7, {"beg": 1, "id": ID_ORE, "jumlah": 50})
	beg_simpan = ((srv.get("_beg") as Dictionary)["1"] as Dictionary).get("simpanan", [])
	_semak(_srv_jumlah(srv, email, ID_ORE) == 35 and _jumlah(beg_simpan, ID_ORE) == 25,
		"M10b: drag kedua MP Bag->Player terhad pada had, baki 25 kekal")

	beg_satu = srv.call("_beg_norm", {
		"x": 0.0, "y": 0.0, "simpanan": [_srv_item(ID_ORE, "Basic Iron Ore", 50)]}, 1)
	_srv_pasang(srv, email, [_srv_item(ID_STEEL, "Steel", 300), _srv_item(ID_ORE, "Basic Iron Ore", 50)])
	srv.set("_beg", {"1": beg_satu})
	srv.call("_beg_ambil", 7, {"beg": 1, "id": ID_ORE, "jumlah": 50})
	beg_simpan = ((srv.get("_beg") as Dictionary)["1"] as Dictionary).get("simpanan", [])
	_semak(_srv_jumlah(srv, email, ID_ORE) == 50 and _jumlah(beg_simpan, ID_ORE) == 50,
		"M11: MP Bag->Player baki 0 -> tiada transfer")
	srv.call("_beg_ambil", 7, {"beg": 1, "id": ID_ORE, "jumlah": 50})
	beg_simpan = ((srv.get("_beg") as Dictionary)["1"] as Dictionary).get("simpanan", [])
	_semak(_srv_jumlah(srv, email, ID_ORE) == 50 and _jumlah(beg_simpan, ID_ORE) == 50,
		"M11b: drag kedua MP Bag->Player bila penuh -> tiada transfer")

	beg_satu = srv.call("_beg_norm", {
		"x": 0.0, "y": 0.0, "simpanan": [_srv_item(ID_ORE, "Basic Iron Ore", 50)]}, 1)
	_srv_pasang(srv, email, [_srv_item(ID_STEEL, "Steel", 300), _srv_item(ID_ORE, "Basic Iron Ore", 70)])
	srv.set("_beg", {"1": beg_satu})
	srv.call("_beg_ambil", 7, {"beg": 1, "id": ID_ORE, "jumlah": 50})
	beg_simpan = ((srv.get("_beg") as Dictionary)["1"] as Dictionary).get("simpanan", [])
	_semak(_srv_jumlah(srv, email, ID_ORE) == 70 and _jumlah(beg_simpan, ID_ORE) == 50,
		"M12: MP Bag->Player lebih had -> tiada transfer")
	srv.call("_beg_ambil", 7, {"beg": 1, "id": ID_ORE, "jumlah": 50})
	beg_simpan = ((srv.get("_beg") as Dictionary)["1"] as Dictionary).get("simpanan", [])
	_semak(_srv_jumlah(srv, email, ID_ORE) == 70 and _jumlah(beg_simpan, ID_ORE) == 50,
		"M12b: drag kedua MP Bag->Player lebih had -> tiada transfer")

	# --- Storage -> Player dan Player -> Storage ---
	var st_satu := {"x": 0.0, "y": 0.0, "hp": 10,
		"simpanan": [_srv_item(ID_ORE, "Basic Iron Ore", 50)]}
	_srv_pasang(srv, email, [_srv_item(ID_STEEL, "Steel", 300)])
	srv.set("_storage", [st_satu])
	srv.call("_storage_aksi", 7, {"x": 0.0, "y": 0.0, "aksi": "ambil", "id": ID_ORE, "jumlah": -1})
	var st_simpan: Array = ((srv.get("_storage") as Array)[0] as Dictionary).get("simpanan", [])
	_semak(_srv_jumlah(srv, email, ID_ORE) == 50 and _jumlah(st_simpan, ID_ORE) == 0,
		"M13: MP Storage->Player semua muat -> 50 ore")

	st_satu = {"x": 0.0, "y": 0.0, "hp": 10,
		"simpanan": [_srv_item(ID_ORE, "Basic Iron Ore", 50)]}
	_srv_pasang(srv, email, [_srv_item(ID_STEEL, "Steel", 310), _srv_item(ID_ORE, "Basic Iron Ore", 10)])
	srv.set("_storage", [st_satu])
	srv.call("_storage_aksi", 7, {"x": 0.0, "y": 0.0, "aksi": "ambil", "id": ID_ORE, "jumlah": -1})
	st_simpan = ((srv.get("_storage") as Array)[0] as Dictionary).get("simpanan", [])
	_semak(_srv_jumlah(srv, email, ID_ORE) == 35 and _jumlah(st_simpan, ID_ORE) == 25,
		"M14: MP Storage->Player baki 50 -> 25 ore")
	srv.call("_storage_aksi", 7, {"x": 0.0, "y": 0.0, "aksi": "ambil", "id": ID_ORE, "jumlah": -1})
	st_simpan = ((srv.get("_storage") as Array)[0] as Dictionary).get("simpanan", [])
	_semak(_srv_jumlah(srv, email, ID_ORE) == 35 and _jumlah(st_simpan, ID_ORE) == 25,
		"M14b: drag kedua MP Storage->Player terhad pada had, baki 25 kekal")

	st_satu = {"x": 0.0, "y": 0.0, "hp": 10,
		"simpanan": [_srv_item(ID_ORE, "Basic Iron Ore", 50)]}
	_srv_pasang(srv, email, [_srv_item(ID_STEEL, "Steel", 300), _srv_item(ID_ORE, "Basic Iron Ore", 50)])
	srv.set("_storage", [st_satu])
	srv.call("_storage_aksi", 7, {"x": 0.0, "y": 0.0, "aksi": "ambil", "id": ID_ORE, "jumlah": -1})
	st_simpan = ((srv.get("_storage") as Array)[0] as Dictionary).get("simpanan", [])
	_semak(_srv_jumlah(srv, email, ID_ORE) == 50 and _jumlah(st_simpan, ID_ORE) == 50,
		"M15: MP Storage->Player baki 0 -> tiada transfer")
	srv.call("_storage_aksi", 7, {"x": 0.0, "y": 0.0, "aksi": "ambil", "id": ID_ORE, "jumlah": -1})
	st_simpan = ((srv.get("_storage") as Array)[0] as Dictionary).get("simpanan", [])
	_semak(_srv_jumlah(srv, email, ID_ORE) == 50 and _jumlah(st_simpan, ID_ORE) == 50,
		"M15b: drag kedua MP Storage->Player bila penuh -> tiada transfer")

	st_satu = {"x": 0.0, "y": 0.0, "hp": 10,
		"simpanan": [_srv_item(ID_ORE, "Basic Iron Ore", 50)]}
	_srv_pasang(srv, email, [_srv_item(ID_STEEL, "Steel", 300), _srv_item(ID_ORE, "Basic Iron Ore", 70)])
	srv.set("_storage", [st_satu])
	srv.call("_storage_aksi", 7, {"x": 0.0, "y": 0.0, "aksi": "ambil", "id": ID_ORE, "jumlah": -1})
	st_simpan = ((srv.get("_storage") as Array)[0] as Dictionary).get("simpanan", [])
	_semak(_srv_jumlah(srv, email, ID_ORE) == 70 and _jumlah(st_simpan, ID_ORE) == 50,
		"M16: MP Storage->Player lebih had -> tiada transfer")
	srv.call("_storage_aksi", 7, {"x": 0.0, "y": 0.0, "aksi": "ambil", "id": ID_ORE, "jumlah": -1})
	st_simpan = ((srv.get("_storage") as Array)[0] as Dictionary).get("simpanan", [])
	_semak(_srv_jumlah(srv, email, ID_ORE) == 70 and _jumlah(st_simpan, ID_ORE) == 50,
		"M16b: drag kedua MP Storage->Player lebih had -> tiada transfer")

	st_satu = {"x": 0.0, "y": 0.0, "hp": 10, "simpanan": []}
	_srv_pasang(srv, email, [_srv_item(ID_ORE, "Basic Iron Ore", 10)])
	srv.set("_storage", [st_satu])
	srv.call("_storage_aksi", 7, {"x": 0.0, "y": 0.0, "aksi": "simpan", "id": ID_ORE, "jumlah": -1})
	st_simpan = ((srv.get("_storage") as Array)[0] as Dictionary).get("simpanan", [])
	_semak(_srv_jumlah(srv, email, ID_ORE) == 0 and _jumlah(st_simpan, ID_ORE) == 10,
		"M17: MP Player->Storage tiada had -> 10 ore penuh")

	# Drag berulang dengan klien sama (tutup/buka UI) mesti kekal ikut had.
	_srv_pasang(srv, email, [_srv_item(ID_STEEL, "Steel", 310),
		_srv_item(ID_ORE, "Basic Iron Ore", 10)])
	srv.set("_storage", [{"x": 0.0, "y": 0.0, "hp": 10,
		"simpanan": [_srv_item(ID_ORE, "Basic Iron Ore", 50)]}])
	for kitaran in 3:
		srv.call("_storage_aksi", 7, {"x": 0.0, "y": 0.0, "aksi": "ambil",
			"id": ID_ORE, "jumlah": -1, "drag": true})
		st_simpan = ((srv.get("_storage") as Array)[0] as Dictionary).get("simpanan", [])
		_semak(_srv_jumlah(srv, email, ID_ORE) == 35 and _jumlah(st_simpan, ID_ORE) == 25,
			"M18.%d: MP drag Storage->Player berulang masih ikut had" % kitaran)

	_srv_pasang(srv, email, [_srv_item(ID_STEEL, "Steel", 310),
		_srv_item(ID_ORE, "Basic Iron Ore", 10)])
	_srv_set_kapal(srv, email, [_srv_item(ID_ORE, "Basic Iron Ore", 50)])
	for kitaran in 3:
		srv.call("_kapal_pindah", 7, {"kapal": 1, "id": ID_ORE, "jumlah": 50,
			"arah": "ke_beg", "drag": true})
		_semak(_srv_jumlah(srv, email, ID_ORE) == 35 and _srv_kapal_jumlah(srv, ID_ORE) == 25,
			"M19.%d: MP drag Ship->Player berulang masih ikut had" % kitaran)

	_srv_pasang(srv, email, [_srv_item(ID_STEEL, "Steel", 310),
		_srv_item(ID_ORE, "Basic Iron Ore", 10)])
	var beg_ulang: Dictionary = srv.call("_beg_norm", {
		"x": 0.0, "y": 0.0, "simpanan": [_srv_item(ID_ORE, "Basic Iron Ore", 50)]}, 1)
	srv.set("_beg", {"1": beg_ulang})
	for kitaran in 3:
		srv.call("_beg_ambil", 7, {"beg": 1, "id": ID_ORE, "jumlah": 50, "drag": true})
		var beg_simpan_ulang: Array = ((srv.get("_beg") as Dictionary)["1"] as Dictionary).get("simpanan", [])
		_semak(_srv_jumlah(srv, email, ID_ORE) == 35 and _jumlah(beg_simpan_ulang, ID_ORE) == 25,
			"M20.%d: MP drag Bag->Player berulang masih ikut had" % kitaran)

	_uji_server_mp_nonstack(srv, email)

	srv.free()
	_pulih_fail_server()
