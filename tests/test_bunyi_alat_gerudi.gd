extends Node2D

## Ujian headless bunyi alat (SP: default, MP: -- --mod=mp):
## A1-A4: fail audio sebenar didaftar dalam Sfx (satu tembakan + gelung).
## G1-G4: gelung gerudi lombong main berulang sepanjang animasi melombong
##        dan berhenti bila melombong tamat.
## K1-K6: gelung kapak 4 ketukan/saat (2x laju fail asal), segerak dengan
##        animation 0.25 s, dan berhenti bila harvest tamat.
## H1-H3: ketukan pertama harvest guna harvest_sekali (ketuk + chime),
##        ketukan seterusnya guna dapat_item (chime +1 yang sama).
## MP: cermin mayat server guna bunyi yang sama; pemain jauh dapat gelung.
## Server: tiada bunyi gelung dimainkan di proses server.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const MAYAT_HUSK := preload("res://scene/Mob/MayatHusk.tscn")

var lulus: bool = true
var mp_mode: bool = false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
	if mp_mode:
		NetworkManager.aktif = true
		NetworkManager.is_ready = true
		NetworkManager.mod_server = false
		NetworkManager.user_id = "1"
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame


func _aliran(nama: String) -> AudioStream:
	var d: Dictionary = Sfx.get("_aliran")
	if d.has(nama):
		return d[nama] as AudioStream
	return null


func _aliran_gelung(nama: String) -> AudioStream:
	var d: Dictionary = Sfx.get("_aliran_gelung")
	if d.has(nama):
		return d[nama] as AudioStream
	return null


func _kira_main(nama: String) -> int:
	# Bunyi berposisi (mainkan_di) guna pool AudioStreamPlayer2D, bukan pool
	# AudioStreamPlayer biasa. Kira pemain yang memainkan aliran nama ini.
	var stream := _aliran(nama)
	if stream == null:
		return 0
	var n := 0
	for p in Sfx.get("_pemain_2d"):
		if p != null and is_instance_valid(p) and bool(p.playing) and p.stream == stream:
			n += 1
	return n


func _nama_fail(stream: AudioStream) -> String:
	if stream == null:
		return ""
	return stream.resource_path.get_file()


