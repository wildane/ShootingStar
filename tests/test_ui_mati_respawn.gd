extends Node2D

## Ujian headless: semua UI/panel ditutup serta-merta dan input GUI disekat
## semasa pemain mati, kemudian UI normal semula selepas respawn (SP dan MP).
## Meliputi: Player Inventory, peta, SaveMenu, beg, Storage, Fabricator,
## pintasan papan kekunci, penghadang input, butang Respawn di atas penghadang,
## craft/storage tidak boleh digunakan semasa mati, dan pemain jauh MP tidak
## mengunci UI pemain tempatan.

const PLAYER_SCENE := preload("res://scene/astro/astro2.tscn")
const INVENTORI_UI := preload("res://scene/Inventory/PlayerInventory.tscn")
const MAP_SCRIPT := preload("res://scene/ui/MapOverlay.gd")
const BEG_SCRIPT := preload("res://scene/level_3/build_system/beg/BegBarang.gd")
const STORAGE_SCENE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const FAB_SCENE := preload("res://scene/level_3/build_system/fabricator/Fabricator_Actual.tscn")
const PINTASAN_SCRIPT := preload("res://scene/ui/PintasanPapanKekunci.gd")
const BESI := "item_0001"

var lulus: bool = true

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
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())

func _sedia_pemain(pos: Vector2, local: bool = true) -> CharacterBody2D:
	var p := PLAYER_SCENE.instantiate() as CharacterBody2D
	p.set_meta("local", local)
	add_child(p)
	p.global_position = pos
	var sm = p.get_node_or_null("StateMachine")
	if sm != null:
		sm.set_physics_process(false)
		sm.set_process_unhandled_input(false)
		sm.set_process_input(false)
	return p

func _inv():
	return get_node_or_null("/root/InventoryManager")

func _set_inv(senarai: Array) -> void:
	var inv = _inv()
	if inv == null:
		return
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))

func _item(id: String, q: int) -> Dictionary:
	var ikon := load("res://scene/Item/0001BasicIronOre/Image_959.png") as Texture2D
	return {"id": id, "nama": "Basic Iron Ore", "ikon": ikon,
		"ikon_path": "res://scene/Item/0001BasicIronOre/Image_959.png",
		"scene_path": "", "kuantiti": q}

func _jumlah(senarai: Array, id: String) -> int:
	var n := 0
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n

func _klik_gui(pos: Vector2) -> void:
	var gerak := InputEventMouseMotion.new()
	gerak.position = pos
	gerak.global_position = pos
	get_viewport().push_input(gerak, true)
	var tekan := InputEventMouseButton.new()
	tekan.button_index = MOUSE_BUTTON_LEFT
	tekan.pressed = true
	tekan.position = pos
	tekan.global_position = pos
	get_viewport().push_input(tekan, true)
	var lepas := InputEventMouseButton.new()
	lepas.button_index = MOUSE_BUTTON_LEFT
	lepas.pressed = false
	lepas.position = pos
	lepas.global_position = pos
	get_viewport().push_input(lepas, true)

func _tekan_perabot(nod: Node) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = Vector2(500.0, 500.0)
	ev.pressed = true
	nod.call("_on_area_input_event", get_viewport(), ev, 0)

