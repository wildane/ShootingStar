extends Node2D

## Ujian headless trigger perabot tidak mengulang kerja berat:
## - BahanBinaan hanya kira BFS zon bina sekali untuk satu sumber/zon, walaupun
##   bilangan_tersedia dipanggil banyak kali merentas bingkai.
## - Cache dikemas kini bila Storage baharu ditambah atau lantai zon berubah.
## - Buka menu Smelter/Fabricator/Kitchen (termasuk neutral) dan perabot lain
##   tidak memanggil BFS berulang (zon_sama tidak dipanggil).
## - Storage tidak membina semula 40 slot bila data tidak berubah, dan dua
##   event ketukan dalam bingkai sama tidak menutup menu yang baru dibuka.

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


func _event_tekan() -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = Vector2.ZERO
	ev.pressed = true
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

	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
