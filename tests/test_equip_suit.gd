extends Node2D

## Ujian headless sistem equip Space Suit (Player Inventory, SP).
## - Satu kotak slot equip di tengah PNG BaseState, saiz sama dengan slot grid,
##   dan dilukis di atas PNG (anak BaseState).
## - Item Space Suit wujud dan boleh ditarik dari grid inventori ke slot equip.
## - Bila dipakai, suit hilang dari grid, visual SuitVisual aktif pada pemain.
## - Tarik keluar dari slot ke grid memulangkan suit ke inventori.

const INVENTORI_UI := preload("res://scene/Inventory/PlayerInventory.tscn")
const EquipSuitRef := preload("res://scene/astro/EquipSuit.gd")
const IKON_STEEL := preload("res://scene/Item/0009Steel/Image_steel.png")
const IKON_PEMAIN := preload("res://scene/astro/base_state_player.png")

var lulus: bool = true
var _ui: Control = null
var _panel: Control = null
var _player: CharacterBody2D = null

func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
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

func _item(id: String, nama: String, ikon: Texture2D, ikon_path: String, scene_path: String) -> Dictionary:
	return {"id": id, "nama": nama, "ikon": ikon, "ikon_path": ikon_path,
		"scene_path": scene_path, "kuantiti": 1}

func _set_inv(senarai: Array) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)

func _cari_slot(grid: GridContainer, id: String):
	for anak in grid.get_children():
		var data = anak.get("data")
		if typeof(data) == TYPE_DICTIONARY and str(data.get("id", "")) == id:
			return anak
	return null

