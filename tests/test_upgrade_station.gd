extends Node2D

## Ujian headless Upgrade Station (SP + logik server MP):
## - Kos lampu 1 Flashlight + 1 Raw Silica + 2 Steel.
## - Durability +10 setiap level (1 Steel + 1 Raw Silica), maks 5 level (+50).
## - Item Electronic Component (item_0048) wujud semula untuk drop Broken Wall Console.
## - Ikon Gun bertukar kepada Image_pistol_lamp.png bila lampu terpasang.
## - Gun dalam beg dan Gun equipped boleh diupgrade guna logik GunUpgrade sama.
## - Panel UI 264x472, English, kos bina 6 Basic Iron Ore + 2 Steel.
## - Server MP guna GunUpgrade + simpan peta tool_weapon_upgrade.
## - Upgrade kekal selepas simpan/muat equipment (SP) dan rekod lokasi (MP).

const STESEN := preload("res://scene/level_3/build_system/upgrade_station/UpgradeStation_Actual.tscn")
const GunRef := preload("res://scene/astro/GunUpgrade.gd")
const DurRef := preload("res://scene/Item/Durability.gd")
const EquipRef := preload("res://scene/astro/EquipSenjata.gd")
const PenandaRef := preload("res://scene/Item/PenandaDurability.gd")
const PistolVisualRef := preload("res://scene/astro/PistolVisual.gd")
const IKON_UI := preload("res://scene/ui/IkonInteraksi.gd")
const ServerResipiRef := preload("res://server/server_resipi.gd")
const IKON_GUN := "res://scene/Item/0043Pistol/Image_pistol.png"
const IKON_GUN_LAMP := "res://scene/Item/0043Pistol/Image_pistol_lamp.png"
const FAIL_INVENTORI := "user://pemain_inventori.json"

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
var _simpan_inv: Array = []
var _sd_inv: Variant = null


func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	var inv = get_node_or_null("/root/InventoryManager")
	if inv != null:
		_simpan_inv = inv.senarai_barang.duplicate(true)
	if FileAccess.file_exists(FAIL_INVENTORI):
		_sd_inv = FileAccess.get_file_as_bytes(FAIL_INVENTORI)
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _item(id: String, nama: String, q: int = 1, dura: int = -1, uid: String = "") -> Dictionary:
	var d: Dictionary = {
		"id": id, "nama": nama, "ikon": null, "ikon_path": "",
		"scene_path": "", "kuantiti": q,
	}
	if dura >= 0:
		d["durability"] = dura
	if uid != "":
		d["uid"] = uid
	return d


func _srv_item(id: String, nama: String, q: int = 1, dura: int = -1, uid: String = "") -> Dictionary:
	var d: Dictionary = {
		"id": id, "nama": nama, "ikon": "", "ikon_path": "",
		"scene_path": "", "kuantiti": q,
	}
	if dura >= 0:
		d["durability"] = dura
		d["uid"] = uid if uid != "" else "uid_" + id
	elif uid != "":
		d["uid"] = uid
	return d


func _set_inv(senarai: Array) -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)
	inv.inventory_dikemaskini.emit()


func _jumlah(senarai: Array, id: String) -> int:
	var n: int = 0
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n


func _ada_gun(senarai: Array, uid: String = "") -> Dictionary:
	for e in senarai:
		if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != "item_0043":
			continue
		if uid == "" or DurRef.uid(e) == uid:
			return e
	return {}


func _mesej_equip_dura(ws: WsPalsu) -> Dictionary:
	for m in ws.mesej:
		if typeof(m) == TYPE_DICTIONARY and str(m.get("kesan", "")) == "equip_dura":
			return m
	return {}


func _jalan() -> void:
	await get_tree().process_frame
	await _uji_logik()
	_uji_resipi()
	await _uji_stesen_sp()
	await _uji_dua_gun()
	await _uji_server_mp()
	await _uji_mp_blaster()
	# Pulihkan inventori.
	var inv = get_node_or_null("/root/InventoryManager")
	if inv != null:
		inv.set("_memulihkan", true)
		inv.set("senarai_barang", _simpan_inv.duplicate(true))
		inv.set("_memulihkan", false)
		inv.inventory_dikemaskini.emit()
	if _sd_inv != null:
		var f := FileAccess.open(FAIL_INVENTORI, FileAccess.WRITE)
		if f != null:
			f.store_buffer(_sd_inv)
			f.close()
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.is_ready = false
	print("SELESAI UPGRADE STATION: %s" % ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)


