extends Node2D

## Ujian regresi: butang Inventory HUD boleh ditekan (SP + MP), butang HUD lain
## kekal boleh ditekan, dan panel Ship Inventory / Storage / Beg tidak menghalang
## sentuhan selepas ditutup.
## SP: default
## MP: --mod=mp --url=ws://127.0.0.1:8899 (fixture /tmp/hud_mp, layout@shootingstar.test)

const STORAGE_SCENE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const SHIP_SCENE := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const BEG_SCRIPT := preload("res://scene/level_3/build_system/beg/BegBarang.gd")

class DummyKapal extends Node2D:
	var simpanan: Array[Dictionary] = []
	func boleh_simpan(_id: String) -> bool:
		return true
	func bilangan_simpanan(id: String) -> int:
		for e in simpanan:
			if str(e.get("id", "")) == id:
				return int(e.get("kuantiti", 0))
		return 0
	func tambah_simpanan(data: Dictionary, banyak: int = 1) -> int:
		var e: Dictionary = {"id": str(data.get("id", "")), "nama": str(data.get("nama", "")),
			"ikon": data.get("ikon"), "ikon_path": str(data.get("ikon_path", "")),
			"scene_path": str(data.get("scene_path", "")), "kuantiti": 0}
		for x in simpanan:
			if str(x.get("id", "")) == str(e["id"]):
				e = x
				break
		if not simpanan.has(e):
			simpanan.append(e)
		e["kuantiti"] = int(e.get("kuantiti", 0)) + banyak
		return banyak
	func tolak_simpanan(id: String, banyak: int) -> int:
		for e in simpanan:
			if str(e.get("id", "")) == id:
				var ambil: int = mini(int(e.get("kuantiti", 0)), banyak)
				e["kuantiti"] = int(e.get("kuantiti", 0)) - ambil
				return ambil
		return 0

var MODE := "sp"
var URL := "ws://127.0.0.1:8899"
var EMAIL := "layout@shootingstar.test"
var lulus: bool = true
var _init: bool = false
var _level: Node = null
var _inv_btn: Button = null
var _inv_ui: Control = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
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

func _on_init(_d) -> void:
	_init = true

func _tunggu_sehingga(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())

func _pos_klik(ctl: Control) -> Vector2:
	return ctl.get_global_rect().get_center()

func _hover_ctl(pos: Vector2) -> Control:
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	mm.global_position = pos
	Input.parse_input_event(mm)
	await get_tree().process_frame
	return get_viewport().gui_get_hovered_control()

func _klik_ctl(ctl: Control, label: String = "") -> bool:
	if ctl == null or not is_instance_valid(ctl) or not ctl.is_visible_in_tree():
		_semak(false, "%s: kawalan tidak kelihatan" % label)
		return false
	if ctl is BaseButton and (ctl as BaseButton).disabled:
		_semak(false, "%s: kawalan disabled" % label)
		return false
	var pos := _pos_klik(ctl)
	var hover := await _hover_ctl(pos)
	var boleh: bool = hover == ctl or (hover != null and ctl.is_ancestor_of(hover))
	if not boleh:
		_semak(false, "%s: klik di %s dihalang oleh %s" % [label, str(pos),
			str(hover.get_path()) if hover != null else "tiada"])
		return false
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = pos
	mb.global_position = pos
	Input.parse_input_event(mb)
	await get_tree().process_frame
	var mu := InputEventMouseButton.new()
	mu.button_index = MOUSE_BUTTON_LEFT
	mu.pressed = false
	mu.position = pos
	mu.global_position = pos
	Input.parse_input_event(mu)
	await get_tree().process_frame
	await get_tree().process_frame
	return true

func _klik_pos(pos: Vector2) -> void:
	await _hover_ctl(pos)
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = pos
	mb.global_position = pos
	Input.parse_input_event(mb)
	await get_tree().process_frame
	var mu := InputEventMouseButton.new()
	mu.button_index = MOUSE_BUTTON_LEFT
	mu.pressed = false
	mu.position = pos
	mu.global_position = pos
	Input.parse_input_event(mu)
	await get_tree().process_frame
	await get_tree().process_frame

