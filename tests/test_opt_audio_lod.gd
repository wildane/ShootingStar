extends Node2D

## Ujian optimasi pusingan 2: pool audio + LOD objek + cache pemain + hash MapOverlay.
## Dijalankan dalam mod SP dan MP (--mod=mp).

const FAIL := "user://tmp"

var lulus: bool = true
var mp: bool = false

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--mod=mp" or a == "--mp":
			mp = true
	NetworkManager.aktif = mp
	if "mod_server" in NetworkManager:
		NetworkManager.mod_server = false
	call_deferred("_jalan")

func _jalan() -> void:
	await _uji_audio()
	await _uji_critter()
	await _uji_batu()
	await _uji_meteor()
	await _uji_asteroid()
	await _uji_buildgrid_map()
	print("MOD=%s LULUS=%s" % ["MP" if mp else "SP", str(lulus)])
	get_tree().quit(0 if lulus else 1)

func _uji_audio() -> void:
	var pemain := Node2D.new()
	pemain.name = "PemainAudio"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	add_child(pemain)
	pemain.global_position = Vector2.ZERO
	await get_tree().process_frame

	var aliran: Dictionary = Sfx.get("_aliran")
	_semak(not aliran.is_empty(), "audio: aliran dimuatkan")
	if aliran.is_empty():
		return
	var nama: String = str(aliran.keys()[0])
	var m0: Dictionary = Sfx.metrik_audio()
	# Dekat: mesti dimainkan, tiada perubahan tingkah laku.
	for i in range(4):
		Sfx.mainkan_di(nama, Vector2(120.0, 0.0), -4.0)
	var m1: Dictionary = Sfx.metrik_audio()
	_semak(int(m1["diputar"]) - int(m0["diputar"]) == 4, "audio: bunyi dekat dimainkan 4 kali")
	_semak(int(m1["dilangkau_jauh"]) == int(m0["dilangkau_jauh"]), "audio: bunyi dekat tidak dilangkau")
	var pool1: int = int(m1["pool"])
	_semak(pool1 >= 1 and pool1 <= 4, "audio: pool 2D guna semula (%d)" % pool1)
	# Jauh (>520 px): dilangkau kerana sudah tidak kedengaran (max_distance 480).
	for i in range(10):
		Sfx.mainkan_di(nama, Vector2(3000.0, 0.0), -4.0)
	var m2: Dictionary = Sfx.metrik_audio()
	_semak(int(m2["diputar"]) == int(m1["diputar"]), "audio: bunyi jauh tidak dimainkan")
	_semak(int(m2["dilangkau_jauh"]) - int(m1["dilangkau_jauh"]) == 10, "audio: bunyi jauh dikira dilangkau")
	_semak(int(m2["pool"]) == pool1, "audio: bunyi jauh tidak membesar pool")
	# Banyak bunyi dekat: pool terhad dan dikitar semula.
	for i in range(80):
		Sfx.mainkan_di(nama, Vector2(60.0, 0.0), -4.0)
	var m3: Dictionary = Sfx.metrik_audio()
	_semak(int(m3["pool"]) <= 24, "audio: pool 2D terhad <= 24 (%d)" % int(m3["pool"]))
	_semak(int(m3["diputar"]) - int(m2["diputar"]) == 80, "audio: 80 bunyi dekat dimainkan")
	# Server MP: tidak main tempatan (siaran server dikekalkan).
	if mp:
		NetworkManager.mod_server = true
		var s0: Dictionary = Sfx.metrik_audio()
		Sfx.mainkan_di(nama, Vector2(10.0, 0.0), -4.0)
		var s1: Dictionary = Sfx.metrik_audio()
		_semak(int(s1["diputar"]) == int(s0["diputar"]), "audio MP server: tiada mainan tempatan")
		NetworkManager.mod_server = false
	pemain.queue_free()
	await get_tree().process_frame

func _uji_critter() -> void:
	var skrip := load("res://scene/biome_lebah/CritterBiome.gd")
	var pemain := Node2D.new()
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	add_child(pemain)
	pemain.global_position = Vector2.ZERO
	# Pemain jauh (MP) ditambah dahulu; LOD mesti pilih pemain local.
	var jauh_p: Node2D = null
	if mp:
		jauh_p = Node2D.new()
		jauh_p.add_to_group("Player")
		jauh_p.set_meta("local", false)
		add_child(jauh_p)
		jauh_p.global_position = Vector2(90000.0, 90000.0)

	var dekat: Node2D = skrip.new()
	add_child(dekat)
	dekat.global_position = Vector2.ZERO
	var pos0: Vector2 = dekat.global_position
	for i in range(6):
		dekat.call("_process", 0.1)
	_semak(dekat.global_position != pos0, "critter: dekat masih bergerak")

	var jauh: Node2D = skrip.new()
	add_child(jauh)
	jauh.global_position = Vector2(5000.0, 0.0)
	var j0: Vector2 = jauh.global_position
	for i in range(6):
		jauh.call("_process", 0.1)
	_semak(jauh.global_position == j0, "critter: jauh dibekukan (LOD)")
	dekat.queue_free()
	jauh.queue_free()
	if jauh_p != null:
		jauh_p.queue_free()
	pemain.queue_free()
	await get_tree().process_frame

