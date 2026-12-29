extends Node2D

## Ujian panel Player (Equipment / Tools & Weapon):
## - drag item Aurora dari beg ke slot Equipment (termasuk hujung slot yang
##   bertindih tolerance dengan slot jiran) dan drag keluar untuk tanggal.
## - highlight hanya satu slot semasa klik/drag walaupun item jenis sama.
## - double-tap item belum dipakai memasang ke slot betul dan memaparkan ikon.
## - double-tap item Tool/Attachment memasang ke slot betul.
## - pulihkan equipment SP (termasuk save lama tanpa equip_dipindah) kekal
##   selepas beberapa saat dan selepas inventory_dikemaskini.

const INVENTORI_UI := preload("res://scene/Inventory/PlayerInventory.tscn")
const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")
const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const SLOT := "slot_uji_equip_panel_pemain"
const EQ := {
	"body": "item_0038", "head": "item_0039", "leg": "item_0040",
	"hand": "item_0041", "backpack": "item_0042",
}

var lulus: bool = true
var _pemain: CharacterBody2D = null
var _ui: Control = null
var _panel: Control = null

func _ready() -> void:
	get_window().size = Vector2i(280, 480)
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _item(id: String, nama: String, kuantiti: int = 1) -> Dictionary:
	var def: Dictionary = {}
	for slot in EquipAuroraRef.SLOTS:
		var d: Dictionary = EquipAuroraRef.data_item(str(slot))
		if str(d.get("id", "")) == id:
			def = d.duplicate(true)
			break
	if def.is_empty():
		def = {"id": id, "nama": nama, "ikon": null, "ikon_path": "",
			"scene_path": "", "kuantiti": kuantiti}
	return def

func _set_inv(senarai: Array) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai)
	inv.set("_memulihkan", false)

func _hantar_tetikus(pos: Vector2, ditekan: bool) -> void:
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = ditekan
	mb.position = pos
	mb.global_position = pos
	Input.parse_input_event(mb)

func _hantar_gerak(pos: Vector2, tombol: bool) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	mm.global_position = pos
	mm.button_mask = MOUSE_BUTTON_MASK_LEFT if tombol else 0
	Input.parse_input_event(mm)

func _tekan(pos: Vector2) -> void:
	_hantar_gerak(pos, false)
	await get_tree().process_frame
	_hantar_tetikus(pos, true)
	await get_tree().process_frame

func _lepas(pos: Vector2) -> void:
	_hantar_tetikus(pos, false)
	await get_tree().process_frame
	await get_tree().process_frame

func _cari_slot_grid(id: String) -> Control:
	var grid := _panel.get("grid_beg") as GridContainer
	for anak in grid.get_children():
		var data = anak.get("data")
		if typeof(data) == TYPE_DICTIONARY and str((data as Dictionary).get("id", "")) == id:
			return anak as Control
	return null

func _slot_ganti(id: String) -> Control:
	var d: Dictionary = _panel.get("_slot_ganti")
	return ((d[id] as Dictionary).get("slot") as Control)

func _ada_ikon_slot(slot: Control) -> bool:
	var ruang = slot.get_meta("ikon_slot", null)
	if not is_instance_valid(ruang):
		return false
	for anak in (ruang as Control).get_children():
		if anak is TextureRect and (anak as TextureRect).texture is Texture2D:
			return true
	return false

func _buka_panel_pemain(mod: String) -> void:
	if _ui == null or not is_instance_valid(_ui):
		var layar := Node2D.new()
		layar.name = "LayarUji"
		add_child(layar)
		_ui = INVENTORI_UI.instantiate() as Control
		_ui.name = "InventoriUIPanel"
		_ui.z_index = 10
		layar.add_child(_ui)
		await _tunggu(80)
	_ui.call("buka_paparan", mod)
	await _tunggu(160)
	_panel = _ui.get("_panel") as Control

func _tutup_ui() -> void:
	if _ui != null and is_instance_valid(_ui):
		var layar := _ui.get_parent()
		_ui.queue_free()
		if layar != null:
			layar.queue_free()
	_ui = null
	_panel = null
	await _tunggu(120)

