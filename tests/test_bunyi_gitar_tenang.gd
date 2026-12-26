extends Node2D

## Ujian headless muzik ambient rawak (SP: default, MP: -- --mod=mp).
## - M1-M4: ambient biasa = loceng ting-ting (gelung 60 s, -13 dB); tiga track
##   rawak (gitar asal, piano santai, loceng santai) dimuat tanpa loop, aras
##   -13 dB; jeda rawak 2-5 minit (120-300 s); aras lawan/ambien kekal.
## - R1: pemilihan rawak menghasilkan ketiga-tiga track.
## - R2-R3: track pilihan mula dengan fade masuk bertindih dengan ambient,
##   main di -13 dB, kemudian fade keluar + ambient masuk tanpa jurang senyap,
##   dan pemasa rawak 120-300 s dikira semula.
## - R4: tiada syarat aktiviti (bergerak, lombong, craft, UI terbuka).
## - R5: lawan bermula -> tukar serta-merta, track rawak berhenti; lawan habis
##   -> ambient loceng ting-ting fade 1.5 s, pemasa rawak mula semula.
## - R6: menu utama -> loceng ting-ting sahaja, tiada track rawak/jadual.
## - MP: logik sama; pemain jauh mati tidak menghalang jadual tempatan.

var lulus: bool = true
var mp_mode: bool = false
var _konstan: Dictionary = {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
	if mp_mode:
		NetworkManager.aktif = true
		NetworkManager.is_ready = true
		NetworkManager.mod_server = false
		NetworkManager.user_id = "1"
	else:
		NetworkManager.aktif = false
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame


func _gitar() -> AudioStreamPlayer:
	return Sfx.get("_muzik_gitar") as AudioStreamPlayer


func _ambien() -> AudioStreamPlayer:
	return Sfx.get("_ambien") as AudioStreamPlayer


func _muzik() -> AudioStreamPlayer:
	return Sfx.get("_muzik_lawan") as AudioStreamPlayer


func _timer_rawak() -> float:
	return float(Sfx.get("_masa_gitar_berikut"))


func _gitar_aktif() -> bool:
	return bool(Sfx.get("_gitar_aktif"))


func _pudar() -> bool:
	return bool(Sfx.get("_gitar_sedang_pudar"))


func _timer_sah(nilai: float) -> bool:
	return nilai >= float(_konstan.get("JEDA_GITAR_MIN", 120.0)) - 5.0 \
		and nilai <= float(_konstan.get("JEDA_GITAR_MAKS", 300.0)) + 0.001


func _fail_semasa() -> String:
	return str(Sfx.get("_fail_rawak_semasa"))


func _paksa_mula() -> void:
	Sfx.set("_masa_gitar_berikut", 0.0)


func _bersih_ujian() -> void:
	Sfx.call("_hentikan_gitar_segera")
	Sfx.call("_tukar_ambien", _ambien(), 0.0)
	await _tunggu(40)


func _jalan() -> void:
	await _tunggu(80)
	_konstan = (Sfx.get_script() as GDScript).get_script_constant_map()
	var gitar := _gitar()
	var amb := _ambien()
	var muzik := _muzik()
	_semak(gitar != null and amb != null and muzik != null,
		"M0: pemain ambient, muzik lawan dan muzik rawak wujud")
	if gitar == null or amb == null or muzik == null:
		_selesai()
		return

	# --- M1-M4: fail, stream, aras dan pemasa ---
	_semak(str(_konstan.get("FAIL_AMBIEN", "")) == "ambien_tingting_santai_60s.mp3"
			and ResourceLoader.exists("res://audio/ambien_tingting_santai_60s.mp3")
			and amb.stream is AudioStreamMP3
			and (amb.stream as AudioStreamMP3).loop
			and absf(amb.stream.get_length() - 60.0) < 1.0,
		"M1: ambient biasa guna loceng ting-ting 60 s sebagai gelung (%.2f s)" % amb.stream.get_length())
	_semak(str(_konstan.get("FAIL_GITAR", "")) == "muzik_gitar_pantai.mp3"
			and str(_konstan.get("FAIL_PIANO", "")) == "ambien_piano_santai_60s.mp3"
			and str(_konstan.get("FAIL_LOCENG_SANTAI", "")) == "ambien_loceng_santai_60s.mp3"
			and (Sfx.get("_aliran_rawak") as Dictionary).size() == 3,
		"M2: tiga track rawak = gitar asal, piano santai, loceng santai dimuat")
	var semua_ok: bool = true
	for fail in (Sfx.get("_aliran_rawak") as Dictionary).keys():
		var stream: AudioStream = (Sfx.get("_aliran_rawak") as Dictionary)[fail]
		if not (stream is AudioStreamMP3) or (stream as AudioStreamMP3).loop \
				or absf(stream.get_length() - 60.0) > 1.0:
			semua_ok = false
	_semak(semua_ok, "M2b: setiap track rawak MP3 tanpa loop, panjang ~60 s")
	_semak(absf(float(_konstan.get("ISIPADU_GITAR", 0.0)) + 13.0) < 0.001
			and absf(float(_konstan.get("ISIPADU_AMBIEN", 0.0)) + 13.0) < 0.001
			and absf(float(_konstan.get("ISIPADU_LAWAN", 0.0)) + 19.7) < 0.001,
		"M3: aras track rawak/ambient -13 dB dan lawan -19.7 dB tidak berubah")
	_semak(absf(float(_konstan.get("JEDA_GITAR_MIN", 0.0)) - 120.0) < 0.001
			and absf(float(_konstan.get("JEDA_GITAR_MAKS", 0.0)) - 300.0) < 0.001
			and absf(float(_konstan.get("MASA_FADE_GITAR", 0.0)) - 2.0) < 0.001
			and absf(float(_konstan.get("MASA_FADE_LAWAN", 0.0)) - 1.5) < 0.001
			and absf(float(_konstan.get("MASA_FADE_AMBIEN", 0.0)) - 1.5) < 0.001,
		"M4: jeda rawak 120-300 s, fade 2.0 s, fade lawan/ambien 1.5 s")
	_semak(amb.playing and absf(amb.volume_db + 13.0) < 0.01
			and not gitar.playing and absf(gitar.volume_db + 40.0) < 0.01
			and _timer_sah(_timer_rawak()),
		"M4b: ambient loceng ting-ting main -13 dB; giliran rawak %.1f s belum tiba" % _timer_rawak())

	var _pemain := Node2D.new()
	_pemain.name = "PemainUji"
	_pemain.add_to_group("Player")
	_pemain.set_meta("local", true)
	add_child(_pemain)
	await _tunggu(60)

	# --- R1: ketiga-tiga track boleh dipilih secara rawak ---
	seed(424242)
	var kira: Dictionary = {}
	for i in 60:
		Sfx.call("_hentikan_gitar_segera")
		Sfx.call("_mula_gitar")
		kira[_fail_semasa()] = int(kira.get(_fail_semasa(), 0)) + 1
	Sfx.call("_hentikan_gitar_segera")
	Sfx.call("_tukar_ambien", amb, 0.0)
	_semak(kira.has("muzik_gitar_pantai.mp3")
			and kira.has("ambien_piano_santai_60s.mp3")
			and kira.has("ambien_loceng_santai_60s.mp3")
			and kira.size() == 3,
		"R1: pemilihan rawak menghasilkan ketiga-tiga track (%s)" % str(kira))
	await _tunggu(40)

	# --- R2: fade masuk bertindih, aras -13 dB ---
	_paksa_mula()
	await _tunggu(90)
	_semak(gitar.playing and _gitar_aktif() and not _pudar()
			and gitar.volume_db > -39.9 and gitar.volume_db < -13.05
			and amb.playing and amb.volume_db > -39.9 and amb.volume_db < -13.05,
		"R2: track rawak mula dengan fade masuk bertindih (track %.2f dB, ambient %.2f dB, %s)" % [
			gitar.volume_db, amb.volume_db, _fail_semasa()])
	_semak(_fail_semasa() in ["muzik_gitar_pantai.mp3", "ambien_piano_santai_60s.mp3",
			"ambien_loceng_santai_60s.mp3"],
		"R2b: track dipilih daripada tiga senarai rawak")
	await _tunggu(2200)
	_semak(gitar.playing and absf(gitar.volume_db + 13.0) < 0.15
			and absf(amb.volume_db + 40.0) < 0.5,
		"R2c: track rawak di -13 dB menggantikan ambient (track %.2f dB, ambient %.2f dB)" % [
			gitar.volume_db, amb.volume_db])

	# --- R4: tiada syarat aktiviti ---
	_pemain.global_position += Vector2(60.0, 0.0)
	_pemain.set_meta("lombong_aktif", true)
	_pemain.set_meta("craft_aktif", true)
	var panel := Control.new()
	panel.name = "PanelUji"
	panel.add_to_group("UI_Dunia")
	panel.visible = true
	add_child(panel)
	var menu_ui := Control.new()
	menu_ui.name = "MenuUI"
	menu_ui.visible = true
	add_child(menu_ui)
	await _tunggu(150)
	_semak(gitar.playing and _gitar_aktif() and not _pudar(),
		"R4: bergerak, melombong, craft dan UI terbuka tidak menghalang track rawak")
	panel.queue_free()
	menu_ui.queue_free()
	_pemain.remove_meta("lombong_aktif")
	_pemain.remove_meta("craft_aktif")
	await _tunggu(30)

	# --- R3: track habis -> fade keluar + ambient masuk, pemasa baharu ---
	Sfx.set("_gitar_masa_main", gitar.stream.get_length() - 2.0 - 0.05)
	await _tunggu(160)
	_semak(gitar.playing and _pudar()
			and gitar.volume_db < -13.05 and gitar.volume_db > -39.9
			and amb.volume_db > -39.9 and amb.volume_db < -13.05,
		"R3: hujung track memudarkan track keluar dan ambient masuk bertindih (track %.2f, ambient %.2f)" % [
			gitar.volume_db, amb.volume_db])
	await _tunggu(2250)
	_semak(not gitar.playing and not _gitar_aktif() and not _pudar()
			and absf(amb.volume_db + 13.0) < 0.1 and _timer_sah(_timer_rawak()),
		"R3b: track habis -> berhenti, ambient ting-ting pulih -13 dB, pemasa rawak baharu %.1f s" % _timer_rawak())

	# --- R6: menu utama loceng sahaja, tiada jadual rawak ---
	var menu_root := CanvasLayer.new()
	menu_root.name = "MainMenu"
	get_tree().root.add_child(menu_root)
	_paksa_mula()
	await _tunggu(150)
	_semak(not gitar.playing and not _gitar_aktif()
			and amb.playing and absf(amb.volume_db + 13.0) < 0.05
			and _timer_sah(_timer_rawak()),
		"R6: menu utama -> loceng ting-ting sahaja, tiada track rawak")
	menu_root.queue_free()
	await _tunggu(40)

	_paksa_mula()
	await _tunggu(90)
	_semak(gitar.playing and _gitar_aktif(),
		"R6b: keluar menu utama -> jadual rawak aktif semula")
	menu_root = CanvasLayer.new()
	menu_root.name = "MainMenu"
	get_tree().root.add_child(menu_root)
	await _tunggu(120)
	_semak(not gitar.playing and not _gitar_aktif()
			and amb.playing and absf(amb.volume_db + 13.0) < 0.05
			and _timer_sah(_timer_rawak()),
		"R6c: masuk menu utama semasa track rawak -> track berhenti, ambient loceng pulih")
	_paksa_mula()
	await _tunggu(120)
	_semak(not gitar.playing and _timer_sah(_timer_rawak()),
		"R6d: pemasa rawak tidak berjalan dalam menu utama")
	menu_root.queue_free()
	await _tunggu(40)
	await _bersih_ujian()

	# --- R5: lawan bermula/habis ---
	_paksa_mula()
	await _tunggu(90)
	_semak(gitar.playing and _gitar_aktif(), "R5: track rawak bermain sebelum lawan")
	var mob := Node.new()
	mob.name = "MobUji"
	add_child(mob)
	JenisMob.set_mengejar(mob, true)
	await _tunggu(90)
	_semak(muzik.playing and absf(muzik.volume_db + 19.7) < 0.1
			and amb.volume_db <= -39.0
			and not gitar.playing and not _gitar_aktif()
			and _timer_sah(_timer_rawak()),
		"R5a: lawan bermula -> muzik lawan -19.7 dB serta-merta, track rawak berhenti, pemasa dikira semula")
	JenisMob.set_mengejar(mob, false)
	await _tunggu(90)
	_semak(muzik.playing and muzik.volume_db < -19.8 and muzik.volume_db > -39.5
			and amb.playing and amb.volume_db > -39.9 and amb.volume_db < -13.05
			and not gitar.playing,
		"R5b: lawan habis -> fade lawan dan ambient loceng 1.5 s bermula, track rawak kekal senyap")
	await _tunggu(500)
	_semak(muzik.playing and muzik.volume_db < -20.8 and muzik.volume_db > -39.5
			and amb.volume_db > -39.9 and amb.volume_db < -14.0
			and not gitar.playing,
		"R5c: fade lawan->ambient masih berjalan di tengah 1.5 s")
	await _tunggu(1300)
	_semak(not muzik.playing and absf(amb.volume_db + 13.0) < 0.1
			and not gitar.playing and _timer_sah(_timer_rawak()),
		"R5d: selepas 1.5 s muzik lawan berhenti, ambient loceng pulih -13 dB, jadual rawak mula semula %.1f s" % _timer_rawak())
	mob.queue_free()
	await _tunggu(30)

	if mp_mode:
		var remote := Node2D.new()
		remote.name = "PemainJauhUji"
		remote.add_to_group("Player")
		remote.set_meta("local", false)
		add_child(remote)
		var hc_jauh := Node.new()
		hc_jauh.name = "HealthComponent"
		hc_jauh.set("is_dead", true)
		remote.add_child(hc_jauh)
		_paksa_mula()
		await _tunggu(90)
		_semak(gitar.playing and _gitar_aktif(),
			"MP1: jadual rawak ikut pemain tempatan; pemain jauh mati tidak menghalang")
		remote.queue_free()
		await _tunggu(30)
		await _bersih_ujian()

	if is_instance_valid(_pemain):
		_pemain.queue_free()
	_selesai()


func _selesai() -> void:
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
