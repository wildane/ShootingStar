extends Node2D

## Ujian headless bunyi jetpack terbang (SP: default, MP: -- --mod=mp).
## - Fail WAV bunyi_jetpack_fly.wav ada dalam audio/ dan tidak diubah (saiz
##   asal), stereo 44.1 kHz, 2.00 saat, RMS -26.4 dB.
## - Gelung penuh LOOP_FORWARD tanpa jeda; aras efektif -26.4 dB (had atas
##   julat ambient + 6 dB).
## - Aliran import QOA (tiada fail sumber dalam PCK eksport) tetap merekod
##   RMS -26.4 dB supaya volume_db tidak jatuh ke -26.4 dB.
## - Terbang sebenar: joystick sentuh -> fizik AstroAngkasaState menyalakan
##   JetThruster -> bunyi main (bukan set_jet_aktif terus).
## - Bunyi hanya main bila pemain tempatan di AngkasaState, jetpack aktif
##   (JetThruster menyala), dan slot backpack ada jetpack.
## - Berhenti bila berhenti fly, masuk base, jetpack ditanggal, mati, atau
##   keluar permainan. Stream tidak ditetapkan semula setiap frame.
## - Pemain jauh (local=false) dan mod server tidak main bunyi ini.
## - SP dan klien MP kongsi logik yang sama.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const SAIZ_FAIL: int = 352844
const JANGKA_DETIK: float = 2.0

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


func _semak_fail_dan_stream() -> void:
	var laluan: String = "res://audio/bunyi_jetpack_fly.wav"
	var wujud: bool = FileAccess.file_exists(laluan)
	var saiz: int = -1
	if wujud:
		var f := FileAccess.open(laluan, FileAccess.READ)
		if f != null:
			saiz = f.get_length()
	_semak(wujud and saiz == SAIZ_FAIL,
		"F1: bunyi_jetpack_fly.wav ada dan tidak diubah (%d bait)" % saiz)
	var ag: Dictionary = Sfx.get("_aliran_gelung") as Dictionary
	_semak(ag.has("jetpack_fly"), "F2: bunyi jetpack_fly didaftar dalam Sfx")
	var w := ag.get("jetpack_fly") as AudioStreamWAV
	_semak(w != null, "F3: gelung jetpack ialah AudioStreamWAV")
	if w != null:
		var saluran: int = 2 if w.stereo else 1
		var bingkai: int = w.data.size() / (2 * saluran)
		_semak(w.loop_mode == AudioStreamWAV.LOOP_FORWARD and w.loop_begin == 0
				and w.loop_end == bingkai and bingkai > 0,
			"F4: gelung jetpack ialah loop penuh WAV tanpa jeda (%d bingkai)" % bingkai)
		_semak(w.stereo and w.mix_rate == 44100 and absf(w.get_length() - JANGKA_DETIK) < 0.02,
			"F5: WAV stereo 44.1 kHz, 2.00 saat (%.3f s)" % w.get_length())
		var rms_w: float = float(Sfx.call("rms_sumber_db", "jetpack_fly"))
		_semak(absf(rms_w + 26.4) < 0.1, "F6: RMS sumber %.2f dB (~-26.4 dB)" % rms_w)
	# Eksport: fail WAV sumber tiada dalam PCK, Sfx guna aliran import (QOA,
	# bukan PCM 16-bit). RMS mesti tetap direkod; jika tidak,
	# volume_db = ARAS - 0 = -26.4 dB dan bunyi jadi senyap (~-53 dB).
	var imp := AudioStreamWAV.new()
	imp.format = AudioStreamWAV.FORMAT_QOA
	imp.mix_rate = 44100
	imp.stereo = true
	imp.data = (ag.get("jetpack_fly") as AudioStreamWAV).data.slice(0, 16) if ag.has("jetpack_fly") else PackedByteArray([0, 0])
	Sfx.call("_rekod_rms", "jetpack_fly", imp)
	var rms_imp: float = float(Sfx.call("rms_sumber_db", "jetpack_fly"))
	_semak(absf(rms_imp + 26.4) < 0.05,
		"F7: RMS sumber aliran import QOA %.2f dB (~-26.4 dB)" % rms_imp)
	# Pulihkan RMS daripada aliran gelung sebenar (PCM 16-bit).
	if ag.has("jetpack_fly"):
		Sfx.call("_rekod_rms", "jetpack_fly", ag["jetpack_fly"])
	var rms_pulih: float = float(Sfx.call("rms_sumber_db", "jetpack_fly"))
	_semak(absf(rms_pulih + 26.4) < 0.1, "F8: RMS sumber gelung dipulihkan %.2f dB" % rms_pulih)


