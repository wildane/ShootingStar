extends Node2D

## Ujian regresi identiti item durable (uid tunggal):
## - SP (default) dan MP (-- --mod=mp): dua pistol id sama (satu rosak, satu
##   penuh + upgrade) kekal dengan uid, durability dan upgrade masing-masing
##   melalui beg, equip dua tangan, Ship, Storage dan kembali ke beg.
## - Cloning: dua salinan uid sama -> satu dapat uid baharu, tiada entri hilang.
## - Mati dan ambil balik semua dari beg: dua pistol masih dua (SP & MP).
## - Stack bahan kekal stack tanpa uid per unit.

const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const SHIP_SCENE := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const STORAGE_SCENE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const HEALTH_SCRIPT := preload("res://scene/astro/HealthComponent.gd")
const DurRef := preload("res://scene/Item/Durability.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const GunUpgradeRef := preload("res://scene/astro/GunUpgrade.gd")

const ID_GUN := "item_0043"
const ID_STEEL := "item_0009"
const DURA_LOW := 25
const DURA_GOOD := 110
const UPGRADE_GOOD := 1
const SLOT_UJI := "slot_uji_identiti_durable"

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
var mp_mode: bool = false
var _pemain: CharacterBody2D = null
var _panel_tw: Control = null
var _panel_eq: Control = null
var _srv = null
var _ws: WsPalsu = null
var _email: String = ""

func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	SaveManager.sesi_mp = false
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _pistol(dura: int, uid: String = "", lamp: bool = false, upg: int = 0) -> Dictionary:
	var d: Dictionary = {
		"id": ID_GUN, "nama": "Basic EVA Blaster", "ikon": null,
		"ikon_path": "", "scene_path": "", "kuantiti": 1, "durability": dura,
	}
	if uid != "":
		d["uid"] = uid
	if lamp:
		d["lamp"] = true
	if upg > 0:
		d["upgrade_dura"] = upg
	return d

func _steel(q: int) -> Dictionary:
	return {
		"id": ID_STEEL, "nama": "Steel", "ikon": null, "ikon_path": "",
		"scene_path": "", "kuantiti": q,
	}

func _padan(e: Dictionary, uid: String, dura: int, lamp: bool, upg: int) -> bool:
	if e.is_empty() or str(e.get("id", "")) != ID_GUN:
		return false
	if DurRef.uid(e) != uid or DurRef.nilai(e) != dura:
		return false
	if GunUpgradeRef.lamp_terpasang(e) != lamp:
		return false
	return GunUpgradeRef.level_dura(e) == upg

func _pistol_ok(senarai, uid_low: String, uid_good: String) -> bool:
	if typeof(senarai) != TYPE_ARRAY:
		return false
	var bil: int = 0
	var ada_low: bool = false
	var ada_good: bool = false
	for e in (senarai as Array):
		if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != ID_GUN:
			continue
		bil += 1
		if _padan(e, uid_low, DURA_LOW, false, 0):
			ada_low = true
		if _padan(e, uid_good, DURA_GOOD, true, UPGRADE_GOOD):
			ada_good = true
	return bil == 2 and ada_low and ada_good

func _bil_pistol(senarai) -> int:
	if typeof(senarai) != TYPE_ARRAY:
		return 0
	var n: int = 0
	for e in (senarai as Array):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_GUN:
			n += 1
	return n

func _cari_uid(senarai, uid_item: String) -> Dictionary:
	if typeof(senarai) != TYPE_ARRAY or uid_item == "":
		return {}
	for e in (senarai as Array):
		if typeof(e) == TYPE_DICTIONARY and DurRef.uid(e) == uid_item:
			return e
	return {}

func _cari_dura(senarai, dura: int) -> Dictionary:
	if typeof(senarai) != TYPE_ARRAY:
		return {}
	for e in (senarai as Array):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_GUN \
				and DurRef.nilai(e) == dura:
			return e
	return {}

func _uid_unik_semua(senarai) -> bool:
	var dilihat: Dictionary = {}
	for e in (senarai as Array):
		if typeof(e) != TYPE_DICTIONARY or not DurRef.ada(str(e.get("id", ""))):
			continue
		var u: String = DurRef.uid(e)
		if u == "" or dilihat.has(u):
			return false
		dilihat[u] = true
	return true

func _set_inv(senarai: Array) -> void:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)

