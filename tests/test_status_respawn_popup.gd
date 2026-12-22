extends Node2D

## Ujian regresi: respawn penuhkan Hunger/Thirsty 100 (SP dan MP), popup
## visual "HP -1 due to hunger/thirsty" dan HP ditolak ikut timer asal.
## SP: default
## MP: --mod=mp --url=ws://127.0.0.1:8899 (fixture /tmp/status_mp, layout@shootingstar.test)

const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")

var MODE := "sp"
var URL := "ws://127.0.0.1:8899"
var EMAIL := "layout@shootingstar.test"
var lulus: bool = true
var _init := false
var _t_init := 0
var _vital_terakhir: Dictionary = {}
var _hp_turun := false
var _level: Node = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mod="):
			MODE = arg.trim_prefix("--mod=")
		elif arg.begins_with("--url="):
			URL = arg.trim_prefix("--url=")
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _on_init(data) -> void:
	if typeof(data) == TYPE_DICTIONARY and typeof(data.get("vital", null)) == TYPE_DICTIONARY:
		_vital_terakhir = data["vital"].duplicate(true)
		_t_init = Time.get_ticks_msec()
		_init = true

func _on_vital(v) -> void:
	if typeof(v) != TYPE_DICTIONARY:
		return
	_vital_terakhir = v.duplicate(true)
	if int(v.get("hp", 5)) < 5:
		_hp_turun = true

func _pemain_lokal() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if is_instance_valid(p) and p is Node2D and bool(p.get_meta("local", false)):
			return p as Node2D
	return null

func _popup_dengan_teks(teks: String) -> Control:
	for nod in get_tree().get_nodes_in_group(LapisanPanelUI.GRUP_POPUP):
		if not is_instance_valid(nod) or not (nod is CanvasItem):
			continue
		for anak in nod.get_children():
			if anak is Label and (anak as Label).text == teks:
				return nod as Control
	return null

func _popup_status_dikira() -> int:
	var bil := 0
	for nod in get_tree().get_nodes_in_group(LapisanPanelUI.GRUP_POPUP):
		if not is_instance_valid(nod) or not (nod is Control):
			continue
		for anak in nod.get_children():
			if anak is Label and str((anak as Label).text).begins_with("HP -1 due to "):
				bil += 1
				break
	return bil

func _tunggu_popup(teks: String, ms: int) -> Control:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		var p := _popup_dengan_teks(teks)
		if p != null:
			return p
		await get_tree().process_frame
	return _popup_dengan_teks(teks)

func _semak_popup_dinamik(popup: Control, teks: String, pemain: Node2D, awalan: String) -> void:
	_semak(popup != null, "%s1: popup '%s' muncul" % [awalan, teks])
	if popup == null:
		return
	var label: Label = null
	for anak in popup.get_children():
		if anak is Label and (anak as Label).text == teks:
			label = anak as Label
			break
	_semak(label != null and label.get_theme_font_size("font_size") == 7,
		"%s2: teks popup betul dan gaya fon sama (7px)" % awalan)
	var warna_merah: Color = Color(1.0, 0.42, 0.36, 1.0)
	_semak(label != null and label.get_theme_color("font_color").is_equal_approx(warna_merah),
		"%s2b: teks popup warna merah (Overweight)" % awalan)
	_semak(str(popup.get_parent().name) == "CanvasLayer",
		"%s3: popup dalam CanvasLayer (kelas paparan sedia ada)" % awalan)
	var vp: Viewport = pemain.get_viewport()
	var jangka := vp.get_canvas_transform() * pemain.global_position
	var pos0 := popup.global_position
	_semak(pos0.distance_to(Vector2.ZERO) > 20.0,
		"%s4: popup tidak melekat di bucu (pos %s)" % [awalan, str(pos0)])
	_semak(absf(pos0.x - (jangka.x - popup.size.x * 0.5)) <= 3.0,
		"%s5: popup ikut posisi dunia pemain (x %.1f vs %.1f)" % [awalan, pos0.x, jangka.x - popup.size.x * 0.5])
	await _tunggu(180)
	var pos1 := popup.global_position
	_semak(pos1.y < pos0.y - 0.5,
		"%s6: popup naik (%.1f -> %.1f)" % [awalan, pos0.y, pos1.y])
	await _tunggu(1000)
	var hilang: bool = not is_instance_valid(popup)
	_semak(hilang and _popup_dengan_teks(teks) == null,
		"%s7: popup hilang sendiri selepas hayat tamat" % awalan)

