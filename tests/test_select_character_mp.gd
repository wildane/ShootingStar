extends Node

## Ujian headless MP aliran satu karakter per email:
## - Raw WebSocket: email tanpa karakter -> karakter_kosong; cipta karakter ->
##   karakter_dicipta dan fail user://pemain_karakter.json ditulis; cubaan cipta
##   kedua untuk email sama ditolak "This email already has a character"; nama
##   pendua ditolak; minta_karakter akaun berisi -> karakter_dipilih dengan
##   profil tepat; sambung semula -> karakter sama.
## - Menu sebenar: email + Connect -> skrin Player Creation terus (tiada skrin
##   Select Character 3 slot); Confirm cipta karakter dan terus masuk level MP;
##   Connect semula dengan email sama -> terus masuk level MP dengan karakter
##   itu tanpa Player Creation; Back pada Player Creation kembali ke skrin email.
## - Fasa restart: --fasa=restart_simpan cipta karakter; selepas server restart,
##   --fasa=restart_semak sahkan karakter dimuat semula daripada fail.
## Jalankan server ujian di port 8899 dengan data baharu (XDG_DATA_HOME=/tmp/...).

const MENU_SCENE := preload("res://scene/main_menu/main_menu.tscn")
const FAIL_KARAKTER := "user://pemain_karakter.json"

var URL := "ws://127.0.0.1:8899"
var lulus: bool = true
var _world_terakhir: Dictionary = {}
var _suffix: String = ""
var _fasa: String = ""
var _fasa_email: String = ""
var _fasa_nama: String = ""

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			URL = arg.trim_prefix("--url=")
		elif arg.begins_with("--fasa="):
			_fasa = arg.trim_prefix("--fasa=")
		elif arg.begins_with("--email="):
			_fasa_email = arg.trim_prefix("--email=")
		elif arg.begins_with("--nama="):
			_fasa_nama = arg.trim_prefix("--nama=")
	# Menu utama guna url_lalai(); arahkan ke server ujian yang sama.
	NetworkManager.set("_url_paksa", URL)
	NetworkManager.world_update.connect(_on_world)
	_suffix = str(int(Time.get_ticks_usec()) % 100000)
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

func _on_world(players) -> void:
	if typeof(players) == TYPE_DICTIONARY:
		_world_terakhir = players

func _ws_buka() -> WebSocketPeer:
	var akhir := Time.get_ticks_msec() + 8000
	var ws := WebSocketPeer.new()
	ws.outbound_buffer_size = 4 * 1024 * 1024
	ws.inbound_buffer_size = 4 * 1024 * 1024
	if ws.connect_to_url(URL) != OK:
		return ws
	while Time.get_ticks_msec() < akhir:
		ws.poll()
		if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			return ws
		if ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			break
		await get_tree().process_frame
	return ws

func _ws_hantar(ws: WebSocketPeer, data: Dictionary) -> void:
	ws.send_text(JSON.stringify(data))

