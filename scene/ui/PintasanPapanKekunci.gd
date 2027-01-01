extends Node

## Pintasan papan kekunci untuk pemain PC sahaja (SP dan MP).
##
## Hanya InputEventKey dikendalikan; sentuhan dan tetikus sedia ada tidak
## berubah. Pintasan:
##   I      : togol Player Inventory (jalan kaki) atau Ship Inventory (dalam kapal)
##   F      : togol UI interaksi terdekat (perabot/konsol/Storage/beg/kapal)
##   E      : togol Board/Exit kapal (syarat butang Board sedia ada)
##   M      : buka/tutup peta (client-side, tiada pause)
##   1      : togol senjata/drill kapal (butang activate sedia ada)
##   Tab    : tukar tab inventory semasa panel inventory terbuka
##   Kiri   : halaman sebelumnya dalam inventory yang ada butang < >
##   Kanan  : halaman seterusnya dalam inventory yang ada butang < >
##   Esc    : tutup panel paling atas; bila tiada panel, togol Main Menu
##            (tidak menyentuh pause/dialog modal lain)

const KUMPULAN_INTERAKSI: Array[String] = [
	"Furniture", "Storage", "Turret", "Smelter", "Kitchen", "StesenCas",
	"ResearchTable", "SolarModule", "PowerInverter", "SpaceFactory",
	"BegBarang", "Spaceship",
]

var aktif: bool = true
var _f_sasaran: Node = null
var _f_jenis: String = ""

func _ready() -> void:
	# Kekal menerima Esc untuk menutup Main Menu yang membekukan SceneTree.
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not is_in_group("PintasanPapanKekunci"):
		add_to_group("PintasanPapanKekunci")

func _input(event: InputEvent) -> void:
	if not aktif or not is_inside_tree():
		return
	var kunci := event as InputEventKey
	if kunci == null or not kunci.pressed or kunci.echo:
		return
	# Jangan rebut pintasan dengan modifier atau semasa menaip dalam LineEdit.
	if kunci.ctrl_pressed or kunci.alt_pressed or kunci.meta_pressed or kunci.shift_pressed:
		return
	if _teks_sedang_menaip():
		return
	var kod: int = kunci.keycode if kunci.keycode != 0 else kunci.physical_keycode
	if LapisanPanelUI.ui_dikunci(self):
		# Semasa mati: tiada pintasan UI (I/F/M/E/1/Tab/anak panah), Esc ditelan
		# supaya tiada panel/Main Menu boleh dibuka. Butang Respawn guna GUI.
		if kod == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
		return
	if kod == KEY_ESCAPE:
		# Esc ada laluan sendiri: panel -> tutup, tiada panel -> Main Menu.
		if _esc():
			get_viewport().set_input_as_handled()
		return
	if kod == KEY_M:
		# M tutup peta walaupun peta ialah modal lain; bila peta tertutup,
		# jangan ganggu dialog, menu atau pause yang sedang dibuka.
		if (_peta_terbuka() or not _ada_modal_lain()) and _togol_peta_host():
			get_viewport().set_input_as_handled()
		return
	if _ada_modal_lain():
		return
	var ditangani: bool = false
	match kod:
		KEY_I:
			ditangani = _togol_inventori()
		KEY_F:
			ditangani = _buka_interaksi_terdekat()
		KEY_E:
			ditangani = _togol_kapal()
		KEY_1, KEY_KP_1:
			ditangani = _aktifkan_senjata_kapal()
		KEY_TAB:
			ditangani = _tukar_tab_inventori()
		KEY_LEFT:
			ditangani = _tukar_halaman(-1)
		KEY_RIGHT:
			ditangani = _tukar_halaman(1)
	if ditangani:
		get_viewport().set_input_as_handled()

func _teks_sedang_menaip() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit or f is TextEdit

## Menu modal lain (pause/SaveMenu, dialog, peta) tidak boleh diganggu.
func _ada_modal_lain() -> bool:
	var pokok := get_tree()
	if pokok == null:
		return true
	if pokok.paused:
		return true
	if _dialog_sahkan_terbuka():
		return true
	if _menu_save_terbuka() != null:
		return true
	return _peta_terbuka()