func _boleh_ditekan(ctl: Control, awalan: String) -> void:
	var hover := await _hover_ctl(_pos_klik(ctl))
	_semak(hover == ctl or (hover != null and ctl.is_ancestor_of(hover)),
		"%s: butang tidak dihalang (hover=%s)" % [awalan,
			str(hover.get_path()) if hover != null else "tiada"])

func _tutup_inventori_player(awalan: String) -> void:
	var panel = _inv_ui.get("_panel")
	var close_btn: Button = panel.find_child("CloseButton", true, false) as Button if panel != null else null
	_semak(close_btn != null, "%s: CloseButton inventory wujud" % awalan)
	if close_btn != null:
		await _klik_ctl(close_btn, awalan + " tutup")
	await _tunggu(80)
	_semak(not _inv_ui.visible, "%s: panel inventory player tertutup" % awalan)

## Slot atas ikon Player (tiada sasaran) mesti buka UI Player Inventory mod
## Inventory seperti butang inventori asal, SP dan MP.
func _uji_butang_atas_inventori(level: Node, awalan: String) -> void:
	var hud := level.get_node_or_null("IkonInteraksi")
	if hud != null and hud.has_method("_kemas_kini"):
		hud.call("_kemas_kini")
	await get_tree().process_frame
	var btn_atas: Button = level.find_child("ButangInteraksiPerabot", true, false) as Button
	_semak(btn_atas != null and btn_atas.is_visible_in_tree() and btn_atas.tooltip_text == "Character",
		awalan + ": ikon Player di slot atas kelihatan (Character)")
	if btn_atas == null:
		return
	var klik := await _klik_ctl(btn_atas, awalan + " butang atas")
	await _tunggu(140)
	_semak(klik and _inv_ui.visible and str(_inv_ui.get("_mod")) == "pemain",
		awalan + ": tekan ikon Player slot atas membuka UI Player Inventory (mod Inventory)")
	if _inv_ui.visible:
		await _tutup_inventori_player(awalan + " atas")
	await _tunggu(40)

func _uji_inventori_berulang(awalan: String) -> void:
	for i in 3:
		var tag := "%s%d" % [awalan, i + 1]
		var klik := await _klik_ctl(_inv_btn, tag + " butang beg")
		await _tunggu(120)
		_semak(klik and _inv_ui.visible, tag + ": butang beg membuka panel inventory")
		await _tutup_inventori_player(tag)
		await _boleh_ditekan(_inv_btn, tag + " selepas tutup")

func _butang_hud_lain(level: Node, awalan: String) -> void:
	var build_btn := level.get_node_or_null(
		"CanvasLayer/MarginContainer/VBoxContainer/BuildSystem/HBoxContainer/BuildButton") as Button
	_semak(build_btn != null, awalan + ": butang Build wujud")
	if build_btn != null:
		var bs = level.get_node_or_null(
			"CanvasLayer/MarginContainer/VBoxContainer/BuildSystem")
		var awal: bool = bool(bs.get("menu_terbuka")) if bs != null else false
		await _klik_ctl(build_btn, awalan + " Build")
		await _tunggu(80)
		_semak(bs == null or bool(bs.get("menu_terbuka")) != awal,
			awalan + ": butang Build membuka/tutup menu")
		if bs != null and bool(bs.get("menu_terbuka")):
			await _klik_ctl(build_btn, awalan + " Build tutup")
			await _tunggu(80)
	# Butang rumah BuildGrid (jika ada) dalam VBox HUD yang sama.
	var bg := level.get_node_or_null("BuildGrid")
	if bg != null:
		var rumah = bg.get("_butang_rumah")
		if rumah is Button and (rumah as Button).is_visible_in_tree():
			await _boleh_ditekan(rumah as Button, awalan + " BuildGrid")
			await _klik_ctl(rumah as Button, awalan + " BuildGrid klik")
			await _tunggu(80)
			await _klik_ctl(rumah as Button, awalan + " BuildGrid tutup")
			await _tunggu(80)
	# Butang peta.
	var peta_btn := level.find_child("ButangPeta", true, false) as Button
	_semak(peta_btn != null, awalan + ": butang peta wujud")
	if peta_btn != null:
		await _klik_ctl(peta_btn, awalan + " peta buka")
		await _tunggu(120)
		var peta = level.get("peta")
		_semak(peta != null and bool(peta.call("terbuka")), awalan + ": butang peta membuka peta")
		if peta != null and bool(peta.call("terbuka")):
			var tutup := peta.find_child("ButangTutup", true, false) as Button
			if tutup != null:
				await _klik_ctl(tutup, awalan + " peta tutup")
				await _tunggu(120)
			_semak(not bool(peta.call("terbuka")), awalan + ": butang TUTUP peta menutup peta")
		var canvas := level.get_node_or_null("CanvasLayer") as CanvasLayer
		_semak(canvas != null and canvas.visible, awalan + ": HUD pulih selepas peta ditutup")
		await _boleh_ditekan(_inv_btn, awalan + " beg selepas peta")
	# Butang Weapon Attachment (senjata/dron).
	var senjata := level.find_child("WeaponAttachment", true, false) as Button
	if senjata != null:
		var kira := [0]
		var cb := func(): kira[0] += 1
		senjata.pressed.connect(cb)
		var klik := await _klik_ctl(senjata, awalan + " WeaponAttachment")
		await _tunggu(80)
		_semak(klik and kira[0] == 1, awalan + ": butang Weapon Attachment boleh ditekan")
		senjata.pressed.disconnect(cb)

