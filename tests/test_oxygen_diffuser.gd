extends Node2D

## Ujian headless Oxygen Diffuser (SP):
## - tile jaringan sama dengan diffuser dapat O2; rangkaian lain tidak
## - pemain dalam kawasan aktif tak susut, tak perlu helmet/suit, durability kekal, O2 naik ke 100
## - di luar rangkaian O2 masih susut
## - dua diffuser dalam jaringan sama tak bertindih
## - buang diffuser atau floor kemas kini liputan

const StatusRef := preload("res://scene/astro/StatusPemain.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const PowerGridRef := preload("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
const DIFFUSER_SCENE := preload("res://scene/level_3/build_system/OxygenDiffuser/OxygenDiffuserActual.tscn")

class MockBuildGrid extends Node2D:
	const SAIZ_SEL: int = 16
	var _tile: Dictionary = {}
	func _ready() -> void:
		add_to_group("BuildGrid")

var lulus: bool = true
var _grid: Node2D = null
var _pemain: Node2D = null
var _status: Node = null
var _d1: Node2D = null
var _d2: Node2D = null

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu_frame(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func _jalan() -> void:
	PowerGridRef.reset()
	var mg := MockBuildGrid.new()
	mg.name = "BuildGrid"
	mg._tile = {
		Vector2i(0, 0): 0, Vector2i(1, 0): 0, Vector2i(2, 0): 0,
		Vector2i(5, 0): 0,
	}
	_grid = mg
	add_child(_grid)
	await _tunggu_frame(2)

	_pemain = load("res://scene/astro/astro2.tscn").instantiate()
	add_child(_pemain)
	_pemain.set_meta("local", true)
	await _tunggu_frame(2)
	if _pemain.has_node("StatusPemain"):
		_status = _pemain.get_node("StatusPemain")
	else:
		var s = StatusRef.new()
		s.name = "StatusPemain"
		_pemain.add_child(s)
		_status = s
	_status.set("rangkaian", false)
	_status.set_process(false)
	_pemain.set_physics_process(false)
	var sm = _pemain.get_node_or_null("StateMachine")
	if sm != null:
		sm.set_physics_process(false)

	PowerGridRef.tanda_kotor_semua("uji_mula")
	var sel0: Dictionary = PowerGridRef.sel_oksigen_aktif(get_tree())
	_semak(sel0.is_empty(), "D0: tiada diffuser tiada tile O2")

	_d1 = DIFFUSER_SCENE.instantiate() as Node2D
	add_child(_d1)
	_d1.global_position = Vector2(8.0, 8.0)
	await _tunggu_frame(2)
	var sel1: Dictionary = PowerGridRef.sel_oksigen_aktif(get_tree())
	_semak(sel1.has(Vector2i(0, 0)) and sel1.has(Vector2i(1, 0)) and sel1.has(Vector2i(2, 0)),
		"D1: semua tile rangkaian sama dapat O2 (%d tile)" % sel1.size())
	_semak(not sel1.has(Vector2i(5, 0)), "D2: tile rangkaian terpisah tiada O2")
	_semak(StatusRef.dalam_rangkaian_oksigen(Vector2(8.0, 8.0), self)
		and not StatusRef.dalam_rangkaian_oksigen(Vector2(88.0, 8.0), self),
		"D3: pos dalam jaringan O2 aktif, pos tile terpisah tidak")

	# Pemain dalam kawasan aktif: tak susut, tak perlu gear, naik 20/s ke 100.
	_pemain.global_position = Vector2(8.0, 8.0)
	EquipAuroraRef.set_item(_pemain, "head", "")
	EquipAuroraRef.set_item(_pemain, "body", "")
	_status.set("oxygen", 40.0)
	_status.set("_baki_oxygen", 0.0)
	_status.call("_langkah_tempatan", 1.0)
	var ox1: float = float(_status.get("oxygen"))
	_semak(is_equal_approx(ox1, 60.0), "D4: O2 naik 20/s dalam kawasan aktif (40 -> %.2f)" % ox1)
	_status.call("_langkah_tempatan", 2.5)
	_semak(is_equal_approx(float(_status.get("oxygen")), 100.0),
		"D5: O2 naik sampai 100 (%.2f)" % float(_status.get("oxygen")))
	_status.call("_langkah_tempatan", 5.0)
	_semak(is_equal_approx(float(_status.get("oxygen")), 100.0),
		"D6: O2 kekal 100 dalam kawasan aktif")

	# Gear dipakai dalam kawasan aktif: durability tidak turun.
	EquipAuroraRef.set_item(_pemain, "head", "item_0039")
	EquipAuroraRef.set_item(_pemain, "body", "item_0038")
	EquipAuroraRef.set_dura(_pemain, "head", 100)
	EquipAuroraRef.set_dura(_pemain, "body", 100)
	_status.set("_masa_helmet_dura", 59.9)
	_status.set("_masa_suit_dura", 59.9)
	_status.call("_langkah_tempatan", 0.2)
	_semak(EquipAuroraRef.dura_slot(_pemain, "head") == 100
		and EquipAuroraRef.dura_slot(_pemain, "body") == 100,
		"D7: durability helmet/suit tidak turun dalam kawasan aktif (%d, %d)" % [
			EquipAuroraRef.dura_slot(_pemain, "head"), EquipAuroraRef.dura_slot(_pemain, "body")])

	# Dua diffuser dalam jaringan sama tidak bertindih kesan.
	_d2 = DIFFUSER_SCENE.instantiate() as Node2D
	add_child(_d2)
	_d2.global_position = Vector2(24.0, 8.0)
	await _tunggu_frame(2)
	var sel2: Dictionary = PowerGridRef.sel_oksigen_aktif(get_tree())
	_semak(sel2.size() == sel1.size() and sel2.has(Vector2i(0, 0))
		and not sel2.has(Vector2i(5, 0)),
		"D8: dua diffuser jaringan sama tak tambah tile (%d vs %d)" % [sel2.size(), sel1.size()])
	_pemain.global_position = Vector2(8.0, 8.0)
	_status.set("oxygen", 20.0)
	_status.set("_baki_oxygen", 0.0)
	_status.call("_langkah_tempatan", 1.0)
	_semak(is_equal_approx(float(_status.get("oxygen")), 40.0),
		"D9: kadar O2 dua diffuser sama 20/s (20 -> %.2f)" % float(_status.get("oxygen")))

	# Di luar rangkaian: O2 masih susut macam biasa.
	EquipAuroraRef.set_item(_pemain, "head", "")
	EquipAuroraRef.set_item(_pemain, "body", "")
	_pemain.global_position = Vector2(88.0, 8.0)
	_status.set("oxygen", 40.0)
	_status.set("_baki_oxygen", 0.0)
	_status.call("_langkah_tempatan", 2.5)
	var ox_luar: float = float(_status.get("oxygen"))
	_semak(ox_luar < 39.0 and ox_luar > 37.0,
		"D10: di luar rangkaian O2 masih susut (40 -> %.2f)" % ox_luar)
	# Durability di luar rangkaian masih turun seperti lama.
	EquipAuroraRef.set_item(_pemain, "head", "item_0039")
	EquipAuroraRef.set_item(_pemain, "body", "item_0038")
	EquipAuroraRef.set_dura(_pemain, "head", 100)
	EquipAuroraRef.set_dura(_pemain, "body", 100)
	_status.set("_masa_helmet_dura", 59.9)
	_status.set("_masa_suit_dura", 59.9)
	_status.call("_langkah_tempatan", 0.2)
	_semak(EquipAuroraRef.dura_slot(_pemain, "head") < 100
		and EquipAuroraRef.dura_slot(_pemain, "body") < 100,
		"D11: durability masih turun di luar rangkaian (%d, %d)" % [
			EquipAuroraRef.dura_slot(_pemain, "head"), EquipAuroraRef.dura_slot(_pemain, "body")])

	# Buang satu diffuser: jaringan masih aktif kerana diffuser kedua ada.
	_d1.queue_free()
	await _tunggu_frame(3)
	var sel3: Dictionary = PowerGridRef.sel_oksigen_aktif(get_tree())
	_semak(sel3.size() == 3 and sel3.has(Vector2i(2, 0)),
		"D12: buang satu diffuser, jaringan masih aktif oleh diffuser lain")
	# Buang floor: liputan dikemas kini serta-merta.
	_grid.get("_tile").erase(Vector2i(2, 0))
	PowerGridRef.tanda_kotor_semua("uji_buang_floor")
	var sel4: Dictionary = PowerGridRef.sel_oksigen_aktif(get_tree())
	_semak(sel4.size() == 2 and sel4.has(Vector2i(0, 0))
		and not sel4.has(Vector2i(2, 0)),
		"D13: buang floor kemas kini liputan (%d tile)" % sel4.size())
	# Buang semua diffuser: liputan kosong dan O2 susut.
	_d2.queue_free()
	await _tunggu_frame(3)
	var sel5: Dictionary = PowerGridRef.sel_oksigen_aktif(get_tree())
	_semak(sel5.is_empty(), "D14: buang semua diffuser, liputan kosong")
	_pemain.global_position = Vector2(8.0, 8.0)
	_status.set("oxygen", 40.0)
	_status.set("_baki_oxygen", 0.0)
	EquipAuroraRef.set_item(_pemain, "head", "")
	EquipAuroraRef.set_item(_pemain, "body", "")
	_status.call("_langkah_tempatan", 2.5)
	var ox_tiada: float = float(_status.get("oxygen"))
	_semak(ox_tiada < 39.0 and ox_tiada > 37.0,
		"D15: selepas diffuser dibuang di tile sama O2 susut semula (40 -> %.2f)" % ox_tiada)

	print("UJIAN OXYGEN DIFFUSER: %s" % ("LULUS" if lulus else "GAGAL"))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
