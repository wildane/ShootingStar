extends Node2D

# Ujian kesan menyala konsol/perabot:
#   n1 : pemain berjalan kaki dekat konsol Space Factory -> konsol menyala
#   n2 : pemain menaiki kapal dekat konsol -> konsol tidak menyala, tidak boleh ditekan
#   n3 : pemain turun kapal semula -> konsol menyala semula
#   n4 : perabot konsol lain (smelter, meja kajian, stesen cas, panel solar,
#        inverter) hanya berhighlight hijau bila pemain berjalan kaki

const KILANG := preload("res://scene/level_3/build_system/SpaceFactory/SpaceFactoryActual.tscn")
const PERABOT := [
	["Smelter", "res://scene/level_3/build_system/smelter/Smelter_Actual.tscn"],
	["Research", "res://scene/level_3/build_system/research_table/ResearchTable_Actual.tscn"],
	["Charging", "res://scene/level_3/build_system/ChargingStation/ChargingStationActual.tscn"],
	["Solar", "res://scene/level_3/build_system/SolarModule/SolarModuleActual.tscn"],
	["Inverter", "res://scene/level_3/build_system/PowerInverter/PowerInverterActual.tscn"],
]

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _hijau(warna: Color) -> bool:
	return warna.g > 0.8 and warna.g > warna.r + 0.3 and warna.g > warna.b + 0.3


func _tekan(pos: Vector2) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = pos
	ev.device = 0
	return ev


func _jalan() -> void:
	var pemain := CharacterBody2D.new()
	pemain.name = "PemainUjian"
	pemain.add_to_group("Player")
	add_child(pemain)

	# --- Space Factory: konsol menyala hanya bila berjalan kaki ---
	var kilang: Node2D = KILANG.instantiate()
	add_child(kilang)
	kilang.global_position = Vector2(0.0, 0.0)
	await get_tree().process_frame
	pemain.global_position = kilang.to_global(kilang.POSISI_KONSOL)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var cahaya: CanvasItem = kilang.get("_cahaya")
	var sinar: CanvasItem = kilang.get("_sinar")
	_semak(bool(kilang.get("menyala")) and cahaya != null and cahaya.visible
		and sinar != null and sinar.visible,
		"n1: pemain berjalan kaki dekat konsol Space Factory -> konsol menyala")

	# Tekan konsol semasa berjalan kaki membuka menu.
	var pos_konsol: Vector2 = get_viewport().get_canvas_transform() \
		* kilang.to_global(kilang.POSISI_KONSOL)
	kilang.call("_input", _tekan(pos_konsol))
	await get_tree().process_frame
	var menu: Control = kilang.get("_menu")
	_semak(menu != null and menu.visible,
		"n1b: pemain berjalan kaki masih boleh membuka panel konsol Space Factory")
	kilang.call("_tutup_menu")
	await get_tree().process_frame

	# Naik kapal: glow padam serta-merta dan konsol tidak boleh ditekan.
	pemain.add_to_group("DalamKapal")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_semak(not bool(kilang.get("menyala")) and not cahaya.visible and not sinar.visible,
		"n2: pemain menaiki kapal dekat konsol -> konsol tidak menyala/berglow")
	kilang.call("_input", _tekan(pos_konsol))
	await get_tree().process_frame
	_semak(menu != null and not menu.visible,
		"n2b: pemain dalam kapal tidak dapat membuka panel konsol Space Factory")

	# Turun kapal: glow menyala semula.
	pemain.remove_from_group("DalamKapal")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_semak(bool(kilang.get("menyala")) and cahaya.visible and sinar.visible,
		"n3: pemain turun kapal dan berjalan kaki dekat -> konsol menyala semula")

	# --- Perabot konsol lain: highlight hijau hanya untuk pemain berjalan kaki ---
	for data in PERABOT:
		var nama: String = str(data[0])
		var adegan: PackedScene = load(str(data[1]))
		var perabot: Node2D = adegan.instantiate()
		add_child(perabot)
		await get_tree().process_frame
		var sprite: Sprite2D = perabot.get_node_or_null("Sprite2D")
		if sprite == null:
			_semak(false, "n4-%s: Sprite2D tiada" % nama)
			perabot.queue_free()
			continue
		perabot.call("_on_body_entered", pemain)
		await get_tree().process_frame
		await get_tree().process_frame
		var hijau_berjalan: bool = _hijau(sprite.modulate)
		pemain.add_to_group("DalamKapal")
		await get_tree().process_frame
		await get_tree().process_frame
		var hijau_dalam_kapal: bool = _hijau(sprite.modulate)
		pemain.remove_from_group("DalamKapal")
		await get_tree().process_frame
		await get_tree().process_frame
		var hijau_semula: bool = _hijau(sprite.modulate)
		_semak(hijau_berjalan and not hijau_dalam_kapal and hijau_semula,
			"n4-%s: hijau bila berjalan kaki (%s), padam bila dalam kapal (%s), menyala semula (%s)"
			% [nama, str(hijau_berjalan), str(hijau_dalam_kapal), str(hijau_semula)])
		perabot.queue_free()
		await get_tree().process_frame

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