func _uji_logik() -> void:
	_semak(ResourceLoader.exists("res://scene/Item/0048ElectronicComponent/electronic_component_256.png") \
			and ResourceLoader.exists("res://scene/Item/0048ElectronicComponent/ElectronicComponent.tscn") \
			and DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://scene/Item/0048ElectronicComponent")),
		"L1: Item Electronic Component (item_0048) wujud semula dalam projek")
	var g: Dictionary = {"id": "item_0043", "nama": "Basic EVA Blaster", "durability": 100, "uid": "g1"}
	_semak(GunRef.kos_lamp().size() == 3 and GunRef.kos_lamp()[0]["id"] == "item_0047" \
			and int(GunRef.kos_lamp()[0]["kuantiti"]) == 1 \
			and GunRef.kos_lamp()[1]["id"] == "item_0003" and int(GunRef.kos_lamp()[1]["kuantiti"]) == 1 \
			and GunRef.kos_lamp()[2]["id"] == "item_0009" and int(GunRef.kos_lamp()[2]["kuantiti"]) == 2,
		"L2: Kos lampu = 1 Flashlight + 1 Raw Silica + 2 Steel")
	_semak(GunRef.kos_dura().size() == 2 and GunRef.kos_dura()[0]["id"] == "item_0009" \
			and int(GunRef.kos_dura()[0]["kuantiti"]) == 1 \
			and GunRef.kos_dura()[1]["id"] == "item_0003" and int(GunRef.kos_dura()[1]["kuantiti"]) == 1,
		"L3: Kos durability = 1 Steel + 1 Raw Silica per level")
	var bahan: Array = [_item("item_0047", "Flashlight", 1), _item("item_0003", "Raw Silica", 1), _item("item_0009", "Steel", 2)]
	var kurang: Array = [_item("item_0047", "Flashlight", 1), _item("item_0009", "Steel", 2)]
	_semak(not bool(GunRef.cuba_aksi(g, kurang, "lamp").get("ok", true)) and not bool(g.get("lamp", false)),
		"L4: Gagal pasang lampu bila Raw Silica tiada (data tak berubah)")
	var r: Dictionary = GunRef.cuba_aksi(g, bahan, "lamp")
	_semak(bool(r.get("ok", false)) and GunRef.lamp_terpasang(g) and bahan.is_empty(),
		"L5: Lampu terpasang dan semua bahan ditolak")
	_semak(GunRef.ikon(g).resource_path == IKON_GUN_LAMP \
			and GunRef.ikon({"id": "item_0043", "lamp": false}).resource_path == IKON_GUN,
		"L6: Ikon Gun bertukar kepada Image_pistol_lamp.png bila lampu terpasang")
	_semak(not bool(GunRef.cuba_aksi(g, [_item("item_0047", "Flashlight", 1)], "lamp").get("ok", true)),
		"L7: Lampu tidak boleh dipasang dua kali")
	var g2: Dictionary = {"id": "item_0043", "nama": "Basic EVA Blaster", "durability": 100}
	var stok: Array = []
	for i in 10:
		stok.append(_item("item_0009", "Steel", 1))
		stok.append(_item("item_0003", "Raw Silica", 1))
	var semua_ok: bool = true
	for i in 5:
		var rr: Dictionary = GunRef.cuba_aksi(g2, stok, "dura")
		if not bool(rr.get("ok", false)):
			semua_ok = false
	var r6: Dictionary = GunRef.cuba_aksi(g2, stok, "dura")
	_semak(semua_ok and GunRef.level_dura(g2) == 5 and GunRef.maks_dura(g2) == 150 \
			and int(g2.get("durability", 0)) == 150 \
			and not bool(r6.get("ok", true)) and str(r6.get("sebab", "")) == "Max durability upgrade",
		"L8: 5 level durability (+10 setiap satu, had 150); level ke-6 ditolak")
	_semak(DurRef.maks(g2) == 150 and DurRef.nilai({"id": "item_0043", "durability": 999, "upgrade_dura": 1}) == 110,
		"L9: Durability.gd clamp ikut had per-item")
	# Badge L: node PenandaDurability menerima data Gun berlampu tanpa ralat.
	var penanda = PenandaRef.new()
	penanda.size = Vector2(32, 32)
	penanda.set("data", g)
	add_child(penanda)
	await get_tree().process_frame
	_semak(penanda.has_method("_lukis_lencana_l") and GunRef.lamp_terpasang(penanda.get("data")),
		"L10: PenandaDurability ada lukisan badge L untuk Gun berlampu")


func _uji_resipi() -> void:
	var resipi: Array = ServerResipiRef.FABRICATOR_RESIPI
	var ada_ec: bool = false
	for r in resipi:
		if str(r.get("nama", "")) == "Electronic Component":
			ada_ec = true
		for k in r.get("keluaran", []):
			if typeof(k) == TYPE_DICTIONARY and str(k.get("id", "")) == "item_0048":
				ada_ec = true
	_semak(resipi.size() == 13 and str(resipi[12].get("nama", "")) == "Flashlight" and not ada_ec,
		"L11: Resipi Fabricator MP 13 entri, tiada Electronic Component (item_0048)")


func _uji_stesen_sp() -> void:
	var stesen := STESEN.instantiate() as Node2D
	add_child(stesen)
	await get_tree().process_frame
	var menu: PanelContainer = stesen.get("menu_ui")
	_semak(menu != null and menu.custom_minimum_size == Vector2(264, 472),
		"SP1: Panel Upgrade Station saiz 264x472 macam Fabricator")
	_semak(str(stesen.get_node("CanvasLayer/Pusat/MenuUI/VBoxContainer/Header/Tajuk").text) == "Upgrade Station" \
			and str(stesen.get_node("CanvasLayer/Pusat/MenuUI/VBoxContainer/HBoxContainer/ButtonTutup").text) == "Close" \
			and str(stesen.get_node("CanvasLayer/Pusat/MenuUI/VBoxContainer/HBoxContainer/ButtonDemolish").text) == "Demolish",
		"SP2: UI English (tajuk, Close, Demolish)")
	var kos: Array = stesen.call("kos_bina_data")
	_semak(kos.size() == 2 and str(kos[0]["id"]) == "item_0001" and int(kos[0]["jumlah"]) == 6 \
			and str(kos[1]["id"]) == "item_0009" and int(kos[1]["jumlah"]) == 2,
		"SP3: Kos bina = 6 Basic Iron Ore + 2 Steel")
	# Gun dalam beg.
	_set_inv([
		_item("item_0043", "Basic EVA Blaster", 1, 100, "spg"),
		_item("item_0047", "Flashlight", 1),
		_item("item_0003", "Raw Silica", 4),
		_item("item_0009", "Steel", 8),
	])
	stesen.call("_kemas_kini_ui")
	_semak((stesen.get("_senarai") as Array).size() == 1, "SP4: Stesen jumpa 1 Gun dalam inventori")
	stesen.call("_jalankan_aksi", "lamp")
	var g: Dictionary = _ada_gun(get_node("/root/InventoryManager").senarai_barang, "spg")
	_semak(GunRef.lamp_terpasang(g) and _jumlah(get_node("/root/InventoryManager").senarai_barang, "item_0047") == 0 \
			and _jumlah(get_node("/root/InventoryManager").senarai_barang, "item_0003") == 3 \
			and _jumlah(get_node("/root/InventoryManager").senarai_barang, "item_0009") == 6,
		"SP5: Lampu dipasang pada Gun dalam beg; 1 Flashlight + 1 Raw Silica + 2 Steel ditolak")
	stesen.call("_kemas_kini_ui")
	var ikon: TextureRect = stesen.get("_ikon_gun")
	_semak(ikon.texture != null and ikon.texture.resource_path == IKON_GUN_LAMP,
		"SP6: Ikon Gun di panel bertukar kepada versi berlampu")
	stesen.call("_jalankan_aksi", "dura")
	g = _ada_gun(get_node("/root/InventoryManager").senarai_barang, "spg")
	_semak(GunRef.level_dura(g) == 1 and int(g.get("durability", 0)) == 110 \
			and _jumlah(get_node("/root/InventoryManager").senarai_barang, "item_0009") == 5 \
			and _jumlah(get_node("/root/InventoryManager").senarai_barang, "item_0003") == 2,
		"SP7: Durability Gun naik ke Lv1 (110) dan tolak 1 Steel + 1 Raw Silica")
	# Gun equipped.
	var pemain := Node2D.new()
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	add_child(pemain)
	EquipRef.set_slot(pemain, "right_hand", "item_0043",
		{"id": "item_0043", "nama": "Basic EVA Blaster", "durability": 110, "lamp": true, "upgrade_dura": 2, "uid": "eq1"})
	_set_inv([_item("item_0009", "Steel", 3), _item("item_0003", "Raw Silica", 3)])
	stesen.call("_kemaskini_pilihan_semasa")
	stesen.call("_kemas_kini_ui")
	var senarai: Array = stesen.get("_senarai")
	_semak(senarai.size() == 1 and str(senarai[0].get("sumber", "")) == "equip" \
			and str(senarai[0].get("slot", "")) == "right_hand",
		"SP8: Stesen jumpa Gun equipped di Right Hand")
	stesen.call("_jalankan_aksi", "dura")
	var d_eq: Dictionary = EquipRef.data_slot(pemain, "right_hand")
	_semak(int(d_eq.get("upgrade_dura", 0)) == 3 and int(d_eq.get("durability", 0)) == 120 \
			and bool(d_eq.get("lamp", false)),
		"SP9: Upgrade durability Gun equipped Lv2->Lv3 (120) dan lampu kekal")
	# Simpan/muat equipment: upgrade mesti kekal.
	var simpan: Dictionary = EquipRef.data_untuk_simpan(pemain)
	var pemain2 := Node2D.new()
	add_child(pemain2)
	EquipRef.set_slot_items(pemain2, {"right_hand": "item_0043"}, {"right_hand": simpan.get("right_hand", {})})
	var d_muat: Dictionary = EquipRef.data_slot(pemain2, "right_hand")
	_semak(bool(d_muat.get("lamp", false)) and int(d_muat.get("upgrade_dura", 0)) == 3 \
			and int(d_muat.get("durability", 0)) == 120,
		"SP10: Simpan/muat equipment SP mengekalkan lamp, upgrade_dura dan durability 120")
	# Visual lampu pada sprite Gun dalam tangan: padam di luar, nyala dalam gelap.
	var pistol = pemain.get_node_or_null("Pistol")
	var lampu = pistol.get_node_or_null("LampuGun") if pistol != null else null
	PistolVisualRef.set_lampu_menyala(pemain, "right_hand", true)
	await get_tree().process_frame
	_semak(lampu != null and lampu.visible and lampu.texture != null \
			and lampu.texture.resource_path.ends_with("gun_lamp_lit.png") \
			and str(pemain.get_meta("lampu_gun_tangan", "")) == "right_hand",
		"SP11: Lampu Gun dalam tangan menyala (gun_lamp_lit.png) dalam kawasan gelap")
	PistolVisualRef.set_lampu_menyala(pemain, "right_hand", false)
	await get_tree().process_frame
	_semak(lampu != null and lampu.texture != null \
			and lampu.texture.resource_path.ends_with("gun_lamp_unlit.png") \
			and str(pemain.get_meta("lampu_gun_tangan", "")) == "",
		"SP12: Lampu Gun dalam tangan kembali padam (gun_lamp_unlit.png) bila keluar")
	pemain.queue_free()
	pemain2.queue_free()
	stesen.queue_free()
	await get_tree().process_frame


