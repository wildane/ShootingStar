extends Node2D

## Ujian tetapan bunyi klien: bahagian Sound dalam menu Settings (SP/MP).
## - Slider tengah 100% = aras asal; naik/turun mengubah bas Music/SFX.
## - Off senyap (bas dimute), On pulih ikut slider.
## - Nilai disimpan dan kekal selepas tutup/buka semula serta muat semula.
## - Semua pemain bunyi Sfx dihalakan ke bas yang betul; UI lain kekal.

const MENU := preload("res://scene/main_menu/main_menu.tscn")
const SAVE_MENU := preload("res://scene/ui/SaveMenu.gd")
const FAIL_TETAPAN := "user://audio_settings.cfg"
const BUS_MUZIK := &"Music"
const BUS_SFX := &"SFX"

var lulus: bool = true
var mp_mode: bool = false
var _ada_backup: bool = false
var _backup: String = ""
var _menu: Node = null
var _sm: Node = null
var _pemain_uji: Node2D = null


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp" or arg == "--mp":
			mp_mode = true
	NetworkManager.aktif = mp_mode
	NetworkManager.is_ready = false
	NetworkManager.mod_server = false
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu_frame(n: int = 1) -> void:
	for i in n:
		await get_tree().process_frame


func _dekat(a: float, b: float, toleransi: float = 0.02) -> bool:
	return absf(a - b) <= toleransi


func _indeks_bus(nama: StringName) -> int:
	return AudioServer.get_bus_index(nama)


func _db_bus(nama: StringName) -> float:
	var idx := _indeks_bus(nama)
	return AudioServer.get_bus_volume_db(idx) if idx >= 0 else -999.0


func _mute_bus(nama: StringName) -> bool:
	var idx := _indeks_bus(nama)
	return AudioServer.is_bus_mute(idx) if idx >= 0 else false


## Gandaan amplitud berkesan (0 bila dimute).
func _gain_bus(nama: StringName) -> float:
	if _indeks_bus(nama) < 0 or _mute_bus(nama):
		return 0.0
	return db_to_linear(_db_bus(nama))


func _sedia_tetapan() -> void:
	_ada_backup = FileAccess.file_exists(FAIL_TETAPAN)
	if _ada_backup:
		var f := FileAccess.open(FAIL_TETAPAN, FileAccess.READ)
		if f != null:
			_backup = f.get_as_text()
			f.close()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FAIL_TETAPAN))
	Sfx.muat_tetapan_audio()


func _pulih_tetapan() -> void:
	if _ada_backup:
		var f := FileAccess.open(FAIL_TETAPAN, FileAccess.WRITE)
		if f != null:
			f.store_string(_backup)
			f.close()
	elif FileAccess.file_exists(FAIL_TETAPAN):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FAIL_TETAPAN))
	Sfx.muat_tetapan_audio()


func _cari_butang_teks(akar: Node, teks: String) -> Button:
	for n in akar.find_children("*", "Button", true, false):
		var b := n as Button
		if b != null and b.text == teks and b.is_visible_in_tree():
			return b
	return null


func _semak_bus_pemain(akar_sfx: Node) -> bool:
	var ok: bool = true
	var pemain: Dictionary = Sfx.get("_pemain")
	for nama in pemain.keys():
		for p in (pemain[nama] as Array):
			var pl := p as AudioStreamPlayer
			if pl == null or pl.bus != BUS_SFX:
				ok = false
				print("  bus salah (SFX): ", nama)
	var p2d: Array = Sfx.get("_pemain_2d")
	for p in p2d:
		var pl2 := p as AudioStreamPlayer2D
		if pl2 == null or pl2.bus != BUS_SFX:
			ok = false
			print("  bus salah (2D SFX)")
	var gelung: Dictionary = Sfx.get("_gelung")
	for k in gelung.keys():
		var ent = gelung[k]
		if ent is Dictionary and ent.get("pemain") is Node:
			if (ent.get("pemain") as Node).get("bus") != BUS_SFX:
				ok = false
				print("  bus salah (gelung): ", str(k))
	var proc = Sfx.get("_pemain_perabot_proses")
	if proc is AudioStreamPlayer and (proc as AudioStreamPlayer).bus != BUS_SFX:
		ok = false
	var prog = Sfx.get("_pemain_craft_progres")
	if prog is AudioStreamPlayer and (prog as AudioStreamPlayer).bus != BUS_SFX:
		ok = false
	var amb := Sfx.get("_ambien") as AudioStreamPlayer
	var muz := Sfx.get("_muzik_lawan") as AudioStreamPlayer
	if amb == null or amb.bus != BUS_MUZIK or muz == null or muz.bus != BUS_MUZIK:
		ok = false
		print("  bus salah (Music)")
	return ok