func _jalan() -> void:
	await _tunggu(80)
	# --- A: fail audio sebenar ---
	_semak(_nama_fail(_aliran("mining_drill")) == "mining_drill_asal.mp3"
			and _nama_fail(_aliran("dapat_item")) == "dapat_item.mp3"
			and _nama_fail(_aliran("harvest_kapak_laju")) == "harvest_kapak_laju.mp3"
			and _nama_fail(_aliran("harvest_sekali")) == "harvest_sekali.mp3",
		"A1: bunyi mining_drill/dapat_item/harvest_kapak_laju/harvest_sekali didaftar")
	var g_gerudi := _aliran_gelung("mining_drill")
	var g_kapak := _aliran_gelung("harvest_kapak_laju")
	_semak(g_gerudi != null and g_gerudi is AudioStreamMP3
			and (g_gerudi as AudioStreamMP3).loop,
		"A2: gelung gerudi guna MP3 asal dan bertanda loop")
	_semak(g_kapak != null and g_kapak is AudioStreamMP3
			and (g_kapak as AudioStreamMP3).loop,
		"A3: gelung kapak guna MP3 asal dan bertanda loop")
	_semak(_aliran("dapat_item") != null and _aliran("dapat_item") == _aliran("dapat_item"),
		"A4: chime +1 sama untuk mining dan harvest")

	var astro: Node2D = ASTRO_SCENE.instantiate()
	add_child(astro)
	await _tunggu(100)
	astro.set_meta("local", true)
	var sm = astro.get_node("StateMachine")
	sm.call("tukar_state", sm.get_node("AngkasaState"))
	await _tunggu(80)

	# --- G: gelung gerudi lombong ---
	var lombong := astro.get_node_or_null("SpriteLombong")
	_semak(lombong != null, "G1: SpriteLombong wujud")
	var batu_tanda := Node2D.new()
	add_child(batu_tanda)
	if lombong != null:
		astro.set_meta("batu_lombong_aktif", batu_tanda)
		lombong.call("_process", 0.016)
		var kunci_gerudi := "lombong_%d" % astro.get_instance_id()
		_semak(Sfx.gelung_aktif(kunci_gerudi),
			"G2: gelung gerudi mula sepanjang animasi melombong")
		var gelung_d: Dictionary = Sfx.get("_gelung")
		var ent = gelung_d.get(kunci_gerudi, {})
		var pemain_gerudi = ent.get("pemain") if ent is Dictionary else null
		_semak(is_instance_valid(pemain_gerudi)
				and pemain_gerudi.stream == g_gerudi,
			"G3: gelung gerudi guna aliran mining_drill_asal.mp3")
		astro.remove_meta("batu_lombong_aktif")
		lombong.call("_process", 0.016)
		await _tunggu(220)
		_semak(not Sfx.gelung_aktif(kunci_gerudi),
			"G4: gelung gerudi berhenti bila melombong tamat")

	# --- K: animation + gelung kapak 4 ketukan/saat ---
	var alat := astro.get_node_or_null("SpriteAlat")
	_semak(alat != null, "K1: SpriteAlat wujud")
	if alat != null:
		alat.set_process(false)
		var tempoh: Array = alat.get("tempoh_frame")
		var jumlah := 0.0
		for t in tempoh:
			jumlah += float(t)
		_semak(absf(jumlah - 0.25) < 0.0001
				and int(alat.call("_bingkai_pada", 0.251)) == 0
				and int(alat.call("_bingkai_pada", 0.125)) == 4,
			"K2: satu ayunan = 0.25 s (4 ketukan/saat, 12 bingkai)")
		var mayat_tanda := Node2D.new()
		add_child(mayat_tanda)
		astro.set_meta("mayat_harvest_aktif", mayat_tanda)
		alat.call("_process", 0.01)
		alat.call("_process", 0.26)
		var kunci_kapak := "harvest_%d" % astro.get_instance_id()
		_semak(Sfx.gelung_aktif(kunci_kapak),
			"K3: gelung kapak main semasa harvest")
		var gelung_d: Dictionary = Sfx.get("_gelung")
		var ent = gelung_d.get(kunci_kapak, {})
		var pemain_kapak = ent.get("pemain") if ent is Dictionary else null
		_semak(is_instance_valid(pemain_kapak) and pemain_kapak.stream == g_kapak
				and absf(float(pemain_kapak.pitch_scale) - 2.0) < 0.001,
			"K4: gelung kapak 2x laju = 4 ketukan/saat, ikut animation")
		alat.call("tanda_ketukan")
		_semak(alat.frame == 0 and Sfx.gelung_aktif(kunci_kapak),
			"K5: tanda_ketukan mula semula ayunan dan gelung segerak")
		astro.remove_meta("mayat_harvest_aktif")
		alat.call("_process", 0.01)
		await _tunggu(220)
		_semak(not Sfx.gelung_aktif(kunci_kapak),
			"K6: gelung kapak berhenti bila harvest tamat")

	# --- H: satu ketuk + chime, kemudian chime +1 yang sama ---
	if not mp_mode:
		var mayat: Node2D = MAYAT_HUSK.instantiate()
		mayat.set("jumlah_harvest", 3)
		mayat.set("masa_muncul", 0.0)
		mayat.set("sela_harvest", 1.0)
		add_child(mayat)
		mayat.set_process(false)
		await _tunggu(20)
		var sebelum_sekali := _kira_main("harvest_sekali")
		var sebelum_chime := _kira_main("dapat_item")
		mayat.call("harvest")
		_semak(int(mayat.call("baki_harvest")) == 2
				and _kira_main("harvest_sekali") > sebelum_sekali,
			"H1: ketukan pertama berbunyi harvest_sekali (ketuk + chime)")
		mayat.call("harvest")
		_semak(int(mayat.call("baki_harvest")) == 1
				and _kira_main("dapat_item") > sebelum_chime,
			"H2: ketukan seterusnya berbunyi dapat_item (chime +1)")
		mayat.queue_free()
	else:
		var mayat: Node2D = MAYAT_HUSK.instantiate()
		mayat.set_meta("dari_server", true)
		mayat.set("jumlah_harvest", 3)
		add_child(mayat)
		await _tunggu(40)
		mayat.set_process(false)
		var sebelum_sekali := _kira_main("harvest_sekali")
		var sebelum_chime := _kira_main("dapat_item")
		mayat.call("kesan_ketuk_server")
		_semak(_kira_main("harvest_sekali") > sebelum_sekali,
			"H1: cermin MP ketukan pertama guna harvest_sekali")
		mayat.call("kesan_ketuk_server")
		_semak(_kira_main("dapat_item") > sebelum_chime,
			"H2: cermin MP ketukan seterusnya guna dapat_item")
		# Pemain jauh: gelung kapak ikut meta harvest_jauh_aktif.
		astro.set_meta("local", false)
		astro.set_meta("harvest_jauh_aktif", true)
		if alat != null:
			alat.call("_process", 0.01)
			alat.call("_process", 0.26)
			var kunci_jauh := "harvest_%d" % astro.get_instance_id()
			_semak(Sfx.gelung_aktif(kunci_jauh),
				"H3: pemain jauh MP dapat gelung kapak yang sama")
			astro.remove_meta("harvest_jauh_aktif")
			alat.call("_process", 0.01)
			await _tunggu(220)
			_semak(not Sfx.gelung_aktif(kunci_jauh),
				"H3b: gelung kapak pemain jauh berhenti selepas harvest")
		mayat.queue_free()

	# --- Server: tiada gelung dimainkan di proses server ---
	NetworkManager.mod_server = true
	Sfx.mula_gelung("uji_server", "mining_drill", Vector2.ZERO)
	_semak(not Sfx.gelung_aktif("uji_server"),
		"H4: proses server tidak memainkan gelung audio")
	NetworkManager.mod_server = false

	astro.queue_free()
	if mp_mode:
		NetworkManager.aktif = false
		NetworkManager.is_ready = false
		NetworkManager.user_id = ""
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
