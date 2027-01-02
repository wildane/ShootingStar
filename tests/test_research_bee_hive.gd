extends Node2D

const TABLE := preload("res://scene/level_3/build_system/research_table/ResearchTable_Actual.tscn")
const RS := preload("res://scene/level_3/build_system/research_table/ResearchStorage.gd")
const RD := preload("res://scene/level_3/build_system/research_table/ResearchData.gd")
const SERVER := preload("res://server/server_research.gd")
const JADUAL := preload("res://scene/level_3/build_system/JadualPerabot.gd")
const LEVEL := preload("res://scene/level_3/level_3.tscn")
const PREVIEW := "res://scene/level_3/build_system/BeeHive/BeeHive_Preview.tscn"
const ACTUAL := "res://scene/level_3/build_system/BeeHive/BeeHive_Actual.tscn"
const EMAIL := "bee.hive@shootingstar.test"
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

class FakeGrid extends Node2D:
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

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _ada(senarai: Array, id: String) -> int:
	var n := 0
	for e in senarai:
		if str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n

func _cari(nod: Node, nama: String) -> Node:
	if nod == null:
		return null
	if str(nod.name) == nama:
		return nod
	for a in nod.get_children():
		var h := _cari(a, nama)
		if h != null:
			return h
	return null

func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	RS.reset_unlock_sesi()
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null:
		_inv_asal = inv.senarai_barang.duplicate(true)
		inv.senarai_barang.clear()
	call_deferred("_jalan")

func _keluar() -> void:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null:
		inv.senarai_barang = _inv_asal
	RS.reset_unlock_sesi()
	_pulih_fail()
	print("UJIAN RESEARCH BEE HIVE: " + ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)

