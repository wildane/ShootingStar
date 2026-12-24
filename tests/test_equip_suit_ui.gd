extends Node2D

## Ujian UI headless Player Inventory:
## - Ikon seret kekal di atas panel dan ikut jari; slot equip highlight
##   sepanjang suit diseret, termasuk bila ikon (20 px di atas jari) di slot.
## - Tap suit di grid -> slot kuning, butang Use jadi Equip; tekan Equip.
## - Double tap suit di grid -> terus equip ke slot.
## - Tap slot equip berisi -> slot kuning, butang Use jadi Unequip; tekan Unequip.
## - Tap slot kosong -> selection clear, butang kembali Use/disabled.
## - Double tap slot equip kekal menanggalkan suit.

const INVENTORI_UI := preload("res://scene/Inventory/PlayerInventory.tscn")
const EquipSuitRef := preload("res://scene/astro/EquipSuit.gd")
const IKON_STEEL := preload("res://scene/Item/0009Steel/Image_steel.png")
const IKON_PEMAIN := preload("res://scene/astro/base_state_player.png")

var lulus: bool = true
var mp_mode: bool = false
var _ui: Control = null
var _panel: Control = null
var _player: CharacterBody2D = null

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
	NetworkManager.aktif = mp_mode
	NetworkManager.mod_server = false
	get_window().size = Vector2i(280, 480)
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _item(id: String, nama: String, ikon: Texture2D, ikon_path: String, scene_path: String) -> Dictionary:
	return {"id": id, "nama": nama, "ikon": ikon, "ikon_path": ikon_path,
		"scene_path": scene_path, "kuantiti": 1}

func _set_inv(senarai: Array) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)

func _cari_slot(grid: GridContainer, id: String):
	for anak in grid.get_children():
		var data = anak.get("data")
		if typeof(data) == TYPE_DICTIONARY and str(data.get("id", "")) == id:
			return anak
	return null

func _slot_kosong(grid: GridContainer):
	for anak in grid.get_children():
		if anak is PanelContainer and anak.get("data") is Dictionary and (anak.get("data") as Dictionary).is_empty():
			return anak
	return null

func _pos_klik(ctl: Control) -> Vector2:
	return ctl.get_global_rect().get_center()

func _hantar_tetikus(pos: Vector2, ditekan: bool) -> void:
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = ditekan
	mb.position = pos
	mb.global_position = pos
	Input.parse_input_event(mb)

func _hantar_gerak(pos: Vector2, tombol_kiri: bool) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	mm.global_position = pos
	mm.button_mask = MOUSE_BUTTON_MASK_LEFT if tombol_kiri else 0
	Input.parse_input_event(mm)

func _tekan(pos: Vector2) -> void:
	await _hantar_gerak(pos, false)
	await get_tree().process_frame
	_hantar_tetikus(pos, true)
	await get_tree().process_frame

func _lepas(pos: Vector2) -> void:
	_hantar_tetikus(pos, false)
	await get_tree().process_frame
	await get_tree().process_frame

func _tap(pos: Vector2) -> void:
	await _tekan(pos)
	await _lepas(pos)

func _klik_butang(butang: Button) -> void:
	var pos := _pos_klik(butang)
	await _tap(pos)

func _ada_terpilih(grid: GridContainer) -> bool:
	for anak in grid.get_children():
		if anak is PanelContainer and bool(anak.get("terpilih")):
			return true
	return false