func _buat_pemain() -> CharacterBody2D:
	var p := CharacterBody2D.new()
	p.name = "PemainIdentiti"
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

func _cari_beg(pos: Vector2, radius: float = 40.0) -> Node:
	for b in get_tree().get_nodes_in_group("BegBarang"):
		if b is Node2D and (b as Node2D).global_position.distance_to(pos) <= radius:
			return b
	return null

# ==========================================================
# SP
# ==========================================================
func _siap_sp() -> void:
	_pemain = _buat_pemain()
	await get_tree().process_frame
	_panel_tw = SHIP_PANEL.new()
	add_child(_panel_tw)
	_panel_tw.sediakan(null, "pemain_tools_weapon")
	_panel_eq = SHIP_PANEL.new()
	add_child(_panel_eq)
	_panel_eq.sediakan(null, "pemain_equipment")
	await _tunggu(80)

func _uji_simpan_sp(inv, u_low: String, u_good: String) -> void:
	SaveManager.hapus_slot(SLOT_UJI)
	SaveManager.slot_aktif = ""
	SaveManager.sesi_mp = false
	var simpan_ok: bool = SaveManager.simpan_ke_slot(SLOT_UJI)
	var fail = SaveManager._baca_fail_slot(SaveManager._laluan_slot(SLOT_UJI))
	var inv_disk: Array = fail.get("inventory_items", []) if typeof(fail) == TYPE_DICTIONARY else []
	_semak(simpan_ok and _pistol_ok(inv_disk, u_low, u_good),
		"SP2: simpan fail SP kekalkan dua pistol dengan uid/durability/upgrade")
	SaveManager.tetapkan_slot(SLOT_UJI)
	SaveManager.load_game(get_tree().current_scene)
	await _tunggu(100)
	SaveManager.pakai_data_player(_pemain)
	_pemain.set_meta("equip_dipindah", true)
	_semak(_pistol_ok(inv.senarai_barang, u_low, u_good),
		"SP2b: load SP pulih dua pistol dengan uid/durability/upgrade")
	SaveManager.hapus_slot(SLOT_UJI)
	SaveManager.slot_aktif = ""
	SaveManager.data_player = {}

