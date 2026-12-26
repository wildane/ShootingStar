extends Node2D

## Ujian headless bunyi ambient & muzik lawan (SP: default, MP: -- --mod=mp).
## - A1-A5: ambient guna satu fail tetap mix_loceng_gitar_loceng_piano_4min.mp3
##   sebagai gelung 234 saat, aras kekal -13 dB; muzik lawan efektif ~-33 dB
##   RMS, puncak ~-25 dB. Tiada pemain atau jadual gitar rawak.
## - B1-B5: kumpulan MobMengejar mencetuskan muzik lawan serta-merta pada
##   aras penuh; ambien terus senyap. Bila lawan hilang, muzik lawan fade
##   keluar dan ambien fade masuk bersama sepanjang 1.5 saat.
## - MP: mob cermin (husk/raider, piranha, boss, lebah, semut) masuk/keluar
##   kumpulan MobMengejar ikut keadaan server + jarak pemain tempatan, kemudian
##   ambient kembali. Termasuk ujian login: mob jauh senyap, mob dekat berbunyi,
##   dan pembersihan kumpulan/bunyi bila putus atau dunia MP dibuang
##   (peralihan ke ambient kekal fade 1.5 saat).

const MW_SCRIPT := preload("res://scene/level_3/MultiplayerWorld.gd")
const HUSK_SCENE := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")
const PIRANHA_SCENE := preload("res://scene/Mob/Piranha/Piranha.tscn")
const BOSS_SCENE := preload("res://scene/Mob/AquaHuskMiniBoss/AquaHuskMiniBoss.tscn")
const LEBAH_SCENE := preload("res://scene/Mob/Lebah/LebahPekerja.tscn")
const SEMUT_SCENE := preload("res://scene/biome/koloni_ant/semut_worker.tscn")

var lulus: bool = true
var mp_mode: bool = false
var _pemain: Node2D = null


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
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


func _tunggu_syarat(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())


func _ambien() -> AudioStreamPlayer:
	return Sfx.get("_ambien") as AudioStreamPlayer


func _muzik() -> AudioStreamPlayer:
	return Sfx.get("_muzik_lawan") as AudioStreamPlayer


func _stats_muzik(stream: AudioStreamWAV) -> Dictionary:
	var data: PackedByteArray = stream.data
	var jumlah := data.size() / 2
	var jumlah2 := 0.0
	var puncak := 0.0
	for i in jumlah:
		var v: float = float(data.decode_s16(i * 2)) / 32768.0
		jumlah2 += v * v
		puncak = maxf(puncak, absf(v))
	var rms: float = sqrt(jumlah2 / float(maxi(jumlah, 1)))
	return {
		"rms_db": 20.0 * log(maxf(rms, 0.000001)) / log(10.0),
		"peak_db": 20.0 * log(maxf(puncak, 0.000001)) / log(10.0),
	}


func _keadaan_musuh(jenis_state: int, keadaan: int, marah: float = 0.0) -> Dictionary:
	return {"jenis_state": jenis_state, "keadaan": keadaan, "marah": marah,
		"fasa": "", "amaran": 0.0}


func _mob_uji(scene: PackedScene) -> Node2D:
	var m := scene.instantiate() as Node2D
	m.set_meta("dari_server", true)
	add_child(m)
	m.set_physics_process(false)
	m.set_process(false)
	return m


