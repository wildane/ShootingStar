extends Node2D

## Ujian headless MP: selepas Research Storage Access selesai, UI craft
## (Fabricator) nampak bahan Storage walaupun di kawasan lain, dan server
## memotong bahan ikut inventori pemain dahulu kemudian Storage (logik SP).

const FABRICATOR := preload("res://scene/level_3/build_system/fabricator/Fabricator_Actual.tscn")
const RS := preload("res://scene/level_3/build_system/research_table/ResearchStorage.gd")
const MW_SCRIPT := preload("res://scene/level_3/MultiplayerWorld.gd")
const SERVER := preload("res://server/server_research.gd")
const ORE := "item_0001"
const EMAIL := "craft.storage@shootingstar.test"
const FAIL_SERVER := [
	"user://pemain_inventori.json",
	"user://storage_state.json",
	"user://fabricator_pemain_state.json",
]

class FakeGrid extends Node:
	var versi_zon: int = 0
	func zon_sama(_a: Vector2, _b: Vector2) -> bool:
		return false
	func zon_komponen(_pos: Vector2) -> Dictionary:
		return {}
	func sel_dunia(_pos: Vector2) -> Vector2i:
		return Vector2i(0, 0)

class FakeStorage extends Node2D:
	var simpanan: Array = []
	func bilangan_storan(id_barang: String) -> int:
		var n := 0
		for e in simpanan:
			if str(e.get("id", "")) == id_barang:
				n += int(e.get("kuantiti", 0))
		return n
	func ambil_storan(id_barang: String, banyak: int) -> int:
		for e in simpanan:
			if str(e.get("id", "")) == id_barang:
				var ada := int(e.get("kuantiti", 0))
				var ambil := mini(ada, banyak)
				e["kuantiti"] = ada - ambil
				if int(e.get("kuantiti", 0)) <= 0:
					simpanan.erase(e)
				return ambil
		return 0

class FakeStesen extends Node2D:
	var nama_stesen: String = "Fabricator"
	var has_power: bool = true

var lulus: bool = true
var _sandaran: Dictionary = {}
var _inv_asal: Array = []
var _nm_asal: Dictionary = {}

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _jumlah(senarai: Array, id: String) -> int:
	var n := 0
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n

func _sandaran_fail() -> void:
	for p in FAIL_SERVER:
		if FileAccess.file_exists(p):
			_sandaran[p] = FileAccess.get_file_as_bytes(p)
		else:
			_sandaran[p] = null

func _pulih_fail() -> void:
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

func _ready() -> void:
	call_deferred("_jalan")

func _keluar() -> void:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null:
		inv.senarai_barang = _inv_asal
	NetworkManager.aktif = bool(_nm_asal.get("aktif", false))
	NetworkManager.is_ready = bool(_nm_asal.get("is_ready", false))
	NetworkManager.mod_server = bool(_nm_asal.get("mod_server", false))
	NetworkManager.user_id = str(_nm_asal.get("user_id", "0"))
	BahanBinaan.mp_storage_unlock = false
	_pulih_fail()
	print("UJIAN RESEARCH STORAGE CRAFT MP: " + ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)