func _uji_sp() -> void:
	await _siap_sp()
	var inv := get_node("/root/InventoryManager")
	_set_inv([])
	EquipAuroraRef.set_slot_items(_pemain, {})
	EquipSenjataRef.set_slot_items(_pemain, {})
	await get_tree().process_frame

	# SP1: cipta dua pistol tanpa uid -> uid unik sendiri, durability/upgrade kekal.
	inv.tambah_item(_pistol(DURA_LOW), true)
	inv.tambah_item(_pistol(DURA_GOOD, "", true, UPGRADE_GOOD), true)
	inv.kemas_kini_selepas_batch()
	var senarai: Array = inv.senarai_barang
	var low: Dictionary = _cari_dura(senarai, DURA_LOW)
	var good: Dictionary = _cari_dura(senarai, DURA_GOOD)
	var u_low: String = DurRef.uid(low)
	var u_good: String = DurRef.uid(good)
	_semak(senarai.size() == 2 and u_low != "" and u_good != "" and u_low != u_good
			and _padan(low, u_low, DURA_LOW, false, 0)
			and _padan(good, u_good, DURA_GOOD, true, UPGRADE_GOOD),
		"SP1: cipta dua pistol -> uid unik, durability dan upgrade masing-masing kekal")

	# SP2: simpan/load SP.
	await _uji_simpan_sp(inv, u_low, u_good)
	EquipSenjataRef.set_slot_items(_pemain, {})
	_panel_tw.call("_muat_pilihan_weapon")
	await get_tree().process_frame

	# SP3: equip pistol baik ke tangan kanan; pistol rosak kekal dalam beg.
	_panel_tw.call("_pasang_tool_weapon", _cari_uid(inv.senarai_barang, u_good), "right_hand")
	await get_tree().process_frame
	var d_rh: Dictionary = DurRef.data_alat(_pemain, "right_hand")
	_semak(EquipSenjataRef.item_slot(_pemain, "right_hand") == ID_GUN
			and EquipSenjataRef.uid_slot(_pemain, "right_hand") == u_good
			and _padan(d_rh, u_good, DURA_GOOD, true, UPGRADE_GOOD)
			and inv.senarai_barang.size() == 1
			and _padan(inv.senarai_barang[0], u_low, DURA_LOW, false, 0),
		"SP3: equip pistol baik ikut uid; pistol rosak kekal dalam beg")

	# SP4: equip pistol rosak ke tangan kiri (dua tangan); kedua-dua slot betul.
	_panel_tw.call("_muat_pilihan_weapon")
	_panel_tw.call("_pasang_tool_weapon", _cari_uid(inv.senarai_barang, u_low), "left_hand")
	await get_tree().process_frame
	var d_lh: Dictionary = DurRef.data_alat(_pemain, "left_hand")
	var d_rh2: Dictionary = DurRef.data_alat(_pemain, "right_hand")
	_semak(EquipSenjataRef.uid_slot(_pemain, "left_hand") == u_low
			and _padan(d_lh, u_low, DURA_LOW, false, 0)
			and EquipSenjataRef.uid_slot(_pemain, "right_hand") == u_good
			and _padan(d_rh2, u_good, DURA_GOOD, true, UPGRADE_GOOD)
			and _bil_pistol(inv.senarai_barang) == 0,
		"SP4: equip dua tangan ikut uid; tiap slot kekal durability/upgrade sendiri")

	# SP5: unequip kedua-dua tangan -> kembali ke beg dengan identiti asal.
	_panel_tw.call("_tanggal_tool_weapon", DurRef.data_alat(_pemain, "right_hand"), "right_hand")
	await get_tree().process_frame
	_panel_tw.call("_tanggal_tool_weapon", DurRef.data_alat(_pemain, "left_hand"), "left_hand")
	await get_tree().process_frame
	_semak(EquipSenjataRef.item_slot(_pemain, "right_hand") == ""
			and EquipSenjataRef.item_slot(_pemain, "left_hand") == ""
			and _pistol_ok(inv.senarai_barang, u_low, u_good),
		"SP5: unequip dua tangan pulangkan dua pistol lengkap ke beg")

	# SP6/SP7: Ship SP simpan dan ambil balik pistol baik.
	var kapal: Node2D = SHIP_SCENE.instantiate()
	add_child(kapal)
	await get_tree().process_frame
	await get_tree().process_frame
	kapal.get("simpanan").clear()
	var panel_k = SHIP_PANEL.new()
	add_child(panel_k)
	panel_k.sediakan(kapal, "kapal")
	panel_k.show_inventory()
	await get_tree().process_frame
	panel_k.call("_simpan", _cari_uid(inv.senarai_barang, u_good), true)
	await get_tree().process_frame
	var kapal_simpan: Array = kapal.get("simpanan")
	_semak(kapal_simpan.size() == 1
			and _padan(kapal_simpan[0], u_good, DURA_GOOD, true, UPGRADE_GOOD)
			and inv.senarai_barang.size() == 1
			and _padan(inv.senarai_barang[0], u_low, DURA_LOW, false, 0),
		"SP6: Ship SP simpan pistol baik ikut uid; pistol rosak kekal di beg")
	panel_k.call("_ambil", _cari_uid(kapal_simpan, u_good), true)
	await get_tree().process_frame
	_semak(kapal.get("simpanan").is_empty() and _pistol_ok(inv.senarai_barang, u_low, u_good),
		"SP7: Ship SP ambil balik -> dua pistol kekal uid/durability/upgrade")
	panel_k.queue_free()
	kapal.queue_free()
	await get_tree().process_frame

	# SP8/SP9: Storage SP simpan dan ambil balik pistol baik.
	var storage: Node2D = STORAGE_SCENE.instantiate()
	add_child(storage)
	await get_tree().process_frame
	storage.set("simpanan", [])
	storage.call("_simpan", _cari_uid(inv.senarai_barang, u_good), true)
	await get_tree().process_frame
	var st_simpan: Array = storage.get("simpanan")
	_semak(st_simpan.size() == 1
			and _padan(st_simpan[0], u_good, DURA_GOOD, true, UPGRADE_GOOD)
			and inv.senarai_barang.size() == 1
			and _padan(inv.senarai_barang[0], u_low, DURA_LOW, false, 0),
		"SP8: Storage SP simpan pistol baik ikut uid; pistol rosak kekal di beg")
	storage.call("_ambil", _cari_uid(st_simpan, u_good), true)
	await get_tree().process_frame
	_semak(storage.get("simpanan").is_empty() and _pistol_ok(inv.senarai_barang, u_low, u_good),
		"SP9: Storage SP ambil balik -> dua pistol kekal uid/durability/upgrade")
	storage.queue_free()
	await get_tree().process_frame

	# SP10: cloning uid sama -> satu dapat uid baharu, tiada entri hilang.
	_set_inv([_pistol(DURA_LOW, "clone_sp"),
		_pistol(DURA_GOOD, "clone_sp", true, UPGRADE_GOOD)])
	inv.kemas_kini_selepas_batch()
	var arr_clone: Array = inv.senarai_barang
	var u_c0: String = DurRef.uid(arr_clone[0])
	var u_c1: String = DurRef.uid(arr_clone[1])
	_semak(arr_clone.size() == 2 and u_c0 == "clone_sp" and u_c1 != "" and u_c1 != u_c0
			and _padan(arr_clone[0], u_c0, DURA_LOW, false, 0)
			and _padan(arr_clone[1], u_c1, DURA_GOOD, true, UPGRADE_GOOD),
		"SP10: dua salinan uid sama -> satu uid baharu, durability/upgrade kekal, tiada entri hilang")
	# Cloning melalui tambah_item (salinan baharu uid sama dengan yang sedia ada).
	_set_inv([_pistol(DURA_LOW, "clone_add")])
	inv.tambah_item(_pistol(DURA_GOOD, "clone_add", true, UPGRADE_GOOD), true)
	inv.kemas_kini_selepas_batch()
	var arr_add: Array = inv.senarai_barang
	var u_a0: String = DurRef.uid(arr_add[0])
	var u_a1: String = DurRef.uid(arr_add[1])
	_semak(arr_add.size() == 2 and u_a0 == "clone_add" and u_a1 != "" and u_a1 != u_a0
			and _padan(arr_add[0], u_a0, DURA_LOW, false, 0)
			and _padan(arr_add[1], u_a1, DURA_GOOD, true, UPGRADE_GOOD),
		"SP10b: tambah salinan uid sama -> uid baharu diberi, kedua-dua entri kekal")

	# SP11: stack bahan tidak perlu uid dan tidak dipecahkan.
	_set_inv([])
	inv.tambah_item(_steel(3), true)
	inv.kemas_kini_selepas_batch()
	var st_bahan: Array = inv.senarai_barang
	_semak(st_bahan.size() == 1 and str(st_bahan[0].get("id", "")) == ID_STEEL
			and int(st_bahan[0].get("kuantiti", 0)) == 3
			and not st_bahan[0].has("uid"),
		"SP11: stack bahan kekal satu stack kuantiti 3 tanpa uid")

	# SP12: mati -> dua pistol (beg + equipped) jatuh; ambil balik semua -> dua.
	_set_inv([_pistol(DURA_LOW, "mati_sp_low"),
		_pistol(DURA_GOOD, "mati_sp_good", true, UPGRADE_GOOD)])
	EquipSenjataRef.set_slot_items(_pemain, {})
	_panel_tw.call("_muat_pilihan_weapon")
	_panel_tw.call("_pasang_tool_weapon", _cari_uid(inv.senarai_barang, "mati_sp_good"), "right_hand")
	await get_tree().process_frame
	_pemain.global_position = Vector2(300.0, 300.0)
	var hp: Node = HEALTH_SCRIPT.new()
	hp.name = "HealthComponent"
	_pemain.add_child(hp)
	await get_tree().process_frame
	inv.set("_memulihkan", false)
	hp.call("play_player_death_sequence")
	await _tunggu(250)
	var beg: Node = _cari_beg(Vector2(300.0, 300.0))
	var beg_senarai: Array = beg.get("simpanan") if beg != null else []
	_semak(beg != null and (inv.senarai_barang as Array).is_empty()
			and _pistol_ok(beg_senarai, "mati_sp_low", "mati_sp_good"),
		"SP12: mati SP -> beg jatuh dua pistol dengan uid/durability/upgrade masing-masing")
	_semak(EquipSenjataRef.item_slot(_pemain, "right_hand") == "",
		"SP12b: equipment dikosongkan selepas mati")
	if beg != null:
		beg.call("_togol_panel")
		await get_tree().process_frame
		var panel_beg = beg.get("_panel")
		for uid_p in ["mati_sp_low", "mati_sp_good"]:
			var e_b: Dictionary = _cari_uid(beg.get("simpanan"), str(uid_p))
			if not e_b.is_empty() and panel_beg != null:
				panel_beg.call("_pindah_satu", e_b, true)
				await get_tree().process_frame
		_semak(_pistol_ok(inv.senarai_barang, "mati_sp_low", "mati_sp_good")
				and (beg.get("simpanan") as Array).is_empty(),
			"SP13: ambil balik semua dari beg SP -> dua pistol masih dua")
		beg.queue_free()
	hp.queue_free()
	await get_tree().process_frame