func _jalan() -> void:
	await _tunggu(80)
	_pemain = Node2D.new()
	_pemain.name = "PemainUji"
	_pemain.add_to_group("Player")
	_pemain.set_meta("local", true)
	add_child(_pemain)

	var konstan: Dictionary = (Sfx.get_script() as GDScript).get_script_constant_map()
	var isipadu_lawan: float = float(konstan.get("ISIPADU_LAWAN", 0.0))
	var isipadu_ambien: float = float(konstan.get("ISIPADU_AMBIEN", 0.0))

	# --- A: fail ambient, loop dan aras ---
	var amb := _ambien()
	var muzik := _muzik()
	_semak(amb != null and muzik != null, "A0: pemain ambient dan muzik lawan wujud")
	if amb == null or muzik == null:
		_selesai()
		return
	var amb_stream_awal: AudioStream = amb.stream
	_semak(amb.stream is AudioStreamMP3
			and str(konstan.get("FAIL_AMBIEN", "")) == "mix_loceng_gitar_loceng_piano_4min.mp3"
			and ResourceLoader.exists("res://audio/mix_loceng_gitar_loceng_piano_4min.mp3"),
		"A1: ambient guna fail mix_loceng_gitar_loceng_piano_4min.mp3")
	var mp3 := amb.stream as AudioStreamMP3
	_semak(mp3 != null and mp3.loop and absf(mp3.loop_offset) < 0.001
			and absf(mp3.get_length() - 234.0) < 0.5,
		"A2: ambient MP3 bertanda loop penuh, panjang ~234 s (%.3f s)" % (mp3.get_length() if mp3 != null else 0.0))
	_semak(not konstan.has("FAIL_GITAR") and not konstan.has("JEDA_GITAR_MIN")
			and not konstan.has("JEDA_GITAR_MAKS") and not konstan.has("ISIPADU_GITAR")
			and not konstan.has("MASA_FADE_GITAR") and Sfx.get_node_or_null("MuzikGitar") == null,
		"A2b: sistem lagu gitar dan jeda rawak telah dibuang")
	_semak(amb.playing and absf(amb.volume_db - isipadu_ambien) < 0.01 and isipadu_ambien == -13.0,
		"A3: ambient kekal di aras -13 dB (%.2f dB)" % amb.volume_db)
	var st: Dictionary = _stats_muzik(muzik.stream as AudioStreamWAV)
	var eff_rms: float = float(st.get("rms_db", 0.0)) + isipadu_lawan
	var eff_puncak: float = float(st.get("peak_db", 0.0)) + isipadu_lawan
	_semak(eff_rms > -33.8 and eff_rms < -32.2 and eff_puncak > -25.8 and eff_puncak < -24.2,
		"A4: muzik lawan efektif ~-33 dB RMS, puncak ~-25 dB (RMS %.2f, puncak %.2f, volume %.1f dB)" % [
			eff_rms, eff_puncak, isipadu_lawan])
	_semak(not muzik.playing, "A5: muzik lawan senyap bila tiada mob mengejar")
	_semak(absf(float(konstan.get("TEMPOH_LAWAN", 1.0))) <= 0.001
			and absf(float(konstan.get("MASA_FADE_LAWAN", 0.0)) - 1.5) <= 0.001
			and absf(float(konstan.get("MASA_FADE_AMBIEN", 0.0)) - 1.5) <= 0.001,
		"A6: tanpa tempoh tunggu; lawan->ambient fade 1.5 saat")

	if not mp_mode:
		var mob := Node.new()
		mob.name = "MobUji"
		add_child(mob)
		JenisMob.set_mengejar(mob, true)
		await _tunggu(80)
		_semak(muzik.playing and absf(muzik.volume_db - isipadu_lawan) < 0.1
				and amb.volume_db <= -39.0,
			"B1: mob mengejar cetuskan muzik lawan serta-merta; ambien terus senyap (muzik %.2f dB, ambien %.2f dB)" % [
				muzik.volume_db, amb.volume_db])
		await _tunggu(500)
		_semak(muzik.playing and absf(muzik.volume_db - isipadu_lawan) < 0.1
				and amb.volume_db <= -39.0,
			"B2: muzik kekal aras penuh dan ambien kekal senyap semasa lawan")
		JenisMob.set_mengejar(mob, false)
		await _tunggu(80)
		_semak(muzik.playing and amb.playing
				and muzik.volume_db < isipadu_lawan - 0.1 and muzik.volume_db > -39.5
				and amb.volume_db > -39.5 and amb.volume_db < isipadu_ambien - 0.1,
			"B3: lawan hilang -> muzik lawan mula fade keluar, ambien mula fade masuk (muzik %.2f dB, ambien %.2f dB)" % [
				muzik.volume_db, amb.volume_db])
		await _tunggu(600)
		_semak(muzik.playing and amb.playing
				and muzik.volume_db < isipadu_lawan - 1.0 and muzik.volume_db > -39.5
				and amb.volume_db > -39.5 and amb.volume_db < isipadu_ambien - 1.0,
			"B4: fade masih berjalan di tengah 1.5 saat (muzik %.2f dB, ambien %.2f dB)" % [
				muzik.volume_db, amb.volume_db])
		var siap_sp: bool = await _tunggu_syarat(1400, func(): return not muzik.playing)
		await _tunggu(60)
		_semak(siap_sp and not muzik.playing and amb.playing
				and absf(amb.volume_db - isipadu_ambien) < 0.1,
			"B5: selepas 1.5 saat muzik lawan berhenti dan ambien pulih ke -13 dB (%.2f dB)" % amb.volume_db)
		_semak(absf(muzik.volume_db - isipadu_lawan) < 0.1,
			"B5b: aras muzik lawan kekal pada nilai imbangan (%.2f dB)" % muzik.volume_db)
		_semak(amb.stream == amb_stream_awal,
			"B6: ambient kekal guna aliran loop yang sama selepas kitaran lawan")
	else:
		await _jalan_mp(muzik, isipadu_lawan, isipadu_ambien)

	if is_instance_valid(_pemain):
		_pemain.queue_free()
	_selesai()


