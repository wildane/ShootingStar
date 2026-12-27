extends Node2D

## Ujian regresi panel expand HUD kanan (SP: default, MP: -- --mod=mp):
## - Butang tangan kanan/kiri, drone, backpack dan attachment buka/tutup panel
##   expand ke kiri; panel sentiasa di kiri lajur butang HUD.
## - Senarai item ikut slot (tangan: tool/Gun, drone: drone, backpack: Aurora
##   backpack, attachment: kosong dengan mesej ringkas).
## - Tekan item equip ke slot itu dan ikon butang bertukar; butang unequip merah
##   unequip item dan ikon kembali PNG lalai.
## - Guna laluan ShipInventoryPanel sedia ada; SP ubah inventori, MP guna
##   laluan rangkaian (NetworkManager.equip_aksi) tanpa menyentuh pemain jauh.
## - Susun atur HUD kanan, kapal, beg dan perabot tidak berubah.

const IKON := preload("res://scene/ui/IkonInteraksi.gd")
const INVENTORI_UI := preload("res://scene/Inventory/PlayerInventory.tscn")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const DurRef := preload("res://scene/Item/Durability.gd")
const IkonWarnaRef := preload("res://scene/ui/IkonWarna.gd")

const IKON_TANGAN_KANAN := "res://scene/ui/ikon/butang_tangan_kanan.png"
const IKON_TANGAN_KIRI := "res://scene/ui/ikon/butang_tangan_kiri.png"
const IKON_DRONE_LALAI := "res://scene/ui/ikon/butang_drone.png"
const IKON_BACKPACK_LALAI := "res://scene/ui/ikon/butang_backpack.png"
const IKON_ATTACHMENT := "res://scene/ui/ikon/butang_attachment.png"
const IKON_UNEQUIP := "res://scene/ui/ikon/butang_unequip_merah.png"
const IKON_UTILITY := "res://scene/ui/ikon/butang_utility.png"
const IKON_GUN := "res://scene/Item/0043Pistol/Image_pistol.png"
const IKON_KAPAK := "res://scene/Item/0044Pickaxe/Image_pickaxe.png"
const IKON_DRILL := "res://scene/Item/0045Drill/Image_drill.png"
const IKON_DRONE := "res://scene/WeaponAttachment/Drone/Image_836.png"
const IKON_BACKPACK := "res://assets/aurora/icon_backpack.png"
const IKON_STEEL := "res://scene/Item/0009Steel/Image_steel.png"

class VitalPalsu extends Node:
	var hp: float = 10.0
	var max_hp: float = 10.0
	var is_dead: bool = false

class StatusPalsu extends Node:
	var hunger: float = 100.0
	var thirsty: float = 100.0
	var max_hunger: float = 100.0

var lulus: bool = true
var mp_mode: bool = false
var _pemain: CharacterBody2D = null
var _pemain_jauh: CharacterBody2D = null
var _hud: CanvasLayer = null
var _inv_ui: Control = null
var _storan: Node2D = null
var _kapal: Node2D = null

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
	NetworkManager.aktif = false
	NetworkManager.is_ready = false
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

func _ikon_btn(butang) -> String:
	if butang == null or not is_instance_valid(butang):
		return ""
	var ikon = butang.icon
	return ikon.resource_path if ikon is Texture2D else ""

func _buat_pemain(nama: String, pos: Vector2, tempatan: bool) -> CharacterBody2D:
	var p := CharacterBody2D.new()
	p.name = nama
	p.add_to_group("Player")
	p.set_meta("local", tempatan)
	if not tempatan:
		p.set_meta("id_jauh", 1)
	add_child(p)
	p.global_position = pos
	p.set_physics_process(false)
	p.set_process(false)
	if tempatan:
		var vital := VitalPalsu.new()
		vital.name = "HealthComponent"
		p.add_child(vital)
		var status := StatusPalsu.new()
		status.name = "StatusPemain"
		p.add_child(status)
	return p

func _item(id: String, nama: String, ikon_path: String, kuantiti: int = 1, durability: int = -1) -> Dictionary:
	var tex = load(ikon_path) if ikon_path != "" and ResourceLoader.exists(ikon_path) else null
	var d := {
		"id": id, "nama": nama, "ikon": tex, "ikon_path": ikon_path,
		"scene_path": "", "kuantiti": kuantiti,
	}
	if durability >= 0:
		d["durability"] = durability
	return d

func _set_inv(senarai: Array) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)
	inv.inventory_dikemaskini.emit()

func _qty(id_item: String) -> int:
	var inv := get_node("/root/InventoryManager")
	return int(inv.bilangan_item(id_item))

func _grid() -> GridContainer:
	return _hud.get("_grid_expand") as GridContainer

func _saiz_petak() -> float:
	var grid: GridContainer = _grid()
	if grid == null or grid.get_child_count() == 0:
		return 0.0
	var petak = grid.get_child(0) as Control
	return petak.custom_minimum_size.x if petak != null else 0.0

func _butang_item(_panel: Control, id_item: String) -> Button:
	var grid: GridContainer = _grid()
	if grid == null:
		return null
	return grid.find_child("Item_%s" % id_item, true, false) as Button

func _nama_item(_panel: Control) -> Array:
	var hasil: Array = []
	var grid: GridContainer = _grid()
	if grid == null:
		return hasil
	for anak in grid.get_children():
		var butang: Button = null
		if anak is Button:
			butang = anak as Button
		elif anak is Node:
			for c in anak.get_children():
				if c is Button and str(c.name).begins_with("Item_"):
					butang = c as Button
					break
		if butang != null and str(butang.name).begins_with("Item_"):
			hasil.append(str(butang.name).trim_prefix("Item_"))
	return hasil

func _klik(butang: Button) -> void:
	if butang != null and is_instance_valid(butang):
		butang.pressed.emit()

func _panel_terbuka() -> bool:
	var p: Control = _hud.get("_panel_expand") as Control
	return p != null and p.visible

func _slot_terbuka() -> String:
	return str(_hud.get("_slot_expand"))

func _tutup_panel() -> void:
	if _panel_terbuka():
		var btn_slot: Button = _hud.get("_butang_expand") as Button
		_klik(btn_slot)
		await get_tree().process_frame
		if _panel_terbuka():
			# Tutup melalui API dalaman jika butang aktif tidak dapat diklik.
			_hud.call("_tutup_expand")