func _uji_ui_pemain() -> void:
	await _tunggu(50)
	_pemain = CharacterBody2D.new()
	_pemain.name = "PemainUji"
	_pemain.add_to_group("Player")
	_pemain.set_meta("local", true)
	_pemain.set_meta("equip_dipindah", true)
	add_child(_pemain)
	EquipAuroraRef.pastikan_visual(_pemain)
	_set_inv([_item("item_0039", "Basic EVA Helmet")])
	await _buka_panel_pemain("pemain_equipment")
	var grid := _panel.get("grid_beg") as GridContainer
	var slot_helmet := _cari_slot_grid("item_0039")
	var head := _slot_ganti("head")
	_semak(slot_helmet != null and head != null, "E1: grid Player dan slot Head tersedia")
	if slot_helmet == null or head == null:
		return
	var seret = _panel.get("_seret")
	var sorotan := seret.get("sorotan") as Control
	var hantu := seret.get("hantu") as Control
	var p_mula: Vector2 = slot_helmet.get_global_rect().get_center()
	# Drag ke hujung kiri slot Head (bertindih tolerance dengan slot Body).
	var rect_head: Rect2 = head.get_global_rect()
	var p_hujung := Vector2(rect_head.position.x + 2.0, rect_head.get_center().y)
	await _tekan(p_mula)
	_hantar_gerak(p_mula + Vector2(0.0, 18.0), true)
	await get_tree().process_frame
	_semak(bool(_panel.get("_seret_aktif")) and hantu.visible,
		"E2: seretan Helmet bermula dan ikon terapung kelihatan")
	var p_body: Vector2 = _slot_ganti("body").get_global_rect().get_center()
	_hantar_gerak(p_body, true)
	await get_tree().process_frame
	_semak(not sorotan.visible,
		"E2b: Helmet di atas slot Body (tidak sah) tidak highlight slot lain")
	_hantar_gerak(p_hujung, true)
	await get_tree().process_frame
	_semak(sorotan.visible and sorotan.get_global_rect().is_equal_approx(rect_head),
		"E3: highlight hanya slot Head di bawah kursor (bukan slot Body/jiran)")
	_semak(not _slot_ganti("body").get("terpilih")
			and not _slot_ganti("leg").get("terpilih")
			and not _slot_ganti("backpack").get("terpilih"),
		"E4: tiada slot Equipment lain ter-highlight semasa drag")
	await _lepas(p_hujung)
	await _tunggu(140)
	_semak(EquipAuroraRef.slot_aktif(_pemain, "head")
			and EquipAuroraRef.item_slot(_pemain, "head") == "item_0039"
			and _ada_ikon_slot(head),
		"E5: drag ke hujung slot Head memasang Helmet dan ikon muncul dalam slot")
	_semak(int(get_node("/root/InventoryManager").bilangan_item("item_0039")) == 0,
		"E6: Helmet yang dipakai keluar dari beg Player")
	# Drag keluar dari slot Head ke beg = tanggal.
	var p_bag: Vector2 = (grid.get_child(0) as Control).get_global_rect().get_center()
	var p_head: Vector2 = head.get_global_rect().get_center()
	await _tekan(p_head)
	_hantar_gerak(p_head + Vector2(0.0, 18.0), true)
	await get_tree().process_frame
	_hantar_gerak(p_bag, true)
	await get_tree().process_frame
	await _lepas(p_bag)
	await _tunggu(140)
	_semak(not EquipAuroraRef.slot_aktif(_pemain, "head")
			and int(get_node("/root/InventoryManager").bilangan_item("item_0039")) == 1
			and not _ada_ikon_slot(head),
		"E7: drag keluar dari slot Head menanggalkan Helmet dan pulangkan ke beg")
	# Double-tap Helmet dalam beg = pakai ke slot Head.
	slot_helmet = _cari_slot_grid("item_0039")
	if slot_helmet != null:
		var p_double: Vector2 = slot_helmet.get_global_rect().get_center()
		await _tekan(p_double)
		await _lepas(p_double)
		await _tekan(p_double)
		await _lepas(p_double)
		await _tunggu(160)
	_semak(EquipAuroraRef.slot_aktif(_pemain, "head")
			and EquipAuroraRef.item_slot(_pemain, "head") == "item_0039"
			and _ada_ikon_slot(head),
		"E8: double-tap Helmet belum dipakai memasang ke slot Head yang betul")
	# Highlight satu slot untuk dua item jenis sama (non-stack) dan kekal selepas segar.
	_set_inv([
		_item("item_0042", "Basic EVA Jetpack"),
		_item("item_0042", "Basic EVA Jetpack"),
		_item("item_0009", "Steel", 2),
		_item("item_0009", "Steel", 2),
	])
	_panel.call("segarkan")
	await _tunggu(140)
	var grid2 := _panel.get("grid_beg") as GridContainer
	var jet := []
	var steel := []
	for anak in grid2.get_children():
		var data = anak.get("data")
		if typeof(data) != TYPE_DICTIONARY:
			continue
		var id_i := str((data as Dictionary).get("id", ""))
		if id_i == "item_0042":
			jet.append(anak as Control)
		elif id_i == "item_0009":
			steel.append(anak as Control)
	_semak(jet.size() == 2 and steel.size() == 2, "E9: dua Jetpack dan dua stack Steel dipaparkan")
	if jet.size() == 2 and steel.size() == 2:
		var p_jet1: Vector2 = jet[1].get_global_rect().get_center()
		await _tekan(p_jet1)
		await _lepas(p_jet1)
		_semak(bool(jet[1].get("terpilih")) and not bool(jet[0].get("terpilih")),
			"E10: klik satu Jetpack hanya highlight slot itu (bukan semua jenis sama)")
		var p_steel1: Vector2 = steel[1].get_global_rect().get_center()
		await _tekan(p_steel1)
		await _lepas(p_steel1)
		_semak(bool(steel[1].get("terpilih")) and not bool(steel[0].get("terpilih"))
				and not bool(jet[1].get("terpilih")),
			"E11: klik satu stack Steel hanya highlight slot itu sahaja")
		_panel.call("segarkan")
		await _tunggu(140)
		var steel_baru := []
		for anak in (_panel.get("grid_beg") as GridContainer).get_children():
			var data = anak.get("data")
			if typeof(data) == TYPE_DICTIONARY and str((data as Dictionary).get("id", "")) == "item_0009":
				steel_baru.append(anak as Control)
		if steel_baru.size() == 2:
			var terpilih_steel := 0
			for s in steel_baru:
				if bool(s.get("terpilih")):
					terpilih_steel += 1
			_semak(terpilih_steel <= 1, "E12: selepas segar semula maksimum satu slot Steel ter-highlight")
	await _tutup_ui()

