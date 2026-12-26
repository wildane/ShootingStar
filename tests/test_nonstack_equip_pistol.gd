extends Node2D

## Ujian headless pembetulan Wildan:
## - Equipment/Aurora/dron/weapon tidak stack: satu item satu slot.
## - Equip hanya pindah 1 unit ke slot equipment; baki kekal dalam beg.
## - Label slot equipment kekal Head/Body/Leg/Hand/Backpack.
## - Butang Craft kad Gun buat Gun (item_0043), bukan Aurora Backpack.
## - Nama paparan pistol ialah "Gun".

const FAB_SCENE := preload("res://scene/level_3/build_system/fabricator/Fabricator_Actual.tscn")
const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")

const ID_GUN := "item_0043"
const ID_HEAD := "item_0039"
const IKON_BESI := "res://scene/Item/0001BasicIronOre/Image_959.png"

var lulus: bool = true
var _panel: Control = null
var _pemain: Node2D = null


func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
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
		if syarat.call():
			return true
		await get_tree().process_frame
	return bool(syarat.call())


func _inv() -> Node:
	return get_node("/root/InventoryManager")


func _set_inv(senarai: Array) -> void:
	var inv := _inv()
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)


func _bil_entri(id_item: String) -> int:
	var n := 0
	for e in _inv().senarai_barang:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			n += 1
	return n


func _semua_satu(id_item: String) -> bool:
	var ada_yang_bukan_satu := false
	for e in _inv().senarai_barang:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			if int(e.get("kuantiti", 0)) != 1:
				ada_yang_bukan_satu = true
	return not ada_yang_bukan_satu


func _steel(n: int) -> Dictionary:
	return {
		"id": "item_0009", "nama": "Steel",
		"ikon": load("res://scene/Item/0009Steel/Image_steel.png") as Texture2D,
		"ikon_path": "res://scene/Item/0009Steel/Image_steel.png",
		"scene_path": "res://scene/Item/0009Steel/Steel.tscn",
		"kuantiti": n,
	}


func _silica(n: int) -> Dictionary:
	return {
		"id": "item_0003", "nama": "Raw Silica",
		"ikon": load("res://scene/Item/0003RawSilica/Image_495.png") as Texture2D,
		"ikon_path": "res://scene/Item/0003RawSilica/Image_495.png",
		"scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn",
		"kuantiti": n,
	}


func _buka_panel(mod: String) -> Control:
	_panel = SHIP_PANEL.new()
	_panel.name = "PanelUjiNonStack"
	add_child(_panel)
	_panel.sediakan(null, mod)
	_panel.show_inventory()
	await _tunggu(120)
	return _panel


func _cari_indeks_resipi(fab: Node, nama: String) -> int:
	var resipi: Array = fab.get("senarai_resipi")
	for i in resipi.size():
		if str((resipi[i] as Dictionary).get("nama", "")) == nama:
			return i
	return -1


func _keluaran_ada(fab: Node, id_item: String) -> bool:
	for e in fab.get("inventori_perabot"):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			return true
	return false