func _jalan() -> void:
	await _tunggu(40)

	# Item Space Suit wujud dengan skrip, scene, dan ikon.
	var item_scene := load(EquipSuitRef.SCENE_SUIT_PATH) as PackedScene
	_semak(item_scene != null, "E1: scene Space Suit wujud")
	var suit_data := EquipSuitRef.data_suit()
	_semak(str(suit_data.get("id", "")) == "item_0037" and str(suit_data.get("nama", "")) == "Space Suit"
		and suit_data.get("ikon") is Texture2D,
		"E2: data Space Suit lengkap (%s)" % str(suit_data.get("id", "")))

	# Pemain palsu dengan sprite kelihatan untuk visual suit.
	_player = CharacterBody2D.new()
	_player.name = "PemainUjian"
	_player.add_to_group("Player")
	_player.set_meta("local", true)
	add_child(_player)
	var sprite := Sprite2D.new()
	sprite.name = "SpriteBase"
	sprite.texture = IKON_PEMAIN
	sprite.visible = true
	_player.add_child(sprite)

	_set_inv([
		_item("item_0009", "Steel", IKON_STEEL,
			"res://scene/Item/0009Steel/Image_steel.png",
			"res://scene/Item/0009Steel/Steel.tscn"),
		suit_data,
	])

	var layar := Control.new()
	layar.name = "LayarUji"
	layar.size = Vector2(280.0, 480.0)
	add_child(layar)
	_ui = INVENTORI_UI.instantiate()
	layar.add_child(_ui)
	await _tunggu(40)
	_ui.call("show_inventory")
	await _tunggu(120)
	_panel = _ui.get("_panel") as Control
	var base := _panel.find_child("BaseState", true, false) as TextureRect
	var slot_equip = _panel.get("slot_equip")
	var grid := _panel.get("grid_beg") as GridContainer
	_semak(base != null and slot_equip != null and grid != null,
		"E3: BaseState, slot equip dan grid inventori wujud")
	if base == null or slot_equip == null or grid == null:
		_selesai()
		return
	var br: Rect2 = base.get_global_rect()
	var er: Rect2 = (slot_equip as Control).get_global_rect()
	var gr: Rect2 = (grid.get_child(0) as Control).get_global_rect()
	var tengah_base: Vector2 = br.get_center()
	var tengah_equip: Vector2 = er.get_center()
	_semak(slot_equip.get_parent() == base and slot_equip.get_index() >= 0,
		"E4: slot equip anak BaseState (dilukis di atas PNG)")
	_semak(er.size.is_equal_approx(Vector2(gr.size.x, gr.size.x)),
		"E5: saiz slot equip sama dengan slot inventori (%.1f vs %.1f)" % [er.size.x, gr.size.x])
	_semak(absf(tengah_equip.x - tengah_base.x) <= 1.0 and absf(tengah_equip.y - tengah_base.y) <= 1.0,
		"E6: slot equip di tengah PNG pemain (%s vs %s)" % [str(tengah_equip), str(tengah_base)])
	_semak((slot_equip as Control).mouse_filter == Control.MOUSE_FILTER_STOP,
		"E7: slot equip boleh menerima input seret")
	_semak(slot_equip.data.is_empty() and int(slot_equip.z_index) >= 1 \
		and not (slot_equip as Control).visible,
		"E8: slot equip bermula kosong, tersembunyi dan berada di atas PNG")

	# Grid memaparkan Steel dan Space Suit sebelum equip.
	var slot_steel = _cari_slot(grid, "item_0009")
	var slot_suit = _cari_slot(grid, EquipSuitRef.ID_SUIT)
	_semak(slot_steel != null and slot_suit != null,
		"E9: Steel dan Space Suit berada dalam grid inventori")

	# Seret item bukan suit ke slot equip: tiada kesan.
	if slot_steel != null:
		_panel.call("_lepas_seret_slot", slot_steel, er.get_center(), true)
		await _tunggu(60)
	_semak(not EquipSuitRef.suit_aktif(_player) and slot_equip.data.is_empty(),
		"E10: item bukan suit tidak boleh masuk slot equip")

	# Seret Space Suit dari inventori ke slot equip.
	if slot_suit != null:
		_panel.call("_lepas_seret_slot", slot_suit, er.get_center(), true)
		await _tunggu(120)
	_semak(EquipSuitRef.suit_aktif(_player), "E11: Space Suit dipakai pada pemain selepas seret ke slot")
	_semak(not slot_equip.data.is_empty() and str(slot_equip.data.get("id", "")) == EquipSuitRef.ID_SUIT \
		and (slot_equip as Control).visible,
		"E12: slot equip kelihatan dan memaparkan Space Suit")
	_semak(slot_equip.get_child_count() > 0, "E13: ikon Space Suit kelihatan dalam slot equip")
	var visual := _player.get_node_or_null("SuitVisual")
	_semak(visual != null and bool(visual.get("aktif")) and visual.visible,
		"E14: visual suit kelihatan pada karakter dalam game")
	_semak(_cari_slot(grid, EquipSuitRef.ID_SUIT) == null,
		"E15: Space Suit tidak lagi dipaparkan dalam grid inventori semasa dipakai")
	var inv := get_node("/root/InventoryManager")
	_semak(not EquipSuitRef.ada_suit(inv.senarai_barang) and EquipSuitRef.suit_aktif(_player),
		"E16: item suit dipindah 1 unit ke slot equipment (tiada pendua dalam inventori)")

	# Tarik keluar dari slot equip ke grid inventori.
	var gr2: Rect2 = grid.get_global_rect()
	_panel.call("_lepas_seret_slot", slot_equip, gr2.get_center(), true)
	await _tunggu(120)
	_semak(not EquipSuitRef.suit_aktif(_player), "E17: Space Suit ditanggalkan bila ditarik keluar")
	_semak(slot_equip.data.is_empty() and not (slot_equip as Control).visible,
		"E18: slot equip kosong dan tersembunyi semula")
	_semak(_cari_slot(grid, EquipSuitRef.ID_SUIT) != null,
		"E19: Space Suit kembali ke grid inventori")
	_semak(visual != null and not bool(visual.get("aktif")),
		"E20: visual suit pada pemain dimatikan")
	_selesai()

func _selesai() -> void:
	_set_inv([])
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
