extends PanelContainer

## Panel upgrade Small Spaceship (kapal kecil).
##
## Susunan sama gaya tab Upgrade Space Factory:
##   - 4 kad cabang (Energy Capacity, Engine Speed, Railgun Damage, Hull HP)
##   - tap pertama pada kad: pilih kad (highlight) sahaja
##   - tap kedua pada kad yang sama: buka popup penerangan
##   - popup tunjuk level semasa, kesan stat sebelum/selepas dan kos bahan
##   - butang Upgrade dalam popup menghantar permintaan; SP menolak bahan
##     pemain terus, MP dihantar ke server untuk disahkan dan disegerakkan.

const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")
const UpgradeKapalKecil := preload("res://scene/level_3/build_system/Spaceship/UpgradeKapalKecil.gd")

const SAIZ_PANEL := Vector2(264.0, 472.0)
const TINGGI_KAD: float = 68.0
const SAIZ_IKON_KAD: float = 28.0
const SAIZ_IKON_BAHAN: float = 10.0
const WARNA_LATAR_POPUP := Color(0.043, 0.11, 0.165, 1.0)
const WARNA_CUKUP := Color(0.5, 0.95, 0.62, 1.0)
const WARNA_KURANG := Color(1.0, 0.44, 0.44, 1.0)
const WARNA_MAKLUMAT := Color(0.62, 0.9, 1.0, 1.0)
const WARNA_TEKS := Color(0.82, 0.95, 1.0, 1.0)

signal ditutup

var kapal: Node = null
var _lapis: CanvasLayer = null
var _kad_senarai: Array[Dictionary] = []
var _indeks: int = 0
var _terpilih: bool = false
var _tanda: String = ""

var _popup: Control = null
var _popup_tajuk: Label = null
var _popup_ikon: TextureRect = null
var _popup_teks: Label = null
var _popup_teks_level: Label = null
var _popup_kos: Label = null
var _popup_mesej: Label = null
var _butang_upgrade: Button = null
var _label_mesej_panel: Label = null
var _cache_ikon: Dictionary = {}


## Sediakan panel untuk satu kapal kecil. UI dibina sekali sahaja.
func sediakan(kapal_pemilik: Node, lapis: CanvasLayer) -> void:
	kapal = kapal_pemilik
	_lapis = lapis
	name = "PanelUpgradeKapal"
	custom_minimum_size = SAIZ_PANEL
	TemaPerabot.pasang(self)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	offset_left = -SAIZ_PANEL.x * 0.5
	offset_top = -SAIZ_PANEL.y * 0.5
	offset_right = SAIZ_PANEL.x * 0.5
	offset_bottom = SAIZ_PANEL.y * 0.5
	_bina_ui()
	_bina_popup()
	var inv = get_node_or_null("/root/InventoryManager")
	if inv != null and inv.has_signal("inventory_dikemaskini"):
		if not inv.inventory_dikemaskini.is_connected(_on_inventori_berubah):
			inv.inventory_dikemaskini.connect(_on_inventori_berubah)
	visibility_changed.connect(_on_visibility_changed)
	segarkan()


func _muat_ikon(laluan: String) -> Texture2D:
	if laluan.is_empty():
		return null
	if _cache_ikon.has(laluan):
		return _cache_ikon[laluan]
	if not ResourceLoader.exists(laluan):
		return null
	var tekstur: Texture2D = load(laluan)
	_cache_ikon[laluan] = tekstur
	return tekstur


func _gaya_kad(terpilih: bool) -> StyleBoxFlat:
	var gaya := StyleBoxFlat.new()
	gaya.set_content_margin_all(3.0)
	if terpilih:
		gaya.bg_color = Color(0.12, 0.3, 0.4, 0.65)
		gaya.border_color = Color(1.0, 0.82, 0.25, 0.95)
		gaya.set_border_width_all(1)
		gaya.set_corner_radius_all(4)
	else:
		gaya.bg_color = Color(0, 0, 0, 0)
		gaya.draw_center = false
		gaya.set_border_width_all(0)
	return gaya


