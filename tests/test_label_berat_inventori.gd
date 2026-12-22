extends Node2D

## Ujian regresi label berat panel inventori Ship dan Player (SP & MP):
## - had berat baharu: Player 1000, Ship 10000 (kongsi semua sistem)
## - nombor berat sebaris dengan baris pertama grid, fon kecil + dynamic
## - "Overweight!" merah di bawah nombor bila berat penuh (saiz fon tetap)
## - nama kapal (dengan ikon pensel) dan nama pemain di tengah panel
## Jalankan:
##   --mod=sp
##   --mod=mp

const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const INVENTORI_UI := preload("res://scene/Inventory/PlayerInventory.tscn")
const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")
const InventoriSusunRef := preload("res://scene/Inventory/InventoriSusun.gd")

class KapalUji extends Node2D:
	var simpanan: Array = []
	var nama_kapal: String = "Ship"
	var berat_uji: float = 0.0

	func berat_kapal_berkesan() -> float:
		return berat_uji

var lulus: bool = true
var MODE: String = "sp"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mod="):
			MODE = arg.trim_prefix("--mod=")
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu(n: int = 2) -> void:
	for _i in n:
		await get_tree().process_frame


func _set_inv_berat(berat: float) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	if berat <= 0.0:
		inv.set("senarai_barang", [])
	else:
		inv.set("senarai_barang", [{
			"id": "item_0003", "nama": "Raw Silica", "ikon": null,
			"ikon_path": "", "scene_path": "", "kuantiti": int(round(berat)),
		}])
	inv.set("_memulihkan", false)


func _tengah_x(ctl: Control) -> float:
	return ctl.get_global_rect().get_center().x


func _semak_berat_label(label: Label, overd: Label, grid: GridContainer, panel: Control,
		teks: String, nama: String, kuning: bool, penuh: bool) -> void:
	await _tunggu(2)
	var slot: Control = grid.get_child(0) as Control
	var lr: Rect2 = label.get_global_rect()
	var sr: Rect2 = slot.get_global_rect()
	_semak(label.text == teks, "%s: teks berat = %s (%s)" % [nama, teks, label.text])
	_semak(absf(lr.get_center().y - sr.get_center().y) <= 1.5,
		"%s: nombor berat sebaris baris pertama grid (%.1f vs %.1f)" % [nama, lr.get_center().y, sr.get_center().y])
	_semak(lr.position.x >= grid.get_global_rect().end.x - 0.5
		and panel.get_global_rect().encloses(lr),
		"%s: nombor berat di kanan grid dan dalam panel" % nama)
	var saiz: int = int(label.get_theme_font_size("font_size"))
	var lebar_teks: float = label.get_theme_font("font").get_string_size(
		label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, saiz).x
	_semak(saiz <= 7 and lebar_teks <= lr.size.x + 0.5,
		"%s: fon kecil/dynamic muat dalam ruang (saiz %d, teks %.1f <= %.1f)" % [nama, saiz, lebar_teks, lr.size.x])
	var warna: Color = label.get_theme_color("font_color")
	if kuning:
		_semak(label.modulate.is_equal_approx(StatusPemainRef.WARNA_BERAT_AMARAN),
			"%s: nombor kuning bila >= 90%% had" % nama)
	else:
		_semak(label.modulate.is_equal_approx(Color.WHITE),
			"%s: nombor putih bila < 90%% had" % nama)
	_semak(overd.visible == penuh,
		"%s: teks Overweight! %s bila berat %s" % [nama, "papar" if penuh else "tersembunyi", "penuh" if penuh else "belum penuh"])
	if penuh:
		_semak(overd.text == "Overweight!", "%s: teks amaran = Overweight! (%s)" % [nama, overd.text])
		_semak(int(overd.get_theme_font_size("font_size")) == 6,
			"%s: saiz fon Overweight! tetap 6" % nama)
		_semak(overd.get_theme_color("font_color").is_equal_approx(StatusPemainRef.WARNA_OVERWEIGHT),
			"%s: Overweight! berwarna merah" % nama)
		var orr: Rect2 = overd.get_global_rect()
		_semak(orr.position.y >= lr.position.y + lr.size.y - 0.5
			and panel.get_global_rect().encloses(orr)
			and not orr.intersects(grid.get_global_rect()),
			"%s: Overweight! di bawah nombor, dalam panel, tiada tindih grid" % nama)
	# koma: pastikan pembolehubah warna digunakan (elak amaran)
	var _abaikan := warna