func _uji_panel_ship_storage_beg(level: Node, pemain: Node2D, awalan: String) -> void:
	# --- Ship Inventory (panel + latar STOP dalam CanvasLayer 200) ---
	var lapis := CanvasLayer.new()
	lapis.name = "LapisUjiShip"
	LapisanPanelUI.guna_lapis(lapis)
	add_child(lapis)
	var latar := ColorRect.new()
	latar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	latar.mouse_filter = Control.MOUSE_FILTER_STOP
	latar.visible = false
	lapis.add_child(latar)
	var kapal := DummyKapal.new()
	add_child(kapal)
	var panel_ship = SHIP_PANEL.new()
	panel_ship.add_to_group("UI_Dunia")
	panel_ship.visible = false
	lapis.add_child(panel_ship)
	panel_ship.sediakan(kapal, "kapal")
	panel_ship.ditutup.connect(func():
		panel_ship.visible = false
		latar.visible = false)
	panel_ship.visible = true
	latar.visible = true
	await _tunggu(120)
	_semak(panel_ship.visible, awalan + ": Ship Inventory terbuka")
	var close_ship: Button = panel_ship.find_child("CloseButton", true, false) as Button
	if close_ship == null:
		close_ship = panel_ship.find_child("ButtonTutup", true, false) as Button
	var klik_ship := await _klik_ctl(close_ship, awalan + " Ship Inventory tutup")
	await _tunggu(100)
	_semak(klik_ship and not panel_ship.visible and not latar.visible,
		awalan + ": Ship Inventory tertutup dan latar tidak menghalang sentuhan")
	await _boleh_ditekan(_inv_btn, awalan + " beg selepas Ship Inventory")
	await _klik_ctl(_inv_btn, awalan + " beg selepas Ship Inventory")
	await _tunggu(100)
	_semak(_inv_ui.visible, awalan + ": beg boleh dibuka selepas Ship Inventory ditutup")
	await _tutup_inventori_player(awalan + " ship")
	panel_ship.queue_free()
	lapis.queue_free()
	kapal.queue_free()
	await _tunggu(40)

	# --- Storage ---
	var storage: Node = STORAGE_SCENE.instantiate()
	level.add_child(storage)
	await _tunggu(150)
	var menu_storage := storage.get_node_or_null("CanvasLayer/MenuUI") as Control
	if menu_storage != null:
		menu_storage.visible = true
		await _tunggu(80)
		var close_st := storage.find_child("ButtonTutup", true, false) as Button
		var klik_st := await _klik_ctl(close_st, awalan + " Storage tutup")
		await _tunggu(100)
		_semak(klik_st and not menu_storage.visible,
			awalan + ": Storage tertutup selepas tekan ButtonTutup")
		await _boleh_ditekan(_inv_btn, awalan + " beg selepas Storage")
		await _klik_ctl(_inv_btn, awalan + " beg selepas Storage")
		await _tunggu(100)
		_semak(_inv_ui.visible, awalan + ": beg boleh dibuka selepas Storage ditutup")
		await _tutup_inventori_player(awalan + " storage")
	else:
		_semak(false, awalan + ": MenuUI storage wujud")
	storage.queue_free()
	await _tunggu(40)

	# --- Beg ---
	var barang := [{"id": "item_0009", "nama": "Steel",
		"ikon": preload("res://scene/Item/0009Steel/Image_steel.png"),
		"ikon_path": "res://scene/Item/0009Steel/Image_steel.png",
		"scene_path": "res://scene/Item/0009Steel/Steel.tscn", "kuantiti": 1}]
	var beg = BEG_SCRIPT.spawn(level, pemain.global_position + Vector2(18.0, 0.0), barang)
	await _tunggu(120)
	if beg != null:
		beg.call("_togol_panel")
		await _tunggu(100)
		var panel_beg: Control = beg.get("_panel")
		var latar_beg: Control = beg.get("_latar")
		_semak(panel_beg != null and panel_beg.visible and latar_beg != null and latar_beg.visible,
			awalan + ": panel Beg terbuka")
		var close_beg: Button = panel_beg.find_child("CloseButton", true, false) as Button
		if close_beg == null:
			close_beg = panel_beg.find_child("ButtonTutup", true, false) as Button
		var klik_beg := await _klik_ctl(close_beg, awalan + " Beg tutup")
		await _tunggu(120)
		_semak(klik_beg and not panel_beg.visible and not latar_beg.visible,
			awalan + ": Beg tertutup dan latar tidak menghalang sentuhan")
		await _boleh_ditekan(_inv_btn, awalan + " beg selepas Beg")
		await _klik_ctl(_inv_btn, awalan + " beg selepas Beg")
		await _tunggu(100)
		_semak(_inv_ui.visible, awalan + ": beg boleh dibuka selepas Beg ditutup")
		await _tutup_inventori_player(awalan + " beg")
		beg.queue_free()
		await _tunggu(40)
	else:
		_semak(false, awalan + ": BegBarang berjaya dijana")

