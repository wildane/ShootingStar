extends Node2D

## Ujian headless: Space Suit (item_0037) sudah dibuang sepenuhnya.
## - Tiada resipi, drop/loot, teks UI atau aset Space Suit.
## - Save SP lama dengan Space Suit dibersihkan masa load tanpa item hantu.
## - Data MP lama (inventori, storage, kapal, lokasi) dibersihkan.
## - UI Equipment tiada slot/teks Space Suit; equipment Aurora kekal.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const STORAGE_SCENE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const SHIP_SCENE := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const SERVER_RESIPI := preload("res://server/server_resipi.gd")
const ID_SUIT := "item_0037"
const SLOT := "uji_buang_suit"
const EMAIL := "buangsuit@shootingstar.test"

var lulus: bool = true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _item(id: String, nama: String = "Item", qty: int = 1) -> Dictionary:
	return {"id": id, "nama": nama, "ikon_path": "", "scene_path": "", "kuantiti": qty}

func _kumpul_id(senarai) -> Array:
	var ids: Array = []
	if typeof(senarai) != TYPE_ARRAY:
		return ids
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY:
			ids.append(str(e.get("id", "")))
	return ids

func _ada_teks_suit(nod: Node) -> bool:
	if nod == null:
		return false
	var _bersih := func(teks: String) -> String:
		return teks.replace("Basic Space Suit", "")
	if nod is Control:
		var c := nod as Control
		if "Space Suit" in str(_bersih.call(str(c.tooltip_text))) or "SlotEquipSuit" in str(c.name):
			return true
	if nod is Label and "Space Suit" in str(_bersih.call((nod as Label).text)):
		return true
	if nod is Button and "Space Suit" in str(_bersih.call((nod as Button).text)):
		return true
	for anak in nod.get_children():
		if _ada_teks_suit(anak):
			return true
	return false

func _semak_resipi() -> void:
	var skrip_resipi = load("res://server/server_resipi.gd")
	var peta: Dictionary = skrip_resipi.get_script_constant_map()
	var ada: bool = false
	for kunci in ["FABRICATOR_RESIPI", "SMELTER_RESIPI", "KITCHEN_RESIPI"]:
		var senarai = peta.get(kunci, [])
		if typeof(senarai) != TYPE_ARRAY:
			continue
		for r in senarai:
			if typeof(r) != TYPE_DICTIONARY:
				continue
			for b in r.get("bahan", []):
				if typeof(b) == TYPE_DICTIONARY and str(b.get("id", "")) == ID_SUIT:
					ada = true
			for o in r.get("keluaran", []):
				if typeof(o) == TYPE_DICTIONARY and str(o.get("id", "")) == ID_SUIT:
					ada = true
	_semak(not ada, "R1: tiada resipi fabricator/smelter/kitchen guna Space Suit")
	_semak(not ResourceLoader.exists("res://scene/Item/0037SpaceSuit/SpaceSuit.tscn")
			and not ResourceLoader.exists("res://scene/astro/EquipSuit.gd"),
		"R2: scene/skrip Space Suit sudah tiada")

func _cari_fail_sama(folder: String, ext: Array, corak: Array, kecuali: Array) -> Array:
	var jumpa: Array = []
	var d := DirAccess.open(folder)
	if d == null:
		return jumpa
	d.list_dir_begin()
	var nama := d.get_next()
	while nama != "":
		if d.current_is_dir():
			if not nama.begins_with("."):
				jumpa.append_array(_cari_fail_sama(folder.path_join(nama), ext, corak, kecuali))
		else:
			var sah: bool = false
			for e in ext:
				if nama.ends_with(str(e)):
					sah = true
			if sah and not kecuali.has(folder.path_join(nama)):
				var f := FileAccess.open(folder.path_join(nama), FileAccess.READ)
				if f != null:
					# Nama paparan baharu item_0038 (Basic Space Suit) bukan item Space Suit lama.
					# Komen dikecualikan; semakan fokus pada kod dan teks sebenar.
					var teks := ""
					for baris in f.get_as_text().replace("Basic Space Suit", "").split("\n"):
						if not baris.strip_edges().begins_with("#"):
							teks += baris + "\n"
					f.close()
					for c in corak:
						if str(c) in teks:
							jumpa.append("%s (%s)" % [folder.path_join(nama), str(c)])
		nama = d.get_next()
	d.list_dir_end()
	return jumpa

func _semak_sumber() -> void:
	var corak := ["item_0037", "Space Suit", "EquipSuit", "SuitVisual", "0037SpaceSuit"]
	var kecuali := [
		"res://scene/Item/ItemDibuang.gd",
		"res://SaveManager.gd",
	]
	var jumpa_scene: Array = _cari_fail_sama("res://scene", [".gd", ".tscn"], corak, kecuali)
	var jumpa_server: Array = _cari_fail_sama("res://server", [".gd"], ["item_0037", "Space Suit", "EquipSuit", "SuitVisual", "0037SpaceSuit"], [])
	_semak(jumpa_scene.is_empty(), "S1: tiada rujukan Space Suit dalam scene/UI/drop (%s)" % str(jumpa_scene))
	_semak(jumpa_server.is_empty(), "S2: tiada rujukan Space Suit dalam server (%s)" % str(jumpa_server))