func _uji_had_dan_helper() -> void:
	_semak(is_equal_approx(StatusPemainRef.HAD_BERAT_PEMAIN, 1000.0),
		"L1: had berat pemain = 1000 (%.1f)" % StatusPemainRef.HAD_BERAT_PEMAIN)
	_semak(is_equal_approx(StatusPemainRef.HAD_BERAT_KAPAL, 10000.0),
		"L2: had berat kapal = 10000 (%.1f)" % StatusPemainRef.HAD_BERAT_KAPAL)
	_semak(InventoriSusunRef.teks_berat_pemain(100.0) == "100/1000"
		and InventoriSusunRef.teks_berat_kapal(401.0) == "401/10000",
		"L3: teks berat ikut had baharu (%s, %s)" % [
			InventoriSusunRef.teks_berat_pemain(100.0), InventoriSusunRef.teks_berat_kapal(401.0)])
	_semak(is_equal_approx(StatusPemainRef.faktor_kelajuan(899.0, 1000.0), 1.0)
		and is_equal_approx(StatusPemainRef.faktor_kelajuan(900.0, 1000.0), 0.5)
		and is_equal_approx(StatusPemainRef.faktor_kelajuan(1000.0, 1000.0), 0.5)
		and is_equal_approx(StatusPemainRef.faktor_kelajuan(1000.1, 1000.0), 0.0),
		"L4: peratus/kelajuan ikut had pemain baharu (90%/100%)")
	_semak(StatusPemainRef.berat_penuh(1000.0, 1000.0)
		and StatusPemainRef.berat_penuh(1000.5, 1000.0)
		and not StatusPemainRef.berat_penuh(999.5, 1000.0),
		"L5: berat_penuh true pada 100%% penuh dan lebih")