func _tekan_kekunci(pintasan: Node, kod: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kod
	ev.physical_keycode = kod
	ev.pressed = true
	pintasan.call("_input", ev)

func _blok() -> CanvasLayer:
	var nod = get_tree().get_first_node_in_group("KunciInputUIMati")
	return nod as CanvasLayer

func _uji_sp_ui_mati() -> void:
	var inv = _inv()
	inv.set("_memulihkan", false)
	_set_inv([])
	var p := _sedia_pemain(Vector2(500.0, 500.0), true)
	await get_tree().process_frame
	var hc = p.get_node("HealthComponent")
	var rc = p.get_node("RespawnComponent")
	hc.set("hp", 10)
	hc.set("is_dead", false)
	rc.set("respawn_delay", 0.0)

	# Butang HUD palsu untuk membuktikan klik GUI benar-benar disekat.
	var lapis_btn := CanvasLayer.new()
	lapis_btn.layer = 10
	add_child(lapis_btn)
	var btn_hud := Button.new()
	btn_hud.text = "HUD"
	btn_hud.position = Vector2(40.0, 40.0)
	btn_hud.size = Vector2(120.0, 50.0)
	lapis_btn.add_child(btn_hud)
	var kira: Array = [0]
	btn_hud.pressed.connect(func() -> void: kira[0] += 1)
	await get_tree().process_frame
	_klik_gui(btn_hud.get_global_rect().get_center())
	await get_tree().process_frame
	_semak(kira[0] == 1, "SP1: butang HUD boleh diklik sebelum mati")

	var inv_ui: Control = INVENTORI_UI.instantiate()
	add_child(inv_ui)
	await get_tree().process_frame

	var peta: CanvasLayer = MAP_SCRIPT.new()
	add_child(peta)
	await get_tree().process_frame

	var beg = BEG_SCRIPT.spawn(self, p.global_position + Vector2(30.0, 0.0), [_item(BESI, 1)])
	await get_tree().process_frame
	await get_tree().process_frame
	beg.call("_togol_panel")

	var storage: Node2D = STORAGE_SCENE.instantiate()
	add_child(storage)
	await get_tree().process_frame
	storage.set("player_dekat", true)
	_tekan_perabot(storage)
	await get_tree().process_frame

	var fab: Node2D = FAB_SCENE.instantiate()
	add_child(fab)
	await get_tree().process_frame
	fab.call("set_power_status", true)
	fab.set("player_dekat", true)
	_tekan_perabot(fab)
	await get_tree().process_frame

	var smen := SaveMenu.new()
	smen.mod_semasa = SaveMenu.MOD_MENU
	add_child(smen)
	await get_tree().process_frame

	inv_ui.call("show_inventory")
	peta.call("buka", null, null, null, p.global_position, p)
	await get_tree().process_frame
	_semak(inv_ui.visible, "SP2: Player Inventory terbuka sebelum mati")
	_semak(bool(peta.call("terbuka")), "SP3: peta terbuka sebelum mati")
	_semak(bool(beg.get("_panel").visible) and bool(beg.get("_latar").visible),
		"SP4: panel beg terbuka sebelum mati")
	_semak(bool(storage.get("menu_ui").visible), "SP5: menu Storage terbuka sebelum mati")
	_semak(bool(fab.get("menu_ui").visible), "SP6: menu Fabricator terbuka sebelum mati")
	_semak(is_instance_valid(smen) and not smen.is_queued_for_deletion(),
		"SP7: SaveMenu wujud sebelum mati")

	var ev_sentuh := InputEventScreenTouch.new()
	ev_sentuh.position = Vector2(500.0, 500.0)
	ev_sentuh.pressed = true

	# Mati: semua panel mesti tertutup serta-merta dan input GUI disekat.
	hc.call("take_damage", 99.0)
	await get_tree().process_frame
	_semak(bool(hc.get("is_dead")) and int(hc.get("hp")) == 0, "SP8: pemain mati HP 0")
	_semak(LapisanPanelUI.ui_dikunci(self), "SP9: kunci UI mati aktif serta-merta")
	_semak(not inv_ui.visible, "SP10: Player Inventory ditutup serta-merta")
	_semak(not bool(peta.call("terbuka")), "SP11: peta ditutup serta-merta")
	_semak(not bool(beg.get("_panel").visible) and not bool(beg.get("_latar").visible),
		"SP12: panel dan latar beg ditutup serta-merta")
	_semak(not bool(storage.get("menu_ui").visible), "SP13: menu Storage ditutup serta-merta")
	_semak(not bool(fab.get("menu_ui").visible), "SP14: menu Fabricator ditutup serta-merta")
	_semak(not is_instance_valid(smen) or smen.is_queued_for_deletion() or not smen.visible,
		"SP15: SaveMenu ditutup/dibuang serta-merta")

	var blok := _blok()
	var halang: Control = blok.get_node_or_null("Halang") if blok != null else null
	var saiz_vp: Vector2 = get_viewport().get_visible_rect().size
	_semak(blok != null and blok.layer == LapisanPanelUI.LAPIS_PENGHADANG_MATI,
		"SP16: CanvasLayer penghadang input wujud di lapisan %d" % LapisanPanelUI.LAPIS_PENGHADANG_MATI)
	_semak(halang != null and halang.mouse_filter == Control.MOUSE_FILTER_STOP
			and halang.is_visible_in_tree() and halang.size.x >= saiz_vp.x - 1.0
			and halang.size.y >= saiz_vp.y - 1.0,
		"SP17: penghadang input penuh skrin dengan MOUSE_FILTER_STOP")

	# Cuba guna butang HUD dan buka semula semua panel semasa mati.
	_klik_gui(btn_hud.get_global_rect().get_center())
	await get_tree().process_frame
	_semak(kira[0] == 1, "SP18: klik butang HUD disekat semasa mati")
	inv_ui.call("show_inventory")
	inv_ui.call("buka_paparan", PlayerInventoryUI.MOD_EQUIPMENT)
	_semak(not inv_ui.visible and not bool(inv_ui.call("toggol_inventori")),
		"SP19: Player Inventory tidak boleh dibuka semasa mati")
	peta.call("buka", null, null, null, p.global_position, p)
	_semak(not bool(peta.call("terbuka")), "SP20: peta tidak boleh dibuka semasa mati")
	beg.call("_togol_panel")
	_semak(not bool(beg.get("_panel").visible), "SP21: beg tidak boleh dibuka semasa mati")
	await get_tree().process_frame
	_tekan_perabot(storage)
	_semak(not bool(storage.get("menu_ui").visible), "SP22: Storage tidak boleh dibuka semasa mati")
	await get_tree().process_frame
	_tekan_perabot(fab)
	_semak(not bool(fab.get("menu_ui").visible), "SP23: Fabricator tidak boleh dibuka semasa mati")
	_semak(KetukanDunia.posisi_ketukan(ev_sentuh) == Vector2.INF
			and not KetukanDunia.mula_tindakan(),
		"SP24: ketukan dunia disekat semasa mati")

	# Pintasan papan kekunci tidak boleh membuka UI/Main Menu semasa mati.
	var pintasan := Node.new()
	pintasan.set_script(PINTASAN_SCRIPT)
	add_child(pintasan)
	await get_tree().process_frame
	for kod in [KEY_I, KEY_M, KEY_F, KEY_E, KEY_1, KEY_TAB]:
		_tekan_kekunci(pintasan, kod)
	await get_tree().process_frame
	_semak(not inv_ui.visible and not bool(peta.call("terbuka")) and not bool(pintasan.call("_buka_menu_utama")),
		"SP25: pintasan I/M/F/E/1/Tab dan Main Menu disekat semasa mati")

	# Craft dan pindah Storage tidak boleh berfungsi semasa mati.
	_set_inv([_item(BESI, 5)])
	var keluar: Array = fab.get("inventori_perabot")
	keluar.clear()
	fab.call("_on_craft_baris", 0)
	_semak(not bool(fab.get("sedang_lebur")) and int(fab.get("_jumlah_batch")) == 0
			and _jumlah(_inv().senarai_barang, BESI) == 5,
		"SP26: Fabricator tidak boleh craft semasa mati")
	var entri_storan: Dictionary = {
		"id": BESI, "nama": "Basic Iron Ore", "ikon_path": "", "scene_path": "", "kuantiti": 1,
	}
	var simpanan_st: Array = storage.get("simpanan")
	simpanan_st.clear()
	simpanan_st.append(entri_storan.duplicate(true))
	storage.call("_pindah_satu", entri_storan, true)
	_semak(_jumlah(storage.get("simpanan"), BESI) == 1 and _jumlah(_inv().senarai_barang, BESI) == 5,
		"SP27: Storage tidak boleh mengalih barang semasa mati")

	# Pop-up Respawn mesti berada di atas penghadang dan boleh ditekan.
	var popup := await _tunggu_syarat(2600, func(): return bool(rc.get("_is_respawning")))
	_semak(popup, "SP28: pop-up Respawn keluar selepas masa mati")
	var lapis_respawn: CanvasLayer = rc.get("_canvas_layer") as CanvasLayer
	var btn_respawn: Button = rc.get("_respawn_button") as Button
	_semak(lapis_respawn != null and blok != null and lapis_respawn.layer > blok.layer,
		"SP29: pop-up Respawn (%s) di atas penghadang (%s)" % [
			str(lapis_respawn.layer) if lapis_respawn != null else "-",
			str(blok.layer) if blok != null else "-"])
	_semak(btn_respawn != null and not btn_respawn.disabled and btn_respawn.text == "Respawn",
		"SP30: butang Respawn aktif")
	if btn_respawn != null:
		await get_tree().process_frame
		_klik_gui(btn_respawn.get_global_rect().get_center())
	await _tunggu_syarat(1200, func(): return not LapisanPanelUI.ui_dikunci(self) and not bool(hc.get("is_dead")))
	_semak(not LapisanPanelUI.ui_dikunci(self) and not bool(hc.get("is_dead")),
		"SP31: klik butang Respawn menghidupkan pemain dan membuka kunci UI")
	_semak(_blok() == null, "SP32: penghadang input dibuang selepas respawn")

	# Selepas respawn: UI dan craft normal semula.
	inv_ui.call("show_inventory")
	await get_tree().process_frame
	_semak(inv_ui.visible, "SP33: Player Inventory boleh dibuka semula selepas respawn")
	inv_ui.call("_on_panel_ditutup")
	inv_ui.visible = false
	peta.call("buka", null, null, null, p.global_position, p)
	await get_tree().process_frame
	_semak(bool(peta.call("terbuka")), "SP34: peta boleh dibuka semula selepas respawn")
	peta.call("tutup")
	# Pemain respawn di platform, jadi tetapkan dekat semula untuk uji menu perabot.
	p.global_position = Vector2(500.0, 500.0)
	storage.set("player_dekat", true)
	fab.set("player_dekat", true)
	await get_tree().process_frame
	_tekan_perabot(storage)
	_semak(bool(storage.get("menu_ui").visible), "SP35: menu Storage boleh dibuka semula selepas respawn")
	await get_tree().process_frame
	_tekan_perabot(fab)
	_semak(bool(fab.get("menu_ui").visible), "SP36: menu Fabricator boleh dibuka semula selepas respawn")
	_set_inv([_item(BESI, 5)])
	keluar.clear()
	fab.call("_on_craft_baris", 0)
	_semak(bool(fab.get("sedang_lebur")) and _jumlah(_inv().senarai_barang, BESI) == 0
			and int(fab.get("_jumlah_batch")) == 1,
		"SP37: Fabricator boleh craft seperti biasa selepas respawn")

	# Bersihkan.
	LapisanPanelUI.buka_kunci_ui_mati(self)
	for n in [p, inv_ui, peta, beg, storage, fab, pintasan]:
		if is_instance_valid(n):
			n.queue_free()
	if is_instance_valid(lapis_btn):
		lapis_btn.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

func _uji_mp_ui_mati() -> void:
	_set_inv([])
	var p := _sedia_pemain(Vector2(700.0, 500.0), true)
	var p_jauh := _sedia_pemain(Vector2(800.0, 500.0), false)
	await get_tree().process_frame
	var hc = p.get_node("HealthComponent")
	var rc = p.get_node("RespawnComponent")
	var hc_jauh = p_jauh.get_node("HealthComponent")
	hc.set("rangkaian", true)
	hc.set("hp", 10)
	hc.set("is_dead", false)
	hc_jauh.set("rangkaian", true)
	rc.set("respawn_delay", 0.0)

	var inv_ui: Control = INVENTORI_UI.instantiate()
	add_child(inv_ui)
	await get_tree().process_frame
	inv_ui.call("show_inventory")
	_semak(inv_ui.visible, "MP1: Player Inventory terbuka sebelum mati MP")

	hc.call("pakai_hp_server", 0, true, 0.05)
	await get_tree().process_frame
	_semak(LapisanPanelUI.ui_dikunci(self) and not inv_ui.visible and _blok() != null,
		"MP2: hp server 0 menutup panel dan mengunci UI serta-merta")
	inv_ui.call("show_inventory")
	_semak(not inv_ui.visible, "MP3: panel tidak boleh dibuka semasa mati MP")

	# Pemain jauh mati/respawn tidak boleh mengunci atau membuka kunci UI tempatan.
	hc_jauh.call("play_player_mati_visual_sahaja")
	hc_jauh.call("selesaikan_state_mati")
	await get_tree().process_frame
	_semak(LapisanPanelUI.ui_dikunci(self) and _blok() != null,
		"MP4: kematian/respawn pemain jauh tidak mengganggu kunci UI tempatan")

	var popup := await _tunggu_syarat(1200, func(): return bool(rc.get("_is_respawning")))
	var blok := _blok()
	var lapis_respawn: CanvasLayer = rc.get("_canvas_layer") as CanvasLayer
	_semak(popup and lapis_respawn != null and blok != null and lapis_respawn.layer > blok.layer,
		"MP5: pop-up Respawn MP di atas penghadang input")
	_semak(not inv_ui.visible, "MP6: panel kekal tertutup sementara pop-up MP terbuka")

	# Server sahkan hidup: UI dibuka semula.
	hc.call("pakai_hp_server", int(hc.get("max_hp")), false, 0.0)
	await get_tree().process_frame
	_semak(not LapisanPanelUI.ui_dikunci(self) and _blok() == null
			and not bool(hc.get("is_dead")),
		"MP7: vital server hidup membuka kunci dan membuang penghadang")
	_semak(rc.get("_canvas_layer") == null, "MP8: pop-up Respawn MP ditutup")
	inv_ui.call("show_inventory")
	await get_tree().process_frame
	_semak(inv_ui.visible, "MP9: Player Inventory boleh dibuka semula selepas respawn MP")

	LapisanPanelUI.buka_kunci_ui_mati(self)
	for n in [p, p_jauh, inv_ui]:
		if is_instance_valid(n):
			n.queue_free()
	await get_tree().process_frame

func _jalan() -> void:
	await _uji_sp_ui_mati()
	await _uji_mp_ui_mati()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)

func _ready() -> void:
	call_deferred("_jalan")
