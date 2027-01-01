extends RefCounted

## Butang Rotate untuk kad maklumat perabot siap + logik putaran.
## Peraturan sama untuk SP dan MP: semak bentuk grid baharu, halangan,
## zon larangan dan keadaan sedang proses sebelum putar.

const JADUAL := preload("res://scene/level_3/build_system/JadualPerabot.gd")

## Hook bentuk sahaja (tiada butang Rotate pada kad perabot siap).
static func pasang_pada_menu(menu: Node) -> void:
	if menu == null or not is_instance_valid(menu):
		return
	var pemilik := _cari_pemilik(menu)
	if pemilik == null:
		return
	JADUAL.sedia_actual(pemilik)

static func _cari_pemilik(menu: Node) -> Node2D:
	var nod: Node = menu
	while nod != null:
		if nod is Node2D and not JADUAL.kunci_actual_daripada_nod(nod).is_empty():
			return nod as Node2D
		nod = nod.get_parent()
	return null

## Putaran selepas perabot siap tidak dibenarkan lagi.
static func cuba_putar(_nod: Node2D) -> bool:
	return false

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
