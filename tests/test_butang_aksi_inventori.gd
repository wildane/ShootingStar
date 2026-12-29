extends Node2D
## Ujian headless: butang Use/Drop/Drop All pada panel inventori Ship, BAG
## dan Player. Butang sentiasa kelihatan; Use hanya aktif untuk makanan/minuman
## dari grid Player (bawah). Drop/Drop All aktif bila ada item dipilih.
## SP: --mod=sp (default)
## MP: --mod=mp --url=ws://127.0.0.1:8899 (fixture kapal 1 + beg 7)
const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const BEG_SCRIPT := preload("res://scene/level_3/build_system/beg/BegBarang.gd")
const STATUS_SCRIPT := preload("res://scene/astro/StatusPemain.gd")
const STORAGE_SCENE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const STEEL := {"id": "item_0009", "nama": "Steel", "ikon": null, "ikon_path": "", "scene_path": "", "kuantiti": 2}
const WATER := {"id": "item_0010", "nama": "Bottle of Water", "ikon": null, "ikon_path": "", "scene_path": "", "kuantiti": 2}
const PILL := {"id": "item_0013", "nama": "HP Pill", "ikon": null, "ikon_path": "", "scene_path": "", "kuantiti": 1}
const PROTEIN := {"id": "item_0012", "nama": "Protein Drink", "ikon": null, "ikon_path": "", "scene_path": "", "kuantiti": 1}
class KapalPalsu extends Node2D:
	var simpanan: Array[Dictionary] = []
	func boleh_simpan(_id: String) -> bool: return true
	func bilangan_simpanan(id: String) -> int:
		for e in simpanan:
			if str(e.get("id", "")) == id:
				return int(e.get("kuantiti", 0))
		return 0
	func tambah_simpanan(d: Dictionary, b: int = 1) -> int:
		for e in simpanan:
			if str(e.get("id", "")) == str(d.get("id", "")):
				e["kuantiti"] = int(e.get("kuantiti", 0)) + b
				return b
		var salinan := d.duplicate(true)
		salinan["kuantiti"] = b
		simpanan.append(salinan)
		return b
	func tolak_simpanan(id: String, b: int) -> int:
		for e in simpanan:
			if str(e.get("id", "")) == id:
				var ambil: int = mini(int(e.get("kuantiti", 0)), b)
				e["kuantiti"] = int(e.get("kuantiti", 0)) - ambil
				if int(e.get("kuantiti", 0)) <= 0:
					simpanan.erase(e)
				return ambil
		return 0
var MODE := "sp"
var URL := "ws://127.0.0.1:8899"
var lulus: bool = true
var _init := false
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
func _typed(senarai: Array) -> Array[Dictionary]:
	var hasil: Array[Dictionary] = []
	for e in senarai:
		hasil.append(e.duplicate(true))
	return hasil
func _set_inv(senarai: Array) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
func _pilihan(panel, data: Variant, dari_kapal: bool) -> void:
	panel.call("_papar_keterangan", data, dari_kapal)
	await get_tree().process_frame
func _semak_butang(panel, label: String) -> void:
	var u: Button = panel.get("butang_use")
	var d: Button = panel.get("butang_drop")
	var da: Button = panel.get("butang_drop_semua")
	_semak(u != null and d != null and da != null, label + ": ketiga-tiga butang wujud")
	if u == null or d == null or da == null:
		return
	_semak(u.visible and d.visible and da.visible
		and u.text == "Use" and d.text == "Drop" and da.text == "Drop All",
		label + ": Use/Drop/Drop All sentiasa kelihatan")
func _item_inv(id: String) -> Variant:
	for e in get_node("/root/InventoryManager").senarai_barang:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			return e
	return null
func _qty_inv(id: String) -> int:
	var e = _item_inv(id)
	return int(e.get("kuantiti", 0)) if typeof(e) == TYPE_DICTIONARY else 0