func _uji_ship() -> void:
	var lapis := CanvasLayer.new()
	lapis.name = "LapisUjiShip"
	add_child(lapis)
	var kapal := KapalUji.new()
	add_child(kapal)
	var panel := SHIP_PANEL.new()
	lapis.add_child(panel)
	panel.sediakan(kapal, "kapal")
	panel.visible = true
	await _tunggu(4)
	var pr: Rect2 = panel.get_global_rect()
	var pusat_panel: float = pr.get_center().x
	var label_kapal := panel.find_child("LabelSimpanan", true, false) as Label
	var btn_rename := panel.find_child("ButangRenameKapal", true, false) as Button
	_semak(label_kapal != null and btn_rename != null
		and absf(_tengah_x(label_kapal) - pusat_panel) <= 1.0
		and btn_rename.get_global_rect().position.x >= label_kapal.get_global_rect().end.x - 0.5
		and absf(btn_rename.get_global_rect().get_center().y - label_kapal.get_global_rect().get_center().y) <= 2.0,
		"T1: nama kapal + ikon pensel di tengah panel (%.1f vs %.1f)" % [
			_tengah_x(label_kapal), pusat_panel])
	var label_pemain := panel.find_child("LabelBeg", true, false) as Label
	_semak(label_pemain != null and label_pemain.text == "monyet"
		and absf(_tengah_x(label_pemain) - pusat_panel) <= 1.0,
		"T2: nama pemain 'monyet' di tengah panel (%s, %.1f vs %.1f)" % [
			label_pemain.text if label_pemain != null else "tiada",
			_tengah_x(label_pemain) if label_pemain != null else 0.0, pusat_panel])

	var label_berat_kapal := panel.find_child("LabelBeratKapal", true, false) as Label
	var overd_kapal := panel.find_child("OverweightKapal", true, false) as Label
	var label_berat_pemain := panel.find_child("LabelBeratPemain", true, false) as Label
	var overd_pemain := panel.find_child("OverweightPemain", true, false) as Label
	var grid_kapal: GridContainer = panel.get("grid_kapal")
	var grid_beg: GridContainer = panel.get("grid_beg")
	_semak(label_berat_kapal != null and overd_kapal != null
		and label_berat_pemain != null and overd_pemain != null,
		"T3: label berat dan teks Overweight! Ship/Player wujud")

	# 401/10000 kapal (<90%) dan 100/1000 pemain (<90%)
	kapal.berat_uji = 401.0
	_set_inv_berat(100.0)
	panel.call("_kemas_kini_berat")
	await _semak_berat_label(label_berat_kapal, overd_kapal, grid_kapal, panel,
		"401/10000", "B1 Ship", false, false)
	await _semak_berat_label(label_berat_pemain, overd_pemain, grid_beg, panel,
		"100/1000", "B2 Player", false, false)

	# 90%: kuning, belum Overweight!
	kapal.berat_uji = 9000.0
	_set_inv_berat(900.0)
	panel.call("_kemas_kini_berat")
	await _semak_berat_label(label_berat_kapal, overd_kapal, grid_kapal, panel,
		"9000/10000", "B3 Ship 90%", true, false)
	await _semak_berat_label(label_berat_pemain, overd_pemain, grid_beg, panel,
		"900/1000", "B4 Player 90%", true, false)

	# Penuh: Overweight! merah, fon nombor panjang mengecil (dynamic)
	kapal.berat_uji = 10000.0
	_set_inv_berat(1000.0)
	panel.call("_kemas_kini_berat")
	await _semak_berat_label(label_berat_kapal, overd_kapal, grid_kapal, panel,
		"10000/10000", "B5 Ship penuh", true, true)
	await _semak_berat_label(label_berat_pemain, overd_pemain, grid_beg, panel,
		"1000/1000", "B6 Player penuh", true, true)
	_semak(int(label_berat_kapal.get_theme_font_size("font_size")) < 7,
		"B7: fon 10000/10000 mengecil dynamic (%d < 7)" % int(label_berat_kapal.get_theme_font_size("font_size")))
	_semak(int(overd_kapal.get_theme_font_size("font_size")) == 6
		and int(overd_pemain.get_theme_font_size("font_size")) == 6,
		"B8: fon Overweight! kekal tetap bila penuh")

	# Lebih had tetap Overweight!, nombor kekal kuning (peraturan sedia ada)
	kapal.berat_uji = 12000.0
	_set_inv_berat(1200.0)
	panel.call("_kemas_kini_berat")
	await _semak_berat_label(label_berat_kapal, overd_kapal, grid_kapal, panel,
		"12000/10000", "B9 Ship lebih", true, true)
	await _semak_berat_label(label_berat_pemain, overd_pemain, grid_beg, panel,
		"1200/1000", "B10 Player lebih", true, true)

	# Tab stat: label berat inventory tersembunyi, kembali nampak di tab inventory.
	panel.call("_pilih_tab", "stat", false)
	await _tunggu(2)
	var lapis_berat: Control = panel.get("_lapisan_berat")
	_semak(lapis_berat != null and not lapis_berat.visible,
		"B11: label berat inventory tersembunyi pada tab stat")
	panel.call("_pilih_tab", "inventori", false)
	await _tunggu(2)
	_semak(lapis_berat != null and lapis_berat.visible,
		"B12: label berat inventory kembali nampak pada tab inventory")
	panel.queue_free()
	kapal.queue_free()
	await _tunggu(3)


