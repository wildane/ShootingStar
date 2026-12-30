extends Node2D

## Ujian regresi durability:
## - UI inventory/Equipment/Repair guna satu sumber nilai durability.
## - SP: transfer kapal/storage/beg/up/down/ambil/simpan kekal durability.
## - MP (logik server): beg/storage/kapal/drop/repair/scrap pilih unit ikut
##   durability dan hantar kemas kini equipped (equip_dura) kepada klien.

const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const SHIP_SCENE := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const STORAGE_SCENE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const FABRICATOR := preload("res://scene/level_3/build_system/fabricator/Fabricator_Actual.tscn")
const DurRef := preload("res://scene/Item/Durability.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const SUSUN := preload("res://scene/Inventory/InventoriSusun.gd")

const ID_BACKPACK := "item_0042"
const ID_HELMET := "item_0039"
const ID_DRILL := "item_0045"
const ID_GUN := "item_0043"

class WsPalsu extends RefCounted:
	var mesej: Array = []
	func get_ready_state() -> int:
		return WebSocketPeer.STATE_OPEN
	func send_text(teks: String) -> int:
		var data = JSON.parse_string(teks)
		if typeof(data) == TYPE_DICTIONARY:
			mesej.append(data)
		return OK

class PanelUjiKapal extends "res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd":
	var hantar: Array = []
	func _hantar_pindah_mp(id: String, jumlah: int, arah: String, drag: bool = false,
			indeks: int = -1, durability: int = -1, uid_item: String = "") -> void:
		hantar.append({
			"type": "kapal_pindah", "kapal": int(kapal.get_meta("id_server", 0)),
			"id": id, "jumlah": jumlah, "arah": arah, "drag": drag,
			"indeks": indeks, "durability": durability, "uid": uid_item,
		})

var lulus: bool = true
var _pemain_uji: Node2D = null

func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _item(id: String, nama: String, dura: int = 100, uid: String = "") -> Dictionary:
	var d: Dictionary = {
		"id": id, "nama": nama, "ikon": null, "ikon_path": "",
		"scene_path": "", "kuantiti": 1,
	}
	if DurRef.ada(id):
		d["durability"] = dura
	if uid != "":
		d["uid"] = uid
	return d

func _ada_uid_dura(senarai: Array, uid_item: String, dura: int) -> bool:
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and DurRef.uid(e) == uid_item and DurRef.nilai(e) == dura:
			return true
	return false

func _set_inv(senarai: Array) -> void:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)

func _typed(senarai: Array) -> Array[Dictionary]:
	var hasil: Array[Dictionary] = []
	for e in senarai:
		hasil.append(e)
	return hasil

func _cari_dura(senarai: Array, id: String, dura: int) -> Dictionary:
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id \
				and DurRef.nilai(e) == dura:
			return e
	return {}

func _ada_dura(senarai: Array, id: String, dura: int) -> bool:
	return not _cari_dura(senarai, id, dura).is_empty()

func _mesej_equip_dura(ws) -> Dictionary:
	for i in range(ws.mesej.size() - 1, -1, -1):
		var m = ws.mesej[i]
		if typeof(m) == TYPE_DICTIONARY and str(m.get("kesan", "")) == "equip_dura":
			return m
	return {}

func _buat_pemain() -> Node2D:
	var pemain := Node2D.new()
	pemain.name = "PemainDuraUI"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	var sprite := Node2D.new()
	sprite.name = "SpriteAngkasa"
	pemain.add_child(sprite)
	add_child(pemain)
	return pemain