func _jalan_mp(muzik: AudioStreamPlayer, isipadu_lawan: float, isipadu_ambien: float) -> void:
	var amb := _ambien()
	var dunia = MW_SCRIPT.new()
	dunia.name = "DuniaUji"
	var husk := _mob_uji(HUSK_SCENE)
	dunia.call("_kemas_kini_state_musuh", husk, _keadaan_musuh(2, 2))
	_semak(husk.is_in_group(JenisMob.KUMPULAN_MENGEJAR),
		"MP1: husk cermin masuk MobMengejar bila server hantar keadaan KEJAR")
	await _tunggu(80)
	_semak(muzik.playing and absf(muzik.volume_db - isipadu_lawan) < 0.1
			and amb.volume_db <= -39.0,
		"MP2: muzik lawan masuk serta-merta daripada keadaan server; ambien terus senyap")
	await _tunggu(500)
	_semak(muzik.playing and absf(muzik.volume_db - isipadu_lawan) < 0.1
			and amb.volume_db <= -39.0,
		"MP3: aras muzik lawan dan ambient sama macam SP")
	dunia.call("_kemas_kini_state_musuh", husk, _keadaan_musuh(2, 0))
	_semak(not husk.is_in_group(JenisMob.KUMPULAN_MENGEJAR),
		"MP4: husk cermin keluar MobMengejar bila server hantar keadaan TENANG")
	await _tunggu(80)
	_semak(muzik.playing and amb.playing
			and muzik.volume_db < isipadu_lawan - 0.1 and muzik.volume_db > -39.5
			and amb.volume_db > -39.5 and amb.volume_db < isipadu_ambien - 0.1,
		"MP5: lawan hilang -> muzik lawan mula fade keluar, ambien mula fade masuk (muzik %.2f dB, ambien %.2f dB)" % [
			muzik.volume_db, amb.volume_db])
	await _tunggu(600)
	_semak(muzik.playing and amb.playing
			and muzik.volume_db < isipadu_lawan - 1.0 and muzik.volume_db > -39.5
			and amb.volume_db > -39.5 and amb.volume_db < isipadu_ambien - 1.0,
		"MP5b: fade masih berjalan di tengah 1.5 saat (muzik %.2f dB, ambien %.2f dB)" % [
			muzik.volume_db, amb.volume_db])
	var siap_mp: bool = await _tunggu_syarat(1400, func(): return not muzik.playing)
	await _tunggu(60)
	_semak(siap_mp and not muzik.playing and amb.playing
			and absf(amb.volume_db - isipadu_ambien) < 0.1
			and absf(muzik.volume_db - isipadu_lawan) < 0.1,
		"MP6: selepas 1.5 saat muzik lawan berhenti dan ambien pulih ke -13 dB (%.2f dB)" % amb.volume_db)

	# Piranha: SERANG (3) = mengejar; TENANG (0) = berhenti.
	var piranha := _mob_uji(PIRANHA_SCENE)
	dunia.call("_kemas_kini_state_musuh", piranha, _keadaan_musuh(2, 3))
	var piranha_on: bool = piranha.is_in_group(JenisMob.KUMPULAN_MENGEJAR)
	dunia.call("_kemas_kini_state_musuh", piranha, _keadaan_musuh(2, 0))
	_semak(piranha_on and not piranha.is_in_group(JenisMob.KUMPULAN_MENGEJAR),
		"MP7: piranha cermin ikut keadaan serang/tenang")

	# Boss AquaHusk: enum sendiri KEJAR=1; DUDUK/BALIK bukan muzik lawan.
	var boss := _mob_uji(BOSS_SCENE)
	var boss_mini: bool = boss.is_in_group("miniboss")
	dunia.call("_kemas_kini_state_musuh", boss, _keadaan_musuh(2, 1))
	var boss_on: bool = boss.is_in_group(JenisMob.KUMPULAN_MENGEJAR)
	dunia.call("_kemas_kini_state_musuh", boss, _keadaan_musuh(2, 2))
	var boss_off: bool = not boss.is_in_group(JenisMob.KUMPULAN_MENGEJAR)
	_semak(boss_mini and boss_on and boss_off,
		"MP8: boss cermin masuk MobMengejar bila KEJAR dan keluar bila BALIK")

	# Lebah: marah > 0 dan ada pemain; 0 = berhenti (kumpulan Lebah sudah dibuang).
	var lebah := _mob_uji(LEBAH_SCENE)
	lebah.remove_from_group("Lebah")
	dunia.call("_kemas_kini_state_musuh", lebah, _keadaan_musuh(2, 2, 5.0))
	var lebah_on: bool = lebah.is_in_group(JenisMob.KUMPULAN_MENGEJAR)
	dunia.call("_kemas_kini_state_musuh", lebah, _keadaan_musuh(2, 0, 0.0))
	_semak(lebah_on and not lebah.is_in_group(JenisMob.KUMPULAN_MENGEJAR),
		"MP9: lebah cermin ikut nilai marah/tenang")

	# Semut: keadaan != TENANG = mengejar.
	var semut := _mob_uji(SEMUT_SCENE)
	dunia.call("_kemas_kini_state_musuh", semut, _keadaan_musuh(2, 2))
	var semut_on: bool = semut.is_in_group(JenisMob.KUMPULAN_MENGEJAR)
	dunia.call("_kemas_kini_state_musuh", semut, _keadaan_musuh(2, 0))
	_semak(semut_on and not semut.is_in_group(JenisMob.KUMPULAN_MENGEJAR),
		"MP10: semut cermin ikut keadaan mengejar/tenang")

	JenisMob.set_mengejar(husk, false)
	for nod in [husk, piranha, boss, lebah, semut]:
		if is_instance_valid(nod):
			nod.queue_free()
	await _tunggu(60)
	dunia.free()
	await _jalan_login_mp(muzik, isipadu_lawan, isipadu_ambien)


