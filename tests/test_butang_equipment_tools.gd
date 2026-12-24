extends Node2D

## Ujian UI: butang ikon Equipment dan Tools / Weapon dalam panel Character/Player
## Inventory, paparan slot yang menggantikan stat, dan butang anak DroneDeployer.

const INVENTORI_UI := preload("res://scene/Inventory/PlayerInventory.tscn")
const DRONE_DEPLOYER := preload("res://scene/WeaponAttachment/Drone/DroneDeployer.gd")
const IKON_EQUIP := "res://scene/Inventory/btn_equipment.png"
const IKON_TOOLS := "res://scene/Inventory/btn_tools_weapon.png"

class VitalPalsu extends Node:
	var hp: float = 10.0
	var max_hp: float = 10.0

class StatusPalsu extends Node:
	var hunger: float = 100.0
	var thirsty: float = 100.0
	var max_hunger: float = 100.0

var lulus: bool = true
var _ui: Control = null

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _pemain() -> CharacterBody2D:
	var pemain := CharacterBody2D.new()
	pemain.name = "PemainUji"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	add_child(pemain)
	var vital := VitalPalsu.new()
	vital.name = "HealthComponent"
	pemain.add_child(vital)
	var status := StatusPalsu.new()
	status.name = "StatusPemain"
	pemain.add_child(status)
	return pemain

func _item(id: String, nama: String, ikon: Texture2D, kuantiti: int = 1) -> Dictionary:
	return {"id": id, "nama": nama, "ikon": ikon, "ikon_path": "", "scene_path": "", "kuantiti": kuantiti}

func _set_inv(senarai: Array) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)

func _panel() -> Control:
	return _ui.get("_panel") as Control

func _border(btn: Button) -> Color:
	var gaya = btn.get_theme_stylebox("normal")
	return (gaya as StyleBoxFlat).border_color if gaya is StyleBoxFlat else Color.TRANSPARENT

func _kuning(btn: Button) -> bool:
	var c := _border(btn)
	return c.r > 0.9 and c.g > 0.7 and c.b < 0.4

func _geometri(panel: Control) -> Array:
	var hasil: Array = []
	for nama in ["butang_stat", "butang_equipment", "butang_tools_weapon"]:
		var b := panel.get(nama) as Button
		hasil.append(b.get_global_rect() if b != null else Rect2())
	return hasil

func _slot_ganti(panel: Control, id: String) -> Control:
	var d: Dictionary = panel.get("_slot_ganti")
	if not d.has(id):
		return null
	return (d[id] as Dictionary).get("slot") as Control

