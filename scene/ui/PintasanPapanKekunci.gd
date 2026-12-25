extends Node

## Pintasan papan kekunci untuk pemain PC sahaja (SP dan MP).
##
## Hanya InputEventKey dikendalikan; sentuhan dan tetikus sedia ada tidak
## berubah. Pintasan:
##   I      : buka/tutup Player Inventory (jalan kaki) atau Ship Inventory (dalam kapal)
##   F      : buka UI interaksi terdekat (perabot/konsol/Storage/beg/kapal)
##   1      : aktifkan senjata/drill kapal (butang activate sedia ada)
##   Tab    : tukar tab inventory semasa panel inventory terbuka
##   Kiri   : halaman sebelumnya dalam inventory yang ada butang < >
##   Kanan  : halaman seterusnya dalam inventory yang ada butang < >
##   Esc    : tutup panel yang sedang terbuka (tidak menyentuh pause/menu lain)

const KUMPULAN_INTERAKSI: Array[String] = [
	"Furniture", "Storage", "Turret", "Smelter", "Kitchen", "StesenCas",
	"ResearchTable", "SolarModule", "PowerInverter", "SpaceFactory",
	"BegBarang", "Spaceship",
]

var aktif: bool = true

func _ready() -> void:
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
	if _teks_sedang_menaip() or _ada_modal_lain():
		return
	var kod: int = kunci.keycode if kunci.keycode != 0 else kunci.physical_keycode
	var ditangani: bool = false
	match kod:
		KEY_I:
			ditangani = _togol_inventori()
		KEY_F:
			ditangani = _buka_interaksi_terdekat()
		KEY_1, KEY_KP_1:
			ditangani = _aktifkan_senjata_kapal()
		KEY_TAB:
			ditangani = _tukar_tab_inventori()
		KEY_LEFT:
			ditangani = _tukar_halaman(-1)
		KEY_RIGHT:
			ditangani = _tukar_halaman(1)
		KEY_ESCAPE:
			ditangani = _tutup_panel_terbuka()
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
	for nod in pokok.root.find_children("*", "CanvasLayer", true, false):
		var kanvas := nod as CanvasLayer
		if kanvas == null or not is_instance_valid(kanvas) or not kanvas.visible:
			continue
		if kanvas is SaveMenu or str(kanvas.name) == "DialogSahkan":
			return true
	var akar := pokok.current_scene
	if akar != null and akar.has_method("get"):
		var peta = akar.get("peta")
		if peta != null and is_instance_valid(peta):
			if peta.has_method("terbuka") and bool(peta.call("terbuka")):
				return true
	return false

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
		return {}
	if nod.is_in_group("Spaceship"):
		if bool(nod.get_meta("dari_server", false)):
			return {}
		if nod.has_method("dipandu") and bool(nod.call("dipandu")):
			return {}
		var butang_inv = nod.get("_butang_inventori")
		if butang_inv is Button and (butang_inv as Button).visible:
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

## F: buka UI interaksi terdekat dalam jarak interact sedia ada.
func _buka_interaksi_terdekat() -> bool:
	if KetukanDunia.ada_ui_terbuka(self, true):
		return false
	var pemain := _pemain_tempatan()
	if pemain == null or _dalam_kapal(pemain):
		return false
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
	match jenis:
		"beg":
			if terdekat.has_method("_togol_panel"):
				terdekat.call("_togol_panel")
				return true
		"kapal":
			if terdekat.has_method("_togol_panel_inventori"):
				terdekat.call("_togol_panel_inventori")
				return true
		"konsol":
			if terdekat.has_method("_buka_menu"):
				terdekat.call("_buka_menu")
				return true
		"menu":
			if terdekat.has_method("_on_area_input_event"):
				var sentuhan := InputEventScreenTouch.new()
				sentuhan.index = 0
				sentuhan.position = Vector2.ZERO
				sentuhan.pressed = true
				KetukanDunia.lupakan_tindakan()
				terdekat.call("_on_area_input_event", get_viewport(), sentuhan, 0)
				return true
	return false

## 1: aktifkan drill/turret/senjata kapal melalui fungsi butang sedia ada.
func _aktifkan_senjata_kapal() -> bool:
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
