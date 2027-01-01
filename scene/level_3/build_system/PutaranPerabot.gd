extends RefCounted

## Butang Rotate untuk kad maklumat perabot siap + logik putaran.
## Peraturan sama untuk SP dan MP: semak bentuk grid baharu, halangan,
## zon larangan dan keadaan sedang proses sebelum putar.

const JADUAL := preload("res://scene/level_3/build_system/JadualPerabot.gd")

## Dipanggil daripada TemaPerabot.pasang untuk setiap menu perabot.
static func pasang_pada_menu(menu: Node) -> void:
	if menu == null or not is_instance_valid(menu):
		return
	var pemilik := _cari_pemilik(menu)
	if pemilik == null:
		return
	JADUAL.sedia_actual(pemilik)
	if menu.find_child("ButtonRotate", true, false) != null:
		return
	var rujuk: Button = null
	for nama in ["ButtonTutup", "ButtonDemolish", "ButangTutup", "ButangDemolish"]:
		var calon = menu.find_child(nama, true, false)
		if calon is Button:
			rujuk = calon as Button
			break
	if rujuk == null or not (rujuk.get_parent() is HBoxContainer):
		# Sesetengah menu (contoh Space Factory) bina butang selepas tema
		# dipasang. Cuba sekali lagi pada bingkai seterusnya.
		if menu.is_inside_tree() and not menu.has_meta("_putar_tunggu"):
			menu.set_meta("_putar_tunggu", true)
			menu.get_tree().process_frame.connect(func():
				if is_instance_valid(menu):
					pasang_pada_menu(menu)
			, CONNECT_ONE_SHOT)
		return
	var butang := Button.new()
	butang.name = "ButtonRotate"
	butang.text = "Rotate"
	butang.focus_mode = Control.FOCUS_NONE
	butang.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	butang.custom_minimum_size = Vector2(0.0, rujuk.custom_minimum_size.y if rujuk.custom_minimum_size.y > 0.0 else 24.0)
	butang.pressed.connect(func(): cuba_putar(pemilik))
	rujuk.get_parent().add_child(butang)

static func _cari_pemilik(menu: Node) -> Node2D:
	var nod: Node = menu
	while nod != null:
		if nod is Node2D and not JADUAL.kunci_actual_daripada_nod(nod).is_empty():
			return nod as Node2D
		nod = nod.get_parent()
	return null

static func cuba_putar(nod: Node2D) -> bool:
	if nod == null or not is_instance_valid(nod) or not nod.is_inside_tree():
		return false
	var lama := JADUAL.rotasi_nod(nod)
	var baru := JADUAL.rotasi_normal(lama + 90)
	var semak: Dictionary = JADUAL.semak_putaran(nod, baru)
	if not bool(semak.get("boleh", false)):
		papar_notis(nod, str(semak.get("sebab", "Can't rotate here.")))
		return false
	var pos_baru: Vector2 = semak.get("posisi", nod.global_position)
	if _mp_klien():
		# Klien MP: hantar permintaan; server sahkan dan sebar ke semua klien.
		var nm = nod.get_node_or_null("/root/NetworkManager")
		if nm != null:
			nm.call("send", {"type": "perabot_putar", "x": nod.global_position.x, "y": nod.global_position.y, "rot": baru})
		return true
	nod.global_position = pos_baru
	JADUAL.guna_putaran(nod, baru)
	if nod.has_node("SaveComponent"):
		nod.get_node("SaveComponent").set_meta("kotor", true)
	_punca_dikemas(nod)
	return true

static func _mp_klien() -> bool:
	var pokok := Engine.get_main_loop() as SceneTree
	if pokok == null or pokok.root == null:
		return false
	var nm = pokok.root.get_node_or_null("NetworkManager")
	if nm == null:
		return false
	return bool(nm.get("aktif")) and not bool(nm.get("mod_server"))

static func _punca_dikemas(nod: Node) -> void:
	# Kuasa dan zon navigasi bergantung pada posisi/bentuk perabot.
	var pg = nod.get_node_or_null("/root/PowerGrid")
	if pg != null and pg.has_method("tanda_kotor_semua"):
		pg.call("tanda_kotor_semua", "putar_perabot")
	elif nod.is_inside_tree():
		var grid = nod.get_tree().get_first_node_in_group("BuildGrid")
		if grid != null and grid.has_method("versi_zon_tambah"):
			grid.call("versi_zon_tambah")

## Popup notis English gaya tema perabot. Hilang sendiri selepas 1.8 s.
static func papar_notis(dari: Node, teks: String) -> void:
	if dari == null or not dari.is_inside_tree():
		return
	if dari.has_meta("_notis_putar_aktif") and is_instance_valid(dari.get_meta("_notis_putar_aktif")):
		var lama := dari.get_meta("_notis_putar_aktif") as Node
		# Lepaskan nama nod lama sebelum nod baharu guna nama yang sama.
		lama.name = "NotisPutaranPerabotLama"
		lama.queue_free()
	var lapis := CanvasLayer.new()
	lapis.name = "NotisPutaranPerabot"
	lapis.layer = 180
	dari.add_child(lapis)
	var pusat := CenterContainer.new()
	pusat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pusat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lapis.add_child(pusat)
	var panel := PanelContainer.new()
	panel.name = "Popup"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gaya := StyleBoxFlat.new()
	gaya.bg_color = Color(0.05, 0.095, 0.14, 0.96)
	gaya.border_color = Color(0.36, 0.9, 1.0, 0.7)
	gaya.set_border_width_all(1)
	gaya.set_corner_radius_all(4)
	gaya.set_content_margin_all(8.0)
	panel.add_theme_stylebox_override("panel", gaya)
	pusat.add_child(panel)
	var label := Label.new()
	label.name = "Teks"
	label.text = teks
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color(0.85, 0.97, 1.0, 1.0))
	panel.add_child(label)
	dari.set_meta("_notis_putar_aktif", lapis)
	lapis.set_meta("mesej", teks)
	var pokok := dari.get_tree()
	if pokok != null:
		pokok.create_timer(1.8).timeout.connect(func():
			if is_instance_valid(lapis):
				lapis.queue_free())
