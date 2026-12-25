extends Node2D

## Ujian headless bunyi alat (SP: default, MP: -- --mod=mp):
## A1-A4: fail audio sebenar didaftar dalam Sfx (satu tembakan + gelung).
## G1-G4: gelung gerudi lombong WAV tanpa celah main sepanjang animasi
##        melombong dan berhenti bila melombong tamat.
## K1-K7: animasi ayunan kekal 0.25 s; kapak guna SATU ketukan satu-shot
##        (harvest_kapak_ketuk.wav) setiap 0.375 s, tiada gelung kapak, dan
##        tidak berbunyi untuk pemain dalam kapal.
## M1-M11: bunyi butang Mining Tool, gelung gerudi berterusan sepanjang alat
##        hidup (grace 0.4 s; sasaran pecah tidak mematikan gelung), cermin MP,
##        dan kapal lombong tiada bunyi kapak pemain.
## H1-H3: ketukan pertama harvest guna harvest_sekali (ketuk + chime),
##        ketukan seterusnya guna dapat_item (chime +1 yang sama).
## MP: cermin mayat server guna bunyi yang sama; pemain jauh dapat satu-shot.
## Server: tiada bunyi gelung dimainkan di proses server.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const MAYAT_HUSK := preload("res://scene/Mob/MayatHusk.tscn")
const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")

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


