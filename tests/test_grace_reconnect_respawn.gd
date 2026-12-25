extends Node2D

## Ujian grace period reconnect MP + respawn SP/MP:
## SP: urutan fade gelap -> animasi platform (>0.8s) + bunyi respawn.
## MP --mod=mp_grace (server pembantu /tmp/grace_mp, tindakan buang,tiada,bunuh):
##   - putus #1: server despawn, sambung manual jadi pemain sama
##   - putus #2: grace biasa, posisi/inventori/HP/tenaga kekal selepas sambung manual
##   - putus #3: char mati semasa putus, beg di koordinat kematian, sambung manual
##     dapat state mati; kemudian respawn MP uji fade -> animasi + bunyi
## MP --mod=putus (klien putus semasa grace=30s):
##   - popup CONNECTION LOST serta-merta, tiada auto-reconnect; butang Back to Menu
##     kembali ke main_menu, kemudian pemain sambung manual semula.

const PlatformSpawnRef := preload("res://scene/level_3/PlatformSpawn.gd")
const FADE_IN_SP := 2.0
const EMAIL := "layout@shootingstar.test"

var MODE := "sp"
var URL := "ws://127.0.0.1:8899"
var SEDIA_FILE := ""
var DATA_SERVER := ""

var lulus: bool = true
var _init: bool = false
var _bil_init := 0
var _vital: Dictionary = {}
var _level: Node = null
var _terputus_mula := 0
var _terputus_signal := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mod="):
			MODE = arg.trim_prefix("--mod=")
		elif arg.begins_with("--url="):
			URL = arg.trim_prefix("--url=")
		elif arg.begins_with("--sedia-file="):
			SEDIA_FILE = arg.trim_prefix("--sedia-file=")
		elif arg.begins_with("--data-server="):
			DATA_SERVER = arg.trim_prefix("--data-server=")
	NetworkManager.init_received.connect(_on_init)
	NetworkManager.vital_update.connect(_on_vital)
	NetworkManager.terputus.connect(_on_terputus_signal)
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _tunggu_sehingga(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())

func _on_init(data) -> void:
	_init = true
	_bil_init += 1
	if typeof(data) == TYPE_DICTIONARY and typeof(data.get("vital", null)) == TYPE_DICTIONARY:
		_vital = data["vital"].duplicate(true)

func _on_vital(v) -> void:
	if typeof(v) == TYPE_DICTIONARY:
		_vital = v.duplicate(true)

func _on_terputus_signal() -> void:
	_terputus_signal = true
	if _terputus_mula == 0:
		_terputus_mula = Time.get_ticks_msec()

func _pemain_lokal() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if is_instance_valid(p) and p is Node2D and bool(p.get_meta("local", false)):
			return p as Node2D
	return null

func _semak_bunyi_respawn() -> Dictionary:
	var pemain_sfx = Sfx.get("_pemain")
	var aliran = Sfx.get("_aliran")
	var ada: bool = typeof(pemain_sfx) == TYPE_DICTIONARY and pemain_sfx.has("respawn") \
		and typeof(aliran) == TYPE_DICTIONARY and aliran.has("respawn") and aliran["respawn"] != null
	var main := false
	var tempoh := 0.0
	if ada:
		for pl in pemain_sfx["respawn"]:
			if pl != null and is_instance_valid(pl) and pl.playing:
				main = true
				break
		var st = aliran["respawn"]
		if st != null and st.has_method("get_length"):
			tempoh = float(st.get_length())
	return {"ada": ada, "main": main, "tempoh": tempoh}