func _dialog_sahkan_terbuka() -> bool:
	if not is_inside_tree():
		return false
	for nod in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var kanvas := nod as CanvasLayer
		if kanvas != null and is_instance_valid(kanvas) and kanvas.visible \
				and str(kanvas.name) == "DialogSahkan":
			return true
	return false

func _peta_terbuka() -> bool:
	if not is_inside_tree():
		return false
	var akar := get_tree().current_scene
	if akar != null and akar.has_method("get"):
		var peta = akar.get("peta")
		if peta != null and is_instance_valid(peta):
			if peta.has_method("terbuka") and bool(peta.call("terbuka")):
				return true
	return false


func _togol_peta_host() -> bool:
	if not is_inside_tree():
		return false
	var hos: Node = null
	var n: Node = get_parent()
	while n != null:
		if n.has_method("_togol_peta"):
			hos = n
			break
		n = n.get_parent()
	if hos == null and get_tree().current_scene != null \
			and get_tree().current_scene.has_method("_togol_peta"):
		hos = get_tree().current_scene
	if hos == null:
		return false
	hos.call("_togol_peta")
	return true

func _menu_save_terbuka() -> SaveMenu:
	if not is_inside_tree():
		return null
	for nod in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var menu := nod as SaveMenu
		if menu != null and is_instance_valid(menu) and menu.visible:
			return menu
	return null

## Hanya skrin hub MENU (bukan senarai Save/Load, Server Info atau dialog).
func _ialah_hub_menu(menu: SaveMenu) -> bool:
	if menu == null or not is_instance_valid(menu):
		return false
	if int(menu.mod_semasa) != SaveMenu.MOD_MENU:
		return false
	var dialog = menu.get("_lapis_dialog")
	if dialog is CanvasItem and (dialog as CanvasItem).visible:
		return false
	var hub = menu.get("_hub")
	return hub is CanvasItem and (hub as CanvasItem).is_visible_in_tree()

func _tutup_menu_hub(menu: SaveMenu) -> bool:
	if menu == null or not is_instance_valid(menu):
		return false
	if menu.has_method("_tutup"):
		menu.call("_tutup")
		return true
	menu.queue_free()
	return true

func _hos_menu() -> Node:
	var n: Node = get_parent()
	while n != null:
		if n.has_method("_buka_menu_game"):
			return n
		n = n.get_parent()
	if is_inside_tree() and get_tree().current_scene != null \
			and get_tree().current_scene.has_method("_buka_menu_game"):
		return get_tree().current_scene
	return null

func _buka_menu_utama() -> bool:
	if LapisanPanelUI.ui_dikunci(self):
		return false
	var hos := _hos_menu()
	if hos == null:
		return false
	hos.call("_buka_menu_game")
	return true

## Esc: panel paling atas ditutup dahulu (tingkah laku sedia ada). Bila tiada
## panel, Esc togol Main Menu. Pause/dialog tidak diganggu; peta ditutup Esc.
func _esc() -> bool:
	if not is_inside_tree():
		return false
	if _dialog_sahkan_terbuka() or _peta_terbuka():
		return false
	var menu := _menu_save_terbuka()
	if menu != null:
		if menu.has_method("kembali_dari_tetapan") and bool(menu.call("kembali_dari_tetapan")):
			return true
		if _ialah_hub_menu(menu):
			return _tutup_menu_hub(menu)
		return false
	if _ada_modal_lain():
		return false
	if _tutup_panel_terbuka():
		return true
	# Jangan buka Main Menu di belakang UI dunia lain yang masih kelihatan.
	if KetukanDunia.ada_ui_terbuka(self, true):
		return false
	return _buka_menu_utama()

func _pemain_tempatan() -> Node2D:
	if not is_inside_tree():
		return null
	var pertama: Node2D = null
	for p in get_tree().get_nodes_in_group("Player"):
		if not is_instance_valid(p) or not (p is Node2D):
			continue
		if bool(p.get_meta("local", false)):
			return p as Node2D
		if pertama == null:
			pertama = p as Node2D
	return pertama

