extends Node2D

# Ujian dua pembaikan:
#   k1 : pemain dalam kapal (kumpulan DalamKapal) tidak boleh membuka konsol
#        storan; pemain berjalan kaki masih boleh membuka
#   k2 : menu storan ditutup bila pemain menaiki kapal
#   r1 : panel inventori kapal yang sedang terbuka terus mengemas kini
#        kuantiti dan item baharu tanpa tutup/buka semula
#   r2 : panel vault/storan yang sedang terbuka terus mengemas kini kuantiti
#        dan item baharu dari perubahan luar

const STORAN := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const IKON_STEEL := preload("res://scene/Item/0009Steel/Image_steel.png")

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tekan(pos: Vector2) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = pos
	ev.device = 0
	return ev


func _pos_skrin(nod: Node2D, tempatan: Vector2 = Vector2.ZERO) -> Vector2:
	return get_viewport().get_canvas_transform() * nod.to_global(tempatan)


## Senarai teks jumlah pada slot berisi grid (ikut susunan anak grid).
func _teks_slot(grid: GridContainer) -> Array:
	var hasil: Array = []
	for anak in grid.get_children():
		if not (anak is PanelContainer):
			continue
		var data = anak.get("data")
		if typeof(data) != TYPE_DICTIONARY or data.is_empty():
			continue
		# Ambil label jumlah (teks nombor) dalam slot.
		hasil.append(_label_angka(anak))
	return hasil


func _label_angka(nod: Node) -> String:
	if nod is Label:
		return (nod as Label).text
	for anak in nod.get_children():
		var t: String = _label_angka(anak)
		if not t.is_empty():
			return t
	return ""


func _bilangan_slot_berisi(grid: GridContainer) -> int:
	var n: int = 0
	for anak in grid.get_children():
		if not (anak is PanelContainer):
			continue
		var data = anak.get("data")
		if typeof(data) == TYPE_DICTIONARY and not data.is_empty():
			n += 1
	return n


func _jalan() -> void:
	var inv := get_node("/root/InventoryManager")
	inv.senarai_barang = []

	# --- Pemain ujian ---
	var pemain := CharacterBody2D.new()
	pemain.name = "PemainUjian"
	pemain.add_to_group("Player")
	add_child(pemain)

	# --- Stor/Vault ---
	var stor: Node2D = STORAN.instantiate()
	add_child(stor)
	await get_tree().process_frame
	pemain.global_position = stor.global_position
	stor.set("player_dekat", true)
	var menu_stor: Control = stor.get("menu_ui")
	_semak(menu_stor != null and not menu_stor.visible,
		"k0: menu storan bermula tertutup")

	# Dalam kapal: tekan storan tidak membuka menu.
	pemain.add_to_group("DalamKapal")
	stor.call("_klik_perabot", _tekan(_pos_skrin(stor)))
	await get_tree().process_frame
	_semak(not menu_stor.visible,
		"k1: pemain dalam kapal tidak dapat membuka panel konsol storan")
	# Laluan event sentuhan langsung juga ditolak.
	stor.call("_on_area_input_event", get_viewport(),
		_tekan(_pos_skrin(stor)), 0)
	await get_tree().process_frame
	_semak(not menu_stor.visible,
		"k1b: laluan event sentuhan konsol juga ditolak semasa dalam kapal")

	# Berjalan kaki: tekan storan membuka menu seperti biasa.
	pemain.remove_from_group("DalamKapal")
	await get_tree().process_frame
	stor.call("_klik_perabot", _tekan(_pos_skrin(stor)))
	await get_tree().process_frame
	_semak(menu_stor.visible,
		"k1c: pemain berjalan kaki masih boleh membuka panel konsol storan")

	# Bila pemain menaiki kapal semasa menu terbuka, menu ditutup.
	pemain.add_to_group("DalamKapal")
	await get_tree().process_frame
	_semak(not menu_stor.visible,
		"k2: menu storan ditutup bila pemain menaiki kapal")
	pemain.remove_from_group("DalamKapal")

	# --- Realtime panel vault/storan ---
	stor.set("player_dekat", true)
	menu_stor.visible = true
	await get_tree().process_frame
	var grid_simpanan: GridContainer = stor.get("grid_simpanan")
	_semak(grid_simpanan != null, "r2a: grid storan wujud")
	stor.get("simpanan").append({
		"id": "item_0009", "nama": "Steel", "ikon": IKON_STEEL,
		"ikon_path": "", "scene_path": "", "kuantiti": 1,
	})
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(_bilangan_slot_berisi(grid_simpanan) == 1
		and _teks_slot(grid_simpanan) == ["1"],
		"r2b: panel storan terbuka terus papar item baharu (kuantiti %s)"
		% str(_teks_slot(grid_simpanan)))
	stor.get("simpanan")[0]["kuantiti"] = 4
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(_teks_slot(grid_simpanan) == ["4"],
		"r2c: panel storan terbuka terus papar kuantiti baharu 4 (%s)"
		% str(_teks_slot(grid_simpanan)))
	stor.get("simpanan").append({
		"id": "item_0003", "nama": "Raw Silica", "ikon": IKON_STEEL,
		"ikon_path": "", "scene_path": "", "kuantiti": 2,
	})
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(_bilangan_slot_berisi(grid_simpanan) == 2
		and _teks_slot(grid_simpanan).size() == 2,
		"r2d: panel storan terbuka terus papar item kedua tanpa tutup/buka")

	# --- Realtime panel inventori kapal ---
	var kapal: Node2D = KAPAL_LOMBONG.instantiate()
	add_child(kapal)
	kapal.global_position = Vector2(300.0, 0.0)
	await get_tree().process_frame
	kapal.set_physics_process(false)
	kapal.call("_togol_panel_inventori")
	await get_tree().process_frame
	var panel: Control = kapal.get("_panel_inventori")
	_semak(panel != null and bool(panel.get("visible")),
		"r1a: panel inventori kapal terbuka")
	var grid_kapal: GridContainer = panel.get("grid_kapal")
	_semak(grid_kapal != null, "r1b: grid inventori kapal wujud")
	kapal.call("tambah_simpanan", {
		"id": "item_0009", "nama": "Steel", "ikon": IKON_STEEL,
		"scene_path": "",
	}, 1)
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(_bilangan_slot_berisi(grid_kapal) == 1
		and _teks_slot(grid_kapal) == ["1"],
		"r1c: panel inventori kapal terbuka terus papar hasil lombong 1 (%s)"
		% str(_teks_slot(grid_kapal)))
	kapal.call("tambah_simpanan", {
		"id": "item_0009", "nama": "Steel", "ikon": IKON_STEEL,
		"scene_path": "",
	}, 1)
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(_teks_slot(grid_kapal) == ["2"],
		"r1d: panel inventori kapal terbuka terus papar kuantiti 2 (%s)"
		% str(_teks_slot(grid_kapal)))
	kapal.call("tambah_simpanan", {
		"id": "item_0003", "nama": "Raw Silica", "ikon": IKON_STEEL,
		"scene_path": "",
	}, 1)
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(_bilangan_slot_berisi(grid_kapal) == 2,
		"r1e: panel inventori kapal terbuka terus papar item baharu")

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
