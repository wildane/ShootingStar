extends Node2D

## Ujian headless pintasan papan kekunci PC (SP: default, MP: -- --mod=mp):
## I (togol Player/Ship Inventory), F (togol UI interaksi terdekat), E
## (togol Board/Exit kapal), 1 (togol senjata/drill kapal), Tab (tukar tab
## inventory), Kiri/Kanan (halaman < >), Esc (tutup panel; tiada panel ->
## togol Main Menu; tidak ganggu pause/dialog). Sentuhan/tetikus tidak diuji.

const INVENTORI_UI := preload("res://scene/Inventory/PlayerInventory.tscn")
const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const STORAGE_SCENE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const BEG_SCRIPT := preload("res://scene/level_3/build_system/beg/BegBarang.gd")
const SHIP_SCENE := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const MINING_SCENE := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const PINTASAN := preload("res://scene/ui/PintasanPapanKekunci.gd")
const IKON_STEEL := "res://scene/Item/0009Steel/Image_steel.png"

class VitalPalsu extends Node:
	var hp: float = 10.0
	var max_hp: float = 10.0

class StatusPalsu extends Node:
	var hunger: float = 100.0
	var thirsty: float = 100.0
	var max_hunger: float = 100.0

class KapalPalsu extends Node2D:
	var simpanan: Array[Dictionary] = []
	func boleh_simpan(_id: String) -> bool: return true
	func bilangan_simpanan(_id: String) -> int: return 0
	func tambah_simpanan(_d: Dictionary, _b: int = 1) -> int: return 0
	func tolak_simpanan(_id: String, _b: int) -> int: return 0

class PerabotPalsu extends Node2D:
	var player_dekat: bool = true
	var menu_ui: Control = null
	var dipanggil: int = 0
	func _on_area_input_event(_viewport, _event: InputEvent, _shape_idx: int) -> void:
		dipanggil += 1
		if menu_ui != null:
			menu_ui.visible = not menu_ui.visible

class KonsolPalsu extends Node2D:
	var menyala: bool = true
	var _menu: Control = null
	var jumlah_buka: int = 0
	var jumlah_tutup: int = 0
	func _jarak_pemain() -> float: return 5.0
	func _buka_menu() -> void:
		jumlah_buka += 1
		if _menu != null:
			_menu.visible = true
	func _tutup_menu() -> void:
		jumlah_tutup += 1
		if _menu != null:
			_menu.visible = false

var lulus: bool = true
var mp_mode: bool = false
var _pintasan: Node = null
var _pemain: CharacterBody2D = null
var _ui: Control = null
var _menu_uji: SaveMenu = null

## Tiru level_3._buka_menu_game() untuk ujian Esc Main Menu.
func _buka_menu_game() -> void:
	if is_instance_valid(_menu_uji):
		return
	if not NetworkManager.aktif:
		get_tree().paused = true
	_menu_uji = SaveMenu.new()
	_menu_uji.mod_semasa = SaveMenu.MOD_MENU
	_menu_uji.ditutup.connect(_tutup_menu_uji)
	add_child(_menu_uji)

func _tutup_menu_uji() -> void:
	get_tree().paused = false
	if is_instance_valid(_menu_uji):
		_menu_uji.queue_free()
	_menu_uji = null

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

func _item(id: String, nama: String, kuantiti: int = 1) -> Dictionary:
	var tex: Texture2D = load(IKON_STEEL) as Texture2D if ResourceLoader.exists(IKON_STEEL) else null
	return {"id": id, "nama": nama, "ikon": tex, "ikon_path": IKON_STEEL,
		"scene_path": "", "kuantiti": kuantiti}

func _senarai_banyak(jumlah: int) -> Array:
	var hasil: Array = []
	for i in jumlah:
		hasil.append(_item("item_uji_%02d" % i, "Item %02d" % i, 1))
	return hasil

func _set_inv(senarai: Array) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)