func _gaya_butang_utama(butang: Button) -> void:
	if butang == null:
		return
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.24, 0.64, 0.8, 1.0)
	normal.border_color = Color(0.72, 0.98, 1, 1)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(5)
	normal.set_content_margin_all(4.0)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.33, 0.78, 0.95, 1.0)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.16, 0.5, 0.65, 1.0)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.09, 0.17, 0.22, 1.0)
	disabled.border_color = Color(0.28, 0.45, 0.53, 0.6)
	var fokus := normal.duplicate() as StyleBoxFlat
	fokus.draw_center = false
	fokus.bg_color = Color(0, 0, 0, 0)
	butang.add_theme_stylebox_override("normal", normal)
	butang.add_theme_stylebox_override("hover", hover)
	butang.add_theme_stylebox_override("pressed", pressed)
	butang.add_theme_stylebox_override("disabled", disabled)
	butang.add_theme_stylebox_override("focus", fokus)
	butang.add_theme_color_override("font_color", Color(0.02, 0.09, 0.13, 1))
	butang.add_theme_color_override("font_hover_color", Color(0.01, 0.05, 0.08, 1))
	butang.add_theme_color_override("font_pressed_color", Color(0.75, 0.95, 1, 1))
	butang.add_theme_color_override("font_disabled_color", Color(0.4, 0.52, 0.6, 1))