func _uji_hud_ship_sp(level: Node, pemain: Node2D) -> void:
	var kapal: Node = SHIP_SCENE.instantiate()
	level.add_child(kapal)
	kapal.global_position = pemain.global_position + Vector2(16.0, 0.0)
	await _tunggu(250)
	var board: Button = kapal.get("_butang_board")
	var ikon_hud := level.get_node_or_null("IkonInteraksi")
	var board_hud: Button = ikon_hud.get("_butang") as Button if ikon_hud != null else null
	_semak(board_hud != null and board_hud.is_visible_in_tree() and board_hud.tooltip_text == "Board",
		"SP kapal: slot atas HUD jadi butang Board dekat pemain")
	if board == null or board_hud == null or board_hud.tooltip_text != "Board":
		kapal.queue_free()
		return
	var klik_board := await _klik_ctl(board_hud, "SP kapal Board")
	await _tunggu(250)
	_semak(klik_board and bool(kapal.get("_dipandu")), "SP kapal: butang Board menaiki kapal")
	var railgun: Button = kapal.get("_butang_railgun")
	var ship_inv: Button = kapal.get("_butang_inventori")
	if railgun != null and railgun.visible:
		var asal: bool = bool(kapal.get("_railgun_aktif"))
		await _klik_ctl(railgun, "SP kapal senjata")
		await _tunggu(120)
		_semak(bool(kapal.get("_railgun_aktif")) != asal,
			"SP kapal: butang senjata boleh ditekan")
	else:
		_semak(false, "SP kapal: butang senjata kelihatan semasa memandu")
	if ship_inv != null and ship_inv.visible:
		await _klik_ctl(ship_inv, "SP kapal Ship Inventory")
		await _tunggu(120)
		var panel_inv = kapal.get("_panel_inventori")
		_semak(panel_inv != null and panel_inv.visible, "SP kapal: Ship Inventory terbuka")
		if panel_inv != null:
			var tutup: Button = panel_inv.find_child("CloseButton", true, false) as Button
			if tutup == null:
				tutup = panel_inv.find_child("ButtonTutup", true, false) as Button
			await _klik_ctl(tutup, "SP kapal Ship Inventory tutup")
			await _tunggu(120)
			_semak(not panel_inv.visible and not bool(kapal.get("_latar_inventori").visible),
				"SP kapal: Ship Inventory tertutup dan latar hilang")
		_semak(not _inv_btn.is_visible_in_tree(),
			"SP kapal: HUD kanan pemain diganti set kapal semasa memandu")
	else:
		_semak(false, "SP kapal: butang Ship Inventory kelihatan semasa memandu")
	# Keluar kapal melalui butang Board (kini Exit).
	if bool(kapal.get("_dipandu")) and board != null and board.visible:
		await _klik_ctl(board, "SP kapal Exit")
		await _tunggu(200)
	kapal.queue_free()
	await _tunggu(120)
	_semak(_inv_btn.is_visible_in_tree(),
		"SP kapal: HUD kanan pemain kembali selepas jauh dari kapal")
	await _boleh_ditekan(_inv_btn, "SP kapal beg selepas Exit")

