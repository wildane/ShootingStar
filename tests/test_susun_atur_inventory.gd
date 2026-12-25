extends Node2D

## Ujian geometri headless susun atur panel inventory (Ship, BAG, Character,
## Storage): pager (< 1/1 >) tepat di tengah panel, anak panah Up/Down di sisi,
## dan kolum butang aksi mengisi tinggi dari bawah grid sampai bawah panel
## tanpa melimpah keluar panel. Lebar butang 46 px dikekalkan.

const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const STORAGE_SCENE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const ITEM_STEEL := {"id": "item_0009", "nama": "Steel", "ikon": null, "ikon_path": "", "scene_path": "", "kuantiti": 3}
const ITEM_WATER := {"id": "item_0010", "nama": "Bottle of Water", "ikon": null, "ikon_path": "", "scene_path": "", "kuantiti": 6}

func _typed(senarai: Array) -> Array[Dictionary]:
	var hasil: Array[Dictionary] = []
	for e in senarai:
		hasil.append(e)
	return hasil

class KapalPalsu extends Node2D:
	var simpanan: Array[Dictionary] = [{"id": "item_0009", "nama": "Steel", "ikon": null, "ikon_path": "", "scene_path": "", "kuantiti": 3}]
	func boleh_simpan(_id: String) -> bool: return true
	func bilangan_simpanan(_id: String) -> int: return 0
	func tambah_simpanan(_d: Dictionary, _b: int = 1) -> int: return 0
	func tolak_simpanan(_id: String, _b: int) -> int: return 0

var lulus: bool = true

func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _label_pager(pager: Control) -> Label:
	if pager == null:
		return null
	for a in pager.get_children():
		if a is Label:
			return a
	return null

func _semak_pager(awalan: String, panel: Control, pager: Control) -> void:
	var pr: Rect2 = panel.get_global_rect()
	var lbl := _label_pager(pager)
	_semak(lbl != null and absf(lbl.get_global_rect().get_center().x - pr.get_center().x) <= 1.0,
		"%s: pager di tengah panel (%.1f vs %.1f)"
		% [awalan, lbl.get_global_rect().get_center().x if lbl != null else 0.0, pr.get_center().x])
	_semak(pager != null and pr.encloses(pager.get_global_rect()),
		"%s: baris pager berada dalam panel" % awalan)

func _semak_anak_panah(awalan: String, panel: Control, pager: Control,
		down: Button, prev: Button, next: Button, up: Button) -> void:
	var pr: Rect2 = panel.get_global_rect()
	_semak(down != null and up != null and down.visible and up.visible,
		"%s: butang Down/Up kelihatan" % awalan)
	if down == null or up == null or prev == null or next == null:
		return
	var dr: Rect2 = down.get_global_rect()
	var ur: Rect2 = up.get_global_rect()
	var prr: Rect2 = prev.get_global_rect()
	var nr: Rect2 = next.get_global_rect()
	_semak(dr.end.x <= prr.position.x + 0.5 and ur.position.x >= nr.end.x - 0.5,
		"%s: anak panah Down di kiri dan Up di kanan pager" % awalan)
	_semak(pr.encloses(dr) and pr.encloses(ur),
		"%s: anak panah tidak melimpah keluar panel" % awalan)

