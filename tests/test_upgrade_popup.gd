extends Node2D

# Ujian popup penerangan upgrade Reinforced Drill:
#   p1 : popup bermula tersembunyi; kad Upgrade boleh ditekan
#   p2 : tekan kad Upgrade -> popup keluar dengan tajuk, ikon dan teks
#   p3 : popup muat skrin 280 x 480; ikon di kiri tidak bertindih teks
#   p4 : tekan Close -> popup tutup, panel Space Factory masih terbuka
#   p5 : tab Build/Repair tidak terjejas selepas popup ditutup
#   p6 : popup ada latar belakang PEJAL (opaque, warna panel game) tanpa border
#        atau kotak (bukan PanelContainer, tiada PanelContainer/Panel dalam popup)

const KILANG := preload("res://scene/level_3/build_system/SpaceFactory/SpaceFactoryActual.tscn")
const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const IKON := "res://scene/level_3/build_system/icons/upgrade_reinforced_drill.png"

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _set_bahan(steel: int, silica: int, ice: int) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.senarai_barang = []
	var senarai := [["item_0009", "Steel", steel], ["item_0003", "Raw Silica", silica],
		["item_0002", "Meteorite Ice", ice]]
	for data in senarai:
		if int(data[2]) > 0:
			inv.senarai_barang.append({"id": data[0], "nama": data[1], "kuantiti": int(data[2])})


func _tekan_tab(kilang: Node, indeks: int) -> void:
	var butang: Array = kilang.get("_butang_tab")
	(butang[indeks] as Button).pressed.emit()


func _klik_kad(kad: PanelContainer) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	kad.gui_input.emit(ev)


func _ada_nod_kotak(nod: Node) -> bool:
	for anak in nod.get_children():
		if anak is PanelContainer or anak is Panel:
			return true
		if _ada_nod_kotak(anak):
			return true
	return false


func _cari_nod(nod: Node, nama: String) -> Node:
	if nod.name == nama:
		return nod
	for anak in nod.get_children():
		var hasil: Node = _cari_nod(anak, nama)
		if hasil != null:
			return hasil
	return null


