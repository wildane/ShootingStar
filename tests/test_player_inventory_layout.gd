extends Node2D

## Ujian susun atur panel HUD Player Inventory (SP dan MP).
## SP: default
## MP: --mod=mp --url=ws://127.0.0.1:8899 (perlu fixture /tmp/inv_layout_mp)

const INVENTORI_UI := preload("res://scene/Inventory/PlayerInventory.tscn")
const ProfilRef := preload("res://scene/ui/ProfilPemain.gd")

class VitalPalsu extends Node:
	var hp: float = 10.0
	var max_hp: float = 10.0

class StatusPalsu extends Node:
	var hunger: float = 100.0
	var thirsty: float = 100.0
	var max_hunger: float = 100.0

var MODE := "sp"
var URL := "ws://127.0.0.1:8899"
var EMAIL := "layout@shootingstar.test"
var lulus: bool = true
var _init: bool = false
var _layar: Control = null
var _ui: Control = null
var _panel: Control = null
var _profil_ujian: Dictionary = {}

func _ready() -> void:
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

func _tunggu_sehingga(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())

func _on_init(_d) -> void:
	_init = true

func _item(n: int) -> Dictionary:
	return {
		"id": "item_uji_%02d" % n,
		"nama": "Item %02d" % n,
		"ikon": load("res://scene/Item/0009Steel/Image_steel.png"),
		"ikon_path": "res://scene/Item/0009Steel/Image_steel.png",
		"scene_path": "res://scene/Item/0009Steel/Steel.tscn",
		"kuantiti": 1,
	}

func _senarai_25() -> Array:
	var hasil: Array = []
	for i in range(1, 26):
		hasil.append(_item(i))
	return hasil

func _set_inv(senarai: Array) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)

func _cari_ui_inventori() -> Control:
	for nod in get_tree().get_nodes_in_group("UI_Dunia"):
		if is_instance_valid(nod) and nod is PlayerInventoryUI:
			return nod as Control
	return null

func _bil_berisi(grid: GridContainer) -> int:
	var n: int = 0
	for anak in grid.get_children():
		var data = anak.get("data")
		if typeof(data) == TYPE_DICTIONARY and not (data as Dictionary).is_empty():
			n += 1
	return n

func _sama_warna(a, b: Color) -> bool:
	if not (a is Color):
		return false
	return (a as Color).is_equal_approx(b)

