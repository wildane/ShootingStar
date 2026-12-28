class_name LapisanPanelUI
extends RefCounted

## Satu tempat kawalan lapisan untuk semua panel UI dan popup dunia.
##
## Semua panel UI (inventori pemain, kapal, beg, Storage, menu perabot, kilang,
## kad rancangan, menu threat) diletakkan dalam lapisan CanvasLayer yang sama,
## iaitu LAPIS_PANEL. Lapisan ini berada di atas HUD dunia dan popup terapung
## (z_index 50..105 dalam CanvasLayer world layer 1).
##
## Popup dunia seperti "+1 ...", nama pemain, bar HP mob dan nombor damage
## didaftarkan dalam kumpulan PopupDunia. Bila mana-mana panel UI kelihatan,
## popup itu disembunyikan (termasuk popup baharu yang lahir semasa panel
## terbuka). Bila semua panel ditutup, popup yang masih hidup dipaparkan
## semula tanpa mengubah animasi, jumlah atau masanya.
##
## Dialog pengesahan dan notis kekal di lapisan lebih tinggi (LAPIS_DIALOG)
## supaya dialog sentiasa di atas panel.

const LAPIS_PANEL: int = 200
const LAPIS_DIALOG: int = 300
## Penghadang input UI mati: di atas panel (200) dan SaveMenu (250),
## tetapi di bawah pop-up Respawn (LAPIS_DIALOG = 300).
const LAPIS_PENGHADANG_MATI: int = 260
const NAMA_PENGHADANG_MATI: StringName = &"KunciInputUIMati"
const GRUP_PENGHADANG_MATI: StringName = &"KunciInputUIMati"
const META_UI_MATI: StringName = &"ui_mati_dikunci"
const GRUP_PANEL: StringName = &"PanelUI_Lapisan"
const GRUP_POPUP: StringName = &"PopupDunia"
const GRUP_MENU_UI: StringName = &"MenuUI_LapisanPanelUI"
const META_PANEL: StringName = &"lapisan_panel_ui"
const META_POPUP: StringName = &"disembunyi_panel_ui"

static var _bingkai_panel: int = -1
static var _nilai_panel: bool = false
static var _pokok_menu: SceneTree = null


## Node kecil pemantau keterlihatan panel. Menjadi anak panel supaya ikut
## dibuang bersama panel dan sambungan isyarat ditutup secara automatik.
class Pemantau extends Node:
	var panel: CanvasItem = null

	func _bila_berubah() -> void:
		if is_instance_valid(panel) and panel.is_inside_tree():
			LapisanPanelUI.kemas_kini_popup(panel.get_tree(), true)


## Kawalan penuh skrin lutsinar yang menelan semua input GUI (mouse/sentuh)
## semasa pemain mati. Ia berada di atas semua panel/HUD tetapi di bawah
## pop-up Respawn supaya butang Respawn tetap boleh ditekan.
class PenghadangInputMati extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if not gui_input.is_connected(_telan):
			gui_input.connect(_telan)

	func _telan(_event: InputEvent) -> void:
		accept_event()


## Tetapkan CanvasLayer panel ke lapisan panel UI yang sama.
static func guna_lapis(lapis: CanvasLayer) -> CanvasLayer:
	if lapis != null and is_instance_valid(lapis):
		lapis.layer = LAPIS_PANEL
	return lapis


static func _pokok_dari(sumber) -> SceneTree:
	if sumber is SceneTree:
		return sumber as SceneTree
	if sumber is Node and is_instance_valid(sumber) and (sumber as Node).is_inside_tree():
		return (sumber as Node).get_tree()
	return null


static func _daftar_menu_ui(nod: Node) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	if not (nod is Control) or str(nod.name) != "MenuUI":
		return
	if not nod.is_in_group(GRUP_MENU_UI):
		nod.add_to_group(GRUP_MENU_UI)


static func _bila_node_ditambah(nod: Node) -> void:
	_daftar_menu_ui(nod)


static func _bila_node_dinamakan(nod: Node) -> void:
	_daftar_menu_ui(nod)


## Daftarkan semua MenuUI sedia ada sekali dan ikut node baharu melalui
## isyarat pokok, supaya semakan panel tidak perlu traverse seluruh pokok.
static func _pastikan_menu_didaftar(pokok: SceneTree) -> void:
	if pokok == null or _pokok_menu == pokok:
		return
	_pokok_menu = pokok
	if pokok.root != null:
		for nod in pokok.root.find_children("MenuUI", "Control", true, false):
			_daftar_menu_ui(nod)
	if not pokok.node_added.is_connected(_bila_node_ditambah):
		pokok.node_added.connect(_bila_node_ditambah)
	if not pokok.node_renamed.is_connected(_bila_node_dinamakan):
		pokok.node_renamed.connect(_bila_node_dinamakan)


