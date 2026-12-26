extends Node2D

## Ujian UI headless Player Inventory (SP: default, MP: -- --mod=mp):
## - Drag Drill ke slot Left Hand: highlight mengikut posisi jari (Left Hand
##   menyala, bukan Right Hand sahaja); Drone/Gun ikut slot sah yang sama.
## - Lepas di Left Hand masih equip ke Left Hand (logik drag/equip tidak ubah).
## - Label Left Hand / Right Hand / Drone dan label Equipment berada di luar
##   atas kotak slot, rapat, tidak bertindih kotak atau ikon.
## - Semua teks UI kekal English.

const INVENTORI_UI := preload("res://scene/Inventory/PlayerInventory.tscn")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const IKON_STEEL := "res://scene/Item/0009Steel/Image_steel.png"
const IKON_DRILL := "res://scene/Item/0045Drill/Image_drill.png"
const IKON_DRONE := "res://scene/WeaponAttachment/Drone/Image_836.png"
const IKON_GUN := "res://scene/Item/0043Pistol/Image_pistol.png"

class VitalPalsu extends Node:
	var hp: float = 10.0
	var max_hp: float = 10.0

class StatusPalsu extends Node:
	var hunger: float = 100.0
	var thirsty: float = 100.0
	var max_hunger: float = 100.0

var lulus: bool = true
var mp_mode: bool = false
var _ui: Control = null
var _panel: Control = null
var _pemain: CharacterBody2D = null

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