func _semak_susun(panel: Control, awalan: String) -> void:
	var pr: Rect2 = panel.get_global_rect()
	var vr: Rect2 = get_viewport().get_visible_rect()
	_semak(pr.size.is_equal_approx(Vector2(264.0, 472.0)),
		"%s1: saiz panel kekal 264x472 (%s)" % [awalan, str(pr.size)])
	_semak(pr.position.x >= -0.5 and pr.position.y >= -0.5
		and pr.end.x <= vr.size.x + 0.5 and pr.end.y <= vr.size.y + 0.5,
		"%s2: panel muat skrin 280x480 (rect %s)" % [awalan, str(pr)])

	# --- Bar status: tiada kotak/outline, ikon/label/nilai/bar kekal, rapat
	# dengan kepala pemain tanpa bertindih atau terpotong.
	var base := panel.find_child("BaseState", true, false) as TextureRect
	var rambut := panel.find_child("LapisanRambut", true, false) as TextureRect
	var stat := panel.find_child("RuangStatPemain", true, false) as Control
	_semak(base != null and stat != null and base.texture != null and rambut != null,
		"%s3: kepala berlapis dan ruang status wujud" % awalan)
	var base_r: Rect2 = base.get_global_rect()
	var stat_r: Rect2 = stat.get_global_rect()
	var tex: Texture2D = base.texture
	var lebar_gambar: float = base_r.size.y * (float(tex.get_width()) / float(tex.get_height()))
	var gambar_r := Rect2(base_r.position.x + (base_r.size.x - lebar_gambar) * 0.5,
		base_r.position.y, lebar_gambar, base_r.size.y)
	_semak(stat_r.position.x >= base_r.end.x - 0.01,
		"%s4: ruang status tidak bertindih kepala (stat %.1f >= kepala %.1f)"
		% [awalan, stat_r.position.x, base_r.end.x])
	_semak(not stat_r.intersects(gambar_r) and stat_r.position.x - gambar_r.end.x <= 30.0,
		"%s5: kepala tidak bertindih status dan masih rapat (jarak %.1f px)"
		% [awalan, stat_r.position.x - gambar_r.end.x])
	var gaya_uji: int = int(_profil_ujian.get("gaya_rambut", ProfilRef.gaya_untuk("lelaki")))
	var lap_uji: Dictionary = ProfilRef.lapisan_gaya(gaya_uji)
	var akhiran_k: String = "lapisan/%s/kepala_%d_kulit.png" % [str(lap_uji.get("jantina", "lelaki")), gaya_uji]
	var akhiran_r: String = "lapisan/%s/kepala_%d_rambut.png" % [str(lap_uji.get("jantina", "lelaki")), gaya_uji]
	var path_k: String = base.texture.resource_path if base.texture != null else ""
	var path_r: String = rambut.texture.resource_path if rambut != null and rambut.texture != null else ""
	var mat_k: ShaderMaterial = base.material as ShaderMaterial
	var mat_r: ShaderMaterial = null
	if rambut != null and rambut.material is ShaderMaterial:
		mat_r = rambut.material as ShaderMaterial
	var kulit_uji: int = int(_profil_ujian.get("warna_kulit", 0))
	var warna_rambut_uji: int = int(_profil_ujian.get("warna_rambut", 0))
	_semak(path_k.ends_with(akhiran_k) and path_r.ends_with(akhiran_r)
			and mat_k != null and mat_r != null
			and int(mat_k.get_shader_parameter("mod_lapisan")) == 1
			and int(mat_r.get_shader_parameter("mod_lapisan")) == 2
			and _sama_warna(mat_k.get_shader_parameter("warna_kulit"), ProfilRef.warna_kulit_ke(kulit_uji))
			and _sama_warna(mat_k.get_shader_parameter("warna_rambut"), ProfilRef.warna_rambut_ke(warna_rambut_uji))
			and _sama_warna(mat_r.get_shader_parameter("warna_kulit"), ProfilRef.warna_kulit_ke(kulit_uji))
			and _sama_warna(mat_r.get_shader_parameter("warna_rambut"), ProfilRef.warna_rambut_ke(warna_rambut_uji)),
		"%s5b: kulit + rambut guna lapisan dan warna pilihan (%s | %s)" % [awalan, path_k, path_r])
	var nama_pemain := panel.find_child("LabelNamaPemain", true, false) as Label
	var jantina_pemain := panel.find_child("LabelJantinaPemain", true, false) as Label
	var nama_uji: String = str(_profil_ujian.get("nama_pemain", "Player"))
	var gender_uji: String = "Female" if str(_profil_ujian.get("jantina", "lelaki")) == "perempuan" else "Male"
	_semak(nama_pemain != null and jantina_pemain != null
			and nama_pemain.text == "Name : %s" % nama_uji
			and jantina_pemain.text == "Gender : %s" % gender_uji
			and nama_pemain.get_theme_color("font_color").is_equal_approx(Color(0.82, 0.95, 1.0, 1.0)),
		"%s5c: teks Name/Gender betul dan ikut tema cyan (%s | %s)" % [awalan,
			nama_pemain.text if nama_pemain != null else "tiada",
			jantina_pemain.text if jantina_pemain != null else "tiada"])
	if nama_pemain != null and jantina_pemain != null and base != null:
		var nr: Rect2 = nama_pemain.get_global_rect()
		var jr: Rect2 = jantina_pemain.get_global_rect()
		var gap_kepala: float = nr.position.y - base_r.end.y
		_semak(gap_kepala >= -0.01 and gap_kepala <= 8.0
				and jr.position.y >= nr.end.y - 0.01
				and pr.encloses(nr) and pr.encloses(jr)
				and nr.end.x <= stat_r.position.x + 0.5,
			"%s5d: Name/Gender di bawah kepala dengan gap kecil dan tidak bertindih (gap %.1f px)"
			% [awalan, gap_kepala])
	var jangka := [["Health", "10.0 / 10.0"], ["Hunger", "100.0 / 100.0"], ["Thirsty", "100.0 / 100.0"]]
	var status_ok := true
	var kotak_ok := true
	var dalam_ok := true
	for pasangan in jangka:
		var id: String = pasangan[0]
		var kotak := panel.find_child("BarStatus_%s" % id, true, false) as Control
		var ikon := panel.find_child("Ikon_%s" % id, true, false) as TextureRect
		var label := panel.find_child("Label_%s" % id, true, false) as Label
		var nilai := panel.find_child("Nilai_%s" % id, true, false) as Label
		var bar := panel.find_child("Fill_%s" % id, true, false) as ProgressBar
		if kotak == null or ikon == null or label == null or nilai == null or bar == null:
			status_ok = false
			continue
		var gaya = kotak.get_theme_stylebox("panel")
		if not (gaya is StyleBoxEmpty):
			kotak_ok = false
		if ikon.texture == null or label.text != id or not nilai.text.contains("/") \
				or nilai.text.begins_with("--") or not bar.visible:
			status_ok = false
		var kr: Rect2 = kotak.get_global_rect()
		for anak in [ikon, label, nilai, bar]:
			var ar: Rect2 = (anak as Control).get_global_rect()
			if ar.position.x < kr.position.x - 0.5 or ar.position.y < kr.position.y - 0.5 \
					or ar.end.x > kr.end.x + 0.5 or ar.end.y > kr.end.y + 0.5 \
					or not pr.encloses(ar):
				dalam_ok = false
	_semak(kotak_ok, "%s6: tiada kotak/latar atau outline pada setiap status" % awalan)
	_semak(status_ok, "%s7: ikon, label, nilai dan bar status kekal betul" % awalan)
	_semak(dalam_ok, "%s8: elemen status tidak terpotong atau keluar panel" % awalan)

	# --- Tiada kotak search; INVENTORY dan grid rapat tanpa ruang kosong.
	var tajuk := panel.find_child("TajukInventory", true, false) as Label
	var grid := panel.get("grid_beg") as GridContainer
	var scroll := panel.get("scroll_beg") as ScrollContainer
	var pager := panel.get("pager_beg") as HBoxContainer
	var keterangan := panel.find_child("Keterangan", true, false) as Control
	var tutup := panel.find_child("CloseButton", true, false) as Button
	_semak(tajuk != null and grid != null and scroll != null \
		and pager != null and keterangan != null and tutup != null,
		"%s9: semua bahagian panel Player Inventory wujud" % awalan)
	if tajuk == null or grid == null or scroll == null or pager == null \
			or keterangan == null or tutup == null:
		return
	_semak(panel.get("search_line_edit") == null
		and panel.find_child("BarisCarian", true, false) == null
		and panel.find_child("Search", true, false) == null,
		"%s9b: Player Inventory tiada kotak search" % awalan)
	var tr: Rect2 = tajuk.get_global_rect()
	var gr: Rect2 = grid.get_global_rect()
	var sr: Rect2 = scroll.get_global_rect()
	var pr2: Rect2 = pager.get_global_rect()
	var kr2: Rect2 = keterangan.get_global_rect()
	var cr: Rect2 = tutup.get_global_rect()
	var gap_tajuk_grid: float = gr.position.y - tr.end.y
	_semak(gap_tajuk_grid >= -0.01 and gap_tajuk_grid <= 6.0,
		"%s10: teks INVENTORY rapat dengan grid tanpa baris search (jarak %.1f px)" % [awalan, gap_tajuk_grid])
	_semak(absf(gr.size.y - sr.size.y) <= 1.0,
		"%s11: grid mengisi tinggi penuh ruang grid (%.1f vs %.1f px)" % [awalan, gr.size.y, sr.size.y])
	_semak(gr.end.y <= pr2.position.y + 0.01 and pr2.end.y <= kr2.position.y + 0.01 \
		and kr2.end.y <= cr.position.y + 0.01,
		"%s12: grid, pager, keterangan dan Close tidak bertindih" % awalan)
	_semak(pr.encloses(tr) and pr.encloses(gr) and pr.encloses(sr) \
		and pr.encloses(pr2) and pr.encloses(kr2) and pr.encloses(cr),
		"%s13: semua bahagian berada dalam panel 264x472" % awalan)
	_semak(grid.get_child_count() == 20,
		"%s14: grid 5x4 masih 20 slot (%d)" % [awalan, grid.get_child_count()])
	var slot0 = grid.get_child(0) as Control
	_semak(slot0 != null and slot0.size.x >= 36.5 and slot0.size.x <= 38.0,
		"%s14b: saiz slot dibesarkan mengisi ruang search (%.1f px)" % [awalan, slot0.size.x if slot0 != null else 0.0])

