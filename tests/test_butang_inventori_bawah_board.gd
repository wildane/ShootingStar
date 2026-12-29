extends Node2D

## Ujian headless: butang Ship Inventory terus di bawah Board untuk kapal
## sihat berdekatan, di SP dan MP, tanpa menaiki kapal.
## SP: --mod=sp (default)
## MP: --mod=mp --url=ws://127.0.0.1:8899 (fixture kapal 1 di 141,200)

const SHIP_SCENE := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")

var MODE := "sp"
var URL := "ws://127.0.0.1:8899"
var lulus: bool = true
var _init := false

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

func _butang_sah(kapal: Node2D, label: String) -> void:
	var board: Button = kapal.get("_butang_board")
	var inv: Button = kapal.get("_butang_inventori")
	_semak(board != null and inv != null, label + ": butang Board dan Ship Inventory wujud")
	if board == null or inv == null:
		return
	_semak(board.visible and inv.visible,
		label + ": Board dan Ship Inventory kedua-duanya kelihatan (board=%s inv=%s)" % [board.visible, inv.visible])
	var br := board.get_global_rect()
	var ir := inv.get_global_rect()
	_semak(absf(ir.position.x - br.position.x) <= 0.5 and ir.position.y > br.position.y \
		and absf(ir.position.y - (br.end.y - 8.0)) <= 0.6,
		label + ": Ship Inventory rapat di bawah Board, pitch 38 px macam HUD pemain (board y=%.1f..%.1f inv y=%.1f..%.1f)" % [br.position.y, br.end.y, ir.position.y, ir.end.y])
	_semak(inv.tooltip_text == "Ship Inventory" and inv.icon != null \
		and inv.custom_minimum_size == Vector2(46.0, 46.0),
		label + ": ikon dan gaya Ship Inventory sedia ada dikekalkan")
	var gaya = inv.get_theme_stylebox("normal")
	var jidar := 0.0
	if gaya is StyleBoxFlat:
		jidar = (gaya as StyleBoxFlat).content_margin_left
	_semak(jidar >= 10.0, label + ": jidar ikon Ship Inventory sedia ada (%.1f)" % jidar)

func _semak_buka_tanpa_naik(kapal: Node2D, pemain: Node2D, label: String) -> void:
	var inv: Button = kapal.get("_butang_inventori")
	inv.pressed.emit()
	await get_tree().process_frame
	var panel = kapal.get("_panel_inventori")
	_semak(panel != null and panel.visible, label + ": tekan Ship Inventory membuka panel")
	_semak(not bool(kapal.get("_dipandu")) and not bool(kapal.call("dipandu")) \
		and not pemain.is_in_group("DalamKapal"),
		label + ": pemain tidak menaiki kapal dan kapal tidak dipandu")
	kapal.call("_segarkan_butang")
	await get_tree().process_frame
	_semak(panel != null and panel.visible, label + ": panel kekal terbuka selepas segarkan butang")
	if panel != null and is_instance_valid(panel):
		panel.call("_on_tutup")
	await get_tree().process_frame

