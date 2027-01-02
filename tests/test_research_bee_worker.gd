extends Node2D

const TABLE := preload("res://scene/level_3/build_system/research_table/ResearchTable_Actual.tscn")
const RS := preload("res://scene/level_3/build_system/research_table/ResearchStorage.gd")
const RD := preload("res://scene/level_3/build_system/research_table/ResearchData.gd")
const SERVER := preload("res://server/server_research.gd")
const EMAIL := "bee.worker@shootingstar.test"
const FAILS := ["user://research_storage_state.json", "user://storage_state.json", "user://pemain_inventori.json"]

class FakeMeja extends Node2D:
	var has_power: bool = true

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

class FakeGrid extends Node:
	var versi_zon: int = 0
	func zon_sama(_a: Vector2, _b: Vector2) -> bool:
		return true
	func zon_komponen(_pos: Vector2) -> Dictionary:
		return {Vector2i(0, 0): true}
	func sel_dunia(_pos: Vector2) -> Vector2i:
		return Vector2i(0, 0)

var lulus: bool = true
var _inv_asal: Array = []
var _sandaran: Dictionary = {}

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _simpan_fail() -> void:
	for p in FAILS:
		_sandaran[p] = FileAccess.get_file_as_bytes(p) if FileAccess.file_exists(p) else null

func _pulih_fail() -> void:
	for p in FAILS:
		var d = _sandaran.get(p, null)
		if d == null:
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
		else:
			var f := FileAccess.open(p, FileAccess.WRITE)
			if f != null:
				f.store_buffer(d)
				f.close()

func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null:
		_inv_asal = inv.senarai_barang.duplicate(true)
		inv.senarai_barang.clear()
	call_deferred("_jalan")

func _keluar() -> void:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null:
		inv.senarai_barang = _inv_asal
	_pulih_fail()
	print("UJIAN RESEARCH BEE WORKER: " + ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)

func _ada(senarai: Array, id: String) -> int:
	var n := 0
	for e in senarai:
		if str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n