# ==========================================================
# 1) UI: Equipment, Player Inventory, Repair baca nilai sama
# ==========================================================
func _uji_ui() -> void:
	var pemain := _pemain_uji
	pemain.set_meta("equip_dipindah", true)
	_set_inv([])
	EquipAuroraRef.set_slot_items(pemain, {})
	EquipSenjataRef.set_slot_items(pemain, {})
	EquipAuroraRef.set_slot(pemain, "backpack", true)
	EquipAuroraRef.set_dura(pemain, "backpack", 79)
	EquipSenjataRef.set_slot(pemain, "right_hand", ID_DRILL,
		{"id": ID_DRILL, "nama": "Drill", "durability": 81})

	var panel = SHIP_PANEL.new()
	add_child(panel)
	panel.sediakan(null, "pemain_equipment")
	panel.show_inventory()
	await get_tree().process_frame
	await get_tree().process_frame
	var da: Dictionary = panel.call("_data_aurora_semasa", ID_BACKPACK)
	var ds: Dictionary = panel.call("_data_slot_ganti", "backpack")
	_semak(int(da.get("durability", -1)) == 79 and int(ds.get("durability", -1)) == 79,
		"U1: panel Equipment baca durability Backpack sebenar 79 (bukan 100)")
	panel.set("_id_keterangan", ID_BACKPACK)
	panel.set("_dari_kapal_keterangan", false)
	panel.set("_data_keterangan", {})
	panel.call("_kemas_kini_timer_keterangan")
	var lbl := panel.find_child("LabelButiran", true, false) as Label
	var lbl_mak := panel.find_child("LabelMaklumat", true, false) as RichTextLabel
	_semak(lbl != null and lbl_mak != null and lbl.text == ""
			and lbl_mak.visible and lbl_mak.text.contains("Durability 79/100"),
		"U2: LabelMaklumat Equipment papar Backpack 79/100 tanpa 'units' (%s)" % (lbl_mak.text if lbl_mak != null else "tiada"))
	var tanda: Array = panel.call("_tanda_semasa")
	_semak(tanda.has("e:backpack:%s:79" % ID_BACKPACK)
			and tanda.has("e:right_hand:%s:81" % ID_DRILL),
		"U4: tanda segar panel sertakan durability equipment")
	# Unit beg berasingan dengan id sama mesti kekal papar durability sendiri.
	var beg_bp := _item(ID_BACKPACK, "Basic EVA Jetpack", 100)
	_set_inv([beg_bp])
	var beg_entri: Dictionary = get_node("/root/InventoryManager").senarai_barang[0]
	panel.set("_id_keterangan", ID_BACKPACK)
	panel.set("_data_keterangan", beg_entri)
	panel.set("_dari_kapal_keterangan", false)
	var dik: Dictionary = panel.call("_cari_data_keterangan", false)
	_semak(int(dik.get("durability", -1)) == 100,
		"U5: unit beg Backpack 100 tidak tertukar dengan equipment 79")

	var tpanel = SHIP_PANEL.new()
	add_child(tpanel)
	tpanel.sediakan(null, "pemain_tools_weapon")
	tpanel.show_inventory()
	await get_tree().process_frame
	var dt: Dictionary = tpanel.call("_data_slot_ganti", "right_hand")
	_semak(int(dt.get("durability", -1)) == 81,
		"U6: panel Tools/Weapon baca durability Drill equipped 81")
	tpanel.set("_id_keterangan", ID_DRILL)
	tpanel.set("_dari_kapal_keterangan", false)
	tpanel.set("_data_keterangan", {})
	tpanel.call("_kemas_kini_timer_keterangan")
	var lbl_t := tpanel.find_child("LabelButiran", true, false) as Label
	var lbl_tm := tpanel.find_child("LabelMaklumat", true, false) as RichTextLabel
	_semak(lbl_t != null and lbl_tm != null and lbl_t.text == "Mines rock."
			and lbl_tm.visible and lbl_tm.text.contains("Durability 81/100"),
		"U6b: Info Tools/Weapon papar Drill 81/100 + 'Mines rock.' (%s | %s)" % [
			lbl_t.text if lbl_t != null else "tiada", lbl_tm.text if lbl_tm != null else "tiada"])

	# Fabricator mod Repair mesti papar nilai equipment yang sama.
	var fab: Node2D = FABRICATOR.instantiate()
	add_child(fab)
	await get_tree().process_frame
	fab.call("_tukar_mod_perabot", "repair")
	await get_tree().process_frame
	var senarai: Array = fab.call("_senarai_repair")
	var ada_bp := false
	var ada_drill := false
	for e in senarai:
		if typeof(e) != TYPE_DICTIONARY or str(e.get("sumber", "")) != "dipakai":
			continue
		if str(e.get("id", "")) == ID_BACKPACK and int(e.get("durability", -1)) == 79:
			ada_bp = true
		if str(e.get("id", "")) == ID_DRILL and int(e.get("durability", -1)) == 81:
			ada_drill = true
	_semak(ada_bp and ada_drill,
		"U7: panel Repair Fabricator papar Backpack 79 dan Drill 81 sama seperti inventory")
	fab.queue_free()
	await get_tree().process_frame

	# Repair -> 100; semua paparan ikut sumber yang sama.
	EquipAuroraRef.set_dura(pemain, "backpack", 100)
	var d_tw: Dictionary = DurRef.data_alat(pemain, "right_hand")
	DurRef.set_nilai(d_tw, 100)
	EquipSenjataRef.set_slot(pemain, "right_hand", ID_DRILL, d_tw)
	_semak(int(panel.call("_data_aurora_semasa", ID_BACKPACK).get("durability", -1)) == 100
			and int(tpanel.call("_data_slot_ganti", "right_hand").get("durability", -1)) == 100,
		"U8: repair ke 100 dikemas kini pada sumber data")
	panel.queue_free()
	tpanel.queue_free()
	await get_tree().process_frame
	# Semak semula terus melalui panel baharu selepas repair.
	var panel2 = SHIP_PANEL.new()
	add_child(panel2)
	panel2.sediakan(null, "pemain_equipment")
	panel2.show_inventory()
	await get_tree().process_frame
	_semak(int(panel2.call("_data_aurora_semasa", ID_BACKPACK).get("durability", -1)) == 100,
		"U9: panel Equipment papar 100 selepas repair")
	panel2.queue_free()
	await get_tree().process_frame

	# Repair tersimpan di server (MP): klien guna pakai_equip_dura yang sama.
	DurRef.pakai_equip_dura(pemain, {
		"peralatan": {"backpack": 100},
		"tool_weapon": {"right_hand": 100},
	})
	_semak(EquipAuroraRef.dura_slot(pemain, "backpack") == 100
			and int(DurRef.data_alat(pemain, "right_hand").get("durability", -1)) == 100,
		"U10: pakai_equip_dura kemas kini Aurora dan Tool/Weapon")
	EquipAuroraRef.set_slot_items(pemain, {})
	EquipSenjataRef.set_slot_items(pemain, {})