func _jalankan_uji_respawn(pemain: Node2D, rc: Node, platform: Node2D, tag: String, guna_butang: bool) -> void:
	var hc = pemain.get_node_or_null("HealthComponent")
	_semak(hc != null and platform != null and rc != null, "%s0: komponen respawn tersedia" % tag)
	if hc == null or platform == null or rc == null:
		return
	# Pastikan animasi spawn awal sudah tamat sebelum ukur animasi respawn.
	await _tunggu_sehingga(2500, func(): return not bool(platform.get("sedang_beranimasi")))
	var bil_awal: int = int(platform.get("bilangan_kesan"))
	var black: ColorRect = rc.get("_black_screen") as ColorRect
	_semak(black == null or black.color.a <= 0.01,
		"%s1: tiada skrin gelap/fade sebelum tekan RESPAWN" % tag)
	var btn_respawn: Button = rc.get("_respawn_button") as Button
	_semak(btn_respawn != null and btn_respawn.text == "Respawn" and not btn_respawn.disabled,
		"%s1a: butang Respawn sedia selepas kira detik tamat" % tag)
	var t_press := Time.get_ticks_msec()
	if guna_butang:
		var btn: Button = rc.get("_respawn_button") as Button
		if btn != null and not btn.disabled:
			btn.emit_signal("pressed")
		else:
			rc.call("_on_respawn_pressed")
	else:
		rc.call("_on_respawn_pressed")
	await get_tree().process_frame
	_semak(bool(pemain.get("visible")), "%s1b: player kelihatan sebaik tekan RESPAWN" % tag)
	var mula_kesan := false
	var t_mula := 0
	var alpha_mula := 2.0
	var bunyi: Dictionary = {}
	var pemain_nampak := false
	var alpha_akhir_anim := 0.0
	var t_tamat := 0
	var akhir := t_press + 7000
	while Time.get_ticks_msec() < akhir:
		var sekarang := Time.get_ticks_msec()
		var bil := int(platform.get("bilangan_kesan"))
		if not mula_kesan and bil > bil_awal:
			mula_kesan = true
			t_mula = sekarang - t_press
			alpha_mula = black.color.a if black != null and is_instance_valid(black) else 0.0
			bunyi = _semak_bunyi_respawn()
			pemain_nampak = bool(pemain.get("visible"))
		if mula_kesan and not bool(platform.get("sedang_beranimasi")) and int(platform.get("bilangan_kesan")) > bil_awal:
			t_tamat = sekarang - (t_press + t_mula)
			alpha_akhir_anim = black.color.a if black != null and is_instance_valid(black) else 0.0
			break
		await get_tree().process_frame
	_semak(mula_kesan, "%s2: animasi platform dicetuskan selepas tekan RESPAWN" % tag)
	_semak(mula_kesan and t_mula <= 600,
		"%s3: animasi mula serta-merta dengan fade cerah (tunggu %.2fs)" % [tag, float(t_mula) / 1000.0])
	_semak(mula_kesan and alpha_mula <= 0.01,
		"%s4: tiada fade gelap semasa animasi mula (alfa %.2f)" % [tag, alpha_mula])
	_semak(mula_kesan and pemain_nampak and bool(bunyi.get("main", false)),
		"%s4b: player muncul dan bunyi main serentak dengan animasi" % tag)
	_semak(mula_kesan and t_tamat > 800,
		"%s5: animasi platform lebih 0.8s (%.2fs)" % [tag, float(t_tamat) / 1000.0])
	_semak(alpha_akhir_anim <= 0.01,
		"%s5b: tiada skrin gelap selepas animasi habis (alfa %.2f)" % [tag, alpha_akhir_anim])
	_semak(bool(bunyi.get("ada", false)) and float(bunyi.get("tempoh", 0.0)) > 0.2,
		"%s6: bunyi respawn wujud (%.2fs, main=%s)" % [tag, float(bunyi.get("tempoh", 0.0)), str(bunyi.get("main", false))])
	await _tunggu_sehingga(4500, func(): return not bool(rc.get("_is_respawning")))
	_semak(not bool(rc.get("_is_respawning")), "%s7: proses respawn tamat tanpa skrin gelap" % tag)
	_semak(not is_instance_valid(black) or black.color.a <= 0.01, "%s7b: tiada fade gelap selepas respawn" % tag)
	_semak(int(hc.get("hp")) == int(hc.get("max_hp")) and not bool(hc.get("is_dead")),
		"%s8: HP penuh dan pemain hidup selepas respawn" % tag)
	_semak(pemain.global_position.distance_to(PlatformSpawnRef.POSISI_SPAWN) <= 0.5,
		"%s9: pemain di titik respawn platform" % tag)