func _jalan() -> void:
	await get_tree().process_frame
	_simpan_fail()

	# D1: kad Bee Hive dalam ResearchData.
	var d: Dictionary = RD.cari("bee_hive")
	var kos_id: Array = []
	for b in d.get("kos", []):
		kos_id.append(str(b.get("id", "")))
	_semak(not d.is_empty() and str(d.get("nama", "")) == "Bee Hive"
		and (d.get("prasyarat", []) as Array).is_empty() and is_equal_approx(float(d.get("masa", 0.0)), 120.0)
		and str((d.get("hasil", {}) as Dictionary).get("id", "")) == "bee_hive"
		and kos_id.has("item_0019") and kos_id.has("item_0020") and kos_id.has("item_0009") and kos_id.has("item_0003"),
		"D1: ResearchData ada kad Bee Hive 120s, tiada prasyarat, kos bahan lebah + Steel/Raw Silica")

	# D2: def projek research.
	var def: Dictionary = RS.maklumat_projek("bee_hive")
	var kos_ok := false
	if not def.is_empty():
		var map: Dictionary = {}
		for b in def.get("kos", []):
			map[str(b.get("id", ""))] = int(b.get("diperlukan", 0))
		kos_ok = int(map.get("item_0019", 0)) == 1 and int(map.get("item_0020", 0)) == 1 \
			and int(map.get("item_0009", 0)) == 2 and int(map.get("item_0003", 0)) == 2
	_semak(not def.is_empty() and is_equal_approx(RS.masa_projek("bee_hive"), 120.0) and kos_ok
		and RS.id_projek_sah("bee_hive") and RS.semua_projek().size() == RS.projek_pekerja().size() + 1,
		"D2: projek bee_hive 120s, kos 1 Head + 1 Body + 2 Steel + 2 Raw Silica, kad worker kekal")

	# D3: perabot dalam JadualPerabot.
	var jd: Dictionary = JADUAL.data("bee_hive")
	_semak(JADUAL.sah("bee_hive") and jd.get("px") == Vector2(32.0, 32.0) and jd.get("grid") == Vector2i(2, 2)
		and bool(jd.get("perlu_zon", false)) and ResourceLoader.exists(ACTUAL) and ResourceLoader.exists(PREVIEW)
		and ResourceLoader.exists(str(jd.get("ikon", ""))),
		"D3: Bee Hive 32x32, grid 2x2, perlu zon bina, scene actual/preview/ikon wujud")

	# D4: perabot perlu power.
	var hive: StaticBody2D = load(ACTUAL).instantiate()
	add_child(hive)
	await get_tree().process_frame
	var lbl := hive.get_node_or_null("CanvasLayer/MenuUI/VBoxContainer/LabelStatus") as Label
	_semak(hive.is_in_group("Furniture") and hive.has_method("set_power_status")
		and "power_required" in hive and float(hive.get("power_required")) > 0.0
		and not bool(hive.get("has_power")),
		"D4: Bee Hive guna PowerGrid dan perlukan kuasa")
	hive.call("set_power_status", true)
	_semak(bool(hive.get("has_power")) and lbl != null and lbl.text == "Power: ONLINE",
		"D5: set_power_status(true) hidupkan Bee Hive")
	hive.queue_free()

	# F1: sebelum unlock, butang tiada dan bina disekat.
	RS.reset_unlock_sesi()
	_semak(not RS.ada_unlock_sesi("bee_hive"), "F1: unlock bee_hive belum ada pada mulanya")
	BuildManager.tukar_atau_batal_pembinaan(PREVIEW, ACTUAL)
	_semak(not BuildManager.mod_pembinaan and BuildManager.hologram_aktif == null,
		"F2: Bee Hive tidak boleh dibina sebelum research siap")
	var lvl: Node = LEVEL.instantiate()
	add_child(lvl)
	await _tunggu(400)
	var grid: Node = lvl.get_node_or_null("CanvasLayer/MarginContainer/VBoxContainer/BuildSystem/HBoxContainer/ItemsPanel/MarginContainer/HBoxContainer")
	_semak(grid != null and grid.get_child_count() == 12 and _cari(grid, "BeeHiveButton") == null,
		"F3: butang Bee Hive tidak dipaparkan dalam build menu sebelum unlock")
	lvl.queue_free()
	await _tunggu(120)

	# SP: meja, kad dan bahan.
	var fgrid := FakeGrid.new()
	fgrid.name = "BuildGridUji"
	fgrid.add_to_group("BuildGrid")
	add_child(fgrid)
	var stor := FakeStorage.new()
	stor.name = "StorageUji"
	stor.add_to_group("Furniture")
	stor.add_to_group("Storage")
	add_child(stor)
	var meja: StaticBody2D = TABLE.instantiate()
	add_child(meja)
	await get_tree().process_frame
	var kad: PanelContainer = meja.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadBeeHive") as PanelContainer
	var nama: Label = kad.find_child("NamaResipi", true, false) as Label if kad != null else null
	var ikon: TextureRect = kad.find_child("IkonHasil", true, false) as TextureRect if kad != null else null
	var masa: Label = kad.find_child("LabelMasa", true, false) as Label if kad != null else null
	var btn: Button = kad.find_child("ButangCraftBaris", true, false) as Button if kad != null else null
	_semak(kad != null and nama != null and nama.text == "Bee Hive" and ikon != null and ikon.texture != null
		and masa != null and masa.text == "120s" and btn != null and btn.text == "RESEARCH",
		"T1: kad Bee Hive muncul dalam Research Table")
	meja.call("set_power_status", true)
	meja.call("_kemas_kini_ui_sp")
	_semak(btn != null and btn.disabled and not RS.ada_unlock_sesi("bee_hive"),
		"T2: bahan tak cukup -> butang RESEARCH mati")
	stor.simpanan = []
	for b in RS.kos_bahan_projek("bee_hive"):
		stor.simpanan.append({"id": b["id"], "nama": b["nama"], "kuantiti": int(b["diperlukan"])})
	meja.call("_kemas_kini_ui_sp")
	_semak(btn != null and not btn.disabled, "T3: bahan cukup -> butang RESEARCH hidup")
	meja.call("_mula_research_projek", "bee_hive")
	var st: Dictionary = meja.get("_research_sp")
	var baki_kosong := true
	for b in RS.kos_bahan_projek("bee_hive"):
		if stor.bilangan_storan(str(b["id"])) != 0:
			baki_kosong = false
	_semak(RS.sedang_aktif_projek(st, "bee_hive") and baki_kosong,
		"T4: research Bee Hive bermula dan bahan ditolak")
	meja.call("_proses_research_sp", 120.0)
	var st_semasa: Dictionary = meja.get("_research_sp")
	var senarai_resipi: Node = meja.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi")
	var btn_semasa: Button = kad.find_child("ButangCraftBaris", true, false) as Button if kad != null else null
	_semak(RS.bee_hive_unlock(st_semasa) and (st_semasa.get("unlock", []) as Array).has("bee_hive")
		and RS.ada_unlock_sesi("bee_hive") and btn_semasa != null and not btn_semasa.visible
		and senarai_resipi != null,
		"T5: 120 saat selesai, unlock bee_hive disimpan dan kad ditanda siap")

	# Simpan/muat SP: unlock kekal.
	var data_save: String = JSON.stringify(meja.call("get_data_simpanan_tambahan"))
	RS.reset_unlock_sesi()
	_semak(not RS.ada_unlock_sesi("bee_hive"), "T6: reset sesi bersihkan unlock")
	var meja2: StaticBody2D = TABLE.instantiate()
	add_child(meja2)
	await get_tree().process_frame
	meja2.call("pakai_data_simpanan_tambahan", JSON.parse_string(data_save))
	var st2: Dictionary = meja2.get("_research_sp")
	_semak(RS.bee_hive_unlock(st2) and RS.ada_unlock_sesi("bee_hive"),
		"T7: unlock kekal selepas simpan/muat JSON dan sesi dikemas kini")

	# Selepas unlock: Bee Hive muncul dan boleh dibina.
	var lvl2: Node = LEVEL.instantiate()
	add_child(lvl2)
	await _tunggu(400)
	var grid2: Node = lvl2.get_node_or_null("CanvasLayer/MarginContainer/VBoxContainer/BuildSystem/HBoxContainer/ItemsPanel/MarginContainer/HBoxContainer")
	var btn_bh: Button = _cari(grid2, "BeeHiveButton") as Button
	var label_bh: Label = null
	if btn_bh != null and btn_bh.get_parent() != null:
		label_bh = btn_bh.get_parent().get_child(1) as Label
	var skrip_ok := btn_bh != null and btn_bh.get_script() != null \
		and str(btn_bh.get_script().resource_path).ends_with("BuildButton.gd")
	_semak(grid2 != null and grid2.get_child_count() == 13 and btn_bh != null and skrip_ok
		and btn_bh.icon != null and label_bh != null and label_bh.text == "Bee Hive"
		and str(btn_bh.get("PREVIEW")) == PREVIEW and str(btn_bh.get("ACTUAL")) == ACTUAL,
		"T8: selepas unlock, butang Bee Hive muncul dalam build menu")
	if btn_bh != null:
		btn_bh.call("_pressed")
	_semak(BuildManager.mod_pembinaan and BuildManager.hologram_aktif != null
		and JADUAL.kunci_daripada_nod(BuildManager.hologram_aktif) == "bee_hive",
		"T9: butang Bee Hive mula mod bina preview Bee Hive")
	BuildManager.tamatkan_pembinaan()
	lvl2.queue_free()
	await _tunggu(120)

	# MP: server kongsi research dan simpan unlock.
	RS.reset_unlock_sesi()
	var srv = SERVER.new()
	srv.set("_dunia", self)
	var klien := {}
	for cid in [1, 2]:
		klien[cid] = {"email": EMAIL if cid == 1 else "bee.hive2@shootingstar.test", "pos": Vector2.ZERO,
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
	stor_mp.simpanan = []
	for b in RS.kos_bahan_projek("bee_hive"):
		if str(b["id"]) == "item_0019":
			continue
		stor_mp.simpanan.append({"id": b["id"], "nama": b["nama"], "kuantiti": int(b["diperlukan"])})
	srv.set("_storage", [{"x": 0.0, "y": 0.0, "hp": 10, "simpanan": stor_mp.simpanan, "rot": 0}])
	var inv_mp := [{"id": "item_0019", "nama": "Amber Bee Head", "kuantiti": 1}]
	srv.set("_inventori_klien", {EMAIL: inv_mp})
	srv.call("_research_storage_mula", 1, {"x": 0.0, "y": 0.0, "projek": "bee_hive"})
	var senarai_st: Dictionary = srv.get("_research_storage") as Dictionary
	var st_mp: Dictionary = senarai_st.values()[0] if not senarai_st.is_empty() else {}
	_semak(RS.sedang_aktif_projek(st_mp, "bee_hive")
		and _ada(srv.get("_inventori_klien")[EMAIL], "item_0019") == 0
		and stor_mp.bilangan_storan("item_0020") == 0 and stor_mp.bilangan_storan("item_0009") == 0
		and stor_mp.bilangan_storan("item_0003") == 0,
		"MP1: server potong inventori pemain dulu kemudian Storage untuk Bee Hive")
	srv.call("_tick_research_storage", 120.0)
	var payload: Array = srv.call("_research_storage_payload")
	var unlock_srv := false
	for e in payload:
		if typeof(e) == TYPE_DICTIONARY and (e.get("research_unlock", []) as Array).has("bee_hive"):
			unlock_srv = true
	_semak(unlock_srv, "MP2: server siar unlock bee_hive dalam research_unlock")
	srv.call("_simpan_research_storage")
	var srv2 = SERVER.new()
	srv2.set("_dunia", self)
	srv2.call("_muat_research_storage")
	var sl2: Dictionary = srv2.get("_research_storage") as Dictionary
	var st_muat: Dictionary = sl2.values()[0] if not sl2.is_empty() else {}
	_semak(RS.bee_hive_unlock(st_muat), "MP3: unlock Bee Hive kekal selepas simpan/muat server")
	# Klien MP kongsi unlock yang sama.
	NetworkManager.aktif = true
	NetworkManager.is_ready = true
	NetworkManager.mod_server = false
	NetworkManager.user_id = "1"
	RS.reset_unlock_sesi()
	var meja_klien: StaticBody2D = TABLE.instantiate()
	add_child(meja_klien)
	await get_tree().process_frame
	_semak(not RS.ada_unlock_sesi("bee_hive"), "MP4: klien MP belum unlock sebelum terima state")
	meja_klien.call("pakai_keadaan_research_storage", payload)
	var st_klien: Dictionary = meja_klien.get("_research_sp")
	var kad_klien: PanelContainer = meja_klien.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadBeeHive") as PanelContainer
	var masa_klien: Label = kad_klien.find_child("LabelMasa", true, false) as Label if kad_klien != null else null
	_semak(RS.bee_hive_unlock(st_klien) and RS.ada_unlock_sesi("bee_hive")
		and masa_klien != null and masa_klien.text == "DONE",
		"MP5: klien MP kongsi unlock bee_hive dan kad ditanda DONE")
	for n in [meja, meja2, meja_klien]:
		n.queue_free()
	NetworkManager.aktif = false
	await get_tree().process_frame
	_keluar()
