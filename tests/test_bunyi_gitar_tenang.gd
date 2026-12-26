extends Node2D

## Ujian headless muzik gitar santai (SP: default, MP: -- --mod=mp).
## - G1-G4: fail muzik gitar 60 s (tanpa loop), aras -13 dB, timer rawak
##   300-600 s, ambient/lawan kekal pada aras asal dan fade lawan 1.5 s.
## - G5: pemain tenang = hidup, tiada lawan/muzik lawan, tiada menu/UI.
##   Bergerak, menembak, melombong, harvest, craft dan kapal menggerudi
##   semuanya dikira tenang dan mula lagu gitar. Menu/UI terbuka dan mati
##   bukan tenang. Musuh mengejar mencetuskan muzik lawan serta-merta.
## - G6-G9: fade masuk lembut, musuh semasa lagu, ambient pulih selepas
##   fade 1.5 s, lagu habis memudar keluar dan timer rawak dikira semula.
## - MP: keadaan pemain tempatan diguna; pemain jauh yang mati/bergerak
##   tidak menghalang atau mencetuskan muzik gitar.

class HCUji extends Node:
	var is_dead: bool = false

class KapalUji extends Node2D:
	var _pemain: Node = null
	var _alat_aktif: bool = false
	func dipandu() -> bool:
		return true
	func keadaan_lombong() -> Dictionary:
		return {"hidup": _alat_aktif, "menyentuh": _alat_aktif}

var lulus: bool = true
var mp_mode: bool = false
var _pemain: Node2D = null
var _hc: HCUji = null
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


func _timer_gitar() -> float:
	return float(Sfx.get("_masa_gitar_berikut"))


func _gitar_aktif() -> bool:
	return bool(Sfx.get("_gitar_aktif"))


func _tenang() -> bool:
	return bool(Sfx.call("pemain_tenang"))


func _timer_rawak_sah(nilai: float) -> bool:
	return nilai >= float(_konstan.get("JEDA_GITAR_MIN", 300.0)) - 5.0 \
		and nilai <= float(_konstan.get("JEDA_GITAR_MAKS", 600.0)) + 0.001


func _paksa_sedia_gitar() -> void:
	Sfx.set("_masa_gitar_berikut", 0.0)
	Sfx.set("_tenang_sebelum", true)


func _tidak_mula(mesej: String) -> void:
	var gitar := _gitar()
	await _tunggu(90)
	_semak(not gitar.playing and not _gitar_aktif() and not _tenang(),
		mesej + " (tiada lagu gitar)")
	_semak(_timer_rawak_sah(_timer_gitar()),
		mesej + " (timer rawak dikira semula: %.1f s)" % _timer_gitar())


func _mula_tenang(mesej: String) -> void:
	var gitar := _gitar()
	await _tunggu(90)
	_semak(gitar.playing and _gitar_aktif()
			and not bool(Sfx.get("_gitar_sedang_pudar")) and _tenang(),
		mesej)


