extends Node2D

## Ujian regresi uid item berbilang salinan:
## - 8 drill (id sama, durability berbeza termasuk 0): expand HUD satu ikon
##   salinan paling tinggi, bar durability ikut salinan sebenar.
## - Tukar salinan ikut uid: salinan lama balik ke beg dengan durability asal,
##   salinan lain tidak terusik, jumlah kekal.
## - Durability 0 disorok dari expand tapi kekal dalam beg dengan overlay.
## - Panel info ikut uid untuk tool/weapon/drone/backpack.
## - Save/load SP dan server MP simpan/pulih uid; save lama tanpa uid dapat uid.

const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const IKON := preload("res://scene/ui/IkonInteraksi.gd")
const DurRef := preload("res://scene/Item/Durability.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")

const ID_DRILL := "item_0045"
const ID_GUN := "item_0043"
const ID_DRONE := "drone_ringan"
const ID_BACKPACK := "item_0042"
const SLOT_UJI := "slot_uji_uid_item"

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
		"id": id, "nama": nama, "ikon_path": "", "scene_path": "", "kuantiti": 1,
	}
	if DurRef.ada(id):
		d["durability"] = dura
	if uid != "":
		d["uid"] = uid
	return d

func _drill(dura: int, uid: String) -> Dictionary:
	return _item(ID_DRILL, "Drill", dura, uid)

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

func _entri_uid(uid: String) -> Dictionary:
	for e in _senarai_inv():
		if typeof(e) == TYPE_DICTIONARY and DurRef.uid(e) == uid:
			return e
	return {}

func _bil_drills_dalam_beg() -> int:
	var n := 0
	for e in _senarai_inv():
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_DRILL and int(e.get("kuantiti", 0)) > 0:
			n += 1
	return n

func _peta_uid_dimiliki() -> Dictionary:
	var peta: Dictionary = {}
	for e in _senarai_inv():
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var u: String = DurRef.uid(e)
		if u != "":
			peta[u] = int(e.get("durability", DurRef.MAX))
	for slot in ["right_hand", "left_hand", "drone"]:
		var id_s: String = EquipSenjataRef.item_slot(_pemain, slot)
		if id_s != "":
			var d: Dictionary = EquipSenjataRef.data_slot(_pemain, slot)
			var u: String = EquipSenjataRef.uid_slot(_pemain, slot)
			if u == "":
				u = DurRef.uid(d)
			if u != "":
				peta[u] = DurRef.nilai(d)
	var id_b: String = EquipAuroraRef.item_slot(_pemain, "backpack")
	if id_b != "":
		var d_b: Dictionary = DurRef.data_aurora(_pemain, "backpack")
		var u_b: String = EquipAuroraRef.uid_slot(_pemain, "backpack")
		if u_b == "":
			u_b = DurRef.uid(d_b)
		if u_b != "":
			peta[u_b] = DurRef.nilai(d_b)
	return peta

func _semak_uid_tak_berulang(label: String) -> void:
	var inv := _inv()
	var senarai := _senarai_inv()
	var dilihat: Dictionary = {}
	var semua_ada: bool = true
	for e in senarai:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		if str(e.get("id", "")) == ID_DRILL or str(e.get("id", "")) == ID_GUN \
				or str(e.get("id", "")) == ID_DRONE or str(e.get("id", "")) == ID_BACKPACK:
			var u: String = DurRef.uid(e)
			if u == "" or dilihat.has(u):
				semua_ada = false
			dilihat[u] = true
	var peta := _peta_uid_dimiliki()
	var bil_salinan: int = peta.size()
	_semak(semua_ada and inv != null and bil_salinan == dilihat.size()
			+ (1 if EquipSenjataRef.item_slot(_pemain, "right_hand") == ID_DRILL else 0)
			+ (1 if EquipSenjataRef.item_slot(_pemain, "left_hand") == ID_GUN else 0)
			+ (1 if EquipSenjataRef.item_slot(_pemain, "drone") == ID_DRONE else 0)
			+ (1 if EquipAuroraRef.item_slot(_pemain, "backpack") == ID_BACKPACK else 0),
		label + ": semua uid salinan unik dan sepadan bag+slot")

func _cari_penanda_data(nod: Node, id_item: String, uid_item: String, dura: int) -> Control:
	if nod == null:
		return null
	if nod is Control and str(nod.name) == "PenandaDurability":
		var d = nod.get("data")
		if typeof(d) == TYPE_DICTIONARY and str(d.get("id", "")) == id_item \
				and DurRef.uid(d) == uid_item and DurRef.nilai(d) == dura:
			return nod as Control
	for c in nod.get_children():
		var hasil: Control = _cari_penanda_data(c, id_item, uid_item, dura)
		if hasil != null:
			return hasil
	return null

func _bar_hud(butang: Button) -> Dictionary:
	if butang == null or not is_instance_valid(butang):
		return {}
	var lap: Control = butang.get_node_or_null("LapisanDurability") as Control
	if lap == null:
		return {}
	var pen: Control = lap.get_node_or_null("PenandaDurability") as Control
	if pen == null or typeof(pen.get("data")) != TYPE_DICTIONARY:
		return {}
	return pen.get("data")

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
	await _tunggu(100)

func _tutup_hud() -> void:
	if _panel_expand() != null and _panel_expand().visible:
		_hud.call("_tutup_expand")
		await get_tree().process_frame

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
	var n := 0
	for b in grid.find_children("Item_%s" % id_item, "Button", true, false):
		n += 1
	return n

func _buat_pemain() -> Node2D:
	var p := CharacterBody2D.new()
	p.name = "PemainUid"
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

