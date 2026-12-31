extends Node2D

## Ujian grid nav fizikal: perabot dalam base mesti menghalang sel;
## gate permanen (Doorway_Actual) hanya buka sel interaksinya;
## pintu binaan dan lantai kosong kekal boleh lalu.

const BotNavLombongRef := preload("res://bot/lombong/BotNavLombong.gd")

class BotUji extends Node2D:
	const JEJARI_LALUAN := 18.0
	const MASK_HALANGAN := 2 | 4 | 8 | 16 | 128
	const MASK_GRID := 2 | 4 | 16
	const HAD_GRID := 1600
	const GRID_SIZES := [16, 8, 4]
	const JARAK_SAMPAI := 3.0
	const KOTAK_BASE_MIN := Vector2(36.0, 116.0)
	const KOTAK_BASE_MAKS := Vector2(252.0, 332.0)
	var _pemain: Node2D = null
	var _level: Node = null
	var _gate = null
	var bot_pulih = null
	func _log(_teks: String) -> void:
		pass
	func _di_base() -> bool:
		return true
	func kamus_meteorit() -> Dictionary:
		return {}

class BuildGridUji extends Node:
	var _tile: Dictionary = {}

class PintuUji extends StaticBody2D:
	var player_in_range := false

var lulus := true

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _badan(ibu: Node, pos: Vector2, saiz: Vector2, lapisan: int = 2) -> StaticBody2D:
	var b := StaticBody2D.new()
	b.collision_layer = lapisan
	b.collision_mask = 0
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = saiz
	cs.shape = r
	b.add_child(cs)
	ibu.add_child(b)
	b.global_position = pos
	return b

func _fizik(n: int = 3) -> void:
	for i in n:
		await get_tree().physics_frame

func _sedia_bot() -> Dictionary:
	var bot := BotUji.new()
	add_child(bot)
	var pemain := Node2D.new()
	bot.add_child(pemain)
	bot._pemain = pemain
	pemain.global_position = Vector2(8.0, 8.0)
	var nav = BotNavLombongRef.new(bot)
	return {"bot": bot, "nav": nav}

func _ready() -> void:
	call_deferred("_jalan")

func _jalan() -> void:
	await _fizik(2)
	var b := _sedia_bot()
	var bot: BotUji = b["bot"]
	# 1) Perabot nipis (2px) dalam sel (2,0) mesti menyekat sel itu.
	var thin := _badan(self, Vector2(44.0, 8.0), Vector2(2.0, 12.0))
	await _fizik(2)
	var nav = b["nav"]
	var sel_perabot := Vector2i(32, 0) # pusat (40,8), sel grid (2,0)
	_semak(not nav._e()._walkable_fizik(sel_perabot, 16, false),
		"P1: perabot nipis 2px sekat sel grid (radius badan)")
	var path: Array = nav.astar_path(Vector2(8.0, 8.0), Vector2(72.0, 8.0), 16, false)
	var potong := false
	for p in path:
		var v: Vector2 = p
		if v.x > 32.0 and v.x < 48.0 and v.y >= 0.0 and v.y < 16.0:
			potong = true
	_semak(not path.is_empty() and not potong,
		"P2: A* dari (8,8) ke (72,8) tidak melalui sel perabot (%d titik)" % path.size())
	# 2) Bot masih boleh sampai ke titik interaksi di tepi perabot.
	var path_dekat: Array = nav.astar_path(Vector2(8.0, 8.0), Vector2(40.0, 24.0), 16, false)
	_semak(not path_dekat.is_empty() and (path_dekat.back() as Vector2).distance_to(Vector2(40.0, 24.0)) <= 10.0,
		"P3: path ke titik interaksi sebelah perabot masih wujud")
	thin.queue_free()
	await _fizik(2)
	nav._e()._grid_static.clear()

	# 3) Tiada kotak gate buta: perabot di kawasan bekas hardcode tetap menyekat.
	var kotak_perabot := _badan(self, Vector2(136.0, 184.0), Vector2(16.0, 16.0))
	await _fizik(2)
	var sel_gate := Vector2i(128, 176) # pusat (136,184), dalam bekas kotak 128..156 / 148..200
	_semak(not nav._e()._walkable_fizik(sel_gate, 16, false),
		"P4: perabot dalam bekas kotak gate lama tetap disekat")
	# 4) Gate permanen sebenar buka sel interaksinya sahaja.
	var pintu := PintuUji.new()
	pintu.add_to_group("Pintu")
	add_child(pintu)
	pintu.global_position = Vector2(141.0, 186.0)
	await _fizik(2)
	nav._e()._grid_static.clear()
	_semak(nav._e()._walkable_fizik(sel_gate, 16, false),
		"P5: sel interaksi gate permanen boleh dilalui")
	var sel_jauh := Vector2i(0, 0) # pusat (8,8), di luar zon gate
	kotak_perabot.global_position = Vector2(8.0, 8.0)
	await _fizik(2)
	nav._e()._grid_static.clear()
	_semak(not nav._e()._walkable_fizik(sel_jauh, 16, false),
		"P6: perabot di luar zon gate masih disekat")
	kotak_perabot.queue_free()
	pintu.queue_free()
	await _fizik(2)

	# 5) Pintu binaan (tile JENIS_PINTU=2) kekal boleh lalu.
	var bg := BuildGridUji.new()
	bg.name = "BuildGrid"
	bg.add_to_group("BuildGrid")
	bg._tile[Vector2i(4, 4)] = 2
	add_child(bg)
	var pintu_bina := _badan(self, Vector2(72.0, 72.0), Vector2(16.0, 16.0))
	await _fizik(2)
	nav._e()._grid_static.clear()
	_semak(nav._e()._walkable_fizik(Vector2i(64, 64), 16, false),
		"P7: pintu binaan biasa kekal boleh lalu")
	pintu_bina.queue_free()
	bg.queue_free()
	await _fizik(2)

	# 6) Lantai kosong kekal boleh lalu.
	nav._e()._grid_static.clear()
	_semak(nav._e()._walkable_fizik(Vector2i(192, 96), 16, false),
		"P8: lantai kosong kekal boleh lalu")

	print("LULUS=%s" % str(lulus))
	b["bot"].queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