func _jalan() -> void:
	await _tunggu_frame(3)
	_sedia_tetapan()
	var idx_muzik := _indeks_bus(BUS_MUZIK)
	var idx_sfx := _indeks_bus(BUS_SFX)
	_semak(idx_muzik >= 0 and idx_sfx >= 0, "A1: bas Music dan SFX wujud")

	# Pemain ujian untuk bunyi berposisi (mob/harvest).
	_pemain_uji = Node2D.new()
	_pemain_uji.add_to_group("Player")
	_pemain_uji.set_meta("local", true)
	add_child(_pemain_uji)
	await _tunggu_frame(1)
	Sfx.mainkan("klik", -7.0)
	Sfx.mainkan("craft_tekan", -6.0)
	Sfx.mainkan_di("tembakan", _pemain_uji.global_position, -6.0)
	Sfx.mula_gelung("uji_tetapan", "mining_drill", _pemain_uji.global_position, -5.0)
	await _tunggu_frame(1)

	var amb := Sfx.get("_ambien") as AudioStreamPlayer
	var muz := Sfx.get("_muzik_lawan") as AudioStreamPlayer
	_semak(amb != null and muz != null, "A2: pemain ambient dan muzik lawan wujud")
	if amb != null:
		_semak(_dekat(amb.volume_db, -13.0, 0.001),
			"A3: aras asal ambient kekal -13.0 dB (%.2f)" % amb.volume_db)
	if muz != null:
		_semak(_dekat(muz.volume_db, -19.7, 0.001),
			"A3b: aras asal muzik lawan kekal -19.7 dB (%.2f)" % muz.volume_db)
	_semak(_semak_bus_pemain(Sfx),
		"A4: semua SFX (UI/mob/perabot/harvest) guna bas SFX; ambient/muzik guna bas Music")

	var amb_asal := amb.volume_db if amb != null else 0.0
	var muz_asal := muz.volume_db if muz != null else 0.0
	var klik_arr: Array = (Sfx.get("_pemain") as Dictionary).get("klik", []) as Array
	var klik_pemain := klik_arr[0] as AudioStreamPlayer if not klik_arr.is_empty() else null
	var klik_asal := klik_pemain.volume_db if klik_pemain != null else 0.0
	if not _semak_default(idx_muzik, idx_sfx, klik_asal):
		await _selesai()
		return
	if not (await _semak_ui_menu()):
		await _selesai()
		return
	await _semak_savemenu()
	await _semak_audio_pulih()
	_semak(_dekat(amb.volume_db if amb != null else 0.0, amb_asal, 0.001)
			and _dekat(muz.volume_db if muz != null else 0.0, muz_asal, 0.001)
			and _dekat(klik_pemain.volume_db if klik_pemain != null else 0.0, klik_asal, 0.001),
		"E3: volume_db asal setiap pemain tidak berubah oleh slider")
	await _selesai()


func _semak_default(idx_muzik: int, idx_sfx: int, klik_asal: float) -> bool:
	_semak(Sfx.muzik_nyala() and Sfx.sfx_nyala()
			and _dekat(Sfx.peratus_muzik(), 100.0, 0.001)
			and _dekat(Sfx.peratus_sfx(), 100.0, 0.001),
		"A5: tetapan lalai On, 100% (tengah)")
	_semak(_dekat(_db_bus(BUS_MUZIK), 0.0) and _dekat(_db_bus(BUS_SFX), 0.0)
			and not AudioServer.is_bus_mute(idx_muzik) and not AudioServer.is_bus_mute(idx_sfx),
		"A6: bas lalai 0 dB (100% = aras asal) dan tidak dimute")
	_semak(_dekat(_gain_bus(BUS_MUZIK), 1.0, 0.001) and _dekat(_gain_bus(BUS_SFX), 1.0, 0.001),
		"A7: gandaan lalai 1.0 untuk Music dan SFX")
	return true