# ==========================================================
# MP (logik server MP yang sama dengan SP)
# ==========================================================
func _inv_srv() -> Array:
	if _srv == null:
		return []
	var semua = _srv.get("_inventori_klien")
	if typeof(semua) != TYPE_DICTIONARY:
		return []
	var arr = (semua as Dictionary).get(_email, [])
	return arr if typeof(arr) == TYPE_ARRAY else []

func _siap_mp() -> void:
	_srv = load("res://server/server.gd").new()
	_ws = WsPalsu.new()
	_email = "identiti.%d@shootingstar.test" % Time.get_ticks_msec()
	_srv.set("_klien", {1: {
		"email": _email, "pos": Vector2(50.0, 50.0), "dalam_kapal": false,
		"siap": false, "putus": false, "jenis_sambungan": "ws", "ws": _ws,
	}})
	_srv.set("_inventori_klien", {_email: []})
	_srv.set("_vital_klien", {})
	_srv.set("_lokasi_klien", {})
	_srv.set("_beg", {})
	_srv.set("_beg_id_seterusnya", 1)
	_srv.set("_storage", [])
	_srv.set("_kapal", {})

func _tw_srv_ok(klien: Dictionary, slot: String, uid: String, dura: int,
		lamp: bool, upg: int) -> bool:
	var tw = klien.get("tool_weapon", {})
	var dura_map = klien.get("tool_weapon_dura", {})
	var uid_map = klien.get("tool_weapon_uid", {})
	var upg_map = klien.get("tool_weapon_upgrade", {})
	if typeof(tw) != TYPE_DICTIONARY or typeof(dura_map) != TYPE_DICTIONARY \
			or typeof(uid_map) != TYPE_DICTIONARY:
		return false
	if str((tw as Dictionary).get(slot, "")) != ID_GUN:
		return false
	if int((dura_map as Dictionary).get(slot, -1)) != dura:
		return false
	if str((uid_map as Dictionary).get(slot, "")) != uid:
		return false
	var u_peta: Dictionary = (upg_map as Dictionary).get(slot, {}) if typeof(upg_map) == TYPE_DICTIONARY else {}
	return bool(u_peta.get("lamp", false)) == lamp \
		and int(u_peta.get("upgrade_dura", 0)) == upg