func _uji_dua_gun() -> void:
	# SP: dua Gun id sama (uid berbeza). Upgrade satu tidak sentuh yang lain.
	var ga: Dictionary = _item("item_0043", "Basic EVA Blaster", 1, 115, "dgA")
	ga["lamp"] = true
	ga["upgrade_dura"] = 2
	var gb: Dictionary = _item("item_0043", "Basic EVA Blaster", 1, 80, "dgB")
	_set_inv([
		ga, gb,
		_item("item_0047", "Flashlight", 1),
		_item("item_0003", "Raw Silica", 4),
		_item("item_0009", "Steel", 6),
	])
	var inv = get_node("/root/InventoryManager")
	var hasil_sp: Dictionary = GunRef.cuba_inventori(inv.senarai_barang, "dgA", "dura")
	var a_sp: Dictionary = _ada_gun(inv.senarai_barang, "dgA")
	var b_sp: Dictionary = _ada_gun(inv.senarai_barang, "dgB")
	_semak(bool(hasil_sp.get("ok", false)) and GunRef.level_dura(a_sp) == 3 \
			and int(a_sp.get("durability", 0)) == 125 and GunRef.lamp_terpasang(a_sp) \
			and not bool(b_sp.get("lamp", false)) and GunRef.level_dura(b_sp) == 0 \
			and int(b_sp.get("durability", 0)) == 80,
		"DG1: SP upgrade Gun A (dgA) tidak ubah lamp/level/durability Gun B (dgB)")
	var ui = IKON_UI.new()
	var ikon_a: Texture2D = ui.call("_ikon_item_data", "item_0043", a_sp)
	var ikon_b: Texture2D = ui.call("_ikon_item_data", "item_0043", b_sp)
	_semak(ikon_a != null and ikon_a.resource_path == IKON_GUN_LAMP \
			and ikon_b != null and ikon_b.resource_path == IKON_GUN \
			and IKON_UI._tanda_data_slot(a_sp) != IKON_UI._tanda_data_slot(b_sp),
		"DG2: SP ikon dan tanda status dua Gun ikut instance masing-masing")
	ui.free()
	# SP simpan/muat dua Gun dalam dua slot tangan kekal berasingan.
	var pemain := Node2D.new()
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	add_child(pemain)
	EquipRef.set_slot_items(pemain,
		{"right_hand": "item_0043", "left_hand": "item_0043"},
		{"right_hand": a_sp, "left_hand": b_sp})
	var simpan: Dictionary = EquipRef.data_untuk_simpan(pemain)
	var kanan_s: Dictionary = simpan.get("right_hand", {})
	var kiri_s: Dictionary = simpan.get("left_hand", {})
	_semak(GunRef.lamp_terpasang(kanan_s) and GunRef.level_dura(kanan_s) == 3 \
			and int(kanan_s.get("durability", 0)) == 125 and DurRef.uid(kanan_s) == "dgA" \
			and not bool(kiri_s.get("lamp", false)) and GunRef.level_dura(kiri_s) == 0 \
			and int(kiri_s.get("durability", 0)) == 80 and DurRef.uid(kiri_s) == "dgB",
		"DG3: SP simpan equipment dua Gun kekal lamp/level/durability berasingan")
	var pemain2 := Node2D.new()
	pemain2.add_to_group("Player")
	pemain2.set_meta("local", true)
	add_child(pemain2)
	EquipRef.set_slot_items(pemain2,
		{"right_hand": "item_0043", "left_hand": "item_0043"}, simpan)
	var kanan_m: Dictionary = EquipRef.data_slot(pemain2, "right_hand")
	var kiri_m: Dictionary = EquipRef.data_slot(pemain2, "left_hand")
	_semak(GunRef.lamp_terpasang(kanan_m) and GunRef.level_dura(kanan_m) == 3 \
			and int(kanan_m.get("durability", 0)) == 125 and DurRef.uid(kanan_m) == "dgA" \
			and not bool(kiri_m.get("lamp", false)) and GunRef.level_dura(kiri_m) == 0 \
			and int(kiri_m.get("durability", 0)) == 80 and DurRef.uid(kiri_m) == "dgB",
		"DG4: SP muat equipment pulihkan dua Gun tanpa campur upgrade/durability")
	# Tukar slot dari Gun berupgrade ke Gun asas: sisa upgrade lama mesti hilang.
	EquipRef.pakai_upgrade_map(pemain2, {"right_hand": {"lamp": true, "upgrade_dura": 3}, "left_hand": {}})
	EquipRef.set_slot(pemain2, "right_hand", "item_0043", b_sp)
	EquipRef.pakai_upgrade_map(pemain2, {})
	var d_asas: Dictionary = EquipRef.data_slot(pemain2, "right_hand")
	_semak(not bool(d_asas.get("lamp", false)) and GunRef.level_dura(d_asas) == 0 \
			and int(d_asas.get("durability", 0)) == 80 and DurRef.uid(d_asas) == "dgB" \
			and GunRef.ikon(d_asas).resource_path == IKON_GUN,
		"DG5: SP tukar ke Gun asas padam lamp/level lama dan ikon kembali asas")
	# HUD: tukar data Gun id sama (lampu/level) mesti kemas kini ikon.
	var hud = IKON_UI.new()
	hud.name = "HudUjiDuaGun"
	add_child(hud)
	await get_tree().process_frame
	EquipRef.set_slot(pemain, "right_hand", "item_0043", a_sp)
	EquipRef.pakai_upgrade_map(pemain, {"right_hand": {"lamp": true, "upgrade_dura": 3}, "left_hand": {}})
	hud.call("_kemas_kini_slot", pemain)
	var btn_kanan = hud.get("_butang_tangan_kanan") as Button
	var ikon_hud_a: String = btn_kanan.icon.resource_path if btn_kanan != null and btn_kanan.icon != null else ""
	EquipRef.set_slot(pemain, "right_hand", "item_0043", b_sp)
	EquipRef.pakai_upgrade_map(pemain, {"left_hand": {}})
	hud.call("_kemas_kini_slot", pemain)
	var ikon_hud_b: String = btn_kanan.icon.resource_path if btn_kanan != null and btn_kanan.icon != null else ""
	_semak(ikon_hud_a == IKON_GUN_LAMP and ikon_hud_b == IKON_GUN,
		"DG6: HUD kemas kini ikon slot bila lamp/level Gun bertukar (id sama)")
	# Server MP: dua Gun uid berbeza, tukar kepada Gun asas dura lebih rendah.
	var email := "duagun.mp@shootingstar.test"
	var srv = load("res://server/server.gd").new()
	var ws := WsPalsu.new()
	srv.set("_dunia", self)
	srv.set("_klien", {1: {
		"email": email, "pos": Vector2(10.0, 20.0), "lokasi": Vector2(10.0, 20.0),
		"dalam_kapal": false, "siap": true, "putus": false, "jenis_sambungan": "ws", "ws": ws,
		"tool_weapon": {}, "tool_weapon_dura": {}, "tool_weapon_uid": {}, "tool_weapon_upgrade": {},
		"equip_rev": 0, "pos_dihantar": false, "state": "base",
	}})
	srv.set("_inventori_klien", {email: [
		_srv_item("item_0043", "Basic EVA Blaster", 1, 100, "mpdgA"),
		_srv_item("item_0043", "Basic EVA Blaster", 1, 80, "mpdgB"),
		_srv_item("item_0047", "Flashlight", 1),
		_srv_item("item_0003", "Raw Silica", 4),
		_srv_item("item_0009", "Steel", 6),
	]})
	srv.call("_upgrade_station_aksi", 1, {"aksi": "lamp", "sumber": "inv", "uid": "mpdgA", "x": 10.0, "y": 20.0})
	srv.call("_upgrade_station_aksi", 1, {"aksi": "dura", "sumber": "inv", "uid": "mpdgA", "x": 10.0, "y": 20.0})
	srv.call("_upgrade_station_aksi", 1, {"aksi": "dura", "sumber": "inv", "uid": "mpdgA", "x": 10.0, "y": 20.0})
	var inv_mp: Array = srv.call("_konteks_inventori_email", email)
	var a_mp: Dictionary = _ada_gun(inv_mp, "mpdgA")
	var b_mp: Dictionary = _ada_gun(inv_mp, "mpdgB")
	_semak(GunRef.lamp_terpasang(a_mp) and GunRef.level_dura(a_mp) == 2 \
			and int(a_mp.get("durability", 0)) == 120 \
			and not bool(b_mp.get("lamp", false)) and GunRef.level_dura(b_mp) == 0 \
			and int(b_mp.get("durability", 0)) == 80 \
			and str(srv.call("_laluan_ikon_item", a_mp)) == IKON_GUN_LAMP \
			and str(srv.call("_laluan_ikon_item", b_mp)) == IKON_GUN,
		"DG7: MP upgrade satu Gun (mpdgA) tidak sentuh Gun kedua; ikon ikut lamp")
	srv.call("_equip_aksi", 1, {"id": "item_0043", "slot": "right_hand", "pakai": true, "durability": 120, "uid": "mpdgA"})
	srv.call("_equip_aksi", 1, {"id": "item_0043", "slot": "right_hand", "pakai": true, "durability": 80, "uid": "mpdgB"})
	var klien: Dictionary = srv.get("_klien")[1]
	var inv_mp2: Array = srv.call("_konteks_inventori_email", email)
	var a_pulang: Dictionary = _ada_gun(inv_mp2, "mpdgA")
	_semak(str((klien.get("tool_weapon_uid", {}) as Dictionary).get("right_hand", "")) == "mpdgB" \
			and int((klien.get("tool_weapon_dura", {}) as Dictionary).get("right_hand", -1)) == 80 \
			and not (klien.get("tool_weapon_upgrade", {}) as Dictionary).has("right_hand") \
			and GunRef.lamp_terpasang(a_pulang) and GunRef.level_dura(a_pulang) == 2 \
			and int(a_pulang.get("durability", 0)) == 120 and _ada_gun(inv_mp2, "mpdgB").is_empty(),
		"DG8: MP tukar ke Gun asas dura lebih rendah berjaya, upgrade lama dibersihkan dan Gun A pulang kekal")
	srv.call("_equip_aksi", 1, {"id": "item_0043", "slot": "right_hand", "pakai": false})
	var inv_mp3: Array = srv.call("_konteks_inventori_email", email)
	_semak(int(_ada_gun(inv_mp3, "mpdgB").get("durability", 0)) == 80 \
			and not bool(_ada_gun(inv_mp3, "mpdgB").get("lamp", false)) \
			and bool(_ada_gun(inv_mp3, "mpdgA").get("lamp", false)) \
			and int(_ada_gun(inv_mp3, "mpdgA").get("durability", 0)) == 120,
		"DG9: MP unequip pulangkan Gun B asas 80 dan simpanan Gun A berupgrade kekal")
	# Relog MP: pulih equipment berupgrade tanpa durability diturunkan ke 100.
	srv.call("_equip_aksi", 1, {"id": "item_0043", "slot": "right_hand", "pakai": true, "durability": 120, "uid": "mpdgA"})
	var rekod: Dictionary = srv.call("_rekod_lokasi_dari_klien", srv.get("_klien")[1])
	var mw = load("res://scene/level_3/MultiplayerWorld.gd").new()
	add_child(mw)
	var pemain_relog := Node2D.new()
	pemain_relog.add_to_group("Player")
	pemain_relog.set_meta("local", true)
	add_child(pemain_relog)
	mw.call("_pakai_equipment_tersimpan", pemain_relog, rekod)
	var d_relog: Dictionary = EquipRef.data_slot(pemain_relog, "right_hand")
	_semak(str(rekod.get("tool_weapon", {}).get("right_hand", "")) == "item_0043" \
			and int(rekod.get("tool_weapon_dura", {}).get("right_hand", 0)) == 120 \
			and int((rekod.get("tool_weapon_upgrade", {}) as Dictionary).get("right_hand", {}).get("upgrade_dura", 0)) == 2 \
			and GunRef.lamp_terpasang(d_relog) and GunRef.level_dura(d_relog) == 2 \
			and int(d_relog.get("durability", 0)) == 120 and DurRef.uid(d_relog) == "mpdgA" \
			and str(d_relog.get("ikon_path", "")) == IKON_GUN_LAMP,
		"DG10: relog MP pulihkan Gun A Lv2 lamp durability 120 (bukan 100)")
	pemain_relog.queue_free()
	mw.queue_free()
	srv.free()
	hud.queue_free()
	pemain.queue_free()
	pemain2.queue_free()
	await get_tree().process_frame


