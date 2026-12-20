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
const GRUP_PANEL: StringName = &"PanelUI_Lapisan"
const GRUP_POPUP: StringName = &"PopupDunia"
const META_PANEL: StringName = &"lapisan_panel_ui"
const META_POPUP: StringName = &"disembunyi_panel_ui"

static var _bingkai_panel: int = -1
static var _nilai_panel: bool = false


## Node kecil pemantau keterlihatan panel. Menjadi anak panel supaya ikut
## dibuang bersama panel dan sambungan isyarat ditutup secara automatik.
class Pemantau extends Node:
	var panel: CanvasItem = null

	func _bila_berubah() -> void:
		if is_instance_valid(panel) and panel.is_inside_tree():
			LapisanPanelUI.kemas_kini_popup(panel.get_tree(), true)


## Tetapkan CanvasLayer panel ke lapisan panel UI yang sama.
static func guna_lapis(lapis: CanvasLayer) -> CanvasLayer:
	if lapis != null and is_instance_valid(lapis):
		lapis.layer = LAPIS_PANEL
	return lapis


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
	if not _nilai_panel and pokok.root != null:
		for nod in pokok.root.find_children("MenuUI", "Control", true, false):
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