func _cadang_server(srv, email: String, ws) -> void:
	srv._klien = {1: {
		"email": email, "pos": Vector2.ZERO, "dalam_kapal": false,
		"siap": false, "putus": false, "jenis_sambungan": "ws", "ws": ws,
	}}

func _buang_uid_rekursif(nilai):
	if typeof(nilai) == TYPE_DICTIONARY:
		var d: Dictionary = nilai
		d.erase("uid")
		for k in d.keys():
			_buang_uid_rekursif(d[k])
	elif typeof(nilai) == TYPE_ARRAY:
		for e in (nilai as Array):
			_buang_uid_rekursif(e)

func _jalan() -> void:
	await get_tree().process_frame
	_pemain = _buat_pemain()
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
	await _tunggu(100)

	await _uji_sp()
	_uji_server()
	_semak(_pemain != null and is_instance_valid(_pemain), "U0: pemain ujian wujud")
	print("HASIL UID ITEM: " + ("LULUS" if lulus else "GAGAL"))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)

# ==========================================================
# SP: HUD expand + tukar salinan + info + save/load
# ==========================================================
func _uji_sp() -> void:
	EquipAuroraRef.set_slot_items(_pemain, {})
	EquipSenjataRef.set_slot_items(_pemain, {})
	var drill_awal: Array = [
		_drill(40, "d1"), _drill(25, "d2"), _drill(95, "d3"), _drill(70, "d4"),
		_drill(85, "d5"), _drill(60, "d6"), _drill(55, "d7"), _drill(0, "d8"),
	]
	_set_inv(drill_awal)
	await _tunggu(80)

	# U1: expand satu ikon drill = salinan dura tertinggi (d3, 95), rosak d8 tiada.
	await _buka_slot("right_hand")
	var senarai: Array = _hud.call("_senarai_item_untuk_slot", "right_hand")
	var terpilih: Dictionary = senarai[0] if senarai.size() == 1 else {}
	_semak(senarai.size() == 1 and str(terpilih.get("id", "")) == ID_DRILL
			and DurRef.uid(terpilih) == "d3" and DurRef.nilai(terpilih) == 95,
		"U1: 8 drill -> expand satu ikon drill dura tertinggi 95 uid d3")
	var btn_drill: Button = _butang_expand(ID_DRILL)
	var lap: Control = btn_drill.get_node_or_null("LapisanDurability") as Control if btn_drill != null else null
	var bar: Control = lap.get_node_or_null("PenandaDurability") as Control if lap != null else null
	var bar_data: Dictionary = bar.get("data") if bar != null and typeof(bar.get("data")) == TYPE_DICTIONARY else {}
	_semak(_bil_butang_expand(ID_DRILL) == 1 and btn_drill != null and bar != null
			and DurRef.uid(bar_data) == "d3" and DurRef.nilai(bar_data) == 95
			and absf(btn_drill.size.x - 38.0) <= 0.5
			and absf(lap.size.x - 22.0) <= 0.5
			and _grid_expand().columns == 5
			and bar.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"U1b: satu butang drill dengan bar durability 22 px (uid d3, 95) dalam petak 38 px, grid 5 lajur")
	_semak(_bil_drills_dalam_beg() == 8 and DurRef.uid(_entri_uid("d8")) == "d8"
			and DurRef.nilai(_entri_uid("d8")) == 0,
		"U1c: semua 8 salinan kekal dalam beg; drill rosak d8 (0) masih ada")

	# U2: equip d1 (40), kemudian tekan ikon expand (d3, 95) -> tukar ikut uid.
	_panel_tw.call("_muat_pilihan_weapon")
	_panel_tw.call("_pasang_tool_weapon", _entri_uid("d1"))
	await _tunggu(60)
	_semak(EquipSenjataRef.item_slot(_pemain, "right_hand") == ID_DRILL
			and EquipSenjataRef.uid_slot(_pemain, "right_hand") == "d1"
			and DurRef.nilai(EquipSenjataRef.data_slot(_pemain, "right_hand")) == 40
			and _bil_drills_dalam_beg() == 7 and _entri_uid("d1").is_empty(),
		"U2: equip d1 (40) -> slot guna uid d1, beg tinggal 7 drill")
	await _buka_slot("right_hand")
	btn_drill = _butang_expand(ID_DRILL)
	var list_kanan: Array = _hud.call("_senarai_item_untuk_slot", "right_hand") as Array
	_semak(btn_drill != null and _bil_butang_expand(ID_DRILL) == 1
			and list_kanan.size() == 1
			and DurRef.uid(list_kanan[0]) == "d1" and DurRef.nilai(list_kanan[0]) == 40,
		"U2b: expand tunjuk salinan equipped tepat d1 (40) sahaja, bukan salinan lain")
	if btn_drill != null:
		btn_drill.pressed.emit()
	await _tunggu(120)
	var d_slot: Dictionary = EquipSenjataRef.data_slot(_pemain, "right_hand")
	_semak(EquipSenjataRef.item_slot(_pemain, "right_hand") == ID_DRILL
			and EquipSenjataRef.uid_slot(_pemain, "right_hand") == "d1"
			and DurRef.nilai(d_slot) == 40
			and _bil_drills_dalam_beg() == 7,
		"U2c: tekan ikon equipped yang sama -> tiada perubahan, beg tetap 7 drill")
	# Tukar salinan guna panel Equipment (bukan ikon equipped): d3 (95) > d1 (40).
	_panel_tw.call("_muat_pilihan_weapon")
	_panel_tw.call("_pasang_tool_weapon", _entri_uid("d3"), "right_hand")
	await _tunggu(80)
	d_slot = EquipSenjataRef.data_slot(_pemain, "right_hand")
	_semak(EquipSenjataRef.item_slot(_pemain, "right_hand") == ID_DRILL
			and EquipSenjataRef.uid_slot(_pemain, "right_hand") == "d3"
			and DurRef.nilai(d_slot) == 95
			and _bil_drills_dalam_beg() == 7,
		"U2c2: tukar ke d3 (95) masuk slot, beg tetap 7 drill")
	var peta := _peta_uid_dimiliki()
	_semak(peta.size() == 8 and int(peta.get("d1", -1)) == 40
			and int(peta.get("d2", -1)) == 25 and int(peta.get("d3", -1)) == 95
			and int(peta.get("d4", -1)) == 70 and int(peta.get("d5", -1)) == 85
			and int(peta.get("d8", -1)) == 0
			and not _entri_uid("d1").is_empty()
			and DurRef.uid(_entri_uid("d1")) == "d1",
		"U2d: salinan lama d1 balik ke beg dengan dura asal 40; durability salinan lain tidak berubah")
	_semak_uid_tak_berulang("U2e")

	# U3: klik salinan lebih rendah/sama semasa d3 (95) dipakai -> tiada perubahan.
	await _buka_slot("right_hand")
	btn_drill = _butang_expand(ID_DRILL)
	var sebelum: Dictionary = _peta_uid_dimiliki()
	if btn_drill != null:
		btn_drill.pressed.emit()
	await _tunggu(100)
	var selepas: Dictionary = _peta_uid_dimiliki()
	_semak(EquipSenjataRef.uid_slot(_pemain, "right_hand") == "d3"
			and DurRef.nilai(EquipSenjataRef.data_slot(_pemain, "right_hand")) == 95
			and sebelum == selepas and peta.size() == 8,
		"U3: klik ikon expand d5 (85) semasa slot d3 (95) -> tak tukar apa-apa")

	# U4: pistol (weapon) di tangan kiri: equip p1 (30), tukar ke p2 (80) ikut uid.
	_tambah_inv([_item(ID_GUN, "Basic EVA Blaster", 30, "p1"),
		_item(ID_GUN, "Basic EVA Blaster", 80, "p2")])
	await _tunggu(40)
	_panel_tw.call("_muat_pilihan_weapon")
	_panel_tw.call("_pasang_tool_weapon", _entri_uid("p1"), "left_hand")
	await _tunggu(60)
	_semak(EquipSenjataRef.uid_slot(_pemain, "left_hand") == "p1"
			and DurRef.nilai(EquipSenjataRef.data_slot(_pemain, "left_hand")) == 30,
		"U4: pistol p1 (30) masuk tangan kiri ikut uid")
	await _buka_slot("left_hand")
	var btn_gun: Button = _butang_expand(ID_GUN)
	var p_gun: Dictionary = {}
	for e in (_hud.call("_senarai_item_untuk_slot", "left_hand") as Array):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_GUN:
			p_gun = e
	_semak(_bil_butang_expand(ID_GUN) == 1 and DurRef.uid(p_gun) == "p1" and DurRef.nilai(p_gun) == 30,
		"U4b: expand tangan kiri satu ikon pistol = p1 equipped (30)")
	if btn_gun != null:
		btn_gun.pressed.emit()
	await _tunggu(120)
	_semak(EquipSenjataRef.uid_slot(_pemain, "left_hand") == "p1"
			and DurRef.nilai(EquipSenjataRef.data_slot(_pemain, "left_hand")) == 30
			and DurRef.uid(_entri_uid("p2")) == "p2"
			and DurRef.nilai(_entri_uid("p2")) == 80
			and EquipSenjataRef.uid_slot(_pemain, "right_hand") == "d3",
		"U4c: tekan ikon equipped p1 -> tiada perubahan; p2 (80) kekal beg, drill d3 kekal")
	_panel_tw.call("_muat_pilihan_weapon")
	_panel_tw.call("_pasang_tool_weapon", _entri_uid("p2"), "left_hand")
	await _tunggu(80)
	_semak(EquipSenjataRef.uid_slot(_pemain, "left_hand") == "p2"
			and DurRef.nilai(EquipSenjataRef.data_slot(_pemain, "left_hand")) == 80
			and DurRef.uid(_entri_uid("p1")) == "p1"
			and DurRef.nilai(_entri_uid("p1")) == 30
			and EquipSenjataRef.uid_slot(_pemain, "right_hand") == "d3",
		"U4c2: pistol p2 (80) tukar masuk slot, p1 (30) balik beg, drill d3 kekal")
	await _buka_slot("left_hand")
	var p_gun2: Dictionary = {}
	for e in (_hud.call("_senarai_item_untuk_slot", "left_hand") as Array):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_GUN:
			p_gun2 = e
	_semak(DurRef.uid(p_gun2) == "p2" and DurRef.nilai(p_gun2) == 80 and _bil_butang_expand(ID_GUN) == 1,
		"U4d: expand kini tunjuk pistol equipped p2 (80) sahaja")
	btn_gun = _butang_expand(ID_GUN)
	if btn_gun != null:
		btn_gun.pressed.emit()
	await _tunggu(100)
	_semak(EquipSenjataRef.uid_slot(_pemain, "left_hand") == "p2"
			and DurRef.nilai(EquipSenjataRef.data_slot(_pemain, "left_hand")) == 80
			and DurRef.nilai(_entri_uid("p1")) == 30,
		"U4e: klik pistol equipped p2 -> tiada perubahan")

	# U5: drone dan backpack ikut aliran uid yang sama.
	_tambah_inv([_item(ID_DRONE, "Mk I Combat Drone", 20, "r1"),
		_item(ID_DRONE, "Mk I Combat Drone", 60, "r2"),
		_item(ID_BACKPACK, "EVA Jetpack", 15, "b1"),
		_item(ID_BACKPACK, "EVA Jetpack", 75, "b2")])
	await _tunggu(40)
	_panel_tw.call("_muat_pilihan_weapon")
	_panel_tw.call("_pasang_tool_weapon", _entri_uid("r1"), "drone")
	_panel_eq.call("_pasang_aurora", _entri_uid("b1"))
	await _tunggu(80)
	_semak(EquipSenjataRef.uid_slot(_pemain, "drone") == "r1"
			and DurRef.nilai(EquipSenjataRef.data_slot(_pemain, "drone")) == 20
			and EquipAuroraRef.uid_slot(_pemain, "backpack") == "b1"
			and EquipAuroraRef.dura_slot(_pemain, "backpack") == 15,
		"U5: drone r1 (20) dan backpack b1 (15) dipakai ikut uid")
	await _buka_slot("drone")
	var btn_drone: Button = _butang_expand(ID_DRONE)
	var p_drone: Dictionary = {}
	for e in (_hud.call("_senarai_item_untuk_slot", "drone") as Array):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_DRONE:
			p_drone = e
	_semak(DurRef.uid(p_drone) == "r1" and DurRef.nilai(p_drone) == 20 and _bil_butang_expand(ID_DRONE) == 1,
		"U5b: expand drone satu ikon r1 equipped (20)")
	if btn_drone != null:
		btn_drone.pressed.emit()
	await _tunggu(120)
	_semak(EquipSenjataRef.uid_slot(_pemain, "drone") == "r1"
			and DurRef.nilai(EquipSenjataRef.data_slot(_pemain, "drone")) == 20
			and DurRef.uid(_entri_uid("r2")) == "r2" and DurRef.nilai(_entri_uid("r2")) == 60,
		"U5c: tekan ikon equipped r1 -> tiada perubahan; r2 (60) kekal beg")
	_panel_tw.call("_muat_pilihan_weapon")
	_panel_tw.call("_pasang_tool_weapon", _entri_uid("r2"), "drone")
	await _tunggu(80)
	_semak(EquipSenjataRef.uid_slot(_pemain, "drone") == "r2"
			and DurRef.nilai(EquipSenjataRef.data_slot(_pemain, "drone")) == 60
			and DurRef.uid(_entri_uid("r1")) == "r1" and DurRef.nilai(_entri_uid("r1")) == 20,
		"U5c2: drone r2 (60) masuk slot, r1 (20) balik beg")
	await _buka_slot("drone")
	var p_drone2: Dictionary = {}
	for e in (_hud.call("_senarai_item_untuk_slot", "drone") as Array):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_DRONE:
			p_drone2 = e
	_semak(DurRef.uid(p_drone2) == "r2" and DurRef.nilai(p_drone2) == 60 and _bil_butang_expand(ID_DRONE) == 1,
		"U5d: expand kini tunjuk drone equipped r2 (60) sahaja")
	btn_drone = _butang_expand(ID_DRONE)
	if btn_drone != null:
		btn_drone.pressed.emit()
	await _tunggu(100)
	_semak(EquipSenjataRef.uid_slot(_pemain, "drone") == "r2"
			and DurRef.uid(_entri_uid("r1")) == "r1" and DurRef.nilai(_entri_uid("r1")) == 20,
		"U5d2: klik drone equipped r2 -> tiada perubahan")
	await _buka_slot("backpack")
	var btn_bp: Button = _butang_expand(ID_BACKPACK)
	var p_bp: Dictionary = {}
	for e in (_hud.call("_senarai_item_untuk_slot", "backpack") as Array):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_BACKPACK:
			p_bp = e
	_semak(DurRef.uid(p_bp) == "b1" and DurRef.nilai(p_bp) == 15 and _bil_butang_expand(ID_BACKPACK) == 1,
		"U5e: expand backpack satu ikon b1 equipped (15)")
	if btn_bp != null:
		btn_bp.pressed.emit()
	await _tunggu(120)
	_semak(EquipAuroraRef.uid_slot(_pemain, "backpack") == "b1"
			and EquipAuroraRef.dura_slot(_pemain, "backpack") == 15
			and DurRef.uid(_entri_uid("b2")) == "b2" and DurRef.nilai(_entri_uid("b2")) == 75,
		"U5f: tekan ikon equipped b1 -> tiada perubahan; b2 (75) kekal beg")
	_panel_eq.call("_pasang_aurora", _entri_uid("b2"))
	await _tunggu(80)
	_semak(EquipAuroraRef.uid_slot(_pemain, "backpack") == "b2"
			and EquipAuroraRef.dura_slot(_pemain, "backpack") == 75
			and DurRef.uid(_entri_uid("b1")) == "b1" and DurRef.nilai(_entri_uid("b1")) == 15,
		"U5f2: backpack b2 (75) masuk slot, b1 (15) balik beg")
	await _buka_slot("backpack")
	var p_bp2: Dictionary = {}
	for e in (_hud.call("_senarai_item_untuk_slot", "backpack") as Array):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_BACKPACK:
			p_bp2 = e
	_semak(DurRef.uid(p_bp2) == "b2" and DurRef.nilai(p_bp2) == 75 and _bil_butang_expand(ID_BACKPACK) == 1,
		"U5g: expand kini tunjuk backpack equipped b2 (75) sahaja")
	btn_bp = _butang_expand(ID_BACKPACK)
	if btn_bp != null:
		btn_bp.pressed.emit()
	await _tunggu(100)
	_semak(EquipAuroraRef.uid_slot(_pemain, "backpack") == "b2"
			and EquipAuroraRef.dura_slot(_pemain, "backpack") == 75
			and DurRef.uid(_entri_uid("b1")) == "b1" and DurRef.nilai(_entri_uid("b1")) == 15,
		"U5g2: klik backpack equipped b2 -> tiada perubahan")
	await _tutup_hud()

	# U6: bar durability ikon slot HUD ikut salinan sebenar yang dipakai.
	_hud.call("_kemas_kini_slot", _pemain)
	await _tunggu(60)
	var b_kanan: Dictionary = _bar_hud(_hud.get("_butang_tangan_kanan") as Button)
	var b_kiri: Dictionary = _bar_hud(_hud.get("_butang_tangan_kiri") as Button)
	var b_bp: Dictionary = _bar_hud(_hud.get("_butang_backpack") as Button)
	var b_drone: Dictionary = _bar_hud(_hud.get("_butang_drone") as Button)
	_semak(DurRef.uid(b_kanan) == "d3" and DurRef.nilai(b_kanan) == 95
			and DurRef.uid(b_kiri) == "p2" and DurRef.nilai(b_kiri) == 80
			and DurRef.uid(b_bp) == "b2" and DurRef.nilai(b_bp) == 75
			and DurRef.uid(b_drone) == "r2" and DurRef.nilai(b_drone) == 60,
		"U6: bar durability ikon slot HUD (tangan kanan/kiri, backpack, drone) ikut salinan sebenar")

	# U7: panel info ikut uid untuk semua jenis (tool/weapon/drone/backpack).
	var kes: Array = [
		["d4", ID_DRILL, 70], ["d5", ID_DRILL, 85],
		["p1", ID_GUN, 30], ["r1", ID_DRONE, 20], ["b1", ID_BACKPACK, 15],
	]
	var semua_info_ok := true
	for k in kes:
		var uid_k: String = str(k[0])
		var dura_k: int = int(k[2])
		_panel_info.call("_papar_keterangan", _entri_uid(uid_k), false)
		var dicari = _panel_info.call("_cari_data_keterangan", false)
		var d_cari: Dictionary = dicari if typeof(dicari) == TYPE_DICTIONARY else {}
		var teks: String = ""
		if _panel_info.get("label_butiran") != null:
			teks = str((_panel_info.get("label_butiran") as Label).text)
		if DurRef.uid(d_cari) != uid_k or DurRef.nilai(d_cari) != dura_k \
				or not teks.contains("Durability %d/100" % dura_k):
			semua_info_ok = false
			_semak(false, "U7: panel info uid %s dura %d tidak sepadan (%s / %s)" % [
				uid_k, dura_k, str(DurRef.uid(d_cari)), teks])
	_semak(semua_info_ok,
		"U7: panel info ikut uid dan teks Durability x/100 sepadan untuk drill, pistol, drone, backpack")

	# U8: drill rosak d8 (0) kekal dalam beg dengan penanda overlay durability 0.
	_panel_info.segarkan()
	await _tunggu(80)
	var grid_beg = _panel_info.get("grid_beg")
	var pen_rosak: Control = _cari_penanda_data(grid_beg, ID_DRILL, "d8", 0)
	_semak(pen_rosak != null and DurRef.uid(_entri_uid("d8")) == "d8"
			and DurRef.nilai(_entri_uid("d8")) == 0 and _bil_drills_dalam_beg() == 7,
		"U8: drill rosak d8 (0) kekal dalam beg dengan PenandaDurability overlay 0")

	# U9: simpan/muat SP ikut uid; save lama tanpa uid dapat uid automatik.
	await _uji_simpan_sp()