func _uji_sp() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	get_window().size = Vector2i(280, 480)
	await _tunggu(60)
	_level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(_level)
	var pemain := await _tunggu_sehingga(2500, func(): return _pemain_lokal() != null)
	var p := _pemain_lokal()
	_semak(p != null, "SP0: pemain lokal wujud")
	if p == null:
		return
	await _tunggu(1300)
	var platform := _level.get_node_or_null("PlatformSpawn") as Node2D
	var hc = p.get_node_or_null("HealthComponent")
	var rc = p.get_node_or_null("RespawnComponent")
	_semak(platform != null and hc != null and rc != null, "SP1: platform/HP/Respawn wujud")
	if platform == null or hc == null or rc == null:
		return
	rc.set("fade_out_duration", 0.05)
	rc.set("fade_in_duration", FADE_IN_SP)
	rc.set("respawn_delay", 0.05)
	hc.set("hp", 0)
	hc.set("is_dead", true)
	rc.call("execute_player_respawn", hc, null)
	await _tunggu_sehingga(1500, func():
		var b: Button = rc.get("_respawn_button") as Button
		return b != null and not b.disabled)
	var btn: Button = rc.get("_respawn_button") as Button
	_semak(btn != null and not btn.disabled, "SP2: butang RESPAWN aktif selepas overlay mati")
	await _jalankan_uji_respawn(p, rc, platform, "SPR", true)

func _tunggu_sambung_semula(ms: int, bil_lama: int) -> bool:
	# Tiada auto-reconnect: ujian grace sambung manual (buang popup) untuk semak
	# state server kekal dalam tempoh grace.
	var mw := _level.get_node_or_null("MultiplayerWorld") if _level != null and is_instance_valid(_level) else null
	if mw != null:
		var notis := mw.get_node_or_null("NotisTerputus")
		if notis != null:
			notis.queue_free()
	NetworkManager.connect_server(URL, EMAIL, "GraceTest")
	var dapat := await _tunggu_sehingga(ms, func():
		return _bil_init > bil_lama and NetworkManager.is_ready \
			and bool(NetworkManager.get("init_diterima")))
	if dapat:
		NetworkManager.aktif = true
		seed(NetworkManager.seed_dunia)
	return dapat

func _ada_notis() -> bool:
	var mw := _level.get_node_or_null("MultiplayerWorld") if _level != null and is_instance_valid(_level) else null
	return mw != null and mw.has_node("NotisTerputus")

func _baca_json(path: String) -> Variant:
	if path == "" or not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var teks := f.get_as_text()
	f.close()
	return JSON.parse_string(teks)

func _pos_beg_server() -> Array:
	var data = _baca_json(DATA_SERVER + "/godot/app_userdata/ShootingStar/beg_server.json")
	var hasil: Array = []
	if typeof(data) == TYPE_DICTIONARY and typeof(data.get("beg", null)) == TYPE_DICTIONARY:
		for k in data["beg"].keys():
			var b = data["beg"][k]
			if typeof(b) == TYPE_DICTIONARY:
				hasil.append(b)
	return hasil