func _uji_server_mp() -> void:
	var email := "upgrade.mp@shootingstar.test"
	var srv = load("res://server/server.gd").new()
	var ws := WsPalsu.new()
	var bekas := Node2D.new()
	bekas.name = "Y_Sort_Container"
	add_child(bekas)
	srv.set("_dunia", self)
	srv.set("_klien", {1: {
		"email": email, "pos": Vector2(10.0, 20.0), "lokasi": Vector2(10.0, 20.0),
		"dalam_kapal": false, "siap": true, "putus": false, "jenis_sambungan": "ws", "ws": ws,
		"tool_weapon": {}, "tool_weapon_dura": {}, "tool_weapon_uid": {}, "tool_weapon_upgrade": {},
		"equip_rev": 0, "pos_dihantar": false, "state": "base",
	}})
	srv.set("_inventori_klien", {email: [
		_srv_item("item_0043", "Basic EVA Blaster", 1, 100, "mpg1"),
		_srv_item("item_0043", "Basic EVA Blaster", 1, 100, "mpg2"),
		_srv_item("item_0047", "Flashlight", 1),
		_srv_item("item_0003", "Raw Silica", 8),
		_srv_item("item_0009", "Steel", 12),
		_srv_item("item_0001", "Basic Iron Ore", 6),
	]})
	srv.set("_upgrade_station", [])
	srv.set("_plan_upgrade_station", [])
	srv.call("_upgrade_station_plan", 1, {"x": 10.0, "y": 20.0})
	_semak(int((srv.get("_plan_upgrade_station") as Array).size()) == 1,
		"MP1: Server MP simpan plan Upgrade Station")
	srv.call("_upgrade_station_bina", 1, {"x": 10.0, "y": 20.0})
	var inv: Array = srv.call("_konteks_inventori_email", email)
	_semak(int((srv.get("_upgrade_station") as Array).size()) == 1 \
			and _jumlah(inv, "item_0001") == 0 and _jumlah(inv, "item_0009") == 10 \
			and get_tree().get_nodes_in_group("UpgradeStation").size() >= 1,
		"MP2: Server MP bina Upgrade Station (6 Basic Iron Ore + 2 Steel) dan spawn perabot")
	# Equip Gun ke Right Hand.
	srv.call("_equip_aksi", 1, {"id": "item_0043", "slot": "right_hand", "pakai": true, "durability": 100, "uid": "mpg1"})
	_semak(str((srv.get("_klien")[1].get("tool_weapon", {}) as Dictionary).get("right_hand", "")) == "item_0043",
		"MP3: Server MP equip Gun ke Right Hand")
	ws.mesej.clear()
	srv.call("_upgrade_station_aksi", 1, {"aksi": "lamp", "sumber": "equip", "slot": "right_hand", "x": 10.0, "y": 20.0})
	var peta_upg: Dictionary = srv.get("_klien")[1].get("tool_weapon_upgrade", {})
	inv = srv.call("_konteks_inventori_email", email)
	_semak(bool((peta_upg.get("right_hand", {}) as Dictionary).get("lamp", false)) \
			and _jumlah(inv, "item_0047") == 0 and _jumlah(inv, "item_0003") == 7 \
			and _jumlah(inv, "item_0009") == 8,
		"MP4: Aksi lamp (equip) guna GunUpgrade yang sama: lamp=true dan bahan ditolak")
	var eq_msg: Dictionary = _mesej_equip_dura(ws)
	_semak(bool(((eq_msg.get("tool_weapon_upgrade", {}) as Dictionary).get("right_hand", {}) as Dictionary).get("lamp", false)) \
			and int(((eq_msg.get("equip_dura", {}) as Dictionary).get("tool_weapon", {}) as Dictionary).get("right_hand", -1)) == 100,
		"MP5: Server hantar tool_weapon_upgrade bersama equip_dura")
	for i in 5:
		srv.call("_upgrade_station_aksi", 1, {"aksi": "dura", "sumber": "equip", "slot": "right_hand", "x": 10.0, "y": 20.0})
	peta_upg = srv.get("_klien")[1].get("tool_weapon_upgrade", {})
	inv = srv.call("_konteks_inventori_email", email)
	_semak(int((peta_upg.get("right_hand", {}) as Dictionary).get("upgrade_dura", 0)) == 5 \
			and int((srv.get("_klien")[1].get("tool_weapon_dura", {}) as Dictionary).get("right_hand", 0)) == 150 \
			and _jumlah(inv, "item_0009") == 3 and _jumlah(inv, "item_0003") == 2,
		"MP6: 5 level durability di server -> upgrade_dura=5, durability=150, bahan ditolak tepat")
	ws.mesej.clear()
	srv.call("_upgrade_station_aksi", 1, {"aksi": "dura", "sumber": "equip", "slot": "right_hand", "x": 10.0, "y": 20.0})
	var hasil_msg: Dictionary = {}
	for m in ws.mesej:
		if typeof(m) == TYPE_DICTIONARY and str(m.get("kesan", "")) == "upgrade_station_hasil":
			hasil_msg = m
	_semak(not bool(hasil_msg.get("ok", true)) and _jumlah(srv.call("_konteks_inventori_email", email), "item_0009") == 3,
		"MP7: Level ke-6 ditolak server tanpa tolak bahan")
	# Rekod lokasi (persist relog) mesti simpan peta upgrade.
	var rekod: Dictionary = srv.call("_rekod_lokasi_dari_klien", srv.get("_klien")[1])
	var rek_upg: Dictionary = rekod.get("tool_weapon_upgrade", {})
	_semak(bool((rek_upg.get("right_hand", {}) as Dictionary).get("lamp", false)) \
			and int((rek_upg.get("right_hand", {}) as Dictionary).get("upgrade_dura", 0)) == 5 \
			and int((rekod.get("tool_weapon_dura", {}) as Dictionary).get("right_hand", 0)) == 150,
		"MP8: Rekod lokasi server menyimpan tool_weapon_upgrade untuk relog")
	# Unequip: Gun kembali ke beg dengan upgrade kekal.
	srv.call("_equip_aksi", 1, {"id": "item_0043", "slot": "right_hand", "pakai": false})
	inv = srv.call("_konteks_inventori_email", email)
	var g_pulang: Dictionary = _ada_gun(inv, "mpg1")
	_semak(GunRef.lamp_terpasang(g_pulang) and int(g_pulang.get("upgrade_dura", 0)) == 5 \
			and int(g_pulang.get("durability", 0)) == 150 \
			and not (srv.get("_klien")[1].get("tool_weapon_upgrade", {}) as Dictionary).has("right_hand"),
		"MP9: Unequip pulangkan Gun ke inventori dengan lamp dan upgrade_dura kekal")
	# Aksi pada Gun dalam beg ikut uid; pasang lamp pada Gun kedua.
	srv.set("_inventori_klien", {email: inv})
	srv.get("_klien")[1]["tool_weapon_upgrade"] = {}
	srv.call("_upgrade_station_aksi", 1, {"aksi": "dura", "sumber": "inv", "uid": "mpg2", "x": 10.0, "y": 20.0})
	inv = srv.call("_konteks_inventori_email", email)
	var g2: Dictionary = _ada_gun(inv, "mpg2")
	_semak(GunRef.level_dura(g2) == 1 and int(g2.get("durability", 0)) == 110 \
			and not GunRef.lamp_terpasang(g2) and _jumlah(inv, "item_0009") == 2 \
			and _jumlah(inv, "item_0003") == 1,
		"MP10: Aksi durability pada Gun dalam beg (uid mpg2) guna logik SP yang sama")
	# Ikon Gun berlampu untuk slot inventori MP (GunUpgrade.ikon).
	_semak(GunRef.ikon(g_pulang).resource_path == IKON_GUN_LAMP and GunRef.ikon(g2).resource_path == IKON_GUN,
		"MP11: Ikon inventory MP ikut lamp (Gun mpg1 berlampu, mpg2 biasa)")
	# Pastikan fail state server disimpan dan boleh dimuat semula.
	srv.call("_simpan_upgrade_station_pemain")
	srv.call("_muat_upgrade_station_pemain")
	_semak(int((srv.get("_upgrade_station") as Array).size()) == 1,
		"MP12: State Upgrade Station server disimpan dan dimuat semula")
	for st in get_tree().get_nodes_in_group("UpgradeStation"):
		if bool(st.get_meta("server_spawned", false)):
			st.queue_free()
	bekas.queue_free()
	srv.free()
	await get_tree().process_frame