func _uji_batu() -> void:
	var batu: Node2D = load("res://scene/biome_lebah/BatuLombongBiome.tscn").instantiate()
	add_child(batu)
	batu.global_position = Vector2.ZERO
	_semak(not batu.is_processing(), "batu: tenang tidak _process")
	var hp0: int = int(batu.get("hp"))
	batu.call("take_damage")
	_semak(int(batu.get("hp")) == hp0 - 1, "batu: take_damage kekal -1 HP")
	_semak(int(batu.get("jumlah_dilombong")) == 1, "batu: kiraan lombong kekal")
	_semak(batu.is_processing(), "batu: bangun bila dipukul")
	for i in range(40):
		batu.call("_process", 0.1)
	_semak(not batu.is_processing(), "batu: tidur semula selepas kesan habis")
	# Masuk sentuhan pemain: bangun dan mula melombong seperti asal.
	var p := Node2D.new()
	p.add_to_group("Player")
	add_child(p)
	batu.call("_on_masuk", p)
	_semak(batu.is_processing(), "batu: bangun bila pemain sentuh")
	_semak(bool(batu.get("is_being_mined")), "batu: mula melombong")
	batu.queue_free()
	p.queue_free()
	await get_tree().process_frame

func _uji_meteor() -> void:
	var skrin: Node2D = load("res://scene/meteorite/meteoritecluster.tscn").instantiate()
	skrin.set_meta("dari_server", true)
	skrin.set_meta("id_server", "uji")
	add_child(skrin)
	skrin.global_position = Vector2.ZERO
	await get_tree().process_frame
	_semak(not skrin.is_physics_processing(), "meteor cermin: tidur bila diam")
	skrin.call("gegar_dari_kapal")
	_semak(skrin.is_physics_processing(), "meteor cermin: bangun bila gegar kapal")
	skrin.queue_free()

	var hanyut: Node2D = load("res://scene/meteorite/meteoritecluster.tscn").instantiate()
	add_child(hanyut)
	hanyut.set("speed", 0.03)
	hanyut.set("rotation_speed", 0.0)
	await get_tree().process_frame
	_semak(hanyut.is_physics_processing(), "meteor hanyut: fizik kekal aktif")
	hanyut.queue_free()
	await get_tree().process_frame

func _uji_asteroid() -> void:
	var asteroid: Node2D = load("res://scene/asteroid/Asteroid.tscn").instantiate()
	add_child(asteroid)
	asteroid.global_position = Vector2.ZERO
	await get_tree().process_frame
	var p1 := Node2D.new()
	p1.add_to_group("Player")
	add_child(p1)
	p1.global_position = Vector2.ZERO
	asteroid.call("_physics_process", 0.016)
	_semak(asteroid.get("_pemain") == p1, "asteroid: cache pemain diisi")
	_semak(bool(asteroid.get("_pemain_dalam")) == true, "asteroid: dalam benar di tengah")
	p1.global_position = Vector2(9999.0, 0.0)
	asteroid.call("_physics_process", 0.016)
	_semak(bool(asteroid.get("_pemain_dalam")) == false, "asteroid: state luar dikesan sama")
	# Cache tidak basi bila pemain keluar group: mesti cari pemain lain.
	var p2 := Node2D.new()
	p2.add_to_group("Player")
	add_child(p2)
	p2.global_position = Vector2(9999.0, 0.0)
	p1.remove_from_group("Player")
	asteroid.call("_physics_process", 0.016)
	_semak(asteroid.get("_pemain") == p2, "asteroid: cache diperbaharui bila pemain tiada")
	asteroid.queue_free()
	p1.queue_free()
	p2.queue_free()
	await get_tree().process_frame

func _uji_buildgrid_map() -> void:
	var p1 := Node2D.new()
	p1.add_to_group("Player")
	p1.set_meta("local", true)
	add_child(p1)
	var p2 := Node2D.new()
	p2.add_to_group("Player")
	add_child(p2)

	var bg: Node2D = load("res://scene/level_3/build_system/BuildGrid.gd").new()
	add_child(bg)
	await get_tree().process_frame
	_semak(bg.call("_pemain_tempatan") == p1, "BuildGrid: pilih pemain local")
	p1.remove_from_group("Player")
	_semak(bg.call("_pemain_tempatan") == p2, "BuildGrid: cache diperbaharui bila local tiada")

	var tile := {
		Vector2i(1, 1): 1,
		Vector2i(2, 1): 2,
		Vector2i(3, 1): 3,
	}
	bg.set("_tile", tile)
	var peta: CanvasLayer = load("res://scene/ui/MapOverlay.gd").new()
	add_child(peta)
	await get_tree().process_frame
	peta.call("_segarkan_struktur")
	var sen0: Array = peta.get("_senarai_struktur")
	_semak(sen0.size() == 2, "MapOverlay: struktur dinding+pintu sahaja (%d)" % sen0.size())
	var v0: int = int(peta.get("_versi_struktur"))
	peta.call("_segarkan_struktur")
	_semak(int(peta.get("_versi_struktur")) == v0, "MapOverlay: tiada perubahan = versi sama")
	tile[Vector2i(4, 1)] = 1
	peta.call("_segarkan_struktur")
	_semak(int(peta.get("_versi_struktur")) == v0 + 1, "MapOverlay: tambah dinding = versi naik")
	_semak((peta.get("_senarai_struktur") as Array).size() == 3, "MapOverlay: senarai struktur 3")
	bg.queue_free()
	peta.queue_free()
	p1.queue_free()
	p2.queue_free()
	await get_tree().process_frame