## Simulasi input sebenar (mouse motion + press/release) pada pusat butang.
func _gerak_tetikus(pos: Vector2) -> Control:
	var m := InputEventMouseMotion.new()
	m.position = pos
	m.global_position = pos
	Input.parse_input_event(m)
	await get_tree().process_frame
	return get_viewport().gui_get_hovered_control()

func _klik_fizikal(butang: Button) -> void:
	if butang == null or not is_instance_valid(butang):
		return
	var pos: Vector2 = butang.get_global_rect().get_center()
	var m := InputEventMouseMotion.new()
	m.position = pos
	m.global_position = pos
	Input.parse_input_event(m)
	await get_tree().process_frame
	var tekan := InputEventMouseButton.new()
	tekan.position = pos
	tekan.global_position = pos
	tekan.button_index = MOUSE_BUTTON_LEFT
	tekan.pressed = true
	Input.parse_input_event(tekan)
	await get_tree().process_frame
	var lepas := InputEventMouseButton.new()
	lepas.position = pos
	lepas.global_position = pos
	lepas.button_index = MOUSE_BUTTON_LEFT
	lepas.pressed = false
	Input.parse_input_event(lepas)
	await get_tree().process_frame

func _uji_btn_slot(btn: Button, slot: String, jangka_ikon: String, tag: String) -> void:
	_klik(btn)
	await _tunggu(60)
	_semak(_panel_terbuka() and _slot_terbuka() == slot,
		"%s: butang %s buka panel expand slot %s" % [tag, slot, slot])
	_klik(btn)
	await _tunggu(60)
	_semak(not _panel_terbuka(), "%sb: butang %s lagi tutup panel expand" % [tag, slot])
	if jangka_ikon != "":
		_semak(_ikon_btn(btn) == jangka_ikon,
			"%sc: ikon lalai butang %s kekal %s" % [tag, slot, jangka_ikon.get_file()])

