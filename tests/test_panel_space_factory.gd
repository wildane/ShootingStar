extends Node2D

# Ujian panel Space Factory (kilang kapal):
#   - tiada tab, tiada butang "Coming soon"
#   - kad Small Spaceship dahulu, Mining Ship di bawahnya; kedua-dua kad
#     tiada kotak/border/latar dan sama tinggi
#   - kad boleh diketuk untuk pilih; Craft ikut kad dipilih dan disabled bila
#     bahan tak cukup; status "Not enough materials" merah / "Ready" hijau
#   - jadual bahan dua lajur: Mining Ship row 1 Steel | Meteorite Ice,
#     row 2 Raw Silica di bawah Steel; lajur sama lebar
#   - Craft satu baris penuh tepat di atas Close | Demolish
#   - panel 264 x 472 px, butang Close/Demolish 30 px, resipi dan aliran kekal

const KILANG := preload("res://scene/level_3/build_system/SpaceFactory/SpaceFactoryActual.tscn")
const WARNA_LATAR_KURANG := Color(1.0, 0.44, 0.44, 1.0)
const WARNA_LATAR_CUKUP := Color(0.5, 0.95, 0.62, 1.0)

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _semua_teks(nod: Node, hasil: Array[String]) -> void:
	if nod is Label or nod is Button:
		hasil.append(str(nod.get("text")))
	for anak in nod.get_children():
		_semua_teks(anak, hasil)


func _semua_butang(nod: Node, hasil: Array[Button]) -> void:
	if nod is Button:
		hasil.append(nod)
	for anak in nod.get_children():
		_semua_butang(anak, hasil)


func _ada_nama(nod: Node, nama: String) -> bool:
	if nod.name == nama:
		return true
	for anak in nod.get_children():
		if _ada_nama(anak, nama):
			return true
	return false


func _set_bahan(steel: int, silica: int, ice: int) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.senarai_barang = []
	var senarai := [["item_0009", "Steel", steel], ["item_0003", "Raw Silica", silica],
		["item_0002", "Meteorite Ice", ice]]
	for data in senarai:
		if int(data[2]) > 0:
			inv.senarai_barang.append({"id": data[0], "nama": data[1], "kuantiti": int(data[2])})


func _klik(kad: PanelContainer) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	kad.gui_input.emit(ev)


func _tiada_di_dalam(anak: Control, ibu: Control, toleransi: float = 0.6) -> bool:
	var a: Rect2 = anak.get_global_rect()
	var b: Rect2 = ibu.get_global_rect()
	return a.position.x >= b.position.x - toleransi and a.end.x <= b.end.x + toleransi \
		and a.position.y >= b.position.y - toleransi and a.end.y <= b.end.y + toleransi


