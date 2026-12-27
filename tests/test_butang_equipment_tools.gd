extends Node2D

## Ujian UI: butang ikon Equipment dan Tools / Weapon dalam panel Character/Player
## Inventory, paparan slot yang menggantikan stat, dan butang anak DroneDeployer.

const INVENTORI_UI := preload("res://scene/Inventory/PlayerInventory.tscn")
const DRONE_DEPLOYER := preload("res://scene/WeaponAttachment/Drone/DroneDeployer.gd")
const IKON_EQUIP := "res://scene/Inventory/btn_equipment.png"
const IKON_TOOLS := "res://scene/Inventory/btn_tools_weapon.png"
const IKON_DRONE := "res://scene/WeaponAttachment/Drone/Image_836.png"
const IKON_LALAI := "res://scene/ui/ikon/butang_drone.png"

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

func _label_slot(slot: Control) -> Label:
	if slot == null or not is_instance_valid(slot):
		return null
	var lbl = slot.get_meta("label_slot", null)
	if lbl is Label:
		return lbl as Label
	return null

func _jalan() -> void:
	await _tunggu(60)
	_pemain()
	var ikon := load(IKON_TOOLS) as Texture2D
	_set_inv([
		_item("item_0009", "Steel", ikon, 2),
		_item("item_0008", "Husk Slime", ikon, 1),
		_item("drone_ringan", "Mk I Combat Drone", load(IKON_DRONE) as Texture2D, 1),
		_item("item_0045", "Drill", ikon, 1),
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
		var ids := ["body", "head", "leg", "hand", "backpack"]
		var ada := true
		var label_luar := true
		for id in ids:
			var s := _slot_ganti(panel, id)
			var lbl := _label_slot(s)
			var ruang := s.find_child("RuangIkonSlot", true, false) as Control if s != null else null
			if s == null or ruang == null or lbl == null or lbl.text != id.capitalize():
				ada = false
				continue
			var lr: Rect2 = lbl.get_global_rect()
			var sr: Rect2 = s.get_global_rect()
			var rr: Rect2 = ruang.get_global_rect()
			if lr.end.y > sr.position.y + 0.5 or lr.intersects(sr) or lr.intersects(rr):
				label_luar = false
		_semak(ada, "T10: 5 slot Equipment (Body, Head, Leg, Hand, Backpack) ada dalam ruang stat")
		_semak(label_luar, "T10b: label Equipment berada di luar atas kotak, tidak bertindih kotak atau ikon")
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
			var ls := _slot_ganti(panel, "left_hand")
			var rs := _slot_ganti(panel, "right_hand")
			var ds := _slot_ganti(panel, "drone")
			var us := _slot_ganti(panel, "utility")
			var lbl_l := _label_slot(ls)
			var lbl_r := _label_slot(rs)
			var lbl_d := _label_slot(ds)
			var lbl_u := _label_slot(us)
			var ikon_u := us.find_child("IkonUtility", true, false) as TextureRect if us != null else null
			_semak(ls != null and rs != null and ds != null and us != null
					and lbl_l != null and lbl_l.text == "Left Hand" and lbl_l.visible
					and lbl_r != null and lbl_r.text == "Right Hand" and lbl_r.visible
					and lbl_d != null and lbl_d.text == "Drone" and lbl_d.visible
					and lbl_u != null and lbl_u.text == "Utility" and lbl_u.visible
					and ikon_u != null and ikon_u.texture != null
					and ikon_u.texture.resource_path == "res://scene/ui/ikon/butang_utility.png"
					and panel.find_child("RuangStatPemain", true, false) == null,
				"T14: slot Left Hand, Right Hand, Drone dan Utility (ikon tambah) menggantikan stat")
			var label_luar_tw := true
			for s in [ls, rs, ds, us]:
				if s == null:
					label_luar_tw = false
					continue
				var lbl := _label_slot(s)
				var ruang := s.find_child("RuangIkonSlot", true, false) as Control
				var lr: Rect2 = lbl.get_global_rect() if lbl != null else Rect2()
				var sr: Rect2 = s.get_global_rect()
				var rr: Rect2 = ruang.get_global_rect() if ruang != null else Rect2()
				if lbl == null or lr.end.y > sr.position.y + 0.5 or lr.intersects(sr) or lr.intersects(rr):
					label_luar_tw = false
			_semak(label_luar_tw,
				"T14b: label Tools / Weapon di luar atas kotak, tidak bertindih kotak atau ikon")
			# Pilih Dril dalam beg: auto masuk Right Hand dahulu.
			panel.call("_pilih_untuk_slot_tool_weapon", {"id": "item_0045", "nama": "Drill"})
			await _tunggu(120)
			var tool_id := str(panel.call("id_slot_tool_weapon", "right_hand"))
			var left_id := str(panel.call("id_slot_tool_weapon", "left_hand"))
			_semak(tool_id == "item_0045" and left_id == "",
				"T15: tool beg auto masuk Right Hand dahulu")
			# Label slot berisi disembunyikan; ikon pula mengisi slot.
			var rs2 := _slot_ganti(panel, "right_hand")
			var lbl_r2 := _label_slot(rs2)
			var ruang_r := rs2.find_child("RuangIkonSlot", true, false) as Control
			var ikon_r := ruang_r.get_child(0) as TextureRect if ruang_r != null and ruang_r.get_child_count() > 0 else null
			_semak(lbl_r2 != null and not lbl_r2.visible and ikon_r != null
					and ikon_r.get_global_rect().size.x >= ruang_r.get_global_rect().size.x - 2.5,
				"T15b: label slot berisi hide dan ikon mengisi slot penuh")
			panel.call("_pilih_untuk_slot_tool_weapon", {"id": "drone_ringan", "nama": "Mk I Combat Drone"})
			await _tunggu(120)
			_semak(str(panel.call("id_slot_tool_weapon", "drone")) == "drone_ringan"
					and str(panel.call("id_slot_tool_weapon", "right_hand")) == "item_0045",
				"T16: drone masuk slot Drone, tool kekal di Right Hand")
			# Kosongkan pilihan supaya bahagian DroneDeployer bermula bersih.
			panel.call("_set_pilihan_tool_weapon", "right_hand", "")
			panel.call("_set_pilihan_tool_weapon", "left_hand", "")
			panel.call("_set_pilihan_tool_weapon", "drone", "")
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

	# --- DroneDeployer: satu ikon utama, tiada ikon tambahan di sebelah ---
	var deployer := DRONE_DEPLOYER.new()
	deployer.name = "WeaponAttachment"
	deployer.drone_scenes = [load("res://scene/WeaponAttachment/Drone/DroneRingan.tscn") as PackedScene]
	deployer.drone_names = ["Mk I Combat Drone"]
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
	await _tunggu(120)
	_semak(deployer.find_child("ButangToolWeaponAnak", true, false) == null
			and deployer.get_child_count() == 0,
		"T19: tiada ikon atau butang tambahan di sebelah Weapon Attachment")
	_semak(deployer.icon != null and deployer.icon.resource_path == IKON_LALAI,
		"T19b: slot Weapon kosong guna ikon lalai butang_drone.png")
	panel.call("_pilih_untuk_slot_tool_weapon", {
		"id": "drone_ringan", "nama": "Mk I Combat Drone",
		"ikon": load(IKON_DRONE) as Texture2D, "ikon_path": IKON_DRONE,
		"scene_path": "", "kuantiti": 1,
	})
	await _tunggu(120)
	_semak(deployer.icon != null and deployer.icon.resource_path == IKON_DRONE,
		"T20: equip drone tukar ikon butang utama kepada ikon drone")
	deployer.pressed.emit()
	await _tunggu(120)
	var ikon_nyala: Texture2D = deployer.icon
	_semak(int(deployer.active_index) == 0 and deployer.active_drone != null
			and is_instance_valid(deployer.active_drone)
			and ikon_nyala != null and ikon_nyala != load(IKON_DRONE),
		"T20b: tekan ikon aktifkan drone dan ikon menyala")
	deployer.pressed.emit()
	await _tunggu(100)
	_semak(int(deployer.active_index) == -1
			and deployer.icon != null and deployer.icon.resource_path == IKON_DRONE,
		"T21: tekan sekali lagi matikan drone dan nyala hilang")

	print("LULUS=" + str(lulus).to_lower())
	get_tree().quit(0 if lulus else 1)