func _uji_sp() -> void:
	var pemain := CharacterBody2D.new()
	pemain.name = "PemainUji"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	add_child(pemain)
	pemain.global_position = Vector2(500.0, 530.0)
	var kapal: Node2D = SHIP_SCENE.instantiate()
	add_child(kapal)
	kapal.global_position = Vector2(500.0, 500.0)
	await get_tree().process_frame
	kapal.set_physics_process(false)
	kapal.set_process(false)
	await get_tree().process_frame

	kapal.call("_segarkan_butang")
	await get_tree().process_frame
	_butang_sah(kapal, "SP1")
	_semak(not bool(kapal.get("_dipandu")) and not pemain.is_in_group("DalamKapal"),
		"SP1b: pemain berdekatan belum menaiki kapal")
	await _semak_buka_tanpa_naik(kapal, pemain, "SP2")
	kapal.call("_segarkan_butang")
	await get_tree().process_frame
	var board: Button = kapal.get("_butang_board")
	var inv: Button = kapal.get("_butang_inventori")
	_semak(board.visible and inv.visible, "SP3: selepas tutup panel, Board dan Ship Inventory muncul semula")

	# Jarak sama macam Board: 55 px masih muncul, 57 px hilang.
	pemain.global_position = Vector2(500.0, 555.0)
	kapal.call("_segarkan_butang")
	await get_tree().process_frame
	_semak(board.visible and inv.visible, "SP4: jarak 55 px -> Board dan Ship Inventory muncul")
	pemain.global_position = Vector2(500.0, 557.0)
	kapal.call("_segarkan_butang")
	await _tunggu(250)
	_semak(not board.visible and not inv.visible, "SP5: jarak 57 px -> Board dan Ship Inventory hilang")

	# Dalam kapal lain: kedua-dua butang disembunyikan sama macam Board.
	pemain.global_position = Vector2(500.0, 530.0)
	pemain.add_to_group("DalamKapal")
	kapal.call("_segarkan_butang")
	await _tunggu(250)
	_semak(not board.visible and not inv.visible, "SP6: dalam kapal lain -> kedua-dua butang hilang")
	pemain.remove_from_group("DalamKapal")
	kapal.call("_segarkan_butang")
	await get_tree().process_frame
	_semak(board.visible and inv.visible, "SP7: keluar kapal lain -> kedua-dua butang muncul semula")

func _pemain_tempatan() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and bool(p.get_meta("local", false)):
			return p as Node2D
	return null

func _kapal_server_id(id: int) -> Node2D:
	for k in get_tree().get_nodes_in_group("Spaceship"):
		if k is Node2D and is_instance_valid(k) and int(k.get_meta("id_server", 0)) == id:
			return k as Node2D
	return null

func _on_init(_d: Dictionary) -> void:
	_init = true

func _simpanan_qty(kapal: Node2D, id_item: String) -> int:
	var simpanan = kapal.get("simpanan")
	if typeof(simpanan) != TYPE_ARRAY:
		return 0
	for e in simpanan:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			return int(e.get("kuantiti", 0))
	return 0