static func _pemilik_kunci(pokok: SceneTree) -> Node:
	if pokok == null:
		return null
	if pokok.current_scene != null and is_instance_valid(pokok.current_scene):
		return pokok.current_scene
	return pokok.root


## Benar bila UI pemain sedang dikunci kerana pemain mati (SP dan MP).
static func ui_dikunci(sumber) -> bool:
	var pokok := _pokok_dari(sumber)
	if pokok == null:
		return false
	var pemilik := _pemilik_kunci(pokok)
	return pemilik != null and bool(pemilik.get_meta(META_UI_MATI, false))


## Kunci semua UI serta-merta bila pemain mati: tutup semua panel yang terbuka,
## termasuk menu perabot, beg, peta, SaveMenu dan dialog, kemudian pasang
## penghadang input penuh skrin. Laluan mati/respawn SP dan MP memanggil ini.
static func kunci_ui_mati(dari) -> void:
	var pokok := _pokok_dari(dari)
	if pokok == null:
		return
	var pemilik := _pemilik_kunci(pokok)
	if pemilik == null:
		return
	pemilik.set_meta(META_UI_MATI, true)
	_tutup_semua_ui(pokok)
	_pasang_penghadang_mati(pokok, pemilik)
	_bingkai_panel = -1
	_nilai_panel = false
	kemas_kini_popup(pokok, true)


## Buka semula UI selepas respawn disahkan (SP atau vital server MP).
static func buka_kunci_ui_mati(dari) -> void:
	var pokok := _pokok_dari(dari)
	if pokok == null:
		return
	var pemilik := _pemilik_kunci(pokok)
	if pemilik != null and pemilik.has_meta(META_UI_MATI):
		pemilik.remove_meta(META_UI_MATI)
	if pokok.root != null and pokok.root.has_meta(META_UI_MATI):
		pokok.root.remove_meta(META_UI_MATI)
	for nod in pokok.get_nodes_in_group(GRUP_PENGHADANG_MATI):
		if nod is Node and is_instance_valid(nod):
			var ibu := nod.get_parent()
			if ibu != null:
				ibu.remove_child(nod)
			nod.queue_free()
	_bingkai_panel = -1
	_nilai_panel = false
	kemas_kini_popup(pokok, true)


static func _pasang_penghadang_mati(pokok: SceneTree, pemilik: Node) -> void:
	if pokok == null or pemilik == null or not is_instance_valid(pemilik):
		return
	for nod in pokok.get_nodes_in_group(GRUP_PENGHADANG_MATI):
		if nod is CanvasLayer and is_instance_valid(nod):
			return
	var lapis := CanvasLayer.new()
	lapis.name = String(NAMA_PENGHADANG_MATI)
	lapis.layer = LAPIS_PENGHADANG_MATI
	lapis.process_mode = Node.PROCESS_MODE_ALWAYS
	lapis.add_to_group(GRUP_PENGHADANG_MATI)
	var halang := PenghadangInputMati.new()
	halang.name = "Halang"
	lapis.add_child(halang)
	if pemilik.is_inside_tree():
		pemilik.add_child(lapis)


static func _tutup_save_menu(menu: SaveMenu) -> void:
	if menu == null or not is_instance_valid(menu):
		return
	menu.visible = false
	var ibu := menu.get_parent()
	if ibu != null and ibu.has_method("_tutup_menu"):
		ibu.call("_tutup_menu")
	else:
		if menu.is_inside_tree() and menu.get_tree() != null:
			menu.get_tree().paused = false
		menu.queue_free()


static func _cari_ibu_penutup(panel: CanvasItem) -> Node:
	if panel == null or not is_instance_valid(panel):
		return null
	var nod := panel.get_parent()
	while nod != null:
		for kaedah in ["_on_butang_tutup_pressed", "_tutup_menu", "tutup_kad", "tutup_menu", "tutup"]:
			if nod.has_method(kaedah):
				return nod
		nod = nod.get_parent()
	return null


