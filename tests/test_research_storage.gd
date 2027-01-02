extends Node2D

## Ujian logik Fasa 1 Research Storage (single player).
## - Research Table sedia ada guna PowerGrid; tiada kuasa => "NO GRID POWER".
## - Satu kad Storage Access, butang RESEARCH, bar progres dan senarai bahan.
## - Bahan diambil automatik dari Storage zon bina yang sama.
## - Research 120 saat, satu aktif satu masa, unlock disimpan dalam save.

const TABLE := preload("res://scene/level_3/build_system/research_table/ResearchTable_Actual.tscn")
const STORAGE := preload("res://scene/level_3/build_system/research_table/ResearchStorage.gd")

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
		return true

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
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null:
		_inventori_asal = inv.senarai_barang.duplicate(true)
		inv.senarai_barang.clear()
	call_deferred("_jalan")

func _keluar() -> void:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null:
		inv.senarai_barang = _inventori_asal
	print("UJIAN RESEARCH STORAGE: " + ("LULUS" if lulus else "GAGAL"))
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
	add_child(stor)
	stor.simpanan = [
		{"id": "item_0009", "nama": "Steel", "kuantiti": 5},
		{"id": "item_0003", "nama": "Raw Silica", "kuantiti": 3},
	]

	# Pure logic checks.
	var kos: Array = STORAGE.kos_bahan()
	_semak(kos.size() == 2 and int(kos[0]["diperlukan"]) == 4 and int(kos[1]["diperlukan"]) == 2,
		"R1: kos Storage Access = 4 Steel + 2 Raw Silica")
	var st: Dictionary = STORAGE.state_baru()
	_semak(STORAGE.MASA == 120.0 and not STORAGE.sudah_unlock(st) and not STORAGE.sedang_aktif(st),
		"R2: state awal kosong, masa 120 saat")
	_semak(not STORAGE.boleh_mula(st, false, true) and STORAGE.boleh_mula(st, true, true),
		"R3: tidak boleh mula tanpa kuasa")
	_semak(STORAGE.mula(st) and not STORAGE.mula(st),
		"R4: satu research aktif satu masa")
	_semak(not STORAGE.kemajukan(st, 60.0, false) and is_equal_approx(float(st["masa"]), 0.0),
		"R5: tiada kuasa tidak memajukan progres")
	var siap: bool = STORAGE.kemajukan(st, 120.0, true)
	_semak(siap and STORAGE.sudah_unlock(st) and is_equal_approx(STORAGE.progres(st), 1.0),
		"R6: 120 saat selesai dan unlock")
	_semak(not STORAGE.mula(st), "R7: research selesai tidak boleh dimulakan semula")
	var data_save: Dictionary = STORAGE.data_simpan(st)
	var st2: Dictionary = STORAGE.pakai_data_simpan(data_save)
	_semak(STORAGE.sudah_unlock(st2), "R8: unlock kekal selepas simpan/muat state")

	# Scene checks.
	var meja: StaticBody2D = TABLE.instantiate()
	add_child(meja)
	await get_tree().process_frame
	var kad := meja.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadStorageAccess")
	var btn := meja.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadStorageAccess/Baris/ButangCraftBaris") as Button
	var nama := meja.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadStorageAccess/Baris/Kiri/NamaResipi") as Label
	var bar := meja.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadStorageAccess/Baris/BarisCraft/BarKemajuan") as ProgressBar
	var status := meja.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/Header/LabelStatus") as Label
	_semak(kad != null and nama != null and nama.text == "Storage Access",
		"T1: satu kad Storage Access ada dalam panel")
	_semak(btn != null and btn.text == "RESEARCH" and bar != null,
		"T2: butang utama RESEARCH dan bar progres ada")
	var panel := meja.get_node_or_null("CanvasLayer/Pusat/MenuUI") as Control
	_semak(panel != null and panel.custom_minimum_size == Vector2(264, 472),
		"T3: saiz panel sama seperti Kitchen (264x472)")
	meja.call("_kemas_kini_ui_sp")
	_semak(status != null and status.text == "NO GRID POWER",
		"T4: tiada power papar NO GRID POWER")
	var st_meja: Dictionary = meja.get("_research_sp")
	meja.call("_mula_research_sp")
	_semak(stor.bilangan_storan("item_0009") == 5 and stor.bilangan_storan("item_0003") == 3
		and not STORAGE.sedang_aktif(st_meja),
		"T5: tiada power tidak ambil bahan dan tidak mula")
	meja.call("set_power_status", true)
	meja.call("_kemas_kini_ui_sp")
	_semak(status.text == "READY", "T6: ada power + bahan cukup => READY")
	meja.call("_mula_research_sp")
	_semak(STORAGE.sedang_aktif(st_meja) and stor.bilangan_storan("item_0009") == 1
		and stor.bilangan_storan("item_0003") == 1,
		"T7: bahan diambil automatik dari Storage (4 Steel + 2 Raw Silica)")
	meja.call("_proses_research_sp", 60.0)
	_semak(is_equal_approx(STORAGE.progres(st_meja), 0.5) and not STORAGE.sudah_unlock(st_meja),
		"T8: progres separuh jalan pada 60 saat")
	# Simpan semasa aktif: progres dan status aktif kekal.
	var data_tengah: Dictionary = meja.call("get_data_simpanan_tambahan")
	_semak(bool(data_tengah.get("research_aktif", false))
		and is_equal_approx(float(data_tengah.get("research_masa", 0.0)), 60.0),
		"T9: data simpan membawa research aktif dan masa")
	meja.call("set_power_status", false)
	meja.call("_kemas_kini_ui_sp")
	_semak(status.text == "NO GRID POWER", "T10: power putus semasa research papar NO GRID POWER")
	meja.call("_proses_research_sp", 60.0)
	_semak(is_equal_approx(STORAGE.progres(st_meja), 0.5),
		"T11: progres berhenti bila tiada power")
	meja.call("set_power_status", true)
	meja.call("_proses_research_sp", 60.0)
	_semak(STORAGE.sudah_unlock(st_meja) and is_equal_approx(bar.value, 100.0),
		"T12: 120 saat selesai, unlock dan bar 100%")
	var data_akhir: Dictionary = meja.call("get_data_simpanan_tambahan")
	var meja2: StaticBody2D = TABLE.instantiate()
	add_child(meja2)
	await get_tree().process_frame
	meja2.call("pakai_data_simpanan_tambahan", data_akhir)
	var st_meja2: Dictionary = meja2.get("_research_sp")
	_semak(STORAGE.sudah_unlock(st_meja2) and is_equal_approx(STORAGE.progres(st_meja2), 1.0),
		"T13: unlock kekal selepas pakai data save pada meja baharu")
	_keluar()