func _semak_save_lama() -> void:
	SaveManager.sesi_mp = false
	SaveManager.hapus_slot(SLOT)
	var data := {
		"versi_simpanan": 1,
		"inventory_items": [
			_item(ID_SUIT, "Space Suit"),
			_item("item_0009", "Steel", 2),
		],
		"placed_objects": [], "plans": [], "spawner_data": {},
		"bags": [{
			"pos_x": 120.0, "pos_y": 140.0, "baki_despawn": 60.0,
			"simpanan": [_item(ID_SUIT, "Space Suit"), _item("item_0010", "Bottle of Water")],
		}],
		"player_data": {
			"pos_x": 0.0, "pos_y": 0.0, "hp": 10, "tenaga": 100.0,
			"hunger": 100.0, "thirsty": 100.0,
			"suit_dipasang": true, "suit_dura": 42,
			"aurora_dipasang": 2, "peralatan": {"head": "item_0039"},
			"peralatan_dura": {"head": 88}, "kepala": 87,
			"tool_weapon": {"left_hand": "", "right_hand": "", "drone": ""},
			"tool_weapon_data": {}, "equip_dipindah": true,
		},
	}
	SaveManager._tulis_fail_slot(SLOT, data)
	SaveManager.tetapkan_slot(SLOT)
	SaveManager.load_game(get_tree().current_scene)
	var inv = get_node_or_null("/root/InventoryManager")
	_semak(inv != null and _kumpul_id(inv.senarai_barang).count(ID_SUIT) == 0
			and _kumpul_id(inv.senarai_barang).count("item_0009") == 1,
		"L1: save SP lama -> item Space Suit dibuang, Steel kekal")
	_semak(not SaveManager.data_player.has("suit_dipasang")
			and not SaveManager.data_player.has("suit_dura"),
		"L2: medan suit lama dibuang dari player_data")
	var beg := get_tree().get_first_node_in_group("BegBarang")
	_semak(beg != null and _kumpul_id(beg.get("simpanan")).count(ID_SUIT) == 0
			and (beg.get("simpanan") as Array).size() == 1,
		"L3: beg lama dibersihkan daripada Space Suit")
	var fail := SaveManager._baca_fail_slot(SaveManager._laluan_slot(SLOT))
	var teks_fail := JSON.stringify(fail)
	_semak(not (ID_SUIT in teks_fail) and not ("suit_dipasang" in teks_fail)
			and not ("suit_dura" in teks_fail),
		"L4: fail save ditulis semula tanpa entri Space Suit")
	var p := ASTRO_SCENE.instantiate() as Node2D
	p.set_meta("local", true)
	add_child(p)
	await _tunggu(100)
	SaveManager.pakai_data_player(p)
	_semak(p.get_node_or_null("SuitVisual") == null and not p.has_meta("suit_aktif")
			and _kumpul_id(inv.senarai_barang).count(ID_SUIT) == 0,
		"L5: pemain lama tiada effect/visual Space Suit")
	_semak(EquipAuroraRef.slot_items(p) == {"head": "item_0039"}
			and EquipAuroraRef.slot_aktif(p, "head"),
		"L6: equipment Aurora lain kekal selepas load save lama")
	p.queue_free()
	if beg != null:
		beg.queue_free()
	await _tunggu(80)
	SaveManager.hapus_slot(SLOT)
	SaveManager.slot_aktif = ""
	SaveManager.data_player = {}

func _semak_storage_ship() -> void:
	var storage = STORAGE_SCENE.instantiate()
	add_child(storage)
	await _tunggu(60)
	storage.call("pakai_data_simpanan_tambahan", {"simpanan_storan": [
		_item(ID_SUIT, "Space Suit"), _item("item_0009", "Steel", 2)]})
	var ids_st: Array = _kumpul_id(storage.get("simpanan"))
	_semak(ids_st.count(ID_SUIT) == 0 and ids_st.count("item_0009") == 1,
		"L7: storage lama buang Space Suit, Steel kekal")
	storage.queue_free()
	await _tunggu(40)

	var ship = SHIP_SCENE.instantiate()
	add_child(ship)
	await _tunggu(80)
	ship.call("pakai_data_simpanan_tambahan", {"simpanan_kapal": [
		_item(ID_SUIT, "Space Suit"), _item("item_0010", "Bottle of Water")]})
	var ids_kapal: Array = _kumpul_id(ship.get("simpanan"))
	_semak(ids_kapal.count(ID_SUIT) == 0 and ids_kapal.count("item_0010") == 1,
		"L8: kapal lama buang Space Suit, Bottle of Water kekal")
	ship.queue_free()
	await _tunggu(40)