func _semak_timer_popup(pemain: Node2D, status, hc, awalan: String, t_mula: int) -> void:
	await _tunggu(500)
	_semak(_popup_dengan_teks("HP -1 due to thirsty") == null
		and _popup_dengan_teks("HP -1 due to hunger") == null,
		"%s0: tiada popup serta-merta sebelum timer" % awalan)
	var p_t := await _tunggu_popup("HP -1 due to thirsty", 17000)
	var dt_t := Time.get_ticks_msec() - t_mula
	_semak(p_t != null and dt_t >= 8000 and dt_t <= 17000,
		"%sT: popup thirsty ikut timer ~12s (%.1fs)" % [awalan, float(dt_t) / 1000.0])
	_semak(_popup_status_dikira() <= 1, "%sT2: satu popup setiap tick (tiada longgokan)" % awalan)
	await _semak_popup_dinamik(p_t, "HP -1 due to thirsty", pemain, awalan + "T")
	var p_h := await _tunggu_popup("HP -1 due to hunger", 14000)
	var dt_h := Time.get_ticks_msec() - t_mula
	_semak(p_h != null and dt_h >= 16000 and dt_h <= 26000,
		"%sH: popup hunger ikut timer ~20s (%.1fs)" % [awalan, float(dt_h) / 1000.0])
	_semak(_popup_status_dikira() <= 1, "%sH2: satu popup setiap tick (tiada longgokan)" % awalan)
	await _semak_popup_dinamik(p_h, "HP -1 due to hunger", pemain, awalan + "H")
	_semak(int(hc.get("hp")) == 3 and not bool(hc.get("is_dead")),
		"%sHP: HP turun ke 3 (2 dahaga + 1 lapar) dan pemain hidup selepas popup" % awalan)
	_semak(float(status.get("hunger")) <= 0.001 and float(status.get("thirsty")) <= 0.001,
		"%sN: hunger dan thirsty kekal 0" % awalan)

func _uji_sp() -> void:
	_semak(StatusPemainRef.DAMAGE_BILA_KOSONG == true, "SP0: flag DAMAGE_BILA_KOSONG dihidupkan")
	var paksa: Dictionary = StatusPemainRef.langkah(0.0, 0.0, 0.0, 0.0, 31.0)
	_semak(int(paksa["kerosakan"]) == 3 and int(paksa.get("tik_lapar", 0)) == 1
		and int(paksa.get("tik_dahaga", 0)) == 2,
		"SP0b: interval timer 20s/12s dikira, damage 3")
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	var cl := CanvasLayer.new()
	cl.name = "CanvasLayer"
	add_child(cl)
	var pemain: Node2D = load("res://scene/astro/astro2.tscn").instantiate()
	add_child(pemain)
	await _tunggu(150)
	var status = pemain.get_node_or_null("StatusPemain")
	var hc = pemain.get_node_or_null("HealthComponent")
	var rc = pemain.get_node_or_null("RespawnComponent")
	_semak(status != null and hc != null and rc != null, "SP1: komponen wujud")
	if status == null or hc == null or rc == null:
		return
	status.set("rangkaian", false)
	hc.set("hp", 5)
	hc.set("is_dead", false)
	status.set("hunger", 0.0)
	status.set("thirsty", 0.0)
	status.set("_baki_lapar", 0.0)
	status.set("_baki_dahaga", 0.0)
	var t_mula := Time.get_ticks_msec()
	await _semak_timer_popup(pemain, status, hc, "SP", t_mula)
	# Respawn: hunger/thirsty mesti penuh balik 100/100 dan HP penuh.
	hc.set("hp", 0)
	hc.set("is_dead", true)
	status.set("hunger", 0.0)
	status.set("thirsty", 0.0)
	rc.set("fade_out_duration", 0.05)
	rc.set("fade_in_duration", 0.05)
	rc.set("_cached_health_component", hc)
	rc.set("_cached_target_sprite", null)
	rc.call("_on_respawn_pressed")
	_semak(is_equal_approx(float(status.get("hunger")), 100.0)
		and is_equal_approx(float(status.get("thirsty")), 100.0)
		and float(status.get("_baki_lapar")) == 0.0 and float(status.get("_baki_dahaga")) == 0.0,
		"SPR1: respawn set Hunger/Thirsty 100/100 serta timer 0")
	await _tunggu(450)
	_semak(int(hc.get("hp")) == int(hc.get("max_hp")) and not bool(hc.get("is_dead")),
		"SPR2: HP penuh selepas respawn (%s/%s)" % [str(hc.get("hp")), str(hc.get("max_hp"))])
	_semak(float(status.get("hunger")) >= 99.8 and float(status.get("thirsty")) >= 99.8,
		"SPR3: Hunger/Thirsty kekal ~100 selepas respawn (%.2f/%.2f)" % [
			float(status.get("hunger")), float(status.get("thirsty"))])
	_semak(pemain.global_position.distance_to(rc.get("respawn_position")) <= 1.0,
		"SPR4: pemain di titik respawn")