static func _tutup_satu_panel(panel: CanvasItem) -> void:
	if panel == null or not is_instance_valid(panel) or not panel.visible:
		return
	if panel is PlayerInventoryUI:
		panel.visible = false
		if panel.has_method("_kosongkan_info"):
			panel.call("_kosongkan_info")
		return
	if panel.has_signal("ditutup") and panel.has_method("_on_tutup"):
		panel.call("_on_tutup")
		if panel.visible:
			panel.visible = false
		return
	if str(panel.name) == "MenuUI":
		var ibu := _cari_ibu_penutup(panel)
		if ibu != null:
			for kaedah in ["_on_butang_tutup_pressed", "_tutup_menu", "tutup_kad", "tutup_menu", "tutup"]:
				if ibu.has_method(kaedah):
					ibu.call(kaedah)
					break
		if panel.visible:
			panel.visible = false
		return
	if panel.has_method("tutup_kad"):
		panel.call("tutup_kad")
	elif panel.has_method("tutup"):
		panel.call("tutup")
	if panel.visible:
		panel.visible = false


static func _kumpul_panel_ui(pokok: SceneTree) -> Array:
	var hasil: Array = []
	var dilihat: Dictionary = {}
	var calon: Array = []
	for kumpulan in [GRUP_PANEL, "UI_Dunia"]:
		for nod in pokok.get_nodes_in_group(kumpulan):
			calon.append(nod)
	_pastikan_menu_didaftar(pokok)
	for nod in pokok.get_nodes_in_group(GRUP_MENU_UI):
		calon.append(nod)
	for nod in calon:
		if nod == null or not is_instance_valid(nod) or not (nod is CanvasItem):
			continue
		var id: int = nod.get_instance_id()
		if dilihat.has(id):
			continue
		dilihat[id] = true
		hasil.append(nod)
	return hasil


static func _tutup_semua_ui(pokok: SceneTree) -> void:
	if pokok == null:
		return
	if pokok.root != null:
		for nod in pokok.root.find_children("*", "CanvasLayer", true, false):
			if nod is SaveMenu and is_instance_valid(nod):
				_tutup_save_menu(nod as SaveMenu)
		for dlg in pokok.root.find_children("DialogSahkan", "", true, false):
			if dlg is CanvasLayer and is_instance_valid(dlg):
				if dlg is CanvasLayer:
					(dlg as CanvasLayer).visible = false
				dlg.queue_free()
	for peta in pokok.get_nodes_in_group("PetaOverlay"):
		if peta != null and is_instance_valid(peta) and peta.has_method("tutup"):
			peta.call("tutup")
	for rancangan in pokok.get_nodes_in_group("RancanganPerabotDiletak"):
		if rancangan != null and is_instance_valid(rancangan) and rancangan.has_method("tutup_kad"):
			rancangan.call("tutup_kad")
	for panel in _kumpul_panel_ui(pokok):
		_tutup_satu_panel(panel as CanvasItem)
	for d in pokok.get_nodes_in_group("DroneDeployer"):
		if d != null and is_instance_valid(d) and d.has_method("tutup_menu"):
			d.call("tutup_menu")
	if pokok.root != null:
		for bs in pokok.root.find_children("BuildSystem", "Control", true, false):
			if bs != null and is_instance_valid(bs) and bs.has_method("tutup_menu_cepat"):
				bs.call("tutup_menu_cepat")
		for bt in pokok.root.find_children("ButangThreat", "Button", true, false):
			if bt != null and is_instance_valid(bt) and bt.has_method("tutup_menu_cepat"):
				bt.call("tutup_menu_cepat")


static func _cari_lapis(panel: CanvasItem) -> CanvasLayer:
	var nod: Node = panel.get_parent()
	while nod != null:
		if nod is CanvasLayer:
			return nod as CanvasLayer
		nod = nod.get_parent()
	return null


## Daftarkan satu panel UI: angkat CanvasLayer induknya ke LAPIS_PANEL dan
## sambung isyarat keterlihatan supaya popup dunia dikemas kini serta-merta.
## paksa = true membenarkan panel tanpa CanvasLayer (ujian headless) tetap
## didaftarkan untuk kawalan popup.
static func daftar_panel(panel: CanvasItem, paksa: bool = false) -> void:
	if panel == null or not is_instance_valid(panel):
		return
	var lapis := _cari_lapis(panel)
	if lapis == null and not paksa:
		return
	# Dialog/notis berada di lapisan modal yang lebih tinggi; jangan turunkan.
	if lapis != null and lapis.layer >= LAPIS_DIALOG:
		return
	if panel.has_meta(META_PANEL):
		return
	panel.set_meta(META_PANEL, true)
	if not panel.is_in_group(GRUP_PANEL):
		panel.add_to_group(GRUP_PANEL)
	if lapis != null:
		guna_lapis(lapis)
	var pemantau := Pemantau.new()
	pemantau.name = "PemantauLapisanUI"
	pemantau.panel = panel
	# Anak dalaman: tidak mengubah susunan/bilangan anak panel sebenar.
	panel.add_child(pemantau, false, Node.INTERNAL_MODE_BACK)
	panel.visibility_changed.connect(pemantau._bila_berubah)
	if lapis != null and lapis.has_signal("visibility_changed"):
		lapis.visibility_changed.connect(pemantau._bila_berubah)
	# Panel mungkin sudah kelihatan semasa didaftarkan.
	pemantau._bila_berubah()