func _semak_mp_lama() -> void:
	# Inventori MP lama dari fail.
	var f := FileAccess.open("user://pemain_inventori.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({EMAIL: [_item(ID_SUIT, "Space Suit"), _item("item_0009", "Steel", 1)]}))
		f.close()
	var srv = SERVER_RESIPI.new()
	add_child(srv)
	srv.call("_muat_inventori")
	var inv_mp: Array = (srv.get("_inventori_klien") as Dictionary).get(EMAIL, [])
	_semak(_kumpul_id(inv_mp).count(ID_SUIT) == 0 and _kumpul_id(inv_mp).count("item_0009") == 1,
		"M1: inventori MP lama dibersihkan masa load")
	var teks_mp := ""
	var fi := FileAccess.open("user://pemain_inventori.json", FileAccess.READ)
	if fi != null:
		teks_mp = fi.get_as_text()
		fi.close()
	_semak(not (ID_SUIT in teks_mp), "M2: fail inventori MP disimpan semula tanpa Space Suit")
	var srv_st = load("res://server/server_storage.gd").new()
	add_child(srv_st)
	var st: Array = srv_st.call("_storage_bersih_simpanan", [
		_item(ID_SUIT, "Space Suit"), _item("item_0009", "Steel", 1)])
	_semak(_kumpul_id(st).count(ID_SUIT) == 0 and _kumpul_id(st).count("item_0009") == 1,
		"M3: simpanan storage MP lama dibersihkan")
	srv_st.queue_free()
	var srv_kapal = load("res://server/server_kapal.gd").new()
	add_child(srv_kapal)
	var kapal: Dictionary = srv_kapal.call("_kapal_norm", {"jenis": "kapal_kecil",
		"simpanan": [_item(ID_SUIT, "Space Suit"), _item("item_0010", "Bottle of Water")]}, 1)
	_semak(_kumpul_id(kapal.get("simpanan")).count(ID_SUIT) == 0
			and _kumpul_id(kapal.get("simpanan")).count("item_0010") == 1,
		"M4: simpanan kapal MP lama dibersihkan")
	srv_kapal.queue_free()
	# Rekod lokasi MP lama dengan suit true -> dibuang.
	srv.set("_inventori_klien", {EMAIL: [_item(ID_SUIT, "Space Suit", 1)]})
	var rekod := {"x": 50.0, "y": 60.0, "state": "base", "suit": true, "suit_dura": 30,
		"aurora": 0, "peralatan": {}, "tool_weapon": {}}
	srv.call("_migrasi_equip_lama_mp", EMAIL, rekod)
	_semak(bool(rekod.get("equip_dipindah", false))
			and _kumpul_id((srv.get("_inventori_klien") as Dictionary).get(EMAIL, [])).count(ID_SUIT) == 0,
		"M5: migrasi MP lama buang Space Suit dari inventori")
	var lok: Dictionary = srv.call("_rekod_lokasi_dari_klien", {
		"lokasi": Vector2(10.0, 20.0), "state": "base", "suit": true, "suit_dura": 20,
		"aurora": 2, "peralatan": {"head": "item_0039"}, "tool_weapon": {},
		"jantina": "lelaki", "kepala": 87,
	})
	_semak(not (lok as Dictionary).has("suit") and not (lok as Dictionary).has("suit_dura"),
		"M6: rekod lokasi MP baharu tiada medan Space Suit")
	# Reject old client request to equip suit.
	_semak(srv.has_method("_equip_aksi"), "M7: server MP ada laluan equip")
	srv.queue_free()
	await _tunggu(40)

func _semak_ui() -> void:
	var pemain := CharacterBody2D.new()
	pemain.name = "PemainUjiSuit"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	add_child(pemain)
	var panel = SHIP_PANEL.new()
	add_child(panel)
	panel.sediakan(null, "pemain_equipment")
	await _tunggu(120)
	var slot_ganti: Dictionary = panel.get("_slot_ganti")
	_semak(slot_ganti.has("body") and slot_ganti.has("head") and slot_ganti.has("leg")
			and slot_ganti.has("hand") and slot_ganti.has("backpack"),
		"U1: UI Equipment masih ada 5 slot Aurora")
	_semak(panel.get("slot_equip") == null and not panel.has_method("_kemas_kini_slot_equip")
			and not panel.has_method("_pasang_suit") and not panel.has_method("_tanggal_suit"),
		"U2: UI Equipment tiada slot/fungsi Space Suit")
	_semak(not _ada_teks_suit(panel),
		"U3: tiada label/tooltip Space Suit dalam UI")
	panel.queue_free()
	pemain.queue_free()
	await _tunggu(60)

func _jalan() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	_semak_resipi()
	_semak_sumber()
	await _semak_save_lama()
	await _semak_storage_ship()
	await _semak_mp_lama()
	await _semak_ui()
	print("HASIL SPACE SUIT DIBUANG: " + ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)