func _uji_mp_grace() -> void:
	NetworkManager.connect_server(URL, EMAIL, "GraceTest")
	var dapat := await _tunggu_sehingga(8000, func(): return _init)
	_semak(dapat, "MPG0: klien bersambung ke server ujian 8899")
	if not dapat:
		return
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	get_window().size = Vector2i(280, 480)
	_level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(_level)
	await _tunggu(1400)
	var mw := _level.get_node_or_null("MultiplayerWorld")
	var pemain := _pemain_lokal()
	_semak(mw != null and pemain != null, "MPG1: MultiplayerWorld dan pemain lokal wujud")
	if mw == null or pemain == null:
		return
	# Percepat kira detik pop-up untuk ujian (default sebenar 20 saat).
	var rc_awal := pemain.get_node_or_null("RespawnComponent")
	if rc_awal != null:
		rc_awal.set("respawn_delay", 0.05)
	await _tunggu_sehingga(2000, func():
		return pemain.global_position.distance_to(Vector2(1000.0, 1000.0)) <= 1.0)
	# Turunkan HP dan tenaga supaya nilai bukan default diuji.
	NetworkManager.send({"type": "vital_gerak", "aksi": "kerosakan", "jumlah": 3.0})
	await _tunggu(100)
	NetworkManager.send({"type": "vital_gerak", "aksi": "tembakan", "kos": 21.0})
	await _tunggu_sehingga(2500, func(): return int(_vital.get("hp", -1)) == 7 and float(_vital.get("tenaga", 100.0)) < 85.0)
	var hp_awal := int(_vital.get("hp", -1))
	var tenaga_awal := float(_vital.get("tenaga", 0.0))
	var inv_awal := InventoryManager.senarai_barang.size()
	_semak(hp_awal == 7 and tenaga_awal < 85.0 and inv_awal > 0,
		"MPG2: state awal hp=%d tenaga=%.1f inventori=%d" % [hp_awal, tenaga_awal, inv_awal])
	var pos_awal := pemain.global_position

	# --- Putus #1: server despawn (buang), klien reconnect jadi pemain sama ---
	var id_sebelum := str(NetworkManager.user_id)
	var bil := _bil_init
	NetworkManager._putus_paksa("uji putus 1")
	var kembali := await _tunggu_sambung_semula(6000, bil)
	_semak(kembali and not _ada_notis(), "MPG3: putus #1 sambung manual berjaya selepas server despawn")
	await _tunggu(350)
	var id_despawn := str(NetworkManager.user_id)
	_semak(id_despawn != "" and id_despawn != id_sebelum,
		"MPG4: join semula sebagai id baharu pemain sama (%s -> %s)" % [id_sebelum, id_despawn])
	_semak(_pemain_lokal() == pemain, "MPG5: node pemain tempatan sama kekal dalam tscn")
	_semak(pemain.global_position.distance_to(pos_awal) <= 1.5,
		"MPG6: posisi sama selepas despawn/reconnect (%.1f,%.1f)" % [pemain.global_position.x, pemain.global_position.y])
	_semak(InventoryManager.senarai_barang.size() == inv_awal,
		"MPG7: inventori sama selepas despawn/reconnect (%d)" % InventoryManager.senarai_barang.size())
	_semak(int(_vital.get("hp", -1)) == hp_awal and absf(float(_vital.get("tenaga", 0.0)) - tenaga_awal) <= 1.2,
		"MPG8: HP/tenaga sama selepas despawn/reconnect (hp=%s tenaga=%s)" % [str(_vital.get("hp")), str(_vital.get("tenaga"))])
	# Tunggu hantar posisi selepas reconnect supaya server pegang posisi tepat.
	await _tunggu(350)

	# --- Putus #2: grace biasa, id/state dikekalkan ---
	bil = _bil_init
	var hp_sebelum2 := int(_vital.get("hp", -1))
	var tenaga_sebelum2 := float(_vital.get("tenaga", 0.0))
	_terputus_mula = 0
	NetworkManager._putus_paksa("uji putus 2")
	kembali = await _tunggu_sambung_semula(6000, bil)
	_semak(kembali and not _ada_notis(), "MPG9: putus #2 sambung manual berjaya dalam grace")
	await _tunggu(300)
	_semak(str(NetworkManager.user_id) == id_despawn,
		"MPG10: id pemain sama dikekalkan dalam grace (%s)" % str(NetworkManager.user_id))
	_semak(pemain.global_position.distance_to(pos_awal) <= 1.5,
		"MPG11: posisi sama dalam grace (%.1f,%.1f)" % [pemain.global_position.x, pemain.global_position.y])
	_semak(InventoryManager.senarai_barang.size() == inv_awal,
		"MPG12: inventori sama dalam grace (%d)" % InventoryManager.senarai_barang.size())
	_semak(int(_vital.get("hp", -1)) == hp_sebelum2 and absf(float(_vital.get("tenaga", 0.0)) - tenaga_sebelum2) <= 1.2,
		"MPG13: HP/tenaga sama dalam grace (hp=%s tenaga=%s)" % [str(_vital.get("hp")), str(_vital.get("tenaga"))])
	await _tunggu(350)

	# --- Putus #3: char mati semasa putus, beg di koordinat kematian ---
	bil = _bil_init
	NetworkManager._putus_paksa("uji putus 3")
	kembali = await _tunggu_sambung_semula(6000, bil)
	_semak(kembali and not _ada_notis(), "MPG14: sambung manual selepas mati semasa putus berjaya")
	await _tunggu_sehingga(2500, func(): return bool(_vital.get("mati", false)) and _pemain_lokal() != null and bool(_pemain_lokal().get_node("HealthComponent").get("is_dead")))
	await _tunggu(250)
	var hc = pemain.get_node_or_null("HealthComponent")
	var rc = pemain.get_node_or_null("RespawnComponent")
	_semak(bool(_vital.get("mati", false)) and int(_vital.get("hp", -1)) == 0,
		"MPG15: state akhir mati diterima (hp=%s mati=%s)" % [str(_vital.get("hp")), str(_vital.get("mati"))])
	_semak(hc != null and bool(hc.get("is_dead")), "MPG16: HealthComponent klien dalam state mati")
	_semak(rc != null and bool(rc.get("_is_respawning")),
		"MPG17: pop-up You Died/Respawn dipaparkan untuk pemain mati")
	_semak(InventoryManager.senarai_barang.is_empty(),
		"MPG18: inventori kosong selepas mati (barang dijatuhkan) (%d)" % InventoryManager.senarai_barang.size())
	var beg_list := _pos_beg_server()
	var beg_ok := false
	var jumlah_beg := 0
	for b in beg_list:
		if Vector2(float(b.get("x", 0.0)), float(b.get("y", 0.0))).distance_to(pos_awal) <= 1.5:
			var simpanan = b.get("simpanan", [])
			if typeof(simpanan) == TYPE_ARRAY and not simpanan.is_empty():
				beg_ok = true
				jumlah_beg = simpanan.size()
				break
	_semak(beg_ok and jumlah_beg == inv_awal,
		"MPG19: beg dijatuhkan di koordinat kematian (%.1f,%.1f) dengan %d jenis barang" % [pos_awal.x, pos_awal.y, jumlah_beg])
	# State akhir disimpan ke fail server selepas selang simpan vital.
	await _tunggu(2400)
	var vital_srv = _baca_json(DATA_SERVER + "/godot/app_userdata/ShootingStar/pemain_vital.json")
	var mati_simpan := false
	if typeof(vital_srv) == TYPE_DICTIONARY and typeof(vital_srv.get(EMAIL, null)) == TYPE_DICTIONARY:
		mati_simpan = bool(vital_srv[EMAIL].get("mati", false)) and int(vital_srv[EMAIL].get("hp", -1)) == 0
	_semak(mati_simpan, "MPG20: state mati akhir disimpan dalam fail vital server")
	# Reconnect lagi selepas respawn untuk pastikan server masih sediakan state hidup.
	# --- Respawn MP: fade hilang sikit -> animasi platform panjang + bunyi ---
	await _tunggu_sehingga(1500, func():
		var b: Button = rc.get("_respawn_button") as Button if rc != null else null
		return b != null and not b.disabled)
	var platform: Node2D = get_tree().get_first_node_in_group("PlatformSpawn") as Node2D
	await _jalankan_uji_respawn(pemain, rc, platform, "MPR", true)
	await _tunggu_sehingga(3000, func(): return int(_vital.get("hp", -1)) == int(_vital.get("max_hp", 1)) and not bool(_vital.get("mati", true)))
	_semak(int(_vital.get("hp", -1)) == int(_vital.get("max_hp", 1)) and not bool(_vital.get("mati", true)),
		"MPR10: server sahkan pemain hidup dan HP penuh selepas respawn")
	NetworkManager.putuskan()
	await _tunggu(150)