func _semak_fungsi(panel: Control, awalan: String) -> void:
	var grid := panel.get("grid_beg") as GridContainer
	var label := panel.get("label_halaman_beg") as Label
	var btn_next := panel.get("butang_selepas_beg") as Button
	var btn_prev := panel.get("butang_sebelum_beg") as Button
	await _tunggu(80)
	_semak(_bil_berisi(grid) == 20 and label.text == "1/2" and not btn_next.disabled,
		"%s15: halaman 1 papar 20 item (label %s, berisi %d)" % [awalan, label.text, _bil_berisi(grid)])
	btn_next.pressed.emit()
	await _tunggu(80)
	_semak(_bil_berisi(grid) == 5 and label.text == "2/2" and btn_next.disabled \
		and not btn_prev.disabled,
		"%s16: halaman 2 papar 5 item (label %s, berisi %d)" % [awalan, label.text, _bil_berisi(grid)])
	btn_prev.pressed.emit()
	await _tunggu(80)
	_semak(_bil_berisi(grid) == 20 and label.text == "1/2",
		"%s17: butang sebelum kembali ke halaman 1" % awalan)
	_semak(panel.get("search_line_edit") == null
		and panel.find_child("BarisCarian", true, false) == null,
		"%s18: tiada kotak search dalam Player Inventory" % awalan)
	_semak(_bil_berisi(grid) == 20 and label.text == "1/2",
		"%s20: semua 25 item kekal dipapar tanpa tapisan search" % awalan)

