extends Node2D

## Ujian headless inset safe area HUD atas:
## - Desktop/web/Android tanpa notch: inset 0, offset HUD kekal asal.
## - iPhone ber-notch: inset atas (unit logik) menurunkan label FPS/CPU/Mem,
##   butang bina, dan bar HP/tenaga/berat HUD dengan jumlah yang sama.
## - Saiz dan offset lain tidak berubah.
## Jalankan dengan `-- --mod=mp` untuk semak HUD kongsi dalam MP.

const SafeArea := preload("res://scene/ui/SafeArea.gd")
const SelectCharacterRef := preload("res://scene/ui/SelectCharacter.gd")
const INSET_ATAS_UJI: float = 33.75
const INSET_BAWAH_UJI: float = 24.41
const NOTCH_PIKSEL: float = 47.0
const NOTCH_BAWAH_PIKSEL: float = 34.0
const WIN_SAIZ: Vector2 = Vector2(390.0, 844.0)
const LOGIK_SAIZ: Vector2 = Vector2(280.0, 606.0)
const INSET_JANGKAAN: float = 33.75  # 47 * 606 / 844
const INSET_BAWAH_JANGKAAN: float = 24.41  # 34 * 606 / 844

var lulus: bool = true
var mp_mode: bool = false

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
	if mp_mode:
		NetworkManager.aktif = true
	get_window().size = Vector2i(280, 480)
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _dekat(a: float, b: float) -> bool:
	return absf(a - b) <= 0.01

