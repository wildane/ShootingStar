extends Node2D

## Ujian headless BUG 002-7: butang interaksi dunia (Board/beg) tidak muncul
## atau tidak boleh dicetuskan bila UI lain (BAG INVENTORY / Space Factory) buka.
## SP: --mod=sp (default)
## MP: --mod=mp --url=ws://127.0.0.1:8899

const KAPAL := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const BEG_SCRIPT := preload("res://scene/level_3/build_system/beg/BegBarang.gd")
const INVENTORI_UI := preload("res://scene/Inventory/PlayerInventory.tscn")
const KILANG := preload("res://scene/level_3/build_system/SpaceFactory/SpaceFactoryActual.tscn")

var MODE := "sp"
var URL := "ws://127.0.0.1:8899"
var lulus: bool = true
var _ket: Dictionary = {}

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mod="):
			MODE = arg.trim_prefix("--mod=")
		elif arg.begins_with("--url="):
			URL = arg.trim_prefix("--url=")
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _item() -> Dictionary:
	return {"id": "item_0009", "nama": "Steel", "ikon_path": "", "scene_path": "", "kuantiti": 1}

func _pemain(pos: Vector2) -> CharacterBody2D:
	var p := CharacterBody2D.new()
	p.name = "PemainUji"
	p.add_to_group("Player")
	p.set_meta("local", true)
	add_child(p)
	p.global_position = pos
	p.process_mode = Node.PROCESS_MODE_DISABLED
	return p