func _jalan() -> void:
	await get_tree().process_frame
	_sandaran_fail()
	_nm_asal = {
		"aktif": NetworkManager.aktif, "is_ready": NetworkManager.is_ready,
		"mod_server": NetworkManager.mod_server, "user_id": NetworkManager.user_id,
	}
	var inv_ui := get_node_or_null("/root/InventoryManager")
	if inv_ui != null:
		_inv_asal = inv_ui.senarai_barang.duplicate(true)
	NetworkManager.aktif = true
	NetworkManager.is_ready = true
	NetworkManager.mod_server = false
	NetworkManager.user_id = "1"

	# Fake storage jauh di kawasan lain (grid zon tidak sama).
	var grid := FakeGrid.new()
	grid.name = "BuildGridUji"
	grid.add_to_group("BuildGrid")
	add_child(grid)
	var stor := FakeStorage.new()
	stor.name = "StorageJauh"
	stor.add_to_group("Furniture")
	stor.add_to_group("Storage")
	stor.global_position = Vector2(1000.0, 1000.0)
	stor.set_meta("server_spawned", true)
	add_child(stor)
	stor.simpanan = [{"id": ORE, "nama": "Basic Iron Ore", "kuantiti": 10}]

	# Klien: inventori 2 ore sahaja; belum research.
	if inv_ui != null:
		inv_ui.senarai_barang = [{"id": ORE, "nama": "Basic Iron Ore", "ikon": null,
			"ikon_path": "", "scene_path": "", "kuantiti": 2}]
		if inv_ui.has_signal("inventory_dikemaskini"):
			inv_ui.inventory_dikemaskini.emit()
	BahanBinaan.mp_storage_unlock = false
	var fab: Node2D = FABRICATOR.instantiate()
	add_child(fab)
	await get_tree().process_frame
	fab.call("_pakai_keadaan", {"resipi": 0, "kuantiti": 1, "sedang": false,
		"berhenti": false, "baki": 0, "jumlah": 0, "unit_selesai": 0,
		"progres": 0.0, "hasil": [], "has_power": true})
	fab.call("_kemas_kini_ui")
	var kad: Dictionary = (fab.get("kad_ui") as Array)[0]
	var lbl: Label = (kad["label_bahan"] as Array)[0]
	var btn: Button = kad["butang_craft"]
	_semak(int(fab.call("_bilangan_sedia", ORE)) == 2
		and not bool(fab.call("_bahan_cukup_resipi", 0))
		and lbl.text == "5/2" and btn.disabled,
		"C1: sebelum unlock UI craft MP tak nampak Storage (5/2, butang mati)")

	# Server: sediakan storage + inventori pemain + stesen.
	var srv = SERVER.new()
	srv.set("_dunia", self)
	srv.set("_klien", {7: {"email": EMAIL, "pos": Vector2.ZERO,
		"dalam_kapal": false, "siap": false, "putus": false,
		"jenis_sambungan": "ws", "ws": null}})
	srv.set("_inventori_klien", {EMAIL: [{"id": ORE, "nama": "Basic Iron Ore",
		"ikon_path": "", "scene_path": "", "kuantiti": 2}]})
	srv.set("_storage", [{"x": 1000.0, "y": 1000.0, "hp": 10,
		"simpanan": stor.simpanan, "rot": 0}])
	var stesen := FakeStesen.new()
	stesen.add_to_group("Smelter")
	stesen.set_meta("server_spawned", true)
	add_child(stesen)
	_semak(not bool(srv.call("_mp_bahan_cukup", EMAIL,
		[{"id": ORE, "diperlukan": 5}], stesen)),
		"C2: sebelum unlock server MP tak guna Storage")

	# Research selesai di server -> payload unlock.
	var st: Dictionary = RS.state_baru()
	RS.mula(st, [{"id": ORE, "nama": "Basic Iron Ore", "jumlah": 5}], 100.0)
	RS.kemajukan(st, 120.0, true)
	srv.set("_research_storage", {"grid:meja-a": st})
	srv.call("_kemas_unlock_research_storage")
	var payload: Array = srv.call("_research_storage_payload")
	var ada_unlock := false
	for e in payload:
		if typeof(e) == TYPE_DICTIONARY and bool(e.get("unlock", false)):
			ada_unlock = true
	_semak(bool(srv.get("_research_storage_unlock_aktif")) and ada_unlock,
		"C3: research selesai buka unlock global MP")

	# Klien terima state research melalui MultiplayerWorld (flag sync).
	var mw = MW_SCRIPT.new()
	add_child(mw)
	mw.set_physics_process(false)
	mw.set_process(false)
	mw.call("_main_kesan_research_storage_state", {"senarai": payload})
	_semak(BahanBinaan.mp_storage_unlock,
		"C4: klien MP terima flag Storage Access unlock")
	fab.call("_kemas_kini_ui")
	_semak(int(fab.call("_bilangan_sedia", ORE)) == 12
		and bool(fab.call("_bahan_cukup_resipi", 0))
		and lbl.text == "5/12" and not btn.disabled,
		"C5: lepas research UI craft MP nampak Storage semua kawasan (5/12, butang hidup)")

	# Server craft 1 unit: inventori 2 ditolak dahulu, baki 3 dari Storage.
	_semak(bool(srv.call("_mp_bahan_cukup", EMAIL,
		[{"id": ORE, "diperlukan": 5}], stesen)),
		"C6: server MP nampak Storage selepas unlock")
	var s: Dictionary = srv.call("_fabricator_pemain_default")
	s["x"] = 0.0
	s["y"] = 0.0
	s["hp"] = 10
	srv.call("_fabricator_pemain_aksi", 7, {"aksi": "craft", "resipi": 0, "kuantiti": 1},
		Vector2.ZERO, s, EMAIL)
	var sisa_inv: Array = srv.call("_konteks_inventori_email", EMAIL)
	_semak(_jumlah(sisa_inv, ORE) == 0 and _jumlah(stor.simpanan, ORE) == 7
		and int(s.get("jumlah", 0)) == 1 and int(s.get("baki", 0)) == 1,
		"C7: craft MP potong inventori dahulu (2->0), kemudian Storage (10->7)")

	# Klien nampak baki terkini (inventori kosong + Storage 7).
	if inv_ui != null:
		inv_ui.senarai_barang = sisa_inv.duplicate(true)
	fab.call("_kemas_kini_ui")
	_semak(int(fab.call("_bilangan_sedia", ORE)) == 7
		and int(fab.call("_bilangan_bahan", ORE)) == 7
		and lbl.text == "5/7",
		"C8: UI craft MP kemas kini baki selepas potongan Storage (5/7)")

	fab.queue_free()
	mw.queue_free()
	await get_tree().process_frame
	srv.free()
	_keluar()