func _semak_info_penuh(panel: Control, awalan: String) -> void:
	var now: float = Time.get_unix_time_from_system()
	var data := {
		"id": "item_0035", "nama": "Fish Soup", "kuantiti": 1,
		"ikon": null, "masa_tamat": [now + 596.0],
	}
	panel.call("_papar_keterangan", data, false)
	await _tunggu(80)
	var ket := panel.find_child("Keterangan", true, false) as Control
	var bungkus := panel.find_child("TeksKeterangan", true, false) as Control
	var nama := panel.find_child("LabelNama", true, false) as Label
	var butiran := panel.find_child("LabelButiran", true, false) as Label
	var maklumat := panel.find_child("LabelMaklumat", true, false) as RichTextLabel
	var tutup := panel.find_child("CloseButton", true, false) as Button
	if ket == null or bungkus == null or nama == null or butiran == null \
			or maklumat == null or tutup == null:
		_semak(false, "%s26: bahagian ruang info wujud" % awalan)
		return
	var kr: Rect2 = ket.get_global_rect()
	_semak(absf(kr.size.y - 50.0) <= 0.5 and absf(bungkus.size.y - 50.0) <= 0.5,
		"%s26: ruang info tetap 50 px sama seperti Ship Inventory (%.1f px)"
		% [awalan, kr.size.y])
	_semak(nama.text == "Fish Soup" and butiran.text.begins_with("1 units - Expires in ")
		and maklumat.visible and maklumat.text != "",
		"%s27: info Fish Soup, masa tamat dan baris stat dipapar" % awalan)
	var mr: Rect2 = maklumat.get_global_rect()
	_semak(kr.encloses(nama.get_global_rect()) and kr.encloses(butiran.get_global_rect())
		and kr.encloses(mr) and mr.end.y <= tutup.get_global_rect().position.y + 0.5,
		"%s28: teks info penuh dalam ruang info dan tidak dipotong Close" % awalan)
	var ikon := panel.find_child("IkonKeterangan", true, false) as TextureRect
	if ikon == null:
		_semak(false, "%s26b: nod IkonKeterangan wujud" % awalan)
	else:
		var ir: Rect2 = ikon.get_global_rect()
		var tr: Rect2 = bungkus.get_global_rect()
		_semak(absf(ir.size.x - 40.0) <= 0.5 and absf(ir.size.y - 40.0) <= 0.5 \
				and not ir.intersects(tr) and ir.end.x <= tr.position.x + 0.5 \
				and kr.encloses(ir) and absf(ir.get_center().y - kr.get_center().y) <= 1.0,
			"%s26b: ikon info kecil 40x40 di kiri teks, sejajar dan tanpa bertindih (susun atur Storage)" % awalan)
		# Steel 98 units (Weight 294): ikon dan teks tidak bertindih.
		var steel := {
			"id": "item_0009", "nama": "Steel", "kuantiti": 98,
			"ikon": load("res://scene/Item/0009Steel/Image_steel.png"),
			"ikon_path": "res://scene/Item/0009Steel/Image_steel.png",
		}
		panel.call("_papar_keterangan", steel, false)
		await _tunggu(80)
		var ir2: Rect2 = ikon.get_global_rect()
		var tr2: Rect2 = bungkus.get_global_rect()
		var nr2: Rect2 = nama.get_global_rect()
		var br2: Rect2 = butiran.get_global_rect()
		var mr2: Rect2 = maklumat.get_global_rect()
		_semak(nama.text == "Steel" and butiran.text.begins_with("98 units") \
				and absf(ir2.size.x - 40.0) <= 0.5 and absf(ir2.size.y - 40.0) <= 0.5 \
				and not ir2.intersects(tr2) and ir2.end.x <= tr2.position.x + 0.5 \
				and not ir2.intersects(nr2) and not ir2.intersects(br2) \
				and tr2.encloses(nr2) and tr2.encloses(br2) \
				and (not maklumat.visible or tr2.encloses(mr2)),
			"%s26c: Steel 98 units ikon kecil di kiri; nama/unit/weight di kanan tanpa bertindih" % awalan)
	panel.call("_kosongkan_keterangan")