# ==========================================================
# SP
# ==========================================================
func _uji_sp() -> void:
	var pemain := _pemain(Vector2(1000.0, 1020.0))
	var inv_ui: Control = INVENTORI_UI.instantiate()
	add_child(inv_ui)
	await get_tree().process_frame
	var btn_inv := Button.new()
	btn_inv.text = "BAG"
	add_child(btn_inv)

	var kapal: Node2D = KAPAL.instantiate()
	add_child(kapal)
	kapal.global_position = Vector2(1000.0, 1000.0)
	await get_tree().process_frame
	kapal.set_physics_process(false)
	kapal.set_process(false)
	kapal.call("_segarkan_butang")
	await get_tree().process_frame
	var btn_kapal: Button = kapal.get("_butang_board")
	_semak(btn_kapal.visible and not btn_kapal.disabled, "SP1: Board muncul bila tiada UI terbuka")

	# 1) Buka BAG INVENTORY (InventoryUI) -> Board hilang & tidak boleh trigger.
	inv_ui.call("show_inventory")
	await get_tree().process_frame
	kapal.call("_segarkan_butang")
	await get_tree().process_frame
	_semak(inv_ui.visible, "SP2: BAG INVENTORY terbuka")
	_semak(not btn_kapal.visible and btn_kapal.disabled,
		"SP3: BAG INVENTORY buka -> butang Board tersembunyi dan disabled (visible=%s disabled=%s)" % [btn_kapal.visible, btn_kapal.disabled])
	btn_kapal.pressed.emit()
	await get_tree().process_frame
	_semak(not bool(kapal.get("_dipandu")) and not pemain.is_in_group("DalamKapal"),
		"SP4: tekan Board semasa BAG INVENTORY buka tidak menaiki kapal")
	kapal.call("_tekan_badan_kapal", Vector2.ZERO)
	_semak(not bool(kapal.get("_dipandu")), "SP4b: tekan badan kapal semasa UI buka juga diabaikan")
	# Tutup UI -> Board kembali & boleh trigger.
	inv_ui.visible = false
	await get_tree().process_frame
	kapal.call("_segarkan_butang")
	await get_tree().process_frame
	_semak(btn_kapal.visible and not btn_kapal.disabled, "SP5: tutup BAG INVENTORY -> Board kembali muncul")
	btn_kapal.pressed.emit()
	await get_tree().process_frame
	_semak(bool(kapal.get("_dipandu")), "SP6: tekan Board selepas UI ditutup menaiki kapal semula")
	pemain.remove_from_group("DalamKapal")
	kapal.queue_free()
	await get_tree().process_frame

	# 2) UI factory (MenuUI) -> Board (Exit/Board) tersembunyi & tidak trigger; tutup -> boleh.
	pemain.global_position = Vector2(1200.0, 1020.0)
	var kapal2: Node2D = KAPAL.instantiate()
	add_child(kapal2)
	kapal2.global_position = Vector2(1200.0, 1000.0)
	await get_tree().process_frame
	kapal2.set_physics_process(false)
	kapal2.set_process(false)
	await get_tree().process_frame
	kapal2.call("_segarkan_butang")
	await get_tree().process_frame
	var btn2: Button = kapal2.get("_butang_board")
	_semak(btn2.visible, "SP7: Board kapal kedua muncul sebelum UI factory dibuka")
	var kilang: Node2D = KILANG.instantiate()
	add_child(kilang)
	kilang.global_position = Vector2(2000.0, 2000.0)
	await get_tree().process_frame
	kilang.call("_buka_menu")
	await get_tree().process_frame
	kapal2.call("_segarkan_butang")
	await get_tree().process_frame
	_semak(bool(kilang.get("_menu").visible), "SP8: UI Space Factory terbuka")
	_semak(not btn2.visible and btn2.disabled,
		"SP9: UI factory buka -> butang Board tersembunyi dan disabled (visible=%s disabled=%s)" % [btn2.visible, btn2.disabled])
	btn2.pressed.emit()
	await get_tree().process_frame
	_semak(not bool(kapal2.get("_dipandu")), "SP10: tekan Board semasa UI factory buka tidak menaiki kapal")
	kilang.call("_tutup_menu")
	await get_tree().process_frame
	kapal2.call("_segarkan_butang")
	await get_tree().process_frame
	_semak(btn2.visible and not btn2.disabled, "SP11: tutup UI factory -> Board muncul semula")
	btn2.pressed.emit()
	await get_tree().process_frame
	_semak(bool(kapal2.get("_dipandu")), "SP12: tekan Board selepas UI factory ditutup menaiki kapal")
	pemain.remove_from_group("DalamKapal")
	kilang.queue_free()
	kapal2.queue_free()
	await get_tree().process_frame

	# 3) Butang beg: sembunyi bila UI lain buka; butang beg sendiri masih buka panel.
	pemain.global_position = Vector2(1500.0, 1520.0)
	var beg = BEG_SCRIPT.spawn(self, Vector2(1500.0, 1520.0), [_item()])
	await get_tree().process_frame
	await get_tree().process_frame
	var btn_beg: Button = beg.get("_butang")
	var panel_beg: Control = beg.get("_panel")
	_semak(btn_beg.visible and not btn_beg.disabled, "SP13: butang beg muncul bila tiada UI terbuka")
	inv_ui.call("show_inventory")
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(not btn_beg.visible and btn_beg.disabled,
		"SP14: BAG INVENTORY buka -> butang beg tersembunyi dan disabled")
	beg.call("_togol_panel")
	await get_tree().process_frame
	_semak(not panel_beg.visible, "SP15: panel beg tidak boleh dibuka di belakang UI lain")
	inv_ui.visible = false
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(btn_beg.visible and not btn_beg.disabled, "SP16: tutup UI -> butang beg muncul semula")
	btn_beg.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(panel_beg.visible, "SP17: tekan butang beg membuka BAG INVENTORY beg")
	_semak(not btn_beg.visible, "SP18: selepas panel beg terbuka, butang interaksi disembunyikan")
	beg.call("_tutup_panel")
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(btn_beg.visible and not btn_beg.disabled, "SP19: tutup panel beg -> butang beg kembali")
	if is_instance_valid(beg):
		beg.queue_free()
	if is_instance_valid(inv_ui):
		inv_ui.queue_free()
	btn_inv.queue_free()
	pemain.queue_free()

# ==========================================================
# MP
# ==========================================================
var _ws: WebSocketPeer = null
var _simp: Dictionary = {}
var _init := false
var _beg_n := 0
var _inv_n := 0