func _semak_ui_menu() -> bool:
	_menu = MENU.instantiate()
	add_child(_menu)
	await _tunggu_frame(3)
	var kotak := _menu.get_node_or_null("UIRoot/HalamanMenu/PanelLatar/Kotak") as Control
	var btn_set := kotak.get_node_or_null("Settings") as Button if kotak != null else null
	_semak(btn_set != null and btn_set.text == "Settings" and btn_set.is_visible_in_tree(),
		"B1: main menu ada butang Settings (English)")
	var asal_ok := true
	for nama in ["Teruskan", "PermainanBaru", "Muat", "Multiplayer"]:
		var b := kotak.get_node_or_null(nama) as Button if kotak != null else null
		if b == null or not b.is_visible_in_tree():
			asal_ok = false
	_semak(asal_ok, "B1b: butang main menu sedia ada kekal kelihatan")
	if btn_set == null:
		return false
	btn_set.pressed.emit()
	await _tunggu_frame(3)
	var halaman := _menu.find_child("HalamanTetapan", true, false) as Control
	var panel := _menu.find_child("SettingsPanel", true, false) as Control
	_semak(halaman != null and halaman.visible and panel != null and panel.is_visible_in_tree(),
		"B2: butang Settings membuka halaman Settings")
	if panel == null:
		return false
	var label_m := panel.find_child("LabelMuzik", true, false) as Label
	var label_s := panel.find_child("LabelSfx", true, false) as Label
	var btn_m := panel.find_child("ButangMuzik", true, false) as Button
	var btn_s := panel.find_child("ButangSfx", true, false) as Button
	var slider_m := panel.find_child("SliderMuzik", true, false) as HSlider
	var slider_s := panel.find_child("SliderSfx", true, false) as HSlider
	var penanda_m := panel.find_child("PenandaMuzik", true, false) as Control
	var penanda_s := panel.find_child("PenandaSfx", true, false) as Control
	var kembali := panel.find_child("ButangKembali", true, false) as Button
	var tajuk := panel.find_child("TajukSettings", true, false) as Label
	var bahagian := panel.find_child("TajukSound", true, false) as Label
	_semak(label_m != null and label_m.text == "Ambient Music"
			and label_s != null and label_s.text == "Sound Effects",
		"B3: label sliders English (Ambient Music / Sound Effects)")
	_semak(btn_m != null and btn_m.text == "On" and btn_s != null and btn_s.text == "On"
			and kembali != null and kembali.text == "Back"
			and tajuk != null and tajuk.text == "SETTINGS"
			and bahagian != null and bahagian.text == "SOUND",
		"B4: butang On/Off, SETTINGS, SOUND dan Back dalam English")
	_semak(slider_m != null and slider_s != null
			and _dekat(slider_m.min_value, 0.0, 0.001) and _dekat(slider_m.max_value, 200.0, 0.001)
			and _dekat(slider_m.value, 100.0, 0.001) and _dekat(slider_s.value, 100.0, 0.001),
		"B5: kedua slider mula di tengah 100% (julat 0..200%)")
	_semak(penanda_m != null and penanda_s != null and penanda_m.is_visible_in_tree()
			and penanda_s.is_visible_in_tree()
			and penanda_m.mouse_filter == Control.MOUSE_FILTER_IGNORE
			and penanda_s.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"B6: penanda tengah slider wujud dan jelas")
	if slider_m != null and penanda_m != null:
		var cx_slider: float = slider_m.get_global_rect().get_center().x
		var cx_penanda: float = penanda_m.get_global_rect().get_center().x
		_semak(_dekat(cx_slider, cx_penanda, 1.0),
			"B6b: penanda berada di tengah slider (%.1f vs %.1f)" % [cx_slider, cx_penanda])
	if slider_m == null or slider_s == null or btn_m == null or btn_s == null:
		return false

	# Naik/turun dari default: 150% dan 50% mengubah gandaan bas dengan betul.
	slider_m.value = 150.0
	await _tunggu_frame(1)
	_semak(_dekat(Sfx.peratus_muzik(), 150.0, 0.001)
			and _dekat(_db_bus(BUS_MUZIK), linear_to_db(1.5)) and _dekat(_gain_bus(BUS_MUZIK), 1.5, 0.001)
			and not _mute_bus(BUS_MUZIK),
		"C1: Ambient Music 150%% naik ke %.2f dB (gandaan %.2f)" % [_db_bus(BUS_MUZIK), _gain_bus(BUS_MUZIK)])
	slider_s.value = 50.0
	await _tunggu_frame(1)
	_semak(_dekat(Sfx.peratus_sfx(), 50.0, 0.001)
			and _dekat(_db_bus(BUS_SFX), linear_to_db(0.5)) and _dekat(_gain_bus(BUS_SFX), 0.5, 0.001),
		"C2: Sound Effects 50%% turun ke %.2f dB (gandaan %.2f)" % [_db_bus(BUS_SFX), _gain_bus(BUS_SFX)])
	slider_m.value = 200.0
	await _tunggu_frame(1)
	_semak(_dekat(_gain_bus(BUS_MUZIK), 2.0, 0.001) and _dekat(_db_bus(BUS_MUZIK), linear_to_db(2.0)),
		"C3: slider boleh naik ke 200% (gandaan 2.0)")
	var nilai_m := panel.find_child("NilaiMuzik", true, false) as Label
	_semak(nilai_m != null and nilai_m.text == "200%", "C4: nilai peratus dipaparkan (200%)")

	# Off senyap, On pulih ikut slider semasa.
	slider_m.value = 150.0
	await _tunggu_frame(1)
	btn_m.pressed.emit()
	await _tunggu_frame(1)
	_semak(not Sfx.muzik_nyala() and btn_m.text == "Off" and _mute_bus(BUS_MUZIK)
			and _dekat(_gain_bus(BUS_MUZIK), 0.0, 0.0001)
			and _dekat(_db_bus(BUS_MUZIK), linear_to_db(1.5)),
		"D1: Ambient Music Off = bas Music dimute (senyap)")
	btn_m.pressed.emit()
	await _tunggu_frame(1)
	_semak(Sfx.muzik_nyala() and btn_m.text == "On" and not _mute_bus(BUS_MUZIK)
			and _dekat(_gain_bus(BUS_MUZIK), 1.5, 0.001),
		"D2: Ambient Music On = pulih ikut slider 150%")
	btn_s.pressed.emit()
	await _tunggu_frame(1)
	_semak(not Sfx.sfx_nyala() and btn_s.text == "Off" and _mute_bus(BUS_SFX)
			and _dekat(_gain_bus(BUS_SFX), 0.0, 0.0001),
		"D3: Sound Effects Off = bas SFX dimute (senyap)")
	btn_s.pressed.emit()
	await _tunggu_frame(1)
	_semak(Sfx.sfx_nyala() and btn_s.text == "On" and not _mute_bus(BUS_SFX)
			and _dekat(_gain_bus(BUS_SFX), 0.5, 0.001),
		"D4: Sound Effects On = pulih ikut slider 50%")

	# Nilai akhir untuk ujian simpan: Music 150% Off; SFX 75% On.
	btn_m.pressed.emit()
	slider_s.value = 75.0
	await _tunggu_frame(1)
	_semak(not Sfx.muzik_nyala() and Sfx.sfx_nyala()
			and _dekat(Sfx.peratus_muzik(), 150.0, 0.001)
			and _dekat(Sfx.peratus_sfx(), 75.0, 0.001),
		"D5: tetapan akhir Music 150% Off, SFX 75% On")
	_semak(FileAccess.file_exists(FAIL_TETAPAN), "D6: fail tetapan audio disimpan")
	var cfg := ConfigFile.new()
	var muat_ok: bool = cfg.load(FAIL_TETAPAN) == OK
	_semak(muat_ok
			and bool(cfg.get_value("sound", "ambient_music_on", true)) == false
			and _dekat(float(cfg.get_value("sound", "ambient_music_volume", 0.0)), 150.0, 0.001)
			and bool(cfg.get_value("sound", "sound_effects_on", false)) == true
			and _dekat(float(cfg.get_value("sound", "sound_effects_volume", 0.0)), 75.0, 0.001),
		"D7: isi fail tetapan sepadan dengan UI")

	# Tutup Settings (Back) dan buka semula: nilai kekal pada UI.
	kembali.pressed.emit()
	await _tunggu_frame(2)
	var halaman_menu := _menu.find_child("HalamanMenu", true, false) as Control
	_semak(halaman_menu != null and halaman_menu.visible and not halaman.visible,
		"E1: butang Back menutup Settings dan kembali ke menu")
	btn_set.pressed.emit()
	await _tunggu_frame(2)
	_semak(_dekat(slider_m.value, 150.0, 0.001) and btn_m.text == "Off"
			and _dekat(slider_s.value, 75.0, 0.001) and btn_s.text == "On",
		"E2: nilai slider dan On/Off kekal selepas tutup/buka semula menu")
	return true