func _tekan(kod: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kod
	ev.physical_keycode = kod
	ev.pressed = true
	get_viewport().push_input(ev, true)
	await get_tree().process_frame
	var lepas := InputEventKey.new()
	lepas.keycode = kod
	lepas.physical_keycode = kod
	lepas.pressed = false
	get_viewport().push_input(lepas, true)
	await get_tree().process_frame

func _panel_pemain() -> Control:
	if _ui == null or not is_instance_valid(_ui):
		return null
	return _ui.get("_panel") as Control

func _mod_pemain() -> String:
	var panel := _panel_pemain()
	return str(panel.get("mod_sumber")) if panel != null and is_instance_valid(panel) else ""

func _tambah_pemain() -> void:
	_pemain = CharacterBody2D.new()
	_pemain.name = "PemainUji"
	_pemain.add_to_group("Player")
	_pemain.set_meta("local", true)
	add_child(_pemain)
	var vital := VitalPalsu.new()
	vital.name = "HealthComponent"
	_pemain.add_child(vital)
	var status := StatusPalsu.new()
	status.name = "StatusPemain"
	_pemain.add_child(status)

func _jalan() -> void:
	await _tunggu(80)
	_tambah_pemain()
	_set_inv(_senarai_banyak(21))
	_pintasan = PINTASAN.new()
	_pintasan.name = "PintasanUjian"
	add_child(_pintasan)
	await _tunggu(60)

	# ======================================================
	# 1) I: Player Inventory (jalan kaki), Tab, halaman, Esc
	# ======================================================
	_ui = INVENTORI_UI.instantiate()
	add_child(_ui)
	await _tunggu(100)

	# ======================================================
	# 0) Esc: tiada panel -> Main Menu; Esc lagi tutup; modal lain block
	# ======================================================
	_semak(_menu_uji == null and not _ui.visible, "Esc: tiada panel/Main Menu pada mulanya")
	await _tekan(KEY_ESCAPE)
	await _tunggu(150)
	_semak(_menu_uji != null and _menu_uji.visible and int(_menu_uji.mod_semasa) == SaveMenu.MOD_MENU
			and bool(_menu_uji.get("_hub").visible),
		"Esc: tiada panel terbuka -> buka Main Menu (hub MENU)")
	_semak(get_tree().paused == (not mp_mode),
		"Esc: Main Menu pause SP; MP kekal berjalan (paused=%s)" % str(get_tree().paused))
	# Kunci lain tidak boleh bertindak di belakang Main Menu.
	await _tekan(KEY_I)
	await _tekan(KEY_F)
	await _tekan(KEY_E)
	await _tekan(KEY_1)
	await _tunggu(100)
	_semak(not _ui.visible and _menu_uji != null and _menu_uji.visible,
		"Main Menu: I/F/E/1 tidak mencetuskan aksi semasa menu terbuka")
	# Dialog modal dalam Main Menu: Esc tidak menutup menu.
	_menu_uji.call("_tanya_menu_utama")
	await _tunggu(60)
	await _tekan(KEY_ESCAPE)
	await _tunggu(60)
	_semak(_menu_uji != null and _menu_uji.visible and bool(_menu_uji.get("_lapis_dialog").visible),
		"Esc: tidak tutup Main Menu bila dialog pengesahan terbuka")
	_menu_uji.call("_dialog_tidak")
	await _tunggu(60)
	await _tekan(KEY_ESCAPE)
	await _tunggu(150)
	_semak(_menu_uji == null and not get_tree().paused and not _ui.visible,
		"Esc: tekan Esc lagi tutup Main Menu dan nyahpause")
	# Esc tidak buka Main Menu bila fokus dalam LineEdit.
	var le := LineEdit.new()
	add_child(le)
	le.grab_focus()
	await _tunggu(60)
	await _tekan(KEY_ESCAPE)
	await _tunggu(80)
	_semak(_menu_uji == null and _ui.visible == false and not get_tree().paused,
		"Esc: tidak buka Main Menu semasa fokus LineEdit")
	le.release_focus()
	le.queue_free()
	await _tunggu(60)
	# Esc tidak buka Main Menu ketika DialogSahkan modal terbuka.
	var dialog_awal := CanvasLayer.new()
	dialog_awal.name = "DialogSahkan"
	add_child(dialog_awal)
	await _tekan(KEY_ESCAPE)
	await _tunggu(60)
	_semak(_menu_uji == null, "Esc: tidak buka Main Menu bila DialogSahkan terbuka")
	dialog_awal.queue_free()
	await _tunggu(60)
	# Esc tidak buka Main Menu semasa pause lain (tanpa SaveMenu).
	get_tree().paused = true
	var ev_pause_esc := InputEventKey.new()
	ev_pause_esc.keycode = KEY_ESCAPE
	ev_pause_esc.physical_keycode = KEY_ESCAPE
	ev_pause_esc.pressed = true
	get_viewport().push_input(ev_pause_esc, true)
	get_tree().paused = false
	await _tunggu(80)
	_semak(_menu_uji == null, "Esc: tidak buka Main Menu semasa pause lain")

	_semak(not _ui.visible, "I: Player Inventory tertutup pada mulanya")
	await _tekan(KEY_I)
	await _tunggu(100)
	_semak(_ui.visible and _mod_pemain() == "pemain",
		"I: tekan I semasa jalan kaki buka Player Inventory (mod Stat)")
	_semak(_panel_pemain() != null and _panel_pemain().visible,
		"I: panel Player Inventory kelihatan")
	await _tekan(KEY_TAB)
	await _tunggu(140)
	_semak(_mod_pemain() == "pemain_equipment",
		"Tab: Inventory/Stat -> Equipment")
	await _tekan(KEY_TAB)
	await _tunggu(140)
	_semak(_mod_pemain() == "pemain_tools_weapon",
		"Tab: Equipment -> Tools / Weapon")
	await _tekan(KEY_TAB)
	await _tunggu(140)
	_semak(_mod_pemain() == "pemain",
		"Tab: Tools / Weapon -> Stat")
	var panel_p := _panel_pemain()
	_semak(panel_p != null and panel_p.label_halaman_beg.text == "1/2",
		"Kanan/Kiri: Player Inventory mula di halaman 1/2")
	await _tekan(KEY_RIGHT)
	await _tunggu(80)
	_semak(panel_p != null and panel_p.label_halaman_beg.text == "2/2"
			and int(panel_p.get("_halaman_beg")) == 1,
		"Kanan: Player Inventory ke halaman 2/2")
	await _tekan(KEY_LEFT)
	await _tunggu(80)
	_semak(panel_p != null and panel_p.label_halaman_beg.text == "1/2"
			and int(panel_p.get("_halaman_beg")) == 0,
		"Kiri: Player Inventory kembali ke halaman 1/2")
	await _tekan(KEY_ESCAPE)
	await _tunggu(80)
	_semak(not _ui.visible and (_panel_pemain() == null or not _panel_pemain().visible),
		"Esc: tutup Player Inventory")
	await _tekan(KEY_I)
	await _tunggu(80)
	_semak(_ui.visible, "I: buka semula Player Inventory")
	await _tekan(KEY_I)
	await _tunggu(80)
	_semak(not _ui.visible, "I: tekan I semula tutup Player Inventory")

	# Esc tidak menutup panel bila dialog modal lain terbuka.
	await _tekan(KEY_I)
	await _tunggu(80)
	var dialog := CanvasLayer.new()
	dialog.name = "DialogSahkan"
	add_child(dialog)
	await _tekan(KEY_ESCAPE)
	_semak(_ui.visible, "Esc: tidak tutup panel bila DialogSahkan terbuka")
	dialog.queue_free()
	await _tunggu(40)
	# Esc tidak mengganggu pause (SceneTree dipause).
	get_tree().paused = true
	var ev_esc := InputEventKey.new()
	ev_esc.keycode = KEY_ESCAPE
	ev_esc.physical_keycode = KEY_ESCAPE
	ev_esc.pressed = true
	get_viewport().push_input(ev_esc, true)
	get_tree().paused = false
	await _tunggu(40)
	_semak(_ui.visible, "Esc: tidak tutup panel semasa permainan dipause")
	await _tekan(KEY_ESCAPE)
	await _tunggu(80)
	_semak(not _ui.visible, "Esc: tutup panel selepas pause/dialog selesai")
	# WASD/F8 bukan pintasan inventori.
	await _tekan(KEY_W)
	await _tekan(KEY_F8)
	await _tunggu(60)
	_semak(not _ui.visible, "WASD/F8 tidak membuka panel inventori")

	# ======================================================
	# 2) Ship/Bag panel: Tab, halaman < >, Esc (penutup)
	# ======================================================
	var kapal_palsu := KapalPalsu.new()
	add_child(kapal_palsu)
	kapal_palsu.simpanan = []
	var senarai_kapal: Array[Dictionary] = []
	for e in _senarai_banyak(21):
		senarai_kapal.append(e)
	kapal_palsu.simpanan = senarai_kapal
	var ship_panel = SHIP_PANEL.new()
	add_child(ship_panel)
	ship_panel.add_to_group("UI_Dunia")
	ship_panel.sediakan(kapal_palsu, "kapal")
	ship_panel.visible = true
	ship_panel.show_inventory()
	ship_panel.ditutup.connect(ship_panel.hide)
	await _tunggu(120)
	_semak(ship_panel.tab_aktif == "inventori" and ship_panel.label_halaman_kapal.text == "1/2",
		"Ship Inventory: tab Inventory dan halaman 1/2 pada mulanya")
	await _tekan(KEY_TAB)
	await _tunggu(80)
	_semak(ship_panel.tab_aktif == "stat" and ship_panel.paparan_stat.visible,
		"Tab: Ship Inventory Inventory -> Ship Stats")
	await _tekan(KEY_TAB)
	await _tunggu(80)
	_semak(ship_panel.tab_aktif == "inventori" and ship_panel.paparan_inventori.visible,
		"Tab: Ship Stats -> Inventory")
	await _tekan(KEY_RIGHT)
	await _tunggu(80)
	_semak(ship_panel.label_halaman_kapal.text == "2/2" and ship_panel.label_halaman_beg.text == "1/2",
		"Kanan: Ship Inventory halaman 1/2 -> 2/2 (grid atas)")
	await _tekan(KEY_LEFT)
	await _tunggu(80)
	_semak(ship_panel.label_halaman_kapal.text == "1/2",
		"Kiri: Ship Inventory halaman 2/2 -> 1/2")
	# Kedua-dua grid ada 2 halaman: item pemain dipilih -> panah uruskan grid bawah.
	ship_panel.call("_papar_keterangan", _item("item_uji_00", "Item 00", 1), false)
	await _tekan(KEY_RIGHT)
	await _tunggu(80)
	_semak(ship_panel.label_halaman_beg.text == "2/2" and ship_panel.label_halaman_kapal.text == "1/2",
		"Kanan: pilih item grid pemain -> halaman bawah 2/2")
	await _tekan(KEY_LEFT)
	await _tunggu(80)
	_semak(ship_panel.label_halaman_beg.text == "1/2",
		"Kiri: halaman bawah kembali 1/2")
	await _tekan(KEY_ESCAPE)
	await _tunggu(80)
	_semak(not ship_panel.visible, "Esc: tutup Ship Inventory")
	ship_panel.queue_free()
	kapal_palsu.queue_free()
	await _tunggu(60)
	_set_inv([])

	# ======================================================
	# 3) F: UI interaksi terdekat dalam jarak sedia ada
	# ======================================================
	_pemain.global_position = Vector2.ZERO
	# Dua perabot dalam jarak (player_dekat); yang lebih dekat dipilih.
	var p1 := PerabotPalsu.new()
	p1.name = "PerabotDekat"
	p1.add_to_group("Furniture")
	add_child(p1)
	p1.global_position = Vector2(10.0, 0.0)
	var m1 := Control.new()
	m1.name = "MenuUI"
	m1.visible = false
	p1.add_child(m1)
	p1.menu_ui = m1
	var p2 := PerabotPalsu.new()
	p2.name = "PerabotJauh"
	p2.add_to_group("Furniture")
	add_child(p2)
	p2.global_position = Vector2(30.0, 0.0)
	var m2 := Control.new()
	m2.name = "MenuUI"
	m2.visible = false
	p2.add_child(m2)
	p2.menu_ui = m2
	await _tunggu(40)
	await _tekan(KEY_F)
	await _tunggu(60)
	_semak(p1.dipanggil == 1 and p1.menu_ui.visible and p2.dipanggil == 0 and not p2.menu_ui.visible,
		"F: buka perabot terdekat dalam jarak player_dekat sedia ada")
	await _tekan(KEY_F)
	await _tunggu(60)
	_semak(p1.dipanggil == 1 and not p1.menu_ui.visible and p2.dipanggil == 0 and not p2.menu_ui.visible,
		"F: tekan F semula tutup UI perabot yang sama")
	await _tekan(KEY_F)
	await _tunggu(60)
	_semak(p1.dipanggil == 2 and p1.menu_ui.visible,
		"F: tekan F lagi buka semula UI perabot yang sama")
	await _tekan(KEY_ESCAPE)
	await _tunggu(60)
	_semak(not p1.menu_ui.visible, "Esc: tutup menu perabot yang dibuka dengan F")
	p1.player_dekat = false
	await _tekan(KEY_F)
	await _tunggu(60)
	_semak(p2.dipanggil == 1 and p2.menu_ui.visible,
		"F: perabot dekat diabaikan bila player_dekat false; perabot dalam jarak dipilih")
	await _tekan(KEY_ESCAPE)
	p2.player_dekat = false
	await _tunggu(40)
	var d1: int = p1.dipanggil
	var d2: int = p2.dipanggil
	await _tekan(KEY_F)
	await _tunggu(60)
	_semak(p1.dipanggil == d1 and p2.dipanggil == d2 and not p1.menu_ui.visible and not p2.menu_ui.visible,
		"F: tiada UI dibuka bila semua perabot di luar jarak interaksi")
	p1.queue_free()
	p2.queue_free()
	await _tunggu(40)

	# Konsol (SpaceFactory) dalam jarak nyala sedia ada.
	var konsol := KonsolPalsu.new()
	konsol.name = "KonsolPalsu"
	konsol.add_to_group("SpaceFactory")
	add_child(konsol)
	var mk := Control.new()
	mk.name = "MenuUI"
	mk.visible = false
	konsol.add_child(mk)
	konsol._menu = mk
	await _tunggu(40)
	await _tekan(KEY_F)
	await _tunggu(60)
	_semak(konsol.jumlah_buka == 1 and mk.visible,
		"F: buka konsol SpaceFactory yang menyala dalam jarak sedia ada")
	await _tekan(KEY_F)
	await _tunggu(60)
	_semak(konsol.jumlah_tutup == 1 and not mk.visible,
		"F: tekan F semula tutup menu konsol yang sama")
	await _tekan(KEY_F)
	await _tunggu(60)
	_semak(konsol.jumlah_buka == 2 and mk.visible,
		"F: tekan F lagi buka semula menu konsol")
	await _tekan(KEY_ESCAPE)
	await _tunggu(60)
	_semak(konsol.jumlah_tutup == 2 and not mk.visible,
		"Esc: tutup menu konsol SpaceFactory")
	konsol.menyala = false
	await _tekan(KEY_F)
	await _tunggu(60)
	_semak(konsol.jumlah_buka == 2 and not mk.visible,
		"F: konsol padam (menyala false) tidak dibuka")
	konsol.queue_free()
	await _tunggu(40)

	# Storage sebenar: jarak body sedia ada (player_dekat).
	var storage = STORAGE_SCENE.instantiate()
	add_child(storage)
	await _tunggu(100)
	storage.player_dekat = true
	await _tekan(KEY_F)
	await _tunggu(80)
	_semak(storage.menu_ui.visible, "F: buka Storage dalam jarak player_dekat sedia ada")
	await _tekan(KEY_F)
	await _tunggu(80)
	_semak(not storage.menu_ui.visible, "F: tekan F semula tutup Storage yang sama")
	await _tekan(KEY_F)
	await _tunggu(100)
	_semak(storage.menu_ui.visible, "F: tekan F lagi buka semula Storage")
	await _tekan(KEY_RIGHT)
	await _tunggu(40)
	await _tekan(KEY_ESCAPE)
	await _tunggu(80)
	_semak(not storage.menu_ui.visible, "Esc: tutup menu Storage")
	storage.player_dekat = false
	await _tekan(KEY_F)
	await _tunggu(80)
	_semak(not storage.menu_ui.visible, "F: Storage di luar jarak tidak dibuka")
	# Storage dengan dua halaman: panah tukar halaman pager < >.
	storage.player_dekat = true
	var simpanan_storan: Array[Dictionary] = []
	for e in _senarai_banyak(21):
		simpanan_storan.append(e)
	storage.simpanan = simpanan_storan
	await _tekan(KEY_F)
	await _tunggu(100)
	_semak(storage.menu_ui.visible and storage.label_halaman_simpanan.text == "1/2",
		"Storage: F buka menu dengan 21 item -> halaman 1/2")
	await _tekan(KEY_RIGHT)
	await _tunggu(80)
	_semak(storage.label_halaman_simpanan.text == "2/2",
		"Kanan: Storage halaman 1/2 -> 2/2")
	await _tekan(KEY_LEFT)
	await _tunggu(80)
	_semak(storage.label_halaman_simpanan.text == "1/2",
		"Kiri: Storage halaman 2/2 -> 1/2")
	await _tekan(KEY_ESCAPE)
	await _tunggu(60)
	storage.queue_free()
	await _tunggu(60)

	# Beg barang jatuh: jarak ikon sedia ada (JARAK_IKON).
	var beg = BEG_SCRIPT.spawn(self, _pemain.global_position + Vector2(10.0, 0.0),
		[_item("item_0009", "Steel", 1)])
	await _tunggu(120)
	_semak(beg != null and beg._butang != null and beg._butang.visible,
		"Beg: butang inventori kelihatan dalam jarak ikon sedia ada")
	if beg != null:
		await _tekan(KEY_F)
		await _tunggu(100)
		_semak(beg._panel != null and beg._panel.visible, "F: buka inventori beg terdekat")
		await _tekan(KEY_F)
		await _tunggu(80)
		_semak(beg._panel != null and not beg._panel.visible, "F: tekan F semula tutup inventori beg yang sama")
		await _tekan(KEY_F)
		await _tunggu(100)
		_semak(beg._panel != null and beg._panel.visible, "F: tekan F lagi buka semula inventori beg")
		await _tekan(KEY_ESCAPE)
		await _tunggu(80)
		_semak(beg._panel != null and not beg._panel.visible, "Esc: tutup inventori beg")
		beg.queue_free()
	await _tunggu(60)

	# ======================================================
	# 4) F ship (jalan kaki), I & 1 semasa dalam kapal
	# ======================================================
	_pemain.global_position = Vector2(500.0, 500.0)
	var kapal = SHIP_SCENE.instantiate()
	add_child(kapal)
	kapal.global_position = Vector2(520.0, 500.0)
	await _tunggu(180)
	kapal.call("_segarkan_butang")
	await _tunggu(60)
	_semak(kapal._butang_inventori.visible,
		"Kapal: butang Ship Inventory kelihatan bila pemain dekat (jarak sedia ada)")
	await _tekan(KEY_F)
	await _tunggu(100)
	_semak(kapal._panel_inventori != null and kapal._panel_inventori.visible,
		"F: buka Ship Inventory kapal terdekat semasa jalan kaki")
	await _tekan(KEY_F)
	await _tunggu(80)
	_semak(kapal._panel_inventori != null and not kapal._panel_inventori.visible,
		"F: tekan F semula tutup Ship Inventory yang sama")
	await _tekan(KEY_F)
	await _tunggu(100)
	_semak(kapal._panel_inventori != null and kapal._panel_inventori.visible,
		"F: tekan F lagi buka semula Ship Inventory")
	# E tidak menaiki kapal bila panel Ship Inventory terbuka.
	await _tekan(KEY_E)
	await _tunggu(100)
	_semak(not bool(kapal.get("_dipandu")) and not _pemain.is_in_group("DalamKapal")
			and kapal._panel_inventori.visible,
		"E: tidak naik kapal semasa panel Ship Inventory terbuka")
	await _tekan(KEY_ESCAPE)
	await _tunggu(80)
	_semak(kapal._panel_inventori != null and not kapal._panel_inventori.visible,
		"Esc: tutup Ship Inventory")
	# Kapal jauh: F dan E tidak buka/tidak naik (tiada jarak baharu).
	_pemain.global_position = Vector2(900.0, 900.0)
	await _tunggu(180)
	kapal.call("_segarkan_butang")
	await _tunggu(60)
	_semak(not kapal._butang_inventori.visible and not kapal._butang_board.visible,
		"Kapal: butang Ship Inventory & Board tersembunyi di luar jarak")
	await _tekan(KEY_F)
	await _tunggu(80)
	_semak(not kapal._panel_inventori.visible,
		"F: Ship Inventory tidak dibuka di luar jarak interaksi")
	await _tekan(KEY_E)
	await _tunggu(100)
	_semak(not bool(kapal.get("_dipandu")) and not _pemain.is_in_group("DalamKapal"),
		"E: tidak naik kapal di luar jarak interaksi sedia ada")
	# E naik/turun kapal sama seperti butang Board/Exit sedia ada.
	_pemain.global_position = kapal.global_position + Vector2(20.0, 0.0)
	await _tunggu(180)
	kapal.call("_segarkan_butang")
	await _tunggu(60)
	_semak(kapal._butang_board.visible and not kapal._butang_board.disabled,
		"Kapal: butang Board sedia bila pemain dekat")
	await _tekan(KEY_E)
	await _tunggu(400)
	_semak(bool(kapal.get("_dipandu")) and _pemain.is_in_group("DalamKapal")
			and not bool(kapal.get("_sedang_board")),
		"E: naik kapal sama seperti butang Board")
	await _tekan(KEY_E)
	await _tunggu(450)
	_semak(not bool(kapal.get("_dipandu")) and not _pemain.is_in_group("DalamKapal")
			and not bool(kapal.get("_sedang_board")) and _pemain.visible,
		"E: tekan E semula turun kapal sama seperti butang Exit")
	# Tekan E lagi untuk naik semula; ujian I & 1 diteruskan dalam kapal.
	await _tekan(KEY_E)
	await _tunggu(400)
	_semak(bool(kapal.get("_dipandu")) and _pemain.is_in_group("DalamKapal")
			and not bool(kapal.get("_sedang_board")),
		"E: tekan E lagi naik semula kapal")
	kapal.call("_segarkan_butang")
	await _tunggu(60)
	await _tekan(KEY_I)
	await _tunggu(100)
	_semak(kapal._panel_inventori.visible, "I: semasa dalam kapal buka Ship Inventory")
	await _tekan(KEY_I)
	await _tunggu(80)
	_semak(not kapal._panel_inventori.visible, "I: tekan I semula tutup Ship Inventory")
	_semak(kapal._butang_railgun.visible and not kapal._butang_railgun.disabled,
		"Kapal: butang activate railgun tersedia semasa memandu")
	var rail_awal: bool = bool(kapal.get("_railgun_aktif"))
	await _tekan(KEY_1)
	await _tunggu(80)
	_semak(bool(kapal.get("_railgun_aktif")) != rail_awal,
		"1: togol railgun sama seperti butang activate")
	await _tekan(KEY_1)
	await _tunggu(80)
	_semak(bool(kapal.get("_railgun_aktif")) == rail_awal,
		"1: tekan 1 semula pulihkan railgun")
	# Bila panel inventory terbuka, 1 tidak mencetuskan senjata.
	await _tekan(KEY_I)
	await _tunggu(80)
	var rail_sebelum: bool = bool(kapal.get("_railgun_aktif"))
	await _tekan(KEY_1)
	await _tunggu(60)
	_semak(bool(kapal.get("_railgun_aktif")) == rail_sebelum,
		"1: tidak aktifkan senjata semasa panel inventory terbuka")
	await _tekan(KEY_ESCAPE)
	await _tunggu(60)
	# F tidak buka UI dunia semasa dalam kapal.
	await _tekan(KEY_F)
	await _tunggu(60)
	_semak(not kapal._panel_inventori.visible,
		"F: tiada UI dunia dibuka semasa pemain dalam kapal")
	kapal.queue_free()
	await _tunggu(100)

	# Mining Ship: 1 togol drill (Mining Tool) sedia ada.
	var lombong = MINING_SCENE.instantiate()
	add_child(lombong)
	lombong.global_position = _pemain.global_position
	lombong._dipandu = true
	lombong._pemain = _pemain
	await _tunggu(180)
	lombong.call("_segarkan_butang")
	await _tunggu(60)
	_semak(lombong._butang_lombong != null and lombong._butang_lombong.visible,
		"Mining Ship: butang Mining Tool tersedia semasa memandu")
	var alat_awal: bool = bool(lombong.get("_alat_aktif"))
	await _tekan(KEY_1)
	await _tunggu(80)
	_semak(bool(lombong.get("_alat_aktif")) != alat_awal,
		"1: togol drill Mining Ship sama seperti butang Mining Tool")
	await _tekan(KEY_1)
	await _tunggu(80)
	_semak(bool(lombong.get("_alat_aktif")) == alat_awal,
		"1: tekan 1 semula pulihkan drill")
	lombong.queue_free()
	await _tunggu(60)

	# Pastikan kunci yang tidak berkaitan tidak mengubah panel.
	_semak(not _ui.visible, "Keadaan akhir: tiada panel inventori tertutup yang terbuka semula")
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