func _jalan() -> void:
	await _tunggu(80)

	# 1) Non-stack: 2 Helmet Aurora = 2 entri berasingan; Gun dan dron juga.
	_set_inv([])
	for i in 2:
		_inv().tambah_item(EquipAuroraRef.data_item("head"), true)
	for i in 2:
		_inv().tambah_item({
			"id": ID_GUN, "nama": "Basic EVA Blaster",
			"ikon": load("res://scene/Item/0043Pistol/Image_pistol.png") as Texture2D,
			"ikon_path": "res://scene/Item/0043Pistol/Image_pistol.png",
			"scene_path": "res://scene/Item/0043Pistol/0043Pistol.tscn",
		}, true)
	for i in 2:
		_inv().tambah_item({
			"id": "drone_ringan", "nama": "Mk I Combat Drone", "kuantiti": 1,
		}, true)
	_semak(_bil_entri(ID_HEAD) == 2 and _semua_satu(ID_HEAD)
			and _bil_entri(ID_GUN) == 2 and _semua_satu(ID_GUN)
			and _bil_entri("drone_ringan") == 2 and _semua_satu("drone_ringan"),
		"N1: 2 Helmet, 2 Gun dan 2 dron jadi entri berasingan (qty 1 setiap satu)")

	# 2) Fabricator: craft 2 Helmet melalui butang kad -> 2 slot output berasingan.
	_set_inv([])
	var fab = FAB_SCENE.instantiate()
	add_child(fab)
	await _tunggu(160)
	fab.set("has_power", true)
	var idx_head := _cari_indeks_resipi(fab, "Basic EVA Helmet")
	_semak(idx_head >= 0, "N2: resipi Basic EVA Helmet wujud (indeks %d)" % idx_head)
	_set_inv([_steel(2), _silica(2)])
	fab.set("resipi_semasa", idx_head)
	fab.set("kuantiti_pilihan", 2)
	var kad_head: Dictionary = (fab.get("kad_ui") as Array)[idx_head]
	(kad_head["butang_craft"] as Button).pressed.emit()
	var siap_head: bool = await _tunggu_syarat(9000, func():
		var h: Array = fab.get("inventori_perabot")
		var n := 0
		for e in h:
			if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_HEAD:
				n += 1
		return n == 2 and not bool(fab.get("sedang_lebur")))
	var out_head: Array = fab.get("inventori_perabot")
	_semak(siap_head and out_head.size() == 2 and _semua_satu_output(out_head, ID_HEAD),
		"N3: craft 2 Helmet Aurora hasilkan 2 entri output berasingan")
	for i in 2:
		fab.call("_ambil_hasil", 0)
	await _tunggu(100)
	_semak(_bil_entri(ID_HEAD) == 2 and _semua_satu(ID_HEAD),
		"N4: ambil 2 Helmet dari output -> beg ada 2 slot berasingan")

	# 3) Equip 1 unit sahaja + label slot kekal "Head".
	_pemain = ASTRO_SCENE.instantiate() as Node2D
	_pemain.set_meta("local", true)
	add_child(_pemain)
	await _tunggu(160)
	var panel := await _buka_panel("pemain_equipment")
	panel.call("_pasang_aurora", EquipAuroraRef.data_item("head"))
	await _tunggu(140)
	var baki_head := _bil_entri(ID_HEAD)
	var slot_ganti: Dictionary = panel.get("_slot_ganti")
	var slot_head = slot_ganti.get("head", {}).get("slot")
	var label_head = slot_head.get_meta("label_slot") if is_instance_valid(slot_head) else null
	_semak(EquipAuroraRef.slot_aktif(_pemain, "head") and baki_head == 1
			and int(_inv().bilangan_item(ID_HEAD)) == 1,
		"N5: equip 1 Helmet -> 1 unit masuk slot equipment, baki 1 kekal dalam beg")
	_semak(is_instance_valid(label_head) and (label_head as Label).text == "Head",
		"N6: label slot kekal 'Head' selepas equip (%s)" % ((label_head as Label).text if is_instance_valid(label_head) else "tiada"))
	_semak(_bil_slot_grid(panel.get("grid_beg"), ID_HEAD) == 1,
		"N6b: grid Player papar 1 Helmet (baki); unit equipped tidak keluar dalam grid")
	panel.call("_tanggal_aurora", {"id": ID_HEAD})
	await _tunggu(140)
	_semak(not EquipAuroraRef.slot_aktif(_pemain, "head")
			and _bil_entri(ID_HEAD) == 2 and _semua_satu(ID_HEAD),
		"N7: unequip pulangkan 1 Helmet -> beg ada 2 slot berasingan")
	# N7b: inventori lama/MP belum sync masih simpan unit equipped + baki.
	# Grid mesti sembunyi 1 unit equipped sahaja, baki tetap kelihatan.
	EquipAuroraRef.set_slot(_pemain, "head", true)
	_pemain.set_meta("equip_dipindah", false)
	panel.call("segarkan")
	await _tunggu(120)
	_semak(_bil_entri(ID_HEAD) == 2 and _bil_slot_grid(panel.get("grid_beg"), ID_HEAD) == 1,
		"N7b: grid sembunyi 1 unit equipped dan kekalkan baki 1 Helmet")
	EquipAuroraRef.set_slot(_pemain, "head", false)
	_pemain.set_meta("equip_dipindah", true)
	panel.call("segarkan")
	await _tunggu(120)
	panel.queue_free()
	_panel = null
	_pemain.queue_free()
	_pemain = null
	await _tunggu(100)
	fab.queue_free()
	await _tunggu(120)

	# 4) Butang Craft kad Gun buat Gun (item_0043), bukan Aurora Backpack.
	_set_inv([])
	var fab2 = FAB_SCENE.instantiate()
	add_child(fab2)
	await _tunggu(160)
	fab2.set("has_power", true)
	var idx_gun := _cari_indeks_resipi(fab2, "Basic EVA Blaster")
	var idx_jet := _cari_indeks_resipi(fab2, "Basic EVA Jetpack")
	_semak(idx_gun >= 0 and idx_jet >= 0 and idx_gun != idx_jet,
		"N8: resipi Basic EVA Blaster (indeks %d) dan Basic EVA Jetpack (indeks %d) berasingan" % [idx_gun, idx_jet])
	var r_gun: Dictionary = (fab2.get("senarai_resipi") as Array)[idx_gun]
	var bahan: Array = r_gun.get("bahan", [])
	_semak(bahan.size() == 1 and str(bahan[0].get("id", "")) == "item_0009"
			and int(bahan[0].get("kuantiti", 0)) == 1,
		"N9: resepi Gun kekal 1 Steel")
	_set_inv([_steel(1)])
	fab2.set("resipi_semasa", idx_jet)
	var kad_gun: Dictionary = (fab2.get("kad_ui") as Array)[idx_gun]
	(kad_gun["butang_craft"] as Button).pressed.emit()
	await _tunggu(80)
	_semak(int(fab2.get("resipi_semasa")) == idx_gun,
		"N10: tekan Craft kad Gun pilih resepi Gun (%d)" % int(fab2.get("resipi_semasa")))
	var siap_gun: bool = await _tunggu_syarat(5000, func():
		return _keluaran_ada(fab2, ID_GUN) and not bool(fab2.get("sedang_lebur")))
	_semak(siap_gun and _keluaran_ada(fab2, ID_GUN) and not _keluaran_ada(fab2, "item_0042"),
		"N11: Craft kad Basic EVA Blaster hasilkan Basic EVA Blaster item_0043, bukan Basic EVA Jetpack")
	var nama_keluar := str((fab2.call("_keluaran_resipi") as Array)[0].get("nama", ""))
	_semak(nama_keluar == "Basic EVA Blaster", "N12: nama paparan keluaran ialah Basic EVA Blaster (%s)" % nama_keluar)
	fab2.queue_free()
	await _tunggu(100)
	_set_inv([])
	print("LULUS=" + str(lulus).to_lower())
	get_tree().quit(0 if lulus else 1)


func _bil_slot_grid(grid, id_item: String) -> int:
	if not is_instance_valid(grid):
		return -1
	var n := 0
	for anak in grid.get_children():
		var d = anak.get("data")
		if typeof(d) == TYPE_DICTIONARY and str(d.get("id", "")) == id_item:
			n += 1
	return n

func _semua_satu_output(senarai: Array, id_item: String) -> bool:
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			if int(e.get("kuantiti", 0)) != 1:
				return false
	return true