func _dalam_kapal(pemain: Node2D) -> bool:
	if pemain == null or not is_instance_valid(pemain):
		return false
	return pemain.is_in_group("DalamKapal") \
		or bool(pemain.get_meta("dalam_kapal", false))

func _kapal_dipandu() -> Node:
	if not is_inside_tree():
		return null
	for nod in get_tree().get_nodes_in_group("Spaceship"):
		if nod == null or not is_instance_valid(nod):
			continue
		if bool(nod.get_meta("dari_server", false)):
			continue
		if nod.has_method("dipandu") and bool(nod.call("dipandu")):
			return nod
	return null

func _ui_inventori_pemain() -> Control:
	if not is_inside_tree():
		return null
	for nod in get_tree().get_nodes_in_group("PlayerInventoryHUD"):
		if is_instance_valid(nod) and nod is PlayerInventoryUI:
			return nod as Control
	for nod in get_tree().get_nodes_in_group("UI_Dunia"):
		if is_instance_valid(nod) and nod is PlayerInventoryUI:
			return nod as Control
	return null

## I: Player Inventory semasa jalan kaki, Ship Inventory semasa dalam kapal.
func _togol_inventori() -> bool:
	if LapisanPanelUI.ui_dikunci(self):
		return false
	var pemain := _pemain_tempatan()
	if _dalam_kapal(pemain):
		var kapal := _kapal_dipandu()
		if kapal == null or not kapal.has_method("_togol_panel_inventori"):
			return false
		kapal.call("_togol_panel_inventori")
		return true
	var ui := _ui_inventori_pemain()
	if ui == null:
		return false
	if ui.has_method("togol_inventori"):
		return bool(ui.call("togol_inventori"))
	if ui.visible:
		ui.visible = false
		return true
	if ui.has_method("show_inventory"):
		ui.call("show_inventory")
	else:
		ui.visible = true
	return true

func _semua_nod_interaksi() -> Array:
	var hasil: Array = []
	if not is_inside_tree():
		return hasil
	var dilihat: Dictionary = {}
	for g in KUMPULAN_INTERAKSI:
		for nod in get_tree().get_nodes_in_group(g):
			if nod == null or not is_instance_valid(nod) or not nod.is_inside_tree():
				continue
			var id := nod.get_instance_id()
			if dilihat.has(id):
				continue
			dilihat[id] = true
			hasil.append(nod)
	return hasil

func _jarak_ke(nod: Node, pemain: Node2D) -> float:
	if pemain == null or not is_instance_valid(pemain):
		return INF
	if nod.is_in_group("SpaceFactory") and nod.has_method("_jarak_pemain"):
		return float(nod.call("_jarak_pemain"))
	if nod is Node2D:
		return (nod as Node2D).global_position.distance_to(pemain.global_position)
	return INF