func _uji_mp_putus() -> void:
	NetworkManager.connect_server(URL, EMAIL, "PutusTest")
	var dapat := await _tunggu_sehingga(8000, func(): return _init)
	_semak(dapat, "MPP0: klien bersambung ke server ujian 8899")
	if not dapat:
		return
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	get_window().size = Vector2i(280, 480)
	_level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(_level)
	await _tunggu(1300)
	_semak(_level.get_node_or_null("MultiplayerWorld") != null and _pemain_lokal() != null,
		"MPP1: pemain berada dalam tscn game")
	# Tunggu shell mematikan server supaya putus benar-benar berlaku.
	_terputus_mula = 0
	_terputus_signal = false
	if SEDIA_FILE != "":
		var f := FileAccess.open(SEDIA_FILE, FileAccess.WRITE)
		if f != null:
			f.store_string("sedia")
			f.close()
	var putus := await _tunggu_sehingga(12000, func(): return _terputus_mula > 0)
	_semak(putus, "MPP2: klien mengesan sambungan putus")
	if not putus:
		return
	var mw := _level.get_node_or_null("MultiplayerWorld")
	var sesi_putus := int(NetworkManager.get("_sesi_sambungan"))
	var ada := await _tunggu_sehingga(1200, func(): return _ada_notis())
	var lewat_ms := Time.get_ticks_msec() - _terputus_mula if ada else -1
	_semak(ada and lewat_ms <= 1000, "MPP3: popup CONNECTION LOST serta-merta (%dms)" % lewat_ms)
	_semak(mw != null and mw.get("_sambung_semula_aktif") == null,
		"MPP4: logik auto reconnect tiada pada klien")
	_semak(is_equal_approx(float(NetworkManager.get("masa_grace_putus")), 30.0),
		"MPP5: server kekalkan grace 30 saat")
	await _tunggu(1600)
	_semak(NetworkManager.socket == null and not bool(NetworkManager.get("_menyambung"))
		and int(NetworkManager.get("_sesi_sambungan")) == sesi_putus,
		"MPP6: tiada cubaan sambung semula automatik")
	if ada:
		var notis := mw.get_node_or_null("NotisTerputus")
		var btn := notis.find_child("ButangMenu", true, false) as Button if notis != null else null
		_semak(btn != null and btn.text == "Back to Menu", "MPP7: butang Back to Menu wujud pada alert")
		var pemantau: Node = load("res://tests/pemantau_menu_putus.gd").new()
		pemantau.name = "PemantauMenuPutus"
		pemantau.set_meta("lulus_awal", lulus)
		get_tree().root.add_child(pemantau)
		if btn != null:
			btn.emit_signal("pressed")
		return
	print("LULUS=false")
	await get_tree().process_frame
	get_tree().quit(1)

func _jalan() -> void:
	if MODE == "mp_grace":
		await _uji_mp_grace()
	elif MODE == "putus":
		await _uji_mp_putus()
		return
	else:
		await _uji_sp()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