func _jalan() -> void:
	await _tunggu(40)
	var suit_data := EquipSuitRef.data_suit()

	_player = CharacterBody2D.new()
	_player.name = "PemainUjian"
	_player.add_to_group("Player")
	_player.set_meta("local", true)
	add_child(_player)
	var sprite := Sprite2D.new()
	sprite.name = "SpriteBase"
	sprite.texture = IKON_PEMAIN
	sprite.visible = true
	_player.add_child(sprite)

	_set_inv([
		_item("item_0009", "Steel", IKON_STEEL,
			"res://scene/Item/0009Steel/Image_steel.png",
			"res://scene/Item/0009Steel/Steel.tscn"),
		suit_data,
	])
	var layar := Control.new()
	layar.name = "LayarUji"
	layar.size = Vector2(280.0, 480.0)
	add_child(layar)
	_ui = INVENTORI_UI.instantiate()
	# Nampak macam PlayerInventoryUI sebenar: panel inventori z_index = 10.
	_ui.z_index = 10
	layar.add_child(_ui)
	await _tunggu(40)
	_ui.call("show_inventory")
	await _tunggu(150)
	_panel = _ui.get("_panel") as Control
	if _panel == null:
		_semak(false, "UI1: panel Player Inventory wujud")
		_selesai()
		return
	var grid := _panel.get("grid_beg") as GridContainer
	var slot_equip = _panel.get("slot_equip")
	var butang_use := _panel.get("butang_use") as Button
	var seret = _panel.get("_seret")
	var lapisan := seret.get("lapisan") as Control
	var hantu := seret.get("hantu") as Control
	var sorotan := seret.get("sorotan") as Control
	_semak(grid != null and slot_equip != null and butang_use != null
		and lapisan != null and hantu != null and sorotan != null,
		"UI1: komponen UI dan lapisan seret wujud")
	if grid == null or slot_equip == null or butang_use == null or lapisan == null:
		_selesai()
		return
	_semak(int(lapisan.z_index) > int(_ui.z_index),
		"UI2: lapisan seret di atas panel (z %d > %d)" % [int(lapisan.z_index), int(_ui.z_index)])
	_semak(not (slot_equip as Control).visible,
		"UI2b: slot equip kosong tersembunyi sebelum equipment dipakai")

	var slot_suit = _cari_slot(grid, EquipSuitRef.ID_SUIT)
	var er: Rect2 = (slot_equip as Control).get_global_rect()
	_semak(slot_suit != null, "UI3: Space Suit ada dalam grid")
	if slot_suit == null:
		_selesai()
		return
	var sr: Rect2 = (slot_suit as Control).get_global_rect()

	# 1) Drag sebenar: tekan suit, gerakkan jari, ikon mesti ikut dan sorotan
	#    muncul pada slot equip yang sah.
	var pos_mula: Vector2 = sr.get_center()
	var pos_gerak: Vector2 = sr.get_center() + Vector2(0.0, 24.0)
	await _tekan(pos_mula)
	_hantar_gerak(pos_gerak, true)
	await get_tree().process_frame
	_semak(bool(_panel.get("_seret_aktif")) and hantu.visible,
		"UI4: seretan bermula dan ikon terapung kelihatan")
	var jangka := pos_gerak - hantu.size * 0.5 - Vector2(0.0, 20.0)
	_semak(hantu.global_position.distance_to(jangka) <= 1.5,
		"UI5: ikon ikut jari (%.1f, %.1f vs %.1f, %.1f)" % [
			hantu.global_position.x, hantu.global_position.y, jangka.x, jangka.y])
	_semak(hantu.get_global_rect().has_point(pos_gerak - Vector2(0.0, 20.0)),
		"UI6: ikon berada di sekitar jari, bukan di belakang panel")
	_hantar_gerak(er.get_center(), true)
	await get_tree().process_frame
	_semak(sorotan.visible and sorotan.get_global_rect().is_equal_approx(er),
		"UI7: slot equip highlight apabila suit diseret dekatnya")
	# Pemain nampak ikon 20 px di atas jari: bila ikon di atas slot, titik jari
	# berada di bawah slot. Sorotan mesti kekal dan lepas mesti tetap equip.
	var pos_ikon_di_slot: Vector2 = er.get_center() + Vector2(0.0, 20.0)
	_hantar_gerak(sr.get_center(), true)
	await get_tree().process_frame
	_semak(sorotan.visible and sorotan.get_global_rect().is_equal_approx(er),
		"UI8: slot equip kekal highlight sepanjang suit diseret")
	_hantar_gerak(pos_ikon_di_slot, true)
	await get_tree().process_frame
	_semak(sorotan.visible and hantu.global_position.distance_to(
		er.get_center() - hantu.size * 0.5) <= 1.5,
		"UI8b: ikon terapung berada di slot equip dan sorotan kekal")
	await _lepas(pos_ikon_di_slot)
	await _tunggu(100)
	_semak(EquipSuitRef.suit_aktif(_player), "UI9: lepas di slot equip memakai suit")
	_semak(slot_equip.data is Dictionary and str((slot_equip.data as Dictionary).get("id", "")) == EquipSuitRef.ID_SUIT \
		and (slot_equip as Control).visible,
		"UI10: slot equip berisi Space Suit dan kelihatan selepas drag")
	await _tunggu(400)

	# 2) Tap slot equip berisi -> highlight + butang Unequip.
	await _tap(er.get_center())
	await _tunggu(80)
	_semak(bool(slot_equip.get("terpilih")), "UI11: tap slot equip berisi highlight slot")
	_semak(butang_use.text == "Unequip" and not butang_use.disabled,
		"UI12: butang Use jadi Unequip dan aktif")
	await _klik_butang(butang_use)
	await _tunggu(120)
	_semak(not EquipSuitRef.suit_aktif(_player) and slot_equip.data.is_empty() \
		and not (slot_equip as Control).visible,
		"UI13: tekan Unequip menanggalkan suit dan slot kosong tersembunyi")
	_semak(_cari_slot(grid, EquipSuitRef.ID_SUIT) != null,
		"UI14: suit kembali ke grid")
	_semak(butang_use.text == "Equip" and not butang_use.disabled,
		"UI15: selepas Unequip pilihan kekal pada suit, butang jadi Equip")
	await _tunggu(400)

	# 3) Tap suit dalam grid -> highlight kuning + butang Equip.
	var slot_suit2 = _cari_slot(grid, EquipSuitRef.ID_SUIT)
	_semak(slot_suit2 != null, "UI16: slot suit boleh dicari semula")
	if slot_suit2 != null:
		await _tap((slot_suit2 as Control).get_global_rect().get_center())
		await _tunggu(80)
		_semak(bool(slot_suit2.get("terpilih")), "UI17: tap item suit highlight kuning")
		_semak(butang_use.text == "Equip" and not butang_use.disabled,
			"UI18: butang Use jadi Equip dan aktif")
		await _klik_butang(butang_use)
		await _tunggu(120)
		_semak(EquipSuitRef.suit_aktif(_player) and not slot_equip.data.is_empty() \
			and (slot_equip as Control).visible,
			"UI19: tekan Equip memakai suit ke slot")
		_semak(bool(slot_equip.get("terpilih")) and butang_use.text == "Unequip",
			"UI20: slot equip highlight dan butang jadi Unequip selepas Equip")
	await _tunggu(400)

	# 4) Tap slot kosong -> clear selection, butang kembali Use/disabled.
	var kosong = _slot_kosong(grid)
	_semak(kosong != null, "UI21: ada slot kosong untuk ujian clear")
	if kosong != null:
		await _tap((kosong as Control).get_global_rect().get_center())
		await _tunggu(80)
		_semak(not _ada_terpilih(grid) and not bool(slot_equip.get("terpilih")),
			"UI22: tap slot kosong clear selection kuning")
		_semak(butang_use.text == "Use" and butang_use.disabled,
			"UI23: butang kembali Use dan disabled")
	await _tunggu(400)

	# 5) Double tap slot equip kekal menanggalkan suit.
	await _tap(er.get_center())
	await _tunggu(40)
	await _tap(er.get_center())
	await _tunggu(120)
	_semak(not EquipSuitRef.suit_aktif(_player) and slot_equip.data.is_empty() \
		and not (slot_equip as Control).visible,
		"UI24: double tap slot equip menanggalkan suit seperti sebelum ini")
	await _tunggu(400)

	# 5b) Double tap Space Suit dalam grid memasang suit ke slot equip.
	var slot_suit3 = _cari_slot(grid, EquipSuitRef.ID_SUIT)
	_semak(slot_suit3 != null, "UI26: suit kembali ke grid untuk ujian double tap")
	if slot_suit3 != null:
		var pos_suit3: Vector2 = (slot_suit3 as Control).get_global_rect().get_center()
		await _tap(pos_suit3)
		await _tunggu(40)
		await _tap(pos_suit3)
		await _tunggu(120)
		_semak(EquipSuitRef.suit_aktif(_player), "UI27: double tap suit dalam grid memasang suit")
		_semak(not slot_equip.data.is_empty(), "UI28: slot equip berisi suit selepas double tap")
		_semak(_cari_slot(grid, EquipSuitRef.ID_SUIT) == null,
			"UI29: suit disembunyikan dari grid selepas double tap equip")
		# Kemas semula: double tap slot equip masih menanggalkan suit.
		await _tunggu(400)
		await _tap(er.get_center())
		await _tunggu(40)
		await _tap(er.get_center())
		await _tunggu(120)
		_semak(not EquipSuitRef.suit_aktif(_player) and slot_equip.data.is_empty() \
			and not (slot_equip as Control).visible,
			"UI30: double tap slot equip menanggalkan suit selepas double tap equip")

	# 6) Item biasa yang dipilih kekal guna teks Use (bukan Equip).
	await _tunggu(400)
	var slot_steel = _cari_slot(grid, "item_0009")
	if slot_steel != null:
		await _tap((slot_steel as Control).get_global_rect().get_center())
		await _tunggu(80)
		_semak(bool(slot_steel.get("terpilih")) and butang_use.text == "Use"
			and butang_use.disabled,
			"UI25: item Steel kekal highlight dan butang Use tidak berubah")
	_selesai()

func _selesai() -> void:
	_set_inv([])
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