func _uji_player() -> void:
	var layar := Control.new()
	layar.name = "LayarUji"
	layar.size = Vector2(280.0, 480.0)
	add_child(layar)
	var ui := INVENTORI_UI.instantiate() as Control
	layar.add_child(ui)
	await _tunggu(3)
	_set_inv_berat(100.0)
	ui.call("show_inventory")
	await _tunggu(6)
	var panel := ui.get("_panel") as Control
	var pr: Rect2 = panel.get_global_rect()
	var pusat: float = pr.get_center().x
	var nama := panel.find_child("NamaKarakter", true, false) as Label
	_semak(nama != null and nama.text == "monyet"
		and absf(_tengah_x(nama) - pusat) <= 1.0,
		"P1: nama pemain 'monyet' di tengah panel Player (%.1f vs %.1f)" % [
			_tengah_x(nama) if nama != null else 0.0, pusat])
	var nilai := panel.find_child("Nilai_Weight", true, false) as Label
	var overd := panel.find_child("OverweightWeight", true, false) as Label
	_semak(nilai != null and overd != null, "P2: label berat Player dan Overweight! wujud")
	await _tunggu(3)
	_semak(nilai.text == "100/1000" and not overd.visible,
		"P3: berat 100/1000 belum Overweight! (%s)" % nilai.text)
	var saiz_asas: int = int(nilai.get_theme_font_size("font_size"))
	var lebar_teks: float = nilai.get_theme_font("font").get_string_size(
		nilai.text, HORIZONTAL_ALIGNMENT_LEFT, -1, saiz_asas).x
	_semak(saiz_asas <= 5 and lebar_teks <= nilai.size.x + 0.5,
		"P4: fon nombor berat Player kecil dan muat (saiz %d, %.1f <= %.1f)" % [
			saiz_asas, lebar_teks, nilai.size.x])

	_set_inv_berat(1000.0)
	await _tunggu(4)
	_semak(nilai.text == "1000/1000" and overd.visible,
		"P5: berat penuh 1000/1000 papar Overweight! (%s, %s)" % [nilai.text, str(overd.visible)])
	_semak(overd.text == "Overweight!"
		and int(overd.get_theme_font_size("font_size")) == 5
		and overd.get_theme_color("font_color").is_equal_approx(StatusPemainRef.WARNA_OVERWEIGHT),
		"P6: teks Overweight! merah, saiz tetap 5")
	_semak(overd.get_global_rect().position.y >= nilai.get_global_rect().end.y - 0.5,
		"P7: Overweight! di bawah nombor berat Player")

	_set_inv_berat(1200.0)
	await _tunggu(4)
	_semak(nilai.text == "1200/1000" and overd.visible,
		"P8: berat lebih had kekal Overweight! (%s)" % nilai.text)
	var saiz_penuh: int = int(nilai.get_theme_font_size("font_size"))
	var lebar_penuh: float = nilai.get_theme_font("font").get_string_size(
		nilai.text, HORIZONTAL_ALIGNMENT_LEFT, -1, saiz_penuh).x
	_semak(lebar_penuh <= nilai.size.x + 0.5,
		"P9: teks berat Player muat dalam kawasan (%.1f <= %.1f)" % [lebar_penuh, nilai.size.x])
	_semak(int(overd.get_theme_font_size("font_size")) == 5,
		"P10: fon Overweight! Player kekal tetap 5")
	ui.queue_free()
	layar.queue_free()
	await _tunggu(2)


func _jalan() -> void:
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	NetworkManager.nama = "monyet"
	get_window().size = Vector2i(280, 480)
	await _tunggu(4)
	var prefiks := "MP" if MODE == "mp" else "SP"
	print("[", prefiks, "] ujian label berat inventori")
	_uji_had_dan_helper()
	await _uji_ship()
	await _uji_player()
	NetworkManager.aktif = false
	NetworkManager.nama = ""
	_set_inv_berat(0.0)
	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