## Ujian regresi MP Blaster berupgrade: drain tembakan, repair, ikon lamp,
## inventori klien, normalizer server storage/beg/kapal dan sync pemain jauh.
func _uji_mp_blaster() -> void:
	var email := "mpblaster@shootingstar.test"
	var srv = load("res://server/server.gd").new()
	var ws := WsPalsu.new()
	var bekas := Node2D.new()
	bekas.name = "Y_Sort_Container"
	add_child(bekas)
	srv.set("_dunia", self)
	srv.set("_klien", {1: {
		"email": email, "nama": "Tester", "pos": Vector2(10.0, 20.0), "lokasi": Vector2(10.0, 20.0),
		"rot": 0.0, "rot_visual": 0.0, "bergerak": false,
		"dalam_kapal": false, "siap": true, "putus": false, "jenis_sambungan": "ws", "ws": ws,
		"tool_weapon": {"right_hand": "item_0043"},
		"tool_weapon_dura": {"right_hand": 130},
		"tool_weapon_uid": {"right_hand": "mb1"},
		"tool_weapon_upgrade": {"right_hand": {"lamp": true, "upgrade_dura": 3}},
		"equip_rev": 0, "pos_dihantar": false, "state": "base",
		"peralatan": {}, "peralatan_dura": {}, "peralatan_uid": {},
		"aurora": 0, "drone": -1, "jantina": "lelaki", "kepala": 87,
	}})
	srv.set("_inventori_klien", {email: []})
	# MP13: tembakan MP (gun_shot -> _dur_turun_alat_klien) susut 130->129,
	# had ikut upgrade Lv3 dan hantar peta upgrade bersama equip_dura.
	ws.mesej.clear()
	var dur_baru = srv.call("_dur_turun_alat_klien", 1, "right_hand", 1)
	var msg := _mesej_equip_dura(ws)
	var ed: Dictionary = msg.get("equip_dura", {}) if typeof(msg.get("equip_dura", {})) == TYPE_DICTIONARY else {}
	var ed_tw: Dictionary = ed.get("tool_weapon", {}) if typeof(ed.get("tool_weapon", {})) == TYPE_DICTIONARY else {}
	var upg_msg: Dictionary = (msg.get("tool_weapon_upgrade", {}) as Dictionary).get("right_hand", {}) if typeof(msg.get("tool_weapon_upgrade", {})) == TYPE_DICTIONARY else {}
	_semak(dur_baru == 129 \
			and int((srv.get("_klien")[1].get("tool_weapon_dura", {}) as Dictionary).get("right_hand", -1)) == 129 \
			and int(ed_tw.get("right_hand", -1)) == 129 \
			and bool(upg_msg.get("lamp", false)) and int(upg_msg.get("upgrade_dura", 0)) == 3,
		"MP13: Blaster MP susut 130->129 ikut upgrade Lv3; equip_dura bawa lamp + upgrade_dura")
	# MP14: klien terima equip_dura kekalkan durability 129, lamp dan ikon lamp.
	var mw = load("res://scene/level_3/MultiplayerWorld.gd").new()
	add_child(mw)
	var pemain := Node2D.new()
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	add_child(pemain)
	EquipRef.set_slot(pemain, "right_hand", "item_0043", {
		"id": "item_0043", "nama": "Basic EVA Blaster", "durability": 130,
		"lamp": true, "upgrade_dura": 3, "uid": "mb1",
	})
	mw.call("_on_kesan_update", msg)
	var d_eq: Dictionary = EquipRef.data_slot(pemain, "right_hand")
	_semak(int(d_eq.get("durability", -1)) == 129 and GunRef.lamp_terpasang(d_eq) \
			and GunRef.level_dura(d_eq) == 3 \
			and str(d_eq.get("ikon_path", "")) == IKON_GUN_LAMP \
			and GunRef.ikon(d_eq).resource_path == IKON_GUN_LAMP,
		"MP14: klien kemas kini durability 129, lamp dan ikon kuning di slot equip")
	# MP15: repair equipped di server pulihkan ke had upgrade 130 dan kekalkan upgrade.
	srv.set("_fabricator_pemain", [{
		"x": 10.0, "y": 20.0, "hp": 2, "resipi": 0, "kuantiti": 1, "sedang": false,
		"berhenti": false, "baki": 0, "jumlah": 0, "unit_selesai": 0, "masa": 0.0,
		"has_power": true, "hasil": [],
	}])
	srv.set("_inventori_klien", {email: [
		{"id": "item_0009", "nama": "Steel", "ikon_path": "", "scene_path": "", "kuantiti": 20},
		{"id": "item_0046", "nama": "Oxyfuel", "ikon_path": "", "scene_path": "", "kuantiti": 20},
	]})
	ws.mesej.clear()
	srv.call("_dur_repair_scrap", 1, {"id": "item_0043", "durability": 129,
		"sumber": "dipakai", "jenis": "senjata", "slot": "right_hand",
		"x": 10.0, "y": 20.0}, "repair")
	var msg_rep := _mesej_equip_dura(ws)
	var ed_rep: Dictionary = (msg_rep.get("equip_dura", {}) as Dictionary).get("tool_weapon", {}) if typeof(msg_rep.get("equip_dura", {})) == TYPE_DICTIONARY else {}
	var upg_rep: Dictionary = (msg_rep.get("tool_weapon_upgrade", {}) as Dictionary).get("right_hand", {}) if typeof(msg_rep.get("tool_weapon_upgrade", {})) == TYPE_DICTIONARY else {}
	_semak(int((srv.get("_klien")[1].get("tool_weapon_dura", {}) as Dictionary).get("right_hand", -1)) == 130 \
			and int(ed_rep.get("right_hand", -1)) == 130 \
			and bool(upg_rep.get("lamp", false)) and int(upg_rep.get("upgrade_dura", 0)) == 3,
		"MP15: repair equipped Blaster Lv3 pulihkan ke 130 dan hantar upgrade kekal")
	mw.call("_on_kesan_update", msg_rep)
	var d_rep: Dictionary = EquipRef.data_slot(pemain, "right_hand")
	_semak(int(d_rep.get("durability", -1)) == 130 and GunRef.lamp_terpasang(d_rep) and GunRef.level_dura(d_rep) == 3,
		"MP15b: klien nampak durability 130 selepas repair dan ikon/lamp kekal")
	# MP16: entri inventori klien daripada server kekal lamp/upgrade/durability 130.
	var src := {
		"id": "item_0043", "nama": "Basic EVA Blaster",
		"ikon_path": IKON_GUN, "scene_path": "res://scene/Item/0043Pistol/0043Pistol.tscn",
		"kuantiti": 1, "durability": 130, "uid": "mb1", "lamp": true, "upgrade_dura": 3,
	}
	var inv_entri: Dictionary = mw.call("_entri_inventori_server", src)
	_semak(int(inv_entri.get("durability", -1)) == 130 and GunRef.lamp_terpasang(inv_entri) \
			and GunRef.level_dura(inv_entri) == 3 \
			and str(inv_entri.get("ikon_path", "")) == IKON_GUN_LAMP \
			and inv_entri.get("ikon") is Texture2D \
			and (inv_entri.get("ikon") as Texture2D).resource_path == IKON_GUN_LAMP,
		"MP16: _entri_inventori_server kekal lamp/upgrade/dura 130 dan ikon lamp (tidak clamp 100)")
	# MP17: normalizer server storage/beg/kapal kekal upgrade dan ikon lamp.
	var st_bersih: Array = srv.call("_storage_bersih_simpanan", [src])
	var beg_norm: Dictionary = srv.call("_beg_norm", {"x": 0.0, "y": 0.0, "simpanan": [src]}, 1)
	var kapal_norm: Dictionary = srv.call("_kapal_norm", {"jenis": "kapal_kecil", "pemilik": email,
		"x": 10.0, "y": 20.0, "simpanan": [src]}, 7)
	var semua_norm_ok: bool = true
	for e_n in [st_bersih[0], (beg_norm.get("simpanan", []) as Array)[0], (kapal_norm.get("simpanan", []) as Array)[0]]:
		if int((e_n as Dictionary).get("durability", -1)) != 130 \
				or not GunRef.lamp_terpasang(e_n) or GunRef.level_dura(e_n) != 3 \
				or str((e_n as Dictionary).get("ikon_path", "")) != IKON_GUN_LAMP:
			semua_norm_ok = false
	_semak(semua_norm_ok, "MP17: normalizer server storage/beg/kapal kekal lamp, upgrade Lv3, durability 130")
	# MP18: salin_dura + beg server simpan/ambil kekal upgrade dan ikon lamp.
	var s_drop: Dictionary = DurRef.salin_dura(src, {"id": "item_0043", "nama": "Basic EVA Blaster",
		"ikon_path": IKON_GUN, "scene_path": "res://scene/Item/0043Pistol/0043Pistol.tscn", "kuantiti": 1})
	srv.set("_beg", {})
	srv.set("_beg_id_seterusnya", 1)
	srv.set("_inventori_klien", {email: []})
	var id_beg: int = int(srv.call("_beg_spawn", Vector2(10.0, 20.0), [s_drop], 600.0))
	var beg_srv: Dictionary = (srv.get("_beg") as Dictionary).get(str(id_beg), {})
	var e_beg_s: Dictionary = (beg_srv.get("simpanan", []) as Array)[0] if not (beg_srv.get("simpanan", []) as Array).is_empty() else {}
	ws.mesej.clear()
	srv.call("_beg_ambil", 1, {"beg": id_beg, "id": "item_0043", "jumlah": 1, "uid": "mb1"})
	var inv_beg: Array = srv.call("_konteks_inventori_email", email)
	var e_beg_inv: Dictionary = _ada_gun(inv_beg, "mb1")
	_semak(GunRef.lamp_terpasang(s_drop) and GunRef.level_dura(s_drop) == 3 \
			and int(s_drop.get("durability", -1)) == 130 \
			and GunRef.lamp_terpasang(e_beg_s) and int(e_beg_s.get("durability", -1)) == 130 \
			and str(e_beg_s.get("ikon_path", "")) == IKON_GUN_LAMP \
			and GunRef.lamp_terpasang(e_beg_inv) and GunRef.level_dura(e_beg_inv) == 3 \
			and int(e_beg_inv.get("durability", -1)) == 130 \
			and str(e_beg_inv.get("ikon_path", "")) == IKON_GUN_LAMP,
		"MP18: salin_dura dan beg server simpan/ambil kekal lamp/upgrade/130")
	# MP19: kapal server ke_kapal/ke_beg kekal upgrade dan ikon lamp.
	var kapal_mp: Dictionary = srv.call("_kapal_norm", {"jenis": "kapal_kecil", "pemilik": email,
		"x": 10.0, "y": 20.0, "penunggang": 1, "simpanan": []}, 7)
	srv.set("_kapal", {7: kapal_mp})
	srv.set("_inventori_klien", {email: [src.duplicate(true)]})
	srv.call("_kapal_pindah", 1, {"kapal": 7, "id": "item_0043", "jumlah": 1,
		"arah": "ke_kapal", "durability": 130, "uid": "mb1"})
	var e_kapal: Dictionary = (kapal_mp.get("simpanan", []) as Array)[0] if not (kapal_mp.get("simpanan", []) as Array).is_empty() else {}
	srv.call("_kapal_pindah", 1, {"kapal": 7, "id": "item_0043", "jumlah": 1,
		"arah": "ke_beg", "durability": 130, "uid": "mb1"})
	var inv_kapal: Array = srv.call("_konteks_inventori_email", email)
	var e_kapal_inv: Dictionary = _ada_gun(inv_kapal, "mb1")
	_semak(GunRef.lamp_terpasang(e_kapal) and GunRef.level_dura(e_kapal) == 3 \
			and int(e_kapal.get("durability", -1)) == 130 \
			and str(e_kapal.get("ikon_path", "")) == IKON_GUN_LAMP \
			and GunRef.lamp_terpasang(e_kapal_inv) and GunRef.level_dura(e_kapal_inv) == 3 \
			and int(e_kapal_inv.get("durability", -1)) == 130 \
			and str(e_kapal_inv.get("ikon_path", "")) == IKON_GUN_LAMP,
		"MP19: kapal MP ke_kapal/ke_beg kekal lamp/upgrade/130")
	# MP20: pemain jauh nampak lamp/upgrade Gun daripada snapshot world.
	var nm_aktif_lama: bool = NetworkManager.aktif
	var nm_user_lama: String = NetworkManager.user_id
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	NetworkManager.user_id = "1"
	var mw_jauh = load("res://scene/level_3/MultiplayerWorld.gd").new()
	add_child(mw_jauh)
	var data_jauh := {
		"7": {
			"x": 40.0, "y": 50.0, "state": "base", "rot": 0.0, "rot_visual": 0.0,
			"nama": "Rakan", "dalam_kapal": false, "bergerak": false,
			"lombong": {"hidup": false}, "perisai": 0, "cas": false,
			"aurora": 0, "peralatan": {},
			"tool_weapon": {"right_hand": "item_0043"},
			"tool_weapon_upgrade": {"right_hand": {"lamp": true, "upgrade_dura": 3}},
			"equip_dura": {"tool_weapon": {"right_hand": 129}, "peralatan": {}},
			"senjata_aktif": "item_0043",
		},
	}
	mw_jauh.call("_on_world_update", data_jauh)
	var nod_jauh = (mw_jauh.get("_pemain_jauh") as Dictionary).get("7")
	var d_jauh: Dictionary = EquipRef.data_slot(nod_jauh, "right_hand") if nod_jauh != null else {}
	var pistol_jauh = nod_jauh.get_node_or_null("Pistol") if nod_jauh != null else null
	var lampu_jauh = pistol_jauh.get_node_or_null("LampuGun") if pistol_jauh != null else null
	_semak(nod_jauh != null and GunRef.lamp_terpasang(d_jauh) and GunRef.level_dura(d_jauh) == 3 \
			and int(d_jauh.get("durability", -1)) == 129 \
			and str(d_jauh.get("ikon_path", "")) == IKON_GUN_LAMP \
			and lampu_jauh != null and bool(lampu_jauh.visible),
		"MP20: pemain jauh nampak lamp/upgrade Lv3 dan durability 129 (synced dari world)")
	# MP21: normalisasi beg klien (snapshot server) kekal ikon lamp/upgrade.
	var BegRef = load("res://scene/level_3/build_system/beg/BegBarang.gd")
	var beg_klien: Array = BegRef.normalisasi_senarai([src], false)
	_semak(not beg_klien.is_empty() and int(beg_klien[0].get("durability", -1)) == 130 \
			and GunRef.lamp_terpasang(beg_klien[0]) and GunRef.level_dura(beg_klien[0]) == 3 \
			and str(beg_klien[0].get("ikon_path", "")) == IKON_GUN_LAMP \
			and beg_klien[0].get("ikon") is Texture2D \
			and (beg_klien[0].get("ikon") as Texture2D).resource_path == IKON_GUN_LAMP,
		"MP21: normalisasi_beg klien kekal lamp/upgrade/130 dan ikon lamp")
	mw_jauh.call("_bersihkan_entiti_server_klien")
	mw_jauh.queue_free()
	NetworkManager.aktif = nm_aktif_lama
	NetworkManager.user_id = nm_user_lama
	pemain.queue_free()
	mw.queue_free()
	bekas.queue_free()
	srv.free()
	await get_tree().process_frame
