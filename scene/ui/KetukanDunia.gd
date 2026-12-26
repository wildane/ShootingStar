class_name KetukanDunia
extends RefCounted

## Penapis ketukan untuk objek dunia yang membuka menu (perabot, kilang, konsol).
##
## PUNCA KETUKAN BERGANDA PADA TELEFON
## Satu ketukan fizikal pada skrin menghasilkan DUA event:
##   1. InputEventScreenTouch (sentuhan sebenar), dan
##   2. InputEventMouseButton tiruan, kerana emulate_mouse_from_touch = true.
## Perabot pula menerima sentuhan melalui DUA laluan:
##   1. _input (klik tetikus, termasuk tetikus tiruan daripada sentuhan), dan
##   2. physics picking Area2D (isyarat input_event) untuk sentuhan sebenar.
## Jadi satu ketukan boleh sampai dua kali: menu dibuka oleh event pertama,
## kemudian event kedua (atau salinan lewat) menekan butang Close kerana menu
## sudah kelihatan. Jeda masa tidak boleh dipercayai: bila telefon tersekat,
## salinan kedua diproses lewat dan terlepas daripada jeda itu.
##
## PEMBAIKAN (STRUKTUR, BUKAN MASA)
##   1. Satu laluan sahaja: _input. Isyarat input_event Area2D tidak disambung
##      lagi pada perabot.
##   2. Tetikus tiruan daripada sentuhan (device = -1) ditolak, jadi satu
##      ketukan di telefon hanya dihantar sekali.
##   3. Satu tindakan ketukan untuk satu bingkai. Event kedua bagi ketukan yang
##      sama tiba dalam bingkai yang sama, jadi ia ditelan.
##   4. Menu yang baru dibuka dikunci dengan KunciMenuSentuh untuk baki bingkai
##      itu, supaya sentuhan pembuka tidak boleh menekan butang di dalamnya.


## Posisi ketukan (koordinat skrin) untuk event ini. Vector2.INF bila event ini
## bukan ketukan tekan yang patut dikendalikan oleh objek dunia.
static func _ui_mati_mengunci() -> bool:
	var pokok := Engine.get_main_loop() as SceneTree
	return pokok != null and LapisanPanelUI.ui_dikunci(pokok)


static func posisi_ketukan(event: InputEvent) -> Vector2:
	if _ui_mati_mengunci():
		return Vector2.INF
	if event is InputEventScreenTouch:
		var sentuhan := event as InputEventScreenTouch
		return sentuhan.position if sentuhan.pressed else Vector2.INF
	if event is InputEventMouseButton:
		var klik := event as InputEventMouseButton
		if not klik.pressed or klik.button_index != MOUSE_BUTTON_LEFT:
			return Vector2.INF
		# Tetikus tiruan daripada sentuhan: sentuhan sebenar sudah dihantar.
		if klik.device == InputEvent.DEVICE_ID_EMULATION:
			return Vector2.INF
		return klik.position
	return Vector2.INF


## Benar untuk ketukan tekan yang patut dikendalikan (tanpa lihat bingkai).
static func ketukan_sah(event: InputEvent) -> bool:
	return posisi_ketukan(event) != Vector2.INF


## Benar bila pemain sedang berjalan kaki (bukan dalam kapal). Konsol dan
## perabot dunia hanya boleh diakses bila pemain berjalan kaki; semasa
## menaiki kapal, pemain tersembunyi masih berada dekat konsol, jadi tanpa
## semakan ini konsol di dalam bangunan tetap boleh dibuka dari dalam kapal.
static func pemain_berjalan_kaki(dari: Node) -> bool:
	if dari == null or not is_instance_valid(dari) or not dari.is_inside_tree():
		return true
	for pemain in dari.get_tree().get_nodes_in_group("Player"):
		if pemain != null and is_instance_valid(pemain) and pemain.is_in_group("DalamKapal"):
			return false
	return true


## Benar bila pemain tempatan sedang berada dalam kapal. Utamakan nod ber-meta
## "local" supaya pemain jauh dalam multiplayer tidak mengunci build pemain
## tempatan. Tiada nod pemain (ujian tanpa pemain) bermakna tidak dalam kapal.
static func pemain_dalam_kapal(dari: Node) -> bool:
	if dari == null or not is_instance_valid(dari) or not dari.is_inside_tree():
		return false
	var tempatan: Node = null
	for pemain in dari.get_tree().get_nodes_in_group("Player"):
		if pemain == null or not is_instance_valid(pemain):
			continue
		if bool(pemain.get_meta("local", false)):
			tempatan = pemain
			break
		if tempatan == null:
			tempatan = pemain
	if tempatan == null:
		return false
	return tempatan.is_in_group("DalamKapal") \
		or bool(tempatan.get_meta("dalam_kapal", false))


## Bug 002-7: benar bila ada UI modal dunia sedang terbuka (Inventory/BAG,
## panel beg/kapal, MenuUI kilang/perabot, atau pokok dijeda). Butang interaksi
## dunia (Board, beg, Scrap, Ship Inventory, senjata) mesti tersembunyi dan
## tidak boleh mencetuskan tindakan sehingga UI ditutup.
static var _bingkai_ui: int = -1
static var _nilai_ui: bool = false

static func ada_ui_terbuka(dari: Node, segar: bool = false) -> bool:
	if dari == null or not is_instance_valid(dari) or not dari.is_inside_tree():
		return false
	var pokok := dari.get_tree()
	var bingkai := Engine.get_process_frames()
	if not segar and bingkai == _bingkai_ui:
		return _nilai_ui
	_bingkai_ui = bingkai
	_nilai_ui = false
	if pokok.paused:
		_nilai_ui = true
		return true
	for nod in pokok.get_nodes_in_group("UI_Dunia"):
		if nod is CanvasItem and is_instance_valid(nod) and (nod as CanvasItem).is_visible_in_tree():
			_nilai_ui = true
			return true
	for nod in pokok.root.find_children("MenuUI", "Control", true, false):
		if nod is CanvasItem and is_instance_valid(nod) and (nod as CanvasItem).is_visible_in_tree():
			_nilai_ui = true
			return true
	return false

static var _bingkai_terakhir: int = -1


## Tempah tindakan untuk bingkai ini. Hanya satu tindakan ketukan dibenarkan
## dalam satu bingkai, jadi event kedua bagi ketukan yang sama ditelan.
static func mula_tindakan() -> bool:
	if _ui_mati_mengunci():
		return false
	var bingkai := Engine.get_process_frames()
	if bingkai == _bingkai_terakhir:
		return false
	_bingkai_terakhir = bingkai
	return true


## Buang tempahan bingkai (contoh: ketukan tidak mengubah apa-apa).
static func lupakan_tindakan() -> void:
	_bingkai_terakhir = -1