func _semak_savemenu() -> void:
	_menu.queue_free()
	await _tunggu_frame(2)
	_sm = SAVE_MENU.new()
	_sm.set("mod_semasa", SAVE_MENU.MOD_MENU)
	add_child(_sm)
	await _tunggu_frame(3)
	var hub := _sm.get("_hub") as VBoxContainer
	var btn_set := _cari_butang_teks(hub, "Settings")
	_semak(btn_set != null, "F1: menu dalam game (MENU) ada butang Settings")
	var lain_ok := true
	var senarai := ["Resume", "Main Menu", "Server Info"] if mp_mode else [
		"Save Game", "Load Game", "Reset Tutorial", "New Game", "Resume", "Main Menu"]
	for nama in senarai:
		if _cari_butang_teks(hub, nama) == null:
			lain_ok = false
			print("  butang hub hilang: ", nama)
	_semak(lain_ok, "F1b: butang menu dalam game sedia ada kekal")
	if btn_set == null:
		return
	btn_set.pressed.emit()
	await _tunggu_frame(2)
	var tetapan := _sm.get("_tetapan") as Control
	_semak(tetapan != null and tetapan.visible and not hub.is_visible_in_tree(),
		"F2: butang Settings dalam MENU membuka halaman Settings")
	if tetapan == null:
		return
	var slider_m := tetapan.find_child("SliderMuzik", true, false) as HSlider
	var slider_s := tetapan.find_child("SliderSfx", true, false) as HSlider
	var btn_m := tetapan.find_child("ButangMuzik", true, false) as Button
	var btn_s := tetapan.find_child("ButangSfx", true, false) as Button
	_semak(slider_m != null and slider_s != null
			and _dekat(slider_m.value, 150.0, 0.001) and btn_m != null and btn_m.text == "Off"
			and _dekat(slider_s.value, 75.0, 0.001) and btn_s != null and btn_s.text == "On",
		"F3: Settings dalam game memaparkan nilai tersimpan (150% Off / 75% On)")
	var kembali := tetapan.find_child("ButangKembali", true, false) as Button
	if kembali != null:
		kembali.pressed.emit()
		await _tunggu_frame(2)
	_semak(hub.is_visible_in_tree() and not tetapan.visible,
		"F4: Back dalam Settings kembali ke hub MENU")
	if btn_set != null and btn_set.is_visible_in_tree():
		btn_set.pressed.emit()
		await _tunggu_frame(2)
		_semak(tetapan.visible, "F5: Settings boleh dibuka semula")
		_semak(bool(_sm.call("kembali_dari_tetapan")) and hub.is_visible_in_tree(),
			"F6: laluan Esc kembali dari Settings ke hub")
	_sm.queue_free()
	await _tunggu_frame(2)


