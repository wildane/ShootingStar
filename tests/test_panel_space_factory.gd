extends Node2D

# Ujian panel Space Factory (kilang kapal):
#   - 3 tab di bahagian atas: Build, Repair dan Upgrade
#   - tab Build papar dua kad (Small Spaceship atas, Mining Ship bawah) dan
#     kad boleh diketuk untuk pilih; butang utama "Craft"
#   - butang utama bertukar "Repair" pada tab Repair dan "Upgrade" pada tab
#     Upgrade; tanpa Mining Ship dalam kilang kad Upgrade tersembunyi
#   - panel 264 x 472 px, kad 68 px tanpa kotak, resipi kekal
#   - tepat satu kapal dalam kilang: kad Repair muncul dengan nama, ikon dan
#     kos repair berkadar dengan HP hilang
#   - tiada kapal atau dua kapal dalam kilang: tiada kad, butang Repair mati
#   - bahan cukup: Repair pulihkan HP penuh dan PNG normal; bahan kurang:
#     Repair tidak berjalan
#   - kapal rosak tiada butang repair pada kapal (hanya kilang boleh baiki)
#   - aliran Craft -> hologram kekal

const KILANG := preload("res://scene/level_3/build_system/SpaceFactory/SpaceFactoryActual.tscn")
const KAPAL_KECIL := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const WARNA_KURANG := Color(1.0, 0.44, 0.44, 1.0)
const WARNA_CUKUP := Color(0.5, 0.95, 0.62, 1.0)

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _semua_butang(nod: Node, hasil: Array[Button]) -> void:
	if nod is Button:
		hasil.append(nod)
	for anak in nod.get_children():
		_semua_butang(anak, hasil)


func _set_bahan(steel: int, silica: int, ice: int) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.senarai_barang = []
	var senarai := [["item_0009", "Steel", steel], ["item_0003", "Raw Silica", silica],
		["item_0002", "Meteorite Ice", ice]]
	for data in senarai:
		if int(data[2]) > 0:
			inv.senarai_barang.append({"id": data[0], "nama": data[1], "kuantiti": int(data[2])})


func _peta_kos(kos: Array) -> Dictionary:
	var peta: Dictionary = {}
	for data in kos:
		peta[str(data["nama"])] = int(data["diperlukan"])
	return peta


func _tekan_tab(kilang: Node, indeks: int) -> void:
	var butang: Array = kilang.get("_butang_tab")
	(butang[indeks] as Button).pressed.emit()


func _klik(kad: PanelContainer) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	kad.gui_input.emit(ev)


func _peta_label(kad: Dictionary) -> Dictionary:
	var peta: Dictionary = {}
	for baris in kad["bahan"]:
		var label: Label = baris["label"]
		peta[str(baris["nama"])] = label.text
	return peta


func _baris_visible(kad: Dictionary, id: String) -> bool:
	for baris in kad["bahan"]:
		if str(baris["id"]) == id:
			return (baris["baris"] as Control).visible
	return false