func _bina_ui() -> void:
	var susun := VBoxContainer.new()
	susun.name = "VBoxContainer"
	susun.add_theme_constant_override("separation", 4)
	add_child(susun)

	var tajuk := Label.new()
	tajuk.name = "LabelTajuk"
	tajuk.text = "SHIP UPGRADE"
	tajuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tajuk.add_theme_font_size_override("font_size", 13)
	tajuk.add_theme_color_override("font_color", Color(0.72, 0.97, 1.0, 1.0))
	susun.add_child(tajuk)

	var kepala := HBoxContainer.new()
	kepala.name = "KepalaKapal"
	kepala.add_theme_constant_override("separation", 5)
	susun.add_child(kepala)

	var ikon_kapal := TextureRect.new()
	ikon_kapal.name = "IkonKapal"
	ikon_kapal.texture = _muat_ikon("res://scene/level_3/build_system/Spaceship/spaceship.png")
	ikon_kapal.custom_minimum_size = Vector2(24.0, 24.0)
	ikon_kapal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ikon_kapal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ikon_kapal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ikon_kapal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kepala.add_child(ikon_kapal)

	var nama_kapal := Label.new()
	nama_kapal.name = "NamaKapal"
	nama_kapal.text = "Small Spaceship"
	nama_kapal.add_theme_font_size_override("font_size", 10)
	nama_kapal.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nama_kapal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nama_kapal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kepala.add_child(nama_kapal)

	var bekas := VBoxContainer.new()
	bekas.name = "SenaraiUpgrade"
	bekas.add_theme_constant_override("separation", 4)
	susun.add_child(bekas)

	for i in UpgradeKapalKecil.ID.size():
		var id_up: String = UpgradeKapalKecil.ID[i]
		var kad := PanelContainer.new()
		kad.name = "KadUpgrade%d" % (i + 1)
		kad.add_theme_stylebox_override("panel", _gaya_kad(false))
		kad.custom_minimum_size = Vector2(0.0, TINGGI_KAD)
		kad.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		kad.mouse_filter = Control.MOUSE_FILTER_STOP
		kad.gui_input.connect(_on_kad_input.bind(i))
		bekas.add_child(kad)

		var isi := VBoxContainer.new()
		isi.name = "KandunganKad"
		isi.add_theme_constant_override("separation", 2)
		isi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kad.add_child(isi)

		var baris_atas := HBoxContainer.new()
		baris_atas.name = "BarisAtas"
		baris_atas.custom_minimum_size = Vector2(0.0, SAIZ_IKON_KAD)
		baris_atas.add_theme_constant_override("separation", 4)
		baris_atas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		isi.add_child(baris_atas)

		var ikon := TextureRect.new()
		ikon.name = "Ikon"
		ikon.texture = _muat_ikon(UpgradeKapalKecil.ikon(id_up))
		ikon.custom_minimum_size = Vector2(SAIZ_IKON_KAD, SAIZ_IKON_KAD)
		ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ikon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ikon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ikon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		baris_atas.add_child(ikon)

		var tengah := VBoxContainer.new()
		tengah.name = "Tengah"
		tengah.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tengah.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tengah.add_theme_constant_override("separation", 0)
		tengah.mouse_filter = Control.MOUSE_FILTER_IGNORE
		baris_atas.add_child(tengah)

		var nama := Label.new()
		nama.name = "Nama"
		nama.text = UpgradeKapalKecil.nama(id_up)
		nama.add_theme_font_size_override("font_size", 9)
		nama.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tengah.add_child(nama)

		var kesan := Label.new()
		kesan.name = "Kesan"
		kesan.text = ""
		kesan.add_theme_font_size_override("font_size", 8)
		kesan.add_theme_color_override("font_color", WARNA_MAKLUMAT)
		kesan.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tengah.add_child(kesan)

		var kanan := VBoxContainer.new()
		kanan.name = "Kanan"
		kanan.alignment = BoxContainer.ALIGNMENT_CENTER
		kanan.add_theme_constant_override("separation", 0)
		kanan.mouse_filter = Control.MOUSE_FILTER_IGNORE
		baris_atas.add_child(kanan)

		var label_level := Label.new()
		label_level.name = "Level"
		label_level.text = "Lv 0/5"
		label_level.add_theme_font_size_override("font_size", 9)
		label_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label_level.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kanan.add_child(label_level)

		var label_status := Label.new()
		label_status.name = "Status"
		label_status.text = ""
		label_status.add_theme_font_size_override("font_size", 8)
		label_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kanan.add_child(label_status)

		var jadual := HBoxContainer.new()
		jadual.name = "JadualBahan"
		jadual.add_theme_constant_override("separation", 8)
		jadual.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		jadual.mouse_filter = Control.MOUSE_FILTER_IGNORE
		isi.add_child(jadual)

		var lajur: Array[VBoxContainer] = []
		for k in 2:
			var kolum := VBoxContainer.new()
			kolum.name = "LajurKiri" if k == 0 else "LajurKanan"
			kolum.add_theme_constant_override("separation", 1)
			kolum.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			kolum.mouse_filter = Control.MOUSE_FILTER_IGNORE
			jadual.add_child(kolum)
			lajur.append(kolum)

		var baris_bahan: Array[Dictionary] = []
		var asas: Array = UpgradeKapalKecil.KOS_ASAS.get(id_up, [])
		for j in asas.size():
			var data: Dictionary = asas[j]
			var baris := HBoxContainer.new()
			baris.name = "Bahan" + str(data["nama"]).replace(" ", "")
			baris.add_theme_constant_override("separation", 3)
			baris.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var lajur_ke: int = 0 if j < 2 else 1
			lajur[lajur_ke].add_child(baris)

			var ikon_bahan := TextureRect.new()
			ikon_bahan.name = "IkonBahan"
			ikon_bahan.custom_minimum_size = Vector2(SAIZ_IKON_BAHAN, SAIZ_IKON_BAHAN)
			ikon_bahan.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ikon_bahan.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ikon_bahan.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ikon_bahan.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ikon_bahan.texture = _muat_ikon(str(data.get("ikon", "")))
			ikon_bahan.mouse_filter = Control.MOUSE_FILTER_IGNORE
			baris.add_child(ikon_bahan)

			var label_bahan := Label.new()
			label_bahan.name = "LabelBahan"
			label_bahan.add_theme_font_size_override("font_size", 8)
			label_bahan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			label_bahan.mouse_filter = Control.MOUSE_FILTER_IGNORE
			baris.add_child(label_bahan)

			baris_bahan.append({
				"baris": baris,
				"label": label_bahan,
				"id": str(data["id"]),
				"nama": str(data["nama"]),
			})

		_kad_senarai.append({
			"panel": kad,
			"ikon": ikon,
			"nama": nama,
			"kesan": kesan,
			"level": label_level,
			"status": label_status,
			"bahan": baris_bahan,
		})

	var petua := Label.new()
	petua.name = "PetuaPilih"
	petua.text = "Tap a card to select. Tap it again for details."
	petua.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	petua.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	petua.add_theme_font_size_override("font_size", 7)
	petua.add_theme_color_override("font_color", Color(0.62, 0.78, 0.86, 0.9))
	petua.mouse_filter = Control.MOUSE_FILTER_IGNORE
	susun.add_child(petua)

	var label_mesej := Label.new()
	label_mesej.name = "LabelMesejPanel"
	label_mesej.text = ""
	label_mesej.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_mesej.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_mesej.add_theme_font_size_override("font_size", 8)
	label_mesej.add_theme_color_override("font_color", Color(1.0, 0.82, 0.4, 1.0))
	label_mesej.mouse_filter = Control.MOUSE_FILTER_IGNORE
	susun.add_child(label_mesej)
	_label_mesej_panel = label_mesej

	var baris_butang := HBoxContainer.new()
	baris_butang.name = "BarisButang"
	baris_butang.alignment = BoxContainer.ALIGNMENT_CENTER
	susun.add_child(baris_butang)

	var butang_tutup := Button.new()
	butang_tutup.name = "ButangTutup"
	butang_tutup.text = "Close"
	butang_tutup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	butang_tutup.pressed.connect(_tutup)
	baris_butang.add_child(butang_tutup)


