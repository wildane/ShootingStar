extends Node2D

## Ujian headless set peralatan Aurora (SP default, --mod=mp untuk mod MP):
## - Aset Aurora + ikon UI ada dalam repo dengan saiz betul.
## - Data 5 item Aurora (Body/Head/Leg/Hand/Backpack) dan ikon UI sepadan.
## - Satu item sahaja dipakai: hanya bahagian item itu bertukar pada pemain
##   (baju = bahu kiri/kanan sahaja, helmet = helmet sahaja, kasut = kasut
##   kiri/kanan sahaja, backpack = backpack sahaja, glove = tangan animasi).
## - Lapisan ikut sprite aktif (SpriteBase / SpriteAngkasa) dan state pemain.
## - UI Equipment: 5 slot, item Aurora dipapar dengan ikon masing-masing,
##   butang Equip/Unequip dan double-tap berfungsi.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const INVENTORI_UI := preload("res://scene/Inventory/PlayerInventory.tscn")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const IKON_STEEL := preload("res://scene/Item/0009Steel/Image_steel.png")
const DIR_ASET := "res://assets/aurora/"
const PART_1616 := ["aurora_shoulder_left.png", "aurora_shoulder_right.png",
	"aurora_helmet.png", "aurora_shoe_left.png", "aurora_shoe_right.png",
	"aurora_backpack.png"]
const IKON_512 := ["icon_baju.png", "icon_helmet.png", "icon_shoe.png",
	"icon_glove.png", "icon_backpack.png"]
const IKON_SLOT := {
	"body": "icon_baju.png", "head": "icon_helmet.png", "leg": "icon_shoe.png",
	"hand": "icon_glove.png", "backpack": "icon_backpack.png",
}

var lulus: bool = true
var mp_mode: bool = false
var _player: Node2D = null
var _ui: Control = null

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
	NetworkManager.aktif = mp_mode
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

func _item(id: String, nama: String, ikon: Texture2D) -> Dictionary:
	return {"id": id, "nama": nama, "ikon": ikon, "ikon_path": "",
		"scene_path": "", "kuantiti": 1}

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

func _tekstur_aktif(visual: Node) -> Array:
	var hasil: Array = []
	for anak in visual.get_children():
		if anak is Sprite2D and anak.visible and (anak as Sprite2D).texture != null \
				and not str(anak.name).begins_with("AuroraGlove"):
			hasil.append((anak as Sprite2D).texture.resource_path)
	hasil.sort()
	return hasil

func _path_aset(nama: String) -> String:
	return DIR_ASET + nama