func _uji_mp() -> void:
	_siap_mp()
	# MP1: cipta dua pistol via inventori server -> uid unik.
	_srv.call("_inventori_tambah", _email, _pistol(DURA_LOW), 1)
	_srv.call("_inventori_tambah", _email, _pistol(DURA_GOOD, "", true, UPGRADE_GOOD), 1)
	var inv_s: Array = _inv_srv()
	var low: Dictionary = _cari_dura(inv_s, DURA_LOW)
	var good: Dictionary = _cari_dura(inv_s, DURA_GOOD)
	var u_low: String = DurRef.uid(low)
	var u_good: String = DurRef.uid(good)
	_semak(inv_s.size() == 2 and u_low != "" and u_good != "" and u_low != u_good
			and _padan(low, u_low, DURA_LOW, false, 0)
			and _padan(good, u_good, DURA_GOOD, true, UPGRADE_GOOD),
		"MP1: inventori server cipta dua pistol -> uid unik, durability/upgrade kekal")

	# MP2/MP3: equip dua tangan ikut uid.
	_srv.call("_equip_aksi_tw", 1, _email, _srv.get("_klien")[1],
		ID_GUN, "right_hand", true, DURA_GOOD, u_good)
	var k: Dictionary = _srv.get("_klien")[1]
	_semak(_tw_srv_ok(k, "right_hand", u_good, DURA_GOOD, true, UPGRADE_GOOD)
			and _inv_srv().size() == 1
			and _padan(_inv_srv()[0], u_low, DURA_LOW, false, 0),
		"MP2: server equip pistol baik ikut uid; pistol rosak kekal dalam inventori")
	_srv.call("_equip_aksi_tw", 1, _email, _srv.get("_klien")[1],
		ID_GUN, "left_hand", true, DURA_LOW, u_low)
	k = _srv.get("_klien")[1]
	_semak(_tw_srv_ok(k, "left_hand", u_low, DURA_LOW, false, 0)
			and _tw_srv_ok(k, "right_hand", u_good, DURA_GOOD, true, UPGRADE_GOOD)
			and _bil_pistol(_inv_srv()) == 0,
		"MP3: server equip dua tangan ikut uid; tiap slot kekal durability/upgrade")

	# MP4: unequip dua tangan -> dua pistol kembali ke inventori.
	_srv.call("_equip_aksi_tw", 1, _email, _srv.get("_klien")[1],
		ID_GUN, "right_hand", false)
	_srv.call("_equip_aksi_tw", 1, _email, _srv.get("_klien")[1],
		ID_GUN, "left_hand", false)
	_semak(_pistol_ok(_inv_srv(), u_low, u_good),
		"MP4: server unequip dua tangan pulangkan dua pistol lengkap ke inventori")

	# MP5/MP6: Ship server ke_kapal/ke_beg ikut uid.
	var kapal: Dictionary = _srv.call("_kapal_norm", {
		"jenis": "kapal_kecil", "pemilik": _email, "x": 0.0, "y": 0.0,
		"penunggang": 1, "simpanan": [],
	}, 1)
	_srv.set("_kapal", {1: kapal})
	_srv.call("_kapal_pindah", 1, {"kapal": 1, "id": ID_GUN, "jumlah": 1,
		"arah": "ke_kapal", "durability": DURA_GOOD, "uid": u_good})
	var ks: Array = kapal.get("simpanan", [])
	_semak(ks.size() == 1 and _padan(ks[0], u_good, DURA_GOOD, true, UPGRADE_GOOD)
			and _inv_srv().size() == 1
			and _padan(_inv_srv()[0], u_low, DURA_LOW, false, 0),
		"MP5: Ship MP simpan pistol baik ikut uid; pistol rosak kekal di inventori")
	_srv.call("_kapal_pindah", 1, {"kapal": 1, "id": ID_GUN, "jumlah": 1,
		"arah": "ke_beg", "durability": DURA_GOOD, "uid": u_good})
	_semak((kapal.get("simpanan", []) as Array).is_empty()
			and _pistol_ok(_inv_srv(), u_low, u_good),
		"MP6: Ship MP ambil balik -> dua pistol kekal uid/durability/upgrade")

	# MP7/MP8: Storage server simpan/ambil ikut uid.
	_srv.set("_storage", [{"x": 0.0, "y": 0.0, "hp": 10, "simpanan": []}])
	_srv.call("_storage_aksi", 1, {"x": 0.0, "y": 0.0, "aksi": "simpan",
		"id": ID_GUN, "jumlah": 1, "durability": DURA_GOOD, "uid": u_good})
	var st_s: Array = ((_srv.get("_storage") as Array)[0] as Dictionary).get("simpanan", [])
	_semak(st_s.size() == 1 and _padan(st_s[0], u_good, DURA_GOOD, true, UPGRADE_GOOD)
			and _inv_srv().size() == 1
			and _padan(_inv_srv()[0], u_low, DURA_LOW, false, 0),
		"MP7: Storage MP simpan pistol baik ikut uid; pistol rosak kekal di inventori")
	_srv.call("_storage_aksi", 1, {"x": 0.0, "y": 0.0, "aksi": "ambil",
		"id": ID_GUN, "jumlah": 1, "durability": DURA_GOOD, "uid": u_good})
	var st_baki: Array = ((_srv.get("_storage") as Array)[0] as Dictionary).get("simpanan", [])
	_semak(st_baki.is_empty() and _pistol_ok(_inv_srv(), u_low, u_good),
		"MP8: Storage MP ambil balik -> dua pistol kekal uid/durability/upgrade")

	# MP9: cloning dua salinan uid sama dalam inventori server.
	_srv.set("_inventori_klien", {_email: [
		_pistol(DURA_LOW, "dup_srv"),
		_pistol(DURA_GOOD, "dup_srv", true, UPGRADE_GOOD),
	]})
	_srv.call("_konteks_inventori_email", _email)
	var arr_dup: Array = _inv_srv()
	var u_d0: String = DurRef.uid(arr_dup[0]) if arr_dup.size() > 0 else ""
	var u_d1: String = DurRef.uid(arr_dup[1]) if arr_dup.size() > 1 else ""
	_semak(arr_dup.size() == 2 and u_d0 == "dup_srv" and u_d1 != "" and u_d1 != u_d0
			and _padan(arr_dup[0], u_d0, DURA_LOW, false, 0)
			and _padan(arr_dup[1], u_d1, DURA_GOOD, true, UPGRADE_GOOD),
		"MP9: dua salinan uid sama di server -> satu uid baharu, tiada entri hilang")
	# Cloning melalui _inventori_tambah (salinan uid sama dengan stok sedia ada).
	_srv.set("_inventori_klien", {_email: [_pistol(DURA_LOW, "clone_srv")]})
	_srv.call("_inventori_tambah", _email,
		_pistol(DURA_GOOD, "clone_srv", true, UPGRADE_GOOD), 1)
	var arr_add: Array = _inv_srv()
	var u_a0: String = DurRef.uid(arr_add[0]) if arr_add.size() > 0 else ""
	var u_a1: String = DurRef.uid(arr_add[1]) if arr_add.size() > 1 else ""
	_semak(arr_add.size() == 2 and u_a0 == "clone_srv" and u_a1 != "" and u_a1 != u_a0
			and _padan(arr_add[0], u_a0, DURA_LOW, false, 0)
			and _padan(arr_add[1], u_a1, DURA_GOOD, true, UPGRADE_GOOD),
		"MP9b: tambah salinan uid sama di server -> uid baharu, kedua-dua entri kekal")

	# MP10/MP11: mati MP -> beg ada dua pistol; ambil balik semua -> dua.
	_srv.set("_inventori_klien", {_email: [_pistol(DURA_LOW, "mati_mp_low")]})
	k = _srv.get("_klien")[1]
	k["pos"] = Vector2(50.0, 50.0)
	k["dalam_kapal"] = false
	k["aurora"] = 0
	k["peralatan"] = {}
	k["peralatan_dura"] = {}
	k["peralatan_uid"] = {}
	k["tool_weapon"] = {"right_hand": ID_GUN}
	k["tool_weapon_dura"] = {"right_hand": DURA_GOOD}
	k["tool_weapon_uid"] = {"right_hand": "mati_mp_good"}
	k["tool_weapon_upgrade"] = {"right_hand": {"lamp": true, "upgrade_dura": UPGRADE_GOOD}}
	k["equip_rev"] = 1
	_srv.get("_klien")[1] = k
	_srv.set("_beg", {})
	_srv.set("_beg_id_seterusnya", 1)
	_srv.set("_vital_klien", {})
	var v: Dictionary = _srv.call("_vital_email", _email)
	_srv.call("_vital_terapkan_kerosakan", 1, _email, v, {"jumlah": 200.0})
	var beg_id: String = ""
	for kunci in (_srv.get("_beg") as Dictionary).keys():
		beg_id = str(kunci)
		break
	var beg_s: Dictionary = (_srv.get("_beg") as Dictionary).get(beg_id, {})
	var beg_senarai: Array = beg_s.get("simpanan", [])
	_semak(beg_id != "" and _pistol_ok(beg_senarai, "mati_mp_low", "mati_mp_good"),
		"MP10: mati MP -> beg jatuh dua pistol dengan uid/durability/upgrade masing-masing")
	_srv.call("_beg_ambil", 1, {"beg": int(beg_id), "id": ID_GUN, "jumlah": 1,
		"durability": DURA_LOW, "uid": "mati_mp_low"})
	_srv.call("_beg_ambil", 1, {"beg": int(beg_id), "id": ID_GUN, "jumlah": 1,
		"durability": DURA_GOOD, "uid": "mati_mp_good"})
	var beg_sisa: Array = ((_srv.get("_beg") as Dictionary).get(beg_id, {}) as Dictionary).get("simpanan", [])
	_semak(_pistol_ok(_inv_srv(), "mati_mp_low", "mati_mp_good") and beg_sisa.is_empty(),
		"MP11: ambil balik semua dari beg MP -> dua pistol masih dua")

	# MP12: stack bahan tidak perlu uid dan kekal satu stack.
	_srv.set("_inventori_klien", {_email: []})
	_srv.call("_inventori_tambah", _email, _steel(3), 3)
	_srv.call("_inventori_tambah", _email, _steel(2), 2)
	var st_mp: Array = _inv_srv()
	_semak(st_mp.size() == 1 and str(st_mp[0].get("id", "")) == ID_STEEL
			and int(st_mp[0].get("kuantiti", 0)) == 5
			and not st_mp[0].has("uid"),
		"MP12: stack bahan server kekal satu stack kuantiti 5 tanpa uid")
	_srv.free()

func _jalan() -> void:
	await get_tree().process_frame
	if mp_mode:
		_uji_mp()
	else:
		await _uji_sp()
	print("HASIL IDENTITI ITEM DURABLE (" + ("MP" if mp_mode else "SP") + "): "
		+ ("LULUS" if lulus else "GAGAL"))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