# ==========================================================
# 2) SP: transfer kapal/storage/beg kekal durability
# ==========================================================
func _uji_sp() -> void:
	var inv := get_node("/root/InventoryManager")
	var kapal: Node2D = SHIP_SCENE.instantiate()
	add_child(kapal)
	await get_tree().process_frame
	await get_tree().process_frame
	kapal.get("simpanan").clear()

	# Uji semua id DURABLE melalui tambah/tolak simpanan kapal sebenar.
	var semua_ok := true
	for id in DurRef.DURABLE:
		kapal.get("simpanan").clear()
		var masuk: int = kapal.call("tambah_simpanan", _item(str(id), str(id), 37), 1)
		var simpanan: Array = kapal.get("simpanan")
		if masuk != 1 or not _ada_dura(simpanan, str(id), 37):
			semua_ok = false
	_semak(semua_ok, "S1: tambah_simpanan kapal kekalkan durability untuk semua %d item DURABLE" % DurRef.DURABLE.size())

	# Panel kapal: Up/Down semua item non-stack dengan durability berbeza.
	kapal.get("simpanan").clear()
	_set_inv([
		_item(ID_BACKPACK, "Basic EVA Jetpack", 79),
		_item(ID_BACKPACK, "Basic EVA Jetpack", 100),
		_item(ID_DRILL, "Drill", 81),
		_item("drone_ringan", "Mk I Combat Drone", 64),
	])
	var panel = SHIP_PANEL.new()
	add_child(panel)
	panel.sediakan(kapal, "kapal")
	panel.show_inventory()
	await get_tree().process_frame
	panel.call("_naik_semua")
	await get_tree().process_frame
	var simpanan: Array = kapal.get("simpanan")
	_semak(_ada_dura(simpanan, ID_BACKPACK, 79) and _ada_dura(simpanan, ID_BACKPACK, 100)
			and _ada_dura(simpanan, ID_DRILL, 81) and _ada_dura(simpanan, "drone_ringan", 64)
			and inv.senarai_barang.is_empty(),
		"SP1: Up semua pindah semua unit dengan durability masing-masing")
	panel.call("_turun_semua")
	await get_tree().process_frame
	var inv_list: Array = inv.senarai_barang
	_semak(kapal.get("simpanan").is_empty()
			and _ada_dura(inv_list, ID_BACKPACK, 79) and _ada_dura(inv_list, ID_BACKPACK, 100)
			and _ada_dura(inv_list, ID_DRILL, 81) and _ada_dura(inv_list, "drone_ringan", 64),
		"SP2: Down semua pulangkan durability tanpa hilang")
	# Ambil satu unit yang bukan hujung senarai (durability 79 vs 100).
	kapal.set("simpanan", _typed([
		_item(ID_BACKPACK, "Basic EVA Jetpack", 100),
		_item(ID_BACKPACK, "Basic EVA Jetpack", 79),
	]))
	_set_inv([])
	panel.call("segarkan")
	await get_tree().process_frame
	var entry_79: Dictionary = _cari_dura(kapal.get("simpanan"), ID_BACKPACK, 79)
	panel.call("_ambil", entry_79, true)
	await get_tree().process_frame
	_semak(_ada_dura(inv.senarai_barang, ID_BACKPACK, 79)
			and _ada_dura(kapal.get("simpanan"), ID_BACKPACK, 100)
			and not _ada_dura(kapal.get("simpanan"), ID_BACKPACK, 79),
		"SP4b: ambil unit 79 di hujung tengah kekalkan unit 100")
	# Simpan/ambil satu unit tepat ikut durability.
	kapal.get("simpanan").clear()
	_set_inv([
		_item(ID_BACKPACK, "Basic EVA Jetpack", 79),
		_item(ID_BACKPACK, "Basic EVA Jetpack", 100),
	])
	panel.call("segarkan")
	await get_tree().process_frame
	var bp79: Dictionary = inv.senarai_barang[0]
	panel.call("_simpan", bp79, true)
	await get_tree().process_frame
	var simpanan2: Array = kapal.get("simpanan")
	_semak(_ada_dura(simpanan2, ID_BACKPACK, 79) and not _ada_dura(simpanan2, ID_BACKPACK, 100)
			and _ada_dura(inv.senarai_barang, ID_BACKPACK, 100)
			and not _ada_dura(inv.senarai_barang, ID_BACKPACK, 79),
		"SP3: simpan satu Backpack pilih unit 79; unit 100 kekal di inventory")
	var entry_k: Dictionary = _cari_dura(kapal.get("simpanan"), ID_BACKPACK, 79)
	panel.call("_ambil", entry_k, true)
	await get_tree().process_frame
	_semak(_ada_dura(inv.senarai_barang, ID_BACKPACK, 79)
			and _ada_dura(inv.senarai_barang, ID_BACKPACK, 100)
			and kapal.get("simpanan").is_empty(),
		"SP4: ambil satu Backpack pulangkan unit 79 tanpa sentuh unit 100")
	# SP uid+durability: kapal save/load dan snapshot server tidak reset.
	kapal.get("simpanan").clear()
	_set_inv([
		_item(ID_DRILL, "Drill", 37, "sp_d"),
		_item(ID_BACKPACK, "Basic EVA Jetpack", 44, "sp_b"),
	])
	panel.call("_naik_semua")
	await get_tree().process_frame
	var simpanan_sp: Array = kapal.get("simpanan")
	_semak(_ada_uid_dura(simpanan_sp, "sp_d", 37) and _ada_uid_dura(simpanan_sp, "sp_b", 44),
		"SP9: kapal SP simpan uid + durability sebenar salinan")
	var data_sp: Dictionary = kapal.call("get_data_simpanan_tambahan")
	kapal.get("simpanan").clear()
	kapal.call("pakai_data_simpanan_tambahan", data_sp)
	var simpanan_sp2: Array = kapal.get("simpanan")
	_semak(_ada_uid_dura(simpanan_sp2, "sp_d", 37) and _ada_uid_dura(simpanan_sp2, "sp_b", 44),
		"SP10: save/load kapal SP kekal uid + durability")
	kapal.call("pakai_data_simpanan_tambahan", {"simpanan_kapal": [
		{"id": ID_DRILL, "nama": "Drill", "ikon_path": "", "scene_path": "",
			"kuantiti": 1, "durability": 33},
	]})
	var simpanan_lama: Array = kapal.get("simpanan")
	_semak(simpanan_lama.size() == 1 and DurRef.uid(simpanan_lama[0]) != ""
			and DurRef.nilai(simpanan_lama[0]) == 33,
		"SP11: data kapal lama tanpa uid dapat uid automatik dan durability 33 kekal")
	kapal.set("_tanda_simpanan_server", "")
	kapal.call("_pakai_simpanan_server", [{
		"id": ID_DRILL, "nama": "Drill", "ikon_path": "", "scene_path": "",
		"kuantiti": 1, "durability": 42, "uid": "srv_u",
	}])
	var simpanan_srv: Array = kapal.get("simpanan")
	_semak(_ada_uid_dura(simpanan_srv, "srv_u", 42),
		"SP12: snapshot server kapal kekal uid srv_u dan durability 42")
	panel.queue_free()
	kapal.queue_free()
	await get_tree().process_frame

	# Storage: simpan/ambil unit durability berbeza.
	var storage: Node2D = STORAGE_SCENE.instantiate()
	add_child(storage)
	await get_tree().process_frame
	storage.set("simpanan", [])
	_set_inv([
		_item(ID_BACKPACK, "Basic EVA Jetpack", 79),
		_item(ID_BACKPACK, "Basic EVA Jetpack", 100),
	])
	await get_tree().process_frame
	var st79: Dictionary = inv.senarai_barang[0]
	storage.call("_simpan", st79, true)
	await get_tree().process_frame
	var st_list: Array = storage.get("simpanan")
	_semak(_ada_dura(st_list, ID_BACKPACK, 79) and _ada_dura(inv.senarai_barang, ID_BACKPACK, 100),
		"SP5: Storage simpan pilih unit 79; unit 100 kekal")
	var st_entry: Dictionary = _cari_dura(storage.get("simpanan"), ID_BACKPACK, 79)
	storage.call("_ambil", st_entry, true)
	await get_tree().process_frame
	_semak(_ada_dura(inv.senarai_barang, ID_BACKPACK, 79)
			and _ada_dura(inv.senarai_barang, ID_BACKPACK, 100)
			and storage.get("simpanan").is_empty(),
		"SP6: Storage ambil pulangkan durability 79 dan kekalkan unit 100")
	storage.call("_naik_semua")
	await get_tree().process_frame
	_semak(_ada_dura(storage.get("simpanan"), ID_BACKPACK, 79)
			and _ada_dura(storage.get("simpanan"), ID_BACKPACK, 100),
		"SP7: Storage Up semua kekal durability")
	storage.call("_turun_semua")
	await get_tree().process_frame
	_semak(_ada_dura(inv.senarai_barang, ID_BACKPACK, 79)
			and _ada_dura(inv.senarai_barang, ID_BACKPACK, 100),
		"SP8: Storage Down semua kekal durability")
	storage.queue_free()
	await get_tree().process_frame
	_set_inv([])

# ==========================================================
# 3) MP: server autoriti, pemilihan unit ikut durability
# ==========================================================
func _klien_srv(srv, email: String, ws = null) -> void:
	srv._klien = {1: {
		"email": email, "pos": Vector2.ZERO, "dalam_kapal": false,
		"siap": false, "putus": false, "jenis_sambungan": "ws", "ws": ws,
	}}