func _semak_buka_tutup(ui: Control, panel: Control, awalan: String) -> void:
	var close := panel.find_child("CloseButton", true, false) as Button
	_semak(ui.visible and panel.visible, "%s21: panel Player Inventory terbuka" % awalan)
	close.pressed.emit()
	await _tunggu(100)
	_semak(not ui.visible, "%s22: Close menutup panel Player Inventory" % awalan)
	ui.call("show_inventory")
	await _tunggu(100)
	_semak(ui.visible and panel.visible, "%s23: panel boleh dibuka semula selepas Close" % awalan)

func _jalan_sp() -> void:
	get_window().size = Vector2i(280, 480)
	await _tunggu(60)
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.user_id = ""
	NetworkManager.email = ""
	_set_inv(_senarai_25())

	var pemain := CharacterBody2D.new()
	pemain.name = "PemainUjian"
	add_child(pemain)
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	var vital := VitalPalsu.new()
	vital.name = "HealthComponent"
	pemain.add_child(vital)
	var status := StatusPalsu.new()
	status.name = "StatusPemain"
	pemain.add_child(status)
	_profil_ujian = {
		"nama_pemain": "Wildan", "jantina": "lelaki",
		"warna_kulit": 2, "warna_rambut": 4, "gaya_rambut": 30,
	}
	pemain.set_meta("nama_pemain", "Wildan")
	pemain.set_meta("jantina", "lelaki")
	pemain.set_meta("warna_kulit", 2)
	pemain.set_meta("warna_rambut", 4)
	pemain.set_meta("gaya_rambut", 30)

	_layar = Control.new()
	_layar.name = "LayarUji"
	_layar.position = Vector2.ZERO
	_layar.size = Vector2(280.0, 480.0)
	add_child(_layar)
	_ui = INVENTORI_UI.instantiate()
	_layar.add_child(_ui)
	await _tunggu(80)
	_semak(not _ui.visible, "sp0: panel HUD bermula tersembunyi")
	_ui.call("show_inventory")
	await _tunggu(120)
	_panel = _ui.get("_panel") as Control
	await _semak_susun(_panel, "sp")
	await _semak_info_penuh(_panel, "sp")
	await _semak_fungsi(_panel, "sp")
	await _semak_buka_tutup(_ui, _panel, "sp")

	# Desktop: panel kekal 264x472, berada di tengah dan susun atur tidak pecah.
	_layar.size = Vector2(1280.0, 720.0)
	get_window().size = Vector2i(1280, 720)
	await _tunggu(120)
	var pr: Rect2 = _panel.get_global_rect()
	var tengah: Vector2 = pr.get_center()
	_semak(pr.size.is_equal_approx(Vector2(264.0, 472.0)) \
		and absf(tengah.x - 640.0) <= 1.5 and absf(tengah.y - 360.0) <= 1.5,
		"sp24: desktop 1280x720 panel kekal 264x472 di tengah (%s)" % str(pr))
	var tajuk := _panel.find_child("TajukInventory", true, false) as Label
	var grid := _panel.get("grid_beg") as GridContainer
	var gap: float = grid.get_global_rect().position.y - tajuk.get_global_rect().end.y
	_semak(gap >= -0.01 and gap <= 6.0,
		"sp25: desktop INVENTORY kekal rapat dengan grid tanpa search (jarak %.1f px)" % gap)

