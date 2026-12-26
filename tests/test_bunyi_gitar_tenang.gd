extends Node2D

## Ujian headless ambient satu loop tetap (SP: default, MP: -- --mod=mp).
## Dahulu fail ini menguji lagu gitar rawak untuk pemain tenang. Kini sistem
## itu dibuang: ambient mesti sentiasa main satu fail loop tetap dan tiada
## pemain/jadual/pemasa rawak gitar, loceng atau piano.
## - G1-G4: fail loop tetap 234 s, aras -13 dB, loop penuh, tiada sistem rawak.
## - G5-G7: pemain bergerak, mati, menu/UI terbuka, craft dan serangan tidak
##   menukar trek atau menghentikan ambient.
## - G8: ambient -> lawan serta-merta (ambient kekal playing, volume rendah),
##   lawan -> ambient fade 1.5 s, aliran loop sama tanpa restart.
## - MP: logik audio yang sama digunakan kerana ambient tidak bergantung pada
##   keadaan pemain jauh atau sesi MP.

const FAIL_AMBIEN := "mix_loceng_gitar_loceng_piano_4min.mp3"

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


func _ambien() -> AudioStreamPlayer:
	return Sfx.get("_ambien") as AudioStreamPlayer


func _muzik() -> AudioStreamPlayer:
	return Sfx.get("_muzik_lawan") as AudioStreamPlayer


func _ada_properti(obj: Object, nama: String) -> bool:
	for p in obj.get_property_list():
		if str(p.get("name", "")) == nama:
			return true
	return false


func _semak_tetap_loop(amb: AudioStreamPlayer, stream_asal: AudioStream,
		isipadu_ambien: float, label: String) -> void:
	_semak(amb != null and amb.playing and amb.stream == stream_asal
			and absf(amb.volume_db - isipadu_ambien) < 0.1,
		"%s: ambient kekal playing, aliran loop sama, aras %.2f dB" % [
			label, amb.volume_db if amb != null else -999.0])