func _uji_server() -> void:
	var srv = load("res://server/server.gd").new()
	var email := "dura.transfer@shootingstar.test"
	var ws := WsPalsu.new()
	_klien_srv(srv, email, ws)

	# Beg: semua item DURABLE, dua unit durability berbeza.
	srv._beg = {}
	var semua_beg_ok := true
	for id_v in DurRef.DURABLE:
		var id := str(id_v)
		srv._beg = {"1": {"x": 0.0, "y": 0.0, "simpanan": []}}
		srv.set("_beg_id_seterusnya", 2)
		srv._inventori_klien = {email: [
			_item(id, id, 37), _item(id, id, 73),
		]}
		srv.call("_beg_simpan", 1, {"beg": 1, "id": id, "jumlah": 1, "durability": 37})
		var beg_simpan: Array = (srv._beg["1"] as Dictionary).get("simpanan", [])
		var inv_sisa: Array = srv.call("_konteks_inventori_email", email)
		if not (_ada_dura(beg_simpan, id, 37) and not _ada_dura(beg_simpan, id, 73)
				and _ada_dura(inv_sisa, id, 73) and not _ada_dura(inv_sisa, id, 37)):
			semua_beg_ok = false
			_semak(false, "M1: beg simpan %s pilih durability 37" % id)
		srv._inventori_klien = {email: []}
		srv.call("_beg_ambil", 1, {"beg": 1, "id": id, "jumlah": 1, "durability": 37})
		var inv_ambil: Array = srv.call("_konteks_inventori_email", email)
		var beg_baki_loop: Array = (srv._beg["1"] as Dictionary).get("simpanan", [])
		if not (_ada_dura(inv_ambil, id, 37) and not _ada_dura(beg_baki_loop, id, 37)):
			semua_beg_ok = false
			_semak(false, "M1: beg ambil %s kekal durability 37" % id)
	_semak(semua_beg_ok, "M1: server beg simpan/ambil pilih dan kekalkan durability untuk semua item DURABLE")
	srv._beg = {"1": {"x": 0.0, "y": 0.0, "simpanan": [
		_item(ID_BACKPACK, "Basic EVA Jetpack", 79),
		_item(ID_BACKPACK, "Basic EVA Jetpack", 100),
	]}}
	srv._inventori_klien = {email: [
		_item(ID_BACKPACK, "Basic EVA Jetpack", 100),
		_item(ID_BACKPACK, "Basic EVA Jetpack", 79),
	]}
	srv.call("_beg_ambil", 1, {"beg": 1, "id": ID_BACKPACK, "jumlah": 1, "durability": 100})
	var beg_baki: Array = (srv._beg["1"] as Dictionary).get("simpanan", [])
	var inv_ambil2: Array = srv.call("_konteks_inventori_email", email)
	var bil100 := 0
	for e in inv_ambil2:
		if str(e.get("id", "")) == ID_BACKPACK and DurRef.nilai(e) == 100:
			bil100 += 1
	_semak(bil100 == 2 and _ada_dura(beg_baki, ID_BACKPACK, 79)
			and not _ada_dura(beg_baki, ID_BACKPACK, 100),
		"M2: server beg ambil pilih unit 100 sebenar, bukan unit 79")
	srv._beg = {"1": {"x": 0.0, "y": 0.0, "simpanan": []}}
	srv._inventori_klien = {email: [
		_item(ID_BACKPACK, "Basic EVA Jetpack", 79),
		_item(ID_BACKPACK, "Basic EVA Jetpack", 100),
	]}
	srv.call("_beg_simpan", 1, {"beg": 1, "id": ID_BACKPACK, "jumlah": 1, "durability": 79})
	var beg_baru_list: Array = (srv._beg["1"] as Dictionary).get("simpanan", [])
	var inv_simpan2: Array = srv.call("_konteks_inventori_email", email)
	_semak(_ada_dura(beg_baru_list, ID_BACKPACK, 79)
			and not _ada_dura(beg_baru_list, ID_BACKPACK, 100)
			and _ada_dura(inv_simpan2, ID_BACKPACK, 100),
		"M3: server beg simpan pilih unit 79, unit 100 kekal di inventori")

	# Storage: simpan/ambil unit durability berbeza.
	srv._storage = [{"x": 0.0, "y": 0.0, "hp": 10, "simpanan": []}]
	srv._inventori_klien = {email: [
		_item(ID_BACKPACK, "Basic EVA Jetpack", 79),
		_item(ID_BACKPACK, "Basic EVA Jetpack", 100),
	]}
	srv.call("_storage_aksi", 1, {"x": 0.0, "y": 0.0, "aksi": "simpan",
		"id": ID_BACKPACK, "jumlah": 1, "durability": 79})
	var st_simpan: Array = (srv._storage[0] as Dictionary).get("simpanan", [])
	var inv_setelah_simpan: Array = srv.call("_konteks_inventori_email", email)
	_semak(_ada_dura(st_simpan, ID_BACKPACK, 79) and not _ada_dura(st_simpan, ID_BACKPACK, 100)
			and _ada_dura(inv_setelah_simpan, ID_BACKPACK, 100)
			and not _ada_dura(inv_setelah_simpan, ID_BACKPACK, 79),
		"M4: server storage simpan pilih unit 79; unit 100 kekal")
	srv._inventori_klien = {email: []}
	(srv._storage[0] as Dictionary)["simpanan"] = [
		_item(ID_BACKPACK, "Basic EVA Jetpack", 100),
		_item(ID_BACKPACK, "Basic EVA Jetpack", 79),
	]
	srv.call("_storage_aksi", 1, {"x": 0.0, "y": 0.0, "aksi": "ambil",
		"id": ID_BACKPACK, "jumlah": 1, "durability": 79})
	var inv_ambil3: Array = srv.call("_konteks_inventori_email", email)
	_semak(_ada_dura(inv_ambil3, ID_BACKPACK, 79)
			and _ada_dura((srv._storage[0] as Dictionary).get("simpanan", []), ID_BACKPACK, 100)
			and not _ada_dura((srv._storage[0] as Dictionary).get("simpanan", []), ID_BACKPACK, 79),
		"M5: server storage ambil pulangkan 79 dan kekalkan 100")
	# Uji semua id DURABLE untuk storage simpan/ambil.
	var semua_st_ok := true
	for id_v in DurRef.DURABLE:
		var id := str(id_v)
		srv._storage = [{"x": 0.0, "y": 0.0, "hp": 10, "simpanan": []}]
		srv._inventori_klien = {email: [_item(id, id, 42)]}
		srv.call("_storage_aksi", 1, {"x": 0.0, "y": 0.0, "aksi": "simpan",
			"id": id, "jumlah": 1, "durability": 42})
		var st_l: Array = (srv._storage[0] as Dictionary).get("simpanan", [])
		srv._inventori_klien = {email: []}
		srv.call("_storage_aksi", 1, {"x": 0.0, "y": 0.0, "aksi": "ambil",
			"id": id, "jumlah": 1, "durability": 42})
		var inv_l: Array = srv.call("_konteks_inventori_email", email)
		var st_baki_l: Array = (srv._storage[0] as Dictionary).get("simpanan", [])
		if not (_ada_dura(st_l, id, 42) and _ada_dura(inv_l, id, 42)
				and not _ada_dura(st_baki_l, id, 42)):
			semua_st_ok = false
			_semak(false, "M6: storage %s kekal durability 42" % id)
	_semak(semua_st_ok, "M6: server storage simpan/ambil kekal durability semua item DURABLE")

	# Kapal: ke_kapal/ke_beg pilih unit ikut durability.
	var kapal: Dictionary = srv.call("_kapal_norm", {
		"jenis": "kapal_kecil", "pemilik": email, "x": 0.0, "y": 0.0,
		"penunggang": 1, "simpanan": [],
	}, 1)
	srv._kapal = {1: kapal}
	srv._inventori_klien = {email: [
		_item(ID_BACKPACK, "Basic EVA Jetpack", 79),
		_item(ID_BACKPACK, "Basic EVA Jetpack", 100),
	]}
	srv.call("_kapal_pindah", 1, {"kapal": 1, "id": ID_BACKPACK, "jumlah": 1,
		"arah": "ke_kapal", "durability": 79})
	var kapal_simpan: Array = kapal.get("simpanan", [])
	var inv_kapal1: Array = srv.call("_konteks_inventori_email", email)
	_semak(_ada_dura(kapal_simpan, ID_BACKPACK, 79) and not _ada_dura(kapal_simpan, ID_BACKPACK, 100)
			and _ada_dura(inv_kapal1, ID_BACKPACK, 100),
		"M7: server kapal ke_kapal pilih unit 79; unit 100 kekal")
	srv.call("_kapal_pindah", 1, {"kapal": 1, "id": ID_BACKPACK, "jumlah": 1,
		"arah": "ke_beg", "durability": 79})
	var inv_kapal2: Array = srv.call("_konteks_inventori_email", email)
	_semak(kapal.get("simpanan", []).is_empty() and _ada_dura(inv_kapal2, ID_BACKPACK, 79)
			and _ada_dura(inv_kapal2, ID_BACKPACK, 100),
		"M8: server kapal ke_beg pulangkan durability 79")

	# Kapal MP: uid + durability server autoriti dua arah.
	var kapal_uid: Dictionary = srv.call("_kapal_norm", {
		"jenis": "kapal_kecil", "pemilik": email, "x": 0.0, "y": 0.0,
		"penunggang": 1, "simpanan": [],
	}, 1)
	srv._kapal = {1: kapal_uid}
	srv._inventori_klien = {email: [_item(ID_DRILL, "Drill", 55, "u_drill")]}
	srv.call("_kapal_pindah", 1, {"kapal": 1, "id": ID_DRILL, "jumlah": 1,
		"arah": "ke_kapal", "durability": 100, "uid": "u_drill"})
	var kp_uid: Array = kapal_uid.get("simpanan", [])
	_semak(kp_uid.size() == 1 and DurRef.uid(kp_uid[0]) == "u_drill"
			and DurRef.nilai(kp_uid[0]) == 55,
		"M8b: server kapal ke_kapal ikut uid dan durability server 55 (bukan 100 klien)")
	srv.call("_kapal_pindah", 1, {"kapal": 1, "id": ID_DRILL, "jumlah": 1,
		"arah": "ke_beg", "durability": 100, "uid": "u_drill"})
	var inv_u: Array = srv.call("_konteks_inventori_email", email)
	_semak(kapal_uid.get("simpanan", []).is_empty()
			and _ada_uid_dura(inv_u, "u_drill", 55),
		"M8c: server kapal ke_beg pulangkan salinan uid u_drill durability 55")
	var norm_u: Dictionary = srv.call("_kapal_norm", {
		"jenis": "kapal_kecil", "pemilik": email, "x": 0.0, "y": 0.0,
		"penunggang": 1, "simpanan": [
			{"id": ID_DRILL, "nama": "Drill", "ikon_path": "", "scene_path": "",
				"kuantiti": 2, "durability": 40},
		],
	}, 1)
	var norm_l: Array = norm_u.get("simpanan", [])
	var uid_norm_unik: bool = norm_l.size() == 2 and DurRef.uid(norm_l[0]) != "" \
		and DurRef.uid(norm_l[1]) != "" and DurRef.uid(norm_l[0]) != DurRef.uid(norm_l[1])
	_semak(uid_norm_unik and DurRef.nilai(norm_l[0]) == 40 and DurRef.nilai(norm_l[1]) == 40,
		"M8d: _kapal_norm bagi salinan lama berbilang uid unik dan durability sama")

	# Drop dari pemain/kapal/beg/storan kekal durability dan pilih unit tepat.
	srv._beg = {}
	srv.set("_beg_id_seterusnya", 1)
	srv._inventori_klien = {email: [
		_item(ID_BACKPACK, "Basic EVA Jetpack", 79),
		_item(ID_BACKPACK, "Basic EVA Jetpack", 100),
	]}
	srv.call("_inventori_drop", 1, {"sumber": "pemain", "id": ID_BACKPACK,
		"jumlah": 1, "durability": 79})
	var drop_pemain_ok := false
	for b in srv._beg.values():
		if typeof(b) == TYPE_DICTIONARY and _ada_dura(b.get("simpanan", []), ID_BACKPACK, 79):
			drop_pemain_ok = true
	_semak(drop_pemain_ok and _ada_dura(srv.call("_konteks_inventori_email", email), ID_BACKPACK, 100)
			and not _ada_dura(srv.call("_konteks_inventori_email", email), ID_BACKPACK, 79),
		"M9: server drop pemain hantar unit 79 dan beg simpan 79")
	srv._beg = {}
	srv.set("_beg_id_seterusnya", 1)
	srv._storage = [{"x": 0.0, "y": 0.0, "hp": 10, "simpanan": [
		_item(ID_BACKPACK, "Basic EVA Jetpack", 79),
		_item(ID_BACKPACK, "Basic EVA Jetpack", 100),
	]}]
	srv.call("_inventori_drop", 1, {"sumber": "storan", "x": 0.0, "y": 0.0,
		"id": ID_BACKPACK, "jumlah": 1, "durability": 100})
	var drop_st_ok := false
	for b in srv._beg.values():
		if typeof(b) == TYPE_DICTIONARY and _ada_dura(b.get("simpanan", []), ID_BACKPACK, 100):
			drop_st_ok = true
	_semak(drop_st_ok and _ada_dura((srv._storage[0] as Dictionary).get("simpanan", []), ID_BACKPACK, 79)
			and not _ada_dura((srv._storage[0] as Dictionary).get("simpanan", []), ID_BACKPACK, 100),
		"M10: server drop storan pilih unit 100, baki 79 kekal")
	srv._beg = {}
	srv.set("_beg_id_seterusnya", 1)
	kapal["simpanan"] = [
		_item(ID_BACKPACK, "Basic EVA Jetpack", 79),
		_item(ID_BACKPACK, "Basic EVA Jetpack", 100),
	]
	srv._kapal = {1: kapal}
	srv.call("_inventori_drop", 1, {"sumber": "kapal", "kapal": 1,
		"id": ID_BACKPACK, "jumlah": 1, "durability": 79})
	var drop_kapal_ok := false
	for b in srv._beg.values():
		if typeof(b) == TYPE_DICTIONARY and _ada_dura(b.get("simpanan", []), ID_BACKPACK, 79):
			drop_kapal_ok = true
	_semak(drop_kapal_ok and _ada_dura(kapal.get("simpanan", []), ID_BACKPACK, 100)
			and not _ada_dura(kapal.get("simpanan", []), ID_BACKPACK, 79),
		"M11: server drop kapal pilih unit 79, baki 100 kekal")
	srv._beg = {"1": {"x": 0.0, "y": 0.0, "simpanan": [
		_item(ID_BACKPACK, "Basic EVA Jetpack", 79),
		_item(ID_BACKPACK, "Basic EVA Jetpack", 100),
	]}}
	srv.set("_beg_id_seterusnya", 2)
	srv.call("_inventori_drop", 1, {"sumber": "beg", "beg": 1,
		"id": ID_BACKPACK, "jumlah": 1, "durability": 100})
	var drop_beg_ok := false
	for key_b in srv._beg.keys():
		if str(key_b) == "1":
			continue
		if typeof(srv._beg[key_b]) == TYPE_DICTIONARY and _ada_dura(srv._beg[key_b].get("simpanan", []), ID_BACKPACK, 100):
			drop_beg_ok = true
	_semak(drop_beg_ok and _ada_dura((srv._beg["1"] as Dictionary).get("simpanan", []), ID_BACKPACK, 79)
			and not _ada_dura((srv._beg["1"] as Dictionary).get("simpanan", []), ID_BACKPACK, 100),
		"M12: server drop beg pilih unit 100, baki 79 kekal")

	# Repair equipped di server: kemas kini peta 100 dan hantar equip_dura.
	ws.mesej.clear()
	_klien_srv(srv, email, ws)
	var klien: Dictionary = srv._klien[1]
	klien["peralatan"] = {"backpack": ID_BACKPACK, "head": ID_HELMET}
	klien["peralatan_dura"] = {"backpack": 79, "head": 55}
	klien["tool_weapon"] = {"right_hand": ID_DRILL}
	klien["tool_weapon_dura"] = {"right_hand": 81}
	srv._klien[1] = klien
	srv._fabricator_pemain = [{
		"x": 10.0, "y": 20.0, "hp": 2, "resipi": 0, "kuantiti": 1, "sedang": false,
		"berhenti": false, "baki": 0, "jumlah": 0, "unit_selesai": 0, "masa": 0.0,
		"has_power": true, "hasil": [],
	}]
	srv._inventori_klien = {email: [
		{"id": "item_0009", "nama": "Steel", "ikon_path": "",
			"scene_path": "", "kuantiti": 20},
		{"id": "item_0046", "nama": "Oxyfuel", "ikon_path": "",
			"scene_path": "", "kuantiti": 20},
	]}
	srv.call("_dur_repair_scrap", 1, {"id": ID_BACKPACK, "durability": 79,
		"sumber": "dipakai", "jenis": "aurora", "slot": "backpack",
		"x": 10.0, "y": 20.0}, "repair")
	var klien2: Dictionary = srv._klien[1]
	_semak(int((klien2.get("peralatan_dura", {}) as Dictionary).get("backpack", -1)) == 100
			and int((klien2.get("peralatan_dura", {}) as Dictionary).get("head", -1)) == 55,
		"M13: repair server set durability Backpack equipped 100 (slot lain kekal)")
	var mesej_ed := false
	for m in ws.mesej:
		if typeof(m) == TYPE_DICTIONARY and str(m.get("kesan", "")) == "equip_dura":
			var ed: Dictionary = m.get("equip_dura", {})
			if int((ed.get("peralatan", {}) as Dictionary).get("backpack", -1)) == 100:
				mesej_ed = true
	_semak(mesej_ed, "M14: repair server hantar kemas kini equip_dura 100 ke klien")
	srv.call("_dur_repair_scrap", 1, {"id": ID_DRILL, "durability": 81,
		"sumber": "dipakai", "jenis": "senjata", "slot": "right_hand",
		"x": 10.0, "y": 20.0}, "repair")
	var klien3: Dictionary = srv._klien[1]
	_semak(int((klien3.get("tool_weapon_dura", {}) as Dictionary).get("right_hand", -1)) == 100,
		"M15: repair server set durability Drill equipped 100")
	# Scrap item inventory: pilih unit ikut durability.
	srv._inventori_klien = {email: [
		_item(ID_DRILL, "Drill", 81),
		_item(ID_DRILL, "Drill", 100),
	]}
	srv._fabricator_pemain[0]["hasil"] = []
	srv.call("_dur_repair_scrap", 1, {"id": ID_DRILL, "durability": 81,
		"sumber": "pemain", "x": 10.0, "y": 20.0}, "scrap")
	var inv_scrap: Array = srv.call("_konteks_inventori_email", email)
	_semak(_ada_dura(inv_scrap, ID_DRILL, 100) and not _ada_dura(inv_scrap, ID_DRILL, 81),
		"M16: scrap server buang unit durability 81, unit 100 kekal")

	# Simpan/muat server: durability dalam fail inventori/equip.
	srv._inventori_kotor = true
	srv._simpan_inventori()
	srv._inventori_klien = {}
	srv._muat_inventori()
	var inv_disk: Array = srv.call("_konteks_inventori_email", email)
	_semak(_ada_dura(inv_disk, ID_DRILL, 100),
		"M17: simpan/muat inventori server kekal durability 100")

	# MP: server kurangkan durability setiap aksi dan hantar snapshot ke klien.
	_klien_srv(srv, email, ws)
	var kd: Dictionary = srv._klien[1]
	kd["siap"] = true
	kd["pos_dihantar"] = true
	kd["lokasi"] = Vector2.ZERO
	kd["state"] = "base"
	kd["dalam_kapal"] = false
	kd["rot"] = 0.0
	kd["rot_visual"] = 0.0
	kd["bergerak"] = false
	kd["jantina"] = "lelaki"
	kd["kepala"] = 87
	kd["aurora"] = 16
	kd["peralatan"] = {"backpack": ID_BACKPACK, "head": ID_HELMET}
	kd["peralatan_dura"] = {"backpack": 100, "head": 45}
	kd["tool_weapon"] = {"left_hand": "item_0044", "right_hand": ID_DRILL, "drone": "drone_ringan"}
	kd["tool_weapon_dura"] = {"left_hand": 70, "right_hand": 100, "drone": 100}
	kd["equip_rev"] = 3
	srv._klien[1] = kd
	srv._inventori_klien = {email: []}
	ws.mesej.clear()
	var drill_baru = srv.call("_dur_turun_alat_tangan", 1, ID_DRILL, 1)
	var msg_drill: Dictionary = _mesej_equip_dura(ws)
	_semak(drill_baru == 99
			and int((srv._klien[1].get("tool_weapon_dura", {}) as Dictionary).get("right_hand", -1)) == 99
			and int(((msg_drill.get("equip_dura", {}) as Dictionary).get("tool_weapon", {}) as Dictionary).get("right_hand", -1)) == 99,
		"M18: server kurangkan Drill 100->99 dan hantar equip_dura ke klien")
	ws.mesej.clear()
	var drone_baru = srv.call("_dur_turun_alat_klien", 1, "drone", 1)
	var msg_drone: Dictionary = _mesej_equip_dura(ws)
	_semak(drone_baru == 99
			and int((srv._klien[1].get("tool_weapon_dura", {}) as Dictionary).get("drone", -1)) == 99
			and int(((msg_drone.get("equip_dura", {}) as Dictionary).get("tool_weapon", {}) as Dictionary).get("drone", -1)) == 99,
		"M19: server kurangkan drone 100->99 dan hantar equip_dura ke klien")
	ws.mesej.clear()
	var kapak_baru = srv.call("_dur_turun_alat_tangan", 1, "item_0044", 1)
	var msg_kapak: Dictionary = _mesej_equip_dura(ws)
	_semak(kapak_baru == 69
			and int((srv._klien[1].get("tool_weapon_dura", {}) as Dictionary).get("left_hand", -1)) == 69
			and int(((msg_kapak.get("equip_dura", {}) as Dictionary).get("tool_weapon", {}) as Dictionary).get("left_hand", -1)) == 69,
		"M20: server kurangkan Pickaxe 70->69 dan hantar equip_dura ke klien")
	ws.mesej.clear()
	srv.call("_dur_guna", 1, {"jenis": "aurora", "slot": "backpack", "n": 1})
	var msg_aurora: Dictionary = _mesej_equip_dura(ws)
	_semak(int((srv._klien[1].get("peralatan_dura", {}) as Dictionary).get("backpack", -1)) == 99
			and int(((msg_aurora.get("equip_dura", {}) as Dictionary).get("peralatan", {}) as Dictionary).get("backpack", -1)) == 99,
		"M21: server kurangkan Basic EVA Jetpack 100->99 melalui dur_guna")
	# dur_sync lama dengan nilai 100 tidak boleh menimpa nilai server 99.
	ws.mesej.clear()
	srv.call("_dur_sync", 1, {"data": {
		"tool_weapon": {"right_hand": 100, "left_hand": 100, "drone": 100},
		"peralatan": {"backpack": 100, "head": 100},
	}})
	var msg_sync: Dictionary = _mesej_equip_dura(ws)
	_semak(int((srv._klien[1].get("tool_weapon_dura", {}) as Dictionary).get("right_hand", -1)) == 99
			and int((srv._klien[1].get("peralatan_dura", {}) as Dictionary).get("backpack", -1)) == 99
			and int(((msg_sync.get("equip_dura", {}) as Dictionary).get("tool_weapon", {}) as Dictionary).get("right_hand", -1)) == 99,
		"M22: dur_sync klien lama tidak timpa durability server; server pulangkan snapshot 99")
	# Pesan pos lama (rev salah) tidak boleh timpa durability/item rosak.
	ws.mesej.clear()
	srv.call("_mesej_masuk", 1, JSON.stringify({
		"type": "pos", "x": 0.0, "y": 0.0, "state": "base",
		"equip_rev": 3,
		"tool_weapon": {"left_hand": "item_0044", "right_hand": ID_DRILL, "drone": "drone_ringan"},
		"peralatan": {"backpack": ID_BACKPACK, "head": ID_HELMET},
		"equip_dura": {"tool_weapon": {"right_hand": 100}, "peralatan": {"backpack": 100}},
	}))
	var msg_pos: Dictionary = _mesej_equip_dura(ws)
	_semak(int((srv._klien[1].get("tool_weapon_dura", {}) as Dictionary).get("right_hand", -1)) == 99
			and int((srv._klien[1].get("peralatan_dura", {}) as Dictionary).get("backpack", -1)) == 99
			and int(((msg_pos.get("equip_dura", {}) as Dictionary).get("peralatan", {}) as Dictionary).get("backpack", -1)) == 99,
		"M23: pos lama rev lama tidak timpa durability server; server hantar snapshot")
	# Aurora rosak (0) masuk inventori dan disenaraikan untuk repair.
	srv._inventori_klien = {email: [
		{"id": "item_0009", "nama": "Steel", "ikon_path": "", "scene_path": "", "kuantiti": 20},
		{"id": "item_0046", "nama": "Oxyfuel", "ikon_path": "", "scene_path": "", "kuantiti": 20},
	]}
	kd = srv._klien[1]
	kd["peralatan_dura"]["backpack"] = 1
	srv._klien[1] = kd
	ws.mesej.clear()
	srv.call("_dur_guna", 1, {"jenis": "aurora", "slot": "backpack", "n": 1})
	var kd_rosak: Dictionary = srv._klien[1]
	var inv_bp_rosak: Array = srv.call("_konteks_inventori_email", email)
	var msg_bp_rosak: Dictionary = _mesej_equip_dura(ws)
	_semak(not (kd_rosak.get("peralatan", {}) as Dictionary).has("backpack")
			and not ((kd_rosak.get("peralatan_dura", {}) as Dictionary).has("backpack"))
			and _ada_dura(inv_bp_rosak, ID_BACKPACK, 0)
			and not ((msg_bp_rosak.get("peralatan", {}) as Dictionary).has("backpack"))
			and not (((msg_bp_rosak.get("equip_dura", {}) as Dictionary).get("peralatan", {}) as Dictionary).has("backpack")),
		"M24: Basic EVA Jetpack rosak 0 dibuang dari equipped, masuk inventory 0, dan dihantar ke klien")
	srv.call("_dur_repair_scrap", 1, {"id": ID_BACKPACK, "durability": 0,
		"sumber": "pemain", "x": 10.0, "y": 20.0}, "repair")
	var inv_bp_baik: Array = srv.call("_konteks_inventori_email", email)
	_semak(_ada_dura(inv_bp_baik, ID_BACKPACK, 100) and not _ada_dura(inv_bp_baik, ID_BACKPACK, 0),
		"M25: repair server item rosak 0 dalam inventory pulangkan ke 100")
	# Drill rosak (0) dibuang dari tangan dan masuk inventory 0.
	kd = srv._klien[1]
	kd["tool_weapon"] = {"right_hand": ID_DRILL}
	kd["tool_weapon_dura"] = {"right_hand": 1}
	srv._klien[1] = kd
	srv._inventori_klien[email] = [{"id": "item_0009", "nama": "Steel", "ikon_path": "", "scene_path": "", "kuantiti": 20}]
	ws.mesej.clear()
	var drill_patah = srv.call("_dur_turun_alat_tangan", 1, ID_DRILL, 1)
	var kd_patah: Dictionary = srv._klien[1]
	var inv_drill_patah: Array = srv.call("_konteks_inventori_email", email)
	var msg_drill_patah: Dictionary = _mesej_equip_dura(ws)
	_semak(drill_patah == 0
			and not (kd_patah.get("tool_weapon", {}) as Dictionary).has("right_hand")
			and not ((kd_patah.get("tool_weapon_dura", {}) as Dictionary).has("right_hand"))
			and _ada_dura(inv_drill_patah, ID_DRILL, 0)
			and not (((msg_drill_patah.get("tool_weapon", {}) as Dictionary).has("right_hand"))),
		"M26: Drill rosak 0 auto-unequip, masuk inventory 0, dan dihantar ke klien")
	# Pemain klien: handler equip_dura kemas kini slot + durability + UI.
	var mw = load("res://scene/level_3/MultiplayerWorld.gd").new()
	add_child(mw)
	var pemain_c := _pemain_uji
	pemain_c.set_meta("equip_dipindah", true)
	EquipAuroraRef.set_slot_items(pemain_c, {"backpack": ID_BACKPACK})
	EquipAuroraRef.set_dura(pemain_c, "backpack", 50)
	EquipSenjataRef.set_slot(pemain_c, "right_hand", ID_DRILL,
		{"id": ID_DRILL, "nama": "Drill", "durability": 90})
	mw.call("_on_kesan_update", {
		"kesan": "equip_dura", "equip_rev": 7,
		"equip_dura": {"tool_weapon": {"right_hand": 89}, "peralatan": {"backpack": 49}},
		"tool_weapon": {"right_hand": ID_DRILL}, "peralatan": {"backpack": ID_BACKPACK},
		"aurora": 16,
	})
	_semak(int(mw.get("_equip_rev")) == 7
			and EquipAuroraRef.dura_slot(pemain_c, "backpack") == 49
			and int(DurRef.data_alat(pemain_c, "right_hand").get("durability", -1)) == 89,
		"M27: klien terima equip_dura kemas kini durability Backpack 49 dan Drill 89")
	mw.call("_on_kesan_update", {
		"kesan": "equip_dura", "equip_rev": 8,
		"equip_dura": {"tool_weapon": {}, "peralatan": {"backpack": 48}},
		"tool_weapon": {}, "peralatan": {"backpack": ID_BACKPACK},
		"aurora": 16,
	})
	_semak(int(mw.get("_equip_rev")) == 8
			and EquipSenjataRef.item_slot(pemain_c, "right_hand") == ""
			and EquipAuroraRef.dura_slot(pemain_c, "backpack") == 48,
		"M28: klien equip_dura buang Drill rosak dan kemas kini Backpack 48")
	_uji_mp_klien_kapal(srv, email)
	mw.queue_free()
	await get_tree().process_frame
	EquipAuroraRef.set_slot_items(pemain_c, {})
	EquipSenjataRef.set_slot_items(pemain_c, {})
	srv.free()

