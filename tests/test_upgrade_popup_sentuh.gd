extends Node2D

# Ujian sentuhan popup penerangan tab Upgrade Space Factory (input disimulasi
# melalui Viewport.push_input):
#   s1 : satu sentuhan pada kad Reinforced Hull membuka popup penerangan
#   s2 : popup masih terbuka selepas sentuhan pembuka dilepaskan
#   s3 : sentuhan baharu pada butang Close menutup popup; panel kekal terbuka

const KILANG := preload("res://scene/level_3/build_system/SpaceFactory/SpaceFactoryActual.tscn")
const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")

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
	for data in [["item_0009", "Steel", steel], ["item_0003", "Raw Silica", silica],
			["item_0002", "Meteorite Ice", ice]]:
		if int(data[2]) > 0:
			inv.senarai_barang.append({"id": data[0], "nama": data[1], "kuantiti": int(data[2])})


func _sentuh(pos: Vector2, tekan: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = pos
	ev.pressed = tekan
	get_viewport().push_input(ev, true)


func _tetikus_tiruan(pos: Vector2, tekan: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = pos
	ev.global_position = pos
	ev.pressed = tekan
	ev.device = InputEvent.DEVICE_ID_EMULATION
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if tekan else 0
	get_viewport().push_input(ev, true)


func _cari_nod(nod: Node, nama: String) -> Node:
	if nod.name == nama:
		return nod
	for anak in nod.get_children():
		var hasil: Node = _cari_nod(anak, nama)
		if hasil != null:
			return hasil
	return null


func _jalan() -> void:
	_set_bahan(99, 99, 99)
	var kilang: Node2D = KILANG.instantiate()
	add_child(kilang)
	kilang.global_position = Vector2(500.0, 0.0)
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
	(kilang.get("_butang_tab")[2] as Button).pressed.emit()
	for _i in 4:
		await get_tree().process_frame

	var menu: PanelContainer = kilang.get("_menu")
	var popup: Control = kilang.get("_popup_upgrade")
	var butang_tutup: Button = kilang.get("_butang_tutup_popup")
	var hud: Label = _cari_nod(popup, "TajukPopup") as Label
	var kad_list: Array = kilang.get("_kad_upgrade_senarai")
	var panel_hull: PanelContainer = kad_list[2]["panel"]
	_semak(panel_hull.visible and panel_hull.name == "KadUpgrade3",
		"s0: kad Reinforced Hull kelihatan di halaman 1 (%s)" % panel_hull.name)
	# Pilih titik pada kad Reinforced Hull yang bertindih dengan kedudukan
	# butang Close popup (seperti jari pemain di telefon).
	var pos_kad: Vector2 = panel_hull.get_global_rect().get_center()
	var pos_bertindih := Vector2(pos_kad.x, panel_hull.get_global_rect().position.y + 52.0)

	# Tap pertama: sentuhan sebenar + tetikus tiruan (device -1) seperti telefon.
	# Kad dipilih sahaja, popup belum keluar.
	_sentuh(pos_bertindih, true)
	_tetikus_tiruan(pos_bertindih, true)
	await get_tree().process_frame
	_sentuh(pos_bertindih, false)
	await get_tree().process_frame
	_tetikus_tiruan(pos_bertindih, false)
	await get_tree().process_frame
	_semak(not popup.visible and bool(kilang.get("_kad_upgrade_terpilih")),
		"s0b: tap pertama pada kad Reinforced Hull hanya memilih kad, popup belum keluar")

	# Tap kedua pada kad yang sama: popup penerangan keluar.
	_sentuh(pos_bertindih, true)
	_tetikus_tiruan(pos_bertindih, true)
	await get_tree().process_frame
	var dibuka: bool = popup.visible
	_semak(dibuka and hud != null and hud.text == "Reinforced Hull"
		and butang_tutup.get_global_rect().has_point(pos_bertindih),
		"s1: tap kedua pada kad Reinforced Hull membuka popup penerangan; titik sentuh bertindih butang Close")
	_tetikus_tiruan(pos_bertindih, true)
	await get_tree().process_frame
	_sentuh(pos_bertindih, false)
	await get_tree().process_frame
	_tetikus_tiruan(pos_bertindih, false)
	for _i in 3:
		await get_tree().process_frame
	_semak(popup.visible and menu.visible,
		"s2: popup masih terbuka selepas sentuhan pembuka dilepaskan")

	# Sentuhan baharu pada butang Close menutup popup.
	var pos_tutup: Vector2 = butang_tutup.get_global_rect().get_center()
	_sentuh(pos_tutup, true)
	await get_tree().process_frame
	_sentuh(pos_tutup, false)
	for _i in 3:
		await get_tree().process_frame
	_semak(not popup.visible and menu.visible,
		"s3: sentuhan baharu pada butang Close menutup popup sahaja; panel kekal terbuka")

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