func _jalan() -> void:
	await _tunggu(80)
	_konstan = (Sfx.get_script() as GDScript).get_script_constant_map()
	var amb := _ambien()
	var muzik := _muzik()
	var isipadu_ambien: float = float(_konstan.get("ISIPADU_AMBIEN", 0.0))
	var isipadu_lawan: float = float(_konstan.get("ISIPADU_LAWAN", 0.0))
	_semak(amb != null and muzik != null, "G0: pemain ambient dan muzik lawan wujud")
	if amb == null or muzik == null:
		_selesai()
		return

	# --- G1-G4: fail tetap, loop dan ketiadaan sistem rawak lama ---
	_semak(str(_konstan.get("FAIL_AMBIEN", "")) == FAIL_AMBIEN
			and ResourceLoader.exists("res://audio/" + FAIL_AMBIEN),
		"G1: ambient guna fail tetap audio/" + FAIL_AMBIEN)
	var mp3 := amb.stream as AudioStreamMP3
	_semak(mp3 != null and mp3.loop and absf(mp3.loop_offset) < 0.001
			and absf(mp3.get_length() - 234.0) < 0.5,
		"G2: ambient MP3 loop penuh, panjang ~234 s (%.3f s)" % (
			mp3.get_length() if mp3 != null else 0.0))
	_semak(absf(isipadu_ambien + 13.0) < 0.001
			and absf(float(_konstan.get("MASA_FADE_LAWAN", 0.0)) - 1.5) < 0.001
			and absf(float(_konstan.get("MASA_FADE_AMBIEN", 0.0)) - 1.5) < 0.001
			and absf(float(_konstan.get("TEMPOH_LAWAN", 1.0))) < 0.001,
		"G3: aras ambient -13 dB dan peralihan lawan 1.5 s kekal")
	var tiada_rawak: bool = not _konstan.has("FAIL_GITAR") \
			and not _konstan.has("JEDA_GITAR_MIN") \
			and not _konstan.has("JEDA_GITAR_MAKS") \
			and not _konstan.has("ISIPADU_GITAR") \
			and not _konstan.has("MASA_FADE_GITAR") \
			and not _ada_properti(Sfx, "_muzik_gitar") \
			and not _ada_properti(Sfx, "_gitar_aktif") \
			and not _ada_properti(Sfx, "_masa_gitar_berikut") \
			and Sfx.get_node_or_null("MuzikGitar") == null
	_semak(tiada_rawak, "G4: tiada pemain, jadual atau pemasa gitar/loceng/piano rawak")
	var stream_asal: AudioStream = amb.stream
	_semak(amb.playing and absf(amb.volume_db + 13.0) < 0.01,
		"G4b: ambient main serta-merta pada -13 dB")

	var pemain := Node2D.new()
	pemain.name = "PemainUji"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	add_child(pemain)

	# --- G5-G7: keadaan pemain/UI/craft tidak ubah trek ambient ---
	pemain.global_position += Vector2(60.0, 0.0)
	await _tunggu(90)
	_semak_tetap_loop(amb, stream_asal, isipadu_ambien, "G5a: pemain bergerak")
	Sfx.mainkan_di("tembakan", pemain.global_position, -7.0)
	await _tunggu(90)
	_semak_tetap_loop(amb, stream_asal, isipadu_ambien, "G5b: pemain menembak")
	pemain.set_meta("lombong_aktif", true)
	pemain.set_meta("craft_aktif", true)
	await _tunggu(90)
	_semak_tetap_loop(amb, stream_asal, isipadu_ambien, "G6: melombong dan craft")
	pemain.remove_meta("lombong_aktif")
	pemain.remove_meta("craft_aktif")

	var panel := Control.new()
	panel.name = "PanelUji"
	panel.add_to_group("UI_Dunia")
	add_child(panel)
	panel.visible = true
	await _tunggu(90)
	_semak_tetap_loop(amb, stream_asal, isipadu_ambien, "G7: menu/UI dunia terbuka")
	panel.queue_free()
	await _tunggu(40)
	_semak_tetap_loop(amb, stream_asal, isipadu_ambien, "G7b: menu ditutup")

	# --- G8: peralihan lawan kekal, ambient tidak restart ---
	var mob := Node.new()
	mob.name = "MobUji"
	add_child(mob)
	JenisMob.set_mengejar(mob, true)
	await _tunggu(90)
	_semak(muzik.playing and absf(muzik.volume_db - isipadu_lawan) < 0.1
			and amb.playing and amb.stream == stream_asal and amb.volume_db <= -39.0,
		"G8a: ambient -> lawan serta-merta; ambient kekal playing tanpa restart (muzik %.2f, ambient %.2f)" % [
			muzik.volume_db, amb.volume_db])
	JenisMob.set_mengejar(mob, false)
	await _tunggu(80)
	_semak(muzik.playing and amb.playing and amb.stream == stream_asal
			and muzik.volume_db < isipadu_lawan - 0.1
			and amb.volume_db > -39.5 and amb.volume_db < isipadu_ambien - 0.1,
		"G8b: lawan hilang -> fade 1.5 s bermula, aliran ambient sama (muzik %.2f, ambient %.2f)" % [
			muzik.volume_db, amb.volume_db])
	var siap: bool = false
	var akhir := Time.get_ticks_msec() + 1600
	while Time.get_ticks_msec() < akhir:
		if not muzik.playing and absf(amb.volume_db - isipadu_ambien) < 0.1:
			siap = true
			break
		await get_tree().process_frame
	await _tunggu(60)
	_semak(siap and not muzik.playing and amb.playing and amb.stream == stream_asal
			and absf(amb.volume_db - isipadu_ambien) < 0.1,
		"G8c: selepas fade ambient pulih -13 dB dengan aliran loop yang sama")
	mob.queue_free()
	pemain.queue_free()
	await _tunggu(40)
	_selesai()


func _selesai() -> void:
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
