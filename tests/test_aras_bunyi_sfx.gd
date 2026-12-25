extends Node2D

## Ujian headless aras bunyi SFX (SP: default, MP: -- --mod=mp).
## - L1: semua SFX berdaftar kekal dalam julat RMS efektif ambient..ambient+6 dB
##   (-32.5..-26.5 dB) untuk pelbagai aras diminta.
## - L2: bunyi yang perlu diturunkan (bina_siap, menu, tembakan, dll.) benar-
##   benar lebih perlahan daripada aras lama; critter dan dengung lebah naik.
## - L3: WAV semut diturunkan gain semasa daftar, puncak < 0.5 (-6 dBFS).
## - L4: ambient dan muzik lawan kekal pada aras asal.
## - L5 (MP): kesan bunyi daripada server melalui MultiplayerWorld juga
##   diimbang ke julat yang sama.

const MW_SCRIPT := preload("res://scene/level_3/MultiplayerWorld.gd")
const SEMUT := ["semut_idle", "semut_serang", "semut_luka", "semut_mati"]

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


func _rms_efektif(nama: String, diminta: float) -> float:
	return float(Sfx.call("rms_berkesan_db", nama, diminta))


func _vol_terlaras(nama: String, diminta: float) -> float:
	return float(Sfx.call("isipadu_terlaras", nama, diminta))