func _bina_popup() -> void:
	if _lapis == null:
		return
	var popup := Control.new()
	popup.name = "PopupUpgradeKapal"
	popup.theme = TemaPerabot.bina_tema()
	popup.custom_minimum_size = Vector2(244.0, 0.0)
	popup.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	popup.offset_left = -122.0
	popup.offset_right = 122.0
	popup.offset_top = -150.0
	popup.offset_bottom = 150.0
	popup.grow_horizontal = Control.GROW_DIRECTION_BOTH
	popup.grow_vertical = Control.GROW_DIRECTION_BOTH
	popup.mouse_filter = Control.MOUSE_FILTER_STOP
	popup.visible = false
	_popup = popup
	_lapis.add_child(popup)

	var latar := ColorRect.new()
	latar.name = "LatarPopup"
	latar.color = WARNA_LATAR_POPUP
	latar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	latar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.add_child(latar)

	var margin := MarginContainer.new()
	margin.name = "MarginPopup"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.add_child(margin)

	var susun := VBoxContainer.new()
	susun.name = "KandunganPopup"
	susun.add_theme_constant_override("separation", 5)
	margin.add_child(susun)

	var tajuk := Label.new()
	tajuk.name = "TajukPopup"
	tajuk.text = ""
	tajuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tajuk.add_theme_font_size_override("font_size", 13)
	tajuk.add_theme_color_override("font_color", Color(0.72, 0.97, 1.0, 1.0))
	susun.add_child(tajuk)
	_popup_tajuk = tajuk

	var baris := HBoxContainer.new()
	baris.name = "BarisPenerangan"
	baris.add_theme_constant_override("separation", 7)
	baris.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	susun.add_child(baris)

	var ikon := TextureRect.new()
	ikon.name = "IkonUpgrade"
	ikon.custom_minimum_size = Vector2(48.0, 48.0)
	ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ikon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ikon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	ikon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris.add_child(ikon)
	_popup_ikon = ikon

	var teks := Label.new()
	teks.name = "TeksPenerangan"
	teks.text = ""
	teks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	teks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	teks.add_theme_font_size_override("font_size", 8)
	teks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris.add_child(teks)
	_popup_teks = teks

	var teks_level := Label.new()
	teks_level.name = "TeksLevelPopup"
	teks_level.text = ""
	teks_level.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	teks_level.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	teks_level.add_theme_font_size_override("font_size", 9)
	teks_level.add_theme_color_override("font_color", WARNA_MAKLUMAT)
	teks_level.mouse_filter = Control.MOUSE_FILTER_IGNORE
	susun.add_child(teks_level)
	_popup_teks_level = teks_level

	var kos := Label.new()
	kos.name = "KosPopup"
	kos.text = ""
	kos.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	kos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kos.add_theme_font_size_override("font_size", 8)
	kos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	susun.add_child(kos)
	_popup_kos = kos

	var mesej := Label.new()
	mesej.name = "LabelMesejPopup"
	mesej.text = ""
	mesej.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mesej.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mesej.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mesej.add_theme_font_size_override("font_size", 8)
	mesej.add_theme_color_override("font_color", Color(1.0, 0.82, 0.4, 1.0))
	mesej.mouse_filter = Control.MOUSE_FILTER_IGNORE
	susun.add_child(mesej)
	_popup_mesej = mesej

	var baris_butang := HBoxContainer.new()
	baris_butang.name = "BarisButangPopup"
	baris_butang.add_theme_constant_override("separation", 6)
	baris_butang.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	susun.add_child(baris_butang)

	var butang_tutup := Button.new()
	butang_tutup.name = "ButangTutupPopup"
	butang_tutup.text = "Close"
	butang_tutup.custom_minimum_size = Vector2(0.0, 26.0)
	butang_tutup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	butang_tutup.add_theme_font_size_override("font_size", 10)
	butang_tutup.pressed.connect(_tutup_popup)
	baris_butang.add_child(butang_tutup)

	var butang_up := Button.new()
	butang_up.name = "ButangUpgradePopup"
	butang_up.text = "Upgrade"
	butang_up.custom_minimum_size = Vector2(0.0, 26.0)
	butang_up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	butang_up.add_theme_font_size_override("font_size", 10)
	_gaya_butang_utama(butang_up)
	butang_up.pressed.connect(_on_upgrade_pressed)
	baris_butang.add_child(butang_up)
	_butang_upgrade = butang_up


