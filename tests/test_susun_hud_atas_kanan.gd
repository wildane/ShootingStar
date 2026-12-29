extends Node2D

## Ujian regresi susunan HUD atas dan HUD kanan pada dua saiz skrin:
## - iPhone 11 portrait (logik 280 x 606, inset safe area 33.75).
## - PC (tetingkap 1280 x 720 -> kanvas logik 853 x 480, inset 0).
##
## Semakan:
## - Blok HUD kanan pemain berpusat menegak pada sisi kanan skrin dan tidak
##   masuk safe area; offset kiri/kanan (-58..-12) kekal.
## - Blok HUD kanan kapal berpusat menegak pada sisi kanan skrin, sama
##   seperti blok HUD kanan pemain sebelum naik kapal.
## - Kumpulan Weight, HP, tenaga berpusat pada skrin, sebaris mendatar dan
##   berada tinggi dekat atas; pertindihan dengan teks debug FPS/CPU/Mem
##   dibenarkan tetapi baris debug tidak dialih atau dikecilkan.
## - HUD atas tidak bertindih dengan HUD kanan atau zon pause kanan atas.
## - Offset asas (6 px HUD atas, -55..55 tengah) kekal; lajur HUD kanan
##   berpusat ikut saiz viewport sebenar.
## Jalankan dengan `-- --mod=mp` untuk semak dalam MP.

const SafeArea := preload("res://scene/ui/SafeArea.gd")
const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")
const SHIP := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const INSET_IPHONE: float = 33.75
const JIDAR_ATAS_HUD: float = 6.0
const LEBAR_HUD: float = 34.0 * 3.0 + 4.0 * 2.0
## Jarak rapat butang tanpa nilai HUD kapal, sama seperti HUD pemain.
const SELA_BUTANG_KAPAL: int = -8
const SELA_STAT_KAPAL: int = 4

var lulus: bool = true
var mp_mode: bool = false

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
	NetworkManager.mod_server = false
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _dekat(a: float, b: float) -> bool:
	return absf(a - b) <= 0.6

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

## Tunjukkan semua kawalan dalam lajur HUD kapal (termasuk butang dalam bekas
## butang tanpa nilai) seperti set kapal penuh semasa memandu.
func _tunjuk_semua(nod: Node) -> void:
	if nod is CanvasItem:
		(nod as CanvasItem).visible = true
	for anak in nod.get_children():
		_tunjuk_semua(anak)

func _jalan() -> void:
	await _uji_skrin("IPHONE", Vector2i(280, 606), INSET_IPHONE)
	await _uji_skrin("PC", Vector2i(1280, 720), 0.0)
	SafeArea.inset_paksa = -1.0
	SafeArea.inset_bawah_paksa = -1.0
	NetworkManager.aktif = false
	await get_tree().process_frame
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	get_tree().quit(0 if lulus else 1)