func _henti_gitar_ujian() -> void:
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
		"G0: pemain ambient, muzik lawan dan muzik gitar wujud")
	if gitar == null or amb == null or muzik == null:
		_selesai()
		return

	# --- G1-G4: fail, aras, timer dan peraturan muzik sedia ada ---
	_semak(str(_konstan.get("FAIL_GITAR", "")) == "muzik_gitar_pantai.mp3"
			and ResourceLoader.exists("res://audio/muzik_gitar_pantai.mp3"),
		"G1: muzik gitar guna fail tempatan audio/muzik_gitar_pantai.mp3")
	var mp3 := gitar.stream as AudioStreamMP3
	_semak(mp3 != null and not mp3.loop and absf(mp3.get_length() - 60.0) < 0.8,
		"G2: fail gitar MP3 tanpa loop, panjang ~60 s (%.3f s)" % (
			mp3.get_length() if mp3 != null else 0.0))
	_semak(absf(float(_konstan.get("ISIPADU_GITAR", 0.0)) + 13.0) < 0.001
			and absf(float(_konstan.get("ISIPADU_AMBIEN", 0.0)) + 13.0) < 0.001
			and absf(float(_konstan.get("ISIPADU_LAWAN", 0.0)) + 19.7) < 0.001,
		"G3: aras gitar/ambient -13 dB dan lawan -19.7 dB tidak berubah")
	_semak(absf(float(_konstan.get("JEDA_GITAR_MIN", 0.0)) - 300.0) < 0.001
			and absf(float(_konstan.get("JEDA_GITAR_MAKS", 0.0)) - 600.0) < 0.001
			and absf(float(_konstan.get("MASA_FADE_GITAR", 0.0)) - 2.0) < 0.001
			and absf(float(_konstan.get("MASA_FADE_LAWAN", 0.0)) - 1.5) < 0.001
			and absf(float(_konstan.get("MASA_FADE_AMBIEN", 0.0)) - 1.5) < 0.001,
		"G4: jeda 300-600 s, fade gitar 2.0 s, fade lawan 1.5 s kekal")
	_semak(amb.playing and absf(amb.volume_db + 13.0) < 0.01
			and not gitar.playing and absf(gitar.volume_db + 40.0) < 0.01
			and _timer_rawak_sah(_timer_gitar()),
		"G4b: ambient biasa main -13 dB dan giliran gitar rawak %.1f s belum tiba" % _timer_gitar())

	_pemain = Node2D.new()
	_pemain.name = "PemainUji"
	_pemain.add_to_group("Player")
	_pemain.set_meta("local", true)
	add_child(_pemain)
	_hc = HCUji.new()
	_hc.name = "HealthComponent"
	_pemain.add_child(_hc)
	await _tunggu(80)

	# --- G5: aktiviti yang tetap dikira tenang ---
	_paksa_sedia_gitar()
	_pemain.global_position += Vector2(60.0, 0.0)
	await _mula_tenang("G5a: pemain bergerak dikira tenang dan mula lagu gitar")
	_pemain.global_position += Vector2(60.0, 0.0)
	await _tunggu(150)
	_semak(gitar.playing and _gitar_aktif()
			and not bool(Sfx.get("_gitar_sedang_pudar")),
		"G5a2: bergerak semasa lagu gitar kekal main")
	await _henti_gitar_ujian()

	_paksa_sedia_gitar()
	Sfx.mainkan_di("tembakan", _pemain.global_position, -7.0)
	await _mula_tenang("G5b: menembak tanpa musuh dikira tenang dan mula lagu gitar")
	await _henti_gitar_ujian()

	_paksa_sedia_gitar()
	_pemain.set_meta("lombong_aktif", true)
	_pemain.set_meta("batu_lombong_aktif", true)
	_pemain.set_meta("sentuh_meteorit", "meteor_uji")
	await _mula_tenang("G5c: melombong dikira tenang dan mula lagu gitar")
	_pemain.remove_meta("lombong_aktif")
	_pemain.remove_meta("batu_lombong_aktif")
	_pemain.remove_meta("sentuh_meteorit")
	await _henti_gitar_ujian()

	_paksa_sedia_gitar()
	_pemain.set_meta("harvest_aktif", true)
	_pemain.set_meta("mayat_harvest_aktif", self)
	await _mula_tenang("G5d: harvest dikira tenang dan mula lagu gitar")
	_pemain.remove_meta("harvest_aktif")
	_pemain.remove_meta("mayat_harvest_aktif")
	await _henti_gitar_ujian()

	var stesen_craft := Node.new()
	stesen_craft.name = "StesenCraftUji"
	stesen_craft.add_to_group("Smelter")
	stesen_craft.add_to_group("Fabricator")
	stesen_craft.set_meta("craft_aktif", true)
	add_child(stesen_craft)
	var menu_craft := Control.new()
	menu_craft.name = "MenuUI"
	menu_craft.visible = true
	stesen_craft.add_child(menu_craft)
	_pemain.set_meta("craft_aktif", true)
	_paksa_sedia_gitar()
	await _mula_tenang("G5e: craft (termasuk menu stesen craft) dikira tenang dan mula lagu gitar")
	_pemain.remove_meta("craft_aktif")
	stesen_craft.queue_free()
	await _tunggu(30)
	await _henti_gitar_ujian()

	var kapal := KapalUji.new()
	kapal.name = "KapalUji"
	kapal._pemain = _pemain
	kapal.add_to_group("Spaceship")
	add_child(kapal)
	kapal.global_position = _pemain.global_position
	kapal._alat_aktif = true
	_paksa_sedia_gitar()
	await _mula_tenang("G5f: kapal pemain sedang menggerudi dikira tenang dan mula lagu gitar")
	kapal._alat_aktif = false
	kapal.queue_free()
	await _tunggu(30)
	await _henti_gitar_ujian()

	# --- Syarat yang masih menghalang: menu/UI terbuka dan pemain mati ---
	_paksa_sedia_gitar()
	var panel := Control.new()
	panel.name = "PanelUji"
	panel.add_to_group("UI_Dunia")
	add_child(panel)
	panel.visible = true
	await _tidak_mula("G5g: menu/UI dunia terbuka bukan tenang")
	panel.queue_free()
	await _tunggu(30)

	_paksa_sedia_gitar()
	var menu_ui := Control.new()
	menu_ui.name = "MenuUI"
	menu_ui.visible = true
	add_child(menu_ui)
	await _tidak_mula("G5g2: MenuUI kilang/perabot terbuka bukan tenang")
	menu_ui.queue_free()
	await _tunggu(30)

	_hc.is_dead = true
	_paksa_sedia_gitar()
	await _tidak_mula("G5h: pemain mati bukan tenang")
	_hc.is_dead = false
	await _tunggu(30)

	var mob := Node.new()
	mob.name = "MobUji"
	add_child(mob)
	JenisMob.set_mengejar(mob, true)
	_paksa_sedia_gitar()
	await _tunggu(90)
	_semak(not gitar.playing and not _gitar_aktif() and not _tenang()
			and muzik.playing and absf(muzik.volume_db + 19.7) < 0.1
			and amb.volume_db <= -39.0 and _timer_rawak_sah(_timer_gitar()),
		"G5j: musuh mengejar bukan tenang; muzik lawan serta-merta -19.7 dB")
	JenisMob.set_mengejar(mob, false)
	await _tunggu(1750)
	await _tunggu(60)
	_semak(not muzik.playing and absf(amb.volume_db + 13.0) < 0.1
			and not gitar.playing,
		"G5k: selepas musuh hilang ambient pulih -13 dB, tiada lagu gitar")

	# --- G6: mula lagu gitar dan fade masuk lembut ---
	_paksa_sedia_gitar()
	await _mula_tenang("G6: pemain tenang mula lagu gitar selepas timer rawak tamat")
	_semak(gitar.volume_db > -39.9 and gitar.volume_db < -13.05
			and amb.volume_db > -39.9 and amb.volume_db < -13.05,
		"G6b: fade masuk lembut berjalan (gitar %.2f dB, ambient %.2f dB)" % [
			gitar.volume_db, amb.volume_db])
	await _tunggu(2200)
	_semak(gitar.playing and absf(gitar.volume_db + 13.0) < 0.15
			and absf(amb.volume_db + 40.0) < 0.5,
		"G6c: gitar di aras -13 dB menggantikan ambient (gitar %.2f dB, ambient %.2f dB)" % [
			gitar.volume_db, amb.volume_db])

	# --- G7: musuh datang semasa lagu -> muzik lawan serta-merta ---
	JenisMob.set_mengejar(mob, true)
	await _tunggu(90)
	_semak(muzik.playing and absf(muzik.volume_db + 19.7) < 0.1
			and amb.volume_db <= -39.0
			and not gitar.playing and not _gitar_aktif()
			and _timer_rawak_sah(_timer_gitar()) and not _tenang(),
		"G7: musuh datang -> gitar berhenti serta-merta, muzik lawan -19.7 dB, timer dikira semula")
	JenisMob.set_mengejar(mob, false)
	await _tunggu(90)
	_semak(muzik.playing and muzik.volume_db < -19.8 and muzik.volume_db > -39.5
			and amb.volume_db > -39.9 and amb.volume_db < -13.05
			and not gitar.playing,
		"G8: lawan hilang -> fade lawan ke ambient 1.5 s bermula, gitar kekal senyap (muzik %.2f, ambient %.2f)" % [
			muzik.volume_db, amb.volume_db])
	await _tunggu(500)
	_semak(muzik.playing and muzik.volume_db < -20.8 and muzik.volume_db > -39.5
			and amb.volume_db > -39.9 and amb.volume_db < -14.0
			and not gitar.playing,
		"G8b: fade lawan->ambient masih berjalan di tengah 1.5 s")
	await _tunggu(1300)
	_semak(not muzik.playing and absf(amb.volume_db + 13.0) < 0.1
			and not gitar.playing and _timer_rawak_sah(_timer_gitar()),
		"G8c: selepas 1.5 s muzik lawan berhenti, ambient pulih -13 dB, gitar belum mula")
	mob.queue_free()
	await _tunggu(30)

	# --- G9: lagu habis -> fade keluar lembut + timer rawak baharu ---
	var remote: Node2D = null
	if mp_mode:
		remote = Node2D.new()
		remote.name = "PemainJauhUji"
		remote.add_to_group("Player")
		remote.set_meta("local", false)
		add_child(remote)
		remote.global_position = _pemain.global_position + Vector2(900.0, 0.0)
		var hc_jauh := HCUji.new()
		hc_jauh.name = "HealthComponent"
		hc_jauh.is_dead = true
		remote.add_child(hc_jauh)
	_paksa_sedia_gitar()
	await _tunggu(90)
	if mp_mode:
		# Pemain jauh yang mati/bergerak tidak menghalang muzik gitar tempatan.
		remote.global_position += Vector2(20.0, 0.0)
		_semak(gitar.playing and _gitar_aktif() and _tenang(),
			"MP1: muzik gitar ikut keadaan pemain tempatan, bukan pemain jauh")
	else:
		_semak(gitar.playing and _gitar_aktif() and _tenang(),
			"G9: lagu gitar bermula semula untuk ujian penghabisan")
	await _tunggu(80)
	var tempoh := float(_konstan.get("MASA_FADE_GITAR", 2.0))
	Sfx.set("_gitar_masa_main", gitar.stream.get_length() - tempoh - 0.05)
	await _tunggu(160)
	_semak(gitar.playing and bool(Sfx.get("_gitar_sedang_pudar"))
			and gitar.volume_db < -13.05 and gitar.volume_db > -39.9
			and amb.volume_db > -39.9 and amb.volume_db < -13.05,
		"G9b: hujung lagu memudarkan gitar keluar dan ambient masuk (gitar %.2f, ambient %.2f)" % [
			gitar.volume_db, amb.volume_db])
	await _tunggu(2250)
	_semak(not gitar.playing and not _gitar_aktif()
			and not bool(Sfx.get("_gitar_sedang_pudar"))
			and absf(amb.volume_db + 13.0) < 0.1
			and _timer_rawak_sah(_timer_gitar()),
		"G9c: lagu habis -> gitar berhenti, ambient pulih -13 dB, timer rawak baharu %.1f s" % _timer_gitar())

	if mp_mode:
		# Pemain tempatan mati mesti menghalang lagu gitar walaupun pemain jauh hidup.
		var hc_jauh2 := remote.get_node_or_null("HealthComponent") as HCUji
		if hc_jauh2 != null:
			hc_jauh2.is_dead = false
		_hc.is_dead = true
		_paksa_sedia_gitar()
		await _tidak_mula("MP2: pemain tempatan mati menghalang gitar walaupun pemain jauh hidup")
		_hc.is_dead = false
		remote.queue_free()
		await _tunggu(30)

	if is_instance_valid(_pemain):
		_pemain.queue_free()
	_selesai()


func _selesai() -> void:
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
