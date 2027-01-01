extends "res://server/server_dron.gd"
const JADUAL := preload("res://scene/level_3/build_system/JadualPerabot.gd")

## Modul grid binaan server: simpan/muat grid, tap build dan siaran grid.

const FAIL_GRID := "user://grid_binaan.json"
var _grid_kotor := false
var _masa_grid := 0.0
var _grid_cetak_terakhir := ""

func _grid_nod() -> Node:
	if _dunia == null or not is_instance_valid(_dunia):
		return null
	return _dunia.get_node_or_null("BuildGrid")

func _muat_grid() -> void:
	var grid := _grid_nod()
	if grid == null:
		return
	if not FileAccess.file_exists(FAIL_GRID):
		return
	var f := FileAccess.open(FAIL_GRID, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return
	grid.call("muat_data_save", data)
	_grid_cetak_terakhir = JSON.stringify(grid.call("dapatkan_data_save"))
	print("[Server] Grid binaan dimuatkan")

func _simpan_grid() -> void:
	_grid_kotor = false
	var grid := _grid_nod()
	if grid == null:
		return
	var data = grid.call("dapatkan_data_save")
	_simpan_grid_data(data)
	_grid_cetak_terakhir = JSON.stringify(data)

func _simpan_grid_data(data: Dictionary) -> void:
	var f := FileAccess.open(FAIL_GRID, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()

## Sediakan InventoryManager tempatan dengan inventori pemain email ini,
## supaya BuildGrid (BahanBinaan) boleh semak/tolak bahan seperti single player.
func _grid_sediakan_inventori(email: String) -> Node:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return null
	if SkripNetwork.email_sah(email):
		inv.set("senarai_barang", _konteks_inventori_email(email).duplicate(true))
		inv.set("_memulihkan", true)
	return inv

func _grid_simpan_inventori(email: String, inv: Node, id_klien: int) -> void:
	if inv == null or not SkripNetwork.email_sah(email):
		return
	var senarai: Variant = inv.get("senarai_barang")
	_inventori_klien[email] = senarai.duplicate(true) if typeof(senarai) == TYPE_ARRAY else _inventori_klien.get(email, [])
	_inventori_kotor = true
	_simpan_inventori()
	_hantar_inventori(id_klien)

## Server menolak permintaan bina grid (Home: Floor/Wall/Door/Erase/Repair)
## daripada pemain yang sedang berada dalam kapal.
func _klien_dalam_kapal(id: int) -> bool:
	return has_method("_kapal_klien_dalam_kapal") \
		and bool(call("_kapal_klien_dalam_kapal", id))

func _build_tap(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	if _klien_dalam_kapal(id):
		return
	var grid := _grid_nod()
	if grid == null:
		return
	var jenis := int(data.get("jenis", 0))
	var g := Vector2i(int(data.get("x", 0)), int(data.get("y", 0)))
	# Server sahkan jenis mod yang sah (0..4: Floor/Wall/Door/Erase/Repair).
	if jenis < 0 or jenis > 4:
		return
	var inv := _grid_sediakan_inventori(email)
	grid.set("_mod", jenis)
	grid.set("mod_aktif", true)
	var ok := bool(grid.call("letak", g))
	grid.set("_mod", -1)
	grid.set("mod_aktif", false)
	_grid_simpan_inventori(email, inv, id)
	if inv != null:
		inv.set("_memulihkan", false)
	if ok:
		_hantar_grid_semua()
		_simpan_grid()

func _build_cancel_padam(id: int) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	if _klien_dalam_kapal(id):
		return
	var grid := _grid_nod()
	if grid == null:
		return
	var inv := _grid_sediakan_inventori(email)
	var ok := bool(grid.call("batal_semua_padam"))
	_grid_simpan_inventori(email, inv, id)
	if inv != null:
		inv.set("_memulihkan", false)
	if ok:
		_hantar_grid_semua()
		_simpan_grid()

func _build_cancel_rancang(id: int) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	if _klien_dalam_kapal(id):
		return
	var grid := _grid_nod()
	if grid == null:
		return
	var inv := _grid_sediakan_inventori(email)
	var ok := bool(grid.call("batal_semua_rancang"))
	_grid_simpan_inventori(email, inv, id)
	if inv != null:
		inv.set("_memulihkan", false)
	if ok:
		_hantar_grid_semua()
		_simpan_grid()

func _build_cancel_baiki(id: int) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	if _klien_dalam_kapal(id):
		return
	var grid := _grid_nod()
	if grid == null:
		return
	var inv := _grid_sediakan_inventori(email)
	var ok := bool(grid.call("batal_semua_baiki"))
	_grid_simpan_inventori(email, inv, id)
	if inv != null:
		inv.set("_memulihkan", false)
	if ok:
		_hantar_grid_semua()
		_simpan_grid()

func _hantar_grid_semua() -> void:
	var grid := _grid_nod()
	if grid == null:
		return
	var data_grid: Dictionary = grid.call("dapatkan_data_save")
	_grid_cetak_terakhir = JSON.stringify(data_grid)
	_hantar_grid_data(data_grid)

func _hantar_grid_data(data_grid: Dictionary) -> void:
	var data := {"type": "grid", "data": data_grid}
	_hantar_snapshot_semua(data)

func _hantar_grid_semua_jika_berubah() -> void:
	var grid := _grid_nod()
	if grid == null:
		return
	var data_grid: Dictionary = grid.call("dapatkan_data_save")
	var cetak := JSON.stringify(data_grid)
	if cetak == _grid_cetak_terakhir:
		return
	_grid_cetak_terakhir = cetak
	_hantar_grid_data(data_grid)
	_simpan_grid_data(data_grid)