func _jalan() -> void:
	await get_tree().process_frame
	if mp_mode:
		NetworkManager.aktif = true
		NetworkManager.is_ready = true
	await get_tree().process_frame

	# Panel Player Inventory penuh (untuk semakan slot Utility & mod).
	var lapis_inv := CanvasLayer.new()
	lapis_inv.name = "CanvasLayerInventory"
	lapis_inv.layer = LapisanPanelUI.LAPIS_PANEL
	add_child(lapis_inv)
	_inv_ui = INVENTORI_UI.instantiate()
	_inv_ui.name = "Inventory"
	lapis_inv.add_child(_inv_ui)
	await get_tree().process_frame

	_pemain = _buat_pemain("PemainTempatan", Vector2(1000.0, 1000.0), true)
	if mp_mode:
		_pemain_jauh = _buat_pemain("PemainJauh", Vector2(1000.0, 1000.0), false)
	await get_tree().process_frame

	_set_inv([
		_item("item_0043", "Basic EVA Blaster", IKON_GUN),
		_item("item_0044", "Pickaxe", IKON_KAPAK),
		_item("item_0045", "Drill", IKON_DRILL),
		_item("drone_ringan", "Mk I Combat Drone", IKON_DRONE),
		_item("drone_sederhana", "Mk II Combat Drone", IKON_DRONE),
		_item("item_0042", "EVA Jetpack", IKON_BACKPACK),
		_item("item_0009", "Steel", IKON_STEEL, 2),
	])

	_hud = IKON.new()
	_hud.name = "IkonInteraksi"
	add_child(_hud)
	await get_tree().process_frame
	_inv_ui = get_node_or_null("CanvasLayerInventory/Inventory")
	var btn_inv: Button = _hud.get("_butang_inventori") as Button
	if btn_inv != null and _inv_ui != null:
		btn_inv.set("inventory_ui", _inv_ui)
	var btn_kanan: Button = _hud.get("_butang_tangan_kanan") as Button
	var btn_kiri: Button = _hud.get("_butang_tangan_kiri") as Button
	var btn_drone: Button = _hud.get("_butang_drone") as Button
	var btn_backpack: Button = _hud.get("_butang_backpack") as Button
	var btn_attachment: Button = _hud.get("_butang_attachment") as Button
	var panel: Control = _hud.get("_panel_expand") as Control
	var btn_unequip: Button = _hud.get("_butang_unequip") as Button
	var grid_expand: GridContainer = _grid()
	_semak(panel != null and not (panel is PanelContainer) and btn_unequip != null
			and btn_kanan != null and btn_kiri != null
			and btn_drone != null and btn_backpack != null and btn_attachment != null
			and grid_expand != null and grid_expand.columns == 5,
		"E0: panel expand tiada PanelContainer/border, grid 5 lajur, butang unequip dan 5 butang slot wujud")
	if panel == null or btn_unequip == null or grid_expand == null:
		_selesai()
		return

	# --- PNG baharu 5 butang slot filled 256x256 ---
	var ikon_slot_ok: bool = true
	for pasangan in [[btn_kanan, IKON_TANGAN_KANAN], [btn_kiri, IKON_TANGAN_KIRI],
			[btn_drone, IKON_DRONE_LALAI], [btn_backpack, IKON_BACKPACK_LALAI],
			[btn_attachment, IKON_ATTACHMENT]]:
		var b: Button = pasangan[0]
		var laluan: String = pasangan[1]
		var tex: Texture2D = b.icon
		if _ikon_btn(b) != laluan or tex == null or tex.get_size() != Vector2(256.0, 256.0):
			ikon_slot_ok = false
	_semak(ikon_slot_ok,
		"E1: 5 butang slot guna PNG filled 256x256 (tangan kanan/kiri, drone, backpack, attachment)")
	var ikon_unequip: Texture2D = btn_unequip.icon
	_semak(ikon_unequip != null and ikon_unequip.resource_path == IKON_UNEQUIP
			and btn_unequip.expand_icon,
		"E2: butang unequip guna v6_butang_unequip_merah bulat")
	var ikon_utility: Texture2D = load(IKON_UTILITY) as Texture2D
	_semak(ikon_utility != null and ikon_utility.get_size() == Vector2(256.0, 256.0),
		"E3: PNG v4_butang_utility 256x256 tersedia")

	# --- Slot Utility dalam UI Tools / Weapon ---
	_inv_ui.call("buka_paparan", "pemain_tools_weapon")
	await _tunggu(120)
	var panel_inv: Control = _inv_ui.get("_panel") as Control
	var slot_utility: Control = null
	var label_utility: Label = null
	var ikon_tambah: TextureRect = null
	if panel_inv != null:
		var d: Dictionary = panel_inv.get("_slot_ganti")
		if d.has("utility"):
			slot_utility = (d["utility"] as Dictionary).get("slot") as Control
		if slot_utility != null:
			var lbl = slot_utility.get_meta("label_slot", null)
			if lbl is Label:
				label_utility = lbl as Label
			ikon_tambah = slot_utility.find_child("IkonUtility", true, false) as TextureRect
	_semak(slot_utility != null and label_utility != null and label_utility.text == "Utility"
			and label_utility.visible and ikon_tambah != null
			and ikon_tambah.texture != null
			and ikon_tambah.texture.resource_path == IKON_UTILITY,
		"E4: UI Tools / Weapon ada slot Utility dengan ikon tambah")
	var kotak_slot: GridContainer = null
	if panel_inv != null:
		kotak_slot = panel_inv.get("_kotak_slot_ganti") as GridContainer
	_semak(kotak_slot != null and kotak_slot.columns == 2,
		"E4b: slot Tools / Weapon disusun 2 kolum supaya slot Utility muat")
	_semak(panel_inv != null and panel_inv.get_global_rect().size.is_equal_approx(Vector2(264.0, 472.0)),
		"E4c: panel inventori kekal 264x472 dengan slot Utility")
	if _inv_ui.visible:
		_inv_ui.set("visible", false)
	await _tunggu(80)

	# --- Buka/tutup panel expand setiap slot ---
	_klik(btn_kanan)
	await get_tree().process_frame
	var tween_buka: Tween = _hud.get("_tween_expand") as Tween
	_semak(tween_buka != null and tween_buka.is_valid() and tween_buka.is_running(),
		"E5a: panel slide keluar ke kiri dengan animasi semasa dibuka")
	await _tunggu(160)
	var r_panel: Rect2 = panel.get_global_rect()
	var r_kanan: Rect2 = btn_kanan.get_global_rect()
	_semak(_panel_terbuka() and _slot_terbuka() == "right_hand"
			and r_panel.end.x <= r_kanan.position.x - 3.0
			and r_panel.end.x >= r_kanan.position.x - 8.5
			and r_panel.position.y < r_kanan.end.y and r_panel.end.y > r_kanan.position.y,
		"E5: panel tangan kanan rapat di kiri ikon HUD yang ditekan (gap %.1f px)"
		% (r_kanan.position.x - r_panel.end.x))
	_semak(_hud.get("_tajuk_expand") == null and _hud.get("_mesej_expand") == null
			and panel.find_children("*", "Label", true, false).is_empty(),
		"E5b: tiada tajuk, mesej atau label dalam panel expand")
	var petak_une: Control = grid_expand.get_child(0) as Control
	_semak(petak_une == btn_unequip and petak_une.get_parent() == grid_expand,
		"E5b2: Unequip ialah butang petak terus dalam grid tanpa label")
	var gaya_petak: StyleBoxFlat = btn_unequip.get_theme_stylebox("normal") as StyleBoxFlat
	_semak(gaya_petak != null and gaya_petak.border_width_left == 0
			and gaya_petak.border_width_top == 0 and gaya_petak.border_width_right == 0
			and gaya_petak.border_width_bottom == 0 and gaya_petak.bg_color.a > 0.7,
		"E5b2b: petak ada background gelap tetapi tiada border")
	var btn_kapak_cek: Button = _butang_item(panel, "item_0044")
	_semak(btn_kapak_cek != null and btn_kapak_cek.get_parent() == grid_expand
			and btn_kapak_cek.get_node_or_null("LabelPetak") == null,
		"E5b3: petak Pickaxe ialah butang grid tanpa label nama")
	var gaya_kapak: StyleBoxFlat = btn_kapak_cek.get_theme_stylebox("normal") as StyleBoxFlat if btn_kapak_cek != null else null
	var gaya_une: StyleBoxFlat = btn_unequip.get_theme_stylebox("normal") as StyleBoxFlat
	_semak(gaya_kapak != null and gaya_une != null
			and is_equal_approx(gaya_kapak.get_content_margin(SIDE_LEFT), 8.0)
			and is_equal_approx(gaya_kapak.get_content_margin(SIDE_RIGHT), 8.0)
			and is_equal_approx(gaya_kapak.get_content_margin(SIDE_TOP), 8.0)
			and is_equal_approx(gaya_kapak.get_content_margin(SIDE_BOTTOM), 8.0)
			and is_equal_approx(gaya_une.get_content_margin(SIDE_LEFT), 8.0)
			and is_equal_approx(gaya_une.get_content_margin(SIDE_TOP), 8.0)
			and btn_kapak_cek.expand_icon and btn_unequip.expand_icon,
		"E5b3b: petak item dan Unequip 38x38 dengan margin 8 px (ikon visual 22 px), tiada border")
	# Grid 5 lajur: petak ke-6 (indeks 5) mesti turun ke baris kedua.
	var dummy: Array = []
	for i in 2:
		var d := Control.new()
		d.custom_minimum_size = Vector2(_saiz_petak(), _saiz_petak())
		grid_expand.add_child(d)
		dummy.append(d)
	await _tunggu(60)
	var p0: Rect2 = (grid_expand.get_child(0) as Control).get_global_rect()
	var p4: Rect2 = (grid_expand.get_child(4) as Control).get_global_rect()
	var p5: Rect2 = (grid_expand.get_child(5) as Control).get_global_rect()
	var grid_rapat_ok: bool = absf(p0.size.x - 38.0) <= 0.5 and absf(p0.size.y - 38.0) <= 0.5
	for i in 5:
		var pi: Rect2 = (grid_expand.get_child(i) as Control).get_global_rect()
		grid_rapat_ok = grid_rapat_ok and absf(pi.size.x - 38.0) <= 0.5 \
			and absf(pi.size.y - 38.0) <= 0.5 \
			and absf(pi.position.x - (p0.position.x + float(i) * 42.0)) <= 0.5 \
			and absf(pi.position.y - p0.position.y) <= 0.5
	_semak(grid_rapat_ok and absf(p0.position.y - p4.position.y) <= 0.5
			and absf(p5.position.x - p0.position.x) <= 0.5
			and absf(p5.position.y - p0.end.y - 4.0) <= 0.5,
		"E5b4: grid 5 lajur, petak 38 px, jarak rapat konsisten 4 px, petak ke-6 turun ke row 2")
	for d in dummy:
		grid_expand.remove_child(d)
		d.queue_free()
	await _tunggu(40)
	_klik(btn_kanan)
	await _tunggu(60)
	_semak(not _panel_terbuka(), "E5c: tekan butang tangan kanan lagi tutup panel expand")

	# --- Saiz portrait iPhone 11 (280x606) dan PC (853x480) ---
	var saiz_asal: Vector2i = get_window().size
	get_window().size = Vector2i(280, 606)
	await _tunggu(120)
	_klik(btn_kanan)
	await _tunggu(100)
	var r_portrait: Rect2 = panel.get_global_rect()
	var r_btn_portrait: Rect2 = btn_kanan.get_global_rect()
	var saiz_portrait: float = _saiz_petak()
	_semak(panel.visible and grid_expand.columns == 5
			and r_portrait.position.x >= -0.5 and r_portrait.end.x <= 280.5
			and r_portrait.position.y >= -0.5 and r_portrait.end.y <= 606.5
			and r_portrait.end.x <= r_btn_portrait.position.x + 0.5
			and absf(saiz_portrait - 38.0) <= 0.5,
		"E5d: panel muat skrin iPhone 11 portrait 280x606, 5 lajur, petak tetap 38 px (%.1f)" % saiz_portrait)
	await _tutup_panel()
	get_window().size = Vector2i(853, 480)
	await _tunggu(120)
	_klik(btn_kanan)
	await _tunggu(100)
	var r_pc: Rect2 = panel.get_global_rect()
	var saiz_pc: float = _saiz_petak()
	_semak(panel.visible and grid_expand.columns == 5
			and r_pc.position.x >= -0.5 and r_pc.end.x <= 853.5
			and r_pc.position.y >= -0.5 and r_pc.end.y <= 480.5
			and absf(saiz_pc - 38.0) <= 0.5 and absf(saiz_pc - saiz_portrait) <= 0.5,
		"E5e: panel muat skrin PC 853x480, 5 lajur, petak tetap 38 px sama seperti portrait (%.1f)" % saiz_pc)
	await _tutup_panel()
	get_window().size = saiz_asal
	await _tunggu(120)

	await _uji_btn_slot(btn_kiri, "left_hand", IKON_TANGAN_KIRI, "E6")
	await _uji_btn_slot(btn_backpack, "backpack", IKON_BACKPACK_LALAI, "E7")

	# Empty bag: satu petak Unequip blur/disabled, tiada label, rapat di ikon.
	var inv_simpan: Array = get_node("/root/InventoryManager").get("senarai_barang").duplicate(true)
	_set_inv([])
	await _tunggu(40)
	_klik(btn_attachment)
	await _tunggu(140)
	var r_panel_kosong: Rect2 = panel.get_global_rect()
	var r_btn_att: Rect2 = btn_attachment.get_global_rect()
	var saiz_kosong: float = _saiz_petak()
	_semak(_panel_terbuka() and _slot_terbuka() == "attachment"
			and grid_expand.columns == 5 and grid_expand.get_child_count() == 1
			and grid_expand.get_child(0) == btn_unequip
			and btn_unequip.visible and btn_unequip.disabled
			and btn_unequip.modulate.a < 0.8 and btn_unequip.modulate.r < 0.9
			and panel.find_children("*", "Label", true, false).is_empty()
			and absf(saiz_kosong - 38.0) <= 0.5
			and absf(r_panel_kosong.size.x - saiz_kosong) <= 1.0
			and absf(r_panel_kosong.size.y - saiz_kosong) <= 1.0
			and r_panel_kosong.end.x <= r_btn_att.position.x - 3.0
			and r_panel_kosong.end.x >= r_btn_att.position.x - 8.5,
		"E8: beg kosong -> satu petak Unequip 38x38 kelabu pudar/disabled, tiada label/border, rapat di ikon")
	await _tutup_panel()
	_set_inv(inv_simpan)
	await _tunggu(60)

	# --- Tangan kanan: senarai hanya alat tangan; equip/unequip ---
	# Kosongkan slot dahulu (MP mungkin ada sisa dari langkah awal).
	EquipSenjataRef.set_slot(_pemain, "right_hand", "")
	EquipSenjataRef.set_slot(_pemain, "left_hand", "")
	EquipSenjataRef.set_slot(_pemain, "drone", "")
	EquipAuroraRef.set_slot_items(_pemain, {"backpack": ""})
	await _tunggu(40)
	_set_inv([
		_item("item_0043", "Basic EVA Blaster", IKON_GUN),
		_item("item_0044", "Pickaxe", IKON_KAPAK),
		_item("item_0045", "Drill", IKON_DRILL),
		_item("drone_ringan", "Mk I Combat Drone", IKON_DRONE),
		_item("drone_sederhana", "Mk II Combat Drone", IKON_DRONE),
		_item("item_0042", "EVA Jetpack", IKON_BACKPACK),
		_item("item_0009", "Steel", IKON_STEEL, 2),
	])
	await _tunggu(40)
	_klik(btn_kanan)
	await _tunggu(60)
	var senarai_kanan: Array = _nama_item(panel)
	_semak(senarai_kanan.has("item_0043") and senarai_kanan.has("item_0044")
			and senarai_kanan.has("item_0045")
			and not senarai_kanan.has("drone_ringan")
			and not senarai_kanan.has("item_0042")
			and not senarai_kanan.has("item_0009"),
		"E9: senarai tangan kanan hanya pistol/kapak/drill (%s)" % str(senarai_kanan))

	# Equip Drill ke tangan kanan: satu tekan item = equip dan panel terus tutup.
	var btn_drill: Button = _butang_item(panel, "item_0045")
	_semak(btn_drill != null, "E10a: butang Drill wujud dalam grid tangan kanan")
	_klik(btn_drill)
	await _tunggu(100)
	_semak(str(EquipSenjataRef.item_slot(_pemain, "right_hand")) == "item_0045"
			and _ikon_btn(btn_kanan) == IKON_DRILL,
		"E10: tekan Drill -> equip ke tangan kanan, ikon butang tukar")
	_semak(not _panel_terbuka(), "E10a2: tekan item terus tutup panel expand")
	if not mp_mode:
		_semak(_qty("item_0045") == 0,
			"E10b: SP buang Drill dari inventori")
	else:
		_semak(str(EquipSenjataRef.item_slot(_pemain_jauh, "right_hand")) == "",
			"E10b: MP tidak mengubah equip pemain jauh")
	# Buka semula: senarai ikut inventori semasa, tile Unequip aktif.
	_klik(btn_kanan)
	await _tunggu(80)
	_semak(_panel_terbuka() and btn_unequip.visible and not btn_unequip.disabled,
		"E10c: buka semula panel -> tile Unequip aktif selepas equip")
	var btn_drill_eq: Button = _butang_item(panel, "item_0045")
	var lap_eq: Control = btn_drill_eq.get_node_or_null("LapisanDurability") as Control if btn_drill_eq != null else null
	var pen_eq: Control = lap_eq.get_node_or_null("PenandaDurability") as Control if lap_eq != null else null
	var data_eq: Dictionary = pen_eq.get("data") if pen_eq != null and typeof(pen_eq.get("data")) == TYPE_DICTIONARY else {}
	var jumlah_eq: int = _grid().find_children("Item_item_0045", "Button", true, false).size()
	_semak(btn_drill_eq != null and jumlah_eq == 1
			and str(data_eq.get("id", "")) == "item_0045"
			and DurRef.uid(data_eq) != ""
			and DurRef.uid(data_eq) == EquipSenjataRef.uid_slot(_pemain, "right_hand"),
		"E10d: expand tunjuk satu ikon Drill equipped tepat (uid sama) selepas equip")

	# Unequip kembali kepada PNG lalai; panel juga terus tutup.
	_klik(btn_unequip)
	await _tunggu(100)
	_semak(str(EquipSenjataRef.item_slot(_pemain, "right_hand")) == ""
			and _ikon_btn(btn_kanan) == IKON_TANGAN_KANAN,
		"E11: unequip -> slot kosong, ikon kembali lalai")
	_semak(not _panel_terbuka(), "E11a: tekan Unequip terus tutup panel")
	if not mp_mode:
		_semak(_qty("item_0045") == 1,
			"E11b: SP unequip pulangkan Drill ke inventori")
	_klik(btn_kanan)
	await _tunggu(80)
	_semak(_panel_terbuka() and _butang_item(panel, "item_0045") != null
			and btn_unequip.disabled,
		"E11c: buka semula -> Drill kembali dalam grid, tile Unequip tidak aktif")

	# Tukar slot tanpa tutup: tekan tangan kiri terus pindah panel.
	_klik(btn_kiri)
	await _tunggu(60)
	_semak(_panel_terbuka() and _slot_terbuka() == "left_hand",
		"E12: tekan butang tangan kiri semasa panel terbuka pindah slot")
	# Left Hand hanya terima alat tangan, bukan drone/backpack.
	var senarai_kiri: Array = _nama_item(panel)
	_semak(senarai_kiri.has("item_0043") and senarai_kiri.has("item_0044")
			and not senarai_kiri.has("drone_ringan")
			and not senarai_kiri.has("item_0042"),
		"E12b: senarai tangan kiri ikut slot tangan")
	var btn_pistol: Button = _butang_item(panel, "item_0043")
	_klik(btn_pistol)
	await _tunggu(100)
	_semak(str(EquipSenjataRef.item_slot(_pemain, "left_hand")) == "item_0043"
			and _ikon_btn(btn_kiri) == IKON_GUN
			and str(EquipSenjataRef.item_slot(_pemain, "right_hand")) == "",
		"E13: equip pistol ke tangan kiri; tangan kanan kekal kosong")
	_semak(not _panel_terbuka(), "E13a: equip pistol tutup panel expand")
	_klik(btn_kiri)
	await _tunggu(80)
	_klik(btn_unequip)
	await _tunggu(100)
	_semak(str(EquipSenjataRef.item_slot(_pemain, "left_hand")) == ""
			and _ikon_btn(btn_kiri) == IKON_TANGAN_KIRI,
		"E13b: unequip tangan kiri pulihkan ikon lalai")
	_semak(not _panel_terbuka(), "E13c: unequip tangan kiri tutup panel expand")

	# --- Drone: senarai drone sahaja, tekan ikon = equip + aktif ---
	# Tutup panel dahulu supaya keadaan bermula bersih.
	await _tutup_panel()
	await _tunggu(40)
	if int(btn_drone.get("active_index")) >= 0:
		btn_drone.call("_matikan_drone")
		await _tunggu(40)
	_klik(btn_drone)
	await _tunggu(80)
	# Butang slot Drone HUD hanya buka panel expand; tiada aktivasi berasingan.
	_semak(_panel_terbuka() and _slot_terbuka() == "drone"
			and int(btn_drone.get("active_index")) == -1
			and _ikon_btn(btn_drone) == IKON_DRONE_LALAI,
		"E14: butang drone HUD buka panel expand slot Drone sahaja, tidak aktifkan drone")
	var senarai_drone: Array = _nama_item(panel)
	_semak(senarai_drone.has("drone_ringan") and senarai_drone.has("drone_sederhana")
			and not senarai_drone.has("item_0043") and not senarai_drone.has("item_0045")
			and not senarai_drone.has("item_0042"),
		"E15: senarai drone hanya drone dalam inventori (%s)" % str(senarai_drone))
	var btn_drone_item: Button = _butang_item(panel, "drone_ringan")
	_klik(btn_drone_item)
	await _tunggu(120)
	var ikon_glow: Texture2D = IkonWarnaRef.ikon(load(IKON_DRONE) as Texture2D,
		Color(0.45, 0.95, 1.0, 1.0))
	_semak(str(EquipSenjataRef.item_slot(_pemain, "drone")) == "drone_ringan"
			and int(btn_drone.get("active_index")) == 0
			and btn_drone.icon == ikon_glow
			and _ikon_btn(btn_drone) != IKON_DRONE_LALAI,
		"E16: tekan ikon drone -> equip DAN terus aktif, ikon butang glow drone dipakai")
	_semak(not _panel_terbuka(), "E16a: equip + aktif drone tutup panel expand")
	if not mp_mode:
		_semak(_qty("drone_ringan") == 0 and _qty("drone_sederhana") == 1,
			"E16b: SP buang drone dipilih sahaja dari inventori")
	# Drone sudah equipped tetapi OFF: tekan ikon dalam expand hidupkan semula.
	btn_drone.call("_matikan_drone")
	await _tunggu(80)
	_semak(int(btn_drone.get("active_index")) == -1
			and str(EquipSenjataRef.item_slot(_pemain, "drone")) == "drone_ringan"
			and _ikon_btn(btn_drone) == IKON_DRONE,
		"E16c: drone OFF masih equipped; ikon kembali drone biasa")
	_klik(btn_drone)
	await _tunggu(80)
	_semak(_panel_terbuka() and _slot_terbuka() == "drone"
			and int(btn_drone.get("active_index")) == -1,
		"E16d: buka panel drone bila drone equipped OFF tidak aktifkan sendiri")
	btn_drone_item = _butang_item(panel, "drone_ringan")
	_klik(btn_drone_item)
	await _tunggu(120)
	_semak(str(EquipSenjataRef.item_slot(_pemain, "drone")) == "drone_ringan"
			and int(btn_drone.get("active_index")) == 0
			and btn_drone.icon == ikon_glow and not _panel_terbuka(),
		"E16e: tekan ikon drone yang sudah equipped -> terus aktif, panel tutup")
	# Tekan ikon drone equipped semasa sudah aktif: kekal aktif (bukan togol mati).
	_klik(btn_drone)
	await _tunggu(80)
	btn_drone_item = _butang_item(panel, "drone_ringan")
	_klik(btn_drone_item)
	await _tunggu(100)
	_semak(int(btn_drone.get("active_index")) == 0 and btn_drone.icon == ikon_glow
			and not _panel_terbuka(),
		"E16f: tekan ikon drone equipped semasa aktif -> kekal aktif, panel tutup")
	_klik(btn_drone)
	await _tunggu(80)
	if _panel_terbuka() and _slot_terbuka() == "drone":
		_semak(not btn_unequip.disabled, "E16g: buka semula drone -> tile Unequip aktif")
		_klik(btn_unequip)
		await _tunggu(120)
	else:
		_semak(false, "E16g: panel drone boleh dibuka semula selepas equip")
	_semak(str(EquipSenjataRef.item_slot(_pemain, "drone")) == ""
			and int(btn_drone.get("active_index")) == -1
			and _ikon_btn(btn_drone) == IKON_DRONE_LALAI,
		"E17: unequip drone matikan drone dan pulihkan ikon lalai butang_drone.png")
	_semak(not _panel_terbuka(), "E17a: unequip drone tutup panel expand")

	# --- Backpack: senarai item Aurora backpack, equip/unequip ---
	await _tutup_panel()
	await _tunggu(40)
	_klik(btn_backpack)
	await _tunggu(60)
	var senarai_bp: Array = _nama_item(panel)
	_semak(_panel_terbuka() and _slot_terbuka() == "backpack"
			and senarai_bp.has("item_0042") and not senarai_bp.has("item_0043")
			and not senarai_bp.has("drone_ringan") and not senarai_bp.has("item_0009"),
		"E18: senarai backpack hanya item backpack (%s)" % str(senarai_bp))
	var btn_bp: Button = _butang_item(panel, "item_0042")
	_klik(btn_bp)
	await _tunggu(120)
	_semak(str(EquipAuroraRef.item_slot(_pemain, "backpack")) == "item_0042"
			and _ikon_btn(btn_backpack) == IKON_BACKPACK,
		"E19: tekan backpack -> equip, ikon butang tukar ke jetpack")
	_semak(not _panel_terbuka(), "E19a: equip backpack tutup panel expand")
	_klik(btn_backpack)
	await _tunggu(80)
	if _panel_terbuka() and _slot_terbuka() == "backpack":
		_semak(not btn_unequip.disabled, "E19b: buka semula backpack -> tile Unequip aktif")
		_klik(btn_unequip)
		await _tunggu(120)
	else:
		_semak(false, "E19b: panel backpack boleh dibuka semula selepas equip")
	_semak(str(EquipAuroraRef.item_slot(_pemain, "backpack")) == ""
			and _ikon_btn(btn_backpack) == IKON_BACKPACK_LALAI,
		"E20: unequip backpack pulihkan ikon lalai butang_backpack.png")
	_semak(not _panel_terbuka(), "E20a: unequip backpack tutup panel expand")

	# --- Item rosak (durability 0): disorok dari expand, kekal dalam inventori ---
	await _tutup_panel()
	await _tunggu(40)
	_set_inv([
		_item("item_0043", "Basic EVA Blaster", IKON_GUN, 1, 80),
		_item("item_0045", "Drill", IKON_DRILL, 1, 0),
		_item("drone_ringan", "Mk I Combat Drone", IKON_DRONE, 1, 0),
		_item("item_0042", "EVA Jetpack", IKON_BACKPACK, 1, 0),
	])
	await _tunggu(40)
	_klik(btn_kanan)
	await _tunggu(80)
	var btn_rosak: Button = _butang_item(panel, "item_0045")
	var btn_sihat: Button = _butang_item(panel, "item_0043")
	var lap_bar: Control = btn_sihat.get_node_or_null("LapisanDurability") as Control if btn_sihat != null else null
	var pen_bar: Control = lap_bar.get_node_or_null("PenandaDurability") as Control if lap_bar != null else null
	var data_bar: Dictionary = pen_bar.get("data") if pen_bar != null and typeof(pen_bar.get("data")) == TYPE_DICTIONARY else {}
	var rect_lap: Rect2 = lap_bar.get_global_rect() if lap_bar != null else Rect2()
	var saiz_btn: Vector2 = btn_sihat.size if btn_sihat != null else Vector2.ZERO
	_semak(btn_rosak == null and btn_sihat != null and pen_bar != null
			and str(data_bar.get("id", "")) == "item_0043"
			and int(data_bar.get("durability", -1)) == 80
			and absf(saiz_btn.x - 38.0) <= 0.5 and absf(saiz_btn.y - 38.0) <= 0.5
			and absf(rect_lap.size.x - 22.0) <= 0.5 and absf(rect_lap.size.y - 22.0) <= 0.5
			and grid_expand.columns == 5,
		"E24: item rosak disorok dari expand; item sihat ada bar durability 22 px dalam petak 38 px, grid 5 lajur kekal")
	if pen_bar != null:
		_semak(pen_bar.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"E24b: bar durability tidak menghalang klik butang petak")
	_semak(_qty("item_0045") == 1 and _qty("drone_ringan") == 1 and _qty("item_0042") == 1,
		"E25: item rosak kekal dalam inventori dengan kuantiti asal (Drill, drone, backpack)")
	_semak(_panel_terbuka() and _slot_terbuka() == "right_hand"
			and str(EquipSenjataRef.item_slot(_pemain, "right_hand")) == "",
		"E25b: panel tangan kanan tiada Drill rosak untuk dipilih/equip")
	_klik(btn_kiri)
	await _tunggu(80)
	var btn_rosak_kiri: Button = _butang_item(panel, "item_0045")
	_semak(_panel_terbuka() and _slot_terbuka() == "left_hand"
			and btn_rosak_kiri == null
			and _butang_item(panel, "item_0043") != null
			and str(EquipSenjataRef.item_slot(_pemain, "left_hand")) == "",
		"E26: panel tangan kiri juga sorok item rosak, item sihat masih muncul")
	_klik(btn_drone)
	await _tunggu(80)
	var btn_drone_rosak: Button = _butang_item(panel, "drone_ringan")
	_semak(_panel_terbuka() and _slot_terbuka() == "drone" and btn_drone_rosak == null
			and str(EquipSenjataRef.item_slot(_pemain, "drone")) == "",
		"E27: panel drone sorok drone rosak")
	_klik(btn_backpack)
	await _tunggu(80)
	var btn_bp_rosak: Button = _butang_item(panel, "item_0042")
	_semak(_panel_terbuka() and _slot_terbuka() == "backpack" and btn_bp_rosak == null
			and _qty("item_0042") == 1
			and str(EquipAuroraRef.item_slot(_pemain, "backpack")) == "",
		"E28: panel backpack sorok backpack rosak, unit kekal dalam inventori")
	await _tutup_panel()

	# --- Tiada regresi HUD kanan/kapal/beg/perabot ---
	await _tutup_panel()
	await _tunggu(40)
	var kolum: VBoxContainer = _hud.get("_kolum") as VBoxContainer
	var senarai_btn: Array = [btn_inv, btn_kanan, btn_kiri, btn_drone, btn_backpack, btn_attachment]
	var susun_ok: bool = kolum != null and kolum.visible
	var btn_atas: Button = _hud.get("_butang") as Button
	var r_atas: Rect2 = btn_atas.get_global_rect() if btn_atas != null else Rect2()
	var sela: float = float(kolum.get_theme_constant("separation")) if kolum != null else 0.0
	for i in senarai_btn.size():
		var b: Button = senarai_btn[i]
		if b == null or not is_instance_valid(b) or not b.is_visible_in_tree():
			susun_ok = false
			continue
		var r: Rect2 = b.get_global_rect()
		if absf(r.get_center().x - r_atas.get_center().x) > 0.6 or absf(r.size.x - 38.0) > 0.6 or absf(r.size.y - 38.0) > 0.6:
			susun_ok = false
		if i > 0 and absf(r.position.y - ((senarai_btn[i - 1] as Button).get_global_rect().end.y + sela)) > 0.6:
			susun_ok = false
	if absf(r_atas.size.x - 46.0) > 0.6 or absf(r_atas.size.y - 46.0) > 0.6:
		susun_ok = false
	if absf(btn_inv.get_global_rect().position.y - (r_atas.end.y + sela)) > 0.6:
		susun_ok = false
	_semak(susun_ok and is_equal_approx(sela, -8.0),
		"E21: slot atas 46x46 kekal, 6 butang bawah 38x38 (visual ikon 22 px) menegak, jarak rapat %.0f px" % sela)

	# Tiada sasaran: slot atas ikon character, slot kedua butang Equipment.
	_semak(btn_atas.visible and _ikon_btn(btn_atas).ends_with("ikon_pemain_biru.png")
			and btn_inv.tooltip_text == "Equipment"
			and _ikon_btn(btn_inv).ends_with("btn_equipment.png"),
		"E21b: tiada sasaran -> slot atas astronaut, slot kedua butang Equipment")

	# Kapal dekat: satu set HUD kekal, slot atas Board, slot kedua Ship Inventory,
	# tiada fade dan panel expand tidak ditutup paksa (butang HUD masih boleh ditekan).
	var SHIP := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
	_storan = preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn").instantiate()
	_storan.global_position = Vector2(5000.0, 5000.0)
	add_child(_storan)
	_kapal = SHIP.instantiate()
	add_child(_kapal)
	await get_tree().process_frame
	_kapal.set_physics_process(false)
	_kapal.set_process(false)
	_kapal.global_position = Vector2(6000.0, 6000.0)
	_kapal.call("_segarkan_butang")
	_klik(btn_kanan)
	await _tunggu(40)
	_kapal.global_position = _pemain.global_position + Vector2(20.0, 0.0)
	_kapal.call("_segarkan_butang")
	_hud.call("_kemas_kini")
	await get_tree().process_frame
	_semak(_panel_terbuka() and kolum != null and kolum.visible
			and is_equal_approx(kolum.modulate.a, 1.0)
			and btn_atas.visible and btn_atas.tooltip_text == "Board"
			and _ikon_btn(btn_atas).ends_with("ikon_kapal_biru.png")
			and btn_inv.visible and btn_inv.tooltip_text == "Ship Inventory"
			and _ikon_btn(btn_inv).ends_with("ship_inventory_icon.svg")
			and btn_kanan.is_visible_in_tree() and btn_attachment.is_visible_in_tree(),
		"E22: kapal dekat -> HUD kekal satu set (Board + Ship Inventory + 5 slot), tiada fade, panel expand tidak ditutup paksa")
	_semak(not (_kapal.get("_kolum_sisi") as CanvasItem).is_visible_in_tree(),
		"E22a: set kapal banyak kekal tersembunyi semasa dekat kapal tanpa memandu")
	await _tutup_panel()
	await _tunggu(40)
	_kapal.global_position = Vector2(6000.0, 6000.0)
	_kapal.call("_segarkan_butang")
	_hud.call("_kemas_kini")
	await get_tree().process_frame
	_semak(kolum != null and kolum.visible and is_equal_approx(kolum.modulate.a, 1.0)
			and btn_atas.visible and btn_atas.tooltip_text == "Character"
			and btn_inv.tooltip_text == "Equipment"
			and btn_kanan.is_visible_in_tree(),
		"E22b: kapal jauh -> slot atas kembali astronaut, equipment kekal, tiada fade")

	# Beg dekat: ikon beg di slot atas HUD, butang beg berasingan tidak bertindih.
	var beg = preload("res://scene/level_3/build_system/beg/BegBarang.gd").spawn(
		self, _pemain.global_position + Vector2(8.0, 0.0),
		[_item("item_0009", "Steel", IKON_STEEL, 1)])
	await _tunggu(80)
	_hud.call("_kemas_kini")
	await _tunggu(40)
	var ikon_beg = beg.get("_butang") if beg != null else null
	_semak(beg != null and btn_atas.visible and btn_atas.tooltip_text == "Open Bag"
			and btn_inv.tooltip_text == "Equipment"
			and ikon_beg is Button and not (ikon_beg as Button).is_visible_in_tree(),
		"E23: beg dekat -> ikon beg di slot atas HUD, butang beg berasingan tersembunyi")
	_semak(absf(btn_atas.get_global_rect().get_center().x - btn_inv.get_global_rect().get_center().x) <= 0.6
			and btn_atas.get_global_rect().position.y <= btn_inv.get_global_rect().position.y + 0.6,
		"E23b: slot atas dan slot kedua kekal dalam satu lajur HUD")
	if beg != null and is_instance_valid(beg):
		if ikon_beg is Button:
			(ikon_beg as Button).visible = true
		beg.queue_free()
	if beg != null and is_instance_valid(beg):
		beg.queue_free()

	# Kapal lombong dekat (SP & MP): input sebenar HUD kanan mesti sampai ke
	# butang expand dan panel kekal terbuka; butang kapal (Ship Inventory/Board)
	# juga masih boleh ditekan.
	await _tutup_panel()
	var saiz_input: Vector2i = get_window().size
	get_window().size = Vector2i(853, 480)
	await _tunggu(120)
	var kapal_lombong: Node2D = preload(
		"res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn").instantiate()
	add_child(kapal_lombong)
	await get_tree().process_frame
	kapal_lombong.set_physics_process(false)
	kapal_lombong.set_process(false)
	kapal_lombong.global_position = _pemain.global_position + Vector2(20.0, 0.0)
	kapal_lombong.call("_segarkan_butang")
	_hud.call("_kemas_kini")
	await _tunggu(80)
	var pusat_kanan: Vector2 = btn_kanan.get_global_rect().get_center()
	var hover_kanan: Control = await _gerak_tetikus(pusat_kanan)
	_semak(hover_kanan == btn_kanan and hover_kanan.mouse_filter == Control.MOUSE_FILTER_STOP,
		"E29: dekat kapal lombong, titik HUD kanan (tangan kanan) boleh dihover dan terima input")
	await _klik_fizikal(btn_kanan)
	await _tunggu(180)
	_semak(_panel_terbuka() and _slot_terbuka() == "right_hand",
		"E30: dekat kapal lombong, klik sebenar butang HUD kanan buka panel expand dan kekal terbuka")
	await _klik_fizikal(btn_kiri)
	await _tunggu(100)
	_semak(_panel_terbuka() and _slot_terbuka() == "left_hand",
		"E30b: dekat kapal lombong, klik sebenar butang tangan kiri tukar panel tanpa tutup")
	await _klik_fizikal(btn_kanan)
	await _tunggu(80)
	await _klik_fizikal(btn_kanan)
	await _tunggu(100)
	_semak(not _panel_terbuka(),
		"E30c: dekat kapal lombong, klik sebenar butang yang sama menutup panel expand")
	# Butang Ship Inventory (slot kedua HUD kapal) masih boleh ditekan.
	var hover_inv: Control = await _gerak_tetikus(btn_inv.get_global_rect().get_center())
	await _klik_fizikal(btn_inv)
	await _tunggu(120)
	var panel_kapal = kapal_lombong.get("_panel_inventori") as Control
	_semak(hover_inv == btn_inv and panel_kapal != null and panel_kapal.visible,
		"E31: dekat kapal lombong, butang Ship Inventory masih boleh ditekan dan buka panel kapal")
	kapal_lombong.call("_tutup_panel_inventori")
	await _tunggu(80)
	# Butang Board (slot atas HUD kapal) masih boleh ditekan dan menaikkan kapal.
	var hover_board: Control = await _gerak_tetikus(btn_atas.get_global_rect().get_center())
	await _klik_fizikal(btn_atas)
	await _tunggu(80)
	_semak(hover_board == btn_atas and bool(kapal_lombong.get("_dipandu")),
		"E32: dekat kapal lombong, butang Board masih boleh ditekan dan menaikkan kapal")
	await _tunggu(360)
	if kapal_lombong != null and is_instance_valid(kapal_lombong):
		kapal_lombong.queue_free()
	await _tunggu(40)
	get_window().size = saiz_input
	await _tunggu(80)

	if _kapal != null and is_instance_valid(_kapal):
		_kapal.queue_free()
	if _storan != null and is_instance_valid(_storan):
		_storan.queue_free()
	_selesai()

func _selesai() -> void:
	NetworkManager.aktif = false
	NetworkManager.is_ready = false
	await get_tree().process_frame
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	get_tree().quit(0 if lulus else 1)
