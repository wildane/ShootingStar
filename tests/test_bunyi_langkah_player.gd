extends Node2D

## Ujian headless bunyi langkah pemain (SP & MP logik yang sama):
## L1: dua fail MP3 dimuatkan sebagai gelung (1.82 s besi, 0.94 s pasir).
## L2: lantai besi base guna loop besi; luar lantai guna loop pasir.
## L3: pitch ikut nisbah kelajuan/max_speed, dihadkan 0.6x..1.6x.
## L4: bunyi berhenti bila berhenti, dalam kapal, mati, di menu/pause.
## L5: pemain jauh tiada komponen langkah; server tidak main bunyi langkah.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const GRID_SCRIPT := preload("res://scene/level_3/build_system/BuildGrid.gd")

var lulus: bool = true
var _pemain: CharacterBody2D
var _grid: Node2D
var _komponen: Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu_frame(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func _aliran_gelung(nama: String) -> AudioStream:
	var d: Dictionary = Sfx.get("_aliran_gelung")
	if d.has(nama):
		return d[nama] as AudioStream
	return null

func _semak_loop(jenis: String, nama_fail: String, jangka: float) -> void:
	var aliran := _aliran_gelung(jenis)
	var mp3 := aliran as AudioStreamMP3
	_semak(mp3 != null and mp3.loop and absf(mp3.get_length() - jangka) <= 0.08,
		"%s: loop %s dimuatkan (%.2f s, loop=%s)" % [jenis, nama_fail,
			mp3.get_length() if mp3 != null else -1.0, str(mp3.loop) if mp3 != null else "tiada"])
	_semak(FileAccess.file_exists("res://audio/" + nama_fail),
		"%s: fail %s wujud dalam repo" % [jenis, nama_fail])

func _jalan() -> void:
	await _tunggu_frame(3)
	_semak_loop("langkah_besi", "bunyi_step_besi_loop_laju.mp3", 1.82)
	_semak_loop("langkah_pasir", "bunyi_step_pasir_loop.mp3", 0.94)
	_semak(Sfx.has_method("mula_langkah") and Sfx.has_method("henti_langkah"),
		"L1b: API gelung langkah tempatan wujud")

	_grid = GRID_SCRIPT.new()
	_grid.name = "BuildGrid"
	add_child(_grid)
	await _tunggu_frame(2)
	# Lantai besi dibina di sel (0,0): dunia (0..16, 0..16).
	var tile: Dictionary = _grid.get("_tile")
	tile[Vector2i(0, 0)] = 0
	_grid.set("_tile", tile)

	_pemain = ASTRO_SCENE.instantiate() as CharacterBody2D
	_pemain.set_meta("local", true)
	_pemain.global_position = Vector2(8, 8)
	add_child(_pemain)
	await _tunggu_frame(4)
	_komponen = _pemain.get_node_or_null("FootstepComponent")
	_semak(_komponen != null, "L1c: pemain tempatan ada FootstepComponent")
	if _komponen == null:
		_finish()
		return
	var sm := _pemain.get_node_or_null("StateMachine")
	if sm != null:
		sm.set_physics_process(false)
	_pemain.set_physics_process(false)

	# L2: atas lantai besi -> loop besi.
	_pemain.velocity = Vector2(50, 0)
	await _tunggu_frame(2)
	_semak(Sfx.langkah_aktif() and Sfx.nama_langkah_aktif() == "langkah_besi",
		"L2a: berjalan atas lantai besi main loop besi (%s)" % Sfx.nama_langkah_aktif())
	_semak(is_equal_approx(Sfx.pitch_langkah(), 1.0),
		"L3a: kelajuan 50/max 50 -> pitch 1.0 (%.2f)" % Sfx.pitch_langkah())
	# Loop mesti berterusan (posisi main bertambah) walaupun mula_langkah
	# dipanggil setiap frame oleh komponen.
	var ent_langkah = (Sfx.get("_gelung") as Dictionary).get("langkah_pemain")
	var pemain_langkah: AudioStreamPlayer = ent_langkah.get("pemain") if ent_langkah is Dictionary else null
	var bil_komponen: int = 0
	for anak in _pemain.get_children():
		if str(anak.name) == "FootstepComponent":
			bil_komponen += 1
	var bil_pemain_langkah: int = 0
	for anak in Sfx.get_children():
		if str(anak.name).begins_with("PemainLangkah"):
			bil_pemain_langkah += 1
	_semak(bil_komponen == 1 and bil_pemain_langkah == 1 and pemain_langkah != null,
		"L2d: hanya satu komponen dan satu pemain langkah aktif")
	await get_tree().create_timer(0.35).timeout
	var pos_satu: float = pemain_langkah.get_playback_position() if pemain_langkah != null else -1.0
	_semak(pemain_langkah != null and pemain_langkah.playing and pos_satu > 0.15,
		"L2e: loop main berterusan tanpa restart setiap frame (pos %.2f s)" % pos_satu)

	# L3: tempo ikut kelajuan, had 0.6x..1.6x.
	_pemain.velocity = Vector2(10, 0)
	await _tunggu_frame(2)
	_semak(Sfx.langkah_aktif() and is_equal_approx(Sfx.pitch_langkah(), 0.6),
		"L3b: perlahan dihadkan ke 0.6x (%.2f)" % Sfx.pitch_langkah())
	_pemain.velocity = Vector2(100, 0)
	await _tunggu_frame(2)
	_semak(Sfx.langkah_aktif() and is_equal_approx(Sfx.pitch_langkah(), 1.6),
		"L3c: laju dihadkan ke 1.6x (%.2f)" % Sfx.pitch_langkah())
	_pemain.velocity = Vector2(25, 0)
	await _tunggu_frame(2)
	_semak(Sfx.langkah_aktif() and is_equal_approx(Sfx.pitch_langkah(), 0.6),
		"L3d: nisbah 0.5 dihadkan ke 0.6x (%.2f)" % Sfx.pitch_langkah())
	# Tukar kelajuan berulang kali: posisi loop mesti terus maju, bukan mula
	# semula dari awal.
	var pos_sebelum: float = pemain_langkah.get_playback_position() if pemain_langkah != null else -1.0
	_pemain.velocity = Vector2(30, 0)
	await _tunggu_frame(2)
	_pemain.velocity = Vector2(80, 0)
	await get_tree().create_timer(0.25).timeout
	var pos_semasa: float = pemain_langkah.get_playback_position() if pemain_langkah != null else -1.0
	_semak(pemain_langkah != null and pemain_langkah.playing and pos_semasa > pos_sebelum + 0.05,
		"L3e: tempo berubah tanpa restart loop (%.2f -> %.2f s)" % [pos_sebelum, pos_semasa])

	# L2: luar lantai (asteroid/pulau/tanah) -> loop pasir; tukar semula ke besi.
	_pemain.global_position = Vector2(40, 8)
	_pemain.velocity = Vector2(50, 0)
	await _tunggu_frame(2)
	_semak(Sfx.langkah_aktif() and Sfx.nama_langkah_aktif() == "langkah_pasir",
		"L2b: luar lantai besi main loop pasir (%s)" % Sfx.nama_langkah_aktif())
	_pemain.global_position = Vector2(8, 8)
	await _tunggu_frame(2)
	_semak(Sfx.langkah_aktif() and Sfx.nama_langkah_aktif() == "langkah_besi",
		"L2c: masuk semula lantai besi main loop besi (%s)" % Sfx.nama_langkah_aktif())

	# L4: berhenti.
	_pemain.velocity = Vector2.ZERO
	await _tunggu_frame(2)
	_semak(not Sfx.langkah_aktif() and (pemain_langkah == null or not pemain_langkah.playing),
		"L4a: pemain berhenti -> bunyi langkah berhenti tanpa sisa")

	# L4: dalam kapal.
	_pemain.velocity = Vector2(50, 0)
	await _tunggu_frame(2)
	_semak(Sfx.langkah_aktif(), "L4b: mula balik bila pemain jalan")
	_pemain.add_to_group("DalamKapal")
	await _tunggu_frame(2)
	_semak(not Sfx.langkah_aktif(), "L4c: dalam kapal -> bunyi langkah berhenti")
	_pemain.remove_from_group("DalamKapal")
	await _tunggu_frame(2)
	_semak(Sfx.langkah_aktif(), "L4d: keluar kapal -> bunyi langkah mula balik")

	# L4: mati.
	var hc := _pemain.get_node_or_null("HealthComponent")
	if hc != null:
		hc.set("is_dead", true)
		await _tunggu_frame(2)
		_semak(not Sfx.langkah_aktif(), "L4e: pemain mati -> bunyi langkah berhenti")
		hc.set("is_dead", false)
		await _tunggu_frame(2)
		_semak(Sfx.langkah_aktif(), "L4f: hidup semula -> bunyi langkah mula balik")

	# L4: menu (UI_Dunia/MenuUI) dan pause.
	var menu := Control.new()
	menu.name = "MenuUI"
	add_child(menu)
	menu.visible = true
	await _tunggu_frame(2)
	_semak(not Sfx.langkah_aktif(), "L4g: menu terbuka -> bunyi langkah berhenti")
	menu.queue_free()
	await _tunggu_frame(3)
	_semak(Sfx.langkah_aktif(), "L4h: menu ditutup -> bunyi langkah mula balik")
	get_tree().paused = true
	_komponen.call("_process", 0.0)
	_semak(not Sfx.langkah_aktif(), "L4i: tree dipause -> bunyi langkah berhenti")
	get_tree().paused = false

	# L5: pemain jauh tiada komponen; server tidak main bunyi langkah.
	_pemain.velocity = Vector2.ZERO
	await _tunggu_frame(2)
	var jauh := ASTRO_SCENE.instantiate() as CharacterBody2D
	jauh.set_meta("local", false)
	jauh.global_position = Vector2(8, 8)
	add_child(jauh)
	await _tunggu_frame(4)
	_semak(jauh.get_node_or_null("FootstepComponent") == null,
		"L5a: pemain jauh MP tiada FootstepComponent")
	var sm_jauh := jauh.get_node_or_null("StateMachine")
	if sm_jauh != null:
		sm_jauh.set_physics_process(false)
	jauh.set_physics_process(false)
	jauh.velocity = Vector2(50, 0)
	await _tunggu_frame(2)
	_semak(not Sfx.langkah_aktif(), "L5b: pemain jauh tidak mencetuskan bunyi langkah")
	jauh.queue_free()
	await _tunggu_frame(2)

	var nm := get_node_or_null("/root/NetworkManager")
	var mod_asal: bool = bool(nm.get("mod_server")) if nm != null else false
	if nm != null:
		nm.set("mod_server", true)
		_komponen.call("_process", 0.0)
		Sfx.mula_langkah("pasir", 1.0)
		_semak(not Sfx.langkah_aktif(), "L5c: server tidak memainkan bunyi langkah")
		nm.set("mod_server", mod_asal)
	_finish()

func _finish() -> void:
	print("LULUS=" + ("true" if lulus else "false"))
	await _tunggu_frame(2)
	get_tree().quit()
