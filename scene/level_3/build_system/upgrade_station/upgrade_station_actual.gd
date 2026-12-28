extends StaticBody2D

## Upgrade Station: pasang lampu pada Gun dan naikkan had durability Gun.
## Semua kos, syarat dan mutasi data guna GunUpgrade.gd (logik sama SP & MP).
## Panel UI English, saiz 264x472 ikut corak Fabricator.

const GunUpgradeRef := preload("res://scene/astro/GunUpgrade.gd")
const DurabilityRef := preload("res://scene/Item/Durability.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const PemainTempatanRef := preload("res://scene/astro/PemainTempatan.gd")
const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")
const DialogSahkan := preload("res://scene/ui/DialogSahkan.gd")
const BahanBinaanRef := preload("res://scene/level_3/build_system/BahanBinaan.gd")

const ID_GUN: String = "item_0043"
const NAMA_STESEN: String = "Upgrade Station"

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")
@onready var area_penderia: Area2D = get_node_or_null("Area2D")
@onready var menu_ui: PanelContainer = get_node_or_null("CanvasLayer/Pusat/MenuUI")
@onready var butang_tutup: Button = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/HBoxContainer/ButtonTutup")
@onready var butang_demolish: Button = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/HBoxContainer/ButtonDemolish")
@onready var label_status: Label = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/Header/LabelStatus")
@onready var isi: VBoxContainer = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/Isi")

var player_dekat: bool = false
var _pilihan: int = 0
var _senarai: Array = []
var _mesej: String = ""
var _masa_kemas: float = 0.0
var _sedang_bina: bool = false

# Widget yang dibina dalam _bina_ui().
var _butang_sebelum: Button
var _butang_seterusnya: Button
var _label_gun: Label
var _ikon_gun: TextureRect
var _label_nama: Label
var _label_status_gun: Label
var _label_kedudukan: Label
var _label_lamp_status: Label
var _butang_lamp: Button
var _baris_kos_lamp: Array = []
var _label_dura_info: Label
var _butang_dura: Button
var _baris_kos_dura: Array = []
var _label_mesej: Label

static func kos_bina_data() -> Array:
	return [
		{
			"id": "item_0001", "nama": "Basic Iron Ore", "jumlah": 6,
			"ikon_path": "res://scene/Item/0001BasicIronOre/Image_959.png",
			"scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn",
		},
		{
			"id": "item_0009", "nama": "Steel", "jumlah": 2,
			"ikon_path": "res://scene/Item/0009Steel/Image_steel.png",
			"scene_path": "res://scene/Item/0009Steel/Steel.tscn",
		},
	]

func kos_bina() -> Array:
	var hasil: Array = []
	for d in kos_bina_data():
		var ikon = null
		var ipath: String = str(d.get("ikon_path", ""))
		if ipath != "" and ResourceLoader.exists(ipath):
			ikon = load(ipath)
		hasil.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": ikon, "diperlukan": int(d.get("jumlah", 0))})
	return hasil

func _ready() -> void:
	add_to_group("Furniture")
	add_to_group("UpgradeStation")
	if menu_ui != null:
		menu_ui.visible = false
		TemaPerabot.pasang(menu_ui)
	if butang_tutup != null:
		butang_tutup.pressed.connect(_on_butang_tutup_pressed)
	if butang_demolish != null:
		butang_demolish.pressed.connect(_on_butang_demolish_pressed)
	if area_penderia != null:
		if not area_penderia.body_entered.is_connected(_on_body_entered):
			area_penderia.body_entered.connect(_on_body_entered)
		if not area_penderia.body_exited.is_connected(_on_body_exited):
			area_penderia.body_exited.connect(_on_body_exited)
		if not area_penderia.input_event.is_connected(_on_area_input_event):
			area_penderia.input_event.connect(_on_area_input_event)
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null and inv.has_signal("inventory_dikemaskini") and not inv.inventory_dikemaskini.is_connected(_kemas_kini_ui):
		inv.inventory_dikemaskini.connect(_kemas_kini_ui)
	_bina_ui()
	set_process(true)

func _bina_ui() -> void:
	if isi == null:
		return
	for c in isi.get_children():
		c.queue_free()
	# Baris pemilih Gun: < [nama] >
	var baris_pilih := HBoxContainer.new()
	baris_pilih.add_theme_constant_override("separation", 3)
	_butang_sebelum = Button.new()
	_butang_sebelum.text = "<"
	_butang_sebelum.custom_minimum_size = Vector2(26, 24)
	_butang_sebelum.focus_mode = Control.FOCUS_NONE
	_butang_sebelum.pressed.connect(_on_sebelum_pressed)
	baris_pilih.add_child(_butang_sebelum)
	_label_gun = Label.new()
	_label_gun.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label_gun.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_gun.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label_gun.add_theme_font_size_override("font_size", 9)
	_label_gun.clip_text = true
	baris_pilih.add_child(_label_gun)
	_butang_seterusnya = Button.new()
	_butang_seterusnya.text = ">"
	_butang_seterusnya.custom_minimum_size = Vector2(26, 24)
	_butang_seterusnya.focus_mode = Control.FOCUS_NONE
	_butang_seterusnya.pressed.connect(_on_seterusnya_pressed)
	baris_pilih.add_child(_butang_seterusnya)
	isi.add_child(baris_pilih)
	# Kad Gun
	var kad_gun := PanelContainer.new()
	kad_gun.add_theme_constant_override("margin_left", 4)
	var baris_gun := HBoxContainer.new()
	baris_gun.add_theme_constant_override("separation", 6)
	_ikon_gun = TextureRect.new()
	_ikon_gun.custom_minimum_size = Vector2(44, 44)
	_ikon_gun.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ikon_gun.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	baris_gun.add_child(_ikon_gun)
	var teks_gun := VBoxContainer.new()
	teks_gun.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	teks_gun.add_theme_constant_override("separation", 1)
	_label_nama = Label.new()
	_label_nama.add_theme_font_size_override("font_size", 10)
	_label_nama.clip_text = true
	teks_gun.add_child(_label_nama)
	_label_kedudukan = Label.new()
	_label_kedudukan.add_theme_font_size_override("font_size", 7)
	_label_kedudukan.add_theme_color_override("font_color", Color(0.55, 0.82, 1.0, 1.0))
	teks_gun.add_child(_label_kedudukan)
	_label_status_gun = Label.new()
	_label_status_gun.add_theme_font_size_override("font_size", 8)
	_label_status_gun.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	teks_gun.add_child(_label_status_gun)
	baris_gun.add_child(teks_gun)
	kad_gun.add_child(baris_gun)
	isi.add_child(kad_gun)
	# Bahagian lampu
	_label_lamp_status = Label.new()
	_label_lamp_status.add_theme_font_size_override("font_size", 10)
	_label_lamp_status.text = "Flashlight"
	isi.add_child(_label_lamp_status)
	_baris_kos_lamp = _bina_baris_kos(isi, GunUpgradeRef.kos_lamp())
	var label_lamp_hint := Label.new()
	label_lamp_hint.text = "Lights up automatically in dark areas."
	label_lamp_hint.add_theme_font_size_override("font_size", 7)
	label_lamp_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_lamp_hint.modulate = Color(0.75, 0.82, 0.9, 1.0)
	isi.add_child(label_lamp_hint)
	_butang_lamp = Button.new()
	_butang_lamp.text = "Install Lamp"
	_butang_lamp.custom_minimum_size = Vector2(0, 28)
	_butang_lamp.focus_mode = Control.FOCUS_NONE
	_butang_lamp.pressed.connect(_on_lamp_pressed)
	isi.add_child(_butang_lamp)
	# Bahagian durability
	_label_dura_info = Label.new()
	_label_dura_info.add_theme_font_size_override("font_size", 10)
	isi.add_child(_label_dura_info)
	_baris_kos_dura = _bina_baris_kos(isi, GunUpgradeRef.kos_dura())
	_butang_dura = Button.new()
	_butang_dura.text = "Upgrade Durability"
	_butang_dura.custom_minimum_size = Vector2(0, 28)
	_butang_dura.focus_mode = Control.FOCUS_NONE
	_butang_dura.pressed.connect(_on_dura_pressed)
	isi.add_child(_butang_dura)
	# Mesej
	_label_mesej = Label.new()
	_label_mesej.add_theme_font_size_override("font_size", 8)
	_label_mesej.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label_mesej.modulate = Color(1.0, 0.9, 0.55, 1.0)
	_label_mesej.custom_minimum_size = Vector2(0, 26)
	isi.add_child(_label_mesej)

func _bina_baris_kos(induk: VBoxContainer, kos: Array) -> Array:
	var hasil: Array = []
	var bekas := VBoxContainer.new()
	bekas.add_theme_constant_override("separation", 1)
	induk.add_child(bekas)
	for b in kos:
		var baris := HBoxContainer.new()
		baris.add_theme_constant_override("separation", 4)
		var ikon := TextureRect.new()
		ikon.custom_minimum_size = Vector2(16, 16)
		ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var ipath: String = str(b.get("ikon", ""))
		if ipath != "" and ResourceLoader.exists(ipath):
			ikon.texture = load(ipath)
		baris.add_child(ikon)
		var lbl := Label.new()
		lbl.add_theme_font_size_override("font_size", 8)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		baris.add_child(lbl)
		bekas.add_child(baris)
		hasil.append({"id": str(b.get("id", "")), "nama": str(b.get("nama", "")), "kuantiti": int(b.get("kuantiti", 1)), "label": lbl})
	return hasil

func _process(delta: float) -> void:
	if menu_ui == null or not menu_ui.visible:
		return
	_masa_kemas += delta
	if _masa_kemas >= 0.2:
		_masa_kemas = 0.0
		_kemas_kini_ui()

func _rangkaian_klien() -> bool:
	if not NetworkManager.aktif or NetworkManager.mod_server:
		return false
	return true

func _pemain() -> Node:
	return PemainTempatanRef.cari(get_tree())

func _senarai_inventori() -> Array:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return []
	var s = inv.get("senarai_barang")
	return s if s is Array else []

func _kumpul_gun() -> Array:
	var hasil: Array = []
	var pemain := _pemain()
	if pemain != null:
		for slot in EquipSenjataRef.SLOTS_TANGAN:
			var id_slot: String = str(EquipSenjataRef.slot_items(pemain).get(slot, ""))
			if id_slot != ID_GUN:
				continue
			var d: Dictionary = EquipSenjataRef.data_slot(pemain, slot)
			if d.is_empty() or str(d.get("id", "")) != ID_GUN:
				d = {"id": ID_GUN, "nama": "Basic EVA Blaster", "durability": 100}
			d = d.duplicate(true)
			hasil.append({"sumber": "equip", "slot": slot, "uid": str(d.get("uid", "")), "data": d})
	var senarai := _senarai_inventori()
	for e in senarai:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		if GunUpgradeRef.adalah_gun(e) and int((e as Dictionary).get("kuantiti", 0)) > 0:
			hasil.append({"sumber": "inv", "slot": "", "uid": str((e as Dictionary).get("uid", "")), "data": (e as Dictionary)})
	return hasil

func _kemas_kini_ui() -> void:
	if isi == null or _butang_lamp == null:
		return
	_senarai = _kumpul_gun()
	if _pilihan < 0:
		_pilihan = 0
	if _pilihan >= _senarai.size():
		_pilihan = maxi(0, _senarai.size() - 1)
	var ada: bool = not _senarai.is_empty()
	if _butang_sebelum != null:
		_butang_sebelum.disabled = _senarai.size() <= 1
	if _butang_seterusnya != null:
		_butang_seterusnya.disabled = _senarai.size() <= 1
	if label_status != null:
		label_status.text = "Ready" if ada else "No Gun"
		label_status.add_theme_color_override("font_color", Color(0.5, 0.95, 0.62, 1.0) if ada else Color(0.95, 0.6, 0.5, 1.0))
	var mesej: String = _mesej
	if _rangkaian_klien():
		var pemain := _pemain()
		if pemain != null and pemain.has_meta("upgrade_station_mesej"):
			mesej = str(pemain.get_meta("upgrade_station_mesej"))
	if _label_mesej != null:
		_label_mesej.text = mesej
	if not ada:
		_label_gun.text = "No Gun"
		_ikon_gun.texture = null
		_label_nama.text = "Visit Fabricator"
		_label_kedudukan.text = ""
		_label_status_gun.text = "Craft a Basic EVA Blaster to upgrade it here."
		_label_lamp_status.text = "Flashlight - No Gun"
		_label_dura_info.text = "Durability - No Gun"
		_butang_lamp.disabled = true
		_butang_dura.disabled = true
		_kemas_kos(_baris_kos_lamp, _senarai_inventori())
		_kemas_kos(_baris_kos_dura, _senarai_inventori())
		return
	var t: Dictionary = _senarai[_pilihan]
	var data: Dictionary = t.get("data", {})
	var senarai_inv := _senarai_inventori()
	_label_gun.text = "%s (%d/%d)" % ["Basic EVA Blaster", _pilihan + 1, _senarai.size()]
	_ikon_gun.texture = GunUpgradeRef.ikon(data)
	_label_nama.text = "Basic EVA Blaster"
	_label_kedudukan.text = "Equipped - %s" % ("Right Hand" if str(t.get("slot", "")) == "right_hand" else "Left Hand") if str(t.get("sumber", "")) == "equip" else "In Inventory"
	_label_status_gun.text = GunUpgradeRef.status_teks(data)
	var lamp_on: bool = GunUpgradeRef.lamp_terpasang(data)
	_label_lamp_status.text = "Flashlight - Installed" if lamp_on else "Flashlight"
	_butang_lamp.text = "Lamp Installed" if lamp_on else "Install Lamp"
	var kos_lamp := GunUpgradeRef.kos_lamp()
	_kemas_kos(_baris_kos_lamp, senarai_inv)
	var boleh_lamp: bool = not lamp_on and GunUpgradeRef.cukup_bahan(senarai_inv, kos_lamp)
	_butang_lamp.disabled = not boleh_lamp
	var lvl: int = GunUpgradeRef.level_dura(data)
	var maks: int = GunUpgradeRef.maks_dura(data)
	_label_dura_info.text = "Durability +%d  (Lv %d/%d, max %d)" % [lvl * GunUpgradeRef.BONUS_SETIAP_LEVEL, lvl, GunUpgradeRef.MAX_LEVEL, maks]
	_kemas_kos(_baris_kos_dura, senarai_inv)
	var boleh_dura: bool = lvl < GunUpgradeRef.MAX_LEVEL and GunUpgradeRef.cukup_bahan(senarai_inv, GunUpgradeRef.kos_dura())
	_butang_dura.text = "Max Level Reached" if lvl >= GunUpgradeRef.MAX_LEVEL else "Upgrade Durability"
	_butang_dura.disabled = not boleh_dura

func _kemas_kos(baris: Array, senarai: Array) -> void:
	for b in baris:
		var ada: int = GunUpgradeRef.bilangan(senarai, str(b.get("id", "")))
		var perlu: int = int(b.get("kuantiti", 1))
		var lbl: Label = b.get("label")
		if lbl != null:
			lbl.text = "%s  %d/%d" % [str(b.get("nama", "")), ada, perlu]
			lbl.add_theme_color_override("font_color", Color(0.72, 0.95, 0.72, 1.0) if ada >= perlu else Color(1.0, 0.62, 0.55, 1.0))

func _on_sebelum_pressed() -> void:
	if _senarai.is_empty():
		return
	_pilihan = (_pilihan - 1 + _senarai.size()) % _senarai.size()
	_mesej = ""
	_kemas_kini_ui()

func _on_seterusnya_pressed() -> void:
	if _senarai.is_empty():
		return
	_pilihan = (_pilihan + 1) % _senarai.size()
	_mesej = ""
	_kemas_kini_ui()

func _on_lamp_pressed() -> void:
	_jalankan_aksi(GunUpgradeRef.AKSI_LAMP)

func _on_dura_pressed() -> void:
	_jalankan_aksi(GunUpgradeRef.AKSI_DURA)

func _jalankan_aksi(aksi: String) -> void:
	_senarai = _kumpul_gun()
	if _pilihan < 0 or _pilihan >= _senarai.size():
		return
	var t: Dictionary = _senarai[_pilihan]
	if _rangkaian_klien():
		NetworkManager.send({
			"type": "upgrade_station_aksi", "aksi": aksi,
			"sumber": str(t.get("sumber", "inv")), "uid": str(t.get("uid", "")),
			"slot": str(t.get("slot", "")), "x": global_position.x, "y": global_position.y,
		})
		_mesej = "Requesting upgrade..."
		_kemas_kini_ui()
		return
	var senarai := _senarai_inventori()
	var hasil: Dictionary = {"ok": false, "sebab": "Inventory unavailable"}
	if str(t.get("sumber", "")) == "inv":
		hasil = GunUpgradeRef.cuba_inventori(senarai, str(t.get("uid", "")), aksi)
	else:
		var pemain := _pemain()
		if pemain != null:
			var slot: String = str(t.get("slot", ""))
			var d: Dictionary = EquipSenjataRef.data_slot(pemain, slot)
			hasil = GunUpgradeRef.cuba_aksi(d, senarai, aksi)
			if bool(hasil.get("ok", false)):
				EquipSenjataRef.set_upgrade_slot(pemain, slot, d)
	if bool(hasil.get("ok", false)):
		var inv := get_node_or_null("/root/InventoryManager")
		if inv != null and inv.has_method("kemas_kini_selepas_batch"):
			inv.kemas_kini_selepas_batch()
		_mesej = "Lamp installed." if aksi == GunUpgradeRef.AKSI_LAMP else "Durability upgraded."
		var sfx := get_node_or_null("/root/Sfx")
		if sfx != null and sfx.has_method("mainkan_di"):
			sfx.mainkan_di("bina_siap", global_position, -6.0)
	else:
		_mesej = str(hasil.get("sebab", "Cannot upgrade"))
	_kemas_kini_ui()

func _on_butang_tutup_pressed() -> void:
	if menu_ui != null:
		menu_ui.hide()
		var sfx := get_node_or_null("/root/Sfx")
		if sfx != null and sfx.has_method("mainkan"):
			sfx.mainkan("menu_tutup", -7.0)
	player_dekat = false

func _on_butang_demolish_pressed() -> void:
	DialogSahkan.tanya(self, "DEMOLISH", "Demolish %s?" % NAMA_STESEN, "Demolish", _roboh_sekarang, "Cancel", true)

func _roboh_sekarang() -> void:
	if _rangkaian_klien() and bool(get_meta("server_spawned", false)):
		NetworkManager.send({"type": "upgrade_station_demolish", "x": global_position.x, "y": global_position.y})
		return
	if not bool(get_meta("server_spawned", false)):
		BahanBinaanRef.pulangkan(self)
	player_dekat = false
	if menu_ui != null:
		menu_ui.hide()
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan_di"):
		sfx.mainkan_di("roboh_siap", global_position, -3.0)
	queue_free()

func _pemain_tempatan(body: Node2D) -> bool:
	if body == null or not is_instance_valid(body):
		return false
	if not body.is_in_group("Player"):
		return false
	if bool(body.get_meta("local", false)):
		return true
	return not NetworkManager.aktif

func _on_body_entered(body: Node2D) -> void:
	if _pemain_tempatan(body):
		player_dekat = true

func _on_body_exited(body: Node2D) -> void:
	if not _pemain_tempatan(body):
		return
	player_dekat = false
	if menu_ui != null:
		menu_ui.hide()

func _on_area_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	var ada_sentuhan = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed)
	if not ada_sentuhan or not player_dekat:
		return
	if not KetukanDunia.mula_tindakan():
		return
	_buka_menu()
	if get_viewport() != null:
		get_viewport().set_input_as_handled()