func _uji_simpan_sp() -> void:
	SaveManager.hapus_slot(SLOT_UJI)
	SaveManager.slot_aktif = ""
	SaveManager.sesi_mp = false
	var simpan_ok: bool = SaveManager.simpan_ke_slot(SLOT_UJI)
	var fail = SaveManager._baca_fail_slot(SaveManager._laluan_slot(SLOT_UJI))
	var pd: Dictionary = fail.get("player_data", {}) if typeof(fail.get("player_data", {})) == TYPE_DICTIONARY else {}
	var tw_uid: Dictionary = pd.get("tool_weapon_uid", {}) if typeof(pd.get("tool_weapon_uid", {})) == TYPE_DICTIONARY else {}
	var au_uid: Dictionary = pd.get("peralatan_uid", {}) if typeof(pd.get("peralatan_uid", {})) == TYPE_DICTIONARY else {}
	var inv_disk: Array = fail.get("inventory_items", [])
	var uid_disk: Dictionary = {}
	for e in inv_disk:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) in [ID_DRILL, ID_GUN, ID_DRONE, ID_BACKPACK]:
			var u: String = DurRef.uid(e)
			if u != "":
				uid_disk[u] = int(e.get("durability", DurRef.MAX))
	_semak(simpan_ok and str(tw_uid.get("right_hand", "")) == "d3"
			and str(tw_uid.get("left_hand", "")) == "p2"
			and str(tw_uid.get("drone", "")) == "r2"
			and str(au_uid.get("backpack", "")) == "b2"
			and uid_disk.has("d1") and int(uid_disk.get("d1", -1)) == 40
			and uid_disk.has("d8") and int(uid_disk.get("d8", -1)) == 0
			and uid_disk.has("p1") and uid_disk.has("r1") and uid_disk.has("b1"),
		"U9: fail save SP simpan uid dan durability untuk bag + semua slot equipment")

	SaveManager.tetapkan_slot(SLOT_UJI)
	SaveManager.load_game(get_tree().current_scene)
	await _tunggu(120)
	var p2: Node2D = _buat_pemain()
	SaveManager.pakai_data_player(p2)
	var peta_inv2: Dictionary = {}
	for e in _senarai_inv():
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) in [ID_DRILL, ID_GUN, ID_DRONE, ID_BACKPACK]:
			var u: String = DurRef.uid(e)
			peta_inv2[u] = int(e.get("durability", DurRef.MAX))
	_semak(EquipSenjataRef.uid_slot(p2, "right_hand") == "d3"
			and int(DurRef.data_alat(p2, "right_hand").get("durability", -1)) == 95
			and EquipSenjataRef.uid_slot(p2, "left_hand") == "p2"
			and EquipSenjataRef.uid_slot(p2, "drone") == "r2"
			and EquipAuroraRef.uid_slot(p2, "backpack") == "b2"
			and EquipAuroraRef.dura_slot(p2, "backpack") == 75
			and peta_inv2.has("d1") and int(peta_inv2.get("d1", -1)) == 40
			and peta_inv2.has("d8") and int(peta_inv2.get("d8", -1)) == 0
			and peta_inv2.has("p1") and int(peta_inv2.get("p1", -1)) == 30
			and peta_inv2.has("r1") and int(peta_inv2.get("r1", -1)) == 20
			and peta_inv2.has("b1") and int(peta_inv2.get("b1", -1)) == 15,
		"U9b: load SP pulih uid + durability bag dan semua slot equipment")
	p2.queue_free()
	await _tunggu(80)

	# Save lama tanpa medan uid: load mesti beri uid unik automatik.
	SaveManager.load_game(get_tree().current_scene)
	await _tunggu(60)
	var fail2 = SaveManager._baca_fail_slot(SaveManager._laluan_slot(SLOT_UJI))
	_buang_uid_rekursif(fail2)
	SaveManager._tulis_fail_slot(SLOT_UJI, fail2)
	SaveManager.load_game(get_tree().current_scene)
	await _tunggu(120)
	var p3: Node2D = _buat_pemain()
	SaveManager.pakai_data_player(p3)
	var u_kanan: String = EquipSenjataRef.uid_slot(p3, "right_hand")
	var u_bag: String = EquipAuroraRef.uid_slot(p3, "backpack")
	var uid_lama: Dictionary = {}
	var semua_ada_uid: bool = true
	for e in _senarai_inv():
		if typeof(e) != TYPE_DICTIONARY:
			continue
		if str(e.get("id", "")) in [ID_DRILL, ID_GUN, ID_DRONE, ID_BACKPACK]:
			var u: String = DurRef.uid(e)
			if u == "" or uid_lama.has(u):
				semua_ada_uid = false
			uid_lama[u] = true
	var dura_d8: int = -1
	for e in _senarai_inv():
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_DRILL and DurRef.nilai(e) == 0:
			dura_d8 = 0
	_semak(u_kanan != "" and u_bag != "" and semua_ada_uid and uid_lama.size() == 10
			and DurRef.nilai(DurRef.data_alat(p3, "right_hand")) == 95
			and EquipAuroraRef.dura_slot(p3, "backpack") == 75
			and dura_d8 == 0,
		"U9c: save lama tanpa uid -> load beri uid unik pada 12 salinan beg + equipment, durability kekal")
	p3.queue_free()
	await _tunggu(80)
	EquipAuroraRef.set_slot_items(_pemain, {})
	EquipSenjataRef.set_slot_items(_pemain, {})
	SaveManager.hapus_slot(SLOT_UJI)
	SaveManager.slot_aktif = ""
	SaveManager.data_player = {}

