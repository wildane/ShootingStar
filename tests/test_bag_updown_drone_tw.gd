extends Node2D

## Ujian headless ciri baharu (SP: default, MP: -- --mod=mp):
## - BAG INVENTORY: label berat 0/1000 + butang Up/Down untuk pindah semua
##   barang bag <-> Player inventory (SP & MP).
## - Drone/Gun boleh di-equip/unequip dalam slot Weapon; Tool dalam slot Tool.
## - Weapon Attachment hanya menerima drone yang di-equip dalam slot Weapon.
## - Highlight slot sah semasa drag (Equipment, Tool/Weapon, drone).
## - Bunyi klik pada butang HUD kiri (Build, Inventory, Weapon Attachment,
##   Threat, Home).

const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const BEG_SCRIPT := preload("res://scene/level_3/build_system/beg/BegBarang.gd")
const STATUS_SCRIPT := preload("res://scene/astro/StatusPemain.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const DRONE_DEPLOYER := preload("res://scene/WeaponAttachment/Drone/DroneDeployer.gd")
const IkonWarnaRef := preload("res://scene/ui/IkonWarna.gd")
const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")

class SlotPalsu extends RefCounted:
	var data: Dictionary = {}
	var adalah_equip: bool = false

const IKON_STEEL := "res://scene/Item/0009Steel/Image_steel.png"
const IKON_WATER := "res://scene/Item/0010BottleOfWater/Image_water_bottle.png"
const IKON_DRONE := "res://scene/WeaponAttachment/Drone/Image_836.png"
const IKON_GUN := "res://scene/Item/0043Pistol/Image_pistol.png"
const IKON_LALAI := "res://scene/WeaponAttachment/weapon_attachment_default.png"

const DATA_DIR := "/tmp/ss_bag_tw_mp_test"
const PORT := 8892
const PORT_ENET := 8891
const URL := "ws://127.0.0.1:8892"

var lulus: bool = true
var mp_mode: bool = false
var _pid: int = -1
var _init: bool = false
var _email: String = ""
var _level: Node = null
var _ralat_mesej: String = ""
var _drone_state: int = -99

func _ready() -> void:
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

func _tunggu_syarat(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())

func _set_inv(senarai: Array) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))

func _qty_inv(id: String) -> int:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return 0
	for e in inv.senarai_barang:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			return int(e.get("kuantiti", 0))
	return 0

func _item_inv(id: String) -> Dictionary:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return {}
	for e in inv.senarai_barang:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			return e
	return {}

func _entri(id: String, nama: String, ikon: String, kuantiti: int = 1) -> Dictionary:
	var tex: Texture2D = load(ikon) if ResourceLoader.exists(ikon) else null
	return {
		"id": id, "nama": nama, "ikon": tex, "ikon_path": ikon,
		"scene_path": "", "kuantiti": kuantiti,
	}

func _bil_beg(beg: Node, id: String) -> int:
	var n := 0
	var simpanan = beg.get("simpanan")
	if typeof(simpanan) != TYPE_ARRAY:
		return 0
	for e in simpanan:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n

func _semak_bag_panel(panel, label: String) -> void:
	# Pasangan Up/Down yang kekal ialah pasangan tengah di sisi grid BAG
	# (pager_kapal), bukan pasangan bawah di pager Player Inventory.
	var atas: Button = panel.get("butang_up_kapal")
	var bawah: Button = panel.get("butang_down_kapal")
	var l_kapal: Label = panel.get("label_berat_kapal")
	var l_pemain: Label = panel.get("label_berat_pemain")
	_semak(atas != null and bawah != null and atas.visible and bawah.visible
			and atas.icon != null and bawah.icon != null
			and atas.tooltip_text == "Up" and bawah.tooltip_text == "Down",
		label + ": butang Up/Down tengah di sisi grid BAG wujud dan kelihatan")
	_semak(panel.get("butang_up_beg") == null and panel.get("butang_down_beg") == null
			and panel.find_child("ButangUpBeg", true, false) == null
			and panel.find_child("ButangDownBeg", true, false) == null,
		label + ": butang Up/Down bawah di pager Player Inventory tiada")
	_semak(panel.butang_sebelum_beg != null and panel.butang_selepas_beg != null
			and panel.butang_sebelum_beg.visible and panel.butang_selepas_beg.visible
			and panel.label_halaman_beg != null and panel.label_halaman_beg.visible,
		label + ": pager Player Inventory (<, nombor halaman, >) dikekalkan")
	_semak(l_pemain != null and l_pemain.visible and l_pemain.text.contains("/1000")
			and l_kapal != null and not l_kapal.visible,
		label + ": label berat pemain x/1000 dipaparkan; label berat kapal tersembunyi (%s)"
		% (l_pemain.text if l_pemain != null else "null"))

