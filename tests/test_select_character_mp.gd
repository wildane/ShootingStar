extends Node

## Ujian headless MP Select Character:
## - Raw WebSocket: akaun baharu 3 slot kosong; cipta karakter disemak server;
##   dua klien serentak cuba nama sama -> hanya satu berjaya; nama unik tanpa
##   kira huruf besar/kecil; had 3 slot/akaun; pilih slot hantar profil.
## - Menu sebenar: skrin email + Connect sedia ada -> Select Character 3 slot;
##   slot kosong buka PlayerCreation -> Confirm simpan ke server; slot berisi
##   papar kepala berlapis (warna tersimpan), nama, jantina, Select; nama
##   pendua ditolak server dengan mesej minta nama lain; Back putus sambungan
##   dan kembali ke skrin Connect; sambung semula muat semula senarai; pilih
##   slot masuk level MP dengan profil karakter itu (logik SP sama).
## Jalankan server ujian di port 8899 dengan data baharu (contoh XDG_DATA_HOME=/tmp/select_mp).

const MENU_SCENE := preload("res://scene/main_menu/main_menu.tscn")
const ProfilRef := preload("res://scene/ui/ProfilPemain.gd")

var URL := "ws://127.0.0.1:8899"
var lulus: bool = true
var _world_terakhir: Dictionary = {}
var _sedang_world: bool = false
var _suffix: String = ""

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			URL = arg.trim_prefix("--url=")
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

func _sama_warna(a, b: Color) -> bool:
	if not (a is Color):
		return false
	var c: Color = a as Color
	return absf(c.r - b.r) <= 0.02 and absf(c.g - b.g) <= 0.02 and absf(c.b - b.b) <= 0.02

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

func _ws_join(email: String, nama: String) -> Dictionary:
	var ws := await _ws_buka()
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return {"ws": ws, "id": "", "init": {}}
	_ws_hantar(ws, {"type": "join", "email": email, "name": nama})
	var init := await _ws_tunggu(ws, "init", 5000)
	return {"ws": ws, "id": str(init.get("id", "")), "init": init}

func _ws_senarai(ws: WebSocketPeer) -> Array:
	_ws_hantar(ws, {"type": "minta_karakter"})
	var balas := await _ws_tunggu(ws, "karakter_senarai", 4000)
	var slot = balas.get("slot", [])
	return slot if typeof(slot) == TYPE_ARRAY else []

func _slot_kosong(nilai) -> bool:
	return nilai == null or typeof(nilai) != TYPE_DICTIONARY

func _profil(nama: String, jantina: String, kulit: int, rambut: int, gaya: int) -> Dictionary:
	return {
		"nama_pemain": nama, "jantina": jantina,
		"warna_kulit": kulit, "warna_rambut": rambut, "gaya_rambut": gaya,
	}