func _buka_menu() -> void:
	if menu_ui == null:
		return
	if menu_ui.visible:
		menu_ui.hide()
		return
	_mesej = ""
	var pemain := _pemain()
	if pemain != null and _rangkaian_klien() and pemain.has_meta("upgrade_station_mesej"):
		pemain.remove_meta("upgrade_station_mesej")
	_kemaskini_pilihan_semasa()
	menu_ui.show()
	KunciMenuSentuh.kunci(menu_ui)
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan"):
		sfx.mainkan("menu_buka", -7.0)
	_kemas_kini_ui()

func _kemaskini_pilihan_semasa() -> void:
	var lama: Dictionary = {}
	if _pilihan >= 0 and _pilihan < _senarai.size():
		lama = _senarai[_pilihan]
	_senarai = _kumpul_gun()
	_pilihan = 0
	for i in _senarai.size():
		var t: Dictionary = _senarai[i]
		if str(t.get("sumber", "")) == str(lama.get("sumber", "")) and str(t.get("uid", "")) == str(lama.get("uid", "")) and str(t.get("slot", "")) == str(lama.get("slot", "")):
			_pilihan = i
			break

func _input(event: InputEvent) -> void:
	var pos := KetukanDunia.posisi_ketukan(event)
	if pos == Vector2.INF:
		return
	if not KetukanDunia.pemain_berjalan_kaki(self):
		return
	if not player_dekat or area_penderia == null:
		return
	var kawalan := get_viewport().gui_get_hovered_control()
	if kawalan != null and kawalan.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return
	if KunciMenuSentuh.dalam_menu(menu_ui, pos):
		return
	if not _klik_dalam_kawasan(pos):
		return
	var sentuhan := InputEventScreenTouch.new()
	sentuhan.index = 0
	sentuhan.position = pos
	sentuhan.pressed = true
	_on_area_input_event(get_viewport(), sentuhan, 0)

func _klik_dalam_kawasan(pos_skrin: Vector2) -> bool:
	if area_penderia == null:
		return false
	var titik: Vector2 = area_penderia.to_local(get_canvas_transform().affine_inverse() * pos_skrin)
	var ada_bentuk := false
	for anak in area_penderia.get_children():
		if anak is CollisionShape2D and anak.shape is RectangleShape2D:
			ada_bentuk = true
			var jejari: Vector2 = anak.shape.size * 0.5 + Vector2(2.0, 2.0)
			if Rect2(anak.position - jejari, jejari * 2.0).has_point(titik):
				return true
	if ada_bentuk:
		return false
	return titik.length() < 24.0