func _jumlah(senarai: Array, id: String) -> int:
	var n := 0
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n
func _shutdown_sp(pemain: Node, status: Node) -> void:
	if is_instance_valid(status):
		status.queue_free()
	if is_instance_valid(pemain):
		pemain.queue_free()
func _uji_sp() -> void:
	var pemain := CharacterBody2D.new()
	pemain.name = "PemainUji"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	add_child(pemain)
	pemain.global_position = Vector2(1000.0, 1020.0)
	var status = STATUS_SCRIPT.new()
	status.name = "StatusPemain"
	pemain.add_child(status)
	status.set_process(false)
	_set_inv([])
	await get_tree().process_frame
	# --- SHIP: butang sentiasa ada; Use disabled untuk grid Ship ---
	var kapal := KapalPalsu.new()
	add_child(kapal)
	kapal.simpanan = _typed([STEEL, WATER])
	var ship = SHIP_PANEL.new()
	add_child(ship)
	ship.sediakan(kapal, "kapal")
	ship.visible = true
	await get_tree().process_frame
	_semak_butang(ship, "SP Ship")
	_semak(ship.butang_use.disabled and ship.butang_drop.disabled and ship.butang_drop_semua.disabled,
		"SP Ship: tanpa pilihan semua butang disabled")
	await _pilihan(ship, kapal.simpanan[0], true)
	_semak(ship.butang_use.visible and ship.butang_use.disabled \
		and ship.butang_drop.visible and not ship.butang_drop.disabled \
		and ship.butang_drop_semua.visible and not ship.butang_drop_semua.disabled,
		"SP Ship: Steel dipilih -> Use disabled, Drop/Drop All aktif")
	await _pilihan(ship, kapal.simpanan[1], true)
	_semak(ship.butang_use.visible and ship.butang_use.disabled \
		and ship.butang_drop.visible and not ship.butang_drop.disabled \
		and ship.butang_drop_semua.visible and not ship.butang_drop_semua.disabled,
		"SP Ship: Bottle of Water dari grid Ship -> Use disabled, Drop aktif")
	ship.butang_use.pressed.emit()
	await get_tree().process_frame
	_semak(kapal.bilangan_simpanan("item_0010") == 2 \
		and absf(float(status.get("_pulih_thirsty"))) <= 0.01,
		"SP Ship: Use air dari grid Ship ditolak; stok kapal dan Thirsty kekal")
	ship.butang_drop.pressed.emit()
	await get_tree().process_frame
	_semak(kapal.bilangan_simpanan("item_0010") == 1,
		"SP Ship: Drop untuk air dari grid Ship kekal berfungsi")
	ship.butang_drop_semua.pressed.emit()
	await get_tree().process_frame
	_semak(kapal.bilangan_simpanan("item_0010") == 0,
		"SP Ship: Drop All buang baki stack air dari grid Ship")
	# --- SHIP panel, grid Player (bawah): Use aktif untuk makanan/minuman ---
	_set_inv([WATER, STEEL])
	ship.call("segarkan")
	await get_tree().process_frame
	var air_player = _item_inv("item_0010")
	await _pilihan(ship, air_player, false)
	_semak(ship.butang_use.visible and not ship.butang_use.disabled \
		and ship.butang_drop.visible and not ship.butang_drop.disabled,
		"SP Ship->Player: Bottle of Water grid Player -> Use aktif")
	ship.butang_use.pressed.emit()
	await get_tree().process_frame
	_semak(_qty_inv("item_0010") == 1 \
		and absf(float(status.get("_pulih_thirsty")) - 45.0) <= 0.01,
		"SP Ship->Player: Use dari grid Player guna inventori Player (Thirsty +45)")
	# --- PLAYER: butang sentiasa ada; makan/minum dari grid Player ---
	var player_panel = SHIP_PANEL.new()
	add_child(player_panel)
	player_panel.sediakan(null, "pemain")
	player_panel.visible = true
	_set_inv([STEEL, WATER])
	player_panel.call("segarkan")
	await get_tree().process_frame
	_semak_butang(player_panel, "SP Player")
	_semak(player_panel.butang_use.disabled and player_panel.butang_drop.disabled,
		"SP Player: tanpa pilihan Use/Drop disabled")
	await _pilihan(player_panel, _item_inv("item_0009"), false)
	_semak(player_panel.butang_use.visible and player_panel.butang_use.disabled \
		and not player_panel.butang_drop.disabled,
		"SP Player: Steel dipilih -> Use disabled, Drop aktif")
	status.set("_pulih_thirsty", 0.0)
	await _pilihan(player_panel, _item_inv("item_0010"), false)
	_semak(player_panel.butang_use.visible and not player_panel.butang_use.disabled,
		"SP Player: Bottle of Water dipilih -> Use aktif")
	player_panel.butang_use.pressed.emit()
	await get_tree().process_frame
	_semak(_qty_inv("item_0010") == 1 \
		and absf(float(status.get("_pulih_thirsty")) - 45.0) <= 0.01,
		"SP Player: Use Bottle of Water -> stok Player -1, Thirsty +45")
	# HP Pill dan Protein Drink: Use aktif di grid Player, disabled di grid lain.
	_set_inv([PILL.duplicate(true), PROTEIN.duplicate(true)])
	player_panel.call("segarkan")
	await get_tree().process_frame
	await _pilihan(player_panel, _item_inv("item_0013"), false)
	_semak(player_panel.butang_use.visible and not player_panel.butang_use.disabled \
		and player_panel.butang_use.text == "Use",
		"SP Player: HP Pill dipilih -> Use aktif")
	await _pilihan(player_panel, _item_inv("item_0012"), false)
	_semak(player_panel.butang_use.visible and not player_panel.butang_use.disabled \
		and player_panel.butang_use.text == "Use",
		"SP Player: Protein Drink dipilih -> Use aktif")
	player_panel.butang_use.pressed.emit()
	await get_tree().process_frame
	_semak(_qty_inv("item_0012") == 0 and _qty_inv("item_0013") == 1,
		"SP Player: Use Protein Drink -> stok Player -1")
	kapal.simpanan = _typed([PILL.duplicate(true)])
	ship.call("segarkan")
	await get_tree().process_frame
	await _pilihan(ship, kapal.simpanan[0], true)
	_semak(ship.butang_use.visible and ship.butang_use.disabled,
		"SP Ship: HP Pill dari grid Ship -> Use disabled")
	ship.butang_use.pressed.emit()
	await get_tree().process_frame
	_semak(kapal.bilangan_simpanan("item_0013") == 1,
		"SP Ship: Use HP Pill dari grid Ship ditolak; stok kapal kekal")
	# --- BAG: butang sentiasa ada; Use disabled untuk grid BAG ---
	var beg = BEG_SCRIPT.spawn(self, Vector2(1200.0, 1000.0), [WATER.duplicate(true), STEEL.duplicate(true)])
	await get_tree().process_frame
	await get_tree().process_frame
	beg.call("_togol_panel")
	var bag_panel = beg.get("_panel")
	await get_tree().process_frame
	_semak_butang(bag_panel, "SP BAG")
	_semak(bag_panel.butang_use.disabled and bag_panel.butang_drop.disabled,
		"SP BAG: tanpa pilihan Use/Drop disabled")
	var air_beg = beg.call("_cari_entri", "item_0010")
	await _pilihan(bag_panel, air_beg, true)
	_semak(bag_panel.butang_use.visible and bag_panel.butang_use.disabled \
		and bag_panel.butang_drop.visible and not bag_panel.butang_drop.disabled \
		and bag_panel.butang_drop_semua.visible and not bag_panel.butang_drop_semua.disabled,
		"SP BAG: Bottle of Water dari grid BAG -> Use disabled, Drop/Drop All aktif")
	bag_panel.butang_use.pressed.emit()
	await get_tree().process_frame
	_semak(int(beg.call("bilangan_simpanan", "item_0010")) == 2,
		"SP BAG: Use dari grid BAG ditolak")
	bag_panel.butang_drop.pressed.emit()
	await get_tree().process_frame
	var ada_beg_baru := false
	for b in get_tree().get_nodes_in_group("BegBarang"):
		if b != beg and b is Node2D and int(b.call("bilangan_simpanan", "item_0010")) == 1:
			ada_beg_baru = true
	_semak(int(beg.call("bilangan_simpanan", "item_0010")) == 1 and ada_beg_baru,
		"SP BAG: Drop mengurangkan stok BAG dan hasilkan beg baharu")
	beg.call("_tutup_panel")
	beg.queue_free()
	ship.queue_free()
	player_panel.queue_free()
	kapal.queue_free()
	await get_tree().process_frame
	# --- STORAGE: butang Use + item equipped tidak disenaraikan ---
	var storage = STORAGE_SCENE.instantiate()
	add_child(storage)
	storage.global_position = Vector2(1400.0, 1000.0)
	await get_tree().process_frame
	storage.menu_ui.show()
	_set_inv([WATER.duplicate(true), STEEL.duplicate(true), PILL.duplicate(true)])
	storage.call("_kemas_kini_senarai")
	await get_tree().process_frame
	await _pilihan(storage, _item_inv("item_0010"), false)
	_semak(storage.butang_use != null and storage.butang_use.visible \
		and not storage.butang_use.disabled \
		and storage.butang_drop.visible and not storage.butang_drop.disabled \
		and storage.butang_drop_semua.visible and not storage.butang_drop_semua.disabled,
		"SP Storage: Bottle of Water grid Player -> Use/Drop/Drop All aktif")
	status.set("_pulih_thirsty", 0.0)
	storage.butang_use.pressed.emit()
	await get_tree().process_frame
	_semak(_qty_inv("item_0010") == 1 \
		and absf(float(status.get("_pulih_thirsty")) - 45.0) <= 0.01,
		"SP Storage: Use Bottle of Water -> stok -1, Thirsty +45")
	await _pilihan(storage, _item_inv("item_0013"), false)
	_semak(storage.butang_use.visible and not storage.butang_use.disabled \
		and storage.butang_use.text == "Use",
		"SP Storage: HP Pill grid Player -> Use aktif")
	storage.butang_use.pressed.emit()
	await get_tree().process_frame
	_semak(_qty_inv("item_0013") == 0,
		"SP Storage: Use HP Pill dari grid Player -> stok -1")
	await _pilihan(storage, _item_inv("item_0009"), false)
	_semak(storage.butang_use.visible and storage.butang_use.disabled \
		and storage.butang_use.text == "Use",
		"SP Storage: Steel grid Player -> Use disabled")
	storage.set("simpanan", _typed([WATER.duplicate(true), PILL.duplicate(true)]))
	storage.call("_kemas_kini_senarai")
	await get_tree().process_frame
	await _pilihan(storage, (storage.get("simpanan") as Array)[0], true)
	_semak(storage.butang_use.visible and storage.butang_use.disabled \
		and storage.butang_drop.visible and not storage.butang_drop.disabled,
		"SP Storage: Bottle of Water grid Storage -> Use disabled, Drop aktif")
	await _pilihan(storage, (storage.get("simpanan") as Array)[1], true)
	_semak(storage.butang_use.visible and storage.butang_use.disabled,
		"SP Storage: HP Pill grid Storage -> Use disabled")
	# Equipment yang sedang dipakai kekal dalam inventori tetapi tidak
	# disenaraikan dalam grid Player Storage dan tidak dipindah oleh Up.
	_set_inv([STEEL.duplicate(true),
		EquipAuroraRef.data_item("head"), EquipAuroraRef.data_item("backpack")])
	pemain.set_meta(EquipAuroraRef.META_SLOT, {"head": "item_0039", "backpack": "item_0042"})
	pemain.set_meta(EquipAuroraRef.META_MASK, 2 | 16)
	storage.set("simpanan", [])
	storage.call("_kemas_kini_senarai")
	await get_tree().process_frame
	var id_grid: Array = []
	for anak in storage.grid_beg.get_children():
		if anak.get("data") != null and typeof(anak.get("data")) == TYPE_DICTIONARY \
				and not (anak.get("data") as Dictionary).is_empty():
			id_grid.append(str(anak.get("data").get("id", "")))
	_semak(id_grid.has("item_0009") and not id_grid.has("item_0039")
		and not id_grid.has("item_0042"),
		"SP Storage: helmet/backpack equipped tidak disenaraikan; Steel kekal")
	storage.call("_naik_semua")
	await get_tree().process_frame
	_semak(_jumlah(storage.get("simpanan"), "item_0009") == 2 \
		and _jumlah(storage.get("simpanan"), "item_0039") == 0 \
		and _jumlah(storage.get("simpanan"), "item_0042") == 0 \
		and _qty_inv("item_0039") == 1 and _qty_inv("item_0042") == 1,
		"SP Storage: Up pindah item belum dipakai sahaja; equipment kekal")
	pemain.remove_meta(EquipAuroraRef.META_SLOT)
	pemain.remove_meta(EquipAuroraRef.META_MASK)
	storage.queue_free()
	await get_tree().process_frame