func _uji_skrin(tag: String, saiz_tetingkap: Vector2i, inset: float) -> void:
	SafeArea.inset_paksa = inset
	SafeArea.inset_bawah_paksa = inset
	get_window().size = saiz_tetingkap
	NetworkManager.aktif = mp_mode
	await get_tree().process_frame
	var lvl: Node = LEVEL_SCENE.instantiate()
	add_child(lvl)
	await _tunggu(320)
	var skrin: Vector2 = get_viewport().get_visible_rect().size
	var build := lvl.get_node_or_null(
		"CanvasLayer/MarginContainer/VBoxContainer/BuildSystem/HBoxContainer/BuildButton") as Control
	var fps := lvl.get_node_or_null("CanvasLayer/FPSLabel") as Control
	var ikon := lvl.get_node_or_null("IkonInteraksi")
	var kol := ikon.get("_kolum") as VBoxContainer if ikon != null else null
	var slot_atas: Control = kol.get_child(0) as Control if kol != null and kol.get_child_count() > 0 else null
	var hud := lvl.get_node_or_null("CanvasLayer/PlayerHpHud")
	var susunan: HBoxContainer = null
	if hud != null:
		for anak in hud.get_children():
			if anak is HBoxContainer:
				susunan = anak as HBoxContainer
				break
	var ada: bool = build != null and fps != null and kol != null and slot_atas != null and susunan != null
	_semak(ada, "%s: nod HUD utama wujud (skrin %.1f x %.1f)" % [tag, skrin.x, skrin.y])
	if not ada:
		lvl.queue_free()
		await _tunggu(40)
		return

	# 1) Blok HUD kanan pemain berpusat menegak pada sisi kanan skrin.
	var rb: Rect2 = build.get_global_rect()
	var rk: Rect2 = kol.get_global_rect()
	var r1: Rect2 = slot_atas.get_global_rect()
	_semak(_dekat(rk.get_center().y, skrin.y * 0.5),
		"%s: blok HUD kanan berpusat menegak pada sisi kanan (%.2f vs %.2f)"
		% [tag, rk.get_center().y, skrin.y * 0.5])
	_semak(_dekat(kol.anchor_top, 0.5) and _dekat(kol.anchor_bottom, 0.5)
			and _dekat(kol.offset_left, -58.0) and _dekat(kol.offset_right, -12.0),
		"%s: anchor tengah menegak dan offset kiri/kanan HUD kanan kekal (kiri %.2f, kanan %.2f)"
		% [tag, kol.offset_left, kol.offset_right])
	_semak(rk.position.y >= inset - 0.6
			and rk.end.y <= skrin.y - SafeArea.inset_bawah() + 0.6,
		"%s: blok HUD kanan tidak masuk notch atau safe area bawah (%.2f..%.2f, skrin %.1f)"
		% [tag, rk.position.y, rk.end.y, skrin.y])
	_semak(not rk.intersects(Rect2(0.0, rb.position.y, rb.size.x, rb.size.y + 4.0)),
		"%s: lajur HUD kanan tidak bertindih dengan butang build" % tag)

	# 2) Set kapal berpusat menegak pada sisi kanan, sama seperti HUD pemain.
	var kapal: Node = SHIP.instantiate()
	add_child(kapal)
	await get_tree().process_frame
	kapal.set_physics_process(false)
	kapal.set_process(false)
	var kol_kapal := kapal.get("_kolum_sisi") as VBoxContainer
	var ada_kapal: bool = kol_kapal != null and kol_kapal.get_child_count() > 0
	_semak(ada_kapal, "%s: lajur HUD kanan kapal wujud" % tag)
	if ada_kapal:
		# Tunjukkan set kapal penuh seperti semasa memandu.
		_tunjuk_semua(kol_kapal)
		await get_tree().process_frame
		kapal.call("_letak_kolum_sisi_tengah")
		await get_tree().process_frame
		kapal.call("_letak_kolum_sisi_tengah")
		await get_tree().process_frame
		var rk_kapal: Rect2 = kol_kapal.get_global_rect()
		_semak(_dekat(kol_kapal.anchor_top, 0.5) and _dekat(kol_kapal.anchor_bottom, 0.5)
				and _dekat(kol_kapal.offset_left, -58.0) and _dekat(kol_kapal.offset_right, -12.0),
			"%s: anchor tengah menegak dan offset kiri/kanan HUD kapal kekal (kiri %.2f, kanan %.2f)"
			% [tag, kol_kapal.offset_left, kol_kapal.offset_right])
		_semak(_dekat(rk_kapal.get_center().y, skrin.y * 0.5),
			"%s: blok HUD kanan kapal berpusat menegak pada sisi kanan (%.2f vs %.2f)"
			% [tag, rk_kapal.get_center().y, skrin.y * 0.5])
		_semak(rk_kapal.position.y >= inset - 0.6
				and rk_kapal.end.y <= skrin.y - SafeArea.inset_bawah() + 0.6,
			"%s: blok HUD kanan kapal tidak masuk notch atau safe area bawah (%.2f..%.2f, skrin %.1f)"
			% [tag, rk_kapal.position.y, rk_kapal.end.y, skrin.y])
		# Butang tanpa nilai dirapatkan macam HUD pemain; baris stat kekal.
		var b_board: Button = kapal.get("_butang_board") as Button
		var b_scrap: Button = kapal.get("_butang_scrap") as Button
		var b_inv: Button = kapal.get("_butang_inventori") as Button
		var b_rail: Button = kapal.get("_butang_railgun") as Button
		var baris_hp := kapal.get("_baris_hp") as Control
		var baris_tenaga := kapal.get("_baris_tenaga") as Control
		var baris_berat := kapal.get("_baris_berat") as Control
		var bekas_butang := kol_kapal.get_node_or_null("ButangTanpaNilai") as VBoxContainer
		var sela_butang: int = bekas_butang.get_theme_constant("separation") if bekas_butang != null else 0
		var sela_kolum: int = kol_kapal.get_theme_constant("separation")
		var r_board: Rect2 = b_board.get_global_rect() if b_board != null else Rect2()
		var r_scrap: Rect2 = b_scrap.get_global_rect() if b_scrap != null else Rect2()
		var r_inv: Rect2 = b_inv.get_global_rect() if b_inv != null else Rect2()
		var r_rail: Rect2 = b_rail.get_global_rect() if b_rail != null else Rect2()
		var r_hp: Rect2 = baris_hp.get_global_rect() if baris_hp != null else Rect2()
		var r_tenaga: Rect2 = baris_tenaga.get_global_rect() if baris_tenaga != null else Rect2()
		var r_berat: Rect2 = baris_berat.get_global_rect() if baris_berat != null else Rect2()
		var saiz_ikon_kekal: bool = b_board != null and b_scrap != null and b_inv != null \
			and b_rail != null and b_board.custom_minimum_size == Vector2(46.0, 46.0) \
			and b_scrap.custom_minimum_size == Vector2(46.0, 46.0) \
			and b_inv.custom_minimum_size == Vector2(46.0, 46.0) \
			and b_rail.custom_minimum_size == Vector2(46.0, 46.0)
		var pitch_rapat: bool = bekas_butang != null and sela_butang == SELA_BUTANG_KAPAL
		if pitch_rapat:
			var sebelum: Control = null
			for anak in bekas_butang.get_children():
				if not (anak is Control) or not (anak as Control).visible:
					continue
				if sebelum != null:
					var jarak: float = (anak as Control).get_global_rect().position.y \
						- sebelum.get_global_rect().end.y
					if absf(jarak - float(SELA_BUTANG_KAPAL)) > 0.6:
						pitch_rapat = false
				sebelum = anak as Control
			if sebelum == null or sebelum != b_rail:
				pitch_rapat = false
		_semak(pitch_rapat and saiz_ikon_kekal,
			"%s: butang tanpa nilai kapal rapat, pitch 38 px (sela %d), saiz ikon 46 px kekal"
			% [tag, sela_butang])
		var stat_kekal: bool = baris_hp != null and baris_tenaga != null and baris_berat != null \
			and sela_kolum == SELA_STAT_KAPAL \
			and _dekat(r_hp.position.y - r_rail.end.y, float(SELA_STAT_KAPAL)) \
			and _dekat(r_tenaga.position.y - r_hp.end.y, float(SELA_STAT_KAPAL)) \
			and _dekat(r_berat.position.y - r_tenaga.end.y, float(SELA_STAT_KAPAL))
		_semak(stat_kekal,
			"%s: baris hull, tenaga dan berat kekal jarak %.0f px dan susunan asal"
			% [tag, float(SELA_STAT_KAPAL)])
	kapal.queue_free()
	await _tunggu(40)

	# 3) Kumpulan Weight/HP/tenaga berpusat, tinggi dan tidak bertindih HUD kanan.
	var rs: Rect2 = susunan.get_global_rect()
	_semak(_dekat(rs.get_center().x, skrin.x * 0.5),
		"%s: kumpulan Weight/HP/tenaga berpusat pada skrin (%.2f vs %.2f)"
		% [tag, rs.get_center().x, skrin.x * 0.5])
	_semak(_dekat(susunan.anchor_left, 0.5) and _dekat(susunan.anchor_right, 0.5)
			and _dekat(susunan.offset_left, -LEBAR_HUD * 0.5)
			and _dekat(susunan.offset_right, LEBAR_HUD * 0.5),
		"%s: anchor tengah dan offset HUD atas simetri (%.2f..%.2f)"
		% [tag, susunan.offset_left, susunan.offset_right])
	_semak(_dekat(susunan.offset_top, JIDAR_ATAS_HUD + inset)
			and _dekat(susunan.offset_bottom, JIDAR_ATAS_HUD + 68.0 + inset),
		"%s: offset menegak HUD atas kekal (%.2f..%.2f)"
		% [tag, susunan.offset_top, susunan.offset_bottom])
	_semak(_dekat(fps.offset_top, 4.0 + inset) and _dekat(fps.offset_left, 56.0)
			and _dekat(fps.offset_right, 276.0),
		"%s: baris debug FPS/CPU/Mem tidak dialih atau dikecilkan (atas %.2f)"
		% [tag, fps.offset_top])
	_semak(not rs.intersects(rk),
		"%s: HUD atas tidak bertindih dengan lajur HUD kanan" % tag)
	if inset > 0.0:
		# Zon butang pause kanan atas pada iPhone (50 x 50 px logik).
		var zon_pause := Rect2(skrin.x - 50.0, 0.0, 50.0, 50.0)
		_semak(not rk.intersects(zon_pause) and not r1.intersects(zon_pause)
				and not rs.intersects(zon_pause),
			"%s: tiada butang HUD bertindih zon pause kanan atas" % tag)

	# 4) Susunan anak kekal kiri ke kanan: Weight, HP, tenaga, sebaris.
	if susunan.get_child_count() == 3:
		var berat := susunan.get_child(0) as Control
		var hp := susunan.get_child(1) as Control
		var tenaga := susunan.get_child(2) as Control
		var susun_ok: bool = berat != null and hp != null and tenaga != null \
			and berat.name == "BarisBerat" \
			and berat.get_global_rect().position.x < hp.get_global_rect().position.x \
			and hp.get_global_rect().position.x < tenaga.get_global_rect().position.x \
			and _dekat(berat.get_global_rect().get_center().y, hp.get_global_rect().get_center().y) \
			and _dekat(hp.get_global_rect().get_center().y, tenaga.get_global_rect().get_center().y)
		_semak(susun_ok, "%s: Weight, HP dan tenaga sebaris kiri ke kanan" % tag)
		if susun_ok and berat != null and hp != null and tenaga != null:
			hud.set_process(false)
			berat.visible = false
			await get_tree().process_frame
			await get_tree().process_frame
			var tengah: float = (hp.get_global_rect().position.x
				+ tenaga.get_global_rect().end.x) * 0.5
			_semak(_dekat(tengah, skrin.x * 0.5),
				"%s: HP+tenaga kekal berpusat bila Weight tersembunyi (%.2f)" % [tag, tengah])
			berat.visible = true
			hud.set_process(true)

	lvl.queue_free()
	await _tunggu(60)