## Calon interaksi yang berada dalam jarak sedia ada (player_dekat, butang
## interaksi kelihatan, konsol menyala). Jarak baharu tidak ditambah.
func _calon_interaksi(nod: Node, pemain: Node2D) -> Dictionary:
	if nod.is_in_group("BegBarang"):
		var panel = nod.get("_panel")
		if panel is CanvasItem and (panel as CanvasItem).visible:
			return {"jenis": "beg", "jarak": _jarak_ke(nod, pemain)}
		var butang = nod.get("_butang")
		if butang is Button and (butang as Button).visible:
			return {"jenis": "beg", "jarak": _jarak_ke(nod, pemain)}
		# Dengan HUD kanan bersatu, butang beg sendiri disembunyikan; guna
		# flag jarak/UI yang sama supaya pintasan F kekal berfungsi.
		if bool(nod.get("_ui_dekat")) and bool(nod.get("_ui_terdekat")) \
				and not bool(nod.get("_ui_dalam_kapal")) \
				and not bool(nod.get("_ui_terbuka")):
			return {"jenis": "beg", "jarak": _jarak_ke(nod, pemain)}
		return {}
	if nod.is_in_group("Spaceship"):
		if bool(nod.get_meta("dari_server", false)):
			return {}
		if nod.has_method("dipandu") and bool(nod.call("dipandu")):
			return {}
		var butang_inv = nod.get("_butang_inventori")
		if butang_inv is Button and (butang_inv as Button).visible:
			return {"jenis": "kapal", "jarak": _jarak_ke(nod, pemain)}
		# Dengan HUD kanan bersatu, set kapal banyak tersembunyi semasa
		# berjalan dekat kapal; guna flag jarak/UI yang sama.
		var rosak: bool = bool(nod.get("_rosak"))
		if bool(nod.get("_ui_terdekat")) and not bool(nod.get("_ui_terbuka")) \
				and not bool(nod.get("_ui_dalam_kilang")) \
				and (bool(nod.get("_ui_dekat_scrap")) if rosak else bool(nod.get("_ui_dekat"))):
			return {"jenis": "kapal", "jarak": _jarak_ke(nod, pemain)}
		return {}
	if nod.is_in_group("SpaceFactory"):
		if not bool(nod.get("menyala")):
			return {}
		var menu_k = nod.get("_menu")
		if menu_k is CanvasItem and (menu_k as CanvasItem).visible:
			return {}
		return {"jenis": "konsol", "jarak": _jarak_ke(nod, pemain)}
	if nod.has_method("_on_area_input_event"):
		var menu = nod.get("menu_ui")
		if not (menu is CanvasItem) or (menu as CanvasItem).visible:
			return {}
		if not bool(nod.get("player_dekat")):
			return {}
		return {"jenis": "menu", "jarak": _jarak_ke(nod, pemain)}
	return {}

## F: buka UI interaksi terdekat dalam jarak interact sedia ada; tekan F
## semula menutup UI yang sama.
func _buka_interaksi_terdekat() -> bool:
	if LapisanPanelUI.ui_dikunci(self):
		return false
	if _f_sasaran != null and is_instance_valid(_f_sasaran) \
			and _ui_sasaran_terbuka(_f_sasaran, _f_jenis):
		if _tutup_sasaran_interaksi(_f_sasaran, _f_jenis):
			_f_sasaran = null
			_f_jenis = ""
			return true
	_f_sasaran = null
	_f_jenis = ""
	if KetukanDunia.ada_ui_terbuka(self, true):
		return false
	var pemain := _pemain_tempatan()
	if pemain == null or _dalam_kapal(pemain):
		return false
	# F pada tangga kawasan TheAquaHusk: Go down / Go up.
	for tangga in get_tree().get_nodes_in_group("TanggaAqua"):
		if tangga != null and is_instance_valid(tangga) \
				and tangga.has_method("minta_interaksi") \
				and tangga.has_method("_boleh_interaksi") \
				and bool(tangga.call("_boleh_interaksi", pemain)):
			tangga.call("minta_interaksi", pemain)
			return true
	var terdekat: Node = null
	var jenis: String = ""
	var jarak_terdekat: float = INF
	for nod in _semua_nod_interaksi():
		var calon: Dictionary = _calon_interaksi(nod, pemain)
		if calon.is_empty():
			continue
		var jarak: float = float(calon.get("jarak", INF))
		if jarak < jarak_terdekat:
			jarak_terdekat = jarak
			terdekat = nod
			jenis = str(calon.get("jenis", ""))
	if terdekat == null:
		return false
	var berjaya: bool = false
	match jenis:
		"beg":
			if terdekat.has_method("_togol_panel"):
				terdekat.call("_togol_panel")
				berjaya = true
		"kapal":
			if terdekat.has_method("_togol_panel_inventori"):
				terdekat.call("_togol_panel_inventori")
				berjaya = true
		"konsol":
			if terdekat.has_method("_buka_menu"):
				terdekat.call("_buka_menu")
				berjaya = true
		"menu":
			if terdekat.has_method("_on_area_input_event"):
				var sentuhan := InputEventScreenTouch.new()
				sentuhan.index = 0
				sentuhan.position = Vector2.ZERO
				sentuhan.pressed = true
				KetukanDunia.lupakan_tindakan()
				terdekat.call("_on_area_input_event", get_viewport(), sentuhan, 0)
				berjaya = true
	if berjaya:
		_f_sasaran = terdekat
		_f_jenis = jenis
	return berjaya