func _jalan() -> void:
	_set_bahan(10, 6, 2)
	var kilang: Node2D = KILANG.instantiate()
	add_child(kilang)
	var lombong: Node2D = KAPAL_LOMBONG.instantiate()
	add_child(lombong)
	lombong.global_position = kilang.global_position
	lombong.set_physics_process(false)
	lombong.set_process(false)
	await get_tree().process_frame
	await get_tree().physics_frame

	kilang.call("_buka_menu")
	await get_tree().process_frame
	await get_tree().process_frame

	var menu: PanelContainer = kilang.get("_menu")
	var popup: Control = kilang.get("_popup_upgrade")
	var kad_u: Dictionary = kilang.get("_kad_upgrade")
	var panel_u: PanelContainer = kad_u["panel"]
	_tekan_tab(kilang, 2)
	await get_tree().process_frame
	await get_tree().process_frame

	_semak(popup != null and not popup.visible and panel_u.visible
		and panel_u.mouse_filter != Control.MOUSE_FILTER_IGNORE,
		"p1: popup bermula tersembunyi dan kad Upgrade boleh ditekan")

	# Tap pertama: kad dipilih sahaja, popup belum keluar.
	_klik_kad(panel_u)
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(not popup.visible and bool(kilang.get("_kad_upgrade_terpilih")),
		"p1b: tap pertama pada kad Upgrade hanya memilih kad, popup belum keluar")
	# Tap kedua pada kad yang sama -> popup penerangan keluar.
	_klik_kad(panel_u)
	await get_tree().process_frame
	await get_tree().process_frame
	var tajuk: Label = _cari_nod(popup, "TajukPopup") as Label
	var ikon: TextureRect = _cari_nod(popup, "IkonUpgrade") as TextureRect
	var teks: Label = _cari_nod(popup, "TeksPenerangan") as Label
	var butang_tutup: Button = _cari_nod(popup, "ButangTutupPopup") as Button

	_semak(popup.visible, "p2a: tekan kad Upgrade membuka popup penerangan")
	_semak(tajuk != null and tajuk.text == "Reinforced Drill",
		"p2b: popup ada tajuk Reinforced Drill (%s)" % (tajuk.text if tajuk != null else "tiada"))
	_semak(ikon != null and ikon.texture != null
		and ikon.texture.resource_path == IKON,
		"p2c: popup ada ikon upgrade baharu (%s)"
		% (ikon.texture.resource_path if ikon != null and ikon.texture != null else "tiada"))
	_semak(teks != null and teks.text.contains("It damages every enemy around the drill tip")
		and teks.text.contains("3 damage") and teks.text.contains("0.5 seconds")
		and teks.text.contains("area attack")
		and teks.text.ends_with("It can also mine mob corpses.")
		and not teks.text.contains("living") and not teks.text.contains("including"),
		"p2d: popup guna 'every enemy', berhenti pada corpses, tiada 'living'")
	_semak(butang_tutup != null and butang_tutup.text == "Close",
		"p2e: popup ada butang Close")
	_semak(menu.visible, "p2f: panel Space Factory masih terbuka di belakang popup")

	# Saiz dan susunan popup muat skrin telefon; ikon tidak bertindih teks.
	var saiz_popup: Vector2 = popup.size
	_semak(saiz_popup.x <= 280.0 and saiz_popup.y <= 480.0
		and saiz_popup.x > 0.0 and saiz_popup.y > 0.0,
		"p3a: popup muat skrin 280 x 480 (saiz %.1f x %.1f)" % [saiz_popup.x, saiz_popup.y])
	var r_ikon: Rect2 = ikon.get_global_rect()
	var r_teks: Rect2 = teks.get_global_rect()
	_semak(r_ikon.end.x <= r_teks.position.x + 0.01 and r_ikon.size.x >= 64.0
		and r_teks.size.y > 0.0 and teks.get_line_count() > 0,
		"p3b: ikon di kiri teks tanpa bertindih (ikon hujung %.1f <= teks mula %.1f)"
		% [r_ikon.end.x, r_teks.position.x])
	var r_popup: Rect2 = popup.get_global_rect()
	_semak(r_popup.position.y >= 0.0 and r_popup.end.y <= get_viewport().get_visible_rect().size.y + 0.01,
		"p3c: popup berada sepenuhnya di dalam skrin")

	# Popup ada latar pejal tanpa kotak/border: bukan PanelContainer dan tiada
	# nod PanelContainer atau Panel di dalamnya, serta tiada gaya panel di atasnya.
	var ada_kotak: bool = popup is PanelContainer or popup is Panel
	var ada_kotak_anak: bool = _ada_nod_kotak(popup)
	var latar: ColorRect = _cari_nod(popup, "LatarPopup") as ColorRect
	var r_latar: Rect2 = latar.get_global_rect() if latar != null else Rect2()
	var latar_pejal: bool = latar != null and latar.color.a >= 0.999 \
		and r_latar.size.x >= saiz_popup.x - 0.01 and r_latar.size.y >= saiz_popup.y - 0.01 \
		and latar.get_parent().get_child(0) == latar
	_semak(not ada_kotak and not ada_kotak_anak and not popup.has_theme_stylebox_override("panel")
		and latar_pejal,
		"p6: popup ada latar pejal tanpa kotak/border (latar=%s, alpha=%.2f, nod kotak=%s, anak kotak=%s)"
		% [str(latar != null), latar.color.a if latar != null else -1.0,
			str(ada_kotak), str(ada_kotak_anak)])

	# Tekan Close -> popup tutup sahaja; panel kilang kekal terbuka.
	butang_tutup.pressed.emit()
	await get_tree().process_frame
	_semak(not popup.visible and menu.visible,
		"p4: tekan Close menutup popup dan panel Space Factory masih terbuka")

	# Tap kad lain: pilihan bertukar tanpa popup. Tap di luar kad: pilihan hilang.
	var kad_senarai_u: Array = kilang.get("_kad_upgrade_senarai")
	var panel_u2: PanelContainer = kad_senarai_u[1]["panel"]
	_klik_kad(panel_u2)
	await get_tree().process_frame
	_semak(not popup.visible and int(kilang.get("_indeks_upgrade")) == 1
		and bool(kilang.get("_kad_upgrade_terpilih")),
		"p4b: tap kad lain menukar pilihan tanpa membuka popup")
	var bekas_u: Control = kilang.get("_bekas_upgrade")
	var ev_luar := InputEventMouseButton.new()
	ev_luar.button_index = MOUSE_BUTTON_LEFT
	ev_luar.pressed = true
	bekas_u.gui_input.emit(ev_luar)
	await get_tree().process_frame
	_semak(not popup.visible and not bool(kilang.get("_kad_upgrade_terpilih")),
		"p4c: tap di luar kawasan kad menghilangkan pilihan")

	# Tab Build dan Repair tidak terjejas.
	_tekan_tab(kilang, 0)
	await get_tree().process_frame
	var kad_senarai: Array = kilang.get("_kad_senarai")
	var panel0: PanelContainer = kad_senarai[0]["panel"]
	var panel1: PanelContainer = kad_senarai[1]["panel"]
	var panel_r: PanelContainer = (kilang.get("_kad_repair")["panel"] as PanelContainer)
	_semak(panel0.visible and panel1.visible and not panel_r.visible
		and not panel_u.visible and not popup.visible,
		"p5a: tab Build masih papar dua kad kapal, tiada popup")
	_klik_kad(panel1)
	await get_tree().process_frame
	_semak(int(kilang.get("_indeks_bp")) == 1,
		"p5b: ketuk kad kapal pada tab Build masih memilih Mining Ship")
	_tekan_tab(kilang, 1)
	await get_tree().process_frame
	_semak(panel_r.visible and not panel0.visible and not popup.visible,
		"p5c: tab Repair masih papar kad Repair, tiada popup")

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
