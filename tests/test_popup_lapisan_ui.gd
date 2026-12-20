extends Node2D

## Ujian lapisan panel UI dan popup dunia (SP dan MP).
## SP: default
## MP: --mod=mp --url=ws://127.0.0.1:8899 (fixture /tmp/inv_layout_mp)

const INVENTORI_UI := preload("res://scene/Inventory/PlayerInventory.tscn")
const SHIP_SCRIPT := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const STORAGE_SCENE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const KILANG := preload("res://scene/level_3/build_system/SpaceFactory/SpaceFactoryActual.tscn")
const IKON_AIS := preload("res://scene/Item/0002MeteoriteIce/Image_393.png")
const DialogSahkan := preload("res://scene/ui/DialogSahkan.gd")

class KapalPalsu extends Node2D:
	var simpanan: Array[Dictionary] = []
	func _cari(id: String):
		for e in simpanan:
			if str(e.get("id", "")) == id:
				return e
		return null
	func boleh_simpan(_id: String) -> bool:
		return true
	func bilangan_simpanan(id: String) -> int:
		var e = _cari(id)
		return int(e.get("kuantiti", 0)) if e != null else 0
	func tambah_simpanan(data: Dictionary, banyak: int = 1) -> int:
		var e = _cari(str(data.get("id", "")))
		if e == null:
			var baru: Dictionary = {"id": str(data.get("id", "")), "nama": str(data.get("nama", "Item")),
				"ikon": data.get("ikon"), "ikon_path": str(data.get("ikon_path", "")),
				"scene_path": str(data.get("scene_path", "")), "kuantiti": 0}
			simpanan.append(baru)
			e = baru
		var ed: Dictionary = e
		ed["kuantiti"] = int(ed.get("kuantiti", 0)) + banyak
		return banyak
	func tolak_simpanan(id: String, banyak: int) -> int:
		var e = _cari(id)
		if e == null:
			return 0
		var ed: Dictionary = e
		var ada := int(ed.get("kuantiti", 0))
		var ambil := mini(ada, banyak)
		ed["kuantiti"] = ada - ambil
		if int(ed["kuantiti"]) <= 0:
			simpanan.erase(ed)
		return ambil

var MODE := "sp"
var URL := "ws://127.0.0.1:8899"
var EMAIL := "layout@shootingstar.test"
var lulus: bool = true
var _init: bool = false
var _sumber: Node2D = null
var _latar_world: CanvasLayer = null
var _urut_popup: int = 0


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


func _tunggu_sehingga(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())


func _on_init(_d) -> void:
	_init = true


func _item() -> Dictionary:
	return {
		"id": "item_0002",
		"nama": "Meteorite Ice",
		"ikon": IKON_AIS,
		"ikon_path": "res://scene/Item/0002MeteoriteIce/Image_393.png",
		"scene_path": "res://scene/Item/0002MeteoriteIce/MeteoriteIce.tscn",
		"kuantiti": 1,
	}


func _cipta_popup_drop() -> CanvasItem:
	_urut_popup += 1
	var teks := "+1 Meteorite Ice #%d" % _urut_popup
	DropComponent.tunjuk_popup_terapung(IKON_AIS, teks, Vector2(140.0, 240.0), _sumber)
	for nod in get_tree().get_nodes_in_group(LapisanPanelUI.GRUP_POPUP):
		if not is_instance_valid(nod) or not (nod is CanvasItem):
			continue
		var item := nod as CanvasItem
		for anak in item.get_children():
			if anak is Label and (anak as Label).text == teks:
				return item
	return null


func _popup_tersembunyi(popup: CanvasItem) -> bool:
	if popup == null or not is_instance_valid(popup):
		return false
	return not popup.is_visible_in_tree()


func _popup_nampak(popup: CanvasItem) -> bool:
	if popup == null or not is_instance_valid(popup):
		return false
	return popup.is_visible_in_tree() and popup.modulate.a > 0.01


func _layer_induk(panel: CanvasItem) -> CanvasLayer:
	var nod: Node = panel.get_parent()
	while nod != null:
		if nod is CanvasLayer:
			return nod as CanvasLayer
		nod = nod.get_parent()
	return null


## Uji satu panel: popup baharu mesti tersembunyi semasa panel buka dan
## kembali kelihatan selepas panel tutup. Semua panel mesti guna LAPIS_PANEL.
func _uji_panel(panel: CanvasItem, buka: Callable, tutup: Callable, awalan: String) -> void:
	var lapis := _layer_induk(panel)
	_semak(lapis != null and lapis.layer == LapisanPanelUI.LAPIS_PANEL,
		"%s1: CanvasLayer panel guna lapisan yang sama (%s)" % [awalan, str(lapis.layer if lapis != null else -1)])
	var popup := _cipta_popup_drop()
	_semak(_popup_nampak(popup), "%s2: popup dunia normal kelihatan sebelum panel buka" % awalan)
	buka.call()
	await _tunggu(40)
	_semak(_popup_tersembunyi(popup), "%s3: popup sedia ada disembunyikan bila panel buka" % awalan)
	var popup_baru := _cipta_popup_drop()
	await _tunggu(20)
	_semak(_popup_tersembunyi(popup_baru), "%s4: popup baharu semasa panel buka tidak tembus" % awalan)
	tutup.call()
	await _tunggu(40)
	_semak(_popup_nampak(popup), "%s5: popup sedia ada kembali normal selepas panel tutup" % awalan)
	_semak(_popup_nampak(popup_baru), "%s6: popup baharu kembali normal selepas panel tutup" % awalan)


