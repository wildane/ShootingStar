extends Node

## Ujian headless: klien pemerhati kedua tengok bot pemain (klien lain)
## sedang melombong (kapal lombong cermin hidup + gerudi menyentuh) dan
## kemudian berhenti (kapal lombong cermin hilang).
## Jalankan bot dahulu di latar: res://tests/bot_pemain_lombong.tscn
## Jalankan: godot --headless --path . res://tests/uji_pemerhati_bot.tscn -- --url=ws://127.0.0.1:8765

const URL_LALAI := "ws://127.0.0.1:8765"

var _lulus := true
var _url := URL_LALAI
var _init_diterima := false

func _semak(syarat: bool, mesej: String) -> void:
	if not syarat:
		_lulus = false
		print("[GAGAL] ", mesej)
	else:
		print("[OK] ", mesej)

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _on_init(_d) -> void:
	_init_diterima = true

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			_url = arg.trim_prefix("--url=")
	await _uji()

func _uji() -> void:
	_init_diterima = false
	NetworkManager.init_received.connect(_on_init, CONNECT_ONE_SHOT)
	var ralat := NetworkManager.connect_server(_url)
	_semak(ralat == OK, "pemerhati mula sambungan ke %s" % _url)
	var akhir := Time.get_ticks_msec() + 6000
	while Time.get_ticks_msec() < akhir and not _init_diterima:
		await get_tree().process_frame
	_semak(_init_diterima and NetworkManager.user_id != "", "pemerhati terima init (id %s)" % NetworkManager.user_id)
	if not _init_diterima:
		print("LULUS=%s" % _lulus)
		get_tree().quit(0 if _lulus else 1)
		return
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	var level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(level)
	await _tunggu(800)
	var mw = level.get_node_or_null("MultiplayerWorld")
	_semak(mw != null, "pemerhati ada MultiplayerWorld")
	if mw == null:
		print("LULUS=%s" % _lulus)
		get_tree().quit(0 if _lulus else 1)
		return
	# Tunggu sehingga bot kelihatan sedang mine: ada kapal cermin dengan gerudi
	# hidup + menyentuh, dan pemain jauh ada dalam senarai.
	var id_mine := ""
	var pos_mine := Vector2.ZERO
	akhir = Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < akhir and id_mine == "":
		await get_tree().process_frame
		var kapal_jauh: Dictionary = mw.get("_kapal_jauh")
		for id in kapal_jauh.keys():
			var k = kapal_jauh[id]
			if k == null or not is_instance_valid(k):
				continue
			var g = k.get_node_or_null("Badan/Gerudi")
			if g != null and bool(g.get("hidup")) and bool(g.get("menyentuh")):
				id_mine = str(id)
				pos_mine = (k as Node2D).global_position
				break
	_semak(id_mine != "", "pemerhati nampak bot sedang mine (kapal cermin + gerudi hidup & menyentuh) id=%s pos=(%.0f, %.0f)" % [id_mine, pos_mine.x, pos_mine.y])
	_semak(mw.get("_pemain_jauh").has(id_mine) if id_mine != "" else false, "pemain jauh bot ada dalam level")
	if id_mine != "":
		# Kapal cermin ikut posisi pemain jauh dan bukan kumpulan Spaceship.
		var k = mw.get("_kapal_jauh")[id_mine]
		var pj = mw.get("_pemain_jauh")[id_mine]
		await _tunggu(100)
		_semak((k as Node2D).global_position.distance_to((pj as Node2D).global_position) < 30.0, "kapal cermin ikut posisi pemain jauh bot")
		_semak(not k.is_in_group("Spaceship"), "kapal cermin tidak masuk kumpulan Spaceship")
		# Tunggu bot berhenti: kapal cermin hilang.
		var hilang := false
		akhir = Time.get_ticks_msec() + 20000
		while Time.get_ticks_msec() < akhir and not hilang:
			await get_tree().process_frame
			if not mw.get("_kapal_jauh").has(id_mine) and not mw.get("_lombong_jauh").get(id_mine, {}).get("hidup", false):
				hilang = true
		_semak(hilang, "pemerhati nampak bot berhenti mine (kapal cermin hilang)")
		# Tunggu bot mine semula.
		var muncul_semula := false
		akhir = Time.get_ticks_msec() + 20000
		while Time.get_ticks_msec() < akhir and not muncul_semula:
			await get_tree().process_frame
			var k2 = mw.get("_kapal_jauh").get(id_mine)
			if k2 != null and is_instance_valid(k2):
				var g2 = k2.get_node_or_null("Badan/Gerudi")
				if g2 != null and bool(g2.get("hidup")):
					muncul_semula = true
		_semak(muncul_semula, "pemerhati nampak bot mine semula selepas berhenti")
	level.queue_free()
	await _tunggu(100)
	NetworkManager.putuskan()
	await _tunggu(100)
	print("LULUS=%s" % _lulus)
	get_tree().quit(0 if _lulus else 1)