func _jalan() -> void:
	await _tunggu(60)
	_pemain()
	var ikon := load(IKON_TOOLS) as Texture2D
	_set_inv([
		_item("item_0009", "Steel", ikon, 2),
		_item("item_0008", "Husk Slime", ikon, 1),
		_item("drone_ringan", "Light Drone", ikon, 1),
	])
	_ui = INVENTORI_UI.instantiate()
	add_child(_ui)
	_ui.call("show_inventory")
	await _tunggu(120)
	var panel := _panel()
	_semak(panel != null and panel.visible, "T1: panel Player Inventory terbuka")
	if panel == null:
		print("LULUS=false")
		get_tree().quit(1)
		return

	# --- Butang tile Stat, Equipment dan Tools / Weapon ---
	var btn_stat := panel.get("butang_stat") as Button
	var btn_eq := panel.get("butang_equipment") as Button
	var btn_tw := panel.get("butang_tools_weapon") as Button
	_semak(btn_stat != null and btn_eq != null and btn_tw != null,
		"T2: tiga butang Stat, Equipment dan Tools / Weapon wujud")
	if btn_stat == null or btn_eq == null or btn_tw == null:
		print("LULUS=false")
		get_tree().quit(1)
		return
	_semak(panel.find_child("ButangStatLabel", true, false) == null
		and panel.find_child("ButangEquipmentLabel", true, false) == null
		and panel.find_child("ButangToolsWeaponLabel", true, false) == null
		and btn_stat.text == "" and btn_eq.text == "" and btn_tw.text == ""
		and btn_stat.tooltip_text == "Stat" and btn_eq.tooltip_text == "Equipment"
		and btn_tw.tooltip_text == "Tools / Weapon",
		"T3: tiada label bawah tile; nama kekal sebagai tooltip sahaja")
	var r_stat0: Rect2 = btn_stat.get_global_rect()
	var r_eq0: Rect2 = btn_eq.get_global_rect()
	var r_tw0: Rect2 = btn_tw.get_global_rect()
	_semak(r_stat0.size.is_equal_approx(Vector2(30.0, 30.0))
		and r_eq0.size.is_equal_approx(Vector2(30.0, 30.0))
		and r_tw0.size.is_equal_approx(Vector2(30.0, 30.0)),
		"T3b: tiga tile saiz tetap sama 30x30 (%s, %s, %s)" % [
			str(r_stat0.size), str(r_eq0.size), str(r_tw0.size)])
	var pr_panel0: Rect2 = panel.get_global_rect()
	_semak(pr_panel0.size.is_equal_approx(Vector2(264.0, 472.0)),
		"T3d: panel kekal 264x472 (%s)" % str(pr_panel0.size))
	var jarak1: float = r_eq0.position.x - r_stat0.end.x
	var jarak2: float = r_tw0.position.x - r_eq0.end.x
	_semak(absf(jarak1 - 4.0) <= 0.5 and absf(jarak2 - 4.0) <= 0.5
		and jarak1 > 0.0 and jarak2 > 0.0,
		"T3c: tiga tile rapat dan tidak bertindih (jurang %.1f, %.1f px)" % [jarak1, jarak2])
	_semak(btn_eq.icon != null and btn_tw.icon != null
		and btn_eq.icon.resource_path == IKON_EQUIP
		and btn_tw.icon.resource_path == IKON_TOOLS
		and btn_stat.get_theme_constant("icon_max_width") == 22
		and btn_eq.get_theme_constant("icon_max_width") == 22
		and btn_tw.get_theme_constant("icon_max_width") == 22,
		"T4: ikon PNG asal digunakan pada saiz tetap 22 px")
	_semak(absf(r_eq0.position.y - r_tw0.position.y) <= 0.5
		and r_eq0.end.x <= r_tw0.position.x - 0.5
		and r_stat0.end.x <= r_eq0.position.x - 0.5,
		"T5: tiga butang sebelah menyebelah pada baris sama")
	_semak(_kuning(btn_stat) and not _kuning(btn_eq) and not _kuning(btn_tw),
		"T5b: paparan Stat aktif dapat border kuning; lain kekal cyan")
	var geo0: Array = _geometri(panel)
	var base := panel.find_child("BaseState", true, false) as Control
	var stat := panel.find_child("RuangStatPemain", true, false) as Control
	var tajuk := panel.find_child("TajukInventory", true, false) as Control
	_semak(base != null and stat != null and tajuk != null,
		"T6: avatar, stat dan tajuk INVENTORY wujud dalam paparan Inventory")
	if base != null and stat != null and tajuk != null:
		var r_hdr: Rect2 = base.get_global_rect().merge(stat.get_global_rect())
		var r_tw2: Rect2 = btn_tw.get_global_rect()
		_semak(r_eq0.position.y >= r_hdr.end.y - 0.5 and r_eq0.end.y <= tajuk.get_global_rect().position.y + 0.5
			and r_tw2.position.y >= r_hdr.end.y - 0.5,
			"T7: butang berada di bawah avatar/stat dan di atas heading INVENTORY")
		var pr_panel: Rect2 = panel.get_global_rect()
		var lebar_avatar: float = base.get_global_rect().size.x
		_semak(r_eq0.position.x <= pr_panel.position.x + lebar_avatar + 0.5
			and r_eq0.position.x <= r_tw2.position.x - 0.5 and absf(r_eq0.position.y - r_tw2.position.y) <= 0.5,
			"T7b: dua butang sebelah menyebelah di bawah avatar sebelah kiri")

	# Press Equipment -> paparan Equipment dengan 4 slot menggantikan stat.
	btn_eq.pressed.emit()
	await _tunggu(160)
	panel = _panel()
	_semak(panel != null and str(panel.get("mod_sumber")) == "pemain_equipment",
		"T8: Equipment membuka paparan Player Inventory mod Equipment")
	if panel != null:
		_semak(_geometri(panel) == geo0, "T8b: saiz dan kedudukan tiga butang kekal selepas tukar ke Equipment")
		_semak(_kuning(panel.get("butang_equipment") as Button)
			and not _kuning(panel.get("butang_stat") as Button)
			and not _kuning(panel.get("butang_tools_weapon") as Button),
			"T8c: border kuning berpindah ke Equipment")
		_semak(panel.find_child("RuangStatPemain", true, false) == null,
			"T9: bahagian stat diganti (tiada RuangStatPemain)")
		var ids := ["body", "head", "leg", "hand"]
		var ada := true
		for id in ids:
			var s := _slot_ganti(panel, id)
			var lbl := s.find_child("LabelSlot", true, false) as Label if s != null else null
			if s == null or s.find_child("RuangIkonSlot", true, false) == null or lbl == null or lbl.text != id.capitalize():
				ada = false
		_semak(ada, "T10: 4 slot Equipment (Body, Head, Leg, Hand) ada dalam ruang stat")
		_semak(panel.find_child("grid_beg", true, false) == null and panel.get("grid_beg") != null,
			"T11: grid inventory kekal")

	# Press Tools / Weapon dari panel Equipment -> paparan Tools / Weapon.
	var btn_tw2 := panel.get("butang_tools_weapon") as Button
	_semak(btn_tw2 != null, "T12: butang Tools / Weapon masih ada pada paparan Equipment")
	if btn_tw2 != null:
		btn_tw2.pressed.emit()
		await _tunggu(160)
		panel = _panel()
		_semak(panel != null and str(panel.get("mod_sumber")) == "pemain_tools_weapon",
			"T13: Tools / Weapon membuka paparan Player Inventory mod Tools / Weapon")
		if panel != null:
			var ts := _slot_ganti(panel, "tool")
			var ws := _slot_ganti(panel, "weapon")
			_semak(ts != null and ws != null and panel.find_child("RuangStatPemain", true, false) == null,
				"T14: slot Tool dan Weapon menggantikan stat")
			# Pilih item dalam beg untuk slot Tool / Weapon (double-tap = pilih).
			var sel = panel.get("_slot_tap_terakhir")
			panel.call("_pilih_untuk_slot_tool_weapon", {"id": "item_0009", "nama": "Steel"})
			await _tunggu(120)
			var tool_id := str(panel.call("id_slot_tool_weapon", "tool"))
			var weapon_id := str(panel.call("id_slot_tool_weapon", "weapon"))
			_semak(tool_id == "item_0009" or weapon_id == "item_0009",
				"T15: item beg dipilih untuk slot Tool / Weapon")
			panel.call("_pilih_untuk_slot_tool_weapon", {"id": "drone_ringan", "nama": "Light Drone"})
			await _tunggu(120)
			_semak(str(panel.call("id_slot_tool_weapon", "weapon")) == "drone_ringan"
				or str(panel.call("id_slot_tool_weapon", "tool")) == "drone_ringan",
				"T16: drone boleh dipilih untuk slot Tools / Weapon")
			# Kosongkan pilihan supaya bahagian DroneDeployer bermula bersih.
			panel.call("_set_pilihan_tool_weapon", "tool", "")
			panel.call("_set_pilihan_tool_weapon", "weapon", "")
			# Kembali Inventory -> stat kembali.
			_ui.call("show_inventory")
			await _tunggu(160)
			panel = _panel()
			_semak(panel != null and str(panel.get("mod_sumber")) == "pemain"
				and panel.find_child("RuangStatPemain", true, false) != null,
				"T17: Inventory membuka semula paparan stat asal")
			if panel != null:
				_semak(_geometri(panel) == geo0 and _kuning(panel.get("butang_stat") as Button)
					and not _kuning(panel.get("butang_equipment") as Button)
					and not _kuning(panel.get("butang_tools_weapon") as Button),
					"T17b: saiz kekal dan border kuning kembali ke Stat")
			# Tukar paparan berulang kali: saiz dan kedudukan kekal sama.
			var geo_kitar: Array = geo0
			var kitar_ok := true
			for i in 2:
				for mod in ["pemain_equipment", "pemain_tools_weapon", "pemain"]:
					_ui.call("buka_paparan", mod)
					await _tunggu(80)
					var p_k := _panel()
					if p_k == null or _geometri(p_k) != geo0:
						kitar_ok = false
			_semak(kitar_ok, "T17c: tukar paparan berulang kali tidak ubah saiz/kedudukan butang")
			panel = _panel()
			# Butang Close menutup HUD.
			var close_btn := panel.find_child("CloseButton", true, false) as Button if panel != null else null
			if close_btn != null:
				close_btn.pressed.emit()
				await _tunggu(80)
				_semak(not _ui.visible, "T18: Close menutup paparan Player")
			# Buka semula panel: saiz dan border aktif kekal.
			_ui.call("show_inventory")
			await _tunggu(160)
			var panel_buka := _panel()
			_semak(panel_buka != null and _geometri(panel_buka) == geo0
				and _kuning(panel_buka.get("butang_stat") as Button),
				"T18b: buka semula panel kekal saiz dan border kuning Stat")

	# --- DroneDeployer: tool/weapon terpilih keluar sebagai child button ---
	var deployer := DRONE_DEPLOYER.new()
	deployer.name = "WeaponAttachment"
	deployer.spawn_icon = ikon
	deployer.drone_scenes = [load("res://scene/WeaponAttachment/Drone/DroneRingan.tscn") as PackedScene]
	deployer.drone_names = ["Light Drone"]
	deployer.drone_item_ids = ["drone_ringan"]
	var lapis := CanvasLayer.new()
	lapis.name = "LapisanDron"
	add_child(lapis)
	lapis.add_child(deployer)
	await _tunggu(120)
	_ui.call("buka_paparan", "pemain_tools_weapon")
	await _tunggu(120)
	panel = _panel()
	panel.call("_pilih_untuk_slot_tool_weapon", {"id": "item_0009", "nama": "Steel"})
	await _tunggu(80)
	deployer.call("_isi_butang_jenis")
	await _tunggu(80)
	var baris: Node = deployer.get("_baris_tool_weapon")
	var anak: Array = []
	if baris != null:
		for c in baris.get_children():
			if c is Button and c.has_meta("jenis_slot"):
				anak.append(c)
	_semak(anak.size() >= 1 and (baris as Control).visible,
		"T19: DroneDeployer bina child button untuk Tool / Weapon terpilih (%d)" % anak.size())
	var b_anak: Button = anak[0] as Button if anak.size() > 0 else null
	if b_anak != null:
		_semak(b_anak.icon != null and b_anak.tooltip_text != "",
			"T19b: child button ada ikon dan label item")
		b_anak.button_pressed = true
		await _tunggu(40)
		_semak(str(deployer.get("_jenis_tool_weapon")) == str(b_anak.get_meta("jenis_slot", "")),
			"T20: butang anak boleh dipilih oleh pemain")
		# Kosongkan slot -> child button hilang.
		panel.call("_pilih_untuk_slot_tool_weapon", {"id": "item_0009", "nama": "Steel"})
		await _tunggu(80)
		_semak(not (baris as Control).visible,
			"T21: child button hilang bila slot Tool / Weapon dikosongkan")

	print("LULUS=" + str(lulus).to_lower())
	get_tree().quit(0 if lulus else 1)
