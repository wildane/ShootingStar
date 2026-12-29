extends Node2D

## Ujian simpan/pulihkan equipment dipakai (SP: default, MP: -- --mod=mp).
## - SP: level_3 tidak spawn NPC Pesa; equipment dipakai disimpan dalam fail
##   save SP dan dipulihkan selepas load (bukan masuk balik ke bag).
## - MP: equipment dipakai dihantar ke server, disimpan dalam
##   pemain_lokasi.json, dipulihkan ke klien selepas relog, dan kekal di
##   server untuk pemain lain.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const ProfilRef := preload("res://scene/ui/ProfilPemain.gd")

const SLOT := "slot_uji_equip_sp"
const EQ := {
	"body": "item_0038",
	"head": "item_0039",
	"leg": "item_0040",
	"hand": "item_0041",
	"backpack": "item_0042",
}
## Item yang dimiliki pemain semasa simpan: 5 bahagian Aurora dan pistol.
## Item Aurora/pistol tiada scene_path atau guna scene item; ikon mesti kekal.
const ITEM_SIMPAN := [
	{"id": "item_0038", "nama": "Basic EVA Suit", "ikon_path": "res://assets/aurora/icon_baju.png", "scene_path": ""},
	{"id": "item_0039", "nama": "Basic EVA Helmet", "ikon_path": "res://assets/aurora/icon_helmet.png", "scene_path": ""},
	{"id": "item_0040", "nama": "Basic EVA Shoes", "ikon_path": "res://assets/aurora/icon_shoe.png", "scene_path": ""},
	{"id": "item_0041", "nama": "Basic EVA Glove", "ikon_path": "res://assets/aurora/icon_glove.png", "scene_path": ""},
	{"id": "item_0042", "nama": "Basic EVA Jetpack", "ikon_path": "res://assets/aurora/icon_backpack.png", "scene_path": ""},
	{"id": "item_0043", "nama": "Basic EVA Blaster", "ikon_path": "res://scene/Item/0043Pistol/Image_pistol.png", "scene_path": "res://scene/Item/0043Pistol/0043Pistol.tscn"},
]

const DATA_DIR := "/tmp/ss_simpan_equip_test"
const PORT := 8891
const PORT_ENET := 8890
const URL := "ws://127.0.0.1:8891"

var lulus: bool = true
var mp_mode: bool = false
var _pid: int = -1
var _init: bool = false
var _email: String = ""
var _level: Node = null


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
	if mp_mode:
		_email = "simpan.equip.%d@shootingstar.test" % Time.get_ticks_msec()
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame


func _tunggu_syarat(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())


func _pemain() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and is_instance_valid(p) and bool(p.get_meta("local", false)):
			return p as Node2D
	return null


func _dir_data() -> String:
	return DATA_DIR + "/godot/app_userdata/ShootingStar"


func _entri_inventori(id: String) -> Dictionary:
	for e in ITEM_SIMPAN:
		if str(e["id"]) == id:
			var ikon_path := str(e["ikon_path"])
			var ikon: Texture2D = load(ikon_path) if ResourceLoader.exists(ikon_path) else null
			var entri: Dictionary = {
				"id": id, "nama": str(e["nama"]), "ikon": ikon, "ikon_path": ikon_path,
				"scene_path": str(e["scene_path"]), "kuantiti": 1,
			}
			if id == "item_0042":
				entri["durability"] = 64
			elif id == "item_0043":
				entri["durability"] = 81
			return entri
	return {}


func _isi_inventori_penuh(inv) -> void:
	if inv == null:
		return
	inv.senarai_barang.clear()
	for e in ITEM_SIMPAN:
		inv.senarai_barang.append(_entri_inventori(str(e["id"])))


func _qty(inv, id: String) -> int:
	if inv == null:
		return 0
	for e in inv.senarai_barang:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			return int(e.get("kuantiti", 0))
	return 0


func _ada_ikon(inv, id: String) -> bool:
	if inv == null:
		return false
	for e in inv.senarai_barang:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			return e.get("ikon") is Texture2D and str(e.get("ikon_path", "")) != ""
	return false