func _sedia_level() -> bool:
	get_window().size = Vector2i(280, 480)
	_level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(_level)
	await _tunggu(1400)
	# Tutup tutorial supaya butang HUD kanan tidak dihalang coach mark dalam ujian.
	var tut = _level.get("tutorial")
	if tut != null and tut is Node:
		(tut as Node).queue_free()
		_level.set("tutorial", null)
		await _tunggu(40)
	_inv_btn = _level.find_child("InventoryButton", true, false) as Button
	_inv_ui = _level.get_node_or_null("CanvasLayerInventory/Inventory") as Control
	if _inv_btn == null or _inv_ui == null:
		_semak(false, "Kawalan InventoryButton/Inventory wujud dalam level_3")
		return false
	_semak(_inv_btn.inventory_ui == _inv_ui,
		"0: InventoryButton dipautkan ke Inventory dalam CanvasLayerInventory")
	_semak(_inv_ui.get_parent() is CanvasLayer
		and (_inv_ui.get_parent() as CanvasLayer).layer == LapisanPanelUI.LAPIS_PANEL,
		"0b: Inventory berada dalam CanvasLayer lapisan panel 200")
	return true

func _uji_sp() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	if not await _sedia_level():
		return
	var pemain := _pemain_lokal()
	await _uji_butang_atas_inventori(_level, "SP")
	await _uji_inventori_berulang("SP")
	await _butang_hud_lain(_level, "SP")
	await _uji_panel_ship_storage_beg(_level, pemain, "SP")
	await _uji_hud_ship_sp(_level, pemain)
	await _uji_inventori_berulang("SPakhir")

func _pemain_lokal() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if is_instance_valid(p) and p is Node2D and bool(p.get_meta("local", false)):
			return p as Node2D
	return null

func _uji_mp() -> void:
	NetworkManager.init_received.connect(_on_init)
	NetworkManager.connect_server(URL, EMAIL, "HudInv")
	if not await _tunggu_sehingga(8000, func(): return _init):
		_semak(false, "MP0: klien bersambung ke server ujian 8899")
		return
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	if not await _sedia_level():
		return
	var pemain := _pemain_lokal()
	_semak(pemain != null, "MP: pemain lokal wujud")
	if pemain == null:
		return
	await _uji_butang_atas_inventori(_level, "MP")
	await _uji_inventori_berulang("MP")
	await _butang_hud_lain(_level, "MP")
	await _uji_panel_ship_storage_beg(_level, pemain, "MP")
	await _uji_inventori_berulang("MPakhir")
	NetworkManager.putuskan()

func _jalan() -> void:
	if MODE == "mp":
		await _uji_mp()
	else:
		await _uji_sp()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