func _jalan() -> void:
	SafeArea.inset_paksa = -1.0
	SafeArea.inset_bawah_paksa = -1.0
	await get_tree().process_frame

	# 1) Kiraan inset: ada notch vs tiada notch.
	var safe_notch := Rect2(0.0, NOTCH_PIKSEL, WIN_SAIZ.x, WIN_SAIZ.y - NOTCH_PIKSEL)
	var inset := SafeArea.inset_atas_dari(safe_notch, WIN_SAIZ, LOGIK_SAIZ)
	_semak(_dekat(inset, INSET_JANGKAAN),
		"SA1: inset notch dikira dalam unit logik (%.3f)" % inset)
	_semak(_dekat(SafeArea.inset_atas_dari(Rect2(0.0, 0.0, 1280.0, 720.0),
		Vector2(1280.0, 720.0), Vector2(1280.0, 720.0)), 0.0),
		"SA2: desktop/web/Android tanpa notch = inset 0")
	_semak(SafeArea.inset_atas_dari(Rect2(0.0, 0.0, 0.0, 0.0), WIN_SAIZ, LOGIK_SAIZ) == 0.0,
		"SA3: rect safe area kosong = inset 0")
	_semak(SafeArea.inset_atas_dari(safe_notch, Vector2.ZERO, LOGIK_SAIZ) == 0.0,
		"SA4: saiz tetingkap sifar = inset 0")
	var safe_notch_bawah := Rect2(0.0, NOTCH_PIKSEL, WIN_SAIZ.x,
		WIN_SAIZ.y - NOTCH_PIKSEL - NOTCH_BAWAH_PIKSEL)
	_semak(_dekat(SafeArea.inset_bawah_dari(safe_notch_bawah, WIN_SAIZ, LOGIK_SAIZ),
			INSET_BAWAH_JANGKAAN),
		"SA4b: inset bawah (home indicator) dikira dalam unit logik (%.3f)"
		% SafeArea.inset_bawah_dari(safe_notch_bawah, WIN_SAIZ, LOGIK_SAIZ))
	_semak(_dekat(SafeArea.inset_bawah_dari(Rect2(0.0, 0.0, 1280.0, 720.0),
		Vector2(1280.0, 720.0), Vector2(1280.0, 720.0)), 0.0),
		"SA4c: desktop/web/Android tanpa home indicator = inset bawah 0")

	# 2) Peranti semasa (headless desktop) tiada notch.
	_semak(_dekat(SafeArea.inset_atas(), 0.0),
		"SA5: inset_atas() peranti semasa = 0 (%.3f)" % SafeArea.inset_atas())
	_semak(_dekat(SafeArea.inset_bawah(), 0.0),
		"SA5b: inset_bawah() peranti semasa = 0 (%.3f)" % SafeArea.inset_bawah())

	# 3) HUD jalur atas level_3 (FPSLabel + MarginContainer butang bina).
	var lvl_skrip: Script = load("res://scene/level_3/level_3.gd")
	var lvl: Node = lvl_skrip.new()
	var kanvas := CanvasLayer.new()
	kanvas.name = "CanvasLayer"
	lvl.add_child(kanvas)
	var fps := Label.new()
	fps.name = "FPSLabel"
	fps.offset_left = 56.0
	fps.offset_top = 4.0
	fps.offset_right = 276.0
	fps.offset_bottom = 30.0
	kanvas.add_child(fps)
	var margin := MarginContainer.new()
	margin.name = "MarginContainer"
	margin.offset_right = 52.0
	margin.offset_bottom = 88.0
	kanvas.add_child(margin)

	# Tanpa notch: tiada perubahan.
	SafeArea.inset_paksa = 0.0
	lvl.call("_terapkan_safe_area_atas")
	_semak(_dekat(fps.offset_top, 4.0) and _dekat(fps.offset_bottom, 30.0)
		and _dekat(margin.offset_top, 0.0) and _dekat(margin.offset_bottom, 88.0),
		"SA6: inset 0 tidak ubah offset FPSLabel/butang bina")
	_semak(_dekat(fps.offset_left, 56.0) and _dekat(fps.offset_right, 276.0)
		and _dekat(margin.offset_left, 0.0) and _dekat(margin.offset_right, 52.0),
		"SA7: offset kiri/kanan HUD kekal")

	# Ada notch: baris FPS/Ping turun, saiz kekal.
	SafeArea.inset_paksa = INSET_JANGKAAN
	lvl.call("_terapkan_safe_area_atas")
	_semak(_dekat(fps.offset_top, 4.0 + INSET_JANGKAAN)
		and _dekat(fps.offset_bottom, 30.0 + INSET_JANGKAAN),
		"SA8: FPSLabel turun ikut inset dan tinggi kekal (%.2f..%.2f)" % [
			fps.offset_top, fps.offset_bottom])
	_semak(_dekat(margin.offset_top, INSET_JANGKAAN)
		and _dekat(margin.offset_bottom, 88.0 + INSET_JANGKAAN),
		"SA9: butang bina turun ikut inset dan tinggi kekal (%.2f..%.2f)" % [
			margin.offset_top, margin.offset_bottom])
	lvl.free()

	# 4) Bar HP/tenaga/berat atas tengah (PlayerHpHud).
	var hud_skrip: Script = load("res://scene/ui/PlayerHpHud.gd")
	var lapis_hud := CanvasLayer.new()
	add_child(lapis_hud)
	var hud_no_notch := Control.new()
	hud_no_notch.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_no_notch.set_script(hud_skrip)
	SafeArea.inset_paksa = 0.0
	lapis_hud.add_child(hud_no_notch)
	await get_tree().process_frame
	var susunan0 := _cari_hbox(hud_no_notch)
	_semak(susunan0 != null and _dekat(susunan0.offset_top, 6.0)
		and _dekat(susunan0.offset_bottom, 74.0),
		"SA10: inset 0 bar HP/tenaga/berat kekal tinggi dekat atas (6..74)")
	hud_no_notch.free()

	var hud_notch := Control.new()
	hud_notch.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_notch.set_script(hud_skrip)
	SafeArea.inset_paksa = INSET_JANGKAAN
	lapis_hud.add_child(hud_notch)
	await get_tree().process_frame
	var susunan1 := _cari_hbox(hud_notch)
	_semak(susunan1 != null and _dekat(susunan1.offset_top, 6.0 + INSET_JANGKAAN)
		and _dekat(susunan1.offset_bottom, 74.0 + INSET_JANGKAAN),
		"SA11: bar HP/tenaga/berat turun ikut inset (%.2f..%.2f)" % [
			susunan1.offset_top if susunan1 != null else 0.0,
			susunan1.offset_bottom if susunan1 != null else 0.0])
	_semak(susunan1 != null and _dekat(susunan1.offset_left, -55.0)
		and _dekat(susunan1.offset_right, 55.0)
		and _dekat(susunan1.anchor_left, 0.5) and _dekat(susunan1.anchor_right, 0.5)
		and _dekat(susunan1.get_global_rect().get_center().x,
			get_viewport().get_visible_rect().size.x * 0.5),
		"SA12: kumpulan Weight/HP/tenaga berpusat pada skrin (offset simetri)")
	if susunan1 != null:
		var lebar_skrin: float = get_viewport().get_visible_rect().size.x
		_semak(susunan1.get_child_count() == 3
				and susunan1.get_child(0).name == "BarisBerat"
				and susunan1.alignment == BoxContainer.ALIGNMENT_CENTER,
			"SA12b: susunan kiri ke kanan kekal Weight, HP, tenaga dan berpusat")
		var berat := susunan1.get_child(0) as Control
		var hp := susunan1.get_child(1) as Control
		var tenaga := susunan1.get_child(2) as Control
		if berat != null and hp != null and tenaga != null:
			_semak(berat.get_global_rect().position.x < hp.get_global_rect().position.x
					and hp.get_global_rect().position.x < tenaga.get_global_rect().position.x
					and absf(berat.get_global_rect().get_center().y - tenaga.get_global_rect().get_center().y) <= 0.6,
				"SA12c: Weight, HP dan tenaga sebaris mendatar dalam susunan asal")
			hud_notch.set_process(false)
			berat.visible = false
			await get_tree().process_frame
			await get_tree().process_frame
			var tengah_hp_tenaga: float = (hp.get_global_rect().position.x
				+ tenaga.get_global_rect().end.x) * 0.5
			_semak(_dekat(tengah_hp_tenaga, lebar_skrin * 0.5),
				"SA12d: HP+tenaga kekal berpusat bila Weight tersembunyi (%.2f)" % tengah_hp_tenaga)
			berat.visible = true
			hud_notch.set_process(true)
	hud_notch.free()
	lapis_hud.free()

	# 4b) Skrin Select Character: tajuk di bawah inset atas, Back di atas inset
	# bawah; saiz dan susun atur 3 kad kekal.
	var sv := SubViewport.new()
	sv.name = "SubSelect"
	sv.size = Vector2i(280, 606)
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(sv)
	SafeArea.inset_paksa = 0.0
	SafeArea.inset_bawah_paksa = 0.0
	var sel0 := SelectCharacterRef.new()
	sv.add_child(sel0)
	await get_tree().process_frame
	await get_tree().process_frame
	var jidar0 := sel0.find_child("Jidar", true, false) as MarginContainer
	var tajuk0 := sel0.find_child("Tajuk", true, false) as Label
	var back0 := sel0.find_child("Kembali", true, false) as Button
	var slot0 := sel0.find_child("Slot0", true, false) as Control
	_semak(jidar0 != null and jidar0.get_theme_constant("margin_top") == 4
		and jidar0.get_theme_constant("margin_bottom") == 6
		and tajuk0 != null and back0 != null and slot0 != null
		and absf(back0.size.y - 30.0) <= 0.6,
		"SA14: inset 0 Select Character kekal jidar asal (atas 4, bawah 6)")
	var tinggi_tajuk0: float = tajuk0.size.y if tajuk0 != null else -1.0
	var tinggi_back0: float = back0.size.y if back0 != null else -1.0
	sel0.queue_free()
	await get_tree().process_frame
	SafeArea.inset_paksa = INSET_ATAS_UJI
	SafeArea.inset_bawah_paksa = INSET_BAWAH_UJI
	var sel1 := SelectCharacterRef.new()
	sv.add_child(sel1)
	await get_tree().process_frame
	await get_tree().process_frame
	var jidar1 := sel1.find_child("Jidar", true, false) as MarginContainer
	var tajuk1 := sel1.find_child("Tajuk", true, false) as Label
	var back1 := sel1.find_child("Kembali", true, false) as Button
	var r0 := (sel1.find_child("Slot0", true, false) as Control).get_global_rect()
	var r1 := (sel1.find_child("Slot1", true, false) as Control).get_global_rect()
	var r2 := (sel1.find_child("Slot2", true, false) as Control).get_global_rect()
	_semak(jidar1 != null and jidar1.get_theme_constant("margin_top") == 38
		and jidar1.get_theme_constant("margin_bottom") == 31,
		"SA15: inset SafeArea ditambah pada jidar Select Character (atas 38, bawah 31)")
	_semak(tajuk1 != null and tajuk1.get_global_rect().position.y >= INSET_ATAS_UJI - 0.5,
		"SA16: tajuk Select Character di bawah notch (atas %.2f)"
		% (tajuk1.get_global_rect().position.y if tajuk1 != null else -1.0))
	_semak(back1 != null and back1.get_global_rect().end.y <= 606.0 - INSET_BAWAH_UJI + 0.5,
		"SA17: butang Back di atas home indicator (bawah %.2f)"
		% (back1.get_global_rect().end.y if back1 != null else -1.0))
	_semak(r0.end.y <= r1.position.y + 0.5 and r1.end.y <= r2.position.y + 0.5
		and r2.end.y <= back1.get_global_rect().position.y + 0.5,
		"SA18: 3 kad slot kekal tersusun di antara tajuk dan Back")
	_semak(tajuk1 != null and back1 != null
		and absf(tajuk1.size.y - tinggi_tajuk0) <= 0.6
		and absf(back1.size.y - tinggi_back0) <= 0.6,
		"SA19: saiz tajuk dan butang Back kekal selepas inset")
	# Perubahan inset semasa berjalan kembali ke kedudukan asal.
	SafeArea.inset_paksa = 0.0
	SafeArea.inset_bawah_paksa = 0.0
	sel1.call("_terapkan_safe_area")
	await get_tree().process_frame
	_semak(jidar1 != null and jidar1.get_theme_constant("margin_top") == 4
		and jidar1.get_theme_constant("margin_bottom") == 6,
		"SA20: inset sifar pulihkan jidar Select Character")
	sv.queue_free()
	await get_tree().process_frame

	# 5) Helper alih_atas: control null dan inset 0 tidak beri ralat.
	SafeArea.alih_atas(null, 0.0, 0.0)
	_semak(true, "SA13: alih_atas(null) selamat")

	SafeArea.inset_paksa = -1.0
	SafeArea.inset_bawah_paksa = -1.0
	NetworkManager.aktif = mp_mode
	_selesai()

func _cari_hbox(nod: Node) -> HBoxContainer:
	for anak in nod.get_children():
		if anak is HBoxContainer:
			return anak
	return null

func _selesai() -> void:
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