func _jalan() -> void:
	await get_tree().process_frame
	_simpan_fail()
	# Definisikan kad dalam ResearchData.
	var kad_ok := true
	for pasangan in [["bee_worker_amber", "Amber Bee Worker"], ["bee_worker_nila", "Nila Bee Worker"], ["bee_worker_magma", "Magma Bee Worker"]]:
		var d: Dictionary = RD.cari(pasangan[0])
		if d.is_empty() or str(d.get("nama", "")) != pasangan[1] or not (d.get("prasyarat", []) as Array).is_empty():
			kad_ok = false
	_semak(kad_ok, "D1: ResearchData ada 3 kad worker tanpa prasyarat")
	var kos_ok := true
	for d in RS.projek_pekerja():
		var kos: Array = d.get("kos", [])
		var perlu := [2, 2, 3, 2]
		if kos.size() != 4:
			kos_ok = false
		for i in mini(4, kos.size()):
			if int(kos[i].get("diperlukan", 0)) != perlu[i]:
				kos_ok = false
	_semak(kos_ok, "D2: kos tiap kad 2 Head + 2 Body + 3 Leg + 2 Wing")

	# SP: meja dan kad.
	var grid := FakeGrid.new()
	grid.name = "BuildGridUji"
	grid.add_to_group("BuildGrid")
	add_child(grid)
	var stor := FakeStorage.new()
	stor.name = "StorageUji"
	stor.add_to_group("Furniture")
	add_to_group("Furniture")
	add_child(stor)
	stor.add_to_group("Storage")
	var meja: StaticBody2D = TABLE.instantiate()
	add_child(meja)
	await get_tree().process_frame
	var panel := meja.get_node_or_null("CanvasLayer/Pusat/MenuUI") as Control
	_semak(panel != null and panel.custom_minimum_size == Vector2(264, 472),
		"T1: saiz panel kekal 264x472")
	_semak(meja.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadStorageAccess") != null
		and meja.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadAmberBeeWorker") != null
		and meja.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadNilaBeeWorker") != null
		and meja.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadMagmaBeeWorker") != null,
		"T2: 4 kad muncul (Storage Access + 3 worker)")
	var kad_a := meja.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadAmberBeeWorker")
	var ikon_a = kad_a.find_child("IkonHasil", true, false) as TextureRect if kad_a != null else null
	_semak(ikon_a != null and ikon_a.texture != null, "T3: ikon kad guna ikon kepala lebah koloni")
	var st: Dictionary = meja.get("_research_sp")
	# Bahan tak cukup: tiada item.
	meja.call("set_power_status", true)
	meja.call("_kemas_kini_ui_sp")
	var btn_a := kad_a.find_child("ButangCraftBaris", true, false) as Button if kad_a != null else null
	_semak(not bool(meja.call("_cukup_bahan_projek", "bee_worker_amber"))
		and btn_a != null and btn_a.disabled,
		"T4: bahan tak cukup -> butang RESEARCH mati")
	# Bahan cukup dari Storage: Amber lengkap, Nila kurang 1 Leg.
	stor.simpanan = []
	for b in RS.kos_bahan_projek("bee_worker_amber"):
		stor.simpanan.append({"id": b["id"], "nama": b["nama"], "kuantiti": int(b["diperlukan"])})
	for b in RS.kos_bahan_projek("bee_worker_nila"):
		var q := int(b["diperlukan"])
		if str(b["id"]) == "item_0025":
			q -= 1
		stor.simpanan.append({"id": b["id"], "nama": b["nama"], "kuantiti": q})
	meja.call("_kemas_kini_ui_sp")
	var btn_n := meja.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadNilaBeeWorker") as PanelContainer
	var btn_nila := btn_n.find_child("ButangCraftBaris", true, false) as Button if btn_n != null else null
	_semak(bool(meja.call("_cukup_bahan_projek", "bee_worker_amber")) and not btn_a.disabled
		and not bool(meja.call("_cukup_bahan_projek", "bee_worker_nila"))
		and btn_nila != null and btn_nila.disabled,
		"T5: bahan cukup -> butang hidup; kurang -> butang mati")
	# SP potong Player dulu kemudian Storage.
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null:
		inv.senarai_barang = [
			{"id": "item_0019", "nama": "Amber Bee Head", "kuantiti": 1},
			{"id": "item_0021", "nama": "Amber Bee Leg", "kuantiti": 2},
		]
	meja.call("_mula_research_projek", "bee_worker_amber")
	_semak(RS.sedang_aktif_projek(st, "bee_worker_amber")
		and _ada(inv.senarai_barang, "item_0019") == 0 and _ada(inv.senarai_barang, "item_0021") == 0
		and stor.bilangan_storan("item_0019") == 1 and stor.bilangan_storan("item_0020") == 0
		and stor.bilangan_storan("item_0021") == 2 and stor.bilangan_storan("item_0022") == 0,
		"T6: SP potong Player dulu (Head 1, Leg 2) kemudian Storage")
	# Satu research aktif satu masa; kad lain tak boleh mula.
	meja.call("_mula_research_projek", "bee_worker_nila")
	_semak(not RS.sedang_aktif_projek(st, "bee_worker_nila"),
		"T7: satu research aktif satu masa")
	meja.call("_proses_research_sp", 120.0)
	_semak(RS.pekerja_unlock(st, "amber") and not RS.pekerja_unlock(st, "nila")
		and (st.get("unlock", []) as Array).has("bee_worker_amber"),
		"T8: 120 saat selesai, unlock bee_worker_amber sahaja")
	# Simpan/muat SP: unlock kekal.
	var data_save: String = JSON.stringify(meja.call("get_data_simpanan_tambahan"))
	var meja2: StaticBody2D = TABLE.instantiate()
	add_child(meja2)
	await get_tree().process_frame
	meja2.call("pakai_data_simpanan_tambahan", JSON.parse_string(data_save))
	var st2: Dictionary = meja2.get("_research_sp")
	_semak(RS.pekerja_unlock(st2, "amber") and not RS.pekerja_unlock(st2, "nila"),
		"T9: unlock kekal selepas simpan/muat JSON (SP)")
	var meja3: StaticBody2D = TABLE.instantiate()
	add_child(meja3)
	await get_tree().process_frame
	# MP: server kongsi research dan simpan unlock.
	var srv = SERVER.new()
	srv.set("_dunia", self)
	var klien := {}
	for cid in [1, 2]:
		klien[cid] = {"email": EMAIL if cid == 1 else "bee.worker2@shootingstar.test", "pos": Vector2.ZERO,
			"dalam_kapal": false, "siap": true, "putus": false, "jenis_sambungan": "ws", "ws": null}
	srv.set("_klien", klien)
	var meja_mp := FakeMeja.new()
	meja_mp.add_to_group("ResearchTable")
	meja_mp.set_meta("server_spawned", true)
	add_child(meja_mp)
	var stor_mp := FakeStorage.new()
	stor_mp.add_to_group("Storage")
	stor_mp.set_meta("server_spawned", true)
	add_child(stor_mp)
	var kos_n: Array = RS.kos_bahan_projek("bee_worker_nila")
	stor_mp.simpanan = []
	for b in kos_n:
		stor_mp.simpanan.append({"id": b["id"], "nama": b["nama"], "kuantiti": int(b["diperlukan"])})
	srv.set("_storage", [{"x": 0.0, "y": 0.0, "hp": 10, "simpanan": stor_mp.simpanan, "rot": 0}])
	var inv_mp := [{"id": "item_0023", "nama": "Nila Bee Head", "kuantiti": 1}]
	srv.set("_inventori_klien", {"bee.worker@shootingstar.test": inv_mp})
	srv.call("_research_storage_mula", 1, {"x": 0.0, "y": 0.0, "projek": "bee_worker_nila"})
	var st_mp: Dictionary = (srv.get("_research_storage") as Dictionary).values()[0] if not (srv.get("_research_storage") as Dictionary).is_empty() else {}
	_semak(RS.sedang_aktif_projek(st_mp, "bee_worker_nila")
		and _ada(srv.get("_inventori_klien")[EMAIL], "item_0023") == 0
		and stor_mp.bilangan_storan("item_0023") == 1 and stor_mp.bilangan_storan("item_0025") == 0,
		"MP1: server potong inventori pemain dulu (Head 1) kemudian Storage")
	srv.call("_tick_research_storage", 120.0)
	var payload: Array = srv.call("_research_storage_payload")
	var unlock_srv := false
	for e in payload:
		if typeof(e) == TYPE_DICTIONARY and (e.get("research_unlock", []) as Array).has("bee_worker_nila"):
			unlock_srv = true
	_semak(unlock_srv, "MP2: server siar unlock bee_worker_nila dalam research_unlock")
	# Simpan/muat server MP.
	srv.call("_simpan_research_storage")
	var srv2 = SERVER.new()
	srv2.set("_dunia", self)
	srv2.call("_muat_research_storage")
	var st_muat: Dictionary = (srv2.get("_research_storage") as Dictionary).values()[0] if not (srv2.get("_research_storage") as Dictionary).is_empty() else {}
	_semak(RS.pekerja_unlock(st_muat, "nila"), "MP3: unlock MP kekal selepas simpan/muat server")
	# Klien MP terima state dan papar kad selesai.
	NetworkManager.aktif = true
	NetworkManager.is_ready = true
	NetworkManager.mod_server = false
	NetworkManager.user_id = "1"
	var meja_klien: StaticBody2D = TABLE.instantiate()
	add_child(meja_klien)
	await get_tree().process_frame
	meja_klien.call("pakai_keadaan_research_storage", payload)
	var st_klien: Dictionary = meja_klien.get("_research_sp")
	_semak(RS.pekerja_unlock(st_klien, "nila"),
		"MP4: klien MP kongsi unlock worker yang sama")
	for n in [meja, meja2, meja3, meja_klien]:
		n.queue_free()
	NetworkManager.aktif = false
	_keluar()