func _uji_updown_slot_dilindungi_sp() -> void:
	var pemain := _pemain_tempatan()
	if pemain == null:
		pemain = CharacterBody2D.new()
		pemain.name = "PemainUjiLindung"
		pemain.add_to_group("Player")
		pemain.set_meta("local", true)
		add_child(pemain)
	if pemain.get_node_or_null("StatusPemain") == null:
		var status = STATUS_SCRIPT.new()
		status.name = "StatusPemain"
		pemain.add_child(status)
		status.set_process(false)
	_set_inv([])
	await get_tree().process_frame
	var alat := {"id": "item_0045", "nama": "Drill", "ikon": null,
		"ikon_path": "", "scene_path": "", "kuantiti": 1}
	var senjata := {"id": "drone_ringan", "nama": "Mk I Combat Drone", "ikon": null,
		"ikon_path": "", "scene_path": "", "kuantiti": 1}
	var silica := {"id": "item_0003", "nama": "Raw Silica", "ikon": null,
		"ikon_path": "", "scene_path": "", "kuantiti": 1}
	# Pilihan Tool / Weapon disimpan pada pemain dan kekal antara paparan.
	_set_inv([alat.duplicate(true), senjata.duplicate(true)])
	var tw = SHIP_PANEL.new()
	add_child(tw)
	tw.sediakan(null, "pemain_tools_weapon")
	await get_tree().process_frame
	tw.call("_pilih_untuk_slot_tool_weapon", {"id": "item_0045", "nama": "Drill"})
	tw.call("_pilih_untuk_slot_tool_weapon", {"id": "drone_ringan", "nama": "Mk I Combat Drone"})
	await get_tree().process_frame
	tw.queue_free()
	await get_tree().process_frame
	var tw2 = SHIP_PANEL.new()
	add_child(tw2)
	tw2.sediakan(null, "pemain_tools_weapon")
	await get_tree().process_frame
	_semak(str(tw2.call("id_slot_tool_weapon", "right_hand")) == "item_0045"
			and str(tw2.call("id_slot_tool_weapon", "drone")) == "drone_ringan",
		"SP Tools/Weapon: pilihan Right Hand/Drone kekal selepas panel dibuka semula")
	tw2.queue_free()
	await get_tree().process_frame
	pemain.set_meta(EquipAuroraRef.META_SLOT, {"head": "item_0039", "backpack": "item_0042"})
	pemain.set_meta(EquipAuroraRef.META_MASK, 2 | 16)
	var isi_penuh: Array = [STEEL.duplicate(true), silica.duplicate(true),
		EquipAuroraRef.data_item("head"), EquipAuroraRef.data_item("backpack"),
		alat.duplicate(true), senjata.duplicate(true)]
	# Ship Up/Down: skip Equipment + Tool/Weapon, item lain berpindah.
	_set_inv(isi_penuh)
	var kapal := KapalPalsu.new()
	add_child(kapal)
	kapal.simpanan = _typed([])
	var ship = SHIP_PANEL.new()
	add_child(ship)
	ship.sediakan(kapal, "kapal")
	await get_tree().process_frame
	ship.call("_naik_semua")
	await get_tree().process_frame
	_semak(_jumlah(kapal.simpanan, "item_0009") == 2
			and _jumlah(kapal.simpanan, "item_0003") == 1
			and _jumlah(kapal.simpanan, "item_0039") == 0
			and _jumlah(kapal.simpanan, "item_0042") == 0
			and _jumlah(kapal.simpanan, "item_0045") == 0
			and _jumlah(kapal.simpanan, "drone_ringan") == 0
			and _qty_inv("item_0039") == 1
			and _qty_inv("item_0042") == 1 and _qty_inv("item_0045") == 1
			and _qty_inv("drone_ringan") == 1,
		"SP Ship: Up skip Equipment + Tool/Weapon; Steel/Silica berpindah")
	kapal.simpanan = _typed([STEEL.duplicate(true),
		EquipAuroraRef.data_item("head"), EquipAuroraRef.data_item("backpack"),
		alat.duplicate(true), senjata.duplicate(true)])
	_set_inv([])
	ship.call("_turun_semua")
	await get_tree().process_frame
	_semak(_jumlah(get_node("/root/InventoryManager").senarai_barang, "item_0009") == 2
			and _qty_inv("item_0042") == 0 and _qty_inv("item_0045") == 0
			and _qty_inv("drone_ringan") == 0
			and _jumlah(kapal.simpanan, "item_0039") == 1
			and _jumlah(kapal.simpanan, "item_0042") == 1
			and _jumlah(kapal.simpanan, "item_0045") == 1
			and _jumlah(kapal.simpanan, "drone_ringan") == 1,
		"SP Ship: Down skip Equipment + Tool/Weapon; Steel berpindah ke Player")
	ship.queue_free()
	kapal.queue_free()
	await get_tree().process_frame
	# Storage Up/Down: skip Equipment + Tool/Weapon, item lain berpindah.
	var storage = STORAGE_SCENE.instantiate()
	add_child(storage)
	await get_tree().process_frame
	_set_inv(isi_penuh)
	storage.set("simpanan", _typed([]))
	storage.call("_kemas_kini_senarai")
	storage.call("_naik_semua")
	await get_tree().process_frame
	_semak(_jumlah(storage.get("simpanan"), "item_0009") == 2
			and _jumlah(storage.get("simpanan"), "item_0003") == 1
			and _jumlah(storage.get("simpanan"), "item_0039") == 0
			and _jumlah(storage.get("simpanan"), "item_0042") == 0
			and _jumlah(storage.get("simpanan"), "item_0045") == 0
			and _jumlah(storage.get("simpanan"), "drone_ringan") == 0
			and _qty_inv("item_0039") == 1
			and _qty_inv("item_0042") == 1 and _qty_inv("item_0045") == 1
			and _qty_inv("drone_ringan") == 1,
		"SP Storage: Up skip Equipment + Tool/Weapon; Steel/Silica berpindah")
	storage.set("simpanan", _typed([STEEL.duplicate(true),
		EquipAuroraRef.data_item("head"), EquipAuroraRef.data_item("backpack"),
		alat.duplicate(true), senjata.duplicate(true)]))
	_set_inv([])
	storage.call("_turun_semua")
	await get_tree().process_frame
	_semak(_jumlah(get_node("/root/InventoryManager").senarai_barang, "item_0009") == 2
			and _qty_inv("item_0042") == 0 and _qty_inv("item_0045") == 0
			and _qty_inv("drone_ringan") == 0
			and _jumlah(storage.get("simpanan"), "item_0039") == 1
			and _jumlah(storage.get("simpanan"), "item_0042") == 1
			and _jumlah(storage.get("simpanan"), "item_0045") == 1
			and _jumlah(storage.get("simpanan"), "drone_ringan") == 1,
		"SP Storage: Down skip Equipment + Tool/Weapon; Steel berpindah ke Player")
	storage.queue_free()
	await get_tree().process_frame
	pemain.remove_meta(EquipAuroraRef.META_SLOT)
	pemain.remove_meta(EquipAuroraRef.META_MASK)
	pemain.remove_meta(SHIP_PANEL.META_TOOL_WEAPON)