func _uji_mp() -> void:
	_semak(StatusPemainRef.DAMAGE_BILA_KOSONG == true, "MP0: flag DAMAGE_BILA_KOSONG dihidupkan")
	NetworkManager.vital_update.connect(_on_vital)
	NetworkManager.init_received.connect(_on_init)
	NetworkManager.connect_server(URL, EMAIL, "StatusPopupTest")
	var akhir := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < akhir and not _init:
		await get_tree().process_frame
	_semak(_init and int(_vital_terakhir.get("hp", -1)) == 5
		and float(_vital_terakhir.get("hunger", -1.0)) <= 0.001
		and float(_vital_terakhir.get("thirsty", -1.0)) <= 0.001,
		"MP1: init vital hp=5 hunger=0 thirsty=0")
	if not _init:
		return
	get_window().size = Vector2i(280, 480)
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	_level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(_level)
	await _tunggu(1300)
	var pemain := _pemain_lokal()
	var mw = _level.get_node_or_null("MultiplayerWorld")
	_semak(pemain != null and mw != null, "MP2: pemain lokal dan MultiplayerWorld wujud")
	if pemain == null or mw == null:
		NetworkManager.putuskan()
		return
	var status = pemain.get_node_or_null("StatusPemain")
	var hc = pemain.get_node_or_null("HealthComponent")
	var rc = pemain.get_node_or_null("RespawnComponent")
	_semak(status != null and hc != null and rc != null, "MP3: komponen pemain wujud")
	if status == null or hc == null or rc == null:
		NetworkManager.putuskan()
		return
	# Kesan untuk id lain tidak boleh papar popup pada skrin pemain ini.
	mw.call("_on_kesan_update", {"kesan": "status_popup", "id": "999999",
		"teks": "HP -1 due to hunger"})
	await _tunggu(100)
	_semak(_popup_dengan_teks("HP -1 due to hunger") == null,
		"MP4: popup id pemain lain diabaikan")
	var t_mula := _t_init
	await _semak_timer_popup(pemain, status, hc, "MP", t_mula)
	_semak(_hp_turun and int(_vital_terakhir.get("hp", -1)) == 3,
		"MPHP: server dan klien turun ke HP 3 ikut timer sedia ada")
	# Respawn MP: klien minta, server sahkan 100/100, klien papar nilai rasmi.
	rc.set("fade_out_duration", 0.05)
	rc.set("fade_in_duration", 0.05)
	rc.set("_cached_health_component", hc)
	rc.set("_cached_target_sprite", null)
	rc.call("_on_respawn_pressed")
	_semak(is_equal_approx(float(status.get("hunger")), 100.0)
		and is_equal_approx(float(status.get("thirsty")), 100.0),
		"MPR1: klien set Hunger/Thirsty 100/100 semasa respawn")
	var akhir_respawn := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < akhir_respawn:
		var v: Dictionary = NetworkManager.vital_tersimpan
		if (int(v.get("hp", 0)) == int(v.get("max_hp", 1))
				and float(v.get("hunger", 0.0)) >= 99.5
				and float(v.get("thirsty", 0.0)) >= 99.5):
			break
		await get_tree().process_frame
	var v_akhir: Dictionary = NetworkManager.vital_tersimpan
	_semak(int(v_akhir.get("hp", 0)) == int(v_akhir.get("max_hp", 1))
		and float(v_akhir.get("hunger", 0.0)) >= 99.5
		and float(v_akhir.get("thirsty", 0.0)) >= 99.5,
		"MPR2: server sahkan HP penuh dan Hunger/Thirsty ~100 (hp=%s h=%s t=%s)" % [
			str(v_akhir.get("hp")), str(v_akhir.get("hunger")), str(v_akhir.get("thirsty"))])
	await _tunggu(250)
	_semak(int(hc.get("hp")) == int(hc.get("max_hp"))
		and float(status.get("hunger")) >= 99.5 and float(status.get("thirsty")) >= 99.5,
		"MPR3: klien papar HP penuh dan Hunger/Thirsty ~100 selepas respawn (hp=%s h=%.2f t=%.2f)" % [
			str(hc.get("hp")), float(status.get("hunger")), float(status.get("thirsty"))])
	NetworkManager.putuskan()
	await _tunggu(150)

func _jalan() -> void:
	if MODE == "mp":
		await _uji_mp()
	else:
		await _uji_sp()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