func _semak_panel_equipment(pemain: Node, tag: String) -> void:
	var skrip_panel = load("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
	var panel = skrip_panel.new()
	add_child(panel)
	panel.sediakan(null, "pemain_equipment")
	panel.show_inventory()
	await _tunggu(120)
	var data_head: Dictionary = panel.call("_data_slot_ganti", "head")
	var data_back: Dictionary = panel.call("_data_slot_ganti", "backpack")
	_semak(EquipAuroraRef.slot_aktif(pemain, "head") and EquipAuroraRef.slot_aktif(pemain, "backpack")
			and EquipAuroraRef.slot_aktif(pemain, "body") and EquipAuroraRef.slot_aktif(pemain, "leg")
			and EquipAuroraRef.slot_aktif(pemain, "hand")
			and data_head.get("ikon") is Texture2D and data_back.get("ikon") is Texture2D,
		tag + ": panel Equipment papar ikon Helmet/Backpack dan semua slot kekal aktif")
	panel.queue_free()
	await _tunggu(80)


func _tulis_inventori_awal_mp() -> void:
	var dir := _dir_data()
	DirAccess.make_dir_recursive_absolute(dir)
	var laluan := dir + "/pemain_inventori.json"
	var data: Dictionary = {}
	if FileAccess.file_exists(laluan):
		var f0 := FileAccess.open(laluan, FileAccess.READ)
		if f0 != null:
			var lama = JSON.parse_string(f0.get_as_text())
			f0.close()
			if typeof(lama) == TYPE_DICTIONARY:
				data = lama
	var senarai: Array = []
	for e in ITEM_SIMPAN:
		senarai.append({
			"id": str(e["id"]), "nama": str(e["nama"]), "ikon_path": str(e["ikon_path"]),
			"scene_path": str(e["scene_path"]), "kuantiti": 1,
		})
	data[_email] = senarai
	var f := FileAccess.open(laluan, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()


func _on_init(_d) -> void:
	_init = true


func _mula_server() -> void:
	var exe := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://")
	_pid = OS.create_process("env", PackedStringArray([
		"XDG_DATA_HOME=" + DATA_DIR, exe, "--headless", "--path", proj,
		"res://server/server.tscn", "--", "--port=%d" % PORT,
		"--enet-port=%d" % PORT_ENET, "--seed=12345", "--grace-putus=1.0",
	]), false)


func _henti_server() -> void:
	if _pid > 0:
		OS.kill(_pid)
		_pid = -1


func _sambung_dan_muat_level() -> bool:
	if not NetworkManager.init_received.is_connected(_on_init):
		NetworkManager.init_received.connect(_on_init)
	for cubaan in 3:
		_init = false
		NetworkManager.aktif = false
		var ralat := NetworkManager.connect_server(URL, _email, "SimpanEquip")
		if ralat == OK:
			var akhir := Time.get_ticks_msec() + 15000
			while Time.get_ticks_msec() < akhir and not _init:
				await get_tree().process_frame
		if _init:
			break
		NetworkManager.putuskan()
		await _tunggu(1000)
	if not _init:
		return false
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	_level = LEVEL_SCENE.instantiate()
	add_child(_level)
	var siap: bool = await _tunggu_syarat(8000, func():
		return _level != null and _pemain() != null and _level.get_node_or_null("MultiplayerWorld") != null)
	return siap


func _uji_sp() -> void:
	NetworkManager.aktif = false
	SaveManager.sesi_mp = false
	SaveManager.mula_permainan_baru()

	# 1) NPC Pesa dimatikan dalam SP.
	var level = LEVEL_SCENE.instantiate()
	add_child(level)
	var ada_pemain: bool = await _tunggu_syarat(7000, func(): return _pemain() != null)
	await _tunggu(400)
	_semak(ada_pemain, "SP1: pemain wujud dalam level SP")
	_semak(level.get_node_or_null("NpcPesa") == null
			and level.find_children("NpcPesa", "", true, false).is_empty(),
		"SP2: NPC Pesa tidak wujud atau aktif dalam SP")
	level.queue_free()
	await _tunggu(350)

	# 2) Simpan equipment dipakai dalam save SP, kemudian muat semula.
	var p: Node2D = ASTRO_SCENE.instantiate()
	p.set_meta("local", true)
	add_child(p)
	await _tunggu(120)
	EquipAuroraRef.set_slot_items(p, EQ)
	EquipAuroraRef.set_dura(p, "backpack", 79)
	EquipAuroraRef.set_dura(p, "head", 55)
	EquipAuroraRef.set_dura(p, "body", 42)
	EquipAuroraRef.set_kepala(p, 88)
	ProfilRef.pakai_ke_pemain(p, {
		"jantina": "perempuan", "gaya_rambut": 88, "warna_kulit": 3, "warna_rambut": 2,
	})
	EquipSenjataRef.set_slot(p, "right_hand", "item_0043",
		{"id": "item_0043", "nama": "Basic EVA Blaster", "durability": 67})
	EquipSenjataRef.set_slot(p, "attachment", "item_0014",
		{"id": "item_0014", "nama": "Magnetic Shield", "durability": 7})
	var inv = get_node_or_null("/root/InventoryManager")
	_isi_inventori_penuh(inv)
	SaveManager.hapus_slot(SLOT)
	SaveManager.sesi_mp = false
	var simpan_ok: bool = SaveManager.simpan_ke_slot(SLOT)
	_semak(simpan_ok, "SP3: simpan ke slot SP berjaya")
	var fail = SaveManager._baca_fail_slot(SaveManager._laluan_slot(SLOT))
	var pd = fail.get("player_data", {})
	var eq_simpan = pd.get("peralatan", {}) if typeof(pd) == TYPE_DICTIONARY else {}
	var dura_simpan: Dictionary = pd.get("peralatan_dura", {}) if typeof(pd.get("peralatan_dura", {})) == TYPE_DICTIONARY else {}
	var tw_simpan: Dictionary = pd.get("tool_weapon_data", {}) if typeof(pd.get("tool_weapon_data", {})) == TYPE_DICTIONARY else {}
	var tw_rh: Dictionary = tw_simpan.get("right_hand", {}) if typeof(tw_simpan.get("right_hand", {})) == TYPE_DICTIONARY else {}
	var tw_att: Dictionary = tw_simpan.get("attachment", {}) if typeof(tw_simpan.get("attachment", {})) == TYPE_DICTIONARY else {}
	_semak(typeof(eq_simpan) == TYPE_DICTIONARY and (eq_simpan as Dictionary) == EQ
			and int(dura_simpan.get("backpack", -1)) == 79 and int(dura_simpan.get("head", -1)) == 55
			and int(dura_simpan.get("body", -1)) == 42
			and int(tw_rh.get("durability", -1)) == 67
			and str(tw_att.get("id", "")) == "item_0014"
			and int(tw_att.get("durability", -1)) == 7
			and typeof(pd.get("gaya_rambut")) != TYPE_STRING and int(pd.get("gaya_rambut", -1)) == 88
			and int(pd.get("warna_kulit", -1)) == 3 and int(pd.get("warna_rambut", -1)) == 2
			and not pd.has("suit_dipasang") and not pd.has("suit_dura"),
		"SP4: fail save SP simpan semua equipment dipakai, durability dan profil (%s)" % str(eq_simpan))
	var inv_disk: Array = fail.get("inventory_items", [])
	var id_disk := {}
	var ikon_disk_ok := true
	for e in inv_disk:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var id_e := str(e.get("id", ""))
		id_disk[id_e] = true
		if str(e.get("ikon_path", "")) == "":
			ikon_disk_ok = false
	_semak(inv_disk.size() == ITEM_SIMPAN.size() and id_disk.has("item_0039")
			and id_disk.has("item_0042") and id_disk.has("item_0043") and ikon_disk_ok,
		"SP4b: fail save SP simpan item Aurora/pistol bersama id dan ikon_path")
	p.queue_free()
	await _tunggu(120)

	SaveManager.tetapkan_slot(SLOT)
	SaveManager.load_game(get_tree().current_scene)
	var p2: Node2D = ASTRO_SCENE.instantiate()
	p2.set_meta("local", true)
	add_child(p2)
	await _tunggu(120)
	SaveManager.pakai_data_player(p2)
	var eq_pulih: Dictionary = EquipAuroraRef.slot_items(p2)
	var gun_pulih: Dictionary = EquipSenjataRef.data_slot(p2, "right_hand")
	var shield_pulih: Dictionary = EquipSenjataRef.data_slot(p2, "attachment")
	_semak(eq_pulih == EQ
			and EquipAuroraRef.mask_aktif(p2) == 31
			and EquipAuroraRef.kepala(p2) == 88
			and EquipAuroraRef.dura_slot(p2, "backpack") == 79
			and EquipAuroraRef.dura_slot(p2, "head") == 55
			and EquipAuroraRef.dura_slot(p2, "body") == 42
			and int(gun_pulih.get("durability", -1)) == 67
			and EquipSenjataRef.item_slot(p2, "attachment") == "item_0014"
			and int(shield_pulih.get("durability", -1)) == 7
			and typeof(p2.get_meta("gaya_rambut", null)) == TYPE_INT
			and int(p2.get_meta("gaya_rambut", -1)) == 88
			and int(p2.get_meta("warna_kulit", -1)) == 3
			and int(p2.get_meta("warna_rambut", -1)) == 2,
		"SP5: equipment dipakai, durability dan profil dipulihkan dari save SP (%s)" % str(eq_pulih))
	_semak(EquipAuroraRef.slot_aktif(p2, "body") and EquipAuroraRef.slot_aktif(p2, "head")
			and EquipAuroraRef.slot_aktif(p2, "leg") and EquipAuroraRef.slot_aktif(p2, "hand")
			and EquipAuroraRef.slot_aktif(p2, "backpack"),
		"SP6: semua 5 slot equipment aktif selepas load")
	var inv2 = get_node_or_null("/root/InventoryManager")
	var dura_bp_inv := -1
	var dura_gun_inv := -1
	for e in inv2.senarai_barang:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		if str(e.get("id", "")) == "item_0042":
			dura_bp_inv = int(e.get("durability", -1))
		elif str(e.get("id", "")) == "item_0043":
			dura_gun_inv = int(e.get("durability", -1))
	_semak(_qty(inv2, "item_0037") == 0 and _qty(inv2, "item_0038") == 1
			and _qty(inv2, "item_0039") == 1 and _qty(inv2, "item_0042") == 1
			and _qty(inv2, "item_0043") == 1
			and _ada_ikon(inv2, "item_0039") and _ada_ikon(inv2, "item_0042")
			and _ada_ikon(inv2, "item_0043")
			and dura_bp_inv == 64 and dura_gun_inv == 81,
		"SP7: inventori SP selepas load pulih item Aurora/pistol, ikon dan durability")
	await _semak_panel_equipment(p2, "SP8")
	# Kekal selepas beberapa saat dan kemas kini inventori (HUD/panel).
	await _tunggu(1200)
	inv2.inventory_dikemaskini.emit()
	await _tunggu(150)
	await _semak_panel_equipment(p2, "SP8b")
	p2.queue_free()
	await _tunggu(120)
	SaveManager.hapus_slot(SLOT)
	SaveManager.slot_aktif = ""
	SaveManager.data_player = {}


func _rekod_lokasi_disk() -> Dictionary:
	var laluan := _dir_data() + "/pemain_lokasi.json"
	if not FileAccess.file_exists(laluan):
		return {}
	var f := FileAccess.open(laluan, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	var rekod = (data as Dictionary).get(_email, {})
	return rekod if typeof(rekod) == TYPE_DICTIONARY else {}


func _uji_mp() -> void:
	_tulis_inventori_awal_mp()
	_mula_server()
	await _tunggu(8000)
	_semak(await _sambung_dan_muat_level(), "MP1: sambung pertama dan muat level berjaya")
	if _pemain() == null:
		return
	var p := _pemain()
	await _tunggu(350)
	var inv_mp = get_node_or_null("/root/InventoryManager")
	await _tunggu_syarat(4000, func(): return _qty(inv_mp, "item_0039") == 1)
	_semak(_qty(inv_mp, "item_0039") == 1 and _qty(inv_mp, "item_0042") == 1
			and _qty(inv_mp, "item_0043") == 1 and _ada_ikon(inv_mp, "item_0039")
			and _ada_ikon(inv_mp, "item_0043"),
		"MP1b: inventori MP awal (Aurora/pistol) diterima dengan ikon")
	EquipAuroraRef.set_slot_items(p, EQ)
	EquipAuroraRef.set_kepala(p, 88)
	EquipAuroraRef.set_jantina(p, "perempuan")
	ProfilRef.pakai_ke_pemain(p, {
		"jantina": "perempuan", "gaya_rambut": 88, "warna_kulit": 2, "warna_rambut": 4,
	})
	await _tunggu(600)
	NetworkManager.putuskan()
	NetworkManager.aktif = false
	await _tunggu(2300)
	if is_instance_valid(_level):
		_level.queue_free()
		_level = null
	await _tunggu(300)

	var rekod := _rekod_lokasi_disk()
	var eq_disk = rekod.get("peralatan", {})
	_semak(typeof(eq_disk) == TYPE_DICTIONARY and (eq_disk as Dictionary) == EQ
			and not rekod.has("suit") and not rekod.has("suit_dura")
				and int(rekod.get("aurora", 0)) == 31
				and int(rekod.get("kepala", 0)) == 88 and str(rekod.get("jantina", "")) == "perempuan"
				and int(rekod.get("gaya_rambut", -1)) == 88
				and int(rekod.get("warna_kulit", -1)) == 2
				and int(rekod.get("warna_rambut", -1)) == 4,
		"MP2: server simpan equipment, jantina dan profil dalam pemain_lokasi.json (%s)" % str(eq_disk))

	_semak(await _sambung_dan_muat_level(), "MP3: relog berjaya")
	if _pemain() == null:
		return
	var ok: bool = await _tunggu_syarat(5000, func():
		var pl := _pemain()
		return pl != null and EquipAuroraRef.slot_items(pl) == EQ)
	var p2 := _pemain()
	var eq_pulih: Dictionary = EquipAuroraRef.slot_items(p2)
	_semak(ok and eq_pulih == EQ
			and EquipAuroraRef.mask_aktif(p2) == 31 and EquipAuroraRef.kepala(p2) == 88
			and typeof(p2.get_meta("gaya_rambut", null)) == TYPE_INT
			and int(p2.get_meta("gaya_rambut", -1)) == 88
			and int(p2.get_meta("warna_kulit", -1)) == 2
			and int(p2.get_meta("warna_rambut", -1)) == 4,
		"MP4: equipment dan profil kepala dipulihkan selepas relog MP (%s)" % str(eq_pulih))
	_semak(EquipAuroraRef.jantina(p2) == "perempuan"
			and int(p2.get_meta("gaya_rambut", -1)) == 88,
		"MP5: pilihan jantina dan gaya_rambut kekal selepas relog")
	var inv2 = get_node_or_null("/root/InventoryManager")
	await _tunggu_syarat(4000, func(): return _qty(inv2, "item_0039") == 1)
	_semak(_qty(inv2, "item_0037") == 0 and _qty(inv2, "item_0039") == 1
			and _qty(inv2, "item_0042") == 1 and _qty(inv2, "item_0043") == 1
			and _ada_ikon(inv2, "item_0039") and _ada_ikon(inv2, "item_0042")
			and _ada_ikon(inv2, "item_0043"),
		"MP5b: inventori Aurora/pistol kekal dengan ikon selepas relog MP")
	await _semak_panel_equipment(p2, "MP6")
	await _tunggu(1200)
	inv2.inventory_dikemaskini.emit()
	await _tunggu(150)
	await _semak_panel_equipment(p2, "MP6b")
	NetworkManager.putuskan()
	NetworkManager.aktif = false
	await _tunggu(250)
	if is_instance_valid(_level):
		_level.queue_free()
		_level = null
	await _tunggu(200)


func _jalan() -> void:
	if mp_mode:
		await _uji_mp()
		_henti_server()
		await _tunggu(300)
	else:
		await _uji_sp()
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
