extends Node2D

## Ujian regresi item berbilang salinan id sama (SP & MP):
## - Expand tunjuk SATU ikon per jenis: salinan equipped tepat (uid) diutamakan,
##   salinan lain jenis sama tidak disenaraikan.
## - Tukar jenis (Pickaxe/Drill) tunjuk salinan equipped/dipilih yang betul.
## - Auto-slot salinan durability tertinggi bila equipped rosak; yang rosak
##   kekal dalam beg dengan overlay.
## - Panel Repair sertakan item equipped + label (equipped), tanpa duplicate;
##   repair pulihkan salinan betul ikut uid dan segarkan UI slot/expand.
## - Scrap hanya item dalam beg, bukan item equipped.
## - Server MP guna logik auto-slot/repair/scrap yang sama.

const IKON := preload("res://scene/ui/IkonInteraksi.gd")
const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const FABRICATOR := preload("res://scene/level_3/build_system/fabricator/Fabricator_Actual.tscn")
const SHIP_SCENE := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const DurRef := preload("res://scene/Item/Durability.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")

const ID_DRILL := "item_0045"
const ID_PICK := "item_0044"
const ID_GUN := "item_0043"
const ID_DRONE := "drone_ringan"
const ID_BACKPACK := "item_0042"

class WsPalsu extends RefCounted:
	var mesej: Array = []
	func get_ready_state() -> int:
		return WebSocketPeer.STATE_OPEN
	func send_text(teks: String) -> int:
		var data = JSON.parse_string(teks)
		if typeof(data) == TYPE_DICTIONARY:
			mesej.append(data)
		return OK

var lulus: bool = true
var _pemain: Node2D = null
var _hud = null
var _panel_tw: Control = null
var _panel_eq: Control = null
var _panel_info: Control = null
var _fab: Node2D = null

func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	SaveManager.sesi_mp = false
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _item(id: String, nama: String, dura: int, uid: String = "") -> Dictionary:
	var d: Dictionary = {
		"id": id, "nama": nama, "ikon": null, "ikon_path": "", "scene_path": "",
		"kuantiti": 1,
	}
	if DurRef.ada(id):
		d["durability"] = dura
	if uid != "":
		d["uid"] = uid
	return d

func _inv() -> Node:
	return get_node_or_null("/root/InventoryManager")

func _senarai_inv() -> Array:
	var inv := _inv()
	return inv.get("senarai_barang") as Array if inv != null else []

func _set_inv(senarai: Array) -> void:
	var inv := _inv()
	if inv == null:
		return
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)
	inv.inventory_dikemaskini.emit()

func _tambah_inv(entri: Array) -> void:
	var inv := _inv()
	if inv == null:
		return
	inv.set("_memulihkan", true)
	for e in entri:
		(inv.get("senarai_barang") as Array).append((e as Dictionary).duplicate(true))
	inv.set("_memulihkan", false)
	inv.inventory_dikemaskini.emit()

func _entri_uid(uid_item: String) -> Dictionary:
	for e in _senarai_inv():
		if typeof(e) == TYPE_DICTIONARY and DurRef.uid(e) == uid_item:
			return e
	return {}

func _bil_id_beg(id_item: String) -> int:
	var n := 0
	for e in _senarai_inv():
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item and int(e.get("kuantiti", 0)) > 0:
			n += 1
	return n

func _bar_data(butang: Button) -> Dictionary:
	if butang == null or not is_instance_valid(butang):
		return {}
	var lap: Control = butang.get_node_or_null("LapisanDurability") as Control
	if lap == null:
		return {}
	var pen: Control = lap.get_node_or_null("PenandaDurability") as Control
	if pen == null or typeof(pen.get("data")) != TYPE_DICTIONARY:
		return {}
	return pen.get("data")

func _grid_expand() -> GridContainer:
	return _hud.get("_grid_expand") as GridContainer if _hud != null else null

func _butang_expand(id_item: String) -> Button:
	var grid := _grid_expand()
	if grid == null:
		return null
	return grid.find_child("Item_%s" % id_item, true, false) as Button

func _bil_butang_expand(id_item: String) -> int:
	var grid := _grid_expand()
	if grid == null:
		return 0
	return grid.find_children("Item_%s" % id_item, "Button", true, false).size()

func _panel_expand() -> Control:
	return _hud.get("_panel_expand") as Control if _hud != null else null

func _buka_slot(slot: String) -> void:
	var btn: Button = null
	match slot:
		"right_hand": btn = _hud.get("_butang_tangan_kanan") as Button
		"left_hand": btn = _hud.get("_butang_tangan_kiri") as Button
		"drone": btn = _hud.get("_butang_drone") as Button
		"backpack": btn = _hud.get("_butang_backpack") as Button
	if _panel_expand() != null and _panel_expand().visible:
		_hud.call("_tutup_expand")
		await get_tree().process_frame
	if btn != null:
		btn.pressed.emit()
	await _tunggu(90)

func _tutup_hud() -> void:
	if _panel_expand() != null and _panel_expand().visible:
		_hud.call("_tutup_expand")
		await get_tree().process_frame

func _cari_penanda_data(nod: Node, uid_item: String, dura: int) -> Control:
	if nod == null:
		return null
	if nod is Control and str(nod.name) == "PenandaDurability":
		var d = nod.get("data")
		if typeof(d) == TYPE_DICTIONARY and DurRef.uid(d) == uid_item and DurRef.nilai(d) == dura:
			return nod as Control
	for c in nod.get_children():
		var hasil: Control = _cari_penanda_data(c, uid_item, dura)
		if hasil != null:
			return hasil
	return null

func _buat_pemain(nama: String) -> Node2D:
	var p := CharacterBody2D.new()
	p.name = nama
	p.add_to_group("Player")
	p.set_meta("local", true)
	p.set_meta("equip_dipindah", true)
	var sprite := Node2D.new()
	sprite.name = "SpriteAngkasa"
	p.add_child(sprite)
	add_child(p)
	p.set_physics_process(false)
	p.set_process(false)
	return p