func _semak_aras_dan_loop() -> void:
	Sfx.henti_jetpack_fly()
	Sfx.mula_jetpack_fly(null)
	await _tunggu(20)
	var p := Sfx.get("_pemain_jetpack_fly") as AudioStreamPlayer
	var eff: float = float(Sfx.call("rms_sumber_db", "jetpack_fly")) + (p.volume_db if p != null else 0.0)
	_semak(Sfx.jetpack_fly_aktif() and p != null and absf(eff + 26.4) < 0.02 and eff <= -26.39,
		"L1: loop jetpack aktif, efektif %.2f dB (sasaran -26.4, tidak lebih kuat)" % eff)
	if p != null:
		var stream_awal: AudioStream = p.stream
		var pos_awal: float = p.get_playback_position()
		await _tunggu(150)
		_semak(p.playing and p.stream == stream_awal and p.get_playback_position() > pos_awal
				and is_equal_approx(p.pitch_scale, 1.0),
			"L2: stream tidak ditetapkan semula setiap frame; posisi gelung maju")
	Sfx.henti_jetpack_fly()
	_semak(not Sfx.jetpack_fly_aktif(), "L3: henti_jetpack_fly memberhentikan gelung")


func _semak_mod_server() -> void:
	var asal := bool(NetworkManager.mod_server)
	NetworkManager.mod_server = true
	Sfx.henti_jetpack_fly()
	Sfx.mula_jetpack_fly(null)
	await _tunggu(40)
	_semak(not Sfx.jetpack_fly_aktif(), "S1: mod server tidak memainkan bunyi jetpack")
	NetworkManager.mod_server = asal
	Sfx.henti_jetpack_fly()
	await _tunggu(20)