# ==========================================================
# Server MP: uid authority, swap sama-id, persist, klien
# ==========================================================
func _uji_server() -> void:
	var srv = load("res://server/server.gd").new()
	var email := "uid.item@shootingstar.test"
	var ws := WsPalsu.new()
	var laluan_inv: String = ProjectSettings.globalize_path("user://pemain_inventori.json")
	if FileAccess.file_exists(laluan_inv):
		DirAccess.remove_absolute(laluan_inv)
	_cadang_server(srv, email, ws)

	var dura_awal: Array = [40, 25, 95, 70, 85, 60, 55, 0]
	var lama: Array = []
	for i in dura_awal.size():
		lama.append(_drill(int(dura_awal[i]), ""))
	srv._inventori_klien = {email: lama.duplicate(true)}
	srv._simpan_inventori()
	srv._inventori_klien = {}
	srv._muat_inventori()
	var inv_dimuat: Array = srv._inventori_klien.get(email, [])
	var uid_muat: Array = []
	var dura_muat: Array = []
	var semua_uid: bool = true
	for e in inv_dimuat:
		if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != ID_DRILL:
			continue
		var u: String = DurRef.uid(e)
		if u == "" or u in uid_muat:
			semua_uid = false
		uid_muat.append(u)
		dura_muat.append(DurRef.nilai(e))
	_semak(inv_dimuat.size() == 8 and semua_uid and dura_muat == dura_awal,
		"U10: server muat inventori lama tanpa uid -> 8 drill dapat uid unik, durability kekal")
	srv._simpan_inventori()
	var uid_disk: Array = uid_muat.duplicate()
	srv._inventori_klien = {}
	srv._muat_inventori()
	var inv_disk2: Array = srv._inventori_klien.get(email, [])
	var uid_disk2: Array = []
	for e in inv_disk2:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_DRILL:
			uid_disk2.append(DurRef.uid(e))
	_semak(uid_disk2 == uid_disk and uid_disk2.size() == 8,
		"U10b: server simpan/muat semula inventori kekalkan uid yang sama")

	# Guna uid tetap untuk ujian equip/swap.
	var drill_beruid: Array = [
		_drill(40, "d1"), _drill(25, "d2"), _drill(95, "d3"), _drill(70, "d4"),
		_drill(85, "d5"), _drill(60, "d6"), _drill(55, "d7"), _drill(0, "d8"),
		_item(ID_BACKPACK, "EVA Jetpack", 15, "b1"),
		_item(ID_BACKPACK, "EVA Jetpack", 75, "b2"),
	]
	srv._inventori_klien = {email: drill_beruid.duplicate(true)}
	ws.mesej.clear()

	srv.call("_equip_aksi_tw", 1, email, srv._klien[1], ID_DRILL, "right_hand", true, 40, "d1")
	var k: Dictionary = srv._klien[1]
	var uid_map: Dictionary = k.get("tool_weapon_uid", {})
	var dura_map: Dictionary = k.get("tool_weapon_dura", {})
	_semak(str((k.get("tool_weapon", {}) as Dictionary).get("right_hand", "")) == ID_DRILL
			and int(dura_map.get("right_hand", -1)) == 40
			and str(uid_map.get("right_hand", "")) == "d1"
			and not _ada_uid_inv(srv, email, "d1")
			and _bil_id_inv(srv, email, ID_DRILL) == 7
			and _ada_dura_inv(srv, email, ID_DRILL, 25) and _ada_dura_inv(srv, email, ID_DRILL, 0),
		"U11: server equip drill d1 (40) ikut uid; 7 salinan lain kekal")

	# Cuba d2 (25) lebih rendah -> ditolak, uid & durability kekal.
	srv.call("_equip_aksi_tw", 1, email, srv._klien[1], ID_DRILL, "right_hand", true, 25, "d2")
	k = srv._klien[1]
	_semak(str(((k.get("tool_weapon", {}) as Dictionary)).get("right_hand", "")) == ID_DRILL
			and int((k.get("tool_weapon_dura", {}) as Dictionary).get("right_hand", -1)) == 40
			and str((k.get("tool_weapon_uid", {}) as Dictionary).get("right_hand", "")) == "d1"
			and _ada_uid_inv(srv, email, "d2") and _ada_dura_inv(srv, email, ID_DRILL, 25) == true
			and _bil_id_inv(srv, email, ID_DRILL) == 7,
		"U11b: server tolak tukar d2 (25) bila d1 (40) dipakai; d2 kekal dura 25")

	# Tukar ke d3 (95) -> berjaya; d1 balik beg dengan uid & dura 40.
	srv.call("_equip_aksi_tw", 1, email, srv._klien[1], ID_DRILL, "right_hand", true, 95, "d3")
	k = srv._klien[1]
	_semak(str((k.get("tool_weapon_uid", {}) as Dictionary).get("right_hand", "")) == "d3"
			and int((k.get("tool_weapon_dura", {}) as Dictionary).get("right_hand", -1)) == 95
			and _ada_uid_inv(srv, email, "d1") and _ada_dura_uid(srv, email, "d1") == 40
			and _ada_uid_inv(srv, email, "d2") and _ada_dura_uid(srv, email, "d2") == 25
			and _ada_uid_inv(srv, email, "d8") and _ada_dura_uid(srv, email, "d8") == 0
			and _bil_id_inv(srv, email, ID_DRILL) == 7,
		"U11c: server tukar kepada d3 (95); d1 balik beg uid/dura 40, salinan lain tak berubah")

	# Cuba d5 (85) lebih rendah -> ditolak.
	srv.call("_equip_aksi_tw", 1, email, srv._klien[1], ID_DRILL, "right_hand", true, 85, "d5")
	k = srv._klien[1]
	_semak(str((k.get("tool_weapon_uid", {}) as Dictionary).get("right_hand", "")) == "d3"
			and _ada_uid_inv(srv, email, "d5") and _ada_dura_uid(srv, email, "d5") == 85
			and _bil_id_inv(srv, email, ID_DRILL) == 7,
		"U11d: server tolak d5 (85) semasa d3 (95) dipakai")

	# Unequip -> d3 balik beg dengan uid & dura 95.
	srv.call("_equip_aksi_tw", 1, email, srv._klien[1], ID_DRILL, "right_hand", false)
	k = srv._klien[1]
	_semak(not (k.get("tool_weapon", {}) as Dictionary).has("right_hand")
			and not (k.get("tool_weapon_uid", {}) as Dictionary).has("right_hand")
			and _ada_uid_inv(srv, email, "d3") and _ada_dura_uid(srv, email, "d3") == 95
			and _bil_id_inv(srv, email, ID_DRILL) == 8,
		"U11e: server unequip pulangkan d3 (95) dengan uid; 8 drill lengkap")

	# Equip backpack b1 (15), tukar b2 (75), tolak b1 (15), semak mesej equip_dura.
	srv.call("_equip_aksi", 1, {"id": ID_BACKPACK, "slot": "backpack", "pakai": true,
		"durability": 15, "uid": "b1"})
	k = srv._klien[1]
	_semak(str((k.get("peralatan_uid", {}) as Dictionary).get("backpack", "")) == "b1"
			and int((k.get("peralatan_dura", {}) as Dictionary).get("backpack", -1)) == 15,
		"U12: server equip backpack b1 (15) ikut uid")
	srv.call("_equip_aksi", 1, {"id": ID_BACKPACK, "slot": "backpack", "pakai": true,
		"durability": 75, "uid": "b2"})
	k = srv._klien[1]
	_semak(str((k.get("peralatan_uid", {}) as Dictionary).get("backpack", "")) == "b2"
			and int((k.get("peralatan_dura", {}) as Dictionary).get("backpack", -1)) == 75
			and _ada_uid_inv(srv, email, "b1") and _ada_dura_uid(srv, email, "b1") == 15,
		"U12b: server tukar backpack kepada b2 (75); b1 balik beg uid/dura 15")
	srv.call("_equip_aksi", 1, {"id": ID_BACKPACK, "slot": "backpack", "pakai": true,
		"durability": 15, "uid": "b1"})
	k = srv._klien[1]
	_semak(str((k.get("peralatan_uid", {}) as Dictionary).get("backpack", "")) == "b2"
			and int((k.get("peralatan_dura", {}) as Dictionary).get("backpack", -1)) == 75
			and _ada_uid_inv(srv, email, "b1") and _ada_dura_uid(srv, email, "b1") == 15,
		"U12c: server tolak b1 (15) semasa b2 (75) dipakai")

	# Isi right_hand d3 untuk ujian mesej equip_dura & klien.
	srv.call("_equip_aksi_tw", 1, email, srv._klien[1], ID_DRILL, "right_hand", true, 95, "d3")
	ws.mesej.clear()
	srv.call("_hantar_equip_dura", 1)
	var msg: Dictionary = {}
	for i in range(ws.mesej.size() - 1, -1, -1):
		if str((ws.mesej[i] as Dictionary).get("kesan", "")) == "equip_dura":
			msg = ws.mesej[i]
			break
	var m_tw_uid: Dictionary = msg.get("tool_weapon_uid", {}) if typeof(msg.get("tool_weapon_uid", {})) == TYPE_DICTIONARY else {}
	var m_au_uid: Dictionary = msg.get("peralatan_uid", {}) if typeof(msg.get("peralatan_uid", {})) == TYPE_DICTIONARY else {}
	_semak(str(m_tw_uid.get("right_hand", "")) == "d3"
			and str(m_au_uid.get("backpack", "")) == "b2",
		"U13: mesej equip_dura bawa tool_weapon_uid d3 dan peralatan_uid b2")

	# Klien terima uid maps dari server melalui MultiplayerWorld._on_kesan_update.
	var mw = load("res://scene/level_3/MultiplayerWorld.gd").new()
	add_child(mw)
	_pemain.set_meta("local", false)
	var pc := _buat_pemain()
	EquipSenjataRef.set_slot(pc, "right_hand", ID_DRILL, {"id": ID_DRILL, "nama": "Drill", "durability": 95})
	EquipAuroraRef.set_slot_items(pc, {"backpack": ID_BACKPACK})
	EquipAuroraRef.set_dura(pc, "backpack", 75)
	msg["equip_rev"] = 21
	mw.call("_on_kesan_update", msg)
	_semak(int(mw.get("_equip_rev")) == 21
			and EquipSenjataRef.uid_slot(pc, "right_hand") == "d3"
			and EquipAuroraRef.uid_slot(pc, "backpack") == "b2"
			and int(DurRef.data_alat(pc, "right_hand").get("durability", -1)) == 95
			and EquipAuroraRef.dura_slot(pc, "backpack") == 75,
		"U13b: klien guna uid maps dari equip_dura untuk slot drill dan backpack")
	mw.queue_free()
	pc.queue_free()
	_pemain.set_meta("local", true)
	await _tunggu(60)

	# U14: beg simpan/ambil server ikut uid (dua salinan drill sama id).
	srv._beg = {"1": {"x": 0.0, "y": 0.0, "simpanan": []}}
	srv.set("_beg_id_seterusnya", 2)
	srv.call("_beg_simpan", 1, {"beg": 1, "id": ID_DRILL, "jumlah": 1, "durability": 40, "uid": "d1"})
	var beg_simpan: Array = (srv._beg["1"] as Dictionary).get("simpanan", [])
	_semak(beg_simpan.size() == 1 and DurRef.uid(beg_simpan[0]) == "d1"
			and DurRef.nilai(beg_simpan[0]) == 40
			and not _ada_uid_inv(srv, email, "d1")
			and _ada_uid_inv(srv, email, "d2") and _ada_dura_uid(srv, email, "d2") == 25,
		"U14: server beg simpan drill ikut uid d1; d2 kekal dalam inventori")
	srv.call("_beg_ambil", 1, {"beg": 1, "id": ID_DRILL, "jumlah": 1, "durability": 40, "uid": "d1"})
	_semak(_ada_uid_inv(srv, email, "d1") and _ada_dura_uid(srv, email, "d1") == 40
			and ((srv._beg["1"] as Dictionary).get("simpanan", []) as Array).is_empty(),
		"U14b: server beg ambil pulangkan salinan uid d1 dura 40")

	srv.free()

func _bil_id_inv(srv, email: String, id_item: String) -> int:
	var n := 0
	for e in (srv._inventori_klien.get(email, []) as Array):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			n += int(e.get("kuantiti", 0))
	return n

func _ada_uid_inv(srv, email: String, uid_item: String) -> bool:
	for e in (srv._inventori_klien.get(email, []) as Array):
		if typeof(e) == TYPE_DICTIONARY and DurRef.uid(e) == uid_item:
			return true
	return false

func _ada_dura_uid(srv, email: String, uid_item: String) -> int:
	for e in (srv._inventori_klien.get(email, []) as Array):
		if typeof(e) == TYPE_DICTIONARY and DurRef.uid(e) == uid_item:
			return DurRef.nilai(e)
	return -1

func _ada_dura_inv(srv, email: String, id_item: String, dura: int) -> bool:
	for e in (srv._inventori_klien.get(email, []) as Array):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item and DurRef.nilai(e) == dura:
			return true
	return false
