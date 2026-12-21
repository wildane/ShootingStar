extends Node2D

## Ujian panel Ship Inventory (SP & MP):
## - tajuk nama kapal (default "Ship") + ikon rename, tajuk nama pemain
## - rename simpan, kekal selepas panel ditutup dan selepas reconnect MP
## - tab ikon inventori / stat boleh ditekan (mouse & sentuh), highlight aktif
## - tab stat: PNG kapal, HP/Energy, senarai upgrade; panel kekal 264x472
## SP: default
## MP: --mod=mp --url=ws://127.0.0.1:8899 (fixture /tmp/ship_panel_mp,
##     layout@shootingstar.test, kapal id 1 di (1000,1000))

const SHIP_SCENE := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const MINING_SCENE := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const IkonWarna := preload("res://scene/ui/IkonWarna.gd")
const TEKSTUR_KAPAL_KECIL := preload("res://scene/level_3/build_system/Spaceship/spaceship.png")
const TEKSTUR_KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/mining_ship.png")

var MODE := "sp"
var URL := "ws://127.0.0.1:8899"
var EMAIL := "layout@shootingstar.test"
var NAMA_MP := "Tester"
var lulus: bool = true
var _init: bool = false
var _level: Node = null
var _lapis_uji: CanvasLayer = null
var _panel_uji: Control = null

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

func _klik_ctl(ctl: Control, label: String) -> bool:
	if ctl == null or not is_instance_valid(ctl) or not ctl.is_visible_in_tree():
		_semak(false, "%s: kawalan tidak kelihatan" % label)
		return false
	var pos := _pos_klik(ctl)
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
	return true

func _sentuh_ctl(ctl: Control, label: String) -> bool:
	if ctl == null or not is_instance_valid(ctl) or not ctl.is_visible_in_tree():
		_semak(false, "%s: kawalan tidak kelihatan" % label)
		return false
	var pos := _pos_klik(ctl)
	var tekan := InputEventScreenTouch.new()
	tekan.index = 0
	tekan.position = pos
	tekan.pressed = true
	Input.parse_input_event(tekan)
	await get_tree().process_frame
	var lepas := InputEventScreenTouch.new()
	lepas.index = 0
	lepas.position = pos
	lepas.pressed = false
	Input.parse_input_event(lepas)
	await get_tree().process_frame
	await get_tree().process_frame
	return true

func _teks_label(panel: Control, nama: String) -> String:
	var lbl := panel.find_child(nama, true, false) as Label
	return str(lbl.text) if lbl != null else "<tiada>"

func _semak_tajuk(panel: Control, kapal: Node, nama_kapal: String, nama_pemain: String, tag: String) -> void:
	_semak(_teks_label(panel, "LabelSimpanan") == nama_kapal,
		"%s: LabelSimpanan = %s (%s)" % [tag, nama_kapal, _teks_label(panel, "LabelSimpanan")])
	_semak(_teks_label(panel, "LabelBeg") == nama_pemain,
		"%s: LabelBeg = %s (%s)" % [tag, nama_pemain, _teks_label(panel, "LabelBeg")])
	_semak(str(kapal.call("nama_kapal_semasa")) == nama_kapal,
		"%s: nama kapal pada node = %s" % [tag, nama_kapal])

func _semak_tab_aktif(panel: Control, inventori: bool, tag: String) -> void:
	var b_inv := panel.find_child("TabInventori", true, false) as Button
	var b_stat := panel.find_child("TabStat", true, false) as Button
	var p_inv := panel.get("paparan_inventori") as Control
	var p_stat := panel.get("paparan_stat") as Control
	_semak(b_inv != null and b_stat != null, "%s: kedua-dua ikon tab wujud" % tag)
	if b_inv == null or b_stat == null:
		return
	_semak(b_inv.icon != null and b_stat.icon != null,
		"%s: ikon tab guna tekstur sedia ada" % tag)
	_semak(b_inv.button_pressed == inventori and b_stat.button_pressed == not inventori,
		"%s: highlight ikon aktif betul (inv=%s stat=%s)" % [tag, str(b_inv.button_pressed), str(b_stat.button_pressed)])
	var gaya_aktif = b_inv.get_theme_stylebox("normal") if inventori else b_stat.get_theme_stylebox("normal")
	var gaya_tidak = b_stat.get_theme_stylebox("normal") if inventori else b_inv.get_theme_stylebox("normal")
	_semak(gaya_aktif is StyleBoxFlat and gaya_tidak is StyleBoxFlat \
		and (gaya_aktif as StyleBoxFlat).border_width_top == 2 \
		and (gaya_tidak as StyleBoxFlat).border_width_top == 1,
		"%s: gaya highlight aktif berbeza (2px vs 1px)" % tag)
	_semak(p_inv != null and p_stat != null \
		and p_inv.visible == inventori and p_stat.visible == not inventori,
		"%s: paparan betul (inv=%s stat=%s)" % [tag, str(p_inv.visible), str(p_stat.visible)])