func _ws_tunggu(ws: WebSocketPeer, jenis: String, ms: int = 5000) -> Dictionary:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		ws.poll()
		while ws.get_available_packet_count() > 0:
			var d = JSON.parse_string(ws.get_packet().get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and str((d as Dictionary).get("type", "")) == jenis:
				return d
		await get_tree().process_frame
	return {}

func _ws_tunggu_jenis(ws: WebSocketPeer, senarai_jenis: Array, ms: int = 5000) -> Dictionary:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		ws.poll()
		while ws.get_available_packet_count() > 0:
			var d = JSON.parse_string(ws.get_packet().get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and str((d as Dictionary).get("type", "")) in senarai_jenis:
				return d
		await get_tree().process_frame
	return {}

func _ws_join(email: String) -> Dictionary:
	var ws := await _ws_buka()
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return {"ws": ws, "id": "", "init": {}}
	_ws_hantar(ws, {"type": "join", "email": email, "name": ""})
	var init := await _ws_tunggu(ws, "init", 5000)
	return {"ws": ws, "id": str(init.get("id", "")), "init": init}

func _ws_minta(ws: WebSocketPeer) -> Dictionary:
	_ws_hantar(ws, {"type": "minta_karakter"})
	return await _ws_tunggu_jenis(ws, ["karakter_kosong", "karakter_dipilih", "karakter_ralat"], 4000)

func _ws_cipta(ws: WebSocketPeer, profil: Dictionary) -> Dictionary:
	_ws_hantar(ws, {"type": "cipta_karakter", "profil": profil})
	return await _ws_tunggu_jenis(ws, ["karakter_dicipta", "karakter_ralat"], 4000)

func _profil(nama: String, jantina: String, kulit: int, rambut: int, gaya: int) -> Dictionary:
	return {
		"nama_pemain": nama, "jantina": jantina,
		"warna_kulit": kulit, "warna_rambut": rambut, "gaya_rambut": gaya,
	}

func _profil_sama(p: Dictionary, nama: String, jantina: String, kulit: int, rambut: int, gaya: int) -> bool:
	return str(p.get("nama_pemain", "")) == nama \
		and str(p.get("jantina", "")) == jantina \
		and int(p.get("warna_kulit", -1)) == kulit \
		and int(p.get("warna_rambut", -1)) == rambut \
		and int(p.get("gaya_rambut", -1)) == gaya

func _baca_fail_karakter() -> Dictionary:
	var laluan := ProjectSettings.globalize_path(FAIL_KARAKTER)
	if not FileAccess.file_exists(FAIL_KARAKTER):
		return {}
	var f := FileAccess.open(FAIL_KARAKTER, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	return data if typeof(data) == TYPE_DICTIONARY else {}

# ------------------------------------------------------------------
# A. Protokol server (raw WebSocket)
# ------------------------------------------------------------------
func _uji_server_raw() -> void:
	var emel_a := "satu.a.%s@shootingstar.test" % _suffix
	var emel_b := "satu.b.%s@shootingstar.test" % _suffix
	var a := await _ws_join(emel_a)
	var b := await _ws_join(emel_b)
	var ws_a: WebSocketPeer = a.get("ws")
	var ws_b: WebSocketPeer = b.get("ws")
	_semak(ws_a != null and ws_a.get_ready_state() == WebSocketPeer.STATE_OPEN
		and ws_b != null and ws_b.get_ready_state() == WebSocketPeer.STATE_OPEN,
		"R1: dua klien WS ujian bersambung")

	var r_a := await _ws_minta(ws_a)
	var r_b := await _ws_minta(ws_b)
	_semak(str(r_a.get("type", "")) == "karakter_kosong" and str(r_b.get("type", "")) == "karakter_kosong",
		"R2: akaun baharu tiada karakter -> karakter_kosong (%s | %s)"
		% [str(r_a.get("type", "")), str(r_b.get("type", ""))])

	# Dua klien hantar nama sama serentak: server mesti terima hanya satu.
	var nama_sama := "Sama" + _suffix
	_ws_hantar(ws_a, {"type": "cipta_karakter",
		"profil": _profil(nama_sama, "perempuan", 3, 5, 88)})
	_ws_hantar(ws_b, {"type": "cipta_karakter",
		"profil": _profil(nama_sama, "lelaki", 1, 2, 30)})
	var balas_a: Dictionary = {}
	var balas_b: Dictionary = {}
	var akhir := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < akhir and (balas_a.is_empty() or balas_b.is_empty()):
		ws_a.poll()
		ws_b.poll()
		while ws_a.get_available_packet_count() > 0 and balas_a.is_empty():
			var d = JSON.parse_string(ws_a.get_packet().get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and str((d as Dictionary).get("type", "")) in ["karakter_dicipta", "karakter_ralat"]:
				balas_a = d
		while ws_b.get_available_packet_count() > 0 and balas_b.is_empty():
			var d = JSON.parse_string(ws_b.get_packet().get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and str((d as Dictionary).get("type", "")) in ["karakter_dicipta", "karakter_ralat"]:
				balas_b = d
		await get_tree().process_frame
	var a_menang: bool = str(balas_a.get("type", "")) == "karakter_dicipta"
	var b_menang: bool = str(balas_b.get("type", "")) == "karakter_dicipta"
	var kalah: Dictionary = balas_b if a_menang else balas_a
	var mesej_kalah := str(kalah.get("mesej", "")).to_lower()
	_semak(a_menang != b_menang,
		"R3: dua klien serentak nama sama -> hanya satu dicipta (A=%s, B=%s)"
		% [str(balas_a.get("type", "")), str(balas_b.get("type", ""))])
	_semak(str(kalah.get("type", "")) == "karakter_ralat"
		and str(kalah.get("kod", "")) == "nama_wujud"
		and mesej_kalah.contains("already exists") and mesej_kalah.contains("another name"),
		"R4: klien kalah terima ralat nama wujud yang minta nama lain (%s)" % mesej_kalah)

	var pemenang_email := emel_a if a_menang else emel_b
	var kalah_email := emel_b if a_menang else emel_a
	var pemenang_ws := ws_a if a_menang else ws_b
	var kalah_ws := ws_b if a_menang else ws_a
	var jantina_menang := "perempuan" if a_menang else "lelaki"
	var kulit_menang := 3 if a_menang else 1
	var rambut_menang := 5 if a_menang else 2
	var gaya_menang := 88 if a_menang else 30

	# Akaun yang kalah tiada karakter.
	var masih_kosong := await _ws_minta(kalah_ws)
	_semak(str(masih_kosong.get("type", "")) == "karakter_kosong",
		"R5: akaun yang kalah kekal tiada karakter")

	# Akaun pemenang: minta_karakter pulangkan profil karakter yang dicipta.
	var dipilih := await _ws_minta(pemenang_ws)
	var profil_p: Dictionary = dipilih.get("profil", {}) if typeof(dipilih.get("profil", {})) == TYPE_DICTIONARY else {}
	_semak(str(dipilih.get("type", "")) == "karakter_dipilih"
		and _profil_sama(profil_p, nama_sama, jantina_menang, kulit_menang, rambut_menang, gaya_menang),
		"R6: email ada karakter -> minta_karakter pulangkan karakter_dipilih dengan profil tepat (%s)" % str(profil_p))

	# Cubaan cipta karakter kedua untuk email sama ditolak.
	var kedua := await _ws_cipta(pemenang_ws, _profil("Kedua" + _suffix, "lelaki", 0, 0, 30))
	_semak(str(kedua.get("type", "")) == "karakter_ralat"
		and str(kedua.get("kod", "")) == "email_ada_karakter"
		and str(kedua.get("mesej", "")).to_lower().contains("already has a character"),
		"R7: cipta kedua untuk email sama ditolak (%s)" % str(kedua.get("mesej", "")))
	var masih_asal := await _ws_minta(pemenang_ws)
	var profil_asal: Dictionary = masih_asal.get("profil", {}) if typeof(masih_asal.get("profil", {})) == TYPE_DICTIONARY else {}
	_semak(str(masih_asal.get("type", "")) == "karakter_dipilih"
		and _profil_sama(profil_asal, nama_sama, jantina_menang, kulit_menang, rambut_menang, gaya_menang),
		"R8: penolakan cipta kedua tidak mengubah karakter asal")

	# Nama unik tanpa kira huruf besar/kecil merentas akaun.
	var c := await _ws_join("satu.c.%s@shootingstar.test" % _suffix)
	var ws_c: WebSocketPeer = c.get("ws")
	var dup := await _ws_cipta(ws_c, _profil(nama_sama.to_lower(), "lelaki", 0, 0, 30))
	_semak(str(dup.get("kod", "")) == "nama_wujud",
		"R9: nama sama bezakan huruf besar/kecil ditolak server (%s)" % str(dup.get("mesej", "")))
	var c_kosong := await _ws_minta(ws_c)
	_semak(str(c_kosong.get("type", "")) == "karakter_kosong",
		"R10: penolakan nama tidak mencipta karakter")

	# Fail disk: user://pemain_karakter.json wujud, format satu profil per email.
	var isi_fail := _baca_fail_karakter()
	var kunci_menang := pemenang_email.to_lower()
	var entri = isi_fail.get(kunci_menang, null)
	var fail_ok: bool = not isi_fail.is_empty() and typeof(entri) == TYPE_DICTIONARY
	if fail_ok:
		fail_ok = _profil_sama(entri as Dictionary, nama_sama, jantina_menang, kulit_menang, rambut_menang, gaya_menang)
	_semak(fail_ok and not isi_fail.has(kalah_email.to_lower()),
		"R11: fail %s wujud dengan satu profil per email (bukan array 3 slot)"
		% ProjectSettings.globalize_path(FAIL_KARAKTER))

	for ws in [ws_a, ws_b, ws_c]:
		if ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			ws.close()
	await _tunggu(150)

	# Sambung semula akaun pemenang: karakter kekal (storan server).
	var sambung := await _ws_join(pemenang_email)
	var ws_s: WebSocketPeer = sambung.get("ws")
	var id_s := str(sambung.get("id", ""))
	var dipilih_s := await _ws_minta(ws_s)
	var profil_s: Dictionary = dipilih_s.get("profil", {}) if typeof(dipilih_s.get("profil", {})) == TYPE_DICTIONARY else {}
	_semak(str(dipilih_s.get("type", "")) == "karakter_dipilih"
		and _profil_sama(profil_s, nama_sama, jantina_menang, kulit_menang, rambut_menang, gaya_menang),
		"R12: sambung semula akaun dapat karakter yang sama")
	# Nama dan profil dalam world dari karakter email itu.
	_ws_hantar(ws_s, {"type": "pos", "x": 210.0, "y": 230.0, "state": "base"})
	var world_ok := false
	akhir = Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < akhir and not world_ok:
		ws_s.poll()
		while ws_s.get_available_packet_count() > 0:
			var d = JSON.parse_string(ws_s.get_packet().get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and str((d as Dictionary).get("type", "")) == "world":
				var pl: Dictionary = (d as Dictionary).get("players", {})
				if pl.has(id_s):
					var saya: Dictionary = pl[id_s]
					if str(saya.get("nama", "")) == nama_sama and str(saya.get("jantina", "")) == jantina_menang \
							and int(saya.get("gaya_rambut", 0)) == gaya_menang and int(saya.get("warna_kulit", -1)) == kulit_menang \
							and int(saya.get("warna_rambut", -1)) == rambut_menang:
						world_ok = true
		await get_tree().process_frame
	_semak(world_ok, "R13: world server bawa nama dan profil karakter email itu")
	if ws_s != null and ws_s.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws_s.close()
	await _tunggu(100)

# ------------------------------------------------------------------
# B. Aliran menu sebenar: Connect -> creation/terus masuk -> level MP
# ------------------------------------------------------------------
func _buka_menu() -> Node:
	get_tree().current_scene = null
	var menu := MENU_SCENE.instantiate()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	return menu

func _buka_halaman_mp(menu: Node) -> void:
	var btn_mp := menu.get_node("UIRoot/HalamanMenu/PanelLatar/Kotak/Multiplayer") as Button
	btn_mp.pressed.emit()
	await _tunggu(60)

func _connect_email(menu: Node, emel: String) -> void:
	var input_email := menu.get_node("UIRoot/HalamanMultiplayer/Panel/Isi/InputEmail") as LineEdit
	input_email.text = emel
	var btn_sambung := menu.get_node("UIRoot/HalamanMultiplayer/Panel/Isi/Sambung") as Button
	btn_sambung.pressed.emit()

func _level_mp() -> Node:
	var cs := get_tree().current_scene
	if cs != null and cs.scene_file_path == "res://scene/level_3/level_3.tscn":
		return cs
	return null

func _tutup_level() -> void:
	NetworkManager.putuskan()
	await _tunggu(100)
	var lvl := _level_mp()
	if lvl != null and is_instance_valid(lvl):
		lvl.queue_free()
	await _tunggu(100)

func _semak_pemain(pemain: Node, nama: String, jantina: String, kulit: int, rambut: int, gaya: int) -> void:
	var ok: bool = pemain != null
	if ok:
		ok = str(pemain.get_meta("nama_pemain", "")) == nama \
			and str(pemain.get_meta("jantina", "")) == jantina \
			and int(pemain.get_meta("warna_kulit", -1)) == kulit \
			and int(pemain.get_meta("warna_rambut", -1)) == rambut \
			and typeof(pemain.get_meta("gaya_rambut", null)) == TYPE_INT \
			and int(pemain.get_meta("gaya_rambut", -1)) == gaya
	_semak(ok, "pemain MP tempatan guna profil karakter (nama/jantina/gaya/warna)")

func _uji_menu_flow() -> void:
	get_window().size = Vector2i(280, 480)
	await _tunggu(60)
	var menu := _buka_menu()
	await _tunggu(180)
	await _buka_halaman_mp(menu)
	var hal_mp := menu.get_node("UIRoot/HalamanMultiplayer") as Control
	_semak(hal_mp.visible and menu.get_node_or_null("UIRoot/HalamanMultiplayer/Panel/Isi/InputNama") == null
		and menu.get_node_or_null("UIRoot/HalamanMultiplayer/Panel/Isi/LabelNama") == null,
		"M1: skrin email + Connect tanpa medan nama dibuka dari menu")
	var input_email := menu.get_node("UIRoot/HalamanMultiplayer/Panel/Isi/InputEmail") as LineEdit
	var btn_sambung := menu.get_node("UIRoot/HalamanMultiplayer/Panel/Isi/Sambung") as Button
	var emel := "satu.ui.%s@shootingstar.test" % _suffix
	var nama_1 := "Bintang" + _suffix + "A"
	_connect_email(menu, emel)

	# Email tiada karakter: terus buka Player Creation (tiada Select Character).
	var ada_cipta := await _tunggu_sehingga(8000, func():
		return menu.get_node_or_null("PlayerCreationMP") != null \
			and NetworkManager.karakter_semakan_siap and current_scene_is_menu())
	if not ada_cipta:
		_semak(false, "M2: email tanpa karakter terus buka Player Creation")
		return
	var cipta := menu.get_node_or_null("PlayerCreationMP") as Control
	_semak(cipta != null and cipta.visible and not hal_mp.visible
		and menu.get_node_or_null("UIRoot/HalamanSelectCharacter") == null
		and str(NetworkManager.email) == emel,
		"M2: email tanpa karakter buka Player Creation, tiada skrin Select Character 3 slot")

	# Confirm: server cipta karakter dan pemain terus masuk MP.
	var input_nama := cipta.get("_input_nama") as LineEdit
	input_nama.text = nama_1
	cipta.set("_jantina", "perempuan")
	cipta.set("_gaya_rambut", 88)
	cipta.set("_warna_kulit", 3)
	cipta.set("_warna_rambut", 5)
	cipta.call("_on_popup_ya")
	var masuk := await _tunggu_sehingga(15000, func(): return _level_mp() != null)
	_semak(masuk, "M3: Confirm Player Creation cipta karakter dan terus masuk level MP")
	if not masuk:
		return
	await _tunggu(500)
	var level := _level_mp()
	_semak(NetworkManager.aktif and str(NetworkManager.nama) == nama_1
		and _profil_sama(NetworkManager.karakter_aktif, nama_1, "perempuan", 3, 5, 88)
		and (not is_instance_valid(menu) or menu.get_node_or_null("PlayerCreationMP") == null),
		"M4: MP terus guna karakter baharu tanpa skrin Select Character (%s)" % str(NetworkManager.karakter_aktif))
	var pemain: Node2D = null
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and p.get_meta("local", false):
			pemain = p
			break
	_semak_pemain(pemain, nama_1, "perempuan", 3, 5, 88)
	var self_id := str(NetworkManager.user_id)
	var world_ok := await _tunggu_sehingga(4000, func():
		if not _world_terakhir.has(self_id):
			return false
		var saya: Dictionary = _world_terakhir[self_id]
		return str(saya.get("nama", "")) == nama_1 and str(saya.get("jantina", "")) == "perempuan" \
			and int(saya.get("gaya_rambut", 0)) == 88 and int(saya.get("warna_kulit", -1)) == 3 \
			and int(saya.get("warna_rambut", -1)) == 5)
	_semak(world_ok, "M5: server siarkan nama/profil karakter baharu kepada klien lain")
	await _tutup_level()

	# Email sudah ada karakter: Connect semula terus masuk MP tanpa Player Creation.
	menu = _buka_menu()
	await _tunggu(180)
	await _buka_halaman_mp(menu)
	_connect_email(menu, emel)
	var sempat_cipta := false
	var masuk2 := await _tunggu_sehingga(15000, func():
		if is_instance_valid(menu) and menu.get_node_or_null("PlayerCreationMP") != null:
			sempat_cipta = true
			return false
		return _level_mp() != null)
	_semak(masuk2 and not sempat_cipta,
		"M6: email ada karakter terus masuk level MP tanpa Player Creation")
	if not masuk2:
		return
	await _tunggu(500)
	_semak(NetworkManager.aktif and str(NetworkManager.nama) == nama_1
		and _profil_sama(NetworkManager.karakter_aktif, nama_1, "perempuan", 3, 5, 88),
		"M7: email ada karakter masuk dengan nama dan profil karakter itu (%s)" % str(NetworkManager.karakter_aktif))
	pemain = null
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and p.get_meta("local", false):
			pemain = p
			break
	_semak_pemain(pemain, nama_1, "perempuan", 3, 5, 88)
	await _tutup_level()

	# Back pada Player Creation kembali ke skrin email + Connect dan putus sambungan.
	menu = _buka_menu()
	await _tunggu(180)
	await _buka_halaman_mp(menu)
	input_email = menu.get_node("UIRoot/HalamanMultiplayer/Panel/Isi/InputEmail") as LineEdit
	btn_sambung = menu.get_node("UIRoot/HalamanMultiplayer/Panel/Isi/Sambung") as Button
	var emel_dua := "satu.ui2.%s@shootingstar.test" % _suffix
	_connect_email(menu, emel_dua)
	var ada_cipta2 := await _tunggu_sehingga(8000, func():
		return menu.get_node_or_null("PlayerCreationMP") != null and NetworkManager.karakter_semakan_siap)
	_semak(ada_cipta2, "M8: email berbeza tanpa karakter buka Player Creation")
	if not ada_cipta2:
		return
	var cipta2 := menu.get_node_or_null("PlayerCreationMP") as Control
	cipta2.call("_kembali")
	await _tunggu(250)
	hal_mp = menu.get_node("UIRoot/HalamanMultiplayer") as Control
	_semak(menu.get_node_or_null("PlayerCreationMP") == null and hal_mp.visible
		and NetworkManager.socket == null and not NetworkManager.is_ready
		and input_email.text == emel_dua,
		"M9: Back pada Player Creation kembali ke skrin email + Connect (putus sambungan)")
	NetworkManager.putuskan()
	await _tunggu(100)
	if menu != null and is_instance_valid(menu):
		menu.queue_free()
	await _tunggu(80)

func current_scene_is_menu() -> bool:
	var cs := get_tree().current_scene
	return cs != null and cs.scene_file_path == "res://scene/main_menu/main_menu.tscn"

# ------------------------------------------------------------------
# C. Fasa restart server (dipanggil berasingan oleh skrip ujian)
# ------------------------------------------------------------------
func _uji_restart_simpan() -> void:
	var a := await _ws_join(_fasa_email)
	var ws: WebSocketPeer = a.get("ws")
	var r := await _ws_minta(ws)
	_semak(str(r.get("type", "")) == "karakter_kosong",
		"RS1: email fasa restart belum ada karakter")
	var cipta := await _ws_cipta(ws, _profil(_fasa_nama, "perempuan", 2, 4, 97))
	_semak(str(cipta.get("type", "")) == "karakter_dicipta",
		"RS2: karakter dicipta sebelum server restart")
	var isi := _baca_fail_karakter()
	var entri = isi.get(_fasa_email.to_lower(), null)
	_semak(typeof(entri) == TYPE_DICTIONARY
		and _profil_sama(entri as Dictionary, _fasa_nama, "perempuan", 2, 4, 97),
		"RS3: fail karakter wujud di disk selepas cipta")
	if ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.close()
	await _tunggu(100)

func _uji_restart_semak() -> void:
	var a := await _ws_join(_fasa_email)
	var ws: WebSocketPeer = a.get("ws")
	var r := await _ws_minta(ws)
	var profil: Dictionary = r.get("profil", {}) if typeof(r.get("profil", {})) == TYPE_DICTIONARY else {}
	_semak(str(r.get("type", "")) == "karakter_dipilih"
		and _profil_sama(profil, _fasa_nama, "perempuan", 2, 4, 97),
		"RR1: selepas server restart, _muat_karakter memuatkan karakter email sama (%s)" % str(r.get("type", "")))
	if ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.close()
	await _tunggu(100)

func _jalan() -> void:
	await _tunggu(60)
	if _fasa == "restart_simpan":
		await _uji_restart_simpan()
	elif _fasa == "restart_semak":
		await _uji_restart_semak()
	else:
		await _uji_server_raw()
		await _uji_menu_flow()
	NetworkManager.putuskan()
	await _tunggu(80)
	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