func _tutup() -> void:
	_tutup_popup()
	visible = false
	ditutup.emit()


func _tutup_popup() -> void:
	if _popup != null:
		_popup.visible = false


func _on_visibility_changed() -> void:
	if not visible and _popup != null:
		_popup.visible = false


func _level(id_up: String) -> int:
	if kapal == null or not is_instance_valid(kapal) or not kapal.has_method("level_upgrade"):
		return 0
	return UpgradeKapalKecil.hadkan_level(id_up, int(kapal.call("level_upgrade", id_up)))


func _nama_bahan(kos: Array, id_item: String) -> String:
	for data in kos:
		if typeof(data) == TYPE_DICTIONARY and str(data.get("id", "")) == id_item:
			return str(data.get("nama", id_item))
	return id_item


## Senarai bahan yang kurang untuk satu kos, contoh "2 Raw Silica".
func _senarai_kurang(kos: Array) -> Array[String]:
	var kurang: Array[String] = []
	for data in kos:
		if typeof(data) != TYPE_DICTIONARY:
			continue
		var id_item := str(data.get("id", ""))
		var perlu := int(data.get("diperlukan", 0))
		var ada := BahanBinaan.bilangan_tersedia(self, id_item)
		if ada < perlu:
			kurang.append("%d %s" % [perlu - ada, str(data.get("nama", id_item))])
	return kurang


func _tanda_semasa() -> String:
	var bahagian: Array[String] = []
	for id_up in UpgradeKapalKecil.ID:
		bahagian.append("%s:%d" % [id_up, _level(id_up)])
	for id_item in ["item_0009", "item_0003", "item_0002"]:
		bahagian.append("%s:%d" % [id_item, BahanBinaan.bilangan_tersedia(self, id_item)])
	return "|".join(bahagian)


func _on_inventori_berubah() -> void:
	if visible:
		segarkan()


func _process(_delta: float) -> void:
	if not visible:
		return
	var tanda := _tanda_semasa()
	if tanda != _tanda:
		segarkan()