func _uji_jenis_popup(panel_ui: Control, awalan: String) -> void:
	# Popup "+1", nama pemain, bar HP mob, nombor damage dan bar HP struktur.
	var popup_drop := _cipta_popup_drop()
	var label_nama := Label.new()
	label_nama.name = "LabelNamaUji"
	label_nama.text = "Player Uji"
	_sumber.add_child(label_nama)
	LapisanPanelUI.daftar_popup(label_nama)
	var nomor := DamageNumber.new()
	_sumber.add_child(nomor)
	var teks_nomor := Label.new()
	teks_nomor.text = "7"
	nomor.add_child(teks_nomor)
	LapisanPanelUI.daftar_popup(nomor)
	var mob := Node2D.new()
	_sumber.add_child(mob)
	DamageNumber.tunjuk_hp(mob, 5, 10)
	var hp_mob := mob.get_node_or_null(DamageNumber.NAMA_NODE_HP) as CanvasItem
	var struktur := Node2D.new()
	_sumber.add_child(struktur)
	BarHpStruktur.papar(struktur, 1, 2)
	var bar_struktur := struktur.get_node_or_null("BarHpStruktur") as CanvasItem
	await _tunggu(30)
	_semak(_popup_nampak(popup_drop) and _popup_nampak(label_nama)
		and _popup_nampak(nomor) and _popup_nampak(hp_mob) and _popup_nampak(bar_struktur),
		"%s7: semua popup dunia kelihatan semasa main biasa" % awalan)
	panel_ui.call("show_inventory")
	await _tunggu(40)
	_semak(_popup_tersembunyi(popup_drop) and _popup_tersembunyi(label_nama)
		and _popup_tersembunyi(nomor) and _popup_tersembunyi(hp_mob) and _popup_tersembunyi(bar_struktur),
		"%s8: +1, nama pemain, bar HP mob, damage dan bar struktur tidak tembus" % awalan)
	panel_ui.visible = false
	await _tunggu(40)
	_semak(_popup_nampak(popup_drop) and _popup_nampak(label_nama)
		and _popup_nampak(nomor) and _popup_nampak(hp_mob) and _popup_nampak(bar_struktur),
		"%s9: semua popup dunia kembali normal selepas panel tutup" % awalan)
	# Popup drop dibiarkan tamat sendiri (tween asal); jangan free awal.
	for nod in [label_nama, nomor, mob, struktur]:
		if nod != null and is_instance_valid(nod):
			nod.queue_free()


func _semak_struktur_level() -> void:
	var ps: PackedScene = load("res://scene/level_3/level_3.tscn")
	var akar := ps.instantiate()
	var inv := akar.find_child("Inventory", true, false) as CanvasItem
	var lapis := _layer_induk(inv) if inv != null else null
	_semak(lapis != null and lapis.layer == LapisanPanelUI.LAPIS_PANEL
		and akar.get_node_or_null("CanvasLayer/Inventory") == null,
		"L0: level_3 letak Player Inventory dalam CanvasLayer khas lapisan panel")
	akar.free()