func _tambah_bahan_repair(fab: Node, id_item: String, dura: int) -> void:
	var resipi: Dictionary = DurRef.cari_resipi(fab.call("_resipi_dur"), id_item)
	if resipi.is_empty():
		return
	for b in DurRef.kos_repair(resipi, dura):
		if typeof(b) != TYPE_DICTIONARY:
			continue
		_tambah_inv([{
			"id": str(b.get("id", "")), "nama": str(b.get("nama", "Item")),
			"ikon": b.get("ikon", null), "ikon_path": "", "scene_path": "",
			"kuantiti": int(b.get("kuantiti", 1)) + 30,
		}])

func _senarai_dur_cari(senarai: Array, sumber: String, slot: String) -> Dictionary:
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("sumber", "")) == sumber \
				and str(e.get("slot", "")) == slot:
			return e
	return {}

func _mesej_terakhir(ws, kunci: String, nilai: String) -> Dictionary:
	for i in range(ws.mesej.size() - 1, -1, -1):
		var m = ws.mesej[i]
		if typeof(m) != TYPE_DICTIONARY:
			continue
		if str(m.get(kunci, "")) == nilai:
			return m
	return {}

func _bil_mesej(ws, kunci: String, nilai: String) -> int:
	var n := 0
	for m in ws.mesej:
		if typeof(m) == TYPE_DICTIONARY and str(m.get(kunci, "")) == nilai:
			n += 1
	return n

func _jalan() -> void:
	await get_tree().process_frame
	_pemain = _buat_pemain("PemainMultiSalinan")
	await get_tree().process_frame
	_hud = IKON.new()
	_hud.name = "IkonInteraksi"
	add_child(_hud)
	await _tunggu(80)
	_panel_tw = SHIP_PANEL.new()
	add_child(_panel_tw)
	_panel_tw.sediakan(null, "pemain_tools_weapon")
	_panel_eq = SHIP_PANEL.new()
	add_child(_panel_eq)
	_panel_eq.sediakan(null, "pemain_equipment")
	_panel_info = SHIP_PANEL.new()
	add_child(_panel_info)
	_panel_info.sediakan(null, "pemain")
	_fab = FABRICATOR.instantiate()
	add_child(_fab)
	await _tunggu(120)
	await _uji_sp()
	await _uji_mp()
	if _fab != null and is_instance_valid(_fab):
		_fab.queue_free()
	print("HASIL MULTI SALINAN EXPAND/REPAIR: " + ("LULUS" if lulus else "GAGAL"))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)