func _semak_kolum(awalan: String, panel: Control, grid: Control,
		kolum_vbox: VBoxContainer, butang: Array, tinggi_min: float) -> void:
	if not is_instance_valid(kolum_vbox):
		_semak(false, "%s: kolum butang aksi wujud" % awalan)
		return
	var pr: Rect2 = panel.get_global_rect()
	var gr: Rect2 = grid.get_global_rect()
	var kr: Rect2 = kolum_vbox.get_global_rect()
	_semak(kr.position.y - gr.end.y >= -0.5 and kr.position.y - gr.end.y <= 8.0,
		"%s: kolum butang rapat dengan bawah grid (jarak %.1f px)" % [awalan, kr.position.y - gr.end.y])
	_semak(kr.size.y >= tinggi_min,
		"%s: kolum butang tinggi mengisi ruang (%.1f px)" % [awalan, kr.size.y])
	_semak(pr.encloses(kr) and pr.end.y - kr.end.y <= 14.0,
		"%s: kolum butang dari bawah grid sampai bawah panel tanpa melimpah (bawah %.1f/%.1f)"
		% [awalan, kr.end.y, pr.end.y])
	var semua_ok: bool = true
	var jumlah_tinggi: float = 0.0
	for b in butang:
		if b == null or not is_instance_valid(b) or not (b as Control).visible:
			continue
		var r: Rect2 = (b as Control).get_global_rect()
		jumlah_tinggi += r.size.y
		if absf(r.size.x - 46.0) > 0.5 or r.size.y < tinggi_min * 0.25 \
				or not pr.encloses(r) or not kr.grow(0.5).encloses(r):
			semua_ok = false
	_semak(jumlah_tinggi > 0.0 and semua_ok,
		"%s: butang aksi lebar 46 px, tinggi dan tidak keluar panel (jumlah tinggi %.1f px)"
		% [awalan, jumlah_tinggi])