func segarkan() -> void:
	if _kad_senarai.is_empty():
		return
	for i in _kad_senarai.size():
		var kad: Dictionary = _kad_senarai[i]
		var id_up: String = UpgradeKapalKecil.ID[i]
		var level := _level(id_up)
		var maks := UpgradeKapalKecil.level_maks(id_up)
		var kos := UpgradeKapalKecil.kos_untuk_naik(id_up, level)

		var panel: PanelContainer = kad.get("panel")
		if panel != null:
			panel.add_theme_stylebox_override("panel", _gaya_kad(_terpilih and i == _indeks))

		var label_kesan: Label = kad.get("kesan")
		if label_kesan != null:
			label_kesan.text = UpgradeKapalKecil.kesan(id_up, level)

		var label_level: Label = kad.get("level")
		if label_level != null:
			label_level.text = "Lv %d/%d" % [level, maks]

		var kurang: Array[String] = []
		if level >= maks:
			kurang = []
		else:
			kurang = _senarai_kurang(kos)

		var status: Label = kad.get("status")
		if status != null:
			if level >= maks:
				status.text = "Max Level"
				status.add_theme_color_override("font_color", WARNA_MAKLUMAT)
			elif kurang.is_empty():
				status.text = "Ready"
				status.add_theme_color_override("font_color", WARNA_CUKUP)
			else:
				status.text = "Not enough"
				status.add_theme_color_override("font_color", WARNA_KURANG)

		var peta_kos: Dictionary = {}
		for data_k in kos:
			if typeof(data_k) == TYPE_DICTIONARY:
				peta_kos[str(data_k.get("id", ""))] = int(data_k.get("diperlukan", 0))
		for baris in kad.get("bahan", []):
			var row: Control = baris.get("baris")
			var id_item := str(baris.get("id", ""))
			var perlu := int(peta_kos.get(id_item, 0))
			if row != null:
				row.visible = perlu > 0
			if perlu <= 0:
				continue
			var label_bahan: Label = baris.get("label")
			if label_bahan != null:
				var ada := BahanBinaan.bilangan_tersedia(self, id_item)
				label_bahan.text = "%s %d/%d" % [str(baris.get("nama", id_item)), ada, perlu]
				label_bahan.add_theme_color_override("font_color",
					WARNA_CUKUP if ada >= perlu else WARNA_KURANG)

	_tanda = _tanda_semasa()
	if _popup != null and _popup.visible:
		_kemas_kini_popup()


func _teks_level(id_up: String) -> String:
	var level := _level(id_up)
	var maks := UpgradeKapalKecil.level_maks(id_up)
	if level >= maks:
		return "Current (Lv %d/%d): %s.\nNext: maximum level reached." \
			% [level, maks, UpgradeKapalKecil.kesan(id_up, level)]
	var arus_teks: String
	if level <= 0:
		arus_teks = "Current (Lv 0/%d): %s (base)." % [maks, UpgradeKapalKecil.kesan(id_up, 0)]
	else:
		arus_teks = "Current (Lv %d/%d): %s." % [level, maks, UpgradeKapalKecil.kesan(id_up, level)]
	return "%s\nNext (Lv %d/%d): %s." % [arus_teks, level + 1, maks,
		UpgradeKapalKecil.kesan(id_up, level + 1)]


func _teks_kos(id_up: String) -> String:
	var level := _level(id_up)
	var maks := UpgradeKapalKecil.level_maks(id_up)
	if level >= maks:
		return "Maximum level reached."
	var kos := UpgradeKapalKecil.kos_untuk_naik(id_up, level)
	if kos.is_empty():
		return ""
	var baris: Array[String] = ["Materials needed:"]
	for data in kos:
		if typeof(data) != TYPE_DICTIONARY:
			continue
		var id_item := str(data.get("id", ""))
		var perlu := int(data.get("diperlukan", 0))
		var ada := BahanBinaan.bilangan_tersedia(self, id_item)
		baris.append("%s x %d (you have %d)" % [str(data.get("nama", id_item)), perlu, ada])
	return "\n".join(baris)