# ------------------------------------------------------------------
# A. Protokol server (raw WebSocket): slot kosong, nama unik serentak, had 3
# ------------------------------------------------------------------
func _uji_server_raw() -> void:
	var emel_a := "race.a.%s@shootingstar.test" % _suffix
	var emel_b := "race.b.%s@shootingstar.test" % _suffix
	var a := await _ws_join(emel_a, "RaceA")
	var b := await _ws_join(emel_b, "RaceB")
	var ws_a: WebSocketPeer = a.get("ws")
	var ws_b: WebSocketPeer = b.get("ws")
	_semak(ws_a != null and ws_a.get_ready_state() == WebSocketPeer.STATE_OPEN
		and ws_b != null and ws_b.get_ready_state() == WebSocketPeer.STATE_OPEN,
		"R1: dua klien WS ujian bersambung")

	var senarai_a := await _ws_senarai(ws_a)
	var senarai_b := await _ws_senarai(ws_b)
	_semak(senarai_a.size() == 3 and senarai_b.size() == 3
		and _slot_kosong(senarai_a[0]) and _slot_kosong(senarai_a[1]) and _slot_kosong(senarai_a[2])
		and _slot_kosong(senarai_b[0]) and _slot_kosong(senarai_b[1]) and _slot_kosong(senarai_b[2]),
		"R2: akaun baharu dapat 3 slot kosong (%s | %s)" % [str(senarai_a), str(senarai_b)])

	# Dua klien hantar nama sama serentak: server mesti terima hanya satu.
	var nama_sama := "Sama" + _suffix
	_ws_hantar(ws_a, {"type": "cipta_karakter", "slot": 0,
		"profil": _profil(nama_sama, "perempuan", 3, 5, 88)})
	_ws_hantar(ws_b, {"type": "cipta_karakter", "slot": 0,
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
	senarai_a = await _ws_senarai(pemenang_ws)
	var slot0_menang: Dictionary = senarai_a[0] if typeof(senarai_a[0]) == TYPE_DICTIONARY else {}
	_semak(not slot0_menang.is_empty()
		and str(slot0_menang.get("nama_pemain", "")) == nama_sama
		and (str(slot0_menang.get("jantina", "")) == "perempuan" if a_menang else str(slot0_menang.get("jantina", "")) == "lelaki"),
		"R5: profil pemenang dinormalisasi dan disimpan di slot 0 (%s)" % str(slot0_menang))
	senarai_a = await _ws_senarai(kalah_ws)
	_semak(_slot_kosong(senarai_a[0]), "R6: akaun yang kalah kekal slot 0 kosong")

	# Semua nama unik case-insensitive merentas akaun & slot; had 3 slot.
	var c := await _ws_join("tiga.%s@shootingstar.test" % _suffix, "Tiga")
	var ws_c: WebSocketPeer = c.get("ws")
	_ws_hantar(ws_c, {"type": "cipta_karakter", "slot": 0,
		"profil": _profil(nama_sama.to_lower(), "lelaki", 0, 0, 30)})
	var dup := await _ws_tunggu(ws_c, "karakter_ralat", 4000)
	_semak(str(dup.get("kod", "")) == "nama_wujud",
		"R7: nama sama bezakan huruf besar/kecil ditolak server (%s)" % str(dup.get("mesej", "")))
	var gagal_slot := await _ws_senarai(ws_c)
	_semak(_slot_kosong(gagal_slot[0]), "R8: penolakan nama tidak mengisi slot")

	var nama_c := ["TigaA" + _suffix, "TigaB" + _suffix, "TigaC" + _suffix]
	for i in range(3):
		_ws_hantar(ws_c, {"type": "cipta_karakter", "slot": i,
			"profil": _profil(nama_c[i], "perempuan" if i == 1 else "lelaki", i, i + 1, 86 if i == 1 else 30 + i)})
		var ok_c := await _ws_tunggu(ws_c, "karakter_dicipta", 4000)
		_semak(str(ok_c.get("type", "")) == "karakter_dicipta" and int(ok_c.get("slot", -1)) == i,
			"R9.%d: cipta karakter slot %d berjaya" % [i, i])
	_ws_hantar(ws_c, {"type": "cipta_karakter", "slot": 0,
		"profil": _profil("TigaD" + _suffix, "lelaki", 0, 0, 30)})
	var ralat_penuh := await _ws_tunggu(ws_c, "karakter_ralat", 4000)
	_semak(str(ralat_penuh.get("type", "")) == "karakter_ralat"
		and str(ralat_penuh.get("mesej", "")).to_lower().contains("already has"),
		"R10: slot berisi tidak boleh ditimpa; had 3 slot akaun kekal (%s)" % str(ralat_penuh.get("mesej", "")))
	_ws_hantar(ws_c, {"type": "cipta_karakter", "slot": 3,
		"profil": _profil("TigaE" + _suffix, "lelaki", 0, 0, 30)})
	var ralat_slot := await _ws_tunggu(ws_c, "karakter_ralat", 4000)
	_semak(str(ralat_slot.get("mesej", "")).to_lower().contains("invalid character slot"),
		"R11: server tolak slot di luar 0..2 (%s)" % str(ralat_slot.get("mesej", "")))
	var senarai_c := await _ws_senarai(ws_c)
	_semak(senarai_c.size() == 3 and not _slot_kosong(senarai_c[0])
		and not _slot_kosong(senarai_c[1]) and not _slot_kosong(senarai_c[2]),
		"R12: senarai server pulangkan 3 karakter tersimpan")

	# Pilih slot 1: profil dipulangkan dan klien jadi nama/profil itu.
	_ws_hantar(ws_c, {"type": "pilih_karakter", "slot": 1})
	var dipilih := await _ws_tunggu(ws_c, "karakter_dipilih", 4000)
	var profil_p: Dictionary = dipilih.get("profil", {}) if typeof(dipilih.get("profil", {})) == TYPE_DICTIONARY else {}
	_semak(str(dipilih.get("type", "")) == "karakter_dipilih" and int(dipilih.get("slot", -1)) == 1
		and str(profil_p.get("nama_pemain", "")) == nama_c[1]
		and str(profil_p.get("jantina", "")) == "perempuan"
		and int(profil_p.get("gaya_rambut", 0)) == 86
		and int(profil_p.get("warna_kulit", -1)) == 1
		and int(profil_p.get("warna_rambut", -1)) == 2,
		"R13: pilih slot 1 pulangkan profil tepat (%s)" % str(profil_p))
	_ws_hantar(ws_c, {"type": "pos", "x": 210.0, "y": 230.0, "state": "base"})
	var id_c := str(c.get("id", ""))
	var world_ok := false
	akhir = Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < akhir and not world_ok:
		ws_c.poll()
		while ws_c.get_available_packet_count() > 0:
			var d = JSON.parse_string(ws_c.get_packet().get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and str((d as Dictionary).get("type", "")) == "world":
				var pl: Dictionary = (d as Dictionary).get("players", {})
				if pl.has(id_c):
					var saya: Dictionary = pl[id_c]
					if str(saya.get("nama", "")) == nama_c[1] and str(saya.get("jantina", "")) == "perempuan" \
							and int(saya.get("gaya_rambut", 0)) == 86 and int(saya.get("warna_kulit", -1)) == 1 \
							and int(saya.get("warna_rambut", -1)) == 2:
						world_ok = true
		await get_tree().process_frame
	_semak(world_ok, "R14: world server bawa nama dan profil karakter yang dipilih")
	for ws in [ws_a, ws_b, ws_c]:
		if ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			ws.close()
	await _tunggu(150)

	# Sambung semula akaun pemenang: senarai karakter kekal (storan server).
	var sambung := await _ws_join(pemenang_email, "RaceA")
	var ws_s: WebSocketPeer = sambung.get("ws")
	var senarai_s := await _ws_senarai(ws_s)
	_semak(senarai_s.size() == 3 and not _slot_kosong(senarai_s[0])
		and str((senarai_s[0] as Dictionary).get("nama_pemain", "")) == nama_sama,
		"R15: sambung semula akaun muat semula karakter tersimpan")
	if ws_s != null:
		ws_s.close()
	await _tunggu(100)

# ------------------------------------------------------------------
# B. Aliran menu sebenar: Connect -> Select Character -> cipta/pilih/Back
# ------------------------------------------------------------------
func _buka_menu() -> Node:
	get_tree().current_scene = null
	var menu := MENU_SCENE.instantiate()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	return menu

func _menu_select(menu: Node) -> Control:
	return menu.get_node_or_null("UIRoot/HalamanSelectCharacter") as Control

func _kosongkan_select(select: Control) -> void:
	if select.has_method("papar_senarai"):
		select.call("papar_senarai", [null, null, null])
		select.call("papar_ralat", "")
	await _tunggu(60)

func _cipta_di_slot(menu: Node, select: Control, slot: int,
		nama: String, jantina: String, kulit: int, rambut: int, gaya: int) -> bool:
	var kad := select.find_child("Slot%d" % slot, true, false)
	if kad == null:
		return false
	var btn := kad.find_child("ButangCipta", true, false) as Button
	if btn == null:
		return false
	btn.pressed.emit()
	await get_tree().process_frame
	var cipta := menu.get_node_or_null("PlayerCreationSelect") as Control
	if cipta == null or not cipta.visible:
		return false
	var input := cipta.get("_input_nama") as LineEdit
	if input == null:
		return false
	input.text = nama
	cipta.set("_jantina", jantina)
	cipta.set("_gaya_rambut", gaya)
	cipta.set("_warna_kulit", kulit)
	cipta.set("_warna_rambut", rambut)
	cipta.call("_on_popup_ya")
	var siap := await _tunggu_sehingga(5000, func():
		return typeof(NetworkManager.karakter_tersimpan[slot]) == TYPE_DICTIONARY \
			and str((NetworkManager.karakter_tersimpan[slot] as Dictionary).get("nama_pemain", "")) == nama \
			and menu.get_node_or_null("PlayerCreationSelect") == null)
	await _tunggu(80)
	return siap

func _semak_kad(select: Control, slot: int, nama: String, jantina: String,
		kulit: int, rambut: int, gaya: int, awalan: String) -> void:
	var kad := select.find_child("Slot%d" % slot, true, false)
	if kad == null:
		_semak(false, "%s: kad Slot%d wujud" % [awalan, slot])
		return
	var lbl_nama := kad.find_child("Nama", true, false) as Label
	var lbl_jantina := kad.find_child("Jantina", true, false) as Label
	var btn_pilih := kad.find_child("ButangPilih", true, false) as Button
	var kulit_tr := kad.find_child("Kulit", true, false) as TextureRect
	var rambut_tr := kad.find_child("Rambut", true, false) as TextureRect
	var jangka_gender := "Female" if jantina == "perempuan" else "Male"
	_semak(lbl_nama != null and lbl_nama.text == nama
		and lbl_jantina != null and lbl_jantina.text == jangka_gender
		and btn_pilih != null and btn_pilih.text == "Select"
		and kad.find_child("ButangCipta", true, false) == null,
		"%s: Slot%d papar nama, jantina dan butang Select" % [awalan, slot])
	if kulit_tr == null or rambut_tr == null or kulit_tr.texture == null or rambut_tr.texture == null:
		_semak(false, "%s: Slot%d ada lapisan kepala kulit + rambut" % [awalan, slot])
		return
	var lap: Dictionary = ProfilRef.lapisan_gaya(gaya)
	var path_k := kulit_tr.texture.resource_path
	var path_r := rambut_tr.texture.resource_path
	var mat_k = kulit_tr.material
	var mat_r = rambut_tr.material
	var shader_ok: bool = mat_k is ShaderMaterial and mat_r is ShaderMaterial
	if shader_ok:
		var mk := mat_k as ShaderMaterial
		var mr := mat_r as ShaderMaterial
		shader_ok = int(mk.get_shader_parameter("mod_lapisan")) == 1 \
			and int(mr.get_shader_parameter("mod_lapisan")) == 2 \
			and _sama_warna(mk.get_shader_parameter("warna_kulit"), ProfilRef.warna_kulit_ke(kulit)) \
			and _sama_warna(mk.get_shader_parameter("warna_rambut"), ProfilRef.warna_rambut_ke(rambut)) \
			and _sama_warna(mr.get_shader_parameter("warna_kulit"), ProfilRef.warna_kulit_ke(kulit)) \
			and _sama_warna(mr.get_shader_parameter("warna_rambut"), ProfilRef.warna_rambut_ke(rambut))
	var jangka_k := str(lap.get("kulit_path", "___"))
	var jangka_r := str(lap.get("rambut_path", "___"))
	var lap_ok: bool = (path_k == jangka_k or path_k.ends_with(jangka_k)) \
		and (path_r == jangka_r or path_r.ends_with(jangka_r))
	_semak(lap_ok, "%s: Slot%d guna lapisan style %d (%s | %s)" % [awalan, slot, gaya, path_k, path_r])
	_semak(shader_ok, "%s: Slot%d lapisan ditint warna kulit %d + rambut %d yang disimpan" % [awalan, slot, kulit, rambut])
	# Tiada level/stat lain pada kad: hanya nama, jantina dan butang.
	var label_lain: Array = []
	for anak in kad.find_children("*", "Label", true, false):
		if anak is Label and anak != lbl_nama and anak != lbl_jantina:
			label_lain.append((anak as Label).text)
	_semak(label_lain.is_empty(), "%s: Slot%d tiada level/stat lain (%s)" % [awalan, slot, str(label_lain)])

func _uji_menu_flow() -> void:
	get_window().size = Vector2i(280, 480)
	await _tunggu(60)
	var menu := _buka_menu()
	await _tunggu(180)
	# Skrin sedia ada: menu utama -> Multiplayer (email + Connect).
	var btn_mp := menu.get_node("UIRoot/HalamanMenu/PanelLatar/Kotak/Multiplayer") as Button
	btn_mp.pressed.emit()
	await _tunggu(60)
	var hal_mp := menu.get_node("UIRoot/HalamanMultiplayer") as Control
	_semak(hal_mp.visible and menu.get_node_or_null("UIRoot/HalamanMultiplayer/Panel/Isi/InputNama") == null
		and menu.get_node_or_null("UIRoot/HalamanMultiplayer/Panel/Isi/LabelNama") == null,
		"M1: skrin email + Connect tanpa medan nama dibuka dari menu")
	var input_email := menu.get_node("UIRoot/HalamanMultiplayer/Panel/Isi/InputEmail") as LineEdit
	var btn_sambung := menu.get_node("UIRoot/HalamanMultiplayer/Panel/Isi/Sambung") as Button
	var emel := "select.ui.%s@shootingstar.test" % _suffix
	input_email.text = emel
	btn_sambung.pressed.emit()
	var ada_select := await _tunggu_sehingga(8000, func():
		var sel := _menu_select(menu)
		return sel != null and sel.visible and NetworkManager.karakter_senarai_diterima \
			and NetworkManager.is_ready and current_scene_is_menu())
	if not ada_select:
		# current_scene mungkin sudah bertukar jika aliran salah.
		_semak(false, "M2: selepas Connect pindah ke skrin Select Character 3 slot")
		return
	var select := _menu_select(menu)
	var viewport := get_viewport().get_visible_rect().size
	_semak(not hal_mp.visible and select.visible and get_tree().current_scene == menu,
		"M2: selepas Connect pindah ke skrin Select Character (belum masuk level)")
	var tajuk := select.find_child("Tajuk", true, false) as Label
	var btn_back := select.find_child("Kembali", true, false) as Button
	var ralat := select.find_child("Ralat", true, false) as Label
	_semak(tajuk != null and tajuk.text == "Select Character" and btn_back != null and btn_back.text == "Back",
		"M3: tajuk Select Character dan butang Back di bawah skrin")
	_semak(select.get_global_rect().size.x >= viewport.x - 2.0
		and select.get_global_rect().size.y >= viewport.y - 2.0
		and btn_back.get_global_rect().end.y <= viewport.y + 0.5,
		"M4: panel Select Character penuh skrin dan Back muat dalam skrin (%s, viewport %s)"
		% [str(select.get_global_rect()), str(viewport)])
	# Akaun baharu: 3 slot kosong dengan "Create New Character".
	var semua_kosong := true
	for i in range(3):
		var kad := select.find_child("Slot%d" % i, true, false)
		if kad == null:
			semua_kosong = false
			continue
		var btn_c := kad.find_child("ButangCipta", true, false) as Button
		if btn_c == null or btn_c.text != "Create New Character" \
				or kad.find_child("Nama", true, false) != null \
				or kad.find_child("ButangPilih", true, false) != null:
			semua_kosong = false
	_semak(semua_kosong, "M5: akaun baharu papar 3 slot kosong 'Create New Character'")
	# Susun atur kad: 3 kad menegak tidak bertindih dan dalam panel.
	var r0: Rect2 = (select.find_child("Slot0", true, false) as Control).get_global_rect()
	var r1: Rect2 = (select.find_child("Slot1", true, false) as Control).get_global_rect()
	var r2: Rect2 = (select.find_child("Slot2", true, false) as Control).get_global_rect()
	_semak(r0.end.y <= r1.position.y + 0.5 and r1.end.y <= r2.position.y + 0.5
		and r2.end.y <= btn_back.get_global_rect().position.y + 0.5,
		"M6: 3 kad menegak tersusun tanpa bertindih di atas Back")

	# Slot 0: tekan slot kosong -> PlayerCreation -> Confirm simpan ke server.
	var nama_1 := "Bintang" + _suffix + "A"
	var nama_2 := "Bintang" + _suffix + "B"
	var nama_3 := "Bintang" + _suffix + "C"
	var ok_1 := await _cipta_di_slot(menu, select, 0, nama_1, "perempuan", 3, 5, 88)
	_semak(ok_1, "M7: tekan slot kosong buka PlayerCreation; Confirm simpan karakter ke slot 0")
	if not ok_1:
		return
	_semak_kad(select, 0, nama_1, "perempuan", 3, 5, 88, "M8")
	# Slot 1: nama pendua (huruf kecil) ditolak server; mesej minta nama lain.
	var btn_cipta_1 := (select.find_child("Slot1", true, false) as Control).find_child("ButangCipta", true, false) as Button
	btn_cipta_1.pressed.emit()
	await get_tree().process_frame
	var cipta_dup := menu.get_node_or_null("PlayerCreationSelect") as Control
	_semak(cipta_dup != null and cipta_dup.visible, "M9a: slot kosong kedua buka PlayerCreation sedia ada")
	if cipta_dup != null:
		var input_dup := cipta_dup.get("_input_nama") as LineEdit
		input_dup.text = nama_1.to_lower()
		cipta_dup.call("_on_popup_ya")
	var ditolak := await _tunggu_sehingga(5000, func():
		return ralat != null and ralat.text.to_lower().contains("already exists") \
			and menu.get_node_or_null("PlayerCreationSelect") == null)
	if not ditolak:
		ralat = select.find_child("Ralat", true, false) as Label
		ditolak = ralat != null and ralat.text.to_lower().contains("already exists")
	var teks_ralat := ralat.text.to_lower() if ralat != null else ""
	_semak(ditolak and teks_ralat.contains("another name")
		and typeof(NetworkManager.karakter_tersimpan[1]) != TYPE_DICTIONARY
		and (select.find_child("Slot1", true, false) as Control).find_child("ButangCipta", true, false) != null,
		"M9: nama pendua ditolak server, mesej minta nama lain, slot kekal kosong (%s)" % teks_ralat)

	# Isi slot 1 dan 2, kemudian pastikan tiada slot kosong lagi (had 3).
	var ok_2 := await _cipta_di_slot(menu, select, 1, nama_2, "lelaki", 2, 4, 30)
	var ok_3 := await _cipta_di_slot(menu, select, 2, nama_3, "perempuan", 1, 1, 97)
	_semak(ok_2 and ok_3, "M10: cipta karakter slot 1 dan slot 2 berjaya")
	if not (ok_2 and ok_3):
		return
	_semak_kad(select, 1, nama_2, "lelaki", 2, 4, 30, "M11")
	_semak_kad(select, 2, nama_3, "perempuan", 1, 1, 97, "M12")
	_semak(select.find_child("ButangCipta", true, false) == null,
		"M13: semua 3 slot berisi, tiada lagi pilihan Create New Character")

	# Back di bawah skrin: putus sambungan dan kembali ke skrin Connect.
	btn_back.pressed.emit()
	await _tunggu(200)
	_semak(not select.visible and hal_mp.visible and NetworkManager.socket == null
		and not NetworkManager.is_ready and input_email.text == emel,
		"M14: Back kembali ke skrin email + Connect, putus sambungan dan medan kekal")

	# Sambung semula: senarai 3 karakter dimuat semula dari server.
	btn_sambung.pressed.emit()
	var ada_select2 := await _tunggu_sehingga(8000, func():
		var sel := _menu_select(menu)
		return sel != null and sel.visible and NetworkManager.karakter_senarai_diterima \
			and NetworkManager.is_ready)
	_semak(ada_select2, "M15: sambung semula berjaya ke skrin Select Character")
	if not ada_select2:
		return
	select = _menu_select(menu)
	await _tunggu(120)
	var nama_semula: Array = []
	var gender_semula: Array = []
	for i in range(3):
		var kad := select.find_child("Slot%d" % i, true, false)
		var ln := kad.find_child("Nama", true, false) as Label if kad != null else null
		var lj := kad.find_child("Jantina", true, false) as Label if kad != null else null
		nama_semula.append(ln.text if ln != null else "")
		gender_semula.append(lj.text if lj != null else "")
	_semak(nama_semula == [nama_1, nama_2, nama_3]
		and gender_semula == ["Female", "Male", "Female"],
		"M16: senarai 3 karakter dimuat semula selepas Back + Connect (%s | %s)"
		% [str(nama_semula), str(gender_semula)])
	_semak_kad(select, 1, nama_2, "lelaki", 2, 4, 30, "M17")

	# Tekan Select pada slot 1 -> masuk MP dengan karakter slot 1.
	_world_terakhir = {}
	var btn_pilih_1 := (select.find_child("Slot1", true, false) as Control).find_child("ButangPilih", true, false) as Button
	btn_pilih_1.pressed.emit()
	var masuk := await _tunggu_sehingga(15000, func():
		var cs := get_tree().current_scene
		return cs != null and cs.scene_file_path == "res://scene/level_3/level_3.tscn")
	_semak(masuk, "M18: tekan slot berisi masuk level MP")
	if not masuk:
		return
	await _tunggu(500)
	var level := get_tree().current_scene
	_semak(NetworkManager.aktif and str(NetworkManager.nama) == nama_2
		and str(NetworkManager.karakter_aktif.get("nama_pemain", "")) == nama_2
		and str(NetworkManager.karakter_aktif.get("jantina", "")) == "lelaki"
		and int(NetworkManager.karakter_aktif.get("gaya_rambut", 0)) == 30
		and int(NetworkManager.karakter_aktif.get("warna_kulit", -1)) == 2
		and int(NetworkManager.karakter_aktif.get("warna_rambut", -1)) == 4,
		"M19: MP guna nama dan profil karakter yang dipilih (%s)" % str(NetworkManager.karakter_aktif))
	var pemain: Node2D = null
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and p.get_meta("local", false):
			pemain = p
			break
	var profil_pemain_ok := false
	if pemain != null:
		profil_pemain_ok = str(pemain.get_meta("nama_pemain", "")) == nama_2 \
			and str(pemain.get_meta("jantina", "")) == "lelaki" \
			and int(pemain.get_meta("warna_kulit", -1)) == 2 \
			and int(pemain.get_meta("warna_rambut", -1)) == 4 \
			and typeof(pemain.get_meta("gaya_rambut", null)) == TYPE_INT \
			and int(pemain.get_meta("gaya_rambut", -1)) == 30
	_semak(pemain != null and profil_pemain_ok,
		"M20: pemain MP tempatan guna logik profil SP yang sama (nama/jantina/gaya/warna)")
	var self_id := str(NetworkManager.user_id)
	var world_ok := await _tunggu_sehingga(4000, func():
		if not _world_terakhir.has(self_id):
			return false
		var saya: Dictionary = _world_terakhir[self_id]
		return str(saya.get("nama", "")) == nama_2 and str(saya.get("jantina", "")) == "lelaki" \
			and int(saya.get("gaya_rambut", 0)) == 30 and int(saya.get("warna_kulit", -1)) == 2 \
			and int(saya.get("warna_rambut", -1)) == 4)
	_semak(world_ok, "M21: server siarkan nama/profil karakter dipilih kepada klien lain")
	NetworkManager.putuskan()
	await _tunggu(100)
	if level != null and is_instance_valid(level):
		level.queue_free()
	await _tunggu(80)

func current_scene_is_menu() -> bool:
	var cs := get_tree().current_scene
	return cs != null and cs.scene_file_path == "res://scene/main_menu/main_menu.tscn"

func _jalan() -> void:
	await _tunggu(60)
	await _uji_server_raw()
	await _uji_menu_flow()
	NetworkManager.putuskan()
	await _tunggu(80)
	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