func _uji_pemain() -> void:
	# Pemain jauh (local=false) tidak main bunyi walaupun di angkasa berjetpack.
	var jauh: Node2D = ASTRO_SCENE.instantiate()
	jauh.set_meta("local", false)
	add_child(jauh)
	await _tunggu(100)
	_semak(jauh.get_node_or_null("JetpackSoundComponent") == null,
		"J0: pemain jauh tiada komponen bunyi jetpack")
	var sm_jauh = jauh.get_node("StateMachine")
	sm_jauh.set_physics_process(false)
	sm_jauh.call("tukar_state", sm_jauh.get_node("AngkasaState"))
	EquipAuroraRef.set_slot_items(jauh, {"backpack": "item_0042"})
	(sm_jauh.get_node("AngkasaState") as Node).call("set_jet_aktif", true)
	await _tunggu(60)
	_semak(not Sfx.jetpack_fly_aktif(), "J1: pemain jauh tidak main bunyi jetpack")
	jauh.queue_free()
	await _tunggu(40)

	var astro: Node2D = ASTRO_SCENE.instantiate()
	add_child(astro)
	await _tunggu(100)
	_semak(astro.get_node_or_null("JetpackSoundComponent") != null,
		"J2: pemain tempatan ada komponen bunyi jetpack")
	var sm = astro.get_node("StateMachine")
	sm.set_physics_process(false)
	sm.call("tukar_state", sm.get_node("AngkasaState"))
	var state_angkasa = sm.get_node("AngkasaState")
	var jet := astro.get_node_or_null("SpriteAngkasa/JetThruster") as CPUParticles2D
	_semak(jet != null, "J3: JetThruster wujud")
	await _tunggu(40)

	# Di angkasa, jet menyala tetapi tiada backpack: tiada bunyi.
	state_angkasa.call("set_jet_aktif", true)
	await _tunggu(60)
	_semak(not Sfx.jetpack_fly_aktif(), "J4: jet menyala tanpa backpack tiada bunyi")
	# Di angkasa, backpack ada tetapi tidak terbang: tiada bunyi.
	state_angkasa.call("set_jet_aktif", false)
	EquipAuroraRef.set_slot_items(astro, {"backpack": "item_0042"})
	await _tunggu(60)
	_semak(not Sfx.jetpack_fly_aktif(), "J5: backpack ada tetapi tidak terbang tiada bunyi")
	# Terbang: gelung mula.
	state_angkasa.call("set_jet_aktif", true)
	await _tunggu(60)
	var p := Sfx.get("_pemain_jetpack_fly") as AudioStreamPlayer
	var ag: Dictionary = Sfx.get("_aliran_gelung") as Dictionary
	var eff: float = float(Sfx.call("rms_sumber_db", "jetpack_fly")) + (p.volume_db if p != null else 0.0)
	_semak(Sfx.jetpack_fly_aktif() and p != null and p.stream == ag.get("jetpack_fly")
			and absf(eff + 26.4) < 0.02,
		"J6: terbang dengan backpack main loop jetpack pada -26.4 dB")
	if p != null:
		var stream_awal: AudioStream = p.stream
		var pos_awal: float = p.get_playback_position()
		await _tunggu(150)
		_semak(p.playing and p.stream == stream_awal and p.get_playback_position() > pos_awal,
			"J7: stream tidak ditetapkan semula setiap frame semasa terbang")
	# Berhenti terbang.
	state_angkasa.call("set_jet_aktif", false)
	await _tunggu(60)
	_semak(not Sfx.jetpack_fly_aktif(), "J8: bunyi berhenti bila berhenti terbang")
	# Terbang semula, kemudian jetpack ditanggal.
	state_angkasa.call("set_jet_aktif", true)
	await _tunggu(60)
	_semak(Sfx.jetpack_fly_aktif(), "J9: bunyi mula semula bila terbang lagi")
	EquipAuroraRef.set_slot_items(astro, {})
	await _tunggu(60)
	_semak(not Sfx.jetpack_fly_aktif(), "J10: bunyi berhenti bila jetpack ditanggal")
	# Masuk base: tiada bunyi walaupun jet dipaksa menyala.
	EquipAuroraRef.set_slot_items(astro, {"backpack": "item_0042"})
	state_angkasa.call("set_jet_aktif", true)
	await _tunggu(60)
	_semak(Sfx.jetpack_fly_aktif(), "J11: bunyi aktif sebelum masuk base")
	sm.call("tukar_state", sm.get_node("BaseState"))
	if jet != null:
		jet.emitting = true
	await _tunggu(60)
	_semak(not Sfx.jetpack_fly_aktif(), "J12: dalam base tiada bunyi jetpack")
	# Kembali ke angkasa dan terbang: bunyi aktif; mati: berhenti.
	if jet != null:
		jet.emitting = false
	sm.call("tukar_state", sm.get_node("AngkasaState"))
	await _tunggu(40)
	state_angkasa.call("set_jet_aktif", true)
	await _tunggu(60)
	_semak(Sfx.jetpack_fly_aktif(), "J13: bunyi aktif semula di angkasa")
	var hc = astro.get_node_or_null("HealthComponent")
	if hc != null:
		hc.set("is_dead", true)
	await _tunggu(60)
	_semak(not Sfx.jetpack_fly_aktif(), "J14: bunyi berhenti bila pemain mati")
	if hc != null:
		hc.set("is_dead", false)
	await _tunggu(60)
	_semak(Sfx.jetpack_fly_aktif(), "J15: bunyi kembali bila hidup dan terbang")
	# Keluar permainan: pemain dibuang, bunyi berhenti.
	astro.queue_free()
	await _tunggu(80)
	_semak(not Sfx.jetpack_fly_aktif(), "J16: bunyi berhenti bila keluar permainan")