func _ui_sasaran_terbuka(nod: Node, jenis: String) -> bool:
	if nod == null or not is_instance_valid(nod):
		return false
	match jenis:
		"beg":
			var panel_beg = nod.get("_panel")
			return panel_beg is CanvasItem and (panel_beg as CanvasItem).is_visible_in_tree()
		"kapal":
			var panel_kapal = nod.get("_panel_inventori")
			return panel_kapal is CanvasItem and (panel_kapal as CanvasItem).is_visible_in_tree()
		"konsol":
			var menu_konsol = nod.get("_menu")
			return menu_konsol is CanvasItem and (menu_konsol as CanvasItem).is_visible_in_tree()
		"menu":
			var menu_nod = nod.get("menu_ui")
			return menu_nod is CanvasItem and (menu_nod as CanvasItem).is_visible_in_tree()
	return false

func _tutup_sasaran_interaksi(nod: Node, jenis: String) -> bool:
	if nod == null or not is_instance_valid(nod):
		return false
	match jenis:
		"beg":
			if nod.has_method("_togol_panel"):
				nod.call("_togol_panel")
				return true
		"kapal":
			if nod.has_method("_togol_panel_inventori"):
				nod.call("_togol_panel_inventori")
				return true
		"konsol", "menu":
			return _tutup_menu_nod(nod)
	return false

func _butang_board_boleh(kapal: Node) -> bool:
	var butang = kapal.get("_butang_board")
	return butang is Button and (butang as Button).visible and not (butang as Button).disabled

## E: sama seperti menekan butang Board/Exit sedia ada. Hanya bertindak bila
## butang itu kelihatan dan aktif (dekat kapal, bukan dalam kapal lain, dll.).
## Tiada jarak baharu ditambah; jarak ikut JARAK_DEKAT sedia ada.
func _togol_kapal() -> bool:
	if LapisanPanelUI.ui_dikunci(self):
		return false
	if not is_inside_tree():
		return false
	var pemain := _pemain_tempatan()
	if pemain == null:
		return false
	if KetukanDunia.ada_ui_terbuka(self, true):
		return false
	if _dalam_kapal(pemain):
		var kapal := _kapal_dipandu()
		if kapal == null or not kapal.has_method("_togol_board") \
				or not _butang_board_boleh(kapal):
			return false
		kapal.call("_togol_board")
		return true
	var terdekat: Node = null
	var jarak_terdekat: float = INF
	for nod in get_tree().get_nodes_in_group("Spaceship"):
		if nod == null or not is_instance_valid(nod) or not nod.is_inside_tree():
			continue
		if bool(nod.get_meta("dari_server", false)):
			continue
		if not nod.has_method("_togol_board") or not _butang_board_boleh(nod):
			continue
		var jarak: float = _jarak_ke(nod, pemain)
		if jarak < jarak_terdekat:
			jarak_terdekat = jarak
			terdekat = nod
	if terdekat == null:
		return false
	terdekat.call("_togol_board")
	return true

## 1: aktifkan drill/turret/senjata kapal melalui fungsi butang sedia ada.
func _aktifkan_senjata_kapal() -> bool:
	if LapisanPanelUI.ui_dikunci(self):
		return false
	var pemain := _pemain_tempatan()
	if pemain == null or not _dalam_kapal(pemain):
		return false
	if KetukanDunia.ada_ui_terbuka(self, true):
		return false
	var kapal := _kapal_dipandu()
	if kapal == null:
		return false
	var butang_rail = kapal.get("_butang_railgun")
	if butang_rail is Button and (butang_rail as Button).visible \
			and not (butang_rail as Button).disabled \
			and kapal.has_method("_togol_railgun"):
		kapal.call("_togol_railgun")
		return true
	var butang_lombong = kapal.get("_butang_lombong")
	if butang_lombong is Button and (butang_lombong as Button).visible \
			and not (butang_lombong as Button).disabled \
			and kapal.has_method("_togol_alat_lombong"):
		kapal.call("_togol_alat_lombong")
		return true
	return false

