extends Node2D

# Ujian popup tab Upgrade Space Factory guna input disimulasi (sentuh dan
# tetikus melalui Viewport.push_input):
#   a : satu ketukan pada butang Upgrade atau kad membuka popup dan popup
#       kekal terbuka selepas sentuhan dilepaskan; sentuhan/tetikus tiruan
#       daripada ketukan yang sama tidak menutup popup
#   b : semasa popup terbuka, semua kawalan panel belakang (butang Upgrade,
#       Close, Demolish, tab, baris halaman, kad) tidak aktif
#   c : hanya satu popup kelihatan; popup pengesahan menutup popup penerangan
#       sepenuhnya, tiada teks/butang popup lain, tajuk tidak berganda;
#       penghadang penuh dan latar panel pejal menutup kandungan panel
#   d : Cancel menutup popup, kad kembali, bahan tidak ditolak
#   e : Upgrade dalam popup menaikkan level, tolak bahan dan tutup popup

const KILANG := preload("res://scene/level_3/build_system/SpaceFactory/SpaceFactoryActual.tscn")
const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")

var lulus: bool = true
var kilang: Node2D = null
var kapal: Node2D = null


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


func _bahan() -> Array:
	var inv := get_node("/root/InventoryManager")
	return [inv.bilangan_item("item_0009"), inv.bilangan_item("item_0003"),
		inv.bilangan_item("item_0002")]


