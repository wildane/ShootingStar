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
const EquipSuitRef := preload("res://scene/astro/EquipSuit.gd")

const SLOT := "slot_uji_equip_sp"
const EQ := {
	"body": "item_0038",
	"head": "item_0039",
	"leg": "item_0040",
	"hand": "item_0041",
	"backpack": "item_0042",
}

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
	EquipSuitRef.set_aktif(p, true)
	EquipAuroraRef.set_slot_items(p, EQ)
	EquipAuroraRef.set_kepala(p, 88)
	var inv = get_node_or_null("/root/InventoryManager")
	if inv:
		inv.senarai_barang.clear()
	SaveManager.hapus_slot(SLOT)
	SaveManager.sesi_mp = false
	var simpan_ok: bool = SaveManager.simpan_ke_slot(SLOT)
	_semak(simpan_ok, "SP3: simpan ke slot SP berjaya")
	var fail = SaveManager._baca_fail_slot(SaveManager._laluan_slot(SLOT))
	var pd = fail.get("player_data", {})
	var eq_simpan = pd.get("peralatan", {}) if typeof(pd) == TYPE_DICTIONARY else {}
	_semak(typeof(eq_simpan) == TYPE_DICTIONARY and (eq_simpan as Dictionary) == EQ
			and bool(pd.get("suit_dipasang", false)),
		"SP4: fail save SP simpan semua equipment dipakai (%s)" % str(eq_simpan))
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
	_semak(EquipSuitRef.suit_aktif(p2) and eq_pulih == EQ
			and EquipAuroraRef.mask_aktif(p2) == 31
			and EquipAuroraRef.kepala(p2) == 88,
		"SP5: equipment dipakai dipulihkan dari save SP (%s)" % str(eq_pulih))
	_semak(EquipAuroraRef.slot_aktif(p2, "body") and EquipAuroraRef.slot_aktif(p2, "head")
			and EquipAuroraRef.slot_aktif(p2, "leg") and EquipAuroraRef.slot_aktif(p2, "hand")
			and EquipAuroraRef.slot_aktif(p2, "backpack"),
		"SP6: semua 5 slot equipment aktif selepas load")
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
	_mula_server()
	await _tunggu(8000)
	_semak(await _sambung_dan_muat_level(), "MP1: sambung pertama dan muat level berjaya")
	if _pemain() == null:
		return
	var p := _pemain()
	await _tunggu(350)
	EquipSuitRef.set_aktif(p, true)
	EquipAuroraRef.set_slot_items(p, EQ)
	EquipAuroraRef.set_kepala(p, 88)
	EquipAuroraRef.set_jantina(p, "perempuan")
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
			and bool(rekod.get("suit", false)) and int(rekod.get("aurora", 0)) == 31
			and int(rekod.get("kepala", 0)) == 88 and str(rekod.get("jantina", "")) == "perempuan",
		"MP2: server simpan equipment dipakai dalam pemain_lokasi.json (%s)" % str(eq_disk))

	_semak(await _sambung_dan_muat_level(), "MP3: relog berjaya")
	if _pemain() == null:
		return
	var ok: bool = await _tunggu_syarat(5000, func():
		var pl := _pemain()
		return pl != null and EquipAuroraRef.slot_items(pl) == EQ and EquipSuitRef.suit_aktif(pl))
	var p2 := _pemain()
	var eq_pulih: Dictionary = EquipAuroraRef.slot_items(p2)
	_semak(ok and EquipSuitRef.suit_aktif(p2) and eq_pulih == EQ
			and EquipAuroraRef.mask_aktif(p2) == 31 and EquipAuroraRef.kepala(p2) == 88,
		"MP4: equipment dipakai dipulihkan selepas relog MP (%s)" % str(eq_pulih))
	_semak(EquipAuroraRef.jantina(p2) == "perempuan",
		"MP5: pilihan jantina kekal selepas relog")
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