func _pemain() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and is_instance_valid(p) and bool(p.get_meta("local", false)):
			return p as Node2D
	return null

func _semak_click_hud(pemain_akar: Node) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx == null:
		_semak(false, "HUD: autoload Sfx wujud")
		return
	var cb := Callable(sfx, "_bunyi_klik")
	var senarai: Array = []
	for nama in ["BuildButton", "InventoryButton", "WeaponAttachment", "ButangThreat"]:
		senarai.append(pemain_akar.find_child(nama, true, false))
	var grid := pemain_akar.get_node_or_null("BuildGrid")
	if grid != null:
		senarai.append(grid.get("_butang_rumah"))
	var semua := true
	for b in senarai:
		if not (b is Button) or not (b as Button).pressed.is_connected(cb):
			semua = false
	_semak(semua and senarai.size() >= 5,
		"HUD: semua butang kiri (Build, Inventory, Weapon Attachment, Threat, Home) ada bunyi klik")

func _uji_sp() -> void:
	NetworkManager.aktif = false
	var pemain := CharacterBody2D.new()
	pemain.name = "PemainUji"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	add_child(pemain)
	pemain.global_position = Vector2(1000.0, 1020.0)
	var status = STATUS_SCRIPT.new()
	status.name = "StatusPemain"
	pemain.add_child(status)
	status.set_process(false)
	_set_inv([])
	await get_tree().process_frame

	# --- BAG: label berat + Up/Down semua barang ---
	var beg = BEG_SCRIPT.spawn(self, Vector2(1010.0, 1020.0), [_entri("item_0009", "Steel", IKON_STEEL, 1)])
	await _tunggu(100)
	beg.call("_togol_panel")
	await _tunggu(100)
	var bag_panel = beg.get("_panel")
	_semak(bag_panel != null, "SP: panel BAG INVENTORY terbuka")
	if bag_panel == null:
		return
	_semak_bag_panel(bag_panel, "SP BAG")
	_set_inv([
		_entri("item_0009", "Steel", IKON_STEEL, 2),
		_entri("item_0010", "Bottle of Water", IKON_WATER, 1),
		_entri("drone_ringan", "Mk I Combat Drone", IKON_DRONE, 1),
		_entri("item_0043", "Basic EVA Blaster", IKON_GUN, 1),
	])
	bag_panel.call("segarkan")
	await get_tree().process_frame
	bag_panel.butang_up_kapal.pressed.emit()
	await _tunggu(80)
	_semak(_qty_inv("item_0009") == 0 and _qty_inv("item_0010") == 0
			and _qty_inv("drone_ringan") == 0 and _qty_inv("item_0043") == 0
			and _bil_beg(beg, "item_0009") == 3 and _bil_beg(beg, "item_0010") == 1
			and _bil_beg(beg, "drone_ringan") == 1 and _bil_beg(beg, "item_0043") == 1,
		"SP BAG: Up pindah semua barang Player -> bag")
	bag_panel.butang_down_kapal.pressed.emit()
	await _tunggu(80)
	_semak(_qty_inv("item_0009") == 3 and _qty_inv("item_0010") == 1
			and _qty_inv("drone_ringan") == 1 and _qty_inv("item_0043") == 1
			and _bil_beg(beg, "item_0009") == 0 and _bil_beg(beg, "drone_ringan") == 0,
		"SP BAG: Down pindah semua barang bag -> Player")
	beg.call("_tutup_panel")
	beg.queue_free()
	await _tunggu(60)

	# --- Tools / Weapon: drone & Gun slot Weapon, Tool slot Tool ---
	_set_inv([
		_entri("item_0009", "Steel", IKON_STEEL, 1),
		_entri("drone_ringan", "Mk I Combat Drone", IKON_DRONE, 1),
		_entri("item_0043", "Basic EVA Blaster", IKON_GUN, 1),
		_entri("item_0045", "Drill", IKON_GUN, 1),
	])
	var tw = SHIP_PANEL.new()
	add_child(tw)
	tw.sediakan(null, "pemain_tools_weapon")
	tw.visible = true
	await get_tree().process_frame
	var drone_data: Dictionary = _item_inv("drone_ringan").duplicate(true)
	var gun_data: Dictionary = _item_inv("item_0043").duplicate(true)
	var steel_data: Dictionary = _item_inv("item_0009").duplicate(true)
	var drill_data: Dictionary = _item_inv("item_0045").duplicate(true)
	tw.call("_pilih_untuk_slot_tool_weapon", drone_data)
	await get_tree().process_frame
	_semak(str(tw.call("id_slot_tool_weapon", "drone")) == "drone_ringan"
			and str(tw.call("id_slot_tool_weapon", "left_hand")) == ""
			and str(tw.call("id_slot_tool_weapon", "right_hand")) == ""
			and _qty_inv("drone_ringan") == 0
			and EquipSenjataRef.item_slot(pemain, "drone") == "drone_ringan",
		"SP TW: drone di-equip ke slot Drone dan keluar dari beg")

	# Highlight drag: drone -> slot Drone; Drill -> Right Hand (auto); Steel tiada.
	var sl_drone := SlotPalsu.new()
	sl_drone.data = drone_data
	var sl_drill := SlotPalsu.new()
	sl_drill.data = drill_data
	var sl_steel := SlotPalsu.new()
	sl_steel.data = steel_data
	var kotak_drone = tw.call("_kawasan_sasaran_seret", sl_drone, Vector2.ZERO)
	var kotak_drill = tw.call("_kawasan_sasaran_seret", sl_drill, Vector2.ZERO)
	var kotak_steel = tw.call("_kawasan_sasaran_seret", sl_steel, Vector2.ZERO)
	var rect_drone: Rect2 = tw.call("_slot_ganti_rect", "drone")
	var rect_right: Rect2 = tw.call("_slot_ganti_rect", "right_hand")
	var rect_left: Rect2 = tw.call("_slot_ganti_rect", "left_hand")
	_semak(kotak_drone is Rect2 and (kotak_drone as Rect2) == rect_drone
			and kotak_drill is Rect2 and (kotak_drill as Rect2) == rect_right
			and rect_left.size.x > 0.0 and rect_left != rect_right
			and kotak_steel is Rect2 and (kotak_steel as Rect2).size.x <= 0.0,
		"SP highlight: Drone sorot slot Drone, Drill sorot Right Hand, Steel tiada slot")
	# Ikut posisi seret: Drill di slot Left Hand sorot Left Hand, bukan Right Hand.
	var kotak_drill_kiri = tw.call("_kawasan_sasaran_seret", sl_drill, rect_left.get_center())
	var kotak_drill_drone = tw.call("_kawasan_sasaran_seret", sl_drill, rect_drone.get_center())
	var kotak_steel_kiri = tw.call("_kawasan_sasaran_seret", sl_steel, rect_left.get_center())
	_semak(kotak_drill_kiri is Rect2 and (kotak_drill_kiri as Rect2) == rect_left
			and kotak_drill_drone is Rect2 and (kotak_drill_drone as Rect2) == rect_right
			and kotak_steel_kiri is Rect2 and (kotak_steel_kiri as Rect2).size.x <= 0.0,
		"SP highlight: Drill di posisi Left Hand sorot Left Hand; Drill di Drone kekal sorot Right Hand; Steel tiada slot")

	# Drill auto Right Hand; kedua-dua alat boleh serentak dengan Drone.
	tw.call("_pilih_untuk_slot_tool_weapon", drill_data)
	await get_tree().process_frame
	_semak(str(tw.call("id_slot_tool_weapon", "right_hand")) == "item_0045"
			and str(tw.call("id_slot_tool_weapon", "left_hand")) == ""
			and _qty_inv("item_0045") == 0
			and EquipSenjataRef.item_slot(pemain, "right_hand") == "item_0045",
		"SP TW: Drill auto masuk Right Hand")

	# Gun ketika Right Hand berisi -> auto masuk Left Hand.
	tw.call("_pilih_untuk_slot_tool_weapon", gun_data)
	await get_tree().process_frame
	_semak(str(tw.call("id_slot_tool_weapon", "left_hand")) == "item_0043"
			and str(tw.call("id_slot_tool_weapon", "right_hand")) == "item_0045"
			and str(tw.call("id_slot_tool_weapon", "drone")) == "drone_ringan"
			and _qty_inv("item_0043") == 0,
		"SP TW: Gun auto masuk Left Hand; ketiga-tiga slot berisi serentak")

	# DroneDeployer hanya nampak drone yang di-equip dalam slot Drone.
	var lapis := CanvasLayer.new()
	add_child(lapis)
	var deployer := DRONE_DEPLOYER.new()
	deployer.name = "WeaponAttachment"
	deployer.spawn_icon = load("res://scene/WeaponAttachment/Drone/Image_836.png")
	deployer.drone_scenes = [load("res://scene/WeaponAttachment/Drone/DroneRingan.tscn") as PackedScene]
	deployer.drone_names = ["Mk I Combat Drone"]
	deployer.drone_item_ids = ["drone_ringan"]
	lapis.add_child(deployer)
	await _tunggu(120)
	_semak((deployer.call("_jenis_terbuka") as Array) == [0],
		"SP DroneDeployer: drone yang di-equip dalam slot Drone disenaraikan")

	# Use jadi Unequip untuk item equipped; tekan pulangkan drone ke beg.
	tw.call("_papar_keterangan", tw.call("_data_slot_ganti", "drone"), false)
	await get_tree().process_frame
	_semak(tw.butang_use.visible and not tw.butang_use.disabled
			and tw.butang_use.text == "Unequip",
		"SP Use: item equipped tunjuk butang Unequip")
	tw.butang_use.pressed.emit()
	await _tunggu(80)
	_semak(str(tw.call("id_slot_tool_weapon", "drone")) == ""
			and _qty_inv("drone_ringan") == 1
			and EquipSenjataRef.item_slot(pemain, "drone") == ""
			and EquipSenjataRef.item_slot(pemain, "right_hand") == "item_0045"
			and EquipSenjataRef.item_slot(pemain, "left_hand") == "item_0043",
		"SP Use: Unequip pulangkan drone ke beg; kedua-dua tangan kekal berisi")
	tw.queue_free()
	deployer.queue_free()
	lapis.queue_free()
	await _tunggu(60)

	# --- Highlight Equipment (Aurora): item sah sorot slot sepadan ---
	var eq = SHIP_PANEL.new()
	add_child(eq)
	eq.sediakan(null, "pemain_equipment")
	eq.visible = true
	await get_tree().process_frame
	var data_head: Dictionary = EquipAuroraRef.data_item("head")
	var sl_head := SlotPalsu.new()
	sl_head.data = data_head
	var sl_salah := SlotPalsu.new()
	sl_salah.data = steel_data
	var kotak_head = eq.call("_kawasan_sasaran_seret", sl_head, Vector2.ZERO)
	var rect_head: Rect2 = eq.call("_slot_ganti_rect", "head")
	var kotak_salah = eq.call("_kawasan_sasaran_seret", sl_salah, Vector2.ZERO)
	_semak(kotak_head is Rect2 and (kotak_head as Rect2) == rect_head
			and rect_head.size.x > 0.0
			and kotak_salah is Rect2 and (kotak_salah as Rect2).size.x <= 0.0,
		"SP highlight: Equipment slot Head cerah untuk Helmet, bukan untuk Steel")
	eq.queue_free()
	await _tunggu(60)

	status.queue_free()
	pemain.queue_free()
	await _tunggu(60)