func _jalan() -> void:
	await _tunggu(80)
	var kapal := KapalPalsu.new()
	add_child(kapal)

	# --- Ship Inventory ---
	var ship = SHIP_PANEL.new()
	add_child(ship)
	ship.sediakan(kapal, "kapal")
	ship.visible = true
	await _tunggu(80)
	_semak(ship.butang_use.visible and ship.butang_use.disabled \
		and ship.butang_drop.visible and ship.butang_drop.disabled \
		and ship.butang_drop_semua.visible and ship.butang_drop_semua.disabled,
		"SHIP: Use/Drop/Drop All kelihatan dan disabled tanpa pilihan")
	ship.call("_papar_keterangan", ITEM_STEEL, true)
	await _tunggu(80)
	_semak_pager("SHIP atas", ship, ship.pager_kapal)
	_semak_anak_panah("SHIP atas", ship, ship.pager_kapal,
		ship.butang_down_kapal, ship.butang_sebelum_kapal, ship.butang_selepas_kapal, ship.butang_up_kapal)
	_semak_pager("SHIP bawah", ship, ship.pager_beg)
	_semak_kolum("SHIP", ship, ship.grid_beg, ship.butang_drop.get_parent(),
		[ship.butang_use, ship.butang_drop, ship.butang_drop_semua], 78.0)
	_semak(ship.butang_use != null and ship.butang_use.visible and ship.butang_use.disabled \
		and ship.butang_drop.visible and not ship.butang_drop.disabled \
		and ship.butang_drop_semua.visible and not ship.butang_drop_semua.disabled,
		"SHIP: Steel dipilih -> Use disabled, Drop/Drop All aktif")
	kapal.simpanan = _typed([ITEM_WATER, ITEM_STEEL])
	ship.call("segarkan")
	ship.call("_papar_keterangan", ITEM_WATER, true)
	await _tunggu(80)
	_semak(ship.butang_use != null and ship.butang_use.visible and ship.butang_use.disabled \
		and ship.butang_use.text == "Use" and ship.butang_drop.visible \
		and not ship.butang_drop.disabled,
		"SHIP: Bottle of Water dari grid Ship -> Use disabled, Drop aktif")
	_semak_kolum("SHIP Use", ship, ship.grid_beg, ship.butang_drop.get_parent(),
		[ship.butang_use, ship.butang_drop, ship.butang_drop_semua], 78.0)

	# --- BAG INVENTORY ---
	var bag = SHIP_PANEL.new()
	add_child(bag)
	bag.sediakan(kapal, "beg")
	bag.visible = true
	await _tunggu(80)
	_semak_pager("BAG pager atas", bag, bag.pager_kapal)
	_semak_pager("BAG pager bawah", bag, bag.pager_beg)
	_semak_anak_panah("BAG atas", bag, bag.pager_kapal,
		bag.butang_down_kapal, bag.butang_sebelum_kapal, bag.butang_selepas_kapal, bag.butang_up_kapal)
	_semak(bag.butang_down_beg == null and bag.butang_up_beg == null
			and bag.find_child("ButangDownBeg", true, false) == null
			and bag.find_child("ButangUpBeg", true, false) == null,
		"BAG: tiada pasangan Up/Down bawah yang berulang")
	var bil_btn_beg: int = 0
	for a in bag.pager_beg.get_children():
		if a is Button:
			bil_btn_beg += 1
	_semak(bil_btn_beg == 2 and bag.butang_sebelum_beg.visible and bag.butang_selepas_beg.visible
			and bag.label_halaman_beg.visible and bag.label_halaman_beg.text == "1/1",
		"BAG: pager Player Inventory masih ada < 1/1 > sahaja (%d butang)" % bil_btn_beg)
	var close_bag := bag.find_child("ButtonTutup", true, false) as Button
	_semak(close_bag != null and bag.get_global_rect().encloses(close_bag.get_global_rect()),
		"BAG: butang Close kekal dalam panel")
	bag.call("_papar_keterangan", ITEM_STEEL, true)
	await _tunggu(80)
	_semak(bag.butang_use != null and bag.butang_use.visible and bag.butang_use.disabled \
		and bag.butang_drop.visible and not bag.butang_drop.disabled \
		and bag.butang_drop_semua.visible and not bag.butang_drop_semua.disabled,
		"BAG: Steel dipilih -> Use disabled, Drop/Drop All aktif")
	bag.call("_papar_keterangan", ITEM_WATER, true)
	await _tunggu(80)
	_semak(bag.butang_use != null and bag.butang_use.visible and bag.butang_use.disabled \
		and bag.butang_use.text == "Use" and bag.butang_drop.visible \
		and not bag.butang_drop.disabled,
		"BAG: Bottle of Water dari grid BAG -> Use disabled, Drop aktif")
	_semak_kolum("BAG", bag, bag.grid_beg, bag.butang_drop.get_parent(),
		[bag.butang_use, bag.butang_drop, bag.butang_drop_semua], 78.0)
	var br: Rect2 = bag.get_global_rect()
	_semak(br.size.is_equal_approx(Vector2(264.0, 472.0)),
		"BAG: panel kekal 264x472 dan muat skrin potret (%s)" % str(br.size))
	_semak(br.encloses(close_bag.get_global_rect())
			and close_bag.get_global_rect().position.y > bag.grid_beg.get_global_rect().end.y,
		"BAG: butang Close penuh di bawah grid dan dalam panel")
	var kr_bag: Rect2 = bag.butang_drop.get_parent().get_global_rect()
	_semak(absf(kr_bag.end.x - (br.end.x - 8.0)) <= 1.0,
		"BAG: kolum butang aksi di tepi kanan panel tanpa terpotong (%.1f vs %.1f)"
		% [kr_bag.end.x, br.end.x - 8.0])

	# --- Character / Player Inventory ---
	var player = SHIP_PANEL.new()
	add_child(player)
	player.sediakan(kapal, "pemain")
	player.visible = true
	await _tunggu(80)
	var inv = get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", [ITEM_STEEL])
	player.call("segarkan")
	await _tunggu(80)
	player.call("_papar_keterangan", ITEM_STEEL, false)
	await _tunggu(80)
	_semak_pager("CHARACTER pager", player, player.pager_beg)
	_semak_kolum("CHARACTER", player, player.grid_beg, player.butang_drop.get_parent(),
		[player.butang_use, player.butang_drop, player.butang_drop_semua], 78.0)

	# --- Storage Inventory ---
	var storage = STORAGE_SCENE.instantiate()
	add_child(storage)
	await _tunggu(80)
	storage.menu_ui.show()
	await _tunggu(80)
	storage.call("_papar_keterangan", ITEM_STEEL, true)
	if storage.butang_use != null:
		storage.butang_use.visible = true
	if storage.butang_drop != null:
		storage.butang_drop.visible = true
	if storage.butang_drop_semua != null:
		storage.butang_drop_semua.visible = true
	await _tunggu(80)
	_semak_pager("STORAGE atas", storage.menu_ui, storage.pager_simpanan)
	_semak_anak_panah("STORAGE atas", storage.menu_ui, storage.pager_simpanan,
		storage.butang_down_simpanan, storage.butang_sebelum_simpanan,
		storage.butang_selepas_simpanan, storage.butang_up_simpanan)
	_semak_pager("STORAGE bawah", storage.menu_ui, storage.pager_beg)
	# Sama seperti Ship/Player: butang Use/Drop/Drop All dalam kolum aksi,
	# selebar 46 px, tersusun Use -> Drop -> Drop All.
	_semak_kolum("STORAGE", storage.menu_ui, storage.grid_beg, storage.butang_drop.get_parent(),
		[storage.butang_use, storage.butang_drop, storage.butang_drop_semua], 78.0)
	var saiz_use: Vector2 = storage.butang_use.get_global_rect().size
	var saiz_storan: Vector2 = storage.butang_drop.get_global_rect().size
	_semak(absf(saiz_storan.x - 46.0) <= 0.5 and absf(saiz_use.x - 46.0) <= 0.5 \
		and absf(saiz_storan.y - saiz_use.y) <= 1.0 and saiz_storan.y >= 18.0,
		"STORAGE: tiga butang Use/Drop/Drop All sama saiz (Use %.1f x %.1f, Drop %.1f x %.1f)"
		% [saiz_use.x, saiz_use.y, saiz_storan.x, saiz_storan.y])
	var jarak_use_drop: float = storage.butang_drop.get_global_rect().position.y \
		- storage.butang_use.get_global_rect().end.y
	_semak(absf(jarak_use_drop - 2.0) <= 0.5,
		"STORAGE: jarak Use ke Drop 2 px (%.1f px)" % jarak_use_drop)
	var jarak_storan: float = storage.butang_drop_semua.get_global_rect().position.y \
		- storage.butang_drop.get_global_rect().end.y
	var jarak_ship: float = ship.butang_drop_semua.get_global_rect().position.y \
		- ship.butang_drop.get_global_rect().end.y
	_semak(absf(jarak_storan - jarak_ship) <= 0.5,
		"STORAGE: jarak antara Drop dan Drop All sama dengan Ship (%.1f px vs %.1f px)"
		% [jarak_storan, jarak_ship])
	var pr_storan: Rect2 = storage.menu_ui.get_global_rect()
	var kolum_storan: Rect2 = storage.butang_drop.get_parent().get_global_rect()
	_semak(absf(kolum_storan.end.x - (pr_storan.end.x - 8.0)) <= 1.0,
		"STORAGE: kolum butang berada di tepi kanan panel (%.1f vs %.1f)"
		% [kolum_storan.end.x, pr_storan.end.x - 8.0])
	# BAG guna saiz butang Use/Drop/Drop All yang sama dengan Storage.
	var saiz_bag_use: Vector2 = bag.butang_use.get_global_rect().size
	var saiz_bag_drop: Vector2 = bag.butang_drop.get_global_rect().size
	_semak(absf(saiz_bag_use.x - saiz_use.x) <= 0.5
			and absf(saiz_bag_use.y - saiz_use.y) <= 1.0
			and absf(saiz_bag_drop.x - saiz_storan.x) <= 0.5
			and absf(saiz_bag_drop.y - saiz_storan.y) <= 1.0,
		"BAG: saiz Use/Drop/Drop All sama dengan Storage (Use %.1f x %.1f vs %.1f x %.1f, Drop %.1f x %.1f vs %.1f x %.1f)"
		% [saiz_bag_use.x, saiz_bag_use.y, saiz_use.x, saiz_use.y,
			saiz_bag_drop.x, saiz_bag_drop.y, saiz_storan.x, saiz_storan.y])

	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