func _kemas_kini_popup() -> void:
	if _popup == null or _indeks < 0 or _indeks >= UpgradeKapalKecil.ID.size():
		return
	var id_up: String = UpgradeKapalKecil.ID[_indeks]
	if _popup_tajuk != null:
		_popup_tajuk.text = UpgradeKapalKecil.nama(id_up)
	if _popup_teks != null:
		_popup_teks.text = UpgradeKapalKecil.teks(id_up)
	if _popup_ikon != null:
		_popup_ikon.texture = _muat_ikon(UpgradeKapalKecil.ikon(id_up))
	if _popup_teks_level != null:
		_popup_teks_level.text = _teks_level(id_up)
	if _popup_kos != null:
		_popup_kos.text = _teks_kos(id_up)


func _buka_popup(indeks: int) -> void:
	_indeks = clampi(indeks, 0, UpgradeKapalKecil.ID.size() - 1)
	if _popup == null:
		return
	if _popup_mesej != null:
		_popup_mesej.text = ""
	_kemas_kini_popup()
	_popup.visible = true
	if _popup.get_parent() != null:
		_popup.get_parent().move_child(_popup, -1)
	segarkan()


func _tunjuk_mesej(teks: String) -> void:
	if _popup_mesej != null and _popup != null and _popup.visible:
		_popup_mesej.text = teks
	if _label_mesej_panel != null:
		_label_mesej_panel.text = teks


## Tap kad: tap pertama pilih kad sahaja, tap kedua pada kad yang sama buka popup.
func _on_kad_input(event: InputEvent, indeks: int) -> void:
	var klik := event as InputEventMouseButton
	if klik == null or not klik.pressed or klik.button_index != MOUSE_BUTTON_LEFT:
		return
	if not visible or (_popup != null and _popup.visible):
		return
	indeks = clampi(indeks, 0, UpgradeKapalKecil.ID.size() - 1)
	if not _terpilih or _indeks != indeks:
		_indeks = indeks
		_terpilih = true
		if _label_mesej_panel != null:
			_label_mesej_panel.text = ""
		segarkan()
		Sfx.mainkan("klik", -7.0)
		return
	_buka_popup(indeks)
	Sfx.mainkan("klik", -7.0)


func _on_upgrade_pressed() -> void:
	if kapal == null or not is_instance_valid(kapal):
		return
	var id_up: String = UpgradeKapalKecil.ID[clampi(_indeks, 0, UpgradeKapalKecil.ID.size() - 1)]
	var level := _level(id_up)
	var maks := UpgradeKapalKecil.level_maks(id_up)
	if level >= maks:
		_tunjuk_mesej("Maximum level reached.")
		return
	if bool(kapal.get("_rosak")):
		_tunjuk_mesej("Ship is damaged. Repair it before upgrading.")
		return
	var kos := UpgradeKapalKecil.kos_untuk_naik(id_up, level)
	if kos.is_empty():
		_tunjuk_mesej("Maximum level reached.")
		return
	var kurang := _senarai_kurang(kos)
	if not kurang.is_empty():
		_tunjuk_mesej("Not enough materials: need %s." % ", ".join(kurang))
		return
	if NetworkManager.aktif and not NetworkManager.mod_server and kapal.has_meta("id_server"):
		NetworkManager.send({"type": "kapal_upgrade",
			"kapal": int(kapal.get_meta("id_server")), "upgrade": id_up})
		_tunjuk_mesej("Upgrading...")
		return
	if not BahanBinaan.tolak_bahan(self, kos):
		_tunjuk_mesej("Not enough materials: need %s." % ", ".join(kurang))
		return
	var baharu: int = int(kapal.call("naik_level_upgrade", id_up))
	Sfx.mainkan("baiki_siap", -4.0)
	_tunjuk_mesej("Upgraded to Lv %d." % baharu)
	segarkan()


## Mesej penolakan daripada server (MP).
func terima_ralat(mesej: String) -> void:
	_tunjuk_mesej(mesej)


## Upgrade berjaya di server (MP).
func terima_siap(up: String, level: int, mesej: String = "") -> void:
	if mesej == "":
		mesej = "%s upgraded to Lv %d." % [UpgradeKapalKecil.nama(up), level]
	_tunjuk_mesej(mesej)
	segarkan()
