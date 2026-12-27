extends Node

## Pemerhati ujian putus klien MP + sambung manual.

var lulus: bool = true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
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

func _menu_semasa() -> Node:
	var cs := get_tree().current_scene
	if cs != null and cs.scene_file_path == "res://scene/main_menu/main_menu.tscn":
		return cs
	return null

func _buka_halaman_mp(menu: Node) -> void:
	var btn: Button = menu.get_node_or_null("UIRoot/HalamanMenu/PanelLatar/Kotak/Multiplayer") as Button
	if btn != null:
		btn.pressed.emit()

func _input_mp(menu: Node, nama: String, email: String) -> void:
	var input_nama: LineEdit = menu.get_node("UIRoot/HalamanMultiplayer/Panel/Isi/InputNama")
	var input_email: LineEdit = menu.get_node("UIRoot/HalamanMultiplayer/Panel/Isi/InputEmail")
	input_nama.text = nama
	input_email.text = email

func _tekan_sambung(menu: Node) -> void:
	(menu.get_node("UIRoot/HalamanMultiplayer/Panel/Isi/Sambung") as Button).pressed.emit()

func _jalan() -> void:
	# Simpan identiti palsu lama untuk pastikan menu isi semula tanpa auto connect.
	var cfg := ConfigFile.new()
	cfg.set_value("multiplayer", "nama", "AutoLama")
	cfg.set_value("multiplayer", "email", "auto.lama@shootingstar.test")
	cfg.save("user://multiplayer_identiti.cfg")

	# 1) Buka menu, halaman Multiplayer isi identiti tersimpan dan tiada auto connect.
	get_tree().change_scene_to_file("res://scene/main_menu/main_menu.tscn")
	var ada_menu := await _tunggu_sehingga(5000, func(): return _menu_semasa() != null)
	_semak(ada_menu, "MPM0: main_menu terbuka")
	if not ada_menu:
		await _selesai()
		return
	var menu := _menu_semasa()
	_buka_halaman_mp(menu)
	await get_tree().process_frame
	var halaman: Control = menu.get_node("UIRoot/HalamanMultiplayer")
	var input_nama: LineEdit = menu.get_node("UIRoot/HalamanMultiplayer/Panel/Isi/InputNama")
	var input_email: LineEdit = menu.get_node("UIRoot/HalamanMultiplayer/Panel/Isi/InputEmail")
	var label_status: Label = menu.get_node("UIRoot/HalamanMultiplayer/Panel/Isi/Status")
	_semak(halaman.visible and input_nama.text == "AutoLama"
		and input_email.text == "auto.lama@shootingstar.test",
		"MPM1: halaman Multiplayer isi semula nama/email tersimpan")
	await _tunggu(700)
	_semak(input_nama.text == "AutoLama" and input_email.text == "auto.lama@shootingstar.test",
		"MPM2: medan kekal terisi tetapi tiada auto connect")
	_semak(NetworkManager.socket == null and not NetworkManager.is_ready,
		"MPM3: tiada sambungan automatik bila halaman dibuka")

	# 2) Tekan Connect kosong tidak menyambung; kena taip nama dan email.
	input_nama.text = ""
	input_email.text = ""
	_tekan_sambung(menu)
	await get_tree().process_frame
	_semak(NetworkManager.socket == null and label_status.text == "Enter your name",
		"MPM4: Connect tanpa isi ditolak (status: %s)" % label_status.text)

	# 3) Sambung manual dengan nama dan email ditaip sendiri.
	_input_mp(menu, "PutusManual", "putus.manual1@shootingstar.test")
	_tekan_sambung(menu)
	var dapat := await _tunggu_sehingga(8000, func(): return NetworkManager.is_ready and NetworkManager.init_diterima)
	_semak(dapat, "MPM5: sambung manual berjaya ke server MP")
	if not dapat:
		await _selesai()
		return
	_semak(NetworkManager.email == "putus.manual1@shootingstar.test" and NetworkManager.user_id != "",
		"MPM6: server terima email manual dan beri id (%s)" % NetworkManager.user_id)
	_semak(is_equal_approx(float(NetworkManager.masa_grace_putus), 30.0),
		"MPM7: server masih hantar grace 30 saat (%.1f)" % float(NetworkManager.masa_grace_putus))
	var sesi_awal := int(NetworkManager.get("_sesi_sambungan"))

	# Selepas Connect berjaya, skrin Select Character 3 slot dipaparkan dahulu.
	var ada_select := await _tunggu_sehingga(6000, func():
		var m := _menu_semasa()
		if m == null:
			return false
		var sel := m.get_node_or_null("UIRoot/HalamanSelectCharacter") as Control
		return sel != null and sel.visible and NetworkManager.karakter_senarai_diterima)
	_semak(ada_select, "MPM7b: skrin Select Character terbuka selepas Connect")
	if not ada_select:
		await _selesai()
		return
	var menu_semasa := _menu_semasa()
	var select := menu_semasa.get_node("UIRoot/HalamanSelectCharacter") as Control
	var slot_pilih := -1
	for i in range(3):
		if typeof(NetworkManager.karakter_tersimpan[i]) == TYPE_DICTIONARY:
			slot_pilih = i
			break
	if slot_pilih < 0:
		NetworkManager.cipta_karakter(0, {
			"nama_pemain": "PutusSatu", "jantina": "lelaki",
			"warna_kulit": 1, "warna_rambut": 2, "gaya_rambut": 30,
		})
		await _tunggu_sehingga(3000, func(): return typeof(NetworkManager.karakter_tersimpan[0]) == TYPE_DICTIONARY)
		slot_pilih = 0
	_semak(slot_pilih >= 0 and typeof(NetworkManager.karakter_tersimpan[slot_pilih]) == TYPE_DICTIONARY,
		"MPM7c: akaun ada karakter untuk dipilih (slot %d)" % slot_pilih)
	if slot_pilih < 0:
		await _selesai()
		return
	select.emit_signal("pilih_diminta", slot_pilih)

	# Tunggu level MP dimuatkan selepas karakter dipilih.
	var ada_level := await _tunggu_sehingga(8000, func():
		var cs := get_tree().current_scene
		return cs != null and cs.scene_file_path == "res://scene/level_3/level_3.tscn")
	_semak(ada_level, "MPM8: level MP terbuka selepas pilih karakter")
	if not ada_level:
		await _selesai()
		return
	await _tunggu(1200)
	var level := get_tree().current_scene
	var mw := level.get_node_or_null("MultiplayerWorld")

	# 4) Putus: popup sedia ada mesti serta-merta, tiada cubaan sambung semula.
	var bil_init := 0
	var t_putus := Time.get_ticks_msec()
	NetworkManager._putus_paksa("uji putus klien")
	var ada_notis := await _tunggu_sehingga(1200, func(): return mw != null and mw.has_node("NotisTerputus"))
	var lewat := Time.get_ticks_msec() - t_putus if ada_notis else -1
	_semak(ada_notis and lewat <= 1000, "MPM9: popup CONNECTION LOST keluar serta-merta (%dms)" % lewat)
	var notis: Node = mw.get_node_or_null("NotisTerputus") if mw != null else null
	var btn_menu: Button = notis.find_child("ButangMenu", true, false) as Button if notis != null else null
	var tajuk: Label = notis.find_child("Tajuk", true, false) as Label if notis != null else null
	var mesej: Label = notis.find_child("Mesej", true, false) as Label if notis != null else null
	_semak(tajuk != null and tajuk.text == "CONNECTION LOST"
		and mesej != null and mesej.text == "Your connection to the server was lost.\nGo back to the menu to connect again."
		and btn_menu != null and btn_menu.text == "Back to Menu",
		"MPM10: rupa dan teks popup disconnect kekal")
	_semak(mw != null and mw.get("_sambung_semula_aktif") == null,
		"MPM11: logik auto-reconnect sudah tiada pada klien")
	await _tunggu(1600)
	_semak(NetworkManager.socket == null and not bool(NetworkManager.get("_menyambung")),
		"MPM12: tiada cubaan sambung semula automatik selepas putus")
	_semak(int(NetworkManager.get("_sesi_sambungan")) == sesi_awal,
		"MPM13: connect_server tidak dipanggil semula secara automatik")

	# 5) Back to Menu, buka Multiplayer semula: medan isi nama terakhir yang berjaya connect, tiada auto connect.
	if btn_menu != null:
		btn_menu.pressed.emit()
	var balik_menu := await _tunggu_sehingga(5000, func(): return _menu_semasa() != null)
	_semak(balik_menu, "MPM14: Back to Menu kembali ke main_menu")
	if not balik_menu:
		await _selesai()
		return
	menu = _menu_semasa()
	_buka_halaman_mp(menu)
	await get_tree().process_frame
	input_nama = menu.get_node("UIRoot/HalamanMultiplayer/Panel/Isi/InputNama")
	input_email = menu.get_node("UIRoot/HalamanMultiplayer/Panel/Isi/InputEmail")
	label_status = menu.get_node("UIRoot/HalamanMultiplayer/Panel/Isi/Status")
	_semak(input_nama.text == "PutusManual" and input_email.text == "putus.manual1@shootingstar.test",
		"MPM15: medan isi semula nama/email sambungan berjaya terakhir")
	await _tunggu(900)
	_semak(input_nama.text == "PutusManual" and input_email.text == "putus.manual1@shootingstar.test"
		and NetworkManager.socket == null and int(NetworkManager.get("_sesi_sambungan")) == sesi_awal,
		"MPM16: tiada auto connect balik selepas putus")

	# 6) Sambung manual kali kedua dengan taip semula.
	_input_mp(menu, "PutusManual2", "putus.manual2@shootingstar.test")
	_tekan_sambung(menu)
	var dapat2 := await _tunggu_sehingga(8000, func(): return NetworkManager.is_ready and NetworkManager.init_diterima)
	_semak(dapat2 and NetworkManager.email == "putus.manual2@shootingstar.test"
		and int(NetworkManager.get("_sesi_sambungan")) == sesi_awal + 1,
		"MPM17: sambung manual kedua berjaya dengan email baharu (%s)" % NetworkManager.email)
	NetworkManager.putuskan()
	await _selesai()

func _selesai() -> void:
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
