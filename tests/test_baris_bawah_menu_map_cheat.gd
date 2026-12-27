extends Node2D

## Ujian regresi baris bawah HUD kanan (SP: default, MP: -- --mod=mp):
## - Butang MENU, PETA dan CHEAT duduk dalam satu HBoxContainer yang dikunci
##   dekat bottom kanan skrin.
## - Urutan dari kanan: MENU (paling kanan), PETA di kirinya, CHEAT di kiri lagi.
## - Butang bukan dalam container berasingan terus di CanvasLayer.
## - MP membuang butang cheat; HBox tinggal PETA dan MENU.

const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")

var lulus: bool = true
var mp_mode: bool = false

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _jalan() -> void:
	await get_tree().process_frame
	NetworkManager.aktif = mp_mode
	NetworkManager.mod_server = false
	var level: Node = LEVEL_SCENE.instantiate()
	add_child(level)
	await _tunggu(300)

	var canvas := level.get_node_or_null("CanvasLayer") as CanvasLayer
	var baris := level.get_node_or_null("CanvasLayer/BarisBawahKanan") as HBoxContainer
	_semak(baris != null, "B0: HBoxContainer BarisBawahKanan wujud dalam level_3")
	if baris == null:
		_selesai(level)
		return

	var menu := level.find_child("ButangMenu", true, false) as Button
	var peta := level.find_child("ButangPeta", true, false) as Button
	var cheat := level.find_child("CheatMode", true, false) as Control
	var btn_cheat: Button = null
	if cheat != null and is_instance_valid(cheat):
		for n in cheat.find_children("*", "Button", true, false):
			if n is Button:
				btn_cheat = n as Button
				break

	_semak(canvas != null and menu != null and peta != null,
		"B1: butang MENU dan PETA wujud dalam level_3")
	_semak(canvas != null and canvas.get_node_or_null("ButangMenu") == null
			and canvas.get_node_or_null("ButangPeta") == null,
		"B2: MENU/PETA tidak lagi diletakkan berasingan terus di CanvasLayer")
	_semak(baris.is_ancestor_of(menu) and baris.is_ancestor_of(peta)
			and menu.get_parent() == baris and peta.get_parent() == baris,
		"B3: MENU dan PETA dalam HBoxContainer yang sama")

	var skrin: Vector2 = get_viewport().get_visible_rect().size
	var rb: Rect2 = baris.get_global_rect()
	_semak(absf(rb.end.y - (skrin.y - 10.0)) <= 1.0
			and absf(rb.end.x - (skrin.x - 10.0)) <= 1.0
			and rb.position.x >= 0.0 and rb.position.y >= 0.0,
		"B4: HBox baris bawah dikunci dekat bottom kanan skrin (%s, skrin %s)" % [str(rb), str(skrin)])

	var rm: Rect2 = menu.get_global_rect() if menu != null else Rect2()
	var rp: Rect2 = peta.get_global_rect() if peta != null else Rect2()
	_semak(menu != null and peta != null
			and absf(rm.position.y - rp.position.y) <= 1.0
			and rm.position.x >= rp.end.x - 0.6,
		"B5: MENU paling kanan, PETA di kirinya, sebaris (menu %s, peta %s)" % [str(rm), str(rp)])

	if mp_mode:
		_semak(cheat == null or not is_instance_valid(cheat)
				or cheat.is_queued_for_deletion() or not cheat.is_visible_in_tree(),
			"B6 MP: tiada butang cheat dalam MP")
		_semak(baris.get_child_count() == 2
				and baris.get_child(0) == peta and baris.get_child(1) == menu,
			"B7 MP: HBox tinggal PETA (kiri) dan MENU (kanan)")
	else:
		_semak(cheat != null and is_instance_valid(cheat) and cheat.is_visible_in_tree()
				and btn_cheat != null and baris.is_ancestor_of(cheat)
				and baris.is_ancestor_of(btn_cheat),
			"B6 SP: butang cheat dalam HBoxContainer yang sama")
		if cheat != null and btn_cheat != null and menu != null and peta != null:
			var anak: Array = baris.get_children()
			var ic: int = anak.find(cheat)
			var ip: int = anak.find(peta)
			var im: int = anak.find(menu)
			_semak(ic >= 0 and ip >= 0 and im >= 0 and ic < ip and ip < im,
				"B7 SP: urutan kiri->kanan CHEAT, PETA, MENU (indeks %d,%d,%d)" % [ic, ip, im])
			var rc: Rect2 = btn_cheat.get_global_rect()
			_semak(rc.end.x <= rp.position.x + 0.6
					and absf(rc.get_center().y - rm.get_center().y) <= 1.5
					and rc.position.x >= rb.position.x - 0.6,
				"B8 SP: butang cheat di kiri PETA dan sebaris dengan MENU/PETA (cheat %s)" % str(rc))
			var awal: int = int(cheat.get("modo"))
			btn_cheat.pressed.emit()
			await get_tree().process_frame
			_semak(int(cheat.get("modo")) != awal,
				"B9 SP: butang cheat masih berfungsi (modo %d -> %d)" % [awal, int(cheat.get("modo"))])

	_selesai(level)

func _selesai(level: Node) -> void:
	if level != null and is_instance_valid(level):
		level.queue_free()
	await _tunggu(40)
	NetworkManager.aktif = false
	await get_tree().process_frame
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	get_tree().quit(0 if lulus else 1)