## Tab: tukar tab inventory hanya semasa panel inventory berkenaan terbuka.
func _tukar_tab_inventori() -> bool:
	var ui := _ui_inventori_pemain()
	if ui != null and ui.visible:
		if ui.has_method("tukar_tab_pintasan"):
			return bool(ui.call("tukar_tab_pintasan"))
		return false
	if not is_inside_tree():
		return false
	for nod in get_tree().get_nodes_in_group("UI_Dunia"):
		if not is_instance_valid(nod) or not (nod is CanvasItem):
			continue
		if not (nod as CanvasItem).visible:
			continue
		if str(nod.get("mod_sumber")) == "kapal" and nod.has_method("tukar_tab_pintasan"):
			return bool(nod.call("tukar_tab_pintasan"))
	return false

## Kiri/kanan: halaman prev/next dalam inventory yang ada butang < >.
func _tukar_halaman(langkah: int) -> bool:
	var ui := _ui_inventori_pemain()
	if ui != null and ui.visible:
		var panel = ui.get("_panel")
		if panel != null and is_instance_valid(panel) and panel.has_method("tukar_halaman_pintasan"):
			return bool(panel.call("tukar_halaman_pintasan", langkah))
		return false
	if not is_inside_tree():
		return false
	for nod in get_tree().get_nodes_in_group("UI_Dunia"):
		if not is_instance_valid(nod) or not (nod is CanvasItem):
			continue
		if not (nod as CanvasItem).visible:
			continue
		if nod.has_method("tukar_halaman_pintasan"):
			return bool(nod.call("tukar_halaman_pintasan", langkah))
	for nod in _semua_nod_interaksi():
		if not nod.has_method("tukar_halaman_pintasan"):
			continue
		var menu = nod.get("menu_ui")
		if menu is CanvasItem and (menu as CanvasItem).visible:
			return bool(nod.call("tukar_halaman_pintasan", langkah))
	return false

## Esc: tutup panel yang sedang terbuka sahaja.
func _tutup_panel_terbuka() -> bool:
	var ui := _ui_inventori_pemain()
	if ui != null and ui.visible:
		ui.visible = false
		if ui.has_method("_kosongkan_info"):
			ui.call("_kosongkan_info")
		return true
	if not is_inside_tree():
		return false
	for nod in get_tree().get_nodes_in_group("UI_Dunia"):
		if not is_instance_valid(nod) or not (nod is CanvasItem):
			continue
		if not (nod as CanvasItem).visible:
			continue
		if nod.has_method("_on_tutup"):
			nod.call("_on_tutup")
		else:
			(nod as CanvasItem).visible = false
		if is_instance_valid(nod) and (nod as CanvasItem).visible:
			(nod as CanvasItem).visible = false
		return true
	for nod in _semua_nod_interaksi():
		if _tutup_menu_nod(nod):
			return true
	return false

func _tutup_menu_nod(nod: Node) -> bool:
	if nod.is_in_group("SpaceFactory"):
		var menu_k = nod.get("_menu")
		if menu_k is CanvasItem and (menu_k as CanvasItem).visible:
			if nod.has_method("_tutup_menu"):
				nod.call("_tutup_menu")
			else:
				(menu_k as CanvasItem).visible = false
			if (menu_k as CanvasItem).visible:
				(menu_k as CanvasItem).visible = false
			return true
		return false
	var menu = nod.get("menu_ui")
	if not (menu is CanvasItem) or not (menu as CanvasItem).visible:
		return false
	if nod.has_method("_on_butang_tutup_pressed"):
		nod.call("_on_butang_tutup_pressed")
	else:
		(menu as CanvasItem).visible = false
	if (menu as CanvasItem).visible:
		(menu as CanvasItem).visible = false
	return true
