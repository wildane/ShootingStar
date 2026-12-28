extends Node2D

## Ujian headless trigger perabot tidak mengulang kerja berat:
## - BahanBinaan hanya kira BFS zon bina sekali untuk satu sumber/zon, walaupun
##   bilangan_tersedia dipanggil banyak kali merentas bingkai.
## - Cache dikemas kini bila Storage baharu ditambah atau lantai zon berubah.
## - Buka menu Smelter/Fabricator/Kitchen (termasuk neutral) dan perabot lain
##   tidak memanggil BFS berulang (zon_sama tidak dipanggil).
## - Storage tidak membina semula 40 slot bila data tidak berubah, teks/berat
##   tidak dikira semula setiap bingkai, dan dua event ketukan (sama atau lewat
##   bingkai tanpa lepas jari) tidak menutup menu yang baru dibuka.
## - Ikon perabot guna PNG siap; IkonWarna.jana tidak dipanggil semasa prompt.
## - calon_terdekat berkongsi satu imbasan setiap bingkai; MenuUI baharu dikesan
##   tanpa carian find_children seluruh pokok setiap bingkai.

const IkonWarnaRef := preload("res://scene/ui/IkonWarna.gd")
const IKON := preload("res://scene/ui/IkonInteraksi.gd")
const STORAGE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const SMELTER := preload("res://scene/level_3/build_system/smelter/Smelter_Actual.tscn")
const FABRICATOR := preload("res://scene/level_3/build_system/fabricator/Fabricator_Actual.tscn")
const KITCHEN := preload("res://scene/level_3/build_system/kitchen_table/KitchenTable_Actual.tscn")
const NEUTRAL_SMELTER := preload("res://scene/level_3/build_system/neutral/smelter_neutral.gd")
const NEUTRAL_FABRICATOR := preload("res://scene/level_3/build_system/neutral/fabricator_neutral.gd")
const NEUTRAL_KITCHEN := preload("res://scene/level_3/build_system/neutral/kitchen_neutral.gd")
const INVERTER := preload("res://scene/level_3/build_system/PowerInverter/PowerInverterActual.tscn")
const CHARGING := preload("res://scene/level_3/build_system/ChargingStation/ChargingStationActual.tscn")
const SOLAR := preload("res://scene/level_3/build_system/SolarModule/SolarModuleActual.tscn")
const RESEARCH := preload("res://scene/level_3/build_system/research_table/ResearchTable_Actual.tscn")
const TURRET := preload("res://scene/level_3/build_system/turret/TurretActual.tscn")

var lulus: bool = true
var _dunia: Node2D = null
var _grid = null


class GridKira extends BuildGrid:
	var kira_komponen: int = 0
	var kira_zon_sama: int = 0

	func zon_komponen(pos: Vector2) -> Dictionary:
		kira_komponen += 1
		return super.zon_komponen(pos)

	func zon_sama(a: Vector2, b: Vector2) -> bool:
		kira_zon_sama += 1
		return super.zon_sama(a, b)


class PetiPalsu extends Node2D:
	var isi: Dictionary = {}

	func bilangan_storan(id: String) -> int:
		return int(isi.get(id, 0))

	func ambil_storan(id: String, baki: int) -> int:
		var ambil: int = mini(baki, int(isi.get(id, 0)))
		isi[id] = int(isi.get(id, 0)) - ambil
		return ambil


class SimpananPalsu extends Node2D:
	var simpanan: Array = []


func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _item(id: String, q: int) -> Dictionary:
	return {"id": id, "nama": id, "ikon_path": "", "scene_path": "", "kuantiti": q}

func _item_dura(id: String, nama: String, dur: int, uid: String) -> Dictionary:
	return {"id": id, "nama": nama, "ikon_path": "", "scene_path": "", "kuantiti": 1, "durability": dur, "uid": uid}


func _event_tekan() -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = Vector2.ZERO
	ev.pressed = true
	return ev