func _proses_tunggu(ms: int) -> void:
	await _tunggu(ms)

func _jalan_mp() -> void:
	NetworkManager.init_received.connect(_on_init)
	NetworkManager.connect_server(URL, EMAIL, "Layout")
	if not await _tunggu_sehingga(8000, func(): return _init):
		_semak(false, "mpA0: klien bersambung ke server ujian 8899 dan terima init")
		return
	get_window().size = Vector2i(280, 480)
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	var level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(level)
	await _tunggu(1200)
	_ui = _cari_ui_inventori()
	_semak(_ui != null, "mpA0: panel HUD Player Inventory wujud dalam level_3")
	if _ui == null:
		NetworkManager.putuskan()
		return
	var inv := get_node("/root/InventoryManager")
	var dapat := await _tunggu_sehingga(5000, func(): return inv.senarai_barang.size() >= 25)
	_semak(dapat and inv.senarai_barang.size() == 25,
		"mpA1: inventori MP disegerakkan (25 item, ada %d)" % inv.senarai_barang.size())
	_semak(not _ui.visible, "mpA2: panel HUD bermula tersembunyi")
	_profil_ujian = {
		"nama_pemain": "Layout", "jantina": "perempuan",
		"warna_kulit": 4, "warna_rambut": 6, "gaya_rambut": 88,
	}
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node and bool(p.get_meta("local", false)):
			p.set_meta("jantina", "perempuan")
			p.set_meta("warna_kulit", 4)
			p.set_meta("warna_rambut", 6)
			p.set_meta("gaya_rambut", 88)
			if p.has_meta("nama_pemain"):
				p.remove_meta("nama_pemain")
			break
	_ui.call("show_inventory")
	await _tunggu(160)
	_panel = _ui.get("_panel") as Control
	await _semak_susun(_panel, "mp")
	await _semak_info_penuh(_panel, "mp")
	await _semak_fungsi(_panel, "mp")
	await _semak_buka_tutup(_ui, _panel, "mp")
	NetworkManager.putuskan()

func _jalan() -> void:
	if MODE == "mp":
		await _jalan_mp()
	else:
		await _jalan_sp()
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
