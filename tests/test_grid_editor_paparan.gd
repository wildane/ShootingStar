extends Node2D

## Ujian paparan grid editor (default off, selamat dalam permainan):
## - Asteroid dan Koloni Ant dimuat dengan tunjuk_grid_editor false dan true.
## - Dalam permainan, paparan editor tidak aktif dan tidak mengubah spawn/grid.
## - Data pratonton boleh dikira atas permintaan tanpa mengubah grid runtime.

const ASTEROID_SCENE := preload("res://scene/asteroid/Asteroid.tscn")
const KOLONI := preload("res://scene/biome/koloni_ant/koloni_ant.tscn")

var lulus: bool = true

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _kira_anak(ibu: Node, nama: String) -> int:
	var bil: int = 0
	for c in ibu.get_children():
		if str(c.name) == nama:
			bil += 1
	return bil

func _kira_semut(ibu: Node) -> int:
	var bil: int = 0
	for n in get_tree().get_nodes_in_group("SemutAnt"):
		if is_instance_valid(n) and not n.is_queued_for_deletion() and ibu.is_ancestor_of(n):
			bil += 1
	return bil

func _uji_asteroid() -> void:
	var a0 := ASTEROID_SCENE.instantiate() as Node2D
	_semak(bool(a0.get("tunjuk_grid_editor")) == false, "A1: Asteroid default tunjuk_grid_editor false")
	add_child(a0)
	await _tunggu(30)
	_semak((a0.get("_ed_sel_halangan") as Dictionary).is_empty()
		and (a0.get("_ed_region") as Rect2i).size.x == 0,
		"A2: Asteroid dalam permainan tidak mengira paparan editor")
	a0.queue_free()
	await _tunggu(20)

	var a1 := ASTEROID_SCENE.instantiate() as Node2D
	a1.set("tunjuk_grid_editor", true)
	add_child(a1)
	await _tunggu(30)
	_semak(_kira_anak(a1, "GridNavigasi") == 1 and (a1.get("_ed_sel_halangan") as Dictionary).is_empty(),
		"A3: Asteroid flag true dalam permainan kekal tanpa paparan editor")
	# Data pratonton atas permintaan menggunakan data asteroid yang sama.
	a1.call("_ed_kemas_data")
	_semak((a1.get("_ed_region") as Rect2i).size.x > 0
		and (a1.get("_ed_poligon_luar") as PackedVector2Array).size() >= 3,
		"A4: data pratonton Asteroid boleh dikira tanpa ralat")
	a1.queue_free()
	await _tunggu(20)

func _uji_koloni() -> void:
	for flag in [false, true]:
		var k := KOLONI.instantiate() as Node2D
		k.set("tunjuk_grid_editor", flag)
		add_child(k)
		await _tunggu(100)
		var tag := "true" if flag else "false"
		_semak(_kira_semut(k) == 8 and k.get_node("HiasanKoloniAnt").get_child_count() == 40
			and k.get_node("TelurSemut").get_child_count() == 4
			and _kira_anak(k, "GridNavigasi") == 1 and _kira_anak(k, "AmbientKoloniAnt") == 1,
			"B1(%s): Koloni Ant dimuat dengan spawn dan grid normal" % tag)
		_semak((k.get("_ed_sel_halangan") as Dictionary).is_empty()
			and (k.get("_ed_region") as Rect2i).size.x == 0,
			"B2(%s): Koloni Ant dalam permainan tidak mengira paparan editor" % tag)
		if flag:
			var grid: Node = k.call("grid_navigasi")
			var b0: int = int(grid.get("bil_bina_statik"))
			k.call("_ed_kemas_data")
			_semak((k.get("_ed_sel_halangan") as Dictionary).size() > 0
				and (k.get("_ed_region") as Rect2i).size.x > 0
				and int(grid.get("bil_bina_statik")) == b0,
				"B3(true): data pratonton Koloni Ant dikira tanpa mengemas grid runtime")
			var hiasan := k.get_node("HiasanKoloniAnt").get_child(0) as Node2D
			_semak(grid.tersekat_titik(hiasan.global_position),
				"B4(true): GridNavigasi runtime masih menyekat hiasan")
		k.queue_free()
		await _tunggu(60)

func _jalan() -> void:
	await _uji_asteroid()
	await _uji_koloni()
	print("LULUS=%s" % str(lulus))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