func _jalan() -> void:
	await _tunggu(60)

	# --- 1) Aset dan data item ---
	var aset_ok := true
	for nama in PART_1616:
		var tex := load(_path_aset(nama)) as Texture2D
		if tex == null or tex.get_size() != Vector2(1616, 1584):
			aset_ok = false
			print("  aset salah: ", nama, " -> ", tex)
	var glove := load(_path_aset("aurora_glove.png")) as Texture2D
	if glove == null or glove.get_size() != Vector2(68, 174):
		aset_ok = false
	var ikon_ok := true
	for nama in IKON_512:
		var t := load(_path_aset(nama)) as Texture2D
		if t == null or t.get_size() != Vector2(512, 512):
			ikon_ok = false
			print("  ikon salah: ", nama)
	_semak(aset_ok, "A1: 6 bahagian 1616x1584 dan sarung tangan 68x174 wujud")
	_semak(ikon_ok, "A2: 5 ikon UI 512x512 wujud dalam assets/aurora")
	_semak(EquipAuroraRef.SLOTS == ["body", "head", "leg", "hand", "backpack"],
		"A3: 5 slot Aurora (Body/Head/Leg/Hand/Backpack)")
	var data_ok := true
	for slot in EquipAuroraRef.SLOTS:
		var data: Dictionary = EquipAuroraRef.data_item(str(slot))
		var ikon: Texture2D = data.get("ikon")
		if str(data.get("id", "")) == "" or ikon == null \
				or ikon.resource_path != _path_aset(str(IKON_SLOT[slot])) \
				or EquipAuroraRef.slot_untuk_id(str(data.get("id", ""))) != str(slot):
			data_ok = false
	_semak(data_ok, "A4: data item Aurora dan ikon UI ikut slot")

	# --- 2) Pemain dan visual (SP/MP sama) ---
	_player = ASTRO_SCENE.instantiate() as Node2D
	_player.name = "PemainUjianAurora"
	_player.set_meta("local", true)
	add_child(_player)
	await _tunggu(120)
	var sm: Node = _player.get_node_or_null("StateMachine")
	var spr_base := _player.get_node_or_null("SpriteBase") as Sprite2D
	var spr_angkasa := _player.get_node_or_null("SpriteAngkasa") as Sprite2D
	var lombong := _player.get_node_or_null("SpriteLombong") as Sprite2D
	var alat := _player.get_node_or_null("SpriteAlat") as Sprite2D
	_semak(sm != null and spr_base != null and spr_angkasa != null
		and lombong != null and alat != null,
		"A5: komponen pemain (state, sprite, alat) wujud")
	if sm == null or spr_base == null or spr_angkasa == null or lombong == null or alat == null:
		_selesai()
		return
	_semak(EquipAuroraRef.mask_aktif(_player) == 0, "A6: bermula tanpa bahagian Aurora")

	EquipAuroraRef.set_slot(_player, "head", true)
	await _tunggu(60)
	var visual: Node2D = _player.get_node_or_null("AuroraVisual") as Node2D
	_semak(visual != null, "A7: AuroraVisual dipasang pada pemain")
	if visual == null:
		_selesai()
		return
	var rapat := visual.position.is_equal_approx(spr_base.position) \
		and absf(visual.rotation - spr_base.rotation) <= 0.001 \
		and visual.scale.is_equal_approx(spr_base.scale)
	_semak(rapat, "A8: lapisan ikut transform SpriteBase")
	var teks := _tekstur_aktif(visual)
	_semak(teks == [_path_aset("aurora_helmet.png")],
		"A9: helmet sahaja -> hanya lapisan helmet (dapat %s)" % str(teks))
	_semak(lombong.get_node_or_null("AuroraGloveLombong") != null
		and alat.get_node_or_null("AuroraGloveHarvest") != null,
		"A10: node sarung tangan pada animasi lombong dan harvest wujud")

	# Satu per satu: tukar hanya satu bahagian.
	EquipAuroraRef.set_mask(_player, 0)
	await _tunggu(40)
	_semak(_tekstur_aktif(visual).is_empty(), "A11: mask 0 -> tiada lapisan Aurora")

	EquipAuroraRef.set_slot(_player, "body", true)
	await _tunggu(40)
	teks = _tekstur_aktif(visual)
	_semak(teks == [_path_aset("aurora_shoulder_left.png"), _path_aset("aurora_shoulder_right.png")],
		"A12: baju sahaja -> hanya bahu kiri/kanan (dapat %s)" % str(teks))

	EquipAuroraRef.set_mask(_player, 0)
	EquipAuroraRef.set_slot(_player, "leg", true)
	await _tunggu(40)
	teks = _tekstur_aktif(visual)
	_semak(teks == [_path_aset("aurora_shoe_left.png"), _path_aset("aurora_shoe_right.png")],
		"A13: kasut sahaja -> hanya kasut kiri/kanan (dapat %s)" % str(teks))

	EquipAuroraRef.set_mask(_player, 0)
	EquipAuroraRef.set_slot(_player, "backpack", true)
	await _tunggu(40)
	teks = _tekstur_aktif(visual)
	_semak(teks == [_path_aset("aurora_backpack.png")],
		"A14: backpack sahaja -> hanya backpack (dapat %s)" % str(teks))

	# Glove sahaja: tiada lapisan badan, sarung tangan aktif pada alat.
	EquipAuroraRef.set_mask(_player, 0)
	EquipAuroraRef.set_slot(_player, "hand", true)
	await _tunggu(60)
	_semak(_tekstur_aktif(visual).is_empty(), "A15: glove sahaja -> tiada lapisan badan")
	var g_lombong := lombong.get_node_or_null("AuroraGloveLombong") as Sprite2D
	var g_harvest := alat.get_node_or_null("AuroraGloveHarvest") as Sprite2D
	_semak(g_lombong != null and g_lombong.visible and g_harvest != null and g_harvest.visible,
		"A16: glove kelihatan pada animasi lombong dan harvest")
	_semak(g_lombong != null and g_lombong.texture.resource_path == _path_aset("aurora_glove.png")
		and g_harvest != null and g_harvest.texture.resource_path == _path_aset("aurora_glove.png"),
		"A17: glove guna aurora_glove.png")
	if g_lombong != null:
		var jangka := Vector2(118.5 - 80.0 - 35.0 * 0.25, 64.5 - 96.0 - 138.5 * 0.25)
		_semak(g_lombong.position.distance_to(jangka) <= 0.01,
			"A18: kedudukan glove pada tangan lombong (%s)" % str(g_lombong.position))

	# Semua 5 dipakai: 6 lapisan badan + glove, mask 31.
	EquipAuroraRef.set_mask(_player, 31)
	await _tunggu(60)
	teks = _tekstur_aktif(visual)
	_semak(teks.size() == 6 and g_lombong.visible and g_harvest.visible,
		"A19: semua 5 dipakai -> 6 lapisan badan + glove")

	# Tukar ke AngkasaState: lapisan ikut SpriteAngkasa.
	sm.call("tukar_state", sm.get_node("AngkasaState"))
	await _tunggu(120)
	_semak(not spr_angkasa.visible and not spr_base.visible and visual.visible
		and visual.position.is_equal_approx(spr_angkasa.position)
		and absf(visual.rotation - spr_angkasa.rotation) <= 0.001
		and visual.scale.is_equal_approx(spr_angkasa.scale),
		"A20: lapisan ikut SpriteAngkasa dan sprite asal tersorok (tiada ghost)")
	var lapisan_pertama: Sprite2D = null
	for anak in visual.get_children():
		if anak is Sprite2D and anak.visible and not str(anak.name).begins_with("AuroraGlove"):
			lapisan_pertama = anak as Sprite2D
			break
	_semak(lapisan_pertama != null and absf(lapisan_pertama.rotation) <= 0.001,
		"A21: lapisan angkasa tidak diputar 180 darjah")
	var sheet_lombong_alat: Texture2D = load("res://assets/astronout/mining/td_sheet_atas_alat.png")
	var sheet_alat_angkasa: Texture2D = load("res://assets/astronout/harvest/pickaxe_swing_space_alat.png")
	var sheet_alat_base: Texture2D = load("res://assets/astronout/harvest/pickaxe_swing_base_alat.png")
	# Mining: Aurora kekal, hanya gerudi (tanpa badan asal) dan tiada harvest.
	_player.set_meta("lombong_aktif", true)
	await _tunggu(140)
	_semak(lombong.visible and lombong.texture == sheet_lombong_alat
			and not alat.visible and visual.visible and not spr_angkasa.visible,
		"A22: mining Aurora guna gerudi sahaja + badan Aurora, tiada harvest")
	_player.remove_meta("lombong_aktif")
	await _tunggu(140)
	_semak(not lombong.visible and visual.visible and not spr_angkasa.visible,
		"A23: selepas mining Aurora kekal tanpa sprite asal")
	# Harvest Angkasa: pickaxe space tanpa badan asal + badan Aurora.
	_player.set_meta("harvest_aktif", true)
	await _tunggu(140)
	_semak(alat.visible and alat.texture == sheet_alat_angkasa
			and not lombong.visible and visual.visible and not spr_angkasa.visible,
		"A24: harvest Angkasa Aurora guna pickaxe space + badan Aurora")
	_player.remove_meta("harvest_aktif")
	await _tunggu(140)
	sm.call("tukar_state", sm.get_node("BaseState"))
	await _tunggu(140)
	_semak(not spr_base.visible and visual.visible,
		"A25: BaseState Aurora sembunyi SpriteBase (tiada ghost)")
	_player.set_meta("harvest_aktif", true)
	await _tunggu(140)
	_semak(alat.visible and alat.texture == sheet_alat_base
			and not lombong.visible and visual.visible and not spr_base.visible,
		"A26: harvest Base Aurora guna pickaxe base + badan Aurora")
	_player.remove_meta("harvest_aktif")
	await _tunggu(140)

	# --- 3) UI Equipment ---
	EquipAuroraRef.set_mask(_player, 0)
	await _tunggu(80)
	_semak(spr_base.visible and not spr_angkasa.visible and _tekstur_aktif(visual).is_empty(),
		"A27: tanggalkan Aurora pulihkan SpriteBase asal")
	var senarai: Array = [_item("item_0009", "Steel", IKON_STEEL)]
	for slot in EquipAuroraRef.SLOTS:
		senarai.append(EquipAuroraRef.data_item(str(slot)))
	_set_inv(senarai)
	var layar := Control.new()
	layar.name = "LayarUjiAurora"
	layar.size = Vector2(280.0, 480.0)
	add_child(layar)
	_ui = INVENTORI_UI.instantiate()
	_ui.z_index = 10
	layar.add_child(_ui)
	await _tunggu(60)
	_ui.call("show_inventory")
	await _tunggu(120)
	var panel: Control = _ui.get("_panel") as Control
	_semak(panel != null, "U1: panel Player Inventory terbuka")
	if panel == null:
		_selesai()
		return
	var grid := panel.get("grid_beg") as GridContainer
	var butang_use := panel.get("butang_use") as Button
	_semak(grid != null and butang_use != null, "U2: grid dan butang Use wujud")
	if grid == null or butang_use == null:
		_selesai()
		return
	var slot_helmet = _cari_slot(grid, "item_0039")
	_semak(slot_helmet != null, "U3: Aurora Helmet ada dalam grid inventori")
	if slot_helmet == null:
		_selesai()
		return

	# Double-tap Helmet dalam grid = pasang.
	panel.call("_lepas_seret_slot", slot_helmet, Vector2.ZERO, false)
	await _tunggu(30)
	panel.call("_lepas_seret_slot", slot_helmet, Vector2.ZERO, false)
	await _tunggu(120)
	_semak(EquipAuroraRef.slot_aktif(_player, "head"), "U4: double-tap memasang Aurora Helmet")
	_semak(EquipAuroraRef.mask_aktif(_player) == 2,
		"U5: hanya Head dipasang (mask %d)" % EquipAuroraRef.mask_aktif(_player))
	_semak(_cari_slot(grid, "item_0039") == null, "U6: Helmet disembunyikan dari grid")
	_semak(_cari_slot(grid, "item_0038") != null and _cari_slot(grid, "item_0042") != null,
		"U7: item Aurora lain kekal dalam grid")
	_semak(_tekstur_aktif(visual) == [_path_aset("aurora_helmet.png")],
		"U8: hanya helmet bertukar pada pemain")
	_semak(butang_use.text == "Unequip" and not butang_use.disabled,
		"U9: butang Use jadi Unequip (teks %s)" % butang_use.text)

	# Tekan Unequip -> Helmet kembali ke grid.
	butang_use.pressed.emit()
	await _tunggu(120)
	_semak(not EquipAuroraRef.slot_aktif(_player, "head")
		and EquipAuroraRef.mask_aktif(_player) == 0,
		"U10: tekan Unequip menanggalkan Helmet")
	_semak(_cari_slot(grid, "item_0039") != null, "U11: Helmet kembali ke grid")
	_semak(butang_use.text == "Equip" and not butang_use.disabled,
		"U12: butang kembali Equip (teks %s)" % butang_use.text)
	_semak(_tekstur_aktif(visual).is_empty(), "U13: visual kembali asal")

	# Paparan Equipment: 5 slot, ikon ikut slot.
	_ui.call("buka_paparan", "pemain_equipment")
	await _tunggu(160)
	panel = _ui.get("_panel") as Control
	butang_use = panel.get("butang_use") as Button if panel != null else null
	var slot_ganti: Dictionary = panel.get("_slot_ganti") if panel != null else {}
	_semak(panel != null and slot_ganti.has("body") and slot_ganti.has("head")
		and slot_ganti.has("leg") and slot_ganti.has("hand") and slot_ganti.has("backpack"),
		"U14: UI Equipment ada 5 slot termasuk Backpack")
	for slot_id in EquipAuroraRef.SLOTS:
		var data: Dictionary = EquipAuroraRef.data_item(str(slot_id))
		panel.call("_pasang_aurora", data)
		await _tunggu(50)
	await _tunggu(120)
	_semak(EquipAuroraRef.mask_aktif(_player) == 31, "U15: semua 5 bahagian boleh dipasang dari UI Equipment")
	var slot_ok := true
	for slot_id in EquipAuroraRef.SLOTS:
		var s = slot_ganti.get(str(slot_id), {}).get("slot")
		var d: Dictionary = s.get("data") if is_instance_valid(s) else {}
		var ikon: Texture2D = d.get("ikon")
		if str(d.get("id", "")) != EquipAuroraRef.id_untuk_slot(str(slot_id)) \
				or ikon == null or ikon.resource_path != _path_aset(str(IKON_SLOT[slot_id])):
			slot_ok = false
	_semak(slot_ok, "U16: setiap slot Equipment memapar item dan ikonnya")
	_semak(_tekstur_aktif(visual).size() == 6
		and g_lombong.visible and g_harvest.visible,
		"U17: semua bahagian kelihatan pada pemain")

	# Tap slot Head -> keterangan Helmet, butang Unequip -> tanggal Head sahaja.
	var slot_head = slot_ganti.get("head", {}).get("slot")
	var data_head: Dictionary = panel.call("_data_slot_ganti", "head")
	panel.call("_papar_keterangan", data_head, false)
	await _tunggu(60)
	_semak(butang_use.text == "Unequip" and not butang_use.disabled,
		"U18: tap slot Head -> butang Unequip")
	butang_use.pressed.emit()
	await _tunggu(120)
	_semak(EquipAuroraRef.mask_aktif(_player) == 29,
		"U19: Unequip slot Head menanggalkan Head sahaja (mask %d)" % EquipAuroraRef.mask_aktif(_player))
	_semak(_tekstur_aktif(visual).size() == 5, "U20: lapisan lain kekal")
	_semak(is_instance_valid(slot_head) and (slot_head.get("data") as Dictionary).is_empty(),
		"U21: slot Head kosong semula")

	# Double-tap slot Leg -> tanggal Leg sahaja.
	var slot_leg = slot_ganti.get("leg", {}).get("slot")
	panel.call("_lepas_seret_slot", slot_leg, Vector2.ZERO, false)
	await _tunggu(30)
	panel.call("_lepas_seret_slot", slot_leg, Vector2.ZERO, false)
	await _tunggu(120)
	_semak(EquipAuroraRef.mask_aktif(_player) == 25,
		"U22: double-tap slot Leg menanggalkan Leg sahaja (mask %d)" % EquipAuroraRef.mask_aktif(_player))
	_semak(g_lombong.visible and g_harvest.visible, "U23: glove kekal selepas Leg ditanggalkan")

	# Semua ditanggalkan -> rupa asal.
	for slot_id in EquipAuroraRef.SLOTS:
		var s = slot_ganti.get(str(slot_id), {}).get("slot")
		var d: Dictionary = s.get("data") if is_instance_valid(s) else {}
		if not d.is_empty():
			panel.call("_tanggal_aurora", d)
			await _tunggu(50)
	await _tunggu(100)
	_semak(EquipAuroraRef.mask_aktif(_player) == 0, "U24: semua ditanggalkan -> mask 0")
	_semak(_tekstur_aktif(visual).is_empty() and not g_lombong.visible and not g_harvest.visible,
		"U25: rupa astronaut kembali asal sepenuhnya")
	_selesai()

func _selesai() -> void:
	_set_inv([])
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