func _item(id: String, nama: String, ikon_path: String) -> Dictionary:
	var tex: Texture2D = load(ikon_path) as Texture2D if ResourceLoader.exists(ikon_path) else null
	return {"id": id, "nama": nama, "ikon": tex, "ikon_path": ikon_path,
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

func _hantar_tetikus(pos: Vector2, ditekan: bool) -> void:
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = ditekan
	mb.position = pos
	mb.global_position = pos
	Input.parse_input_event(mb)

func _hantar_gerak(pos: Vector2, tombol_kiri: bool) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	mm.global_position = pos
	mm.button_mask = MOUSE_BUTTON_MASK_LEFT if tombol_kiri else 0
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

func _slot_ganti(id: String) -> Control:
	var d: Dictionary = _panel.get("_slot_ganti") if _panel != null else {}
	if not d.has(id):
		return null
	return (d[id] as Dictionary).get("slot") as Control

func _label_slot(id: String) -> Label:
	var sl := _slot_ganti(id)
	if sl == null:
		return null
	var lbl = sl.get_meta("label_slot", null)
	return lbl as Label if lbl is Label else null

func _semak_label_luar(ids: Array, tag: String) -> void:
	var ok_posisi := true
	var ok_teks := true
	var ok_dalam := true
	var pr: Rect2 = _panel.get_global_rect()
	for id in ids:
		var sl := _slot_ganti(id)
		var lbl := _label_slot(id)
		var ruang := sl.find_child("RuangIkonSlot", true, false) as Control if sl != null else null
		if sl == null or lbl == null or ruang == null:
			ok_posisi = false
			ok_teks = false
			continue
		var lr: Rect2 = lbl.get_global_rect()
		var sr: Rect2 = sl.get_global_rect()
		var rr: Rect2 = ruang.get_global_rect()
		if not lbl.visible or lr.size.x < 2.0 or lr.size.y < 2.0:
			ok_posisi = false
		if lr.end.y > sr.position.y + 0.5 or lr.intersects(sr) or lr.intersects(rr):
			ok_posisi = false
		if lbl.clip_text or lr.size.x < lbl.get_minimum_size().x - 0.5:
			ok_posisi = false
		if str(lbl.text) != _teks_label(id):
			ok_teks = false
		if not pr.encloses(lr) or not pr.encloses(sr) or not pr.encloses(rr):
			ok_dalam = false
	_semak(ok_posisi, "%s: label %s di luar atas kotak, rapat dan tidak bertindih kotak/ikon" % [tag, str(ids)])
	_semak(ok_teks, "%s: semua label slot kekal English" % tag)
	_semak(ok_dalam, "%s: label, kotak dan ikon kekal dalam panel 264x472" % tag)

func _teks_label(id: String) -> String:
	match id:
		"left_hand":
			return "Left Hand"
		"right_hand":
			return "Right Hand"
		"drone":
			return "Drone"
	return id.capitalize()

func _jalan() -> void:
	await _tunggu(60)
	_pemain = CharacterBody2D.new()
	_pemain.name = "PemainUjian"
	_pemain.add_to_group("Player")
	_pemain.set_meta("local", true)
	add_child(_pemain)
	var vital := VitalPalsu.new()
	vital.name = "HealthComponent"
	_pemain.add_child(vital)
	var status := StatusPalsu.new()
	status.name = "StatusPemain"
	_pemain.add_child(status)

	_set_inv([
		_item("item_0045", "Drill", IKON_DRILL),
		_item("item_0044", "Pickaxe", "res://scene/Item/0044Pickaxe/Image_pickaxe.png"),
		_item("drone_ringan", "Mk I Combat Drone", IKON_DRONE),
		_item("item_0043", "Basic EVA Blaster", IKON_GUN),
		_item("item_0009", "Steel", IKON_STEEL),
	])

	var layar := Control.new()
	layar.name = "LayarUji"
	layar.size = Vector2(280.0, 480.0)
	add_child(layar)
	_ui = INVENTORI_UI.instantiate()
	_ui.z_index = 10
	layar.add_child(_ui)
	await _tunggu(80)
	_ui.call("show_inventory")
	await _tunggu(140)
	_ui.call("buka_paparan", "pemain_tools_weapon")
	await _tunggu(160)
	_panel = _ui.get("_panel") as Control
	if _panel == null or str(_panel.get("mod_sumber")) != "pemain_tools_weapon":
		_semak(false, "S0: panel Player Inventory Tools / Weapon terbuka")
		_selesai()
		return
	_semak(_panel.get_global_rect().size.is_equal_approx(Vector2(264.0, 472.0)),
		"S1: panel kekal 264x472 dalam paparan Tools / Weapon")

	# 1) Label di luar atas kotak untuk Left Hand, Right Hand, Drone.
	_semak_label_luar(["left_hand", "right_hand", "drone"], "S2")

	# 2) Drag sebenar Drill dari grid ke slot Left Hand: sorotan ikut jari.
	var grid := _panel.get("grid_beg") as GridContainer
	var slot_drill = _cari_slot(grid, "item_0045")
	_semak(slot_drill != null, "S3: Drill ada dalam grid beg")
	if slot_drill == null:
		_selesai()
		return
	var seret = _panel.get("_seret")
	var sorotan := seret.get("sorotan") as Control
	var hantu := seret.get("hantu") as Control
	var sl_kiri := _slot_ganti("left_hand")
	var sl_kanan := _slot_ganti("right_hand")
	var rect_kiri: Rect2 = sl_kiri.get_global_rect()
	var rect_kanan: Rect2 = sl_kanan.get_global_rect()
	var rect_sebelum: Rect2 = rect_kiri
	var pos_mula: Vector2 = (slot_drill as Control).get_global_rect().get_center()
	await _tekan(pos_mula)
	_hantar_gerak(pos_mula + Vector2(0.0, 18.0), true)
	await get_tree().process_frame
	_semak(bool(_panel.get("_seret_aktif")) and hantu.visible,
		"S4: seretan Drill bermula dan ikon terapung kelihatan")
	_hantar_gerak(rect_kiri.get_center(), true)
	await get_tree().process_frame
	_semak(sorotan.visible and sorotan.get_global_rect().is_equal_approx(rect_kiri),
		"S5: Drill diseret ke Left Hand -> Left Hand highlight")
	_semak(not sorotan.get_global_rect().is_equal_approx(rect_kanan),
		"S5b: Right Hand tidak highlight semasa jari di Left Hand")
	_hantar_gerak(rect_kanan.get_center(), true)
	await get_tree().process_frame
	_semak(sorotan.visible and sorotan.get_global_rect().is_equal_approx(rect_kanan),
		"S6: jari bergerak ke Right Hand -> highlight pindah ke Right Hand")
	_hantar_gerak(rect_kiri.get_center(), true)
	await get_tree().process_frame
	_semak(sorotan.visible and sorotan.get_global_rect().is_equal_approx(rect_kiri),
		"S7: jari kembali ke Left Hand -> highlight kembali ke Left Hand")
	await _lepas(rect_kiri.get_center())
	await _tunggu(120)
	_semak(str(_panel.call("id_slot_tool_weapon", "left_hand")) == "item_0045"
			and str(_panel.call("id_slot_tool_weapon", "right_hand")) == "",
		"S8: lepas di Left Hand masih equip Drill ke Left Hand (drag/equip tidak berubah)")
	_semak(not sorotan.visible, "S8b: sorotan hilang selepas lepas")

	# Label Left Hand kekal di tempat sama bila slot berisi (label hide,
	# kotak tidak melompat).
	var lbl_kiri := _label_slot("left_hand")
	_semak(lbl_kiri != null and not lbl_kiri.visible
			and sl_kiri.get_global_rect().is_equal_approx(rect_sebelum),
		"S9: label Left Hand hide bila berisi; kotak tidak beralih")

	# 3) Drone diseret ke Left Hand: Left Hand tidak sah, jadi slot sasaran
	#    Drone yang menyala (peraturan slot sah sedia ada).
	var slot_drone = _cari_slot(grid, "drone_ringan")
	_semak(slot_drone != null, "S10: Drone ada dalam grid beg")
	if slot_drone != null:
		var rect_drone: Rect2 = _slot_ganti("drone").get_global_rect()
		var p_mula: Vector2 = (slot_drone as Control).get_global_rect().get_center()
		await _tekan(p_mula)
		_hantar_gerak(p_mula + Vector2(0.0, 18.0), true)
		await get_tree().process_frame
		_hantar_gerak(rect_kiri.get_center(), true)
		await get_tree().process_frame
		_semak(sorotan.visible and sorotan.get_global_rect().is_equal_approx(rect_drone),
			"S11: Drone di posisi Left Hand tidak sorot Left Hand; slot Drone yang sorot")
		await _lepas(rect_kiri.get_center())
		await _tunggu(100)
		_semak(str(_panel.call("id_slot_tool_weapon", "drone")) == ""
				and str(_panel.call("id_slot_tool_weapon", "left_hand")) == "item_0045",
			"S12: Drone dilepas di Left Hand ditolak; Drill di Left Hand kekal")

	# 4) Paparan Equipment: label Body/Head/Leg/Hand/Backpack juga di luar atas.
	_ui.call("buka_paparan", "pemain_equipment")
	await _tunggu(160)
	_panel = _ui.get("_panel") as Control
	if _panel != null and str(_panel.get("mod_sumber")) == "pemain_equipment":
		_semak_label_luar(["body", "head", "leg", "hand", "backpack"], "S13")
		_semak(_panel.get_global_rect().size.is_equal_approx(Vector2(264.0, 472.0)),
			"S14: panel kekal 264x472 dalam paparan Equipment")
	else:
		_semak(false, "S13: paparan Equipment dibuka")
	_selesai()

func _selesai() -> void:
	await get_tree().process_frame
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	get_tree().quit(0 if lulus else 1)