func _uji_semua_panel(awalan: String) -> void:
	_semak_struktur_level()

	# 1) Player Inventory (HUD beg).
	var latar_inv := CanvasLayer.new()
	latar_inv.name = "CanvasLayerInventoryUji"
	latar_inv.layer = 1
	add_child(latar_inv)
	var ui: Control = INVENTORI_UI.instantiate()
	latar_inv.add_child(ui)
	await _tunggu(100)
	await _uji_jenis_popup(ui, awalan + "P")
	await _uji_panel(ui, func(): ui.call("show_inventory"), func(): ui.visible = false, awalan + "PI")
	ui.queue_free()
	latar_inv.queue_free()
	await _tunggu(40)

	# 2) Ship Inventory.
	var latar_kapal := CanvasLayer.new()
	latar_kapal.name = "LapisKapalUji"
	latar_kapal.layer = 96
	add_child(latar_kapal)
	var kapal_palsu := KapalPalsu.new()
	add_child(kapal_palsu)
	var panel_kapal = SHIP_SCRIPT.new()
	panel_kapal.visible = false
	latar_kapal.add_child(panel_kapal)
	panel_kapal.sediakan(kapal_palsu, "kapal")
	await _tunggu(80)
	await _uji_panel(panel_kapal, func(): panel_kapal.visible = true,
		func(): panel_kapal.visible = false, awalan + "SK")
	panel_kapal.queue_free()
	kapal_palsu.queue_free()
	latar_kapal.queue_free()
	await _tunggu(40)

	# 3) Beg / bag drop.
	var pemain: Node2D = null
	if MODE == "mp":
		for p in get_tree().get_nodes_in_group("Player"):
			if is_instance_valid(p) and p is Node2D and bool(p.get_meta("local", false)):
				pemain = p as Node2D
				break
	if pemain == null:
		var pemain_baharu := CharacterBody2D.new()
		pemain_baharu.name = "PemainBegUji"
		pemain_baharu.add_to_group("Player")
		pemain_baharu.set_meta("local", true)
		add_child(pemain_baharu)
		pemain_baharu.global_position = Vector2(1500.0, 1500.0)
		pemain = pemain_baharu
	var pos_beg: Vector2 = pemain.global_position
	var beg := BegBarang.spawn(self, pos_beg, [_item()])
	await _tunggu(80)
	if beg != null:
		await _uji_panel(beg.get("_panel") as CanvasItem,
			func(): beg.call("_togol_panel"),
			func(): beg.call("_tutup_panel"), awalan + "BG")
		beg.queue_free()
	else:
		_semak(false, awalan + "BG: beg ujian gagal dicipta")
	if pemain.name == "PemainBegUji":
		pemain.queue_free()
	await _tunggu(40)

	# 4) Storage.
	var storage: Node = STORAGE_SCENE.instantiate()
	add_child(storage)
	await _tunggu(100)
	var menu_storage: Control = storage.get("menu_ui") as Control
	if menu_storage != null:
		await _uji_panel(menu_storage,
			func(): menu_storage.visible = true,
			func(): menu_storage.visible = false, awalan + "ST")
	else:
		_semak(false, awalan + "ST: MenuUI storage tiada")
	storage.queue_free()
	await _tunggu(40)

	# 5) Menu kilang (Panel UI bukan inventori, guna kaedah lapisan sama).
	var kilang: Node2D = KILANG.instantiate()
	add_child(kilang)
	await _tunggu(120)
	var menu_kilang: Control = kilang.get("_menu") as Control
	if menu_kilang != null:
		await _uji_panel(menu_kilang,
			func(): kilang.call("_buka_menu"),
			func(): kilang.call("_tutup_menu"), awalan + "SF")
	else:
		_semak(false, awalan + "SF: MenuUI kilang tiada")
	kilang.queue_free()
	await _tunggu(40)

	# 6) Dialog pengesahan mesti kekal di atas lapisan panel.
	DialogSahkan.tanya(self, "UJIAN", "Dialog atas panel?", "Ya", func(): pass)
	await get_tree().process_frame
	var dialog := get_node_or_null("DialogSahkan") as CanvasLayer
	_semak(dialog != null and dialog.layer > LapisanPanelUI.LAPIS_PANEL,
		awalan + "DL: dialog pengesahan kekal di atas lapisan panel")
	if dialog != null:
		dialog.queue_free()
	await get_tree().process_frame


func _jalan_sp() -> void:
	get_window().size = Vector2i(280, 480)
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.user_id = ""
	NetworkManager.email = ""
	await _uji_semua_panel("sp")


func _jalan_mp() -> void:
	NetworkManager.init_received.connect(_on_init)
	NetworkManager.connect_server(URL, EMAIL, "Poplayout")
	if not await _tunggu_sehingga(8000, func(): return _init):
		_semak(false, "mpA0: klien bersambung ke server ujian 8899 dan terima init")
		return
	get_window().size = Vector2i(280, 480)
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	var level: Node = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(level)
	await _tunggu(1200)
	var ui_mp: PlayerInventoryUI = null
	for nod in get_tree().get_nodes_in_group("UI_Dunia"):
		if is_instance_valid(nod) and nod is PlayerInventoryUI:
			ui_mp = nod as PlayerInventoryUI
			break
	_semak(ui_mp != null, "mpA1: panel Player Inventory wujud dalam level_3 MP")
	if ui_mp != null:
		var lapis := _layer_induk(ui_mp)
		_semak(lapis != null and lapis.layer == LapisanPanelUI.LAPIS_PANEL,
			"mpA2: Player Inventory MP guna lapisan panel yang sama")
		await _uji_jenis_popup(ui_mp, "mpA")
		await _uji_panel(ui_mp, func(): ui_mp.call("show_inventory"),
			func(): ui_mp.visible = false, "mpPI")
	await _uji_semua_panel("mp")
	NetworkManager.putuskan()
	level.queue_free()
	await _tunggu(40)


func _jalan() -> void:
	_sumber = Node2D.new()
	_sumber.name = "SumberPopupUji"
	add_child(_sumber)
	_latar_world = CanvasLayer.new()
	_latar_world.name = "CanvasLayer"
	_latar_world.layer = 1
	add_child(_latar_world)
	if MODE == "mp":
		await _jalan_mp()
	else:
		await _jalan_sp()
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