## Ujian login MP melalui laluan snapshot musuh sebenar: mob jauh yang
## mengejar pemain lain tidak boleh cetuskan muzik; mob dekat yang mengejar
## pemain tempatan mesti cetuskan muzik. Putus/logout mesti bersihkan
## MobMengejar dan mula fade ke ambient sepanjang 1.5 saat.
func _jalan_login_mp(muzik: AudioStreamPlayer, isipadu_lawan: float,
		isipadu_ambien: float) -> void:
	var amb := _ambien()
	var dunia = MW_SCRIPT.new()
	dunia.name = "DuniaLoginUji"
	add_child(dunia)
	dunia.set_physics_process(false)
	dunia.set_process(false)
	var buat_item := func(id: int, x: float, y: float) -> Dictionary:
		return {
			"id": id, "jenis": "husk", "x": x, "y": y, "rot": 0.0, "hp": 10,
			"jenis_state": 2, "keadaan": 2, "marah": 0.0, "fasa": "", "amaran": 0.0,
		}

	# 1) Login: server hantar mob jauh yang sedang KEJAR (pemain lain).
	dunia.call("_on_musuh_update", {
		"type": "musuh", "seq": 1,
		"musuh": [buat_item.call(101, 1400.0, 0.0)],
	})
	dunia.call("_proses_spawn_musuh_tertunda")
	var jauh = dunia.get("_musuh").get("101", null)
	_semak(jauh != null and is_instance_valid(jauh)
			and not jauh.is_in_group(JenisMob.KUMPULAN_MENGEJAR),
		"MP11: login dengan mob jauh (KEJAR) tidak masukkan mob cermin ke MobMengejar")
	await _tunggu(160)
	_semak(not muzik.playing,
		"MP12: muzik lawan kekal senyap semasa login bila tiada mob dekat mengejar")

	# 2) Snapshot seterusnya: mob dekat yang mengejar pemain tempatan.
	dunia.call("_on_musuh_update", {
		"type": "musuh", "seq": 2,
		"musuh": [buat_item.call(101, 1400.0, 0.0), buat_item.call(102, 90.0, 0.0)],
	})
	dunia.call("_proses_spawn_musuh_tertunda")
	var dekat = dunia.get("_musuh").get("102", null)
	_semak(dekat != null and is_instance_valid(dekat)
			and dekat.is_in_group(JenisMob.KUMPULAN_MENGEJAR)
			and jauh != null and is_instance_valid(jauh)
			and not jauh.is_in_group(JenisMob.KUMPULAN_MENGEJAR),
		"MP13: mob dekat (KEJAR) masuk MobMengejar; mob jauh kekal di luar")
	await _tunggu(160)
	_semak(muzik.playing,
		"MP14: muzik lawan tercetus bila mob mengejar pemain tempatan dalam radius")

	# 3) Mob jauh bergerak menghampiri pemain tanpa perubahan keadaan server:
	# semakan jarak berkala mesti memasukkannya ke MobMengejar.
	jauh.global_position = Vector2(90.0, 0.0)
	dunia.call("_segarkan_musik_musuh")
	_semak(jauh.is_in_group(JenisMob.KUMPULAN_MENGEJAR),
		"MP15: mob yang menghampiri pemain masuk MobMengejar selepas semakan jarak")

	# 4) Putus sambungan / bersihkan entiti server: kumpulan kosong; muzik lawan
	# fade keluar dan ambient fade masuk sepanjang 1.5 saat.
	dunia.call("_bersihkan_entiti_server_klien")
	await _tunggu(80)
	_semak(get_tree().get_nodes_in_group(JenisMob.KUMPULAN_MENGEJAR).is_empty()
			and muzik.playing and amb.playing
			and muzik.volume_db < isipadu_lawan - 0.1 and muzik.volume_db > -39.5
			and amb.volume_db > -39.5 and amb.volume_db < isipadu_ambien - 0.1,
		"MP16: putus/bersihkan entiti kosongkan MobMengejar dan mula fade 1.5 saat")
	var siap_putus: bool = await _tunggu_syarat(1600, func(): return not muzik.playing)
	await _tunggu(60)
	_semak(siap_putus and not muzik.playing
			and absf(amb.volume_db - isipadu_ambien) < 0.1,
		"MP16b: selepas fade 1.5 saat muzik berhenti dan ambien pulih (%.2f dB)" % amb.volume_db)

	# 5) Logout (dunia MP dibuang): mob dekat cetuskan muzik, kemudian exit tree
	# kosongkan kumpulan dan mula fade yang sama 1.5 saat.
	dunia.call("_on_musuh_update", {
		"type": "musuh", "seq": 3,
		"musuh": [buat_item.call(103, 80.0, 0.0)],
	})
	dunia.call("_proses_spawn_musuh_tertunda")
	await _tunggu(160)
	_semak(muzik.playing
			and not get_tree().get_nodes_in_group(JenisMob.KUMPULAN_MENGEJAR).is_empty(),
		"MP17: mob dekat cetuskan muzik semula selepas sesi dibersihkan")
	dunia.queue_free()
	await _tunggu(160)
	_semak(get_tree().get_nodes_in_group(JenisMob.KUMPULAN_MENGEJAR).is_empty()
			and muzik.playing and amb.playing
			and muzik.volume_db < isipadu_lawan - 0.1 and muzik.volume_db > -39.5
			and amb.volume_db > -39.5 and amb.volume_db < isipadu_ambien - 0.1,
		"MP18: logout/exit tree kosongkan MobMengejar dan mula fade 1.5 saat")
	var siap_logout: bool = await _tunggu_syarat(1600, func(): return not muzik.playing)
	await _tunggu(60)
	_semak(siap_logout and not muzik.playing
			and absf(amb.volume_db - isipadu_ambien) < 0.1,
		"MP18b: selepas fade 1.5 saat muzik berhenti dan ambien pulih (%.2f dB)" % amb.volume_db)


func _selesai() -> void:
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