func _uji_mp() -> void:
	_init = false
	if not NetworkManager.init_received.is_connected(_on_init):
		NetworkManager.init_received.connect(_on_init)
	NetworkManager.connect_server(URL, "inventori.board@shootingstar.test", "B")
	var akhir := Time.get_ticks_msec() + 7000
	while Time.get_ticks_msec() < akhir and not _init:
		await get_tree().process_frame
	_semak(_init, "MP0: klien bersambung ke server ujian dan terima init")
	if not _init:
		return
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	var level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(level)
	await _tunggu(1000)
	var pemain := _pemain_tempatan()
	_semak(pemain != null, "MP1: pemain tempatan wujud")
	if pemain == null:
		return
	var tunggu_nod := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < tunggu_nod and _kapal_server_id(1) == null:
		await get_tree().process_frame
	var kapal := _kapal_server_id(1)
	_semak(kapal != null, "MP2: kapal 1 dari server wujud dalam klien")
	if kapal == null:
		return
	# Fixture: kapal 1 di (141,200). Letak pemain 30 px di atas kapal
	# (jauh daripada KitchenNeutral di 142,229) supaya kapal sasaran terdekat.
	pemain.global_position = Vector2(141.0, 170.0)
	await _tunggu(400)
	kapal.call("_segarkan_butang")
	var ikon_hud: Node = level.get_node_or_null("IkonInteraksi")
	var board_hud: Button = ikon_hud.get("_butang") as Button if ikon_hud != null else null
	var inv_hud: Button = ikon_hud.get("_butang_inventori") as Button if ikon_hud != null else null
	await get_tree().process_frame
	_semak(board_hud != null and inv_hud != null and board_hud.is_visible_in_tree()
			and board_hud.tooltip_text == "Board"
			and inv_hud.is_visible_in_tree() and inv_hud.tooltip_text == "Ship Inventory",
		"MP3: dekat kapal -> slot atas HUD Board, slot kedua Ship Inventory")
	if board_hud == null or inv_hud == null:
		return
	var br_hud := board_hud.get_global_rect()
	var ir_hud := inv_hud.get_global_rect()
	_semak(absf(ir_hud.get_center().x - br_hud.get_center().x) <= 0.5
			and absf(ir_hud.size.x - 38.0) <= 0.5 and absf(ir_hud.size.y - 38.0) <= 0.5
			and absf(ir_hud.position.y - (br_hud.position.y + 46.0 - 8.0)) <= 0.5,
		"MP3b: Ship Inventory (38x38) terus di bawah Board, pusat sejajar (%s, %s)" % [str(br_hud), str(ir_hud)])
	var board_ship: Button = kapal.get("_butang_board")
	var kolum_ship: CanvasItem = kapal.get("_kolum_sisi") as CanvasItem
	_semak(board_ship != null and not board_ship.visible
			and kolum_ship != null and not kolum_ship.is_visible_in_tree(),
		"MP3c: set kapal banyak tersembunyi semasa berjalan dekat kapal")

	# Tekan Ship Inventory pada HUD: panel terbuka, pemain tidak menaiki kapal.
	inv_hud.pressed.emit()
	await get_tree().process_frame
	var panel = kapal.get("_panel_inventori")
	_semak(panel != null and panel.visible, "MP4: tekan Ship Inventory membuka panel")
	_semak(not bool(kapal.get("_dipandu")) and not bool(kapal.call("dipandu")) \
		and not pemain.is_in_group("DalamKapal"),
		"MP4: pemain tidak menaiki kapal dan kapal tidak dipandu")
	kapal.call("_segarkan_butang")
	await get_tree().process_frame
	_semak(panel != null and panel.visible, "MP4: panel kekal terbuka selepas segarkan butang")

	# Panel kapal berdekatan boleh ambil barang di MP (server benarkan jarak sama).
	var entri: Dictionary = {}
	var simpanan = kapal.get("simpanan")
	for e in (simpanan if typeof(simpanan) == TYPE_ARRAY else []):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == "item_0009":
			entri = e
			break
	if panel != null and panel.visible and not entri.is_empty():
		panel.call("_pindah_satu", entri, true)
		var tunggu_qty := Time.get_ticks_msec() + 2500
		while Time.get_ticks_msec() < tunggu_qty and _simpanan_qty(kapal, "item_0009") != 1:
			await get_tree().process_frame
	_semak(_simpanan_qty(kapal, "item_0009") == 1,
		"MP5: ambil 1 Steel dari kapal berdekatan diterima server (qty %d)" % _simpanan_qty(kapal, "item_0009"))
	if panel != null and is_instance_valid(panel):
		panel.call("_on_tutup")
	await get_tree().process_frame

	# Jarak sama macam Board di MP: 55 px masih Board, 57 px kembali Character.
	pemain.global_position = Vector2(141.0, 145.0) # 55 px di atas kapal
	await get_tree().process_frame
	kapal.call("_segarkan_butang")
	if ikon_hud.has_method("_kemas_kini"):
		ikon_hud.call("_kemas_kini")
	await get_tree().process_frame
	_semak(board_hud.visible and board_hud.tooltip_text == "Board"
			and inv_hud.visible and inv_hud.tooltip_text == "Ship Inventory",
		"MP6: jarak 55 px -> slot atas Board, slot kedua Ship Inventory")
	pemain.global_position = Vector2(141.0, 143.0) # 57 px di atas kapal
	await get_tree().process_frame
	kapal.call("_segarkan_butang")
	if ikon_hud.has_method("_kemas_kini"):
		ikon_hud.call("_kemas_kini")
	await get_tree().process_frame
	_semak(board_hud.tooltip_text == "Character" and inv_hud.tooltip_text == "Equipment",
		"MP7: jarak 57 px -> slot atas Character, slot kedua Equipment")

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