func _semak_ikon_tab(panel: Control, kapal: Node, tag: String) -> void:
	var b_inv := panel.find_child("TabInventori", true, false) as Button
	var b_stat := panel.find_child("TabStat", true, false) as Button
	_semak(b_inv != null and b_inv.icon != null \
		and b_inv.icon.resource_path.ends_with("ship_inventory_icon.svg"),
		"%s: ikon TabInventori kekal guna ship_inventory_icon.svg (%s)" \
		% [tag, b_inv.icon.resource_path if b_inv != null and b_inv.icon != null else "tiada"])
	if b_stat == null or b_stat.icon == null:
		_semak(false, "%s: ikon TabStat tiada" % tag)
		return
	var jenis := str(kapal.call("jenis_kapal")) if kapal.has_method("jenis_kapal") else "kapal_kecil"
	if jenis == "kapal_lombong":
		var jangka := IkonWarna.ikon(TEKSTUR_KAPAL_LOMBONG, IkonWarna.BIRU, "kapal_biru")
		var img := b_stat.icon.get_image()
		var img_jangka := jangka.get_image() if jangka != null else null
		var sama: bool = img != null and img_jangka != null \
			and img.get_size() == img_jangka.get_size() \
			and img.get_data() == img_jangka.get_data()
		_semak(sama and b_stat.icon.resource_path != "res://scene/ui/ikon_kapal_biru.png",
			"%s: ikon TabStat Mining Ship ikut PNG mining_ship.png (%s)" % [tag, b_stat.icon.resource_path])
		_semak(b_stat.custom_minimum_size == Vector2(28.0, 28.0) \
			and b_stat.size == Vector2(28.0, 28.0) \
			and int(b_stat.get_theme_constant("icon_max_width")) == 18,
			"%s: saiz butang/ikon TabStat Mining Ship kekal 28x28/18" % tag)
	else:
		var jangka := IkonWarna.ikon(TEKSTUR_KAPAL_KECIL, IkonWarna.BIRU, "kapal_biru")
		_semak(b_stat.icon == jangka \
			and b_stat.icon.resource_path.ends_with("ikon_kapal_biru.png"),
			"%s: ikon TabStat small ship guna ikon_kapal_biru.png (%s)" \
			% [tag, b_stat.icon.resource_path])
		_semak(b_stat.custom_minimum_size == Vector2(28.0, 28.0) \
			and b_stat.size == Vector2(28.0, 28.0) \
			and int(b_stat.get_theme_constant("icon_max_width")) == 18,
			"%s: saiz butang/ikon TabStat small ship kekal 28x28/18" % tag)

func _semak_stat(panel: Control, kapal: Node, tag: String, upgrade_jumlah: int, upgrade_nama: String) -> void:
	var ikon := panel.find_child("IkonKapalStat", true, false) as TextureRect
	var label_hp := panel.find_child("LabelHPKapal", true, false) as Label
	var label_tenaga := panel.find_child("LabelTenagaKapal", true, false) as Label
	var senarai := panel.find_child("SenaraiUpgrade", true, false) as VBoxContainer
	_semak(ikon != null and ikon.texture != null, "%s: PNG kapal di kiri atas wujud" % tag)
	var hp_teks := "%d/%d" % [int(round(float(kapal.get("hp")))), int(round(float(kapal.get("hp_maks"))))]
	var tenaga_teks := "%d/%d" % [int(round(float(kapal.get("tenaga")))), int(round(float(kapal.get("tenaga_maks"))))]
	_semak(label_hp != null and label_hp.text == hp_teks,
		"%s: HP = %s (%s)" % [tag, hp_teks, str(label_hp.text) if label_hp != null else "tiada"])
	_semak(label_tenaga != null and label_tenaga.text == tenaga_teks,
		"%s: Energy = %s (%s)" % [tag, tenaga_teks, str(label_tenaga.text) if label_tenaga != null else "tiada"])
	_semak(senarai != null and senarai.get_child_count() == upgrade_jumlah,
		"%s: senarai upgrade ada %d baris (%d)" % [tag, upgrade_jumlah, senarai.get_child_count() if senarai != null else -1])
	var jumpa: bool = false
	if senarai != null:
		for baris in senarai.get_children():
			var lbl := baris.find_child("NamaUpgrade", true, false) as Label
			if lbl != null and lbl.text == upgrade_nama:
				jumpa = true
				break
	_semak(jumpa, "%s: senarai upgrade mengandungi %s" % [tag, upgrade_nama])
	_semak(panel.size.is_equal_approx(Vector2(264.0, 472.0)),
		"%s: panel kekal 264x472 (%s)" % [tag, str(panel.size)])
	var pr: Rect2 = panel.get_global_rect()
	var b_inv := panel.find_child("TabInventori", true, false) as Control
	var b_stat := panel.find_child("TabStat", true, false) as Control
	var tidak_tindih: bool = ikon != null and label_hp != null and senarai != null \
		and b_inv != null and b_stat != null \
		and not ikon.get_global_rect().intersects(b_inv.get_global_rect()) \
		and not ikon.get_global_rect().intersects(b_stat.get_global_rect()) \
		and pr.encloses(ikon.get_global_rect()) \
		and pr.encloses(label_hp.get_global_rect()) \
		and pr.encloses(label_tenaga.get_global_rect()) \
		and pr.encloses(senarai.get_global_rect())
	_semak(tidak_tindih, "%s: PNG/stat/upgrade dalam panel dan tidak bertindih ikon tab" % tag)