func _event_lepas() -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = Vector2.ZERO
	ev.pressed = false
	return ev


func _tekan(nod: Node) -> void:
	KetukanDunia.lupakan_tindakan()
	nod.set("player_dekat", true)
	nod.call("_on_area_input_event", get_viewport(), _event_tekan(), 0)


func _menu_ui(nod: Node) -> CanvasItem:
	var m = nod.get("menu_ui")
	if m is CanvasItem:
		return m as CanvasItem
	return nod.get_node_or_null("CanvasLayer/MenuUI") as CanvasItem


func _buat_peti(pos: Vector2, isi: Dictionary) -> PetiPalsu:
	var peti := PetiPalsu.new()
	peti.isi = isi.duplicate()
	_dunia.add_child(peti)
	peti.global_position = pos
	peti.add_to_group("Furniture")
	return peti


func _senarai_ada_uid(senarai: Array, uid_cari: String) -> bool:
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str((e.get("data", {}) as Dictionary).get("uid", "")) == uid_cari:
			return true
	return false


func _uji_mp() -> void:
	# MP klien: trigger Fabricator tidak mengulang BFS zon; tab Repair guna cache
	# yang sama dan tidak memanggil grid.zon_sama untuk setiap Storage.
	var inv := get_node("/root/InventoryManager")
	var inv_asal: Array = inv.senarai_barang.duplicate(true)
	var aktif_asal: bool = bool(NetworkManager.aktif)
	var ready_asal: bool = bool(NetworkManager.is_ready)
	var server_asal: bool = bool(NetworkManager.mod_server)
	var user_asal: String = str(NetworkManager.user_id)
	NetworkManager.aktif = true
	NetworkManager.is_ready = true
	NetworkManager.mod_server = false
	NetworkManager.user_id = "1"
	inv.senarai_barang.clear()
	inv.senarai_barang.append(_item_dura("item_0044", "Pickaxe", 55, "mp_beg_1"))

	var peti_mp: Array = []
	for i in 8:
		var p := SimpananPalsu.new()
		p.simpanan = [_item_dura("item_0044", "Pickaxe", 50 - i, "mp_peti_%d" % i)]
		p.add_to_group("Furniture")
		_dunia.add_child(p)
		p.global_position = Vector2(160.0 + i * 16.0, 16.0)
		peti_mp.append(p)
	var kapal_mp := SimpananPalsu.new()
	kapal_mp.simpanan = [_item_dura("item_0044", "Pickaxe", 44, "mp_kapal_1")]
	kapal_mp.add_to_group("Spaceship")
	_dunia.add_child(kapal_mp)
	kapal_mp.global_position = Vector2(192.0, 32.0)

	var fab_mp: Node2D = FABRICATOR.instantiate()
	_dunia.add_child(fab_mp)
	fab_mp.set_meta("server_spawned", true)
	fab_mp.global_position = Vector2(80.0, 80.0)
	await get_tree().process_frame

	var k0: int = _grid.kira_komponen
	var z0: int = _grid.kira_zon_sama
	_tekan(fab_mp)
	var menu_mp := _menu_ui(fab_mp)
	_semak(menu_mp != null and menu_mp.visible, "MP1: trigger Fabricator MP membuka menu")
	_semak(_grid.kira_komponen == k0 and _grid.kira_zon_sama == z0,
		"MP2: trigger Fabricator MP tiada BFS/zon_sama (komponen += %d, zon_sama += %d)"
		% [_grid.kira_komponen - k0, _grid.kira_zon_sama - z0])
	fab_mp.call("_pakai_keadaan", {
		"resipi": 9, "kuantiti": 1, "sedang": false, "berhenti": false,
		"baki": 0, "jumlah": 0, "unit_selesai": 0, "progres": 0.0, "hasil": [], "has_power": true,
	})
	_semak(_grid.kira_komponen == k0 and _grid.kira_zon_sama == z0,
		"MP3: state sync Fabricator MP (mod Craft) tiada BFS/zon_sama")
	var k1: int = _grid.kira_komponen
	var z1: int = _grid.kira_zon_sama
	fab_mp.call("_tukar_mod_perabot", "repair")
	var senarai_mp: Array = fab_mp.get("_senarai_dur") as Array
	_semak(_grid.kira_komponen - k1 <= 1 and _grid.kira_zon_sama == z1,
		"MP4: buka Repair MP guna satu BFS cache, tiada zon_sama berulang (komponen += %d, zon_sama += %d)"
		% [_grid.kira_komponen - k1, _grid.kira_zon_sama - z1])
	_semak(_senarai_ada_uid(senarai_mp, "mp_beg_1") and _senarai_ada_uid(senarai_mp, "mp_peti_0")
			and _senarai_ada_uid(senarai_mp, "mp_kapal_1"),
		"MP5: senarai Repair MP masih ada item beg, Storage dan kapal (jumlah %d)" % senarai_mp.size())
	var k2: int = _grid.kira_komponen
	var z2: int = _grid.kira_zon_sama
	for _i in 10:
		fab_mp.call("_kemas_kini_ui")
	for _i in 5:
		inv.emit_signal("inventory_dikemaskini")
	_semak(_grid.kira_komponen == k2 and _grid.kira_zon_sama == z2,
		"MP6: kemas kini UI/inventori berulang dalam Repair MP guna cache (komponen += %d, zon_sama += %d)"
		% [_grid.kira_komponen - k2, _grid.kira_zon_sama - z2])
	# Storage baharu dalam zon yang sama dikesan selepas cache lama.
	var peti_baru := SimpananPalsu.new()
	peti_baru.simpanan = [_item_dura("item_0044", "Pickaxe", 33, "mp_peti_baru")]
	peti_baru.add_to_group("Furniture")
	_dunia.add_child(peti_baru)
	peti_baru.global_position = Vector2(208.0, 64.0)
	var k3: int = _grid.kira_komponen
	var z3: int = _grid.kira_zon_sama
	fab_mp.call("_kemas_kini_ui")
	var senarai_baru: Array = fab_mp.get("_senarai_dur") as Array
	_semak(_senarai_ada_uid(senarai_baru, "mp_peti_baru")
			and _grid.kira_komponen == k3 + 1 and _grid.kira_zon_sama == z3,
		"MP7: Storage baharu dikesan dengan satu BFS cache sahaja (komponen += %d, zon_sama += %d)"
		% [_grid.kira_komponen - k3, _grid.kira_zon_sama - z3])
	# Pelayan MP: laluan bahan craft kekal tiada BFS (Storage bukan sumber).
	NetworkManager.mod_server = true
	NetworkManager.aktif = false
	var k4: int = _grid.kira_komponen
	var z4: int = _grid.kira_zon_sama
	var ada_pelayan: int = BahanBinaan.bilangan_tersedia(fab_mp, "uji_bahan_ore")
	var senarai_pelayan: Array = BahanBinaan.storan_zona_sama(fab_mp)
	_semak(ada_pelayan == 0 and senarai_pelayan.is_empty()
			and _grid.kira_komponen == k4 and _grid.kira_zon_sama == z4,
		"MP8: pelayan MP tiada BFS bahan craft walau Furniture banyak")

	# Snapshot progres Smelter MP setiap 0.1 s hanya kemas kini progres,
	# bukan bina semula semua label/UI.
	NetworkManager.mod_server = false
	NetworkManager.aktif = true
	NetworkManager.is_ready = true
	var smelter_mp: Node2D = SMELTER.instantiate()
	_dunia.add_child(smelter_mp)
	smelter_mp.global_position = Vector2(48.0, 48.0)
	await get_tree().process_frame
	var keadaan_progres := {
		"resipi": 0, "kuantiti": 1, "sedang": true, "berhenti": false,
		"baki": 1, "jumlah": 1, "unit_selesai": 0, "progres": 0.1, "hasil": [], "has_power": true,
	}
	smelter_mp.call("_pakai_keadaan", keadaan_progres)
	var kad0: Dictionary = (smelter_mp.get("kad_ui") as Array)[0] as Dictionary
	var label_nama: Label = kad0["nama"] as Label
	var bar_kad: ProgressBar = kad0["bar_kemajuan"] as ProgressBar
	label_nama.text = "SENTINEL"
	keadaan_progres["progres"] = 0.2
	smelter_mp.call("_pakai_keadaan", keadaan_progres)
	_semak(label_nama.text == "SENTINEL" and bar_kad != null and absf(bar_kad.value - 20.0) <= 0.1,
		"MP9: snapshot progres Smelter MP tidak bina semula UI (bar=%.1f, label=%s)" % [bar_kad.value if bar_kad != null else -1.0, label_nama.text])
	keadaan_progres["kuantiti"] = 2
	smelter_mp.call("_pakai_keadaan", keadaan_progres)
	_semak(label_nama.text != "SENTINEL",
		"MP10: perubahan bukan progres tetap kemas kini penuh UI Smelter MP")
	keadaan_progres["sedang"] = false
	smelter_mp.call("_pakai_keadaan", keadaan_progres)

	NetworkManager.aktif = aktif_asal
	NetworkManager.is_ready = ready_asal
	NetworkManager.mod_server = server_asal
	NetworkManager.user_id = user_asal
	inv.senarai_barang = inv_asal