# ==========================================================
# MP
# ==========================================================
func _dir_data() -> String:
	return DATA_DIR + "/godot/app_userdata/ShootingStar"

func _tulis_fixture_mp() -> void:
	var dir := _dir_data()
	DirAccess.make_dir_recursive_absolute(dir)
	var beg_data := {
		"id_seterusnya": 2,
		"beg": {
			"1": {
				"id": 1, "x": 141.0, "y": 220.0, "baki": 600.0,
				"simpanan": [
					{"id": "item_0009", "nama": "Steel", "ikon_path": IKON_STEEL,
						"scene_path": "", "kuantiti": 2},
				],
			},
		},
	}
	var f := FileAccess.open(dir + "/beg_server.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(beg_data))
		f.close()
	var inv_data := {}
	inv_data[_email] = [
		{"id": "item_0009", "nama": "Steel", "ikon_path": IKON_STEEL,
			"scene_path": "", "kuantiti": 1},
		{"id": "item_0010", "nama": "Bottle of Water", "ikon_path": IKON_WATER,
			"scene_path": "", "kuantiti": 1},
		{"id": "drone_ringan", "nama": "Mk I Combat Drone", "ikon_path": IKON_DRONE,
			"scene_path": "", "kuantiti": 1},
		{"id": "item_0043", "nama": "Basic EVA Blaster", "ikon_path": IKON_GUN,
			"scene_path": "", "kuantiti": 1},
		{"id": "item_0045", "nama": "Drill", "ikon_path": "res://scene/Item/0045Drill/Image_drill.png",
			"scene_path": "", "kuantiti": 1},
	]
	var f2 := FileAccess.open(dir + "/pemain_inventori.json", FileAccess.WRITE)
	if f2 != null:
		f2.store_string(JSON.stringify(inv_data))
		f2.close()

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

func _on_init(_d) -> void:
	_init = true

func _on_ralat(mesej: String) -> void:
	_ralat_mesej = mesej

func _on_drone_state(data: Dictionary) -> void:
	_drone_state = int(data.get("index", -99))

func _sambung_dan_muat_level() -> bool:
	if not NetworkManager.init_received.is_connected(_on_init):
		NetworkManager.init_received.connect(_on_init)
	if not NetworkManager.ralat_server.is_connected(_on_ralat):
		NetworkManager.ralat_server.connect(_on_ralat)
	if not NetworkManager.drone_state_update.is_connected(_on_drone_state):
		NetworkManager.drone_state_update.connect(_on_drone_state)
	for cubaan in 3:
		_init = false
		NetworkManager.aktif = false
		var ralat := NetworkManager.connect_server(URL, _email, "Fitur")
		if ralat == OK:
			var akhir := Time.get_ticks_msec() + 15000
			while Time.get_ticks_msec() < akhir and not _init:
				await get_tree().process_frame
		if _init:
			break
		NetworkManager.putuskan()
		await _tunggu(800)
	if not _init:
		return false
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	_level = LEVEL_SCENE.instantiate()
	add_child(_level)
	return await _tunggu_syarat(9000, func(): return _level != null and _pemain() != null and _level.get_node_or_null("MultiplayerWorld") != null)

func _beg_server_id(id: int) -> Node2D:
	for b in get_tree().get_nodes_in_group("BegBarang"):
		if b is Node2D and is_instance_valid(b) and int(b.get_meta("id_server", 0)) == id:
			return b as Node2D
	return null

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
	_email = "fitur.tw.%d@shootingstar.test" % Time.get_ticks_msec()
	OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	_tulis_fixture_mp()
	_mula_server()
	await _tunggu(8000)
	_semak(await _sambung_dan_muat_level(), "MP1: sambung dan muat level berjaya")
	var pemain := _pemain()
	if pemain == null:
		return
	pemain.global_position = Vector2(175.0, 200.0) # dekat beg 1 (141,220)
	var inv := get_node_or_null("/root/InventoryManager")
	var ok_awal: bool = await _tunggu_syarat(5000, func(): return _beg_server_id(1) != null and _qty_inv("drone_ringan") == 1 and _qty_inv("item_0043") == 1)
	_semak(ok_awal, "MP2: beg 1 dan inventori awal diterima")
	await _tunggu(700)

	_semak_click_hud(_level)

	var beg := _beg_server_id(1)
	if beg == null:
		return
	beg.call("_togol_panel")
	await _tunggu(120)
	var bag_panel = beg.get("_panel")
	_semak(bag_panel != null and bag_panel.visible, "MP3: panel BAG INVENTORY terbuka")
	if bag_panel == null:
		return
	_semak_bag_panel(bag_panel, "MP BAG")
	bag_panel.call("_naik_semua")
	var ok_up: bool = await _tunggu_syarat(5000, func(): return _bil_beg(beg, "item_0009") == 3 and _bil_beg(beg, "drone_ringan") == 1 and _bil_beg(beg, "item_0043") == 1 and _bil_beg(beg, "item_0010") == 1 and _qty_inv("drone_ringan") == 0 and _qty_inv("item_0043") == 0 and _qty_inv("item_0009") == 0 and _qty_inv("item_0010") == 0)
	_semak(ok_up, "MP BAG: Up hantar beg_simpan, semua barang Player -> bag")
	bag_panel.call("_turun_semua")
	var ok_down: bool = await _tunggu_syarat(5000, func(): return _qty_inv("item_0009") == 3 and _qty_inv("drone_ringan") == 1 and _qty_inv("item_0043") == 1 and _qty_inv("item_0010") == 1 and _bil_beg(beg, "item_0009") == 0 and _bil_beg(beg, "drone_ringan") == 0)
	_semak(ok_down, "MP BAG: Down pindah semua barang bag -> Player")
	beg.call("_tutup_panel")
	await _tunggu(200)

	# --- Equip drone melalui server, DroneDeployer & drone_toggle ---
	var tw = SHIP_PANEL.new()
	add_child(tw)
	tw.sediakan(null, "pemain_tools_weapon")
	tw.visible = true
	await get_tree().process_frame
	var drone_data: Dictionary = _item_inv("drone_ringan").duplicate(true)
	var gun_data: Dictionary = _item_inv("item_0043").duplicate(true)
	tw.call("_pilih_untuk_slot_tool_weapon", drone_data)
	var ok_drone: bool = await _tunggu_syarat(5000, func(): return str(tw.call("id_slot_tool_weapon", "drone")) == "drone_ringan" and _qty_inv("drone_ringan") == 0)
	_semak(ok_drone, "MP TW: drone di-equip ke slot Drone melalui server")

	var lapis := CanvasLayer.new()
	add_child(lapis)
	var deployer := DRONE_DEPLOYER.new()
	deployer.name = "WeaponAttachment"
	deployer.spawn_icon = load("res://scene/WeaponAttachment/Drone/Image_836.png")
	deployer.drone_scenes = [load("res://scene/WeaponAttachment/Drone/DroneRingan.tscn") as PackedScene]
	deployer.drone_names = ["Mk I Combat Drone"]
	deployer.drone_item_ids = ["drone_ringan"]
	lapis.add_child(deployer)
	await _tunggu(180)
	deployer.call("_isi_butang_jenis")
	await _tunggu(80)
	_semak((deployer.call("_jenis_terbuka") as Array) == [0],
		"MP DroneDeployer: drone dalam slot Drone disenaraikan")
	var glow_dron_mp: Texture2D = IkonWarnaRef.ikon(load(IKON_DRONE) as Texture2D, Color(0.45, 0.95, 1.0, 1.0))
	_semak(deployer.icon != null and deployer.icon.resource_path == IKON_DRONE
			and bool(deployer.get("_aset_dipanaskan"))
			and ResourceLoader.has_cached("res://scene/WeaponAttachment/Drone/DroneRingan.tscn"),
		"MP DroneDeployer: ikon butang ikut drone dan aset dipanaskan semasa load")
	var hud_deployer = _level.get_node_or_null("CanvasLayer/MarginContainer/VBoxContainer/WeaponAttachment")
	await _tunggu(120)
	_semak(hud_deployer != null and hud_deployer.icon != null
			and hud_deployer.icon.resource_path == IKON_DRONE,
		"MP DroneDeployer: butang Weapon Attachment HUD sebenar ikut drone di slot Drone")
	_ralat_mesej = ""
	_drone_state = -99
	var t_tekan_mp := Time.get_ticks_usec()
	deployer.pressed.emit()
	var ms_tekan_mp: float = float(Time.get_ticks_usec() - t_tekan_mp) / 1000.0
	_semak(int(deployer.active_index) == 0 and deployer.icon == glow_dron_mp and ms_tekan_mp < 100.0,
		"MP DroneDeployer: tekan pertama aktif serta-merta tanpa load (%.2f ms)" % ms_tekan_mp)
	await _tunggu(500)
	_semak(_drone_state == 0 and _ralat_mesej == "" and int(deployer.active_index) == 0,
		"MP DroneDeployer: tekan butang Weapon Attachment hantar drone_toggle aktif")
	_drone_state = -99
	deployer.pressed.emit()
	await _tunggu(500)
	_semak(_drone_state == -1 and int(deployer.active_index) == -1,
		"MP DroneDeployer: tekan kedua hantar drone_toggle OFF")

	# Equip Gun: auto ke Right Hand; drone kekal dalam slot Drone.
	tw.call("_pilih_untuk_slot_tool_weapon", gun_data)
	var ok_gun: bool = await _tunggu_syarat(5000, func(): return str(tw.call("id_slot_tool_weapon", "right_hand")) == "item_0043" and _qty_inv("item_0043") == 0 and _qty_inv("drone_ringan") == 0)
	_semak(ok_gun and str(tw.call("id_slot_tool_weapon", "drone")) == "drone_ringan",
		"MP TW: Gun auto masuk Right Hand; drone kekal dalam slot Drone")
	# Drill masuk Left Hand kerana Right Hand berisi Gun: dua tangan serentak.
	var drill_data: Dictionary = _item_inv("item_0045").duplicate(true)
	tw.call("_pilih_untuk_slot_tool_weapon", drill_data)
	var ok_drill: bool = await _tunggu_syarat(5000, func(): return str(tw.call("id_slot_tool_weapon", "left_hand")) == "item_0045" and _qty_inv("item_0045") == 0)
	_semak(ok_drill and str(tw.call("id_slot_tool_weapon", "right_hand")) == "item_0043"
			and str(tw.call("id_slot_tool_weapon", "drone")) == "drone_ringan"
			and EquipSenjataRef.item_slot(pemain, "left_hand") == "item_0045"
			and EquipSenjataRef.item_slot(pemain, "right_hand") == "item_0043",
		"MP TW: Drill masuk Left Hand melalui server; tiga slot berisi serentak")
	# Highlight drag MP: posisi jari menentukan slot yang menyala.
	var sl_mp_kiri := SlotPalsu.new()
	sl_mp_kiri.data = drill_data
	var rect_mp_kiri: Rect2 = tw.call("_slot_ganti_rect", "left_hand")
	var rect_mp_kanan: Rect2 = tw.call("_slot_ganti_rect", "right_hand")
	var rect_mp_drone: Rect2 = tw.call("_slot_ganti_rect", "drone")
	var mp_sorot_kiri = tw.call("_kawasan_sasaran_seret", sl_mp_kiri, rect_mp_kiri.get_center())
	var mp_sorot_drone = tw.call("_kawasan_sasaran_seret", sl_mp_kiri, rect_mp_drone.get_center())
	_semak(mp_sorot_kiri is Rect2 and (mp_sorot_kiri as Rect2) == rect_mp_kiri
			and mp_sorot_drone is Rect2 and (mp_sorot_drone as Rect2) == rect_mp_kanan,
		"MP highlight: Drill di posisi Left Hand sorot Left Hand; di slot Drone kekal sorot slot sah")
	await _tunggu(120)
	var pistol_mp := pemain.get_node_or_null("Pistol") as Sprite2D
	_semak(hud_deployer != null and hud_deployer.icon != null
			and hud_deployer.icon.resource_path == IKON_DRONE
			and EquipSenjataRef.senjata_aktif(pemain) == "item_0043"
			and EquipSenjataRef.pistol_aktif(pemain)
			and pistol_mp != null and pistol_mp.visible,
		"MP DroneDeployer: ikon HUD ikut drone; pistol aktif automatik serentak")

	# Buang drone ke beg: ikon lalai; pistol kekal aktif (butang bukan untuk Gun).
	tw.call("_tanggal_tool_weapon", tw.call("_data_slot_ganti", "drone"), "drone")
	var ok_tanggal: bool = await _tunggu_syarat(5000, func(): return str(tw.call("id_slot_tool_weapon", "drone")) == "" and _qty_inv("drone_ringan") == 1)
	await _tunggu(120)
	_semak(ok_tanggal and deployer.icon != null
			and deployer.icon.resource_path == IKON_LALAI,
		"MP DroneDeployer: drone di-unequip ke beg -> ikon butang kembali lalai")
	deployer.pressed.emit()
	await _tunggu(120)
	pistol_mp = pemain.get_node_or_null("Pistol") as Sprite2D
	_semak(deployer.icon != null
			and deployer.icon.resource_path == IKON_LALAI
			and pistol_mp != null and pistol_mp.visible
			and EquipSenjataRef.pistol_aktif(pemain)
			and EquipSenjataRef.senjata_aktif(pemain) == "item_0043",
		"MP Gun: tekan butang tanpa dron tidak togol pistol; pistol kekal aktif")

	# Server tolak drone_toggle bila tiada dron dalam slot Drone.
	_ralat_mesej = ""
	NetworkManager.send({"type": "drone_toggle", "index": 0})
	var ok_ralat: bool = await _tunggu_syarat(3000, func(): return _ralat_mesej != "")
	_semak(ok_ralat and _ralat_mesej.contains("Drone slot"),
		"MP DroneDeployer: server tolak drone yang tidak di-equip dalam slot Drone (%s)" % _ralat_mesej)

	# Server simpan tool/weapon dalam pemain_lokasi.json.
	await _tunggu(1400)
	var rekod := _rekod_lokasi_disk()
	var tw_disk = rekod.get("tool_weapon", {})
	_semak(typeof(tw_disk) == TYPE_DICTIONARY and str((tw_disk as Dictionary).get("right_hand", "")) == "item_0043"
			and str((tw_disk as Dictionary).get("drone", "")) == "",
		"MP simpan: tool_weapon tiga slot tersimpan di pemain_lokasi.json (%s)" % str(tw_disk))

	# Relog: slot Weapon (Gun) dipulihkan daripada rekod server.
	tw.queue_free()
	deployer.queue_free()
	lapis.queue_free()
	await _tunggu(100)
	NetworkManager.putuskan()
	NetworkManager.aktif = false
	await _tunggu(2300)
	if is_instance_valid(_level):
		_level.queue_free()
		_level = null
	await _tunggu(300)
	_semak(await _sambung_dan_muat_level(), "MP4: relog berjaya")
	pemain = _pemain()
	if pemain != null:
		var ok_pulih: bool = await _tunggu_syarat(5000, func(): return EquipSenjataRef.item_slot(pemain, "right_hand") == "item_0043")
		var pistol_pulih := pemain.get_node_or_null("Pistol") as Sprite2D
		_semak(ok_pulih and EquipSenjataRef.senjata_aktif(pemain) == "item_0043"
				and EquipSenjataRef.pistol_aktif(pemain)
				and EquipSenjataRef.item_slot(pemain, "drone") == ""
				and pistol_pulih != null and pistol_pulih.visible,
			"MP5: slot Right Hand (Gun) dipulihkan selepas relog; pistol aktif automatik")
		var hud_pulih = _level.get_node_or_null("CanvasLayer/MarginContainer/VBoxContainer/WeaponAttachment")
		await _tunggu(250)
		_semak(hud_pulih != null and hud_pulih.icon != null
				and hud_pulih.icon.resource_path == IKON_LALAI
				and bool(hud_pulih.get("_aset_dipanaskan")),
			"MP6: selepas relog slot Drone kosong -> ikon Weapon Attachment lalai")
	NetworkManager.putuskan()
	NetworkManager.aktif = false
	await _tunggu(300)

func _jalan() -> void:
	if mp_mode:
		await _uji_mp()
		_henti_server()
		if NetworkManager.init_received.is_connected(_on_init):
			NetworkManager.init_received.disconnect(_on_init)
		if NetworkManager.ralat_server.is_connected(_on_ralat):
			NetworkManager.ralat_server.disconnect(_on_ralat)
		if NetworkManager.drone_state_update.is_connected(_on_drone_state):
			NetworkManager.drone_state_update.disconnect(_on_drone_state)
		OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	else:
		await _uji_sp()
	await get_tree().process_frame
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	get_tree().quit(0 if lulus else 1)