func _semak_audio_pulih() -> void:
	# Tiru mula semula proses: ubah nilai dalam memori tanpa simpan, kemudian
	# muat semula tetapan dari fail seperti Sfx._ready semasa main semula.
	Sfx.set("_muzik_peratus", 100.0)
	Sfx.set("_sfx_peratus", 100.0)
	Sfx.set("_muzik_nyala", true)
	Sfx.set("_sfx_nyala", true)
	Sfx.muat_tetapan_audio()
	_semak(not Sfx.muzik_nyala() and Sfx.sfx_nyala()
			and _dekat(Sfx.peratus_muzik(), 150.0, 0.001)
			and _dekat(Sfx.peratus_sfx(), 75.0, 0.001),
		"G1: nilai kekal selepas muat semula (main semula)")
	_semak(_mute_bus(BUS_MUZIK) and not _mute_bus(BUS_SFX)
			and _dekat(_db_bus(BUS_MUZIK), linear_to_db(1.5))
			and _dekat(_db_bus(BUS_SFX), linear_to_db(0.75)),
		"G2: bas audio dipakai semula dengan nilai tersimpan")


func _selesai() -> void:
	if _menu != null and is_instance_valid(_menu):
		_menu.queue_free()
	if _sm != null and is_instance_valid(_sm):
		_sm.queue_free()
	if _pemain_uji != null and is_instance_valid(_pemain_uji):
		_pemain_uji.queue_free()
	Sfx.henti_gelung("uji_tetapan")
	_pulih_tetapan()
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