func _uji_terbang_sebenar() -> void:
	# Aliran sebenar: pemain dalam AngkasaState, tekan gerak guna joystick
	# sentuh, lalu fizik AstroAngkasaState sendiri menyalakan JetThruster.
	# Ujian tidak memanggil set_jet_aktif secara terus.
	var astro: Node2D = ASTRO_SCENE.instantiate()
	astro.set_meta("local", true)
	add_child(astro)
	await _tunggu(100)
	var sm = astro.get_node("StateMachine")
	sm.call("tukar_state", sm.get_node("AngkasaState"))
	EquipAuroraRef.set_item(astro, "backpack", "item_0042")
	await _tunggu(60)
	_semak(EquipAuroraRef.item_slot(astro, "backpack") == "item_0042",
		"R1: slot backpack ada Aurora Backpack (item_0042)")
	var jet := astro.get_node_or_null("SpriteAngkasa/JetThruster") as CPUParticles2D
	var angkasa := astro.get_node_or_null("SpriteAngkasa")
	_semak(jet != null and not jet.emitting and not Sfx.jetpack_fly_aktif(),
		"R2: dalam angkasa tanpa gerak jet padam dan tiada bunyi")
	var state_angkasa = sm.get("state_sekarang")
	var tekan := InputEventScreenTouch.new()
	tekan.index = 0
	tekan.pressed = true
	tekan.position = Vector2(200, 200)
	state_angkasa.call("kendalikan_input", tekan)
	var seret := InputEventScreenDrag.new()
	seret.index = 0
	seret.position = Vector2(260, 200)
	state_angkasa.call("kendalikan_input", seret)
	await _tunggu(300)
	var semasa = sm.get("state_sekarang")
	_semak(semasa != null and str(semasa.name).to_lower().contains("angkasa"),
		"R3: pemain kekal dalam AngkasaState semasa terbang")
	_semak(jet != null and jet.emitting, "R4: JetThruster emitting bila tekan gerak")
	_semak(Sfx.jetpack_fly_aktif(), "R5: bunyi jetpack main semasa terbang sebenar")
	if angkasa != null and jet != null:
		var gerak = angkasa.get("_gerak_aktif")
		_semak(gerak != null and bool(gerak) == jet.emitting,
			"R6: _gerak_aktif SpriteAngkasa segerak dengan JetThruster (%s/%s)" % [str(gerak), str(jet.emitting)])
	var p := Sfx.get("_pemain_jetpack_fly") as AudioStreamPlayer
	var eff: float = float(Sfx.call("rms_sumber_db", "jetpack_fly")) + (p.volume_db if p != null else 0.0)
	_semak(p != null and absf(eff + 26.4) < 0.02,
		"R7: aras efektif terbang sebenar %.2f dB (sasaran -26.4)" % eff)
	var lepas := InputEventScreenTouch.new()
	lepas.index = 0
	lepas.pressed = false
	lepas.position = Vector2(260, 200)
	state_angkasa.call("kendalikan_input", lepas)
	await _tunggu(250)
	_semak(jet != null and not jet.emitting and not Sfx.jetpack_fly_aktif(),
		"R8: lepas gerak -> JetThruster padam dan bunyi berhenti")
	astro.queue_free()
	await _tunggu(80)


func _jalan() -> void:
	await _tunggu(80)
	_semak_fail_dan_stream()
	await _semak_aras_dan_loop()
	await _semak_mod_server()
	await _uji_pemain()
	await _uji_terbang_sebenar()
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