func _uji_tools_attachment() -> void:
	# Double-tap Magnetic Shield (Attachment) mesti masuk slot Attachment, bukan hilang.
	_set_inv([{
		"id": "item_0014", "nama": "Magnetic Shield", "ikon": null,
		"ikon_path": "", "scene_path": "", "kuantiti": 1, "durability": 50,
	}])
	var panel: Control = SHIP_PANEL.new()
	add_child(panel)
	panel.call("sediakan", null, "pemain_tools_weapon")
	panel.set("visible", true)
	await _tunggu(120)
	var grid := panel.get("grid_beg") as GridContainer
	var slot_shield: Control = null
	for anak in grid.get_children():
		var data = anak.get("data")
		if typeof(data) == TYPE_DICTIONARY and str((data as Dictionary).get("id", "")) == "item_0014":
			slot_shield = anak as Control
			break
	if slot_shield != null:
		panel.call("_lepas_seret_slot", slot_shield, Vector2.ZERO, false)
		await get_tree().process_frame
		panel.call("_lepas_seret_slot", slot_shield, Vector2.ZERO, false)
		await _tunggu(140)
	_semak(EquipSenjataRef.item_slot(_pemain, "attachment") == "item_0014"
			and EquipSenjataRef.uid_slot(_pemain, "attachment") != ""
			and str(panel.get("_pilihan_tool_weapon").get("attachment", "")) == "item_0014"
			and int(get_node("/root/InventoryManager").bilangan_item("item_0014")) == 0,
		"E13: double-tap Magnetic Shield memasang ke slot Attachment (bukan hilang)")
	panel.queue_free()
	if _pemain != null and is_instance_valid(_pemain):
		_pemain.queue_free()
	_pemain = null
	await _tunggu(120)

func _pemain_level() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and is_instance_valid(p) and bool(p.get_meta("local", false)):
			return p as Node2D
	return null