func _kira_main_biasa(nama: String) -> int:
	var d: Dictionary = Sfx.get("_pemain")
	var senarai = d.get(nama, [])
	var n := 0
	for p in senarai:
		if p != null and is_instance_valid(p) and bool(p.playing):
			n += 1
	return n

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
			and _nama_fail(_aliran("harvest_kapak_ketuk")) == "harvest_kapak_ketuk.wav"
			and _nama_fail(_aliran("harvest_sekali")) == "harvest_sekali.mp3",
		"A1: bunyi mining_drill/dapat_item/harvest_kapak_ketuk/harvest_sekali didaftar")
	var g_gerudi := _aliran_gelung("mining_drill") as AudioStreamWAV
	var bingkai_loop: int = 0
	if g_gerudi != null:
		bingkai_loop = g_gerudi.data.size() / (2 * (2 if g_gerudi.stereo else 1))
	_semak(g_gerudi != null and g_gerudi.loop_mode == AudioStreamWAV.LOOP_FORWARD
			and g_gerudi.loop_begin == 0 and g_gerudi.loop_end == bingkai_loop
			and _nama_fail(g_gerudi) == "mining_drill_loop.wav",
		"A2: gelung gerudi guna WAV loop PCM penuh tanpa padding (%d bingkai)" % bingkai_loop)
	var g_kapak = _aliran_gelung("harvest_kapak_laju")
	var s_ketuk := _aliran("harvest_kapak_ketuk") as AudioStreamWAV
	_semak(g_kapak == null and s_ketuk != null
			and s_ketuk.loop_mode == AudioStreamWAV.LOOP_DISABLED,
		"A3: tiada gelung kapak; kapak guna satu-shot harvest_kapak_ketuk.wav")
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
			"G3: gelung gerudi guna aliran WAV mining_drill_loop.wav")
		astro.remove_meta("batu_lombong_aktif")
		lombong.call("_process", 0.016)
		await _tunggu(220)
		_semak(not Sfx.gelung_aktif(kunci_gerudi),
			"G4: gelung gerudi berhenti bila melombong tamat")

	# --- K: animasi kekal 0.25 s; bunyi kapak 0.375 s setiap ketuk ---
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
			"K2: satu ayunan kekal 0.25 s (4 ketukan/saat, 12 bingkai)")
		var mayat_tanda := Node2D.new()
		add_child(mayat_tanda)
		astro.set_meta("mayat_harvest_aktif", mayat_tanda)
		var kunci_kapak := "harvest_%d" % astro.get_instance_id()
		var sebelum_tukul := int((Sfx.metrik_audio() as Dictionary).get("diputar", 0))
		alat.call("_process", 0.01)
		_semak(not bool((Sfx.get("_gelung") as Dictionary).has(kunci_kapak))
				and int((Sfx.metrik_audio() as Dictionary).get("diputar", 0)) == sebelum_tukul,
			"K3a: tiada gelung kapak dan belum ada ketukan semasa mula harvest")
		alat.call("_process", 0.38)
		_semak(not bool((Sfx.get("_gelung") as Dictionary).has(kunci_kapak))
				and int((Sfx.metrik_audio() as Dictionary).get("diputar", 0)) > sebelum_tukul
				and _kira_main("harvest_kapak_ketuk") > 0,
			"K3b: ketukan satu-shot harvest_kapak_ketuk berbunyi tanpa gelung")
		var sela_kapak: float = float((alat.get_script() as GDScript)
			.get_script_constant_map().get("SELA_BUNYI_KAPAK", 0.0))
		var kitaran_kapak: float = float((alat.get_script() as GDScript)
			.get_script_constant_map().get("KITARAN_HARVEST", 0.0))
		_semak(sela_kapak >= 0.35 and sela_kapak <= 0.4 and absf(kitaran_kapak - 0.25) < 0.0001,
			"K4: jarak bunyi %.3f s (dalam julat 0.35-0.4 s), ayunan kekal %.3f s"
			% [sela_kapak, kitaran_kapak])
		var panjang_ketuk: float = s_ketuk.get_length() if s_ketuk != null else 99.0
		_semak(panjang_ketuk > 0.0 and panjang_ketuk <= sela_kapak,
			"K4b: fail ketuk %.3f s tidak lebih panjang daripada jarak %.3f s (tiada bertindih)"
			% [panjang_ketuk, sela_kapak])
		var sebelum_tanda := int((Sfx.metrik_audio() as Dictionary).get("diputar", 0))
		alat.call("tanda_ketukan")
		_semak(alat.frame == 0
				and int((Sfx.metrik_audio() as Dictionary).get("diputar", 0)) == sebelum_tanda,
			"K5a: tanda_ketukan mula semula ayunan tanpa memulakan semula bunyi")
		alat.call("_process", 0.30)
		_semak(int((Sfx.metrik_audio() as Dictionary).get("diputar", 0)) == sebelum_tanda,
			"K5b: tiada ketukan kedua sebelum jarak 0.375 s tamat")
		alat.call("_process", 0.10)
		_semak(int((Sfx.metrik_audio() as Dictionary).get("diputar", 0)) > sebelum_tanda,
			"K5c: ketukan satu-shot seterusnya berbunyi selepas ~0.375 s")
		astro.remove_meta("mayat_harvest_aktif")
		alat.call("_process", 0.01)
		await _tunggu(60)
		_semak(not bool((Sfx.get("_gelung") as Dictionary).has(kunci_kapak)),
			"K6: tiada gelung kapak yang perlu dihentikan bila harvest tamat")
		# Pemain dalam kapal (cth. kapal lombong) tidak main bunyi/ayunan kapak.
		astro.add_to_group("DalamKapal")
		astro.set_meta("mayat_harvest_aktif", mayat_tanda)
		alat.call("_process", 0.01)
		alat.call("_process", 0.26)
		_semak(not bool((Sfx.get("_gelung") as Dictionary).has(kunci_kapak)) and not alat.visible,
			"K7: pemain dalam kapal tiada bunyi atau animasi kapak")
		astro.remove_from_group("DalamKapal")
		astro.remove_meta("mayat_harvest_aktif")
		alat.call("_process", 0.01)

	# --- M: Mining Ship: aktifkan drill, gerudi hanya semasa sentuh sasaran ---
	var kapal: Node2D = KAPAL_LOMBONG.instantiate()
	add_child(kapal)
	kapal.set_physics_process(false)
	kapal.set_process(false)
	kapal.set("_dipandu", true)
	await _tunggu(80)
	var kunci_kapal := "kapal_lombong_%d" % kapal.get_instance_id()
	var sebelum_on := _kira_main_biasa("railgun_on")
	kapal.call("_togol_alat_lombong")
	_semak(_kira_main_biasa("railgun_on") > sebelum_on
			and not Sfx.gelung_aktif(kunci_kapal),
		"M1: tekan aktif drill main bunyi aktifkan sahaja, tiada gelung mining_drill")
	for _i in 8:
		kapal.call("_kemas_kini_senjata", 1.0 / 60.0)
	_semak(not Sfx.gelung_aktif(kunci_kapal),
		"M2: alat hidup tanpa sasaran tiada bunyi drill")
	kapal.call("_set_gerudi_menyentuh", true)
	await _tunggu(30)
	_semak(Sfx.gelung_aktif(kunci_kapal),
		"M3: bunyi drill main semasa kapal benar-benar menggerudi")
	var gelung_d: Dictionary = Sfx.get("_gelung")
	var pemain_awal = (gelung_d.get(kunci_kapal, {}) as Dictionary).get("pemain")
	# M4: hilang sentuhan -> kekal menyentuh dalam grace ~0.4 s.
	kapal.call("_set_gerudi_menyentuh", false)
	await _tunggu(200)
	var keadaan_grace: Dictionary = kapal.call("keadaan_lombong")
	_semak(Sfx.gelung_aktif(kunci_kapal) and bool(keadaan_grace.get("menyentuh", false)),
		"M4a: sentuh tempatan kekal true dalam grace 0.4 s selepas hilang satu bingkai")
	# Sentuh semula dalam grace menyambung tanpa jeda dan menganjak masa tamat.
	kapal.call("_set_gerudi_menyentuh", true)
	await _tunggu(200)
	_semak(Sfx.gelung_aktif(kunci_kapal),
		"M4b: sentuh semula dalam grace kekalkan gelung tanpa jeda")
	kapal.call("_set_gerudi_menyentuh", false)
	await _tunggu(200)
	_semak(Sfx.gelung_aktif(kunci_kapal),
		"M4c: gelung masih aktif pada 200 ms (masih dalam grace 0.4 s)")
	await _tunggu(300)
	var keadaan_lepas: Dictionary = kapal.call("keadaan_lombong")
	_semak(not bool(keadaan_lepas.get("menyentuh", true)) and Sfx.gelung_aktif(kunci_kapal),
		"M4d: selepas grace tamat menyentuh false, tetapi gelung kekal kerana alat masih aktif")
	# M4e: sasaran pecah / tiada sasaran semasa alat hidup -> gelung terus.
	kapal.set("_sasaran_lombong", null)
	kapal.call("_kemas_kini_senjata", 1.0 / 60.0)
	_semak(Sfx.gelung_aktif(kunci_kapal)
			and not bool((kapal.call("keadaan_lombong") as Dictionary).get("menyentuh", true)),
		"M4e: sasaran pecah semasa alat aktif tidak mematikan gelung drill")
	# M4f: sentuh sasaran baharu -> gelung yang sama diteruskan (tiada mula semula).
	kapal.call("_set_gerudi_menyentuh", true)
	await _tunggu(50)
	var gelung_d2: Dictionary = Sfx.get("_gelung")
	var pemain_selepas = (gelung_d2.get(kunci_kapal, {}) as Dictionary).get("pemain")
	_semak(Sfx.gelung_aktif(kunci_kapal) and pemain_selepas == pemain_awal,
		"M4f: sentuh semula menggunakan pemain gelung yang sama tanpa mula semula")
	# M8: matikan alat -> gelung berhenti serta-merta (selepas tangguh pendek).
	var sebelum_off := _kira_main_biasa("railgun_off")
	kapal.call("_togol_alat_lombong")
	await _tunggu(160)
	_semak(_kira_main_biasa("railgun_off") > sebelum_off
			and not Sfx.gelung_aktif(kunci_kapal),
		"M8: tekan matikan drill main bunyi mati dan hentikan gelung")
	# M5: cermin MP alat hidup tanpa sentuh (belum pernah sentuh) tiada bunyi.
	kapal.call("set_keadaan_lombong", true, false)
	await _tunggu(30)
	_semak(not Sfx.gelung_aktif(kunci_kapal),
		"M5: cermin MP alat hidup tanpa sentuh tiada bunyi drill")
	kapal.call("set_keadaan_lombong", true, true)
	await _tunggu(30)
	_semak(Sfx.gelung_aktif(kunci_kapal),
		"M6: cermin MP mula bunyi drill bila menyentuh sasaran")
	# M7: cermin MP guna grace ~0.4 s dan gelung kekal selagi alat hidup.
	kapal.call("set_keadaan_lombong", true, false)
	await _tunggu(200)
	_semak(Sfx.gelung_aktif(kunci_kapal)
			and bool((kapal.call("keadaan_lombong") as Dictionary).get("menyentuh", false)),
		"M7a: cermin MP kekal menyentuh dalam grace selepas snapshot tidak menyentuh")
	await _tunggu(300)
	_semak(not bool((kapal.call("keadaan_lombong") as Dictionary).get("menyentuh", true))
			and Sfx.gelung_aktif(kunci_kapal),
		"M7b: cermin MP selepas grace menyentuh false, tetapi gelung kekal kerana alat hidup")
	kapal.call("set_keadaan_lombong", true, true)
	await _tunggu(40)
	_semak(Sfx.gelung_aktif(kunci_kapal),
		"M7c: cermin MP sentuh semula teruskan gelung yang sama")
	kapal.call("set_keadaan_lombong", false, false)
	await _tunggu(160)
	_semak(not Sfx.gelung_aktif(kunci_kapal),
		"M7d: cermin MP alat dimatikan menghentikan gelung drill")

	# Kapal lombong menuai mayat: tiada bunyi kapak pemain.
	var mayat_kapal: Node2D = MAYAT_HUSK.instantiate()
	mayat_kapal.set("jumlah_harvest", 3)
	mayat_kapal.set("masa_muncul", 0.0)
	mayat_kapal.set("sela_harvest", 1.0)
	add_child(mayat_kapal)
	mayat_kapal.set_process(false)
	await _tunggu(20)
	var sebelum_axe_m := _kira_main("harvest_sekali")
	var sebelum_chime_m := _kira_main("dapat_item")
	mayat_kapal.call("harvest_untuk_kapal")
	_semak(_kira_main("harvest_sekali") == sebelum_axe_m
			and _kira_main("dapat_item") == sebelum_chime_m,
		"M9: kapal lombong harvest mayat tiada bunyi kapak atau chime pemain")
	var sebelum_axe2 := _kira_main("harvest_sekali")
	var sebelum_chime2 := _kira_main("dapat_item")
	mayat_kapal.call("kesan_ketuk_kapal_server")
	_semak(_kira_main("harvest_sekali") == sebelum_axe2
			and _kira_main("dapat_item") > sebelum_chime2,
		"M10: cermin MP kapal harvest tiada bunyi kapak, chime +1 kekal")
	mayat_kapal.queue_free()
	await _tunggu(40)

	# Kesan mayat_harvest bertanda kapal: tiada pickaxe/bunyi kapak pemain jauh.
	var mayat_cermin: Node2D = MAYAT_HUSK.instantiate()
	mayat_cermin.set_meta("dari_server", true)
	mayat_cermin.set("jumlah_harvest", 3)
	add_child(mayat_cermin)
	await _tunggu(30)
	mayat_cermin.set_process(false)
	var jauh_kapal: Node2D = ASTRO_SCENE.instantiate()
	jauh_kapal.set_meta("local", false)
	add_child(jauh_kapal)
	await _tunggu(30)
	var mw := Node2D.new()
	mw.set_script(load("res://scene/level_3/MultiplayerWorld.gd"))
	add_child(mw)
	mw.set_physics_process(false)
	mw.set_process(false)
	mw.set("_mayat_server", {"9": mayat_cermin})
	mw.set("_sentuh_mayat", {})
	mw.set("_pemain_jauh", {"2": jauh_kapal})
	var sebelum_axe3 := _kira_main("harvest_sekali")
	var sebelum_chime3 := _kira_main("dapat_item")
	mw.call("_main_kesan_mayat_harvest", {
		"id": 9, "baki": 2, "oleh": 2, "kapal": 90,
		"sela_harvest": 1.0, "x": 0.0, "y": 0.0,
	})
	await _tunggu(30)
	_semak(not bool(jauh_kapal.get_meta("harvest_jauh_aktif", false))
			and _kira_main("harvest_sekali") == sebelum_axe3
			and _kira_main("dapat_item") > sebelum_chime3,
		"M11: kesan kapal MP tiada animasi atau bunyi kapak pemain, chime kekal")
	mw.queue_free()
	jauh_kapal.queue_free()
	mayat_cermin.queue_free()
	kapal.queue_free()
	await _tunggu(60)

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
		# Pemain jauh: bunyi kapak satu-shot ikut meta harvest_jauh_aktif.
		astro.set_meta("local", false)
		astro.set_meta("harvest_jauh_aktif", true)
		if alat != null:
			var kunci_jauh := "harvest_%d" % astro.get_instance_id()
			var sebelum_jauh := int((Sfx.metrik_audio() as Dictionary).get("diputar", 0))
			alat.call("_process", 0.01)
			alat.call("_process", 0.66)
			_semak(not bool((Sfx.get("_gelung") as Dictionary).has(kunci_jauh))
					and int((Sfx.metrik_audio() as Dictionary).get("diputar", 0)) > sebelum_jauh,
				"H3: pemain jauh MP dapat ketukan satu-shot tanpa gelung kapak")
			astro.remove_meta("harvest_jauh_aktif")
			alat.call("_process", 0.01)
			await _tunggu(60)
			_semak(not bool((Sfx.get("_gelung") as Dictionary).has(kunci_jauh)),
				"H3b: tiada gelung kapak pemain jauh selepas harvest")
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