func _sentuh(pos: Vector2, tekan: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = pos
	ev.pressed = tekan
	get_viewport().push_input(ev, true)


func _mouse(pos: Vector2, tekan: bool, device: int = 0) -> void:
	if tekan:
		var gerak := InputEventMouseMotion.new()
		gerak.position = pos
		gerak.global_position = pos
		gerak.device = device
		get_viewport().push_input(gerak, true)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = pos
	ev.global_position = pos
	ev.pressed = tekan
	ev.device = device
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if tekan else 0
	get_viewport().push_input(ev, true)


func _klik_mouse(pos: Vector2, device: int = 0) -> void:
	_mouse(pos, true, device)
	await get_tree().process_frame
	_mouse(pos, false, device)
	await get_tree().process_frame
	await get_tree().process_frame


func _klik_sentuh(pos: Vector2) -> void:
	_sentuh(pos, true)
	await get_tree().process_frame
	_sentuh(pos, false)
	await get_tree().process_frame
	await get_tree().process_frame


func _cari_nod(nod: Node, nama: String) -> Node:
	if nod.name == nama:
		return nod
	for anak in nod.get_children():
		var hasil: Node = _cari_nod(anak, nama)
		if hasil != null:
			return hasil
	return null


func _bilang_label_visible(nod: Node, teks: String) -> int:
	var jumlah: int = 0
	if nod is Label:
		var l := nod as Label
		if l.is_visible_in_tree() and l.text == teks:
			jumlah += 1
	for anak in nod.get_children():
		jumlah += _bilang_label_visible(anak, teks)
	return jumlah


func _bilang_nod_visible(nod: Node, nama: String) -> int:
	var jumlah: int = 0
	if nod.name == nama and nod is CanvasItem and (nod as CanvasItem).is_visible_in_tree():
		jumlah += 1
	for anak in nod.get_children():
		jumlah += _bilang_nod_visible(anak, nama)
	return jumlah


func _bilang_popup_visible() -> int:
	var jumlah: int = 0
	if (kilang.get("_popup_upgrade") as Control).visible:
		jumlah += 1
	if (kilang.get("_popup_pengesahan") as Control).visible:
		jumlah += 1
	return jumlah


func _kad_page_ok() -> bool:
	var kad_list: Array = kilang.get("_kad_upgrade_senarai")
	var hal: int = int(kilang.get("_halaman_upgrade"))
	for j in kad_list.size():
		if (kad_list[j]["panel"] as Control).visible != (int(j / 4) == hal):
			return false
	return true


func _jalan() -> void:
	_set_bahan(99, 99, 99)
	kilang = KILANG.instantiate()
	add_child(kilang)
	kilang.global_position = Vector2(500.0, 0.0)
	kapal = KAPAL_LOMBONG.instantiate()
	add_child(kapal)
	kapal.global_position = kilang.global_position
	kapal.set_physics_process(false)
	kapal.set_process(false)
	await get_tree().process_frame
	await get_tree().physics_frame
	kilang.call("_buka_menu")
	await get_tree().process_frame
	await get_tree().process_frame
	(kilang.get("_butang_tab")[2] as Button).pressed.emit()
	for _i in 4:
		await get_tree().process_frame

	var menu: PanelContainer = kilang.get("_menu")
	var butang: Button = kilang.get("_butang_craft")
	var popup_ter: Control = kilang.get("_popup_upgrade")
	var popup_sah: Control = kilang.get("_popup_pengesahan")
	var btn_batal: Button = kilang.get("_butang_batal_pengesahan")
	var btn_sah: Button = kilang.get("_butang_sah_pengesahan")
	var btn_tutup_popup: Button = kilang.get("_butang_tutup_popup")
	var btn_close: Button = _cari_nod(menu, "ButangTutup") as Button
	var btn_demolish: Button = _cari_nod(menu, "ButangDemolish") as Button
	var btn_tab: Array = kilang.get("_butang_tab")
	var btn_next: Button = kilang.get("_butang_halaman_upgrade_seterusnya")
	var kad_list: Array = kilang.get("_kad_upgrade_senarai")
	var pos_upgrade: Vector2 = butang.get_global_rect().get_center()
	var pos_batal: Vector2 = btn_batal.get_global_rect().get_center()
	var pos_sah: Vector2 = btn_sah.get_global_rect().get_center()

	# --- a1: satu ketukan sentuh pada butang Upgrade buka popup dan kekal ---
	await _klik_sentuh(pos_upgrade)
	var buka_ok: bool = popup_sah.visible and not popup_ter.visible \
		and int(kilang.get("_tab_semasa")) == 2 and menu.visible
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	pos_batal = btn_batal.get_global_rect().get_center()
	pos_sah = btn_sah.get_global_rect().get_center()
	_semak(buka_ok and popup_sah.visible,
		"a1: satu ketukan sentuh pada butang Upgrade membuka popup pengesahan dan popup kekal terbuka")
	# Sentuhan lepas berganda + tetikus tiruan daripada sentuhan yang sama
	# tidak boleh menutup popup.
	_sentuh(pos_batal, false)
	await get_tree().process_frame
	await _klik_mouse(pos_batal, InputEvent.DEVICE_ID_EMULATION)
	_mouse(pos_batal, true, InputEvent.DEVICE_ID_EMULATION)
	await get_tree().process_frame
	_mouse(pos_batal, false, InputEvent.DEVICE_ID_EMULATION)
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(popup_sah.visible and not popup_ter.visible,
		"a1b: sentuhan lepas berganda dan tetikus tiruan tidak menekan Cancel/Close popup")

	# --- b: popup modal - semua kawalan panel belakang tidak aktif ---
	var bahan_awal: Array = _bahan()
	var level_awal: int = int(kapal.call("level_upgrade", "gerudi"))
	var hal_awal: int = int(kilang.get("_halaman_upgrade"))
	var senarai_klik: Array = [
		["butang Upgrade", pos_upgrade],
		["Close", btn_close.get_global_rect().get_center()],
		["Demolish", btn_demolish.get_global_rect().get_center()],
		["tab Build", (btn_tab[0] as Button).get_global_rect().get_center()],
		["tab Repair", (btn_tab[1] as Button).get_global_rect().get_center()],
		["tab Upgrade", (btn_tab[2] as Button).get_global_rect().get_center()],
		["baris halaman >", btn_next.get_global_rect().get_center()],
		["kad 1", (kad_list[0]["panel"] as Control).get_global_rect().get_center()],
	]
	for item in senarai_klik:
		await _klik_mouse(item[1])
		await get_tree().process_frame
	var modal_ok: bool = popup_sah.visible and not popup_ter.visible and menu.visible \
		and int(kilang.get("_tab_semasa")) == 2 \
		and int(kilang.get("_halaman_upgrade")) == hal_awal \
		and int(kapal.call("level_upgrade", "gerudi")) == level_awal \
		and _bahan() == bahan_awal \
		and kilang.get_node_or_null("DialogSahkan") == null \
		and not (kad_list[0]["panel"] as Control).visible
	_semak(modal_ok, "b1: semasa popup pengesahan terbuka, klik Upgrade/Close/Demolish/tab/halaman/kad belakang tidak berkesan")
	# Isyarat butang belakang terus (tanpa sentuhan) juga tidak berkesan.
	btn_close.pressed.emit()
	btn_demolish.pressed.emit()
	(btn_tab[0] as Button).pressed.emit()
	btn_next.pressed.emit()
	butang.pressed.emit()
	await get_tree().process_frame
	var modal_signal_ok: bool = popup_sah.visible and not popup_ter.visible and menu.visible \
		and int(kilang.get("_tab_semasa")) == 2 \
		and int(kilang.get("_halaman_upgrade")) == hal_awal \
		and int(kapal.call("level_upgrade", "gerudi")) == level_awal \
		and _bahan() == bahan_awal \
		and kilang.get_node_or_null("DialogSahkan") == null
	_semak(modal_signal_ok, "b2: isyarat butang belakang (Close/Demolish/tab/halaman/Upgrade) diabaikan semasa popup terbuka")

	# --- c: hanya satu popup, penghadang penuh, latar panel pejal, tajuk tidak berganda ---
	var penghadang: Control = kilang.get("_penghadang_popup")
	var latar_panel: ColorRect = kilang.get("_latar_panel_popup")
	var lapis: CanvasLayer = kilang.get("_lapis")
	var r_menu: Rect2 = menu.get_global_rect()
	var r_latar: Rect2 = latar_panel.get_global_rect()
	var susun_ok: bool = penghadang != null and penghadang.visible \
		and penghadang.mouse_filter == Control.MOUSE_FILTER_STOP \
		and penghadang.size.x >= get_viewport().get_visible_rect().size.x - 0.01 \
		and penghadang.size.y >= get_viewport().get_visible_rect().size.y - 0.01 \
		and latar_panel != null and latar_panel.is_visible_in_tree() \
		and latar_panel.color.a >= 0.999 \
		and r_latar.position.x <= r_menu.position.x + 0.01 \
		and r_latar.position.y <= r_menu.position.y + 0.01 \
		and r_latar.end.x >= r_menu.end.x - 0.01 \
		and r_latar.end.y >= r_menu.end.y - 0.01 \
		and latar_panel.get_index() >= 0 \
		and penghadang.get_index() > menu.get_index() \
		and popup_sah.get_index() == lapis.get_child_count() - 1
	_semak(susun_ok, "c1: penghadang penuh dan latar panel pejal 264x472 menutup panel; popup paling atas")
	var tajuk_sah: int = _bilang_label_visible(kilang, "Reinforced Drill")
	_semak(_bilang_popup_visible() == 1 and not popup_ter.visible \
		and _bilang_nod_visible(kilang, "TeksPenerangan") == 0 \
		and _bilang_nod_visible(kilang, "ButangTutupPopup") == 0 \
		and _bilang_nod_visible(kilang, "TajukPengesahan") == 1 \
		and _bilang_nod_visible(kilang, "TajukPopup") == 0 \
		and tajuk_sah == 1,
		"c2: hanya satu popup (pengesahan); tiada teks/butang popup penerangan dan tajuk tidak berganda")

	# --- d: Cancel tutup popup, kad kembali, bahan tidak ditolak ---
	pos_batal = btn_batal.get_global_rect().get_center()
	pos_sah = btn_sah.get_global_rect().get_center()
	await _klik_mouse(pos_batal)
	var d_ok: bool = not popup_sah.visible and not popup_ter.visible \
		and _kad_page_ok() and _bahan() == bahan_awal \
		and int(kapal.call("level_upgrade", "gerudi")) == level_awal \
		and (kilang.get("_penghadang_popup") as Control).visible == false
	_semak(d_ok, "d: klik Cancel menutup popup, kad kembali kelihatan, bahan dan level tidak berubah")

	# --- a2: satu ketukan sentuh pada kad buka popup penerangan dan kekal ---
	var pos_kad1: Vector2 = (kad_list[0]["panel"] as Control).get_global_rect().get_center()
	await _klik_mouse(pos_kad1)
	var buka_kad: bool = popup_ter.visible and not popup_sah.visible \
		and _bilang_popup_visible() == 1 and _bilang_label_visible(kilang, "Reinforced Drill") == 1
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(buka_kad and popup_ter.visible,
		"a2: satu ketukan pada kad membuka popup penerangan dan popup kekal terbuka")
	_sentuh(btn_tutup_popup.get_global_rect().get_center(), false)
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(popup_ter.visible, "a2b: sentuhan lepas berganda tidak menutup popup penerangan")

	# Semasa popup penerangan terbuka, butang belakang juga tidak aktif.
	await _klik_mouse(pos_upgrade)
	var modal_ter_ok: bool = popup_ter.visible and not popup_sah.visible and menu.visible \
		and int(kilang.get("_tab_semasa")) == 2 and _bahan() == bahan_awal \
		and kilang.get_node_or_null("DialogSahkan") == null
	_semak(modal_ter_ok, "b3: semasa popup penerangan terbuka, klik butang Upgrade belakang tidak berkesan")

	# Popup pengesahan menggantikan popup penerangan: tiada tinggalan popup lama.
	kilang.call("_minta_pengesahan_upgrade")
	for _i in 3:
		await get_tree().process_frame
	var ganti_ok: bool = popup_sah.visible and not popup_ter.visible \
		and _bilang_popup_visible() == 1 \
		and _bilang_nod_visible(kilang, "TeksPenerangan") == 0 \
		and _bilang_nod_visible(kilang, "ButangTutupPopup") == 0 \
		and _bilang_nod_visible(kilang, "TajukPengesahan") == 1 \
		and _bilang_label_visible(kilang, "Reinforced Drill") == 1
	_semak(ganti_ok, "c3: popup pengesahan menutup popup penerangan sepenuhnya; hanya satu tajuk dan satu popup")

	# --- e: Upgrade dalam popup naikkan level, tolak bahan dan tutup popup ---
	pos_sah = btn_sah.get_global_rect().get_center()
	await _klik_mouse(pos_sah)
	var e_ok: bool = not popup_sah.visible and not popup_ter.visible \
		and int(kapal.call("level_upgrade", "gerudi")) == level_awal + 1 \
		and _bahan() == [bahan_awal[0] - 10, bahan_awal[1] - 6, bahan_awal[2] - 2] \
		and _kad_page_ok() and not (kilang.get("_penghadang_popup") as Control).visible
	_semak(e_ok, "e: klik Upgrade dalam popup menaikkan level, menolak bahan dan menutup popup")

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