# ==========================================================
# SP
# ==========================================================
func _uji_sp() -> void:
	EquipAuroraRef.set_slot_items(_pemain, {})
	EquipSenjataRef.set_slot_items(_pemain, {})
	_set_inv([
		_item(ID_DRILL, "Drill", 40, "d1"), _item(ID_DRILL, "Drill", 25, "d2"),
		_item(ID_DRILL, "Drill", 95, "d3"), _item(ID_DRILL, "Drill", 70, "d4"),
		_item(ID_DRILL, "Drill", 85, "d5"), _item(ID_DRILL, "Drill", 60, "d6"),
		_item(ID_DRILL, "Drill", 55, "d7"), _item(ID_DRILL, "Drill", 0, "d8"),
	])
	await _tunggu(40)
	_panel_tw.call("_muat_pilihan_weapon")
	_panel_tw.call("_pasang_tool_weapon", _entri_uid("d1"), "right_hand")
	await _tunggu(60)
	await _buka_slot("right_hand")
	var senarai: Array = _hud.call("_senarai_item_untuk_slot", "right_hand") as Array
	var btn_d: Button = _butang_expand(ID_DRILL)
	var bar_d: Dictionary = _bar_data(btn_d)
	_semak(senarai.size() == 1 and DurRef.uid(senarai[0]) == "d1"
			and DurRef.nilai(senarai[0]) == 40 and _bil_butang_expand(ID_DRILL) == 1
			and btn_d != null and DurRef.uid(bar_d) == "d1" and DurRef.nilai(bar_d) == 40,
		"X1: 8 drill + equip d1 -> expand tunjuk SATU ikon salinan equipped d1 (40) sahaja")
	_tutup_hud()
	_hud.call("_kemas_kini_slot", _pemain)
	var bar_kanan: Dictionary = _bar_data(_hud.get("_butang_tangan_kanan") as Button)
	_semak(DurRef.uid(bar_kanan) == "d1" and DurRef.nilai(bar_kanan) == 40,
		"X2: bar durability ikon slot HUD ikut salinan equipped d1 (40)")

	# Tukar jenis Pickaxe <-> Drill: setiap jenis tunjuk salinan tepat yang dipakai.
	_tambah_inv([
		_item(ID_PICK, "Pickaxe", 30, "k1"), _item(ID_PICK, "Pickaxe", 90, "k2"),
	])
	await _tunggu(40)
	_panel_tw.call("_muat_pilihan_weapon")
	_panel_tw.call("_pasang_tool_weapon", _entri_uid("k1"), "right_hand")
	await _tunggu(60)
	await _buka_slot("right_hand")
	senarai = _hud.call("_senarai_item_untuk_slot", "right_hand") as Array
	var p_pick: Dictionary = {}
	var p_drill: Dictionary = {}
	for e in senarai:
		if str(e.get("id", "")) == ID_PICK:
			p_pick = e
		elif str(e.get("id", "")) == ID_DRILL:
			p_drill = e
	_semak(senarai.size() == 2 and DurRef.uid(p_pick) == "k1" and DurRef.nilai(p_pick) == 30
			and DurRef.uid(p_drill) == "d3" and DurRef.nilai(p_drill) == 95
			and _bil_butang_expand(ID_PICK) == 1 and _bil_butang_expand(ID_DRILL) == 1,
		"X3: slot pegang Pickaxe k1 -> expand tunjuk Pickaxe k1 equipped + satu Drill terbaik d3")
	var btn_drill_now: Button = _butang_expand(ID_DRILL)
	if btn_drill_now != null:
		btn_drill_now.pressed.emit()
	await _tunggu(100)
	_semak(EquipSenjataRef.item_slot(_pemain, "right_hand") == ID_DRILL
			and EquipSenjataRef.uid_slot(_pemain, "right_hand") == "d3"
			and DurRef.nilai(EquipSenjataRef.data_slot(_pemain, "right_hand")) == 95
			and DurRef.uid(_entri_uid("k1")) == "k1",
		"X4: tekan Drill d3 -> tukar slot kepada Drill d3 (95), Pickaxe k1 balik beg")
	_semak(_bil_id_beg(ID_DRILL) == 7 and _bil_id_beg(ID_PICK) == 2,
		"X5: beg kekal 7 salinan Drill lain + 2 Pickaxe (tiada pendua hilang)")
	await _buka_slot("right_hand")
	senarai = _hud.call("_senarai_item_untuk_slot", "right_hand") as Array
	p_pick = {}
	p_drill = {}
	for e in senarai:
		if str(e.get("id", "")) == ID_PICK:
			p_pick = e
		elif str(e.get("id", "")) == ID_DRILL:
			p_drill = e
	_semak(senarai.size() == 2 and DurRef.uid(p_drill) == "d3" and DurRef.nilai(p_drill) == 95
			and DurRef.uid(p_pick) == "k2" and DurRef.nilai(p_pick) == 90
			and _bil_butang_expand(ID_DRILL) == 1 and _bil_butang_expand(ID_PICK) == 1,
		"X6: selepas tukar ke Drill -> expand tunjuk Drill d3 equipped + Pickaxe terbaik k2 (90)")
	_tutup_hud()

	# Auto-slot Drill: salinan equipped rosak -> salinan durability tertinggi masuk slot.
	EquipSenjataRef.set_slot_items(_pemain, {})
	EquipAuroraRef.set_slot_items(_pemain, {})
	_set_inv([
		_item(ID_DRILL, "Drill", 1, "e_low"),
		_item(ID_DRILL, "Drill", 45, "e_a"),
		_item(ID_DRILL, "Drill", 88, "e_high"),
		_item(ID_DRILL, "Drill", 63, "e_b"),
		_item(ID_DRILL, "Drill", 0, "e_broken_bag"),
	])
	await _tunggu(40)
	_panel_tw.call("_muat_pilihan_weapon")
	_panel_tw.call("_pasang_tool_weapon", _entri_uid("e_low"), "right_hand")
	await _tunggu(60)
	var dur_baru: int = DurRef.kurangkan_alat(_pemain, "right_hand", 1)
	await _tunggu(80)
	var d_eq_slot: Dictionary = EquipSenjataRef.data_slot(_pemain, "right_hand")
	_semak(dur_baru == 0 and EquipSenjataRef.item_slot(_pemain, "right_hand") == ID_DRILL
			and EquipSenjataRef.uid_slot(_pemain, "right_hand") == "e_high"
			and DurRef.nilai(d_eq_slot) == 88,
		"X7: Drill equipped rosak 0 -> auto-slot Drill durability tertinggi e_high (88)")
	_semak(not _entri_uid("e_low").is_empty() and DurRef.nilai(_entri_uid("e_low")) == 0
			and _entri_uid("e_high").is_empty()
			and DurRef.uid(_entri_uid("e_a")) == "e_a" and DurRef.nilai(_entri_uid("e_a")) == 45
			and DurRef.uid(_entri_uid("e_b")) == "e_b" and DurRef.nilai(_entri_uid("e_b")) == 63
			and DurRef.uid(_entri_uid("e_broken_bag")) == "e_broken_bag",
		"X8: salinan rosak e_low (0) kekal dalam beg; salinan lain tidak terusik")
	_panel_info.call("segarkan")
	await _tunggu(60)
	var pen_rosak: Control = _cari_penanda_data(_panel_info.get("grid_beg"), "e_low", 0)
	_semak(pen_rosak != null,
		"X9: salinan rosak e_low dalam beg ada PenandaDurability overlay 0 (kekal, bukan hilang)")
	_hud.call("_kemas_kini_slot", _pemain)
	bar_kanan = _bar_data(_hud.get("_butang_tangan_kanan") as Button)
	await _buka_slot("right_hand")
	senarai = _hud.call("_senarai_item_untuk_slot", "right_hand") as Array
	bar_d = _bar_data(_butang_expand(ID_DRILL))
	_semak(DurRef.uid(bar_kanan) == "e_high" and DurRef.nilai(bar_kanan) == 88
			and senarai.size() == 1 and DurRef.uid(senarai[0]) == "e_high"
			and DurRef.nilai(senarai[0]) == 88 and _bil_butang_expand(ID_DRILL) == 1
			and DurRef.uid(bar_d) == "e_high" and DurRef.nilai(bar_d) == 88,
		"X10: HUD slot dan expand ikut salinan auto-slot e_high (88), satu ikon sahaja")
	_tutup_hud()

	# Auto-slot Backpack + Drone.
	EquipSenjataRef.set_slot_items(_pemain, {})
	EquipAuroraRef.set_slot_items(_pemain, {})
	_set_inv([
		_item(ID_BACKPACK, "Basic EVA Jetpack", 1, "bp_low"),
		_item(ID_BACKPACK, "Basic EVA Jetpack", 55, "bp_mid"),
		_item(ID_BACKPACK, "Basic EVA Jetpack", 82, "bp_high"),
	])
	await _tunggu(40)
	_panel_eq.call("_pasang_aurora", _entri_uid("bp_low"))
	await _tunggu(60)
	var sisa_au: int = DurRef.kurangkan_aurora(_pemain, "backpack", 1)
	await _tunggu(60)
	_semak(sisa_au == 0 and EquipAuroraRef.item_slot(_pemain, "backpack") == ID_BACKPACK
			and EquipAuroraRef.uid_slot(_pemain, "backpack") == "bp_high"
			and EquipAuroraRef.dura_slot(_pemain, "backpack") == 82
			and not _entri_uid("bp_low").is_empty() and DurRef.nilai(_entri_uid("bp_low")) == 0
			and _entri_uid("bp_high").is_empty()
			and DurRef.uid(_entri_uid("bp_mid")) == "bp_mid",
		"X11: Backpack equipped rosak -> auto-slot bp_high (82); bp_low (0) kekal beg")
	_hud.call("_kemas_kini_slot", _pemain)
	var bar_bp: Dictionary = _bar_data(_hud.get("_butang_backpack") as Button)
	_semak(DurRef.uid(bar_bp) == "bp_high" and DurRef.nilai(bar_bp) == 82,
		"X12: bar durability slot HUD backpack ikut bp_high (82)")

	EquipSenjataRef.set_slot_items(_pemain, {})
	EquipAuroraRef.set_slot_items(_pemain, {})
	_set_inv([
		_item(ID_DRONE, "Mk I Combat Drone", 1, "dr_low"),
		_item(ID_DRONE, "Mk I Combat Drone", 70, "dr_high"),
		_item(ID_DRONE, "Mk I Combat Drone", 30, "dr_mid"),
	])
	await _tunggu(40)
	_panel_tw.call("_muat_pilihan_weapon")
	_panel_tw.call("_pasang_tool_weapon", _entri_uid("dr_low"), "drone")
	await _tunggu(50)
	DurRef.kurangkan_alat(_pemain, "drone", 1)
	await _tunggu(60)
	_semak(EquipSenjataRef.item_slot(_pemain, "drone") == ID_DRONE
			and EquipSenjataRef.uid_slot(_pemain, "drone") == "dr_high"
			and DurRef.nilai(EquipSenjataRef.data_slot(_pemain, "drone")) == 70
			and DurRef.nilai(_entri_uid("dr_low")) == 0
			and DurRef.uid(_entri_uid("dr_mid")) == "dr_mid",
		"X13: Drone equipped rosak -> auto-slot dr_high (70); dr_low (0) kekal beg")

	# Repair equipped SP (tool, weapon, drone, backpack) + label + dedupe + refresh.
	EquipSenjataRef.set_slot_items(_pemain, {})
	EquipAuroraRef.set_slot_items(_pemain, {})
	EquipSenjataRef.set_slot(_pemain, "right_hand", ID_DRILL,
		{"id": ID_DRILL, "nama": "Drill", "durability": 30, "uid": "eq_d"})
	EquipSenjataRef.set_slot(_pemain, "left_hand", ID_GUN,
		{"id": ID_GUN, "nama": "Basic EVA Blaster", "durability": 25, "uid": "eq_g"})
	EquipSenjataRef.set_slot(_pemain, "drone", ID_DRONE,
		{"id": ID_DRONE, "nama": "Mk I Combat Drone", "durability": 20, "uid": "eq_r"})
	EquipAuroraRef.set_slot(_pemain, "backpack", true)
	EquipAuroraRef.set_dura(_pemain, "backpack", 15)
	EquipAuroraRef.set_uid(_pemain, "backpack", "eq_b")
	var bag_salinan: Array = [
		_item(ID_DRILL, "Drill", 80, "bag_d"),
		_item(ID_GUN, "Basic EVA Blaster", 70, "bag_g"),
		_item(ID_DRONE, "Mk I Combat Drone", 60, "bag_r"),
		_item(ID_BACKPACK, "Basic EVA Jetpack", 75, "bag_b"),
	]
	# Simulasi duplicate: salinan uid sama juga ada dalam beg; repair mesti papar sekali.
	var dup_eq_d: Dictionary = _item(ID_DRILL, "Drill", 30, "eq_d")
	_set_inv(bag_salinan + [dup_eq_d])
	await _tunggu(40)
	_fab.call("_tukar_mod_perabot", "repair")
	_fab.call("_kemas_kini_ui")
	await get_tree().process_frame
	var senarai_r: Array = _fab.call("_senarai_repair") as Array
	var eq_d: Dictionary = _senarai_dur_cari(senarai_r, "dipakai", "right_hand")
	var eq_g: Dictionary = _senarai_dur_cari(senarai_r, "dipakai", "left_hand")
	var eq_r: Dictionary = _senarai_dur_cari(senarai_r, "dipakai", "drone")
	var eq_b: Dictionary = _senarai_dur_cari(senarai_r, "dipakai", "backpack")
	_semak(not eq_d.is_empty() and str(eq_d.get("nama", "")).ends_with("(equipped)")
			and DurRef.uid(eq_d.get("data", {})) == "eq_d"
			and not eq_g.is_empty() and str(eq_g.get("nama", "")).ends_with("(equipped)")
			and not eq_r.is_empty() and str(eq_r.get("nama", "")).ends_with("(equipped)")
			and not eq_b.is_empty() and str(eq_b.get("nama", "")).ends_with("(equipped)"),
		"R1: panel Repair senaraikan tool/weapon/drone/backpack equipped dengan label (equipped)")
	var bil_eq_d: int = 0
	for e in senarai_r:
		if typeof(e) == TYPE_DICTIONARY and DurRef.uid(e.get("data", {})) == "eq_d":
			bil_eq_d += 1
	_semak(bil_eq_d == 1,
		"R2: salinan uid sama dalam beg + slot tidak disenaraikan dua kali (dedupe ikut uid)")
	# Label (equipped) mesti kelihatan pada baris UI tab Repair.
	var indeks_eq_d: int = senarai_r.find(eq_d)
	var halaman: int = indeks_eq_d / 4
	_fab.set("_halaman_dur", halaman)
	_fab.call("_kemas_kini_durasi")
	var baris_arr: Array = _fab.get("_baris_durasi") as Array
	var baris_eq: Dictionary = baris_arr[indeks_eq_d % 4] if indeks_eq_d >= 0 and not baris_arr.is_empty() else {}
	var lbl_eq: Label = baris_eq.get("nama") as Label
	_semak(lbl_eq != null and lbl_eq.text == str(eq_d.get("nama", "")) and lbl_eq.text.ends_with("(equipped)"),
		"R3: baris UI Repair papar nama berakhir dengan '(equipped)'")

	# Buang duplicate uid eq_d sebelum ujian repair/scrap sebenar.
	_set_inv(bag_salinan)
	_fab.call("_kemas_kini_ui")
	await _tunggu(40)

	var sasaran: Array = [
		["right_hand", ID_DRILL, "eq_d", "senjata", 30, "bag_d", 80],
		["left_hand", ID_GUN, "eq_g", "senjata", 25, "bag_g", 70],
		["drone", ID_DRONE, "eq_r", "senjata", 20, "bag_r", 60],
		["backpack", ID_BACKPACK, "eq_b", "aurora", 15, "bag_b", 75],
	]
	for s in sasaran:
		var slot_s: String = str(s[0])
		var id_s: String = str(s[1])
		var uid_s: String = str(s[2])
		var jenis_s: String = str(s[3])
		var dur_s: int = int(s[4])
		var uid_bag: String = str(s[5])
		var dur_bag: int = int(s[6])
		_tambah_bahan_repair(_fab, id_s, dur_s)
		_fab.call("_kemas_kini_ui")
		var senarai_kini: Array = _fab.call("_senarai_repair") as Array
		var e_rep: Dictionary = _senarai_dur_cari(senarai_kini, "dipakai", slot_s)
		if e_rep.is_empty():
			_semak(false, "R4 %s: entri repair equipped tidak dijumpai" % slot_s)
			continue
		_fab.set("_dur_proses", {"mod": "repair", "kunci": str(e_rep.get("kunci", "")),
			"masa": 99.0, "entri": e_rep.duplicate(false)})
		_fab.call("_selesai_dur")
		await _tunggu(40)
		var dura_pulih: int = -1
		var uid_pulih: String = ""
		if jenis_s == "aurora":
			dura_pulih = EquipAuroraRef.dura_slot(_pemain, slot_s)
			uid_pulih = EquipAuroraRef.uid_slot(_pemain, slot_s)
		else:
			var d_pulih: Dictionary = DurRef.data_alat(_pemain, slot_s)
			dura_pulih = DurRef.nilai(d_pulih)
			uid_pulih = DurRef.uid(d_pulih)
		_semak(dura_pulih == 100 and uid_pulih == uid_s
				and DurRef.uid(_entri_uid(uid_bag)) == uid_bag and DurRef.nilai(_entri_uid(uid_bag)) == dur_bag,
			"R4 %s: repair equipped %s -> 100, uid %s kekal; salinan beg %s kekal %d" % [
				slot_s, id_s, uid_s, uid_bag, dur_bag])
		# Semak sisa repair entries tiada item repaired.
		var senarai_semula: Array = _fab.call("_senarai_repair") as Array
		_semak(_senarai_dur_cari(senarai_semula, "dipakai", slot_s).is_empty(),
			"R5 %s: item equipped 100 tidak lagi disenaraikan untuk repair" % slot_s)
		if slot_s == "right_hand":
			_hud.call("_kemas_kini_slot", _pemain)
			var bar_slot_hud: Dictionary = _bar_data(_hud.get("_butang_tangan_kanan") as Button)
			await _buka_slot("right_hand")
			var senarai_exp: Array = _hud.call("_senarai_item_untuk_slot", "right_hand") as Array
			var bar_exp: Dictionary = _bar_data(_butang_expand(ID_DRILL))
			_semak(DurRef.uid(bar_slot_hud) == "eq_d" and DurRef.nilai(bar_slot_hud) == 100
					and not senarai_exp.is_empty() and DurRef.uid(senarai_exp[0]) == "eq_d"
					and DurRef.nilai(senarai_exp[0]) == 100
					and DurRef.uid(bar_exp) == "eq_d" and DurRef.nilai(bar_exp) == 100,
				"R6: selepas repair, bar slot HUD dan expand ikut salinan uid eq_d (100)")
			_tutup_hud()

	# Scrap: hanya beg; item equipped tidak disenaraikan.
	_fab.call("_tukar_mod_perabot", "scrap")
	_set_inv([_item(ID_DRILL, "Drill", 80, "bag_scrap")])
	_fab.call("_kemas_kini_ui")
	await get_tree().process_frame
	var senarai_scrap: Array = _fab.get("_senarai_dur") as Array
	var ada_bag_scrap: bool = false
	var ada_eq_scrap: bool = false
	for e in senarai_scrap:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var u_s: String = DurRef.uid(e.get("data", {}))
		if u_s == "bag_scrap":
			ada_bag_scrap = true
		if u_s in ["eq_d", "eq_g", "eq_r", "eq_b"]:
			ada_eq_scrap = true
		if str(e.get("nama", "")).ends_with("(equipped)"):
			ada_eq_scrap = true
	_semak(ada_bag_scrap and not ada_eq_scrap and senarai_scrap.size() == 1,
		"R7: Scrap senaraikan salinan beg bag_scrap sahaja, bukan item equipped")
	_set_inv([])
	_fab.call("_kemas_kini_ui")
	await get_tree().process_frame
	_semak((_fab.get("_senarai_dur") as Array).is_empty(),
		"R8: beg kosong -> Scrap kosong walaupun ada 4 item equipped di slot")
	_fab.call("_tukar_mod_perabot", "craft")
	_set_inv([])
	await _tunggu(40)