## MP klien: snapshot kapal bawa uid/durability; double-tap(_ambil), drag
## (_pindah_satu) dan Down(_turun_semua) hantar uid sebenar dan server terima.
func _uji_mp_klien_kapal(srv, email: String) -> void:
	NetworkManager.aktif = true
	NetworkManager.is_ready = true
	NetworkManager.mod_server = false
	SaveManager.sesi_mp = true
	var kapal_node: Node2D = SHIP_SCENE.instantiate()
	add_child(kapal_node)
	kapal_node.set_meta("id_server", 99)
	kapal_node.add_to_group("Spaceship")
	var panel = PanelUjiKapal.new()
	add_child(panel)
	panel.sediakan(kapal_node, "kapal")
	var kaedah: Array = ["double", "drag", "down"]
	for kaedah_v in kaedah:
		var m: String = str(kaedah_v)
		var kapal_mp: Dictionary = srv.call("_kapal_norm", {
			"jenis": "kapal_kecil", "pemilik": email, "x": 0.0, "y": 0.0,
			"penunggang": 1, "simpanan": [],
		}, 1)
		srv._kapal = {99: kapal_mp}
		srv._inventori_klien = {email: [_item(ID_DRILL, "Drill", 55, "u_mp")]}
		srv.call("_kapal_pindah", 1, {"kapal": 99, "id": ID_DRILL, "jumlah": 1,
			"arah": "ke_kapal", "durability": 55, "uid": "u_mp"})
		kapal_node.set("_tanda_simpanan_server", "")
		kapal_node.call("_pakai_simpanan_server",
			(kapal_mp.get("simpanan", []) as Array).duplicate(true))
		var snap: Array = kapal_node.get("simpanan")
		if snap.size() != 1 or DurRef.uid(snap[0]) != "u_mp" or DurRef.nilai(snap[0]) != 55:
			_semak(false, "M29-%s: snapshot kapal klien kekal uid/dura 55" % m)
		panel.hantar.clear()
		var entri: Dictionary = (kapal_node.get("simpanan") as Array)[0]
		if m == "double":
			panel.call("_ambil", entri, false)
		elif m == "drag":
			panel.call("_pindah_satu", entri, true)
		else:
			panel.call("_turun_semua")
		var msg: Dictionary = panel.hantar[0] if not panel.hantar.is_empty() else {}
		if not msg.is_empty():
			srv.call("_kapal_pindah", 1, msg)
		var inv_mp: Array = srv.call("_konteks_inventori_email", email)
		_semak(not msg.is_empty() and str(msg.get("arah", "")) == "ke_beg"
				and int(msg.get("durability", -1)) == 55 and str(msg.get("uid", "")) == "u_mp"
				and kapal_mp.get("simpanan", []).is_empty()
				and _ada_uid_dura(inv_mp, "u_mp", 55),
			"M29-%s: MP ambil balik kapal berjaya dengan uid + durability 55" % m)
	panel.queue_free()
	kapal_node.queue_free()
	NetworkManager.aktif = false
	NetworkManager.is_ready = false
	NetworkManager.socket = null
	NetworkManager.pengangkutan = "ws"
	SaveManager.sesi_mp = false

func _jalan() -> void:
	_pemain_uji = _buat_pemain()
	await get_tree().process_frame
	await _uji_ui()
	await _uji_sp()
	_semak(_pemain_uji != null and is_instance_valid(_pemain_uji), "S0: pemain ujian wujud")
	_uji_server()
	print("HASIL DURABILITY UI/TRANSFER: " + ("LULUS" if lulus else "GAGAL"))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