## Benar bila ada panel UI yang sedang kelihatan.
static func panel_terbuka(pokok: SceneTree, segar: bool = false) -> bool:
	if pokok == null:
		return false
	var bingkai := Engine.get_process_frames()
	if not segar and bingkai == _bingkai_panel:
		return _nilai_panel
	_bingkai_panel = bingkai
	_nilai_panel = false
	for nod in pokok.get_nodes_in_group(GRUP_PANEL):
		if nod is CanvasItem and is_instance_valid(nod) and (nod as CanvasItem).is_visible_in_tree():
			_nilai_panel = true
			break
	if not _nilai_panel:
		for nod in pokok.get_nodes_in_group("UI_Dunia"):
			if nod is CanvasItem and is_instance_valid(nod) and (nod as CanvasItem).is_visible_in_tree():
				_nilai_panel = true
				break
	if not _nilai_panel:
		_pastikan_menu_didaftar(pokok)
		for nod in pokok.get_nodes_in_group(GRUP_MENU_UI):
			if nod is CanvasItem and is_instance_valid(nod) and (nod as CanvasItem).is_visible_in_tree():
				_nilai_panel = true
				break
	return _nilai_panel


## Daftarkan popup dunia dalam kumpulan PopupDunia. Bila panel UI sedang
## terbuka, popup terus disembunyikan.
static func daftar_popup(nod: CanvasItem) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	if not nod.is_in_group(GRUP_POPUP):
		nod.add_to_group(GRUP_POPUP)
	if not nod.is_inside_tree():
		return
	if panel_terbuka(nod.get_tree()):
		nod.set_meta(META_POPUP, true)
		nod.visible = false


## Papar/sembunyi popup mengikut keadaan panel UI semasa. Guna fungsi ini
## daripada menulis visible = true/false terus untuk popup dinamik.
static func papar(nod: CanvasItem, mahu: bool) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	if not mahu:
		nod.remove_meta(META_POPUP)
		nod.visible = false
		return
	if not nod.is_in_group(GRUP_POPUP):
		nod.add_to_group(GRUP_POPUP)
	if not nod.is_inside_tree():
		nod.visible = true
		return
	if panel_terbuka(nod.get_tree()):
		nod.set_meta(META_POPUP, true)
		nod.visible = false
	else:
		nod.remove_meta(META_POPUP)
		nod.visible = true


## Lepaskan popup yang sudah tamat: sembunyi, buang penanda panel dan keluarkan
## daripada kumpulan PopupDunia supaya ia tidak dipaparkan semula.
static func lepas_popup(nod: CanvasItem) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	nod.remove_meta(META_POPUP)
	if nod.is_in_group(GRUP_POPUP):
		nod.remove_from_group(GRUP_POPUP)
	nod.visible = false


## Kemas kini semua popup dunia mengikut keadaan panel. Popup yang
## disembunyikan oleh helper ini akan dipaparkan semula bila panel ditutup
## (jika ia masih hidup dan belum pudar sepenuhnya).
static func kemas_kini_popup(pokok: SceneTree, segar: bool = false) -> void:
	if pokok == null:
		return
	var ada_panel := panel_terbuka(pokok, segar)
	for nod in pokok.get_nodes_in_group(GRUP_POPUP):
		if not is_instance_valid(nod) or not (nod is CanvasItem) or nod.is_queued_for_deletion():
			continue
		var item := nod as CanvasItem
		if ada_panel:
			if item.visible:
				item.set_meta(META_POPUP, true)
				item.visible = false
		elif item.has_meta(META_POPUP):
			item.remove_meta(META_POPUP)
			if item.is_inside_tree() and item.modulate.a > 0.01:
				item.visible = true