func _jalan() -> void:
	_set_bahan(0, 0, 0)
	var kilang: Node2D = KILANG.instantiate()
	add_child(kilang)
	await get_tree().process_frame
	await get_tree().physics_frame
	kilang.call("_buka_menu")
	await get_tree().process_frame
	await get_tree().process_frame

	var menu: PanelContainer = kilang.get("_menu")
	var susun: VBoxContainer = menu.get_child(0) as VBoxContainer
	var kad_senarai: Array = kilang.get("_kad_senarai")
	_semak(kad_senarai.size() == 2, "ada 2 kad kapal dalam senarai (%d)" % kad_senarai.size())
	var kad0: Dictionary = kad_senarai[0]
	var kad1: Dictionary = kad_senarai[1]
	var panel0: PanelContainer = kad0["panel"]
	var panel1: PanelContainer = kad1["panel"]

	# 1) Panel 264 x 472, tiada tab, tiada Coming soon.
	_semak(menu.size.is_equal_approx(Vector2(264.0, 472.0)),
		"p1: panel 264 x 472 px (saiz %.1f x %.1f)" % [menu.size.x, menu.size.y])
	_semak(menu.custom_minimum_size.is_equal_approx(Vector2(264.0, 472.0)),
		"p2: saiz minimum panel tetap 264 x 472")
	_semak(not _ada_nama(menu, "PilihKapal"), "t1: tiada baris tab PilihKapal")
	var semua_butang: Array[Button] = []
	_semua_butang(menu, semua_butang)
	var ada_tab_butang: bool = false
	var ada_coming: bool = false
	for b in semua_butang:
		if b.text == "Small Spaceship" or b.text == "Mining Ship":
			ada_tab_butang = true
		if b.text.to_lower().contains("coming soon"):
			ada_coming = true
	_semak(not ada_tab_butang, "t2: tiada butang tab nama kapal")
	var semua_teks: Array[String] = []
	_semua_teks(menu, semua_teks)
	for teks in semua_teks:
		if teks.to_lower().contains("coming soon"):
			ada_coming = true
	_semak(not ada_coming, "t3: tiada teks/butang Coming soon")
	_semak(not _ada_nama(menu, "KadKosong1") and not _ada_nama(menu, "KadKosong2"),
		"t4: tiada kad kosong placeholder")

	# 2) Susunan kad: Small dahulu, Mining di bawah.
	_semak((kad0["nama"] as Label).text == "Small Spaceship",
		"k1: kad pertama ialah Small Spaceship")
	_semak((kad1["nama"] as Label).text == "Mining Ship",
		"k2: kad kedua ialah Mining Ship")
	var r0: Rect2 = panel0.get_global_rect()
	var r1: Rect2 = panel1.get_global_rect()
	_semak(r0.end.y <= r1.position.y + 0.01 and panel0.get_index() < panel1.get_index(),
		"k3: kad Small tersusun di atas kad Mining (bawah %.1f, atas %.1f)" % [r0.end.y, r1.position.y])

	# 3) Kad tanpa kotak/border/latar.
	for i in 2:
		var panel: PanelContainer = kad_senarai[i]["panel"]
		var gaya := panel.get_theme_stylebox("panel") as StyleBoxFlat
		var tanpa_kotak: bool = gaya != null and not gaya.draw_center \
			and gaya.bg_color.a <= 0.001 \
			and gaya.border_width_left == 0 and gaya.border_width_right == 0 \
			and gaya.border_width_top == 0 and gaya.border_width_bottom == 0
		_semak(tanpa_kotak, "k4.%d: kad %d tanpa kotak, border dan latar" % [i, i])

	# 4) Kedua-dua kad sama tinggi dan tetap.
	_semak(absf(panel0.size.y - panel1.size.y) <= 0.01,
		"k5: kad Small dan Mining sama tinggi (%.1f vs %.1f)" % [panel0.size.y, panel1.size.y])
	_semak(absf(panel0.size.y - 68.0) <= 0.01 and absf(panel1.size.y - 68.0) <= 0.01,
		"k6: tinggi kad tetap 68 px (%.1f, %.1f)" % [panel0.size.y, panel1.size.y])

	# 5) Setiap kad ada ikon kapal, nama, status dan bahan dengan ikon + kiraan.
	for i in 2:
		var kad: Dictionary = kad_senarai[i]
		var ikon: TextureRect = kad["ikon"]
		_semak(ikon != null and ikon.texture != null
			and ikon.size.is_equal_approx(Vector2(32.0, 32.0)),
			"k7.%d: kad %d ada ikon kapal 32 px" % [i, i])
		var bahan: Array = kad["bahan"]
		_semak(bahan.size() == (2 if i == 0 else 3),
			"k8.%d: kad %d ada %d bahan" % [i, i, bahan.size()])
		var baris_ok: bool = true
		for b in bahan:
			var row: HBoxContainer = (b["label"] as Label).get_parent() as HBoxContainer
			var ikon_b = row.get_child(0) as TextureRect
			if ikon_b == null or ikon_b.texture == null:
				baris_ok = false
			var lbl: Label = b["label"]
			if lbl.text.is_empty() or not lbl.text.contains("/"):
				baris_ok = false
			if not _tiada_di_dalam(ikon_b, row) or not _tiada_di_dalam(lbl, row):
				baris_ok = false
			if ikon_b.get_global_rect().end.x > lbl.get_global_rect().position.x + 0.01:
				baris_ok = false
		_semak(baris_ok, "k9.%d: kad %d - ikon dan teks bahan tidak bertindih atau terpotong" % [i, i])

	# 6) Jadual bahan Mining: Steel | Meteorite Ice, Raw Silica di bawah Steel.
	var panel_m: PanelContainer = panel1
	var row_steel: HBoxContainer = panel_m.find_child("BahanSteel", true, false) as HBoxContainer
	var row_ice: HBoxContainer = panel_m.find_child("BahanMeteoriteIce", true, false) as HBoxContainer
	var row_raw: HBoxContainer = panel_m.find_child("BahanRawSilica", true, false) as HBoxContainer
	_semak(row_steel != null and row_ice != null and row_raw != null,
		"j1: baris bahan Steel, Meteorite Ice dan Raw Silica wujud")
	var rs: Rect2 = row_steel.get_global_rect()
	var ri: Rect2 = row_ice.get_global_rect()
	var rr: Rect2 = row_raw.get_global_rect()
	print("UKURAN baris Mining: Steel=%s Ice=%s RawSilica=%s" % [rs, ri, rr])
	_semak(absf(rs.position.y - ri.position.y) <= 0.5 and rs.position.x < ri.position.x,
		"j2: baris 1 - Steel di kiri, Meteorite Ice di kanan (x %.1f < %.1f)" % [rs.position.x, ri.position.x])
	_semak(absf(rr.position.x - rs.position.x) <= 0.5 and rr.position.y > rs.end.y,
		"j3: baris 2 - Raw Silica sejajar di bawah Steel (x %.1f = %.1f, y %.1f > %.1f)"
		% [rr.position.x, rs.position.x, rr.position.y, rs.end.y])
	_semak(rr.position.x < ri.position.x - 10.0 and absf(rr.position.x - ri.position.x) > 10.0,
		"j4: Raw Silica bukan di bawah Meteorite Ice (x %.1f vs %.1f)" % [rr.position.x, ri.position.x])
	var kolum_kiri: VBoxContainer = panel_m.find_child("LajurKiri", true, false) as VBoxContainer
	var kolum_kanan: VBoxContainer = panel_m.find_child("LajurKanan", true, false) as VBoxContainer
	var kk: Rect2 = kolum_kiri.get_global_rect()
	var kn: Rect2 = kolum_kanan.get_global_rect()
	_semak(absf(kk.size.x - kn.size.x) <= 0.5 and kk.position.x < kn.position.x,
		"j5: dua lajur sama lebar (%.1f px = %.1f px)" % [kk.size.x, kn.size.x])
	var sela: float = kn.position.x - kk.end.x
	_semak(sela >= 6.0 and sela <= 10.0,
		"j6: jarak sela tetap antara lajur (%.1f px)" % sela)
	_semak(rs.position.x >= kk.position.x - 0.5 and ri.end.x <= kn.end.x + 0.5,
		"j7: lajur kiri dan kanan tinggal dalam kad tanpa terpotong")

	# 6b) Kad Small (2 bahan): kedua-dua bahan di lajur kiri (baris 1, baris 2),
	# lajur kanan kosong.
	var panel_s: PanelContainer = panel0
	var kolum_kiri_s: VBoxContainer = panel_s.find_child("LajurKiri", true, false) as VBoxContainer
	var kolum_kanan_s: VBoxContainer = panel_s.find_child("LajurKanan", true, false) as VBoxContainer
	var row_steel_s: HBoxContainer = panel_s.find_child("BahanSteel", true, false) as HBoxContainer
	var row_raw_s: HBoxContainer = panel_s.find_child("BahanRawSilica", true, false) as HBoxContainer
	_semak(kolum_kiri_s != null and kolum_kanan_s != null,
		"j8: kad Small ada lajur kiri dan kanan")
	_semak(kolum_kiri_s.get_child_count() == 2 and kolum_kanan_s.get_child_count() == 0,
		"j9: kad Small ada tepat 2 baris bahan di lajur kiri, lajur kanan kosong (%d, %d)"
		% [kolum_kiri_s.get_child_count(), kolum_kanan_s.get_child_count()])
	var rss: Rect2 = row_steel_s.get_global_rect()
	var rrs: Rect2 = row_raw_s.get_global_rect()
	print("UKURAN baris Small: Steel=%s RawSilica=%s" % [rss, rrs])
	_semak(row_steel_s.get_parent() == kolum_kiri_s and row_raw_s.get_parent() == kolum_kiri_s,
		"j10: Steel dan Raw Silica kedua-duanya dalam lajur kiri")
	_semak(absf(rss.position.x - rrs.position.x) <= 0.5 and rrs.position.y > rss.end.y,
		"j11: Raw Silica baris 2 sejajar di bawah Steel, bukan di sebelah kanan (x %.1f = %.1f, y %.1f > %.1f)"
		% [rrs.position.x, rss.position.x, rrs.position.y, rss.end.y])
	_semak(rrs.position.x < row_ice.get_global_rect().position.x - 10.0,
		"j12: lajur kanan kad Small di sebelah kanan lajur kiri tetapi tiada bahan")

	# 7) Status bahan merah bila tak cukup, Craft disabled.
	var status0: Label = kad0["status"]
	var status1: Label = kad1["status"]
	var craft: Button = kilang.get("_butang_craft")
	_semak(status0.text == "Not enough materials" and status1.text == "Not enough materials",
		"s1: status merah Not enough materials (%s / %s)" % [status0.text, status1.text])
	_semak(status0.get_theme_color("font_color").is_equal_approx(WARNA_LATAR_KURANG),
		"s2: status tidak cukup berwarna merah")
	_semak(craft.disabled, "s3: Craft disabled bila bahan tak cukup")

	# 8) Kad boleh diketuk untuk pilih; kad dipilih lebih terang.
	var nama0: Label = kad0["nama"]
	var nama1: Label = kad1["nama"]
	var ikon0: TextureRect = kad0["ikon"]
	var ikon1: TextureRect = kad1["ikon"]
	_semak(kilang.get("_indeks_bp") == 0, "c1: kad Small dipilih secara lalai")
	_semak(nama0.get_theme_color("font_color").a > nama1.get_theme_color("font_color").a
		and ikon0.modulate.a > ikon1.modulate.a,
		"c2: kad dipilih lebih terang (nama %.2f > %.2f, ikon %.2f > %.2f)"
		% [nama0.get_theme_color("font_color").a, nama1.get_theme_color("font_color").a,
		ikon0.modulate.a, ikon1.modulate.a])
	_klik(panel1)
	await get_tree().process_frame
	_semak(kilang.get("_indeks_bp") == 1, "c3: ketuk kad Mining memilih Mining Ship")
	_semak(nama1.get_theme_color("font_color").a > nama0.get_theme_color("font_color").a
		and ikon1.modulate.a > ikon0.modulate.a,
		"c4: kad Mining dipilih ditanda lebih terang")
	_semak(craft.disabled, "c5: Craft masih disabled untuk kad Mining tanpa bahan")

	# 9) Bahan cukup: status hijau, Craft enabled untuk kad dipilih sahaja.
	_set_bahan(20, 12, 4)
	kilang.call("_segarkan_menu")
	await get_tree().process_frame
	_semak(status1.text == "Ready" and status1.get_theme_color("font_color").is_equal_approx(WARNA_LATAR_CUKUP),
		"s4: kad Mining cukup bahan -> hijau Ready (%s)" % status1.text)
	_semak(status0.text == "Not enough materials"
		and status0.get_theme_color("font_color").is_equal_approx(WARNA_LATAR_KURANG),
		"s5: kad Small masih kurang -> merah")
	_semak(not craft.disabled, "s6: Craft enabled untuk kad Mining yang dipilih")
	_klik(panel0)
	await get_tree().process_frame
	_semak(kilang.get("_indeks_bp") == 0, "c6: ketuk kad Small memilih Small Spaceship")
	_semak(craft.disabled, "s7: Craft disabled untuk kad Small yang bahan tak cukup")

	# 10) Susunan butang: Craft satu baris penuh, tepat di atas Close | Demolish.
	var baris: HBoxContainer = menu.find_child("BarisButang", true, false) as HBoxContainer
	var tutup: Button = baris.find_child("ButangTutup", true, false) as Button
	var demolish: Button = baris.find_child("ButangDemolish", true, false) as Button
	var rc: Rect2 = craft.get_global_rect()
	var rb: Rect2 = baris.get_global_rect()
	_semak(craft.get_parent() == susun and baris.get_parent() == susun \
		and craft.get_index() == baris.get_index() - 1,
		"b1: Craft berada tepat sebelum baris Close/Demolish dalam susunan")
	_semak(rc.end.y <= rb.position.y + 0.01 and rc.position.y + rc.size.y <= rb.position.y + 0.01 \
		and rb.position.y - rc.end.y <= 6.0,
		"b2: Craft di atas baris Close/Demolish (bawah Craft %.1f, atas baris %.1f)"
		% [rc.end.y, rb.position.y])
	_semak(absf(rc.position.x - rb.position.x) <= 0.5 and absf(rc.size.x - rb.size.x) <= 0.5,
		"b3: Craft satu baris penuh sama lebar dengan baris butang (%.1f = %.1f)"
		% [rc.size.x, rb.size.x])
	_semak(tutup != null and demolish != null, "b4: butang Close dan Demolish wujud")
	_semak(absf(tutup.size.y - 30.0) <= 0.01 and absf(demolish.size.y - 30.0) <= 0.01,
		"b5: Close dan Demolish kekal 30 px tinggi (%.1f, %.1f)"
		% [tutup.size.y, demolish.size.y])
	_semak(absf(tutup.get_global_rect().position.y - demolish.get_global_rect().position.y) <= 0.5 \
		and tutup.get_global_rect().position.x < demolish.get_global_rect().position.x,
		"b6: Close di kiri, Demolish di kanan")
	# Baris butang di dasar panel.
	_semak(rb.end.y <= menu.get_global_rect().end.y + 0.5,
		"b7: baris butang berada dalam panel")

	# 11) Resipi dan aliran Craft -> hologram kekal.
	var bp: Array = kilang.get("BLUEPRINT")
	var kos0: Array = bp[0]["kos"]
	var kos1: Array = bp[1]["kos"]
	var jumlah: Dictionary = {}
	for data in kos0:
		jumlah[str(data["nama"])] = int(data["diperlukan"])
	_semak(int(jumlah.get("Steel", 0)) == 25 and int(jumlah.get("Raw Silica", 0)) == 10 \
		and jumlah.size() == 2,
		"r1: resipi Small Spaceship kekal 25 Steel + 10 Raw Silica")
	jumlah.clear()
	for data in kos1:
		jumlah[str(data["nama"])] = int(data["diperlukan"])
	_semak(int(jumlah.get("Steel", 0)) == 20 and int(jumlah.get("Raw Silica", 0)) == 12 \
		and int(jumlah.get("Meteorite Ice", 0)) == 4 and jumlah.size() == 3,
		"r2: resipi Mining Ship kekal 20 Steel + 12 Raw Silica + 4 Meteorite Ice")
	_semak(absf(float(kilang.get("MASA_BINA")) - 3.0) <= 0.001,
		"r3: masa bina kekal 3 saat")
	# Pilih Mining, bagi bahan cukup, tekan Craft.
	_set_bahan(20, 12, 4)
	_klik(panel1)
	await get_tree().process_frame
	_semak(not craft.disabled, "r4: Craft enabled selepas pilih Mining dan bahan cukup")
	kilang.call("_on_craft")
	await get_tree().process_frame
	_semak(kilang.get("_hologram_aktif") == true, "r5: Craft memunculkan hologram")
	_semak(kilang.get("_bp_hologram") == 1, "r6: hologram guna kapal yang dipilih (Mining Ship)")
	var hologram: Sprite2D = kilang.get("_hologram")
	_semak(hologram != null and hologram.visible, "r7: hologram kelihatan")
	var inv := get_node("/root/InventoryManager")
	_semak(inv.bilangan_item("item_0009") == 0 and inv.bilangan_item("item_0003") == 0 \
		and inv.bilangan_item("item_0002") == 0,
		"r8: bahan ditolak pada langkah Craft")

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
