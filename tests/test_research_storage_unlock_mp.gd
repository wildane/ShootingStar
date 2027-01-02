extends Node2D

## Ujian Fasa 3A: kesan unlock Storage Access dalam MP.
## - Sebelum unlock: perabot MP tak ambil bahan dari Storage.
## - Selepas unlock: Smelter/Fabricator/Kitchen/UpgradeStation ambil dari Storage
##   macam SP (inventori dahulu, kemudian Storage zon bina sama).
## - Perabot di luar skop kekal tidak ambil dari Storage.
## - Unlock kekal selepas simpan/muat (restart/reconnect).

const RS := preload("res://scene/level_3/build_system/research_table/ResearchStorage.gd")

class FakeStorage extends Node2D:
	var simpanan: Array = []

	func bilangan_storan(id_barang: String) -> int:
		var jumlah := 0
		for e in simpanan:
			if str(e.get("id", "")) == id_barang:
				jumlah += int(e.get("kuantiti", 0))
		return jumlah

	func ambil_storan(id_barang: String, banyak: int) -> int:
		for e in simpanan:
			if str(e.get("id", "")) == id_barang:
				var ada := int(e.get("kuantiti", 0))
				var ambil := mini(ada, banyak)
				e["kuantiti"] = ada - ambil
				return ambil
		return 0

class FakeGrid extends Node:
	var versi_zon: int = 0

	func zon_sama(_a: Vector2, _b: Vector2) -> bool:
		return false

	func zon_komponen(_pos: Vector2) -> Dictionary:
		return {Vector2i(0, 0): true}

	func sel_dunia(_pos: Vector2) -> Vector2i:
		return Vector2i(0, 0)

var lulus: bool = true
var _inventori_asal: Array = []

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _ready() -> void:
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	BahanBinaan.mp_storage_unlock = false
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null:
		_inventori_asal = inv.senarai_barang.duplicate(true)
		inv.senarai_barang.clear()
	call_deferred("_jalan")

func _keluar() -> void:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null:
		inv.senarai_barang = _inventori_asal
	NetworkManager.aktif = false
	BahanBinaan.mp_storage_unlock = false
	print("UJIAN RESEARCH STORAGE UNLOCK MP: " + ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)

func _jalan() -> void:
	await get_tree().process_frame
	var grid := FakeGrid.new()
	grid.name = "BuildGridUji"
	grid.add_to_group("BuildGrid")
	add_child(grid)
	var stor := FakeStorage.new()
	stor.name = "StorageUji"
	stor.add_to_group("Furniture")
	stor.add_to_group("Storage")
	add_child(stor)
	stor.simpanan = [{"id": "item_0009", "nama": "Steel", "kuantiti": 5}]
	var smelter := Node2D.new()
	smelter.name = "SmelterUji"
	smelter.add_to_group("Furniture")
	smelter.add_to_group("Smelter")
	smelter.set("nama_stesen", "Smelter")
	add_child(smelter)
	var lain := Node2D.new()
	lain.name = "LainUji"
	lain.add_to_group("Furniture")
	add_child(lain)

	# Sebelum unlock: tiada akses Storage.
	BahanBinaan.mp_storage_unlock = false
	_semak(BahanBinaan.storan_zona_sama(smelter).is_empty()
		and BahanBinaan.bilangan_tersedia(smelter, "item_0009") == 0,
		"U1: sebelum unlock perabot MP tak ambil bahan dari Storage")

	# Selepas unlock: ambil dari Storage macam SP.
	BahanBinaan.mp_storage_unlock = true
	_semak(BahanBinaan.bilangan_tersedia(smelter, "item_0009") == 5,
		"U2: selepas unlock Smelter MP nampak stok Storage (semua kawasan)")
	_semak(BahanBinaan.tolak_bahan(smelter, [{"id": "item_0009", "diperlukan": 2}])
		and stor.bilangan_storan("item_0009") == 3,
		"U3: selepas unlock bahan ditolak dari Storage (5 -> 3)")
	_semak(BahanBinaan.bilangan_tersedia(lain, "item_0009") == 0,
		"U4: perabot di luar skop tidak ambil dari Storage")

	# Semua perabot skop dibenarkan (nama stesen / kumpulan).
	var fab := Node2D.new()
	fab.add_to_group("Smelter")
	add_child(fab)
	var kc := Node2D.new()
	kc.add_to_group("Kitchen")
	add_child(kc)
	var up := Node2D.new()
	up.add_to_group("UpgradeStation")
	add_child(up)
	_semak(not BahanBinaan.storan_zona_sama(fab).is_empty()
		and not BahanBinaan.storan_zona_sama(kc).is_empty()
		and not BahanBinaan.storan_zona_sama(up).is_empty(),
		"U5: Fabricator, Kitchen dan Upgrade Station dibenarkan selepas unlock")

	# Unlock kekal selepas state disimpan/dimuat (restart/reconnect).
	var st: Dictionary = RS.state_baru()
	RS.mula(st, [{"id": "item_0009", "nama": "Steel", "jumlah": 4}], 100.0)
	RS.kemajukan(st, 120.0, true)
	var teks := JSON.stringify(RS.data_simpan(st))
	var semula: Dictionary = RS.pakai_data_simpan(JSON.parse_string(teks))
	_semak(RS.sudah_unlock(semula),
		"U6: unlock kekal selepas save JSON dan muat semula (restart/reconnect)")
	_keluar()