func _jalan() -> void:
	await _tunggu(80)
	var konstan: Dictionary = (Sfx.get_script() as GDScript).get_script_constant_map()
	_semak(absf(float(konstan.get("ISIPADU_AMBIEN", 0.0)) + 13.0) < 0.001
			and absf(float(konstan.get("ISIPADU_LAWAN", 0.0)) + 19.7) < 0.001,
		"L4: ambient kekal -13 dB dan muzik lawan kekal -19.7 dB")
	var amb := Sfx.get("_ambien") as AudioStreamPlayer
	var muzik := Sfx.get("_muzik_lawan") as AudioStreamPlayer
	_semak(amb != null and muzik != null and absf(amb.volume_db + 13.0) < 0.01
			and absf(muzik.volume_db + 19.7) < 0.01,
		"L4b: pemain ambient/muzik lawan pada aras asal")

	var aliran: Dictionary = Sfx.get("_aliran")
	var nama_semua: Array = aliran.keys()
	nama_semua.sort()
	var gagal: Array = []
	for nama in nama_semua:
		for diminta in [-3.0, -6.0, -8.0, -12.0, -22.0]:
			var eff := _rms_efektif(str(nama), float(diminta))
			if eff < -32.5 or eff > -26.5:
				gagal.append("%s(%.1f)=%.2f" % [nama, diminta, eff])
	_semak(gagal.is_empty(),
		"L1: semua %d SFX dalam julat -32.5..-26.5 dB RMS efektif untuk aras -3..-22 [%s]" % [
			nama_semua.size(), ", ".join(gagal)])

	# Nilai lama (sebelum imbangan) dibandingkan dengan nilai baharu.
	var turun := {
		"bina_siap": [-6.0, -17.82], "baiki_siap": [-6.0, -18.22],
		"menu_inverter": [-7.0, -17.70], "rancang_gagal": [-5.0, -16.49],
		"klik": [-7.0, -22.86], "teleport": [-5.0, -18.09],
		"respawn": [-9.0, -20.97], "tembakan": [-7.0, -24.24],
		"pecah": [-3.0, -22.44], "roboh_siap": [-3.0, -26.01],
		"harvest_sekali": [-4.0, -21.22], "harvest_kapak_laju": [-4.0, -28.78],
		"mining_drill": [-5.0, -24.23], "dapat_item": [-4.0, -23.98],
		"lebah_amaran": [-11.0, -20.54], "lebah_sengat": [-8.0, -24.70],
		"ratu": [-7.0, -21.65], "lendir": [-10.0, -22.66],
		"kapal_board": [-6.0, -23.67], "railgun_on": [-6.0, -20.07],
	}
	var salah_turun: Array = []
	for nama in turun.keys():
		var diminta: float = float(turun[nama][0])
		var lama: float = float(turun[nama][1])
		var baru := _rms_efektif(str(nama), diminta)
		if not (baru < lama):
			salah_turun.append("%s lama %.2f baru %.2f" % [nama, lama, baru])
	_semak(salah_turun.is_empty(),
		"L2a: bunyi yang diminta turun kini lebih perlahan [%s]" % ", ".join(salah_turun))

	var naik := {
		"kumbang": -22.0, "capung": -22.0, "ngengat": -22.0,
		"lebah": -18.0, "lebah_nila": -18.0, "lebah_magma": -18.0,
	}
	var salah_naik: Array = []
	for nama in naik.keys():
		var diminta: float = float(naik[nama])
		var rms_sumber := float(Sfx.call("rms_sumber_db", str(nama)))
		var lama := rms_sumber + diminta
		var baru := _rms_efektif(str(nama), diminta)
		if not (baru > lama):
			salah_naik.append("%s lama %.2f baru %.2f" % [nama, lama, baru])
	_semak(salah_naik.is_empty(),
		"L2b: critter biome dan dengung lebah kini lebih kuat [%s]" % ", ".join(salah_naik))

	# Main sebenar: semak volume_db pemain yang digunakan untuk bunyi kuat.
	Sfx.mainkan("bina_siap", -3.0)
	var pemain_bina = (Sfx.get("_pemain").get("bina_siap", []) as Array)[0]
	var eff_bina: float = float(Sfx.call("rms_sumber_db", "bina_siap")) + float(pemain_bina.volume_db)
	_semak(eff_bina >= -32.5 and eff_bina <= -26.5
			and float(pemain_bina.volume_db) < -3.0,
		"L2c: mainkan() guna volume_db terlaras (%.2f dB, RMS efektif %.2f dB)" % [
			pemain_bina.volume_db, eff_bina])

	# WAV semut: gain diturunkan semasa daftar (puncak jauh bawah 0 dB).
	var semut_ok := true
	var semut_maklumat: Array = []
	for nama in SEMUT:
		var w := aliran.get(nama) as AudioStreamWAV
		if w == null or w.format != AudioStreamWAV.FORMAT_16_BITS:
			semut_ok = false
			continue
		var d: PackedByteArray = w.data
		var n: int = d.size() / 2
		var puncak: float = 0.0
		for i in n:
			puncak = maxf(puncak, absf(float(d.decode_s16(i * 2)) / 32768.0))
		if puncak >= 0.5:
			semut_ok = false
		semut_maklumat.append("%s puncak %.2f dB, RMS %.2f dB" % [
			nama, 20.0 * log(maxf(puncak, 0.000001)) / log(10.0),
			float(Sfx.call("rms_sumber_db", str(nama)))])
	_semak(semut_ok, "L3: WAV semut PCM 16-bit bergain < 0.5 puncak [%s]" % "; ".join(semut_maklumat))
	for nama in SEMUT:
		_semak(_rms_efektif(str(nama), -8.0) >= -32.5 and _rms_efektif(str(nama), -8.0) <= -26.5,
			"L3b: %s kekal dalam julat selepas gain pendaftaran (RMS efektif %.2f dB)" % [
				nama, _rms_efektif(str(nama), -8.0)])

	if mp_mode:
		var dunia = MW_SCRIPT.new()
		dunia.name = "DuniaArasUji"
		add_child(dunia)
		dunia.set_physics_process(false)
		dunia.set_process(false)
		# Vol dari server (mentah -6) melalui laluan kesan bunyi MP.
		dunia.call("_main_kesan_bunyi", {
			"nama": "bina_siap", "vol": -6.0, "pic": 1.0,
			"x": 0.0, "y": 0.0, "pos": false,
		})
		var senarai: Array = Sfx.get("_pemain").get("bina_siap", [])
		var idx_mp := 1 % senarai.size()
		var pem_mp = senarai[idx_mp]
		var eff_mp: float = float(Sfx.call("rms_sumber_db", "bina_siap")) + float(pem_mp.volume_db)
		_semak(eff_mp >= -32.5 and eff_mp <= -26.5,
			"L5: kesan bunyi MP daripada server diimbang ke julat (volume %.2f dB, RMS efektif %.2f dB)" % [
				pem_mp.volume_db, eff_mp])
		# Vol lain daripada server (mentah -8) juga diimbang, bukan gandaan.
		dunia.call("_main_kesan_bunyi", {
			"nama": "bina_siap", "vol": -8.0, "pic": 1.0,
			"x": 0.0, "y": 0.0, "pos": false,
		})
		var pem_mp2 = senarai[2 % senarai.size()]
		var eff_mp2: float = float(Sfx.call("rms_sumber_db", "bina_siap")) + float(pem_mp2.volume_db)
		_semak(eff_mp2 >= -32.5 and eff_mp2 <= -26.5,
			"L5b: kesan bunyi MP dengan vol -8 kekal dalam julat (RMS efektif %.2f dB)" % eff_mp2)
		dunia.queue_free()
		await _tunggu(60)

	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