# ==========================================================
# MP: server logik sama + klien HUD expand
# ==========================================================
func _uji_mp() -> void:
	var srv = load("res://server/server.gd").new()
	var email := "multi.salinan@shootingstar.test"
	var ws := WsPalsu.new()
	var laluan_inv: String = ProjectSettings.globalize_path("user://pemain_inventori.json")
	if FileAccess.file_exists(laluan_inv):
		DirAccess.remove_absolute(laluan_inv)
	srv._klien = {1: {
		"email": email, "pos": Vector2.ZERO, "dalam_kapal": false,
		"siap": false, "putus": false, "jenis_sambungan": "ws", "ws": ws,
		"tool_weapon": {}, "tool_weapon_dura": {}, "tool_weapon_uid": {},
		"peralatan": {}, "peralatan_dura": {}, "peralatan_uid": {},
		"equip_rev": 0,
	}}
	srv._inventori_klien = {email: [
		_item(ID_DRILL, "Drill", 1, "md_low"),
		_item(ID_DRILL, "Drill", 48, "md_a"),
		_item(ID_DRILL, "Drill", 92, "md_high"),
		_item(ID_DRILL, "Drill", 66, "md_b"),
	]}
	ws.mesej.clear()
	srv.call("_equip_aksi_tw", 1, email, srv._klien[1], ID_DRILL, "right_hand", true, 1, "md_low")
	var k: Dictionary = srv._klien[1]
	_semak(str((k.get("tool_weapon_uid", {}) as Dictionary).get("right_hand", "")) == "md_low"
			and int((k.get("tool_weapon_dura", {}) as Dictionary).get("right_hand", -1)) == 1,
		"M1: server equip Drill md_low (1) ikut uid")
	ws.mesej.clear()
	var dur_break = srv.call("_dur_turun_alat_tangan", 1, ID_DRILL, 1)
	k = srv._klien[1]
	var uid_k: Dictionary = k.get("tool_weapon_uid", {})
	var dura_k: Dictionary = k.get("tool_weapon_dura", {})
	var msg_ed: Dictionary = _mesej_terakhir(ws, "kesan", "equip_dura")
	var msg_inv: Dictionary = _mesej_terakhir(ws, "type", "inventori")
	_semak(int(dur_break) == 0
			and str((k.get("tool_weapon", {}) as Dictionary).get("right_hand", "")) == ID_DRILL
			and str(uid_k.get("right_hand", "")) == "md_high"
			and int(dura_k.get("right_hand", -1)) == 92,
		"M2: server Drill md_low rosak -> auto-slot salinan tertinggi md_high (92) dalam slot sama")
	var inv_m: Array = msg_inv.get("items", []) if typeof(msg_inv.get("items", [])) == TYPE_ARRAY else []
	var ada_md_low_0: bool = false
	var ada_md_high: bool = false
	for e in inv_m:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		if DurRef.uid(e) == "md_low" and DurRef.nilai(e) == 0:
			ada_md_low_0 = true
		if DurRef.uid(e) == "md_high":
			ada_md_high = true
	_semak(ada_md_low_0 and not ada_md_high
			and str(((msg_ed.get("tool_weapon_uid", {}) as Dictionary)).get("right_hand", "")) == "md_high"
			and int(((msg_ed.get("equip_dura", {}) as Dictionary).get("tool_weapon", {}) as Dictionary).get("right_hand", -1)) == 92,
		"M3: server hantar inventori (md_low 0 kekal beg, md_high keluar) + equip_dura md_high 92")

	# Aurora backpack: equip mb_low 1, rosak -> auto-slot mb_high 70.
	srv._inventori_klien = {email: [
		_item(ID_BACKPACK, "Basic EVA Jetpack", 1, "mb_low"),
		_item(ID_BACKPACK, "Basic EVA Jetpack", 70, "mb_high"),
		_item(ID_BACKPACK, "Basic EVA Jetpack", 40, "mb_mid"),
	]}
	ws.mesej.clear()
	srv.call("_equip_aksi", 1, {"id": ID_BACKPACK, "slot": "backpack", "pakai": true,
		"durability": 1, "uid": "mb_low"})
	k = srv._klien[1]
	_semak(str((k.get("peralatan_uid", {}) as Dictionary).get("backpack", "")) == "mb_low"
			and int((k.get("peralatan_dura", {}) as Dictionary).get("backpack", -1)) == 1,
		"M4: server equip Backpack mb_low (1) ikut uid")
	ws.mesej.clear()
	srv.call("_dur_guna", 1, {"jenis": "aurora", "slot": "backpack", "n": 1})
	k = srv._klien[1]
	msg_ed = _mesej_terakhir(ws, "kesan", "equip_dura")
	msg_inv = _mesej_terakhir(ws, "type", "inventori")
	inv_m = msg_inv.get("items", []) if typeof(msg_inv.get("items", [])) == TYPE_ARRAY else []
	ada_md_low_0 = false
	var ada_mb_high: bool = false
	var ada_mb_low_0: bool = false
	for e in inv_m:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		if DurRef.uid(e) == "mb_low" and DurRef.nilai(e) == 0:
			ada_mb_low_0 = true
		if DurRef.uid(e) == "mb_high":
			ada_mb_high = true
		if DurRef.uid(e) == "mb_mid" and DurRef.nilai(e) == 40:
			ada_md_low_0 = true
	_semak(str((k.get("peralatan", {}) as Dictionary).get("backpack", "")) == ID_BACKPACK
			and str((k.get("peralatan_uid", {}) as Dictionary).get("backpack", "")) == "mb_high"
			and int((k.get("peralatan_dura", {}) as Dictionary).get("backpack", -1)) == 70
			and int(k.get("aurora", 0)) == 16
			and ada_mb_low_0 and not ada_mb_high and ada_md_low_0,
		"M5: server Backpack mb_low rosak -> auto-slot mb_high (70), mb_low (0) kekal beg, mb_mid kekal")
	_semak(str(((msg_ed.get("peralatan_uid", {}) as Dictionary)).get("backpack", "")) == "mb_high"
			and int(((msg_ed.get("equip_dura", {}) as Dictionary).get("peralatan", {}) as Dictionary).get("backpack", -1)) == 70,
		"M6: server hantar equip_dura backpack mb_high 70")

	# Repair equipped MP: server pulihkan salinan betul (uid) + tolak uid salah.
	var state_fab: Dictionary = {
		"x": 10.0, "y": 20.0, "hp": 2, "resipi": 0, "kuantiti": 1, "sedang": false,
		"berhenti": false, "baki": 0, "jumlah": 0, "unit_selesai": 0, "masa": 0.0,
		"has_power": true, "hasil": [],
	}
	srv._fabricator_pemain = [state_fab]
	srv._inventori_klien = {email: [
		{"id": "item_0009", "nama": "Steel", "ikon_path": "", "scene_path": "", "kuantiti": 100},
		{"id": "item_0046", "nama": "Oxyfuel", "ikon_path": "", "scene_path": "", "kuantiti": 100},
	]}
	k = srv._klien[1]
	k["tool_weapon"] = {"right_hand": ID_DRILL}
	k["tool_weapon_dura"] = {"right_hand": 30}
	k["tool_weapon_uid"] = {"right_hand": "eq_sd"}
	k["peralatan"] = {"backpack": ID_BACKPACK}
	k["peralatan_dura"] = {"backpack": 70}
	k["peralatan_uid"] = {"backpack": "mb_high"}
	srv._klien[1] = k
	ws.mesej.clear()
	srv.call("_dur_repair_scrap", 1, {"id": ID_DRILL, "durability": 30, "sumber": "dipakai",
		"jenis": "senjata", "slot": "right_hand", "uid": "eq_sd", "x": 10.0, "y": 20.0}, "repair")
	k = srv._klien[1]
	msg_ed = _mesej_terakhir(ws, "kesan", "equip_dura")
	_semak(int((k.get("tool_weapon_dura", {}) as Dictionary).get("right_hand", -1)) == 100
			and str((k.get("tool_weapon_uid", {}) as Dictionary).get("right_hand", "")) == "eq_sd"
			and int(((msg_ed.get("equip_dura", {}) as Dictionary).get("tool_weapon", {}) as Dictionary).get("right_hand", -1)) == 100,
		"M7: server repair Drill equipped eq_sd -> 100, uid kekal, hantar equip_dura 100")
	# Uid salah ditolak (slot/uid tidak berubah).
	k = srv._klien[1]
	k["tool_weapon_dura"] = {"right_hand": 60}
	srv._klien[1] = k
	srv.call("_dur_repair_scrap", 1, {"id": ID_DRILL, "durability": 60, "sumber": "dipakai",
		"jenis": "senjata", "slot": "right_hand", "uid": "uid_salah", "x": 10.0, "y": 20.0}, "repair")
	_semak(int((srv._klien[1].get("tool_weapon_dura", {}) as Dictionary).get("right_hand", -1)) == 60,
		"M8: server tolak repair equipped bila uid tidak sepadan")
	k = srv._klien[1]
	k["tool_weapon_dura"]["right_hand"] = 100
	srv._klien[1] = k
	ws.mesej.clear()
	srv.call("_dur_repair_scrap", 1, {"id": ID_BACKPACK, "durability": 70, "sumber": "dipakai",
		"jenis": "aurora", "slot": "backpack", "uid": "mb_high", "x": 10.0, "y": 20.0}, "repair")
	k = srv._klien[1]
	_semak(int((k.get("peralatan_dura", {}) as Dictionary).get("backpack", -1)) == 100
			and str((k.get("peralatan_uid", {}) as Dictionary).get("backpack", "")) == "mb_high",
		"M9: server repair Backpack equipped mb_high -> 100, uid kekal")

	# Scrap MP: beg sahaja; equipped tidak tersentuh.
	srv._inventori_klien = {email: [
		{"id": "item_0009", "nama": "Steel", "ikon_path": "", "scene_path": "", "kuantiti": 100},
		{"id": "item_0046", "nama": "Oxyfuel", "ikon_path": "", "scene_path": "", "kuantiti": 100},
		_item(ID_DRILL, "Drill", 48, "md_a"),
	]}
	state_fab["hasil"] = []
	ws.mesej.clear()
	srv.call("_dur_repair_scrap", 1, {"id": ID_DRILL, "durability": 48, "sumber": "pemain",
		"uid": "md_a", "x": 10.0, "y": 20.0}, "scrap")
	var inv_s: Array = srv._konteks_inventori_email(email)
	var md_a_ada: bool = false
	for e in inv_s:
		if typeof(e) == TYPE_DICTIONARY and DurRef.uid(e) == "md_a":
			md_a_ada = true
	k = srv._klien[1]
	_semak(not md_a_ada
			and str((k.get("tool_weapon_uid", {}) as Dictionary).get("right_hand", "")) == "eq_sd"
			and int((k.get("tool_weapon_dura", {}) as Dictionary).get("right_hand", -1)) == 100,
		"M10: server scrap hanya buang salinan beg md_a; Drill equipped eq_sd kekal 100")
	ws.mesej.clear()
	srv.call("_dur_repair_scrap", 1, {"id": ID_DRILL, "durability": 100, "sumber": "dipakai",
		"uid": "eq_sd", "x": 10.0, "y": 20.0}, "scrap")
	k = srv._klien[1]
	_semak(str((k.get("tool_weapon_uid", {}) as Dictionary).get("right_hand", "")) == "eq_sd"
			and int((k.get("tool_weapon_dura", {}) as Dictionary).get("right_hand", -1)) == 100,
		"M11: server scrap tidak boleh menyentuh item equipped")
	srv.free()

	# Klien MP: expand guna salinan equipped walaupun cermin beg masih ada banyak salinan.
	NetworkManager.aktif = true
	NetworkManager.is_ready = true
	NetworkManager.mod_server = false
	SaveManager.sesi_mp = true
	EquipAuroraRef.set_slot_items(_pemain, {})
	EquipSenjataRef.set_slot_items(_pemain, {})
	_set_inv([
		_item(ID_DRILL, "Drill", 33, "mp_eq"),
		_item(ID_DRILL, "Drill", 95, "mp_other1"),
		_item(ID_DRILL, "Drill", 70, "mp_other2"),
		_item(ID_DRILL, "Drill", 0, "mp_broken"),
	])
	EquipSenjataRef.set_slot(_pemain, "right_hand", ID_DRILL,
		{"id": ID_DRILL, "nama": "Drill", "durability": 33, "uid": "mp_eq"})
	await _tunggu(60)
	_hud.call("_kemas_kini_slot", _pemain)
	await _buka_slot("right_hand")
	var senarai_mp: Array = _hud.call("_senarai_item_untuk_slot", "right_hand") as Array
	var bar_mp: Dictionary = _bar_data(_butang_expand(ID_DRILL))
	var bar_hud_mp: Dictionary = _bar_data(_hud.get("_butang_tangan_kanan") as Button)
	_semak(senarai_mp.size() == 1 and DurRef.uid(senarai_mp[0]) == "mp_eq"
			and DurRef.nilai(senarai_mp[0]) == 33 and _bil_butang_expand(ID_DRILL) == 1
			and DurRef.uid(bar_mp) == "mp_eq" and DurRef.nilai(bar_mp) == 33
			and DurRef.uid(bar_hud_mp) == "mp_eq" and DurRef.nilai(bar_hud_mp) == 33,
		"M12: MP expand + HUD slot tunjuk salinan equipped mp_eq (33) sahaja walaupun beg ada 4 salinan")
	_tutup_hud()
	# Snapshot server (auto-slot item baharu) dikemas kini ke klien/expand.
	var mw = load("res://scene/level_3/MultiplayerWorld.gd").new()
	add_child(mw)
	mw.call("_on_kesan_update", {
		"kesan": "equip_dura", "equip_rev": 5,
		"tool_weapon": {"right_hand": ID_DRILL},
		"tool_weapon_uid": {"right_hand": "mp_new"},
		"equip_dura": {"tool_weapon": {"right_hand": 77}, "peralatan": {}},
		"peralatan": {}, "aurora": 0,
	})
	_hud.call("_kemas_kini_slot", _pemain)
	await _buka_slot("right_hand")
	senarai_mp = _hud.call("_senarai_item_untuk_slot", "right_hand") as Array
	bar_mp = _bar_data(_butang_expand(ID_DRILL))
	bar_hud_mp = _bar_data(_hud.get("_butang_tangan_kanan") as Button)
	_semak(EquipSenjataRef.uid_slot(_pemain, "right_hand") == "mp_new"
			and EquipSenjataRef.item_slot(_pemain, "right_hand") == ID_DRILL
			and senarai_mp.size() == 1 and DurRef.uid(senarai_mp[0]) == "mp_new"
			and DurRef.nilai(senarai_mp[0]) == 77
			and DurRef.uid(bar_mp) == "mp_new" and DurRef.nilai(bar_mp) == 77
			and DurRef.uid(bar_hud_mp) == "mp_new" and DurRef.nilai(bar_hud_mp) == 77,
		"M13: snapshot equip_dura MP tukar expand/HUD kepada salinan auto-slot mp_new (77)")
	_tutup_hud()
	# Panel repair menggunakan logik sama dalam MP (label equipped).
	var senarai_r_mp: Array = _fab.call("_senarai_repair") as Array
	var eq_mp: Dictionary = _senarai_dur_cari(senarai_r_mp, "dipakai", "right_hand")
	_semak(not eq_mp.is_empty() and str(eq_mp.get("nama", "")).ends_with("(equipped)")
			and DurRef.uid(eq_mp.get("data", {})) == "mp_new",
		"M14: panel Repair MP senaraikan drill equipped mp_new dengan label (equipped)")

	# M15: slot equipped/expand clear bila uid yang diingat sudah pindah ke kapal.
	var kapal_uji: Node2D = SHIP_SCENE.instantiate()
	add_child(kapal_uji)
	kapal_uji.add_to_group("Spaceship")
	(kapal_uji.get("simpanan") as Array).clear()
	(kapal_uji.get("simpanan") as Array).append(_item(ID_DRILL, "Drill", 33, "ghost_u"))
	_set_inv([])
	EquipSenjataRef.set_slot(_pemain, "right_hand", ID_DRILL,
		{"id": ID_DRILL, "nama": "Drill", "durability": 33, "uid": "ghost_u"})
	_hud.call("_bersih_slot_hantu_hud")
	_hud.call("_kemas_kini_slot", _pemain)
	_semak(EquipSenjataRef.item_slot(_pemain, "right_hand") == ""
			and EquipSenjataRef.uid_slot(_pemain, "right_hand") == "",
		"M15: slot HUD clear bila uid hantu sudah tiada dalam beg (ada dalam kapal)")
	await _buka_slot("right_hand")
	var senarai_ghost: Array = _hud.call("_senarai_item_untuk_slot", "right_hand") as Array
	_semak(senarai_ghost.is_empty() and _bil_butang_expand(ID_DRILL) == 0,
		"M16: expand kosong dan tunjuk keadaan sebenar selepas uid hantu dibersihkan")
	_tutup_hud()
	# Panel kapal: slot Aurora uid hantu + pilihan tool stale dibersihkan.
	EquipAuroraRef.set_slot_items(_pemain, {"backpack": ID_BACKPACK})
	EquipAuroraRef.set_uid(_pemain, "backpack", "ghost_b")
	EquipAuroraRef.set_dura(_pemain, "backpack", 44)
	_set_inv([])
	(kapal_uji.get("simpanan") as Array).append(_item(ID_BACKPACK, "Basic EVA Jetpack", 44, "ghost_b"))
	var panel_kapal = SHIP_PANEL.new()
	add_child(panel_kapal)
	panel_kapal.sediakan(kapal_uji, "kapal")
	var pil: Dictionary = panel_kapal.get("_pilihan_tool_weapon")
	pil["right_hand"] = ID_DRILL
	panel_kapal.call("segarkan")
	_semak(EquipAuroraRef.item_slot(_pemain, "backpack") == ""
			and EquipAuroraRef.uid_slot(_pemain, "backpack") == ""
			and str(pil.get("right_hand", "")) == "",
		"M17: panel kapal clear slot Aurora uid hantu dan pilihan tool stale")
	panel_kapal.queue_free()
	kapal_uji.queue_free()
	await _tunggu(40)

	# M18: join/relog pulihkan peta uid slot, bukan hanya durability.
	var pw := _buat_pemain("PemainRelogUid")
	mw.call("_pakai_equipment_tersimpan", pw, {
		"tool_weapon": {"right_hand": ID_DRILL},
		"tool_weapon_dura": {"right_hand": 61},
		"tool_weapon_uid": {"right_hand": "relog_u"},
		"peralatan": {"backpack": ID_BACKPACK},
		"peralatan_dura": {"backpack": 62},
		"peralatan_uid": {"backpack": "relog_b"},
	})
	_semak(EquipSenjataRef.item_slot(pw, "right_hand") == ID_DRILL
			and EquipSenjataRef.uid_slot(pw, "right_hand") == "relog_u"
			and DurRef.nilai(EquipSenjataRef.data_slot(pw, "right_hand")) == 61
			and EquipAuroraRef.item_slot(pw, "backpack") == ID_BACKPACK
			and EquipAuroraRef.uid_slot(pw, "backpack") == "relog_b"
			and EquipAuroraRef.dura_slot(pw, "backpack") == 62,
		"M18: _pakai_equipment_tersimpan pulih uid + durability slot tool dan Aurora")
	pw.queue_free()
	await _tunggu(40)
	mw.queue_free()
	NetworkManager.aktif = false
	NetworkManager.is_ready = false
	SaveManager.sesi_mp = false
	EquipAuroraRef.set_slot_items(_pemain, {})
	EquipSenjataRef.set_slot_items(_pemain, {})
	_set_inv([])
	await _tunggu(40)