func _buka_panel(kapal: Node) -> Control:
	if _lapis_uji != null and is_instance_valid(_lapis_uji):
		_lapis_uji.queue_free()
		await get_tree().process_frame
	_lapis_uji = CanvasLayer.new()
	_lapis_uji.name = "LapisUjiPanel"
	_lapis_uji.layer = 200
	add_child(_lapis_uji)
	var panel := SHIP_PANEL.new()
	panel.name = "PanelInventori"
	panel.add_to_group("UI_Dunia")
	panel.visible = false
	_lapis_uji.add_child(panel)
	panel.sediakan(kapal, "kapal")
	panel.ditutup.connect(func():
		panel.visible = false)
	panel.visible = true
	_panel_uji = panel
	await _tunggu(120)
	return panel

func _uji_sp() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.nama = ""
	get_window().size = Vector2i(280, 480)
	await _tunggu(60)

	var kapal := SHIP_SCENE.instantiate()
	add_child(kapal)
	await _tunggu(150)
	var panel := await _buka_panel(kapal)
	_semak(panel != null and panel.visible, "SP1: panel Ship Inventory terbuka")
	if panel == null:
		return
	await _semak_tajuk(panel, kapal, "Ship", "Player", "SP2")
	await _semak_ikon_tab(panel, kapal, "SP2b")
	var rename_btn := panel.find_child("ButangRenameKapal", true, false) as Button
	_semak(rename_btn != null and rename_btn.icon != null, "SP3: ikon rename sebelah nama kapal wujud")
	var klik := await _klik_ctl(rename_btn, "SP3 rename")
	await _tunggu(80)
	var input := panel.find_child("InputNamaKapal", true, false) as LineEdit
	var simpan := panel.find_child("ButangSimpanNama", true, false) as Button
	_semak(klik and input != null and input.is_visible_in_tree() and simpan != null,
		"SP4: klik ikon rename buka input nama")
	input.text = "  Komet   Perak  "
	klik = await _klik_ctl(simpan, "SP4 simpan")
	await _tunggu(120)
	_semak(klik and str(kapal.get("nama_kapal")) == "Komet Perak" \
		and _teks_label(panel, "LabelSimpanan") == "Komet Perak",
		"SP5: rename disimpan dan tajuk dikemas kini (%s)" % _teks_label(panel, "LabelSimpanan"))
	_semak(input != null and not input.is_visible_in_tree(), "SP6: input rename ditutup selepas simpan")
	var close_btn := panel.find_child("ButtonTutup", true, false) as Button
	_semak(close_btn != null, "SP7: butang Close wujud")
	await _klik_ctl(close_btn, "SP7 tutup")
	await _tunggu(100)
	_semak(not panel.visible, "SP8: panel ditutup")
	panel.visible = true
	await _tunggu(120)
	_semak(_teks_label(panel, "LabelSimpanan") == "Komet Perak",
		"SP9: nama kapal kekal selepas panel ditutup dan dibuka semula")
	await _semak_tajuk(panel, kapal, "Komet Perak", "Player", "SP9b")
	await _semak_tab_aktif(panel, true, "SP10")
	var b_inv := panel.find_child("TabInventori", true, false) as Button
	var b_stat := panel.find_child("TabStat", true, false) as Button
	_semak(b_inv != null and b_stat != null, "SP11: butang tab wujud")
	await _tunggu(80)
	_semak(b_inv.global_position.x < (panel.get("grid_kapal") as Control).global_position.x \
		and b_stat.global_position.y > b_inv.global_position.y,
		"SP11b: ikon tab berada di kiri grid (inv %.1f < grid %.1f, stat di bawah inv)" \
		% [b_inv.global_position.x, (panel.get("grid_kapal") as Control).global_position.x])
	klik = await _klik_ctl(b_stat, "SP12 tab stat")
	await _tunggu(120)
	_semak(klik, "SP12: tab stat boleh diklik")
	await _semak_tab_aktif(panel, false, "SP13")
	await _semak_stat(panel, kapal, "SP14", 4, "Energy Capacity")
	# Upgrade Small Spaceship Lv: tenaga 2, hp 1.
	kapal.call("naik_level_upgrade", "tenaga")
	kapal.call("naik_level_upgrade", "tenaga")
	kapal.call("naik_level_upgrade", "hp")
	panel.call("segarkan")
	await _tunggu(100)
	var baris_tenaga := panel.find_child("Upgrade_tenaga", true, false)
	var level_tenaga := baris_tenaga.find_child("LevelUpgrade", true, false) as Label if baris_tenaga != null else null
	_semak(level_tenaga != null and level_tenaga.text == "Lv 2/5",
		"SP15: level upgrade dalam tab stat dikemas kini (%s)" % (str(level_tenaga.text) if level_tenaga != null else "tiada"))
	await _semak_stat(panel, kapal, "SP15b", 4, "Energy Capacity")
	klik = await _sentuh_ctl(b_inv, "SP16 sentuh tab inventory")
	await _tunggu(120)
	_semak(klik and str(panel.get("tab_aktif")) == "inventori", "SP16: sentuhan pada ikon inventory tukar balik")
	await _semak_tab_aktif(panel, true, "SP17")
	# Simpanan SP: nama kapal masuk data save dan boleh dipulihkan.
	var data: Dictionary = kapal.call("get_data_simpanan_tambahan")
	_semak(str(data.get("nama_kapal", "")) == "Komet Perak",
		"SP18: nama kapal masuk data simpanan SP (%s)" % str(data.get("nama_kapal", "")))
	var kapal2 := SHIP_SCENE.instantiate()
	add_child(kapal2)
	await _tunggu(100)
	kapal2.call("pakai_data_simpanan_tambahan", data)
	_semak(str(kapal2.get("nama_kapal")) == "Komet Perak",
		"SP19: nama kapal dipulihkan daripada data simpanan (%s)" % str(kapal2.get("nama_kapal")))
	kapal2.queue_free()
	kapal.queue_free()
	await _tunggu(80)

	# Mining Ship: PNG sendiri dan senarai upgrade lombong.
	var lombong := MINING_SCENE.instantiate()
	add_child(lombong)
	await _tunggu(150)
	var panel_l := await _buka_panel(lombong)
	_semak(panel_l != null, "SP20: panel Mining Ship terbuka")
	if panel_l != null:
		await _semak_ikon_tab(panel_l, lombong, "SP20b")
		var b_stat_l := panel_l.find_child("TabStat", true, false) as Button
		await _klik_ctl(b_stat_l, "SP20 tab stat lombong")
		await _tunggu(120)
		await _semak_ikon_tab(panel_l, lombong, "SP20c")
		await _semak_stat(panel_l, lombong, "SP21", 5, "Reinforced Drill")
		var ikon_l := panel_l.find_child("IkonKapalStat", true, false) as TextureRect
		_semak(ikon_l != null and ikon_l.texture != null \
			and ikon_l.texture.resource_path.ends_with("mining_ship.png"),
			"SP22: PNG kapal lombong digunakan dalam tab stat")
	lombong.queue_free()
	await _tunggu(80)