func _jalan() -> void:
	_set_bahan(0, 0, 0)
	var kilang: Node2D = KILANG.instantiate()
	add_child(kilang)
	await get_tree().process_frame
	await get_tree().physics_frame
	kilang.call("_buka_menu")
	await get_tree().process_frame
	await get_tree().process_frame

	var menu: PanelContainer = kilang.get("_menu")
	var susun: VBoxContainer = menu.get_child(0) as VBoxContainer
	var kad_senarai: Array = kilang.get("_kad_senarai")
	var kad0: Dictionary = kad_senarai[0]
	var kad1: Dictionary = kad_senarai[1]
	var kad_repair: Dictionary = kilang.get("_kad_repair")
	var kad_upgrade: Dictionary = kilang.get("_kad_upgrade")
	var panel0: PanelContainer = kad0["panel"]
	var panel1: PanelContainer = kad1["panel"]
	var panel_r: PanelContainer = kad_repair["panel"]
	var panel_u: PanelContainer = kad_upgrade["panel"]
	var butang_utama: Button = kilang.get("_butang_craft")
	var tab: Array = kilang.get("_butang_tab")

	# 1) Panel, tab dan saiz kad.
	_semak(menu.size.is_equal_approx(Vector2(264.0, 472.0)),
		"p1: panel 264 x 472 px (saiz %.1f x %.1f)" % [menu.size.x, menu.size.y])
	_semak(tab.size() == 3, "t1: ada 3 tab (%d)" % tab.size())
	_semak((tab[0] as Button).text == "Build" and (tab[1] as Button).text == "Repair" \
		and (tab[2] as Button).text == "Upgrade",
		"t2: teks tab tepat Build, Repair, Upgrade (%s, %s, %s)"
		% [(tab[0] as Button).text, (tab[1] as Button).text, (tab[2] as Button).text])
	_semak(panel0.visible and panel1.visible and not panel_r.visible and not panel_u.visible,
		"t3: tab Build tunjuk dua kad kapal, kad Repair dan Upgrade tersembunyi")
	var r0: Rect2 = panel0.get_global_rect()
	var r1: Rect2 = panel1.get_global_rect()
	_semak(r0.end.y <= r1.position.y + 0.01 and panel0.get_index() < panel1.get_index(),
		"t3b: kad Small di atas kad Mining (bawah %.1f, atas %.1f)" % [r0.end.y, r1.position.y])
	_semak(butang_utama.text == "Craft", "t4: butang utama Craft pada tab Build (%s)" % butang_utama.text)
	_semak((kad0["nama"] as Label).text == "Small Spaceship" \
		and (kad1["nama"] as Label).text == "Mining Ship",
		"t4b: kad pertama Small Spaceship, kad kedua Mining Ship")
	# Kad boleh diketuk untuk pilih.
	_semak(kilang.get("_indeks_bp") == 0, "t4c: kad Small dipilih secara lalai")
	_klik(panel1)
	await get_tree().process_frame
	_semak(kilang.get("_indeks_bp") == 1, "t4d: ketuk kad Mining memilih Mining Ship")
	var nama0: Label = kad0["nama"]
	var nama1: Label = kad1["nama"]
	_semak(nama1.get_theme_color("font_color").a > nama0.get_theme_color("font_color").a,
		"t4e: kad Mining dipilih ditanda lebih terang")
	_klik(panel0)
	await get_tree().process_frame
	_semak(kilang.get("_indeks_bp") == 0, "t4f: ketuk kad Small memilih Small Spaceship")
	_tekan_tab(kilang, 1)
	await get_tree().process_frame
	_semak(not panel0.visible and not panel1.visible, "t7: tab Repair menyembunyikan kad Build")
	_semak(butang_utama.text == "Repair", "t8: butang bertukar Repair pada tab Repair (%s)" % butang_utama.text)
	_semak(not panel_r.visible and butang_utama.disabled,
		"t9: tiada kapal dalam kilang -> tiada kad Repair, butang Repair mati")
	_tekan_tab(kilang, 2)
	await get_tree().process_frame
	_semak(not panel0.visible and not panel1.visible and not panel_r.visible and not panel_u.visible,
		"t9b: tab Upgrade tanpa Mining Ship -> tiada kad")
	_semak(butang_utama.text == "Upgrade" and butang_utama.disabled,
		"t9c: butang Upgrade menunggu Mining Ship dalam kilang")
	_tekan_tab(kilang, 0)
	await get_tree().process_frame
	_semak(butang_utama.text == "Craft" and panel0.visible and panel1.visible,
		"t10: kembali tab Build -> dua kad dan butang Craft semula")

	# 2) Gaya kad tanpa kotak, tinggi 68 px (kad kapal dan kad Repair).
	for i in 2:
		var panel: PanelContainer = kad_senarai[i]["panel"]
		var gaya := panel.get_theme_stylebox("panel") as StyleBoxFlat
		var tanpa_kotak: bool = gaya != null and not gaya.draw_center \
			and gaya.bg_color.a <= 0.001 and gaya.border_width_left == 0 \
			and gaya.border_width_right == 0 and gaya.border_width_top == 0 \
			and gaya.border_width_bottom == 0
		_semak(tanpa_kotak and absf(panel.size.y - 68.0) <= 0.01,
			"k%d: kad kapal %d tanpa kotak dan 68 px tingginya (%.1f)" % [i, i, panel.size.y])
	var gaya_r := panel_r.get_theme_stylebox("panel") as StyleBoxFlat
	_semak(gaya_r != null and not gaya_r.draw_center and gaya_r.bg_color.a <= 0.001 \
		and gaya_r.border_width_left == 0 and gaya_r.border_width_right == 0 \
		and gaya_r.border_width_top == 0 and gaya_r.border_width_bottom == 0 \
		and absf(panel_r.size.y - 68.0) <= 0.01,
		"k2: kad Repair tanpa kotak dan 68 px tingginya (%.1f)" % panel_r.size.y)
	var gaya_u := panel_u.get_theme_stylebox("panel") as StyleBoxFlat
	_semak(gaya_u != null and not gaya_u.draw_center and gaya_u.bg_color.a <= 0.001 \
		and gaya_u.border_width_left == 0 and gaya_u.border_width_right == 0 \
		and gaya_u.border_width_top == 0 and gaya_u.border_width_bottom == 0 \
		and absf(panel_u.size.y - 68.0) <= 0.01,
		"k3: kad Upgrade tanpa kotak dan 68 px tingginya (%.1f)" % panel_u.size.y)

	# 3) Resipi dan aliran Craft kekal.
	var bp: Array = kilang.get("BLUEPRINT")
	_semak(_peta_kos(bp[0]["kos"]) == {"Steel": 25, "Raw Silica": 10},
		"r1: resipi Small Spaceship kekal 25 Steel + 10 Raw Silica")
	_semak(_peta_kos(bp[1]["kos"]) == {"Steel": 20, "Raw Silica": 12, "Meteorite Ice": 4},
		"r2: resipi Mining Ship kekal 20 Steel + 12 Raw Silica + 4 Meteorite Ice")
	_semak(absf(float(kilang.get("MASA_BINA")) - 3.0) <= 0.001, "r3: masa bina kekal 3 saat")

	# 4) Satu kapal rosak dalam kilang: dikesan, kad + kos repair betul.
	var kapal: Node2D = KAPAL_KECIL.instantiate()
	add_child(kapal)
	kapal.global_position = kilang.global_position
	await get_tree().process_frame
	kapal.call("take_damage", 50.0)
	await get_tree().process_frame
	_semak(float(kapal.get("hp")) <= 0.0 and bool(kapal.get("_rosak")),
		"a1: kapal ujian rosak HP 0")
	var sprite: Sprite2D = kapal.get("_sprite")
	_semak(sprite.texture.resource_path.contains("rosak"),
		"a2: PNG kapal bertukar rosak sebelum repair (%s)" % sprite.texture.resource_path)
	var butang_board: Button = kapal.get("_butang_board")
	kapal.call("_segarkan_butang")
	_semak(not butang_board.visible and butang_board.disabled,
		"a3: kapal rosak tiada butang repair pada kapal (hanya kilang boleh baiki)")
	kapal.call("_togol_board")
	await get_tree().process_frame
	_semak(bool(kapal.get("_rosak")) and float(kapal.get("hp")) <= 0.0,
		"a4: _togol_board pada kapal rosak tidak membaiki kapal")

	_tekan_tab(kilang, 1)
	await get_tree().process_frame
	await get_tree().physics_frame
	_semak(kilang.get("_kapal_repair") == kapal, "d1: satu kapal dalam kilang dikesan")
	_semak(panel_r.visible, "d2: kad Repair kelihatan")
	_semak((kad_repair["nama"] as Label).text == "Small Spaceship",
		"d3: nama kapal pada kad Repair (%s)" % (kad_repair["nama"] as Label).text)
	_semak((kad_repair["ikon"] as TextureRect).texture.resource_path.contains("spaceship.png"),
		"d4: ikon kad Repair guna PNG kapal")
	var kos: Dictionary = _peta_kos(kilang.call("_kos_repair_kapal", kapal))
	_semak(int(kos.get("Steel", 0)) == 25 and int(kos.get("Raw Silica", 0)) == 10 \
		and kos.size() == 2,
		"d5: kos repair HP 0/50 = 25 Steel + 10 Raw Silica (%s)" % str(kos))
	var label_map: Dictionary = _peta_label(kad_repair)
	_semak(label_map.get("Steel", "") == "Steel 0/25" \
		and label_map.get("Raw Silica", "") == "Raw Silica 0/10",
		"d6: kad Repair tunjuk kiraan bahan (%s, %s)" % [label_map.get("Steel", ""), label_map.get("Raw Silica", "")])
	_semak(not _baris_visible(kad_repair, "item_0002"),
		"d7: bahan tidak perlu (Meteorite Ice) disembunyikan")
	var status_r: Label = kad_repair["status"]
	_semak(status_r.text == "Not enough materials" \
		and status_r.get_theme_color("font_color").is_equal_approx(WARNA_KURANG),
		"d8: status kurang bahan merah (%s)" % status_r.text)
	_semak(butang_utama.text == "Repair" and butang_utama.disabled,
		"d9: butang Repair mati bila bahan tak cukup")

	# 5) Bahan tak cukup: Repair tidak berjalan.
	_set_bahan(24, 10, 0)
	kilang.call("_segarkan_menu")
	await get_tree().process_frame
	_semak(butang_utama.disabled, "b1: 24 Steel belum cukup, butang Repair masih mati")
	butang_utama.pressed.emit()
	await get_tree().process_frame
	_semak(bool(kapal.get("_rosak")) and float(kapal.get("hp")) <= 0.0,
		"b2: bahan tak cukup tidak memulihkan kapal")
	var inv := get_node("/root/InventoryManager")
	_semak(inv.bilangan_item("item_0009") == 24 and inv.bilangan_item("item_0003") == 10,
		"b3: bahan tidak ditolak bila repair gagal")

	# 6) Bahan cukup: Repair pulihkan HP penuh dan PNG normal.
	_set_bahan(25, 10, 0)
	kilang.call("_segarkan_menu")
	await get_tree().process_frame
	_semak(not butang_utama.disabled and status_r.text == "Ready" \
		and status_r.get_theme_color("font_color").is_equal_approx(WARNA_CUKUP),
		"b4: bahan cukup -> status hijau Ready dan butang Repair aktif (%s)" % status_r.text)
	butang_utama.pressed.emit()
	await get_tree().process_frame
	_semak(absf(float(kapal.get("hp")) - float(kapal.get("hp_maks"))) <= 0.001 \
		and not bool(kapal.get("_rosak")),
		"b5: Repair pulihkan HP penuh dan kapal tidak rosak (%.1f)" % float(kapal.get("hp")))
	_semak(not sprite.texture.resource_path.contains("rosak") \
		and sprite.texture == kapal.call("_tekstur_kapal"),
		"b6: PNG kapal kembali normal (%s)" % sprite.texture.resource_path)
	_semak(inv.bilangan_item("item_0009") == 0 and inv.bilangan_item("item_0003") == 0,
		"b7: bahan repair ditolak (Steel 0, Raw Silica 0)")
	_semak(butang_utama.disabled and status_r.text == "No repair needed",
		"b8: selepas repair kapal penuh, butang Repair mati (%s)" % status_r.text)
	# Kos berkadar dengan HP hilang: separuh HP -> separuh kos.
	kapal.set("hp", 25.0)
	await get_tree().process_frame
	var kos_separuh: Dictionary = _peta_kos(kilang.call("_kos_repair_kapal", kapal))
	_semak(int(kos_separuh.get("Steel", 0)) == 13 and int(kos_separuh.get("Raw Silica", 0)) == 5,
		"b9: kos repair HP 25/50 = 13 Steel + 5 Raw Silica (%s)" % str(kos_separuh))
	kapal.set("hp", float(kapal.get("hp_maks")))
	await get_tree().process_frame

	# 7) Dua kapal dalam kilang: tidak dikesan, tiada kad.
	var kapal2: Node2D = KAPAL_KECIL.instantiate()
	add_child(kapal2)
	kapal2.global_position = kilang.global_position + Vector2(12.0, 0.0)
	await get_tree().process_frame
	await get_tree().physics_frame
	_semak(kilang.get("_kapal_repair") == null and not panel_r.visible \
		and butang_utama.disabled,
		"d10: dua kapal dalam kilang -> tiada kapal dikesan, tiada kad Repair")
	kapal2.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	_semak(kilang.get("_kapal_repair") == kapal and panel_r.visible,
		"d11: satu kapal semula -> dikesan dan kad Repair kembali")
	kapal.global_position = kilang.global_position + Vector2(300.0, 0.0)
	await get_tree().process_frame
	await get_tree().physics_frame
	_semak(kilang.get("_kapal_repair") == null and not panel_r.visible \
		and butang_utama.disabled,
		"d12: kapal keluar kilang -> tiada kapal dikesan, tiada kad Repair")

	# 8) Mining Ship rosak: kad Repair ikut kapal itu dan kos tiga bahan.
	var lombong: Node2D = KAPAL_LOMBONG.instantiate()
	add_child(lombong)
	lombong.global_position = kilang.global_position
	await get_tree().process_frame
	lombong.call("take_damage", 50.0)
	await get_tree().process_frame
	await get_tree().physics_frame
	_semak(kilang.get("_kapal_repair") == lombong and panel_r.visible,
		"m1: Mining Ship rosak dalam kilang dikesan")
	_semak((kad_repair["nama"] as Label).text == "Mining Ship",
		"m2: nama kad Repair Mining Ship (%s)" % (kad_repair["nama"] as Label).text)
	_semak((kad_repair["ikon"] as TextureRect).texture.resource_path.contains("mining_ship.png"),
		"m3: ikon kad Repair guna PNG Mining Ship")
	label_map = _peta_label(kad_repair)
	_semak(label_map.get("Steel", "") == "Steel 0/20" \
		and label_map.get("Raw Silica", "") == "Raw Silica 0/12" \
		and label_map.get("Meteorite Ice", "") == "Meteorite Ice 0/4",
		"m4: kos Mining Ship 20 Steel, 12 Raw Silica, 4 Meteorite Ice (%s)" % str(label_map))
	_semak(_baris_visible(kad_repair, "item_0002"),
		"m5: baris Meteorite Ice kelihatan untuk Mining Ship")
	lombong.global_position = kilang.global_position + Vector2(300.0, 0.0)
	await get_tree().process_frame

	# 9) Aliran Craft -> hologram kekal (tab Build, pilih Mining, bahan cukup).
	_tekan_tab(kilang, 0)
	await get_tree().process_frame
	_klik(panel1)
	await get_tree().process_frame
	_semak(butang_utama.text == "Craft" and kilang.get("_indeks_bp") == 1,
		"r4: tab Build -> butang Craft semula dan Mining Ship dipilih")
	_set_bahan(20, 12, 4)
	kilang.call("_segarkan_menu")
	await get_tree().process_frame
	_semak(not butang_utama.disabled, "r5: Craft aktif untuk Mining Ship dengan bahan cukup")
	butang_utama.pressed.emit()
	await get_tree().process_frame
	_semak(bool(kilang.get("_hologram_aktif")) and int(kilang.get("_bp_hologram")) == 1,
		"r6: Craft memunculkan hologram Mining Ship")
	var hologram: Sprite2D = kilang.get("_hologram")
	_semak(hologram != null and hologram.visible, "r7: hologram kelihatan")
	_semak(inv.bilangan_item("item_0009") == 0 and inv.bilangan_item("item_0003") == 0 \
		and inv.bilangan_item("item_0002") == 0,
		"r8: bahan ditolak pada langkah Craft")

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