func _jalan() -> void:
	_dunia = Node2D.new()
	_dunia.name = "DuniaUji"
	add_child(_dunia)
	var pemain := CharacterBody2D.new()
	pemain.name = "PemainTempatan"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	_dunia.add_child(pemain)
	pemain.global_position = Vector2.ZERO
	await get_tree().process_frame

	_grid = GridKira.new()
	_grid.name = "BuildGrid"
	_grid.add_to_group("BuildGrid")
	_dunia.add_child(_grid)
	for gx in 20:
		for gy in 12:
			_grid._tile[Vector2i(gx, gy)] = BuildGrid.JENIS_LANTAI

	for i in 8:
		_buat_peti(Vector2(16.0 + i * 16.0, 16.0), {"uji_bahan_ore": 10})
	await get_tree().process_frame

	var smelter: Node2D = SMELTER.instantiate()
	_dunia.add_child(smelter)
	smelter.global_position = Vector2(80.0, 80.0)
	await get_tree().process_frame

	# --- BahanBinaan: satu BFS untuk banyak panggilan, kekal merentas bingkai ---
	_grid.kira_komponen = 0
	_grid.kira_zon_sama = 0
	var ada: int = BahanBinaan.bilangan_tersedia(smelter, "uji_bahan_ore")
	_semak(ada == 80, "B1: jumlah bahan dari 8 Storage zon sama = 80 (dapat %d)" % ada)
	_semak(_grid.kira_komponen == 1 and _grid.kira_zon_sama == 0,
		"B2: satu BFS komponen, tiada zon_sama berulang (komponen=%d, zon_sama=%d)" % [_grid.kira_komponen, _grid.kira_zon_sama])
	for _i in 20:
		BahanBinaan.bilangan_tersedia(smelter, "uji_bahan_ore")
	_semak(_grid.kira_komponen == 1, "B3: 20 panggilan tambahan guna cache (komponen=%d)" % _grid.kira_komponen)
	await get_tree().process_frame
	BahanBinaan.bilangan_tersedia(smelter, "uji_bahan_ore")
	_semak(_grid.kira_komponen == 1, "B4: cache kekal ke bingkai baru (komponen=%d)" % _grid.kira_komponen)

	# Tambah Storage baharu dalam zon: jumlah dan cache dikemas kini.
	_buat_peti(Vector2(32.0, 48.0), {"uji_bahan_ore": 5})
	ada = BahanBinaan.bilangan_tersedia(smelter, "uji_bahan_ore")
	_semak(ada == 85 and _grid.kira_komponen == 2,
		"B5: Storage baharu dikesan (ada=%d, komponen=%d)" % [ada, _grid.kira_komponen])

	# Lantai di bawah sumber dibuang: zon tidak lagi bersambung, cache dikemas kini.
	var sel_sumber: Vector2i = _grid.sel_dunia(smelter.global_position)
	_grid._buang_tile(sel_sumber, false)
	ada = BahanBinaan.bilangan_tersedia(smelter, "uji_bahan_ore")
	_semak(ada == 0 and _grid.kira_komponen == 3,
		"B6: sumber tiada di lantai -> 0 bahan, cache dikemas kini (ada=%d, komponen=%d)" % [ada, _grid.kira_komponen])
	_grid._tile[sel_sumber] = BuildGrid.JENIS_LANTAI
	_grid.versi_zon += 1
	ada = BahanBinaan.bilangan_tersedia(smelter, "uji_bahan_ore")
	_semak(ada == 85 and _grid.kira_komponen == 4,
		"B7: lantai dipulihkan -> 85 bahan, cache dikemas kini (ada=%d, komponen=%d)" % [ada, _grid.kira_komponen])

	# --- Semua perabot bermenu: trigger tidak memanggil BFS berulang ---
	var senarai_perabot: Array = [
		["Smelter", smelter],
		["Fabricator", FABRICATOR.instantiate()],
		["Kitchen", KITCHEN.instantiate()],
	]
	var nsmel: Node2D = SMELTER.instantiate()
	nsmel.set_script(NEUTRAL_SMELTER)
	senarai_perabot.append(["SmelterNeutral", nsmel])
	var nfab: Node2D = FABRICATOR.instantiate()
	nfab.set_script(NEUTRAL_FABRICATOR)
	senarai_perabot.append(["FabricatorNeutral", nfab])
	var nkit: Node2D = KITCHEN.instantiate()
	nkit.set_script(NEUTRAL_KITCHEN)
	senarai_perabot.append(["KitchenNeutral", nkit])
	senarai_perabot.append(["Inverter", INVERTER.instantiate()])
	senarai_perabot.append(["Charging", CHARGING.instantiate()])
	senarai_perabot.append(["Solar", SOLAR.instantiate()])
	senarai_perabot.append(["Research", RESEARCH.instantiate()])
	senarai_perabot.append(["Turret", TURRET.instantiate()])
	# Nod sedia ada (smelter) sudah dalam dunia; yang lain belum.
	for i in senarai_perabot.size():
		var nama: String = str(senarai_perabot[i][0])
		var nod: Node2D = senarai_perabot[i][1] as Node2D
		if nod.get_parent() == null:
			_dunia.add_child(nod)
		nod.global_position = Vector2(64.0 + (i % 5) * 32.0, 96.0 + int(i / 5) * 16.0)
	await get_tree().process_frame

	for i in senarai_perabot.size():
		var nama: String = str(senarai_perabot[i][0])
		var nod: Node2D = senarai_perabot[i][1] as Node2D
		# Pindah ke sel lantai lain supaya cache sumber ini mula kosong.
		var pos_semak: Vector2 = Vector2(48.0 + (i % 4) * 32.0, 112.0 + int(i / 4) * 16.0)
		nod.global_position = pos_semak
		_semak(_menu_ui(nod) != null, "%s: nod menu wujud" % nama)
		var k0: int = _grid.kira_komponen
		var z0: int = _grid.kira_zon_sama
		_tekan(nod)
		var menu := _menu_ui(nod)
		_semak(menu != null and menu.visible, "%s: trigger membuka menu" % nama)
		_semak(_grid.kira_komponen - k0 <= 1 and _grid.kira_zon_sama - z0 == 0,
			"%s: trigger tiada BFS/zon_sama berulang (komponen += %d, zon_sama += %d)" % [nama, _grid.kira_komponen - k0, _grid.kira_zon_sama - z0])
		if menu != null:
			menu.visible = false

	# Smelter: kemas kini UI berulang merentas bingkai tidak mengulang BFS.
	_tekan(smelter)
	var k_smel: int = _grid.kira_komponen
	for _i in 10:
		smelter.call("_kemas_kini_ui")
	await get_tree().process_frame
	for _i in 10:
		smelter.call("_kemas_kini_ui")
	_semak(_grid.kira_komponen == k_smel,
		"F1: kemas_kini_ui berulang tidak mengulang BFS (komponen %d -> %d)" % [k_smel, _grid.kira_komponen])
	# Dua event dalam bingkai sama tidak menutup menu yang baru dibuka.
	var menu_smel := _menu_ui(smelter)
	menu_smel.visible = false
	KetukanDunia.lupakan_tindakan()
	smelter.set("player_dekat", true)
	smelter.call("_on_area_input_event", get_viewport(), _event_tekan(), 0)
	smelter.call("_on_area_input_event", get_viewport(), _event_tekan(), 0)
	_semak(menu_smel.visible, "F2: dua event ketukan dalam bingkai sama tidak terus menutup menu")
	if menu_smel.visible:
		smelter.call("_on_butang_tutup_pressed")

	# --- Storage: data sama tidak bina semula 40 slot; double-tap tidak tutup ---
	var stor: Node2D = STORAGE.instantiate()
	_dunia.add_child(stor)
	stor.global_position = Vector2(80.0, 48.0)
	await get_tree().process_frame
	stor.set("simpanan", [_item("item_0009", 5), _item("item_0001", 3)])
	stor.call("_kemas_kini_senarai")
	var grid_s: GridContainer = stor.get("grid_simpanan") as GridContainer
	_semak(grid_s != null and grid_s.get_child_count() == 20,
		"S1: grid Storage ada 20 slot")
	var slot_id: int = grid_s.get_child(0).get_instance_id()
	_tekan(stor)
	var menu_s := _menu_ui(stor)
	_semak(menu_s != null and menu_s.visible, "S2: trigger membuka menu Storage")
	_semak(grid_s.get_child(0).get_instance_id() == slot_id,
		"S3: buka Storage dengan data sama tidak bina semula slot")
	_tekan(stor)
	_semak(menu_s != null and not menu_s.visible, "S4: ketukan kedua menutup menu Storage")
	_tekan(stor)
	_semak(menu_s != null and menu_s.visible and grid_s.get_child(0).get_instance_id() == slot_id,
		"S5: buka semula Storage guna slot sedia ada")
	# Tutup, kemudian dua event dalam bingkai sama: hanya satu buka, tidak terus tutup.
	_tekan(stor)
	KetukanDunia.lupakan_tindakan()
	stor.set("player_dekat", true)
	stor.call("_on_area_input_event", get_viewport(), _event_tekan(), 0)
	stor.call("_on_area_input_event", get_viewport(), _event_tekan(), 0)
	_semak(menu_s != null and menu_s.visible and grid_s.get_child(0).get_instance_id() == slot_id,
		"S6: dua event ketukan dalam bingkai sama hanya buka Storage sekali")

	# Kerja teks/berat tidak berulang setiap bingkai bila data Storage sama.
	stor.set("kira_kemas_berat", 0)
	stor.set("kira_kemas_teks", 0)
	for _i in 40:
		stor.call("_process", 0.02)
	_semak(int(stor.get("kira_kemas_berat")) == 0 and int(stor.get("kira_kemas_teks")) == 0,
		"S7: 40 bingkai data sama tiada kira semula berat/teks (berat=%d, teks=%d)"
		% [int(stor.get("kira_kemas_berat")), int(stor.get("kira_kemas_teks"))])

	# Salinan tekan lewat ke bingkai baru (belum lepas jari) tidak menutup menu.
	if menu_s.visible:
		stor.call("_on_butang_tutup_pressed")
	stor.set("player_dekat", true)
	KetukanDunia.posisi_ketukan(_event_lepas())
	KetukanDunia.lupakan_tindakan()
	KetukanDunia.posisi_ketukan(_event_tekan())
	stor.call("_on_area_input_event", get_viewport(), _event_tekan(), 0)
	_semak(menu_s.visible, "S8: ketukan baharu membuka Storage")
	await get_tree().process_frame
	KetukanDunia.posisi_ketukan(_event_tekan())
	stor.call("_on_area_input_event", get_viewport(), _event_tekan(), 0)
	_semak(menu_s.visible, "S9: salinan tekan lewat bingkai tanpa lepas tidak menutup menu")
	KetukanDunia.posisi_ketukan(_event_lepas())
	await get_tree().process_frame
	KetukanDunia.posisi_ketukan(_event_tekan())
	stor.call("_on_area_input_event", get_viewport(), _event_tekan(), 0)
	_semak(not menu_s.visible, "S10: ketukan selepas lepas jari menutup menu seperti biasa")
	KetukanDunia.posisi_ketukan(_event_lepas())
	KetukanDunia.lupakan_tindakan()

	# Ikon perabot siap: jana() berat tidak dipanggil untuk sebarang prompt.
	var kunci_perabot: Array = ["smelter", "kitchen", "fabricator", "storage",
		"charging", "inverter", "solar", "research", "turret", "factory"]
	var jana_awal: int = int(IkonWarnaRef.jumlah_jana)
	for kunci in kunci_perabot:
		var jenis: String = "perabot_" + str(kunci)
		var laluan: String = str(IkonWarnaRef.SIAP.get(jenis, ""))
		var sumber: Texture2D = load(str(IkonWarnaRef.SUMBER_LALAI.get(jenis, ""))) as Texture2D
		var ikon_siap: Texture2D = IkonWarnaRef.ikon(sumber, IkonWarnaRef.BIRU, jenis)
		_semak(not laluan.is_empty() and ResourceLoader.exists(laluan) and ikon_siap != null,
			"I1: ikon %s guna PNG siap (%s)" % [jenis, laluan])
	_semak(int(IkonWarnaRef.jumlah_jana) == jana_awal,
		"I2: semua ikon perabot dimuat tanpa IkonWarna.jana (jana += %d)"
		% (int(IkonWarnaRef.jumlah_jana) - jana_awal))

	# calon_terdekat: banyak panggilan dalam bingkai sama kongsi satu imbasan.
	var pemain_u: Node2D = get_tree().get_first_node_in_group("Player") as Node2D
	smelter.global_position = pemain_u.global_position + Vector2(8.0, 0.0)
	smelter.set("player_dekat", true)
	var imbasan0: int = int(IKON.kira_imbas_calon)
	var calon_a: Dictionary = IKON.calon_terdekat(pemain_u)
	var calon_b: Dictionary = IKON.calon_terdekat(pemain_u)
	_semak(not calon_a.is_empty() and calon_a.get("nod") == smelter and calon_a.get("nod") == calon_b.get("nod")
			and int(IKON.kira_imbas_calon) == imbasan0 + 1,
		"I3: calon_terdekat satu imbasan untuk beberapa panggilan dalam bingkai sama (imbas += %d)"
		% (int(IKON.kira_imbas_calon) - imbasan0))
	smelter.set("player_dekat", false)

	# MenuUI baharu dikesan melalui kumpulan, bukan find_children setiap bingkai.
	var menu_uji := Control.new()
	menu_uji.name = "MenuUI"
	_dunia.add_child(menu_uji)
	await get_tree().process_frame
	menu_uji.visible = true
	_semak(KetukanDunia.ada_ui_terbuka(_dunia, true),
		"K1: MenuUI baharu yang kelihatan dikesan sebagai UI terbuka")
	menu_uji.visible = false
	_semak(not KetukanDunia.ada_ui_terbuka(_dunia, true),
		"K2: MenuUI tersembunyi tidak mengunci UI dunia")
	menu_uji.queue_free()

	await _uji_mp()

	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