func _cari_kapal_server(id_srv: int) -> Node2D:
	for k in get_tree().get_nodes_in_group("Spaceship"):
		if is_instance_valid(k) and k is Node2D and int(k.get_meta("id_server", 0)) == id_srv:
			return k as Node2D
	return null

func _sambung_mp() -> bool:
	_init = false
	NetworkManager.connect_server(URL, EMAIL, NAMA_MP)
	if not await _tunggu_sehingga(8000, func(): return _init):
		return false
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	_level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(_level)
	await _tunggu(1200)
	var tut = _level.get("tutorial")
	if tut != null and tut is Node:
		(tut as Node).queue_free()
		_level.set("tutorial", null)
		await _tunggu(60)
	return true

func _tutup_mp() -> void:
	if _level != null and is_instance_valid(_level):
		_level.queue_free()
		_level = null
	NetworkManager.putuskan()
	await _tunggu(350)

func _uji_mp() -> void:
	get_window().size = Vector2i(280, 480)
	NetworkManager.init_received.connect(_on_init)
	if not await _sambung_mp():
		_semak(false, "MP1: klien bersambung ke server ujian 8899")
		return
	var kapal := await _tunggu_sehingga(5000, func(): return _cari_kapal_server(1) != null)
	_semak(kapal, "MP2: kapal server id 1 muncul dalam dunia")
	var node_kapal := _cari_kapal_server(1)
	if node_kapal == null:
		await _tutup_mp()
		return
	var panel := await _buka_panel(node_kapal)
	_semak(panel != null and panel.visible, "MP3: panel Ship Inventory terbuka")
	if panel == null:
		await _tutup_mp()
		return
	await _semak_tajuk(panel, node_kapal, "Ship", str(NetworkManager.nama), "MP4")
	await _semak_ikon_tab(panel, node_kapal, "MP4b")
	var rename_btn := panel.find_child("ButangRenameKapal", true, false) as Button
	await _klik_ctl(rename_btn, "MP5 rename")
	await _tunggu(80)
	var input := panel.find_child("InputNamaKapal", true, false) as LineEdit
	var simpan := panel.find_child("ButangSimpanNama", true, false) as Button
	_semak(input != null and input.is_visible_in_tree() and simpan != null,
		"MP5: klik ikon rename buka input nama")
	input.text = "MP Ship"
	await _klik_ctl(simpan, "MP6 simpan")
	var ok := await _tunggu_sehingga(3000, func(): return str(node_kapal.call("nama_kapal_semasa")) == "MP Ship" \
		and _teks_label(panel, "LabelSimpanan") == "MP Ship")
	_semak(ok and _teks_label(panel, "LabelSimpanan") == "MP Ship",
		"MP6: rename server diterima dan tajuk dikemas kini (%s)" % _teks_label(panel, "LabelSimpanan"))
	await _semak_tab_aktif(panel, true, "MP7")
	var b_stat := panel.find_child("TabStat", true, false) as Button
	var b_inv := panel.find_child("TabInventori", true, false) as Button
	await _klik_ctl(b_stat, "MP8 tab stat")
	await _tunggu(120)
	await _semak_tab_aktif(panel, false, "MP9")
	await _semak_stat(panel, node_kapal, "MP10", 4, "Energy Capacity")
	await _klik_ctl(b_inv, "MP11 tab inventory")
	await _tunggu(120)
	await _semak_tab_aktif(panel, true, "MP12")
	var close_btn := panel.find_child("ButtonTutup", true, false) as Button
	await _klik_ctl(close_btn, "MP13 tutup")
	await _tunggu(100)
	panel.visible = true
	await _tunggu(120)
	_semak(_teks_label(panel, "LabelSimpanan") == "MP Ship",
		"MP14: nama kapal kekal selepas panel ditutup dan dibuka semula")
	# Putus dan sambung semula: nama mesti kembali daripada server.
	await _tutup_mp()
	if not await _sambung_mp():
		_semak(false, "MP15: klien reconnect ke server ujian 8899")
		return
	var ok2 := await _tunggu_sehingga(5000, func(): return _cari_kapal_server(1) != null)
	_semak(ok2, "MP15: kapal server id 1 muncul semula selepas reconnect")
	var node2 := _cari_kapal_server(1)
	if node2 == null:
		await _tutup_mp()
		return
	var panel2 := await _buka_panel(node2)
	_semak(panel2 != null and _teks_label(panel2, "LabelSimpanan") == "MP Ship" \
		and str(node2.call("nama_kapal_semasa")) == "MP Ship",
		"MP16: nama kapal kekal selepas reconnect MP (%s)" % (str(node2.call("nama_kapal_semasa")) if node2 != null else "tiada"))
	if panel2 != null:
		await _semak_tajuk(panel2, node2, "MP Ship", str(NetworkManager.nama), "MP17")
	await _tutup_mp()

func _jalan() -> void:
	if MODE == "mp":
		await _uji_mp()
	else:
		await _uji_sp()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