func _proses_ws() -> void:
	if _ws == null:
		return
	_ws.poll()
	while _ws.get_available_packet_count() > 0:
		var d = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
		if typeof(d) != TYPE_DICTIONARY:
			continue
		var jenis := str(d.get("type", ""))
		if jenis == "ping":
			_ws.send_text(JSON.stringify({"type": "pong"}))
			continue
		if jenis == "beg":
			_beg_n += 1
		elif jenis == "inventori":
			_inv_n += 1
		_simp[jenis] = d
		if jenis == "init":
			_init = true

func _tunggu_ws(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		_proses_ws()
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())

func _cari_beg_klien(id_srv: int) -> Node:
	for b in get_tree().get_nodes_in_group("BegBarang"):
		if is_instance_valid(b) and int(b.get_meta("id_server", 0)) == id_srv:
			return b
	return null

func _cari_kapal_klien(id_srv: int) -> Node:
	for k in get_tree().get_nodes_in_group("Spaceship"):
		if is_instance_valid(k) and int(k.get_meta("id_server", 0)) == id_srv:
			return k
	return null

func _pemain_tempatan() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and bool(p.get_meta("local", false)):
			return p as Node2D
	return null

func _on_init(_d: Dictionary) -> void:
	_ket["init"] = true

func _uji_mp() -> void:
	_ket = {"init": false}
	if not NetworkManager.init_received.is_connected(_on_init):
		NetworkManager.init_received.connect(_on_init)
	NetworkManager.connect_server(URL, "bug0027.b@shootingstar.test", "B")
	var akhir := Time.get_ticks_msec() + 7000
	while Time.get_ticks_msec() < akhir and not bool(_ket["init"]):
		await get_tree().process_frame
	_semak(bool(_ket["init"]), "MP0: klien B bersambung ke server ujian dan terima init")
	if not bool(_ket["init"]):
		return
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	var level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(level)
	await _tunggu(1000)
	var pemain := _pemain_tempatan()
	_semak(pemain != null, "MP1: pemain tempatan klien B wujud")
	if pemain == null:
		return
	pemain.process_mode = Node.PROCESS_MODE_DISABLED
	var tunggu_nod := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < tunggu_nod and (_cari_kapal_klien(1) == null or _cari_beg_klien(7) == null):
		await get_tree().process_frame
	var kapal := _cari_kapal_klien(1)
	var beg := _cari_beg_klien(7)
	_semak(kapal != null and beg != null, "MP2: kapal 1 dan beg 7 dari server wujud dalam klien B")
	if kapal == null or beg == null:
		return
	var btn_kapal: Button = kapal.get("_butang_board")
	var btn_beg: Button = beg.get("_butang")
	var panel_beg: Control = beg.get("_panel")
	if btn_kapal == null or btn_beg == null or panel_beg == null:
		_semak(false, "MP3: butang Board/beg dan panel beg wujud")
		return
	var btn_inv := level.find_child("InventoryButton", true, false) as Button
	var inv_ui := level.find_child("Inventory", true, false) as Control
	_semak(btn_inv != null and inv_ui != null, "MP3: butang BAG dan UI Inventory wujud dalam level")
	if btn_inv == null or inv_ui == null:
		return

	# Pemain dekat kapal (141,200), kapal 25 px; beg 30 px -> Board menang.
	pemain.global_position = Vector2(141.0, 225.0)
	await _tunggu(350)
	_semak(btn_kapal.visible and not btn_kapal.disabled, "MP4: Board muncul bila tiada UI terbuka")

	# 1) Buka BAG INVENTORY (butang bag HUD) -> Board tidak boleh trigger.
	btn_inv.pressed.emit()
	await _tunggu(250)
	_semak(inv_ui.visible, "MP5: butang bag membuka BAG INVENTORY")
	_semak(not btn_kapal.visible and btn_kapal.disabled,
		"MP6: BAG INVENTORY buka -> butang Board tersembunyi dan disabled (visible=%s disabled=%s)" % [btn_kapal.visible, btn_kapal.disabled])
	btn_kapal.pressed.emit()
	await _tunggu(350)
	_semak(not bool(kapal.get("_dipandu")) and not pemain.is_in_group("DalamKapal"),
		"MP7: tekan Board semasa BAG INVENTORY buka tidak menaiki kapal")
	btn_inv.pressed.emit()
	await _tunggu(250)
	_semak(not inv_ui.visible, "MP8: butang bag menutup BAG INVENTORY")
	await _tunggu(200)
	_semak(btn_kapal.visible and not btn_kapal.disabled, "MP9: tutup BAG INVENTORY -> Board muncul semula")

	# 2) Dekat beg: butang beg juga tersembunyi bila UI lain buka.
	pemain.global_position = Vector2(141.0, 255.0)
	await _tunggu(350)
	_semak(btn_beg.visible and not btn_kapal.visible, "MP10: dekat beg -> ikon beg muncul, Board tersembunyi")
	btn_inv.pressed.emit()
	await _tunggu(250)
	_semak(not btn_beg.visible and btn_beg.disabled, "MP11: BAG INVENTORY buka -> butang beg tersembunyi dan disabled")
	beg.call("_togol_panel")
	await _tunggu(200)
	_semak(not panel_beg.visible, "MP12: panel beg tidak boleh dibuka di belakang UI lain")
	btn_inv.pressed.emit()
	await _tunggu(250)
	_semak(btn_beg.visible and not btn_beg.disabled, "MP13: tutup UI -> butang beg muncul semula")
	btn_beg.pressed.emit()
	await _tunggu(250)
	_semak(panel_beg.visible, "MP14: tekan butang beg membuka BAG INVENTORY beg")
	_semak(not btn_beg.visible, "MP15: selepas panel beg terbuka, butang interaksi disembunyikan")
	beg.call("_tutup_panel")
	await _tunggu(350)
	_semak(btn_beg.visible and not btn_beg.disabled, "MP16: tutup panel beg -> butang beg kembali")

	# 3) UI factory dekat kapal -> Board tidak boleh trigger; tutup -> Board boleh trigger.
	pemain.global_position = Vector2(141.0, 225.0)
	await _tunggu(350)
	var kilang: Node = null
	for n in get_tree().get_nodes_in_group("SpaceFactory"):
		if is_instance_valid(n) and bool(n.get_meta("server_spawned", false)):
			kilang = n
			break
	_semak(kilang != null and btn_kapal.visible, "MP17: kilang dari server wujud dan Board kelihatan")
	if kilang == null:
		return
	kilang.call("_buka_menu")
	await _tunggu(250)
	_semak(bool(kilang.get("_menu").visible), "MP18: UI Space Factory terbuka")
	_semak(not btn_kapal.visible and btn_kapal.disabled,
		"MP19: UI factory buka -> butang Board tersembunyi dan disabled (visible=%s disabled=%s)" % [btn_kapal.visible, btn_kapal.disabled])
	btn_kapal.pressed.emit()
	await _tunggu(350)
	_semak(not bool(kapal.get("_dipandu")) and not pemain.is_in_group("DalamKapal"),
		"MP20: tekan Board semasa UI factory buka tidak menaiki kapal")
	kilang.call("_tutup_menu")
	await _tunggu(250)
	_semak(btn_kapal.visible and not btn_kapal.disabled, "MP21: tutup UI factory -> Board muncul semula")
	btn_kapal.pressed.emit()
	var naik := await _tunggu_ws(800, func(): return bool(kapal.get("_dipandu")) or pemain.is_in_group("DalamKapal"))
	await _tunggu(200)
	naik = bool(kapal.get("_dipandu")) or pemain.is_in_group("DalamKapal")
	_semak(naik, "MP22: tekan Board selepas UI ditutup menaiki kapal dalam MP")

func _jalan() -> void:
	if MODE == "mp":
		await _uji_mp()
	else:
		await _uji_sp()
	if MODE == "mp":
		NetworkManager.putuskan()
		if NetworkManager.init_received.is_connected(_on_init):
			NetworkManager.init_received.disconnect(_on_init)
	await get_tree().process_frame
	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