func _pemain_tempatan() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and bool(p.get_meta("local", false)):
			return p as Node2D
	return null
func _kapal_server_id(id: int) -> Node2D:
	for k in get_tree().get_nodes_in_group("Spaceship"):
		if k is Node2D and is_instance_valid(k) and int(k.get_meta("id_server", 0)) == id:
			return k as Node2D
	return null
func _beg_server_id(id: int) -> Node2D:
	for b in get_tree().get_nodes_in_group("BegBarang"):
		if b is Node2D and is_instance_valid(b) and int(b.get_meta("id_server", 0)) == id:
			return b as Node2D
	return null
func _bilangan_simpanan_node(nod: Node2D, id: String) -> int:
	var n := 0
	var simpanan = nod.get("simpanan")
	if typeof(simpanan) != TYPE_ARRAY:
		return 0
	for e in simpanan:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n
func _cari_entri_node(nod: Node2D, id: String) -> Variant:
	var simpanan = nod.get("simpanan")
	if typeof(simpanan) != TYPE_ARRAY:
		return null
	for e in simpanan:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			return e
	return null
func _on_init(_d: Dictionary) -> void:
	_init = true
func _uji_mp() -> void:
	_init = false
	if not NetworkManager.init_received.is_connected(_on_init):
		NetworkManager.init_received.connect(_on_init)
	NetworkManager.connect_server(URL, "butang.aksi@shootingstar.test", "B")
	var akhir := Time.get_ticks_msec() + 7000
	while Time.get_ticks_msec() < akhir and not _init:
		await get_tree().process_frame
	_semak(_init, "MP0: klien bersambung ke server ujian dan terima init")
	if not _init:
		return
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	var level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(level)
	await _tunggu(1000)
	var pemain := _pemain_tempatan()
	_semak(pemain != null, "MP1: pemain tempatan wujud")
	if pemain == null:
		return
	pemain.global_position = Vector2(175.0, 200.0) # kapal 34 px, beg 39 px
	var tunggu := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < tunggu and (_kapal_server_id(1) == null or _beg_server_id(7) == null):
		await get_tree().process_frame
	var kapal := _kapal_server_id(1)
	var beg := _beg_server_id(7)
	_semak(kapal != null and beg != null, "MP2: kapal 1 dan beg 7 dari server wujud")
	if kapal == null or beg == null:
		return
	await _tunggu(600)
	# --- SHIP panel MP ---
	kapal.call("buka_panel_inventori")
	await get_tree().process_frame
	var panel = kapal.get("_panel_inventori")
	_semak(panel != null and panel.visible, "MP3: panel Ship Inventory terbuka")
	if panel == null:
		return
	_semak_butang(panel, "MP Ship")
	_semak(panel.butang_use.disabled and panel.butang_drop.disabled and panel.butang_drop_semua.disabled,
		"MP Ship: tanpa pilihan semua butang disabled")
	var air_kapal = _cari_entri_node(kapal, "item_0010")
	await _pilihan(panel, air_kapal, true)
	_semak(panel.butang_use.visible and panel.butang_use.disabled \
		and panel.butang_drop.visible and not panel.butang_drop.disabled \
		and panel.butang_drop_semua.visible and not panel.butang_drop_semua.disabled,
		"MP Ship: Bottle of Water dari grid Ship -> Use disabled, Drop/Drop All aktif")
	panel.butang_use.pressed.emit()
	await _tunggu(400)
	_semak(_bilangan_simpanan_node(kapal, "item_0010") == 2,
		"MP Ship: Use air dari grid Ship ditolak server; stok kapal kekal")
	# Pindah 1 air dari Ship ke Player menggunakan laluan sedia ada.
	panel.call("_pindah_satu", air_kapal, true)
	var tunggu_p := Time.get_ticks_msec() + 2500
	while Time.get_ticks_msec() < tunggu_p \
			and (_bilangan_simpanan_node(kapal, "item_0010") != 1 or _item_inv("item_0010") == null):
		await get_tree().process_frame
	await _pilihan(panel, _item_inv("item_0010"), false)
	_semak(panel.butang_use.visible and not panel.butang_use.disabled \
		and _bilangan_simpanan_node(kapal, "item_0010") == 1,
		"MP Ship->Player: Bottle of Water grid Player -> Use aktif")
	panel.butang_use.pressed.emit()
	var tunggu_g := Time.get_ticks_msec() + 2500
	while Time.get_ticks_msec() < tunggu_g and _item_inv("item_0010") != null:
		await get_tree().process_frame
	_semak(_item_inv("item_0010") == null and _bilangan_simpanan_node(kapal, "item_0010") == 1,
		"MP Ship->Player: Use dari grid Player guna laluan item_guna; stok kapal kekal")
	kapal.call("_tutup_panel_inventori")
	await get_tree().process_frame
	# --- BAG panel MP ---
	beg.call("_togol_panel")
	await get_tree().process_frame
	var bag_panel = beg.get("_panel")
	_semak(bag_panel != null and bag_panel.visible, "MP4: panel BAG INVENTORY terbuka")
	if bag_panel == null:
		return
	_semak_butang(bag_panel, "MP BAG")
	var air_beg = _cari_entri_node(beg, "item_0010")
	await _pilihan(bag_panel, air_beg, true)
	_semak(bag_panel.butang_use.visible and bag_panel.butang_use.disabled \
		and bag_panel.butang_drop.visible and not bag_panel.butang_drop.disabled \
		and bag_panel.butang_drop_semua.visible and not bag_panel.butang_drop_semua.disabled,
		"MP BAG: Bottle of Water dari grid BAG -> Use disabled, Drop/Drop All aktif")
	bag_panel.butang_use.pressed.emit()
	await _tunggu(400)
	_semak(_bilangan_simpanan_node(beg, "item_0010") == 2,
		"MP BAG: Use dari grid BAG ditolak; stok beg kekal")
	bag_panel.butang_drop.pressed.emit()
	var tunggu_b := Time.get_ticks_msec() + 2500
	while Time.get_ticks_msec() < tunggu_b and _bilangan_simpanan_node(beg, "item_0010") != 1:
		await get_tree().process_frame
	_semak(_bilangan_simpanan_node(beg, "item_0010") == 1,
		"MP BAG: Drop mengurangkan stok BAG melalui server")
	beg.call("_tutup_panel")
	await _tunggu(200)
func _jalan() -> void:
	if MODE == "mp":
		await _uji_mp()
		NetworkManager.putuskan()
		if NetworkManager.init_received.is_connected(_on_init):
			NetworkManager.init_received.disconnect(_on_init)
	else:
		await _uji_sp()
		await _uji_updown_slot_dilindungi_sp()
	await get_tree().process_frame
	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