func _uji_pulih_sp_lama() -> void:
	# Simpan equipment penuh + salinan dalam beg (format lama tanpa equip_dipindah).
	NetworkManager.aktif = false
	SaveManager.sesi_mp = false
	SaveManager.mula_permainan_baru()
	var p: Node2D = ASTRO_SCENE.instantiate()
	p.set_meta("local", true)
	add_child(p)
	await _tunggu(150)
	EquipAuroraRef.set_slot_items(p, EQ)
	var inv := get_node("/root/InventoryManager")
	inv.senarai_barang.clear()
	for id_i in EQ.values():
		inv.senarai_barang.append(_item(str(id_i), str(id_i)))
	SaveManager.hapus_slot(SLOT)
	SaveManager.simpan_ke_slot(SLOT)
	var laluan: String = SaveManager._laluan_slot(SLOT)
	var f_baca := FileAccess.open(laluan, FileAccess.READ)
	var data_save: Dictionary = JSON.parse_string(f_baca.get_as_text())
	f_baca.close()
	var pd: Dictionary = data_save.get("player_data", {})
	pd.erase("equip_dipindah")
	data_save["player_data"] = pd
	var f_tulis := FileAccess.open(laluan, FileAccess.WRITE)
	f_tulis.store_string(JSON.stringify(data_save))
	f_tulis.close()
	p.queue_free()
	await _tunggu(120)

	SaveManager.tetapkan_slot(SLOT)
	var level = LEVEL_SCENE.instantiate()
	add_child(level)
	await _tunggu(450)
	var p2 := _pemain_level()
	_semak(p2 != null, "R1: pemain wujud selepas load level SP")
	if p2 == null:
		return
	_semak(EquipAuroraRef.slot_items(p2) == EQ and EquipAuroraRef.mask_aktif(p2) == 31
			and bool(p2.get_meta("equip_dipindah", false)),
		"R2: semua equipment SP pulih dan kekal selepas migrasi save lama")
	# Tunggu beberapa saat dan cetus kemas kini inventori (seperti HUD).
	await _tunggu(1500)
	var inv2 := get_node("/root/InventoryManager")
	inv2.inventory_dikemaskini.emit()
	await _tunggu(200)
	_semak(EquipAuroraRef.slot_items(p2) == EQ and EquipAuroraRef.mask_aktif(p2) == 31
			and EquipAuroraRef.slot_aktif(p2, "body") and EquipAuroraRef.slot_aktif(p2, "head")
			and EquipAuroraRef.slot_aktif(p2, "backpack"),
		"R3: equipment SP (suit/helmet/jetpack/semua slot) tidak hilang selepas beberapa saat")
	var panel: Control = SHIP_PANEL.new()
	add_child(panel)
	panel.call("sediakan", null, "pemain_equipment")
	panel.show_inventory()
	await _tunggu(160)
	var semua_ikon: bool = true
	for s_id in ["body", "head", "leg", "hand", "backpack"]:
		var slot_g: Control = (panel.get("_slot_ganti")[s_id] as Dictionary).get("slot") as Control
		if slot_g == null or not _ada_ikon_slot(slot_g):
			semua_ikon = false
	_semak(semua_ikon and EquipAuroraRef.slot_items(p2) == EQ,
		"R4: panel Equipment papar ikon kelima-lima slot dan equipment kekal")
	await _tunggu(1100)
	inv2.inventory_dikemaskini.emit()
	await _tunggu(150)
	_semak(panel.call("_data_slot_ganti", "head").get("ikon") is Texture2D
			and panel.call("_data_slot_ganti", "backpack").get("ikon") is Texture2D
			and EquipAuroraRef.slot_items(p2) == EQ,
		"R5: ikon Head/Backpack dan slot Equipment kekal selepas beberapa saat kemudian")
	panel.queue_free()
	level.queue_free()
	await _tunggu(120)
	SaveManager.hapus_slot(SLOT)
	SaveManager.slot_aktif = ""
	SaveManager.data_player = {}
	SaveManager.sesi_mp = false

func _jalan() -> void:
	await _uji_ui_pemain()
	await _uji_tools_attachment()
	await _uji_pulih_sp_lama()
	print("LULUS=%s" % str(lulus))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
