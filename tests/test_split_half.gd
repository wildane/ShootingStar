extends Node2D

## Ujian headless Split Half + susun atur pager rapat (SP & MP):
## - Pager: Down, <, n/n, >, Up (atau < n/n > Player) rapat & seimbang.
## - Butang Split Half PNG glow biru 28x28 di kanan grid: baris pertama untuk
##   Player/Bag/Storage, baris kedua untuk Ship.
## - Split genap 10 -> 5+5, ganjil 9 -> 5+4 (separuh besar kekal slot asal).
## - Item 1 unit / non-stack / halaman penuh: tiada perubahan, tiada drop.
## - Ship, Bag, Storage, Player; section atas & bawah; berat kekal.
## - Timer makanan aktif & bekas berhenti dipecah tanpa reset.
## - MP: server sebenar untuk inventori_belah, kapal_belah, beg_belah,
##   storage_aksi (sumber simpanan & pemain).
## Jalankan: --mod=sp (default) atau -- --mod=mp

const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const STORAGE_SCENE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const SUSUN := preload("res://scene/Inventory/InventoriSusun.gd")
const STATUS := preload("res://scene/astro/StatusPemain.gd")
const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")

const IKON_STEEL := "res://scene/Item/0009Steel/Image_steel.png"
const IKON_SILICA := "res://scene/Item/0003RawSilica/Image_495.png"
const IKON_IRON := "res://scene/Item/0001BasicIronOre/Image_959.png"
const IKON_WATER := "res://scene/Item/0010BottleOfWater/Image_water.png"
const IKON_GUN := "res://scene/Item/0043Pistol/Image_pistol.png"

const DATA_DIR := "/tmp/ss_split_half_mp_test"
const PORT := 8895
const PORT_ENET := 8894
const EMAIL := "split.half@shootingstar.test"
const POS_KAPAL := Vector2(141.0, 180.0)
const POS_STOR := Vector2(205.0, 180.0)
const POS_BEG := Vector2(175.0, 205.0)
const POS_PEMAIN := Vector2(175.0, 200.0)

class KapalPalsu extends Node2D:
	var simpanan: Array[Dictionary] = []
	var nama_kapal: String = "Ship"
	func boleh_simpan(_id: String) -> bool: return true
	func bilangan_simpanan(id: String) -> int:
		var n := 0
		for e in simpanan:
			if str(e.get("id", "")) == id:
				n += int(e.get("kuantiti", 0))
		return n
	func tambah_simpanan(d: Dictionary, b: int = 1) -> int:
		var e: Dictionary = {"id": str(d.get("id", "")), "nama": str(d.get("nama", "Item")),
			"ikon": d.get("ikon"), "ikon_path": str(d.get("ikon_path", "")),
			"scene_path": str(d.get("scene_path", "")), "kuantiti": b}
		simpanan.append(e)
		return b
	func tolak_simpanan(id: String, b: int) -> int:
		for e in simpanan:
			if str(e.get("id", "")) == id:
				var ambil: int = mini(int(e.get("kuantiti", 0)), b)
				e["kuantiti"] = int(e.get("kuantiti", 0)) - ambil
				if int(e.get("kuantiti", 0)) <= 0:
					simpanan.erase(e)
				return ambil
		return 0

var MODE := "sp"
var URL := "ws://127.0.0.1:%d" % PORT
var lulus: bool = true
var _pid: int = -1
var _init := false
var _level: Node = null

func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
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

func _tunggu_syarat(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())

func _laluan_ikon(id: String) -> String:
	match id:
		"item_0009": return IKON_STEEL
		"item_0003": return IKON_SILICA
		"item_0001": return IKON_IRON
		"item_0010": return IKON_WATER
		"item_0043": return IKON_GUN
		"item_0034": return IKON_STEEL
	return IKON_STEEL

func _nama(id: String) -> String:
	match id:
		"item_0009": return "Steel"
		"item_0003": return "Raw Silica"
		"item_0001": return "Basic Iron Ore"
		"item_0010": return "Bottle of Water"
		"item_0043": return "Basic EVA Blaster"
		"item_0034": return "Cooked Fish"
	return "Item"

func _item(id: String, qty: int = 1) -> Dictionary:
	var ip := _laluan_ikon(id)
	var tex: Texture2D = load(ip) as Texture2D if ResourceLoader.exists(ip) else null
	return {"id": id, "nama": _nama(id), "ikon": tex, "ikon_path": ip,
		"scene_path": "", "kuantiti": qty}

func _entri_data(id: String, qty: int) -> Dictionary:
	return {"id": id, "nama": _nama(id), "ikon_path": _laluan_ikon(id),
		"scene_path": "", "kuantiti": qty}

func _typed(senarai: Array) -> Array[Dictionary]:
	var hasil: Array[Dictionary] = []
	for e in senarai:
		hasil.append(e)
	return hasil

func _set_inv(senarai: Array) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)

func _senarai_inv() -> Array:
	var inv := get_node("/root/InventoryManager")
	var s = inv.get("senarai_barang")
	return s if typeof(s) == TYPE_ARRAY else []

func _entri_id(senarai, id: String):
	if typeof(senarai) != TYPE_ARRAY:
		return null
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			return e
	return null

func _bil_entri(senarai, id: String) -> int:
	var n := 0
	if typeof(senarai) != TYPE_ARRAY:
		return 0
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += 1
	return n

func _kuantiti_entri(senarai, id: String) -> Array:
	var hasil: Array = []
	if typeof(senarai) != TYPE_ARRAY:
		return hasil
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			hasil.append(int(e.get("kuantiti", 0)))
	return hasil

func _total_id(senarai, id: String) -> int:
	var n := 0
	for q in _kuantiti_entri(senarai, id):
		n += int(q)
	return n

func _berat(senarai) -> float:
	return STATUS.berat_senarai(senarai if typeof(senarai) == TYPE_ARRAY else [])

func _slot_q(grid: GridContainer) -> Array:
	var hasil: Array = []
	if grid == null or not is_instance_valid(grid):
		return hasil
	for s in grid.get_children():
		var d = s.get("data")
		if typeof(d) == TYPE_DICTIONARY and not (d as Dictionary).is_empty():
			hasil.append("%s:%d" % [str(d.get("id", "")), int(d.get("kuantiti", 0))])
	return hasil

func _bil_slot_id(grid: GridContainer, id: String, qty: int = -1) -> int:
	var n := 0
	for s in _slot_q(grid):
		var t := str(s)
		if t.begins_with(id + ":") and (qty < 0 or t == "%s:%d" % [id, qty]):
			n += 1
	return n

func _tekan_belah(panel, data: Variant, dari_atas: bool) -> void:
	if data == null:
		return
	panel.call("_papar_keterangan", data, dari_atas)
	await get_tree().process_frame
	panel.butang_belah.pressed.emit()
	await get_tree().process_frame

# ---------- Semakan geometri ----------
func _semak_pager_rapat(awalan: String, panel: Control, pager: HBoxContainer,
		down: Button, prev: Button, label: Label, next: Button, up: Button) -> void:
	var pr: Rect2 = panel.get_global_rect()
	_semak(pager != null and label != null, awalan + ": pager wujud")
	if pager == null or label == null or prev == null or next == null:
		return
	var lr: Rect2 = label.get_global_rect()
	_semak(absf(lr.get_center().x - pr.get_center().x) <= 1.0,
		"%s: label pager di tengah panel (%.1f vs %.1f)"
		% [awalan, lr.get_center().x, pr.get_center().x])
	_semak(pr.encloses(pager.get_global_rect()), awalan + ": pager dalam panel")
	var prr: Rect2 = prev.get_global_rect()
	var nr: Rect2 = next.get_global_rect()
	_semak(prr.end.x <= lr.position.x + 0.5, awalan + ": '<' tidak tindih label")
	_semak(nr.position.x >= lr.end.x - 0.5, awalan + ": '>' di kanan label")
	var jarak_kiri: float = lr.position.x - prr.position.x
	var jarak_kanan: float = nr.end.x - lr.end.x
	_semak(absf(jarak_kanan - jarak_kiri) <= 1.0,
		"%s: '<' dan '>' pada kedudukan seimbang (kiri %.1f, kanan %.1f)"
		% [awalan, jarak_kiri, jarak_kanan])
	# Jarak rapat: Prev <-> label dan label <-> Next tidak lebih 6 px.
	var gap_pager_kiri: float = lr.position.x - prr.end.x
	var gap_pager_kanan: float = nr.position.x - lr.end.x
	_semak(gap_pager_kiri <= 6.5 and gap_pager_kanan <= 6.5,
		"%s: jarak '< n/n >' rapat (%.1f px, %.1f px)"
		% [awalan, gap_pager_kiri, gap_pager_kanan])
	if down != null and up != null:
		var dr: Rect2 = down.get_global_rect()
		var ur: Rect2 = up.get_global_rect()
		_semak(dr.end.x <= prr.position.x + 0.5 and ur.position.x >= nr.end.x - 0.5,
			awalan + ": Down kiri '<', Up kanan '>'")
		var gap_d: float = absf(prr.position.x - dr.end.x)
		var gap_u: float = absf(ur.position.x - nr.end.x)
		_semak(gap_d <= 6.5 and gap_u <= 6.5,
			"%s: jarak Down/Up rapat dengan '< >' (%.1f px, %.1f px)"
			% [awalan, gap_d, gap_u])
		var tengah_du: float = (dr.get_center().x + ur.get_center().x) * 0.5
		_semak(absf(tengah_du - lr.get_center().x) <= 1.0,
			"%s: susun atur seimbang di tengah (%.1f vs %.1f)"
			% [awalan, tengah_du, lr.get_center().x])
		_semak(pr.encloses(dr) and pr.encloses(ur),
			awalan + ": semua anak panah dalam panel")

func _semak_butang_belah(awalan: String, panel: Control, grid: GridContainer,
		label_berat: Label = null, btn_override = null, indeks_baris: int = 5,
		nama_baris: String = "kedua") -> void:
	var btn = btn_override if btn_override != null else panel.get("butang_belah")
	_semak(btn != null and is_instance_valid(btn) and btn.visible,
		awalan + ": butang Split Half wujud & kelihatan")
	if btn == null or not is_instance_valid(btn) or not is_instance_valid(grid):
		return
	var br: Rect2 = btn.get_global_rect()
	var pr: Rect2 = panel.get_global_rect()
	var gr: Rect2 = grid.get_global_rect()
	_semak(br.size.is_equal_approx(Vector2(28.0, 28.0)),
		"%s: saiz butang Split Half 28x28 (%s)" % [awalan, str(br.size)])
	_semak(btn.icon != null and btn.icon.resource_path.ends_with("ikon_split_half.png"),
		awalan + ": ikon PNG Split Half digunakan")
	_semak(btn.tooltip_text == "Split Half", awalan + ": tooltip English 'Split Half'")
	_semak(pr.encloses(br), awalan + ": butang Split Half dalam panel")
	_semak(br.position.x >= gr.end.x - 0.5,
		"%s: butang di kanan grid (%.1f vs %.1f)" % [awalan, br.position.x, gr.end.x])
	var slot: Control = grid.get_child(mini(indeks_baris, grid.get_child_count() - 1)) as Control
	if slot != null:
		_semak(absf(br.get_center().y - slot.get_global_rect().get_center().y) <= 1.5,
			awalan + ": butang sebaris baris %s grid" % nama_baris)
	var tindih := false
	for anak in grid.get_children():
		if anak is Control and (anak as Control).visible and br.intersects((anak as Control).get_global_rect()):
			tindih = true
			break
	_semak(not tindih, awalan + ": butang tidak tindih mana-mana slot grid")
	if label_berat != null and is_instance_valid(label_berat) and label_berat.visible:
		_semak(not br.intersects(label_berat.get_global_rect()),
			awalan + ": butang tidak tindih label berat")

func _semak_pager_panel(awalan: String, panel, pager: HBoxContainer, pager_bawah: HBoxContainer = null) -> void:
	_semak_pager_rapat(awalan + " atas", panel, pager,
		panel.get("butang_down_kapal") if panel.get("butang_down_kapal") != null else panel.get("butang_down_simpanan"),
		panel.get("butang_sebelum_kapal") if panel.get("butang_sebelum_kapal") != null else panel.get("butang_sebelum_simpanan"),
		panel.get("label_halaman_kapal") if panel.get("label_halaman_kapal") != null else panel.get("label_halaman_simpanan"),
		panel.get("butang_selepas_kapal") if panel.get("butang_selepas_kapal") != null else panel.get("butang_selepas_simpanan"),
		panel.get("butang_up_kapal") if panel.get("butang_up_kapal") != null else panel.get("butang_up_simpanan"))
	if pager_bawah != null:
		_semak_pager_rapat(awalan + " bawah", panel, pager_bawah,
			null, panel.get("butang_sebelum_beg"), panel.get("label_halaman_beg"),
			panel.get("butang_selepas_beg"), null)

# ==========================================================
# SP
# ==========================================================
func _uji_sp() -> void:
	var inv_asal = _senarai_inv().duplicate(true)

	# ---------- Susun atur pager + butang Split Half: Ship ----------
	var kapal := KapalPalsu.new()
	add_child(kapal)
	kapal.simpanan = _typed([_item("item_0009", 10), _item("item_0003", 9),
		_item("item_0043", 1), _item("item_0010", 1)])
	_set_inv([_item("item_0009", 10), _item("item_0003", 9), _item("item_0043", 1)])
	var ship = SHIP_PANEL.new()
	add_child(ship)
	ship.sediakan(kapal, "kapal")
	ship.visible = true
	await _tunggu(100)
	_semak_pager_panel("SHIP", ship, ship.pager_kapal, ship.pager_beg)
	_semak_butang_belah("SHIP", ship, ship.grid_kapal, ship.label_berat_kapal)

	# Genap 10 -> 5 + 5 (section atas)
	var berat_kapal_asal: float = _berat(kapal.simpanan)
	var berat_pemain_asal: float = _berat(_senarai_inv())
	await _tekan_belah(ship, _entri_id(kapal.simpanan, "item_0009"), true)
	_semak(_kuantiti_entri(kapal.simpanan, "item_0009") == [5, 5],
		"SHIP atas: 10 -> 5 + 5, separuh besar kekal slot asal (%s)"
		% str(_kuantiti_entri(kapal.simpanan, "item_0009")))
	_semak(is_same(_entri_id(kapal.simpanan, "item_0009"), kapal.simpanan[0]),
		"SHIP atas: entri asal dikekalkan di slot asal")
	_semak(is_equal_approx(_berat(kapal.simpanan), berat_kapal_asal)
			and is_equal_approx(_berat(_senarai_inv()), berat_pemain_asal),
		"SHIP atas: berat kapal & pemain tidak berubah selepas split")
	# Kekal dua stack selepas render beberapa bingkai & susun semula grid.
	await _tunggu(300)
	_semak(_bil_slot_id(ship.grid_kapal, "item_0009", 5) == 2
			and _slot_q(ship.grid_kapal).size() == 5
			and _total_id(kapal.simpanan, "item_0009") == 10,
		"SHIP atas: grid papar dua stack 5 + 5 selepas render (%s)"
		% str(_slot_q(ship.grid_kapal)))
	ship.segarkan()
	await _tunggu(150)
	_semak(_bil_slot_id(ship.grid_kapal, "item_0009", 5) == 2,
		"SHIP atas: dua stack 5 + 5 kekal selepas segarkan/susun semula")
	ship.visible = false
	await _tunggu(60)
	ship.visible = true
	await _tunggu(150)
	_semak(_kuantiti_entri(kapal.simpanan, "item_0009") == [5, 5]
			and _bil_slot_id(ship.grid_kapal, "item_0009", 5) == 2
			and not is_same(kapal.simpanan[0], kapal.simpanan[1]),
		"SHIP atas: dua stack 5 + 5 berasingan kekal selepas panel ditutup & dibuka semula")

	# Ganjil 9 -> 5 + 4 (separuh besar di slot asal)
	await _tekan_belah(ship, _entri_id(kapal.simpanan, "item_0003"), true)
	_semak(_kuantiti_entri(kapal.simpanan, "item_0003") == [5, 4],
		"SHIP atas: 9 -> 5 + 4 (besar kekal asal, kecil ke slot kosong)")

	# Non-stack & 1 unit: tiada perubahan
	var bil_asal: int = kapal.simpanan.size()
	await _tekan_belah(ship, _entri_id(kapal.simpanan, "item_0043"), true)
	_semak(kapal.simpanan.size() == bil_asal
			and _kuantiti_entri(kapal.simpanan, "item_0043") == [1],
		"SHIP atas: item non-stack/1 unit tiada tindakan")
	await _tekan_belah(ship, _entri_id(kapal.simpanan, "item_0010"), true)
	_semak(kapal.simpanan.size() == bil_asal
			and _kuantiti_entri(kapal.simpanan, "item_0010") == [1],
		"SHIP atas: item 1 unit tiada tindakan")

	# Halaman pertama penuh 20 item tetapi kapasiti kapal 40: split mesti jadi
	# dan stack baharu masuk halaman kedua (bukan ditolak kerana halaman penuh).
	var penuh: Array[Dictionary] = []
	for i in 19:
		penuh.append(_item("item_0009", 3))
	penuh.append(_item("item_0003", 10))
	kapal.simpanan = penuh
	ship.set("_halaman_kapal", 0)
	ship.segarkan()
	await _tunggu(120)
	await _tekan_belah(ship, kapal.simpanan[19], true)
	await _tunggu(200)
	_semak(kapal.simpanan.size() == 21
			and _kuantiti_entri(kapal.simpanan, "item_0003") == [5, 5]
			and not is_same(kapal.simpanan[19], kapal.simpanan[20]),
		"SHIP atas: halaman 1 penuh -> split jadi dua stack berasingan (21 entri)")
	var lbl_kapal := ship.label_halaman_kapal as Label
	_semak(lbl_kapal != null and lbl_kapal.text == "1/2",
		"SHIP atas: pager jadi 1/2 selepas stack baharu masuk halaman 2 (%s)"
		% (lbl_kapal.text if lbl_kapal != null else "-"))
	ship.call("_tukar_halaman_kapal", 1)
	await _tunggu(150)
	_semak(_slot_q(ship.grid_kapal) == ["item_0003:5"],
		"SHIP atas: halaman 2 papar stack kecil 5 (%s)" % str(_slot_q(ship.grid_kapal)))
	# Kapasiti 40 entri penuh: tiada split, tiada drop/hilang.
	var kapasiti_penuh: Array[Dictionary] = []
	for i in 40:
		kapasiti_penuh.append(_item("item_0009", 3))
	kapal.simpanan = kapasiti_penuh
	ship.set("_halaman_kapal", 0)
	ship.segarkan()
	await _tunggu(120)
	await _tekan_belah(ship, kapal.simpanan[0], true)
	await _tunggu(150)
	_semak(kapal.simpanan.size() == 40 and _total_id(kapal.simpanan, "item_0009") == 120,
		"SHIP atas: kapasiti 40 penuh -> tiada split, tiada item hilang/drop")

	# Section bawah (Player Inventory) genap, ganjil, halaman penuh
	kapal.simpanan = _typed([_item("item_0009", 10)])
	_set_inv([_item("item_0009", 10), _item("item_0003", 9)])
	ship.segarkan()
	await get_tree().process_frame
	await _tekan_belah(ship, _entri_id(_senarai_inv(), "item_0009"), false)
	_semak(_kuantiti_entri(_senarai_inv(), "item_0009") == [5, 5],
		"SHIP bawah: 10 -> 5 + 5 dalam Player Inventory")
	await _tekan_belah(ship, _entri_id(_senarai_inv(), "item_0003"), false)
	_semak(_kuantiti_entri(_senarai_inv(), "item_0003") == [5, 4],
		"SHIP bawah: 9 -> 5 + 4 dalam Player Inventory")
	var inv_penuh: Array = []
	for i in 20:
		inv_penuh.append(_item("item_0009", 3))
	_set_inv(inv_penuh)
	ship.set("_halaman_beg", 0)
	ship.segarkan()
	await _tunggu(120)
	await _tekan_belah(ship, _senarai_inv()[0], false)
	await _tunggu(200)
	_semak(_senarai_inv().size() == 21 and _total_id(_senarai_inv(), "item_0009") == 60
			and _kuantiti_entri(_senarai_inv(), "item_0009")[0] == 2
			and _kuantiti_entri(_senarai_inv(), "item_0009")[20] == 1,
		"SHIP bawah: halaman 1 penuh -> split jadi 2 + 1 di halaman 2, jumlah kekal 60")
	ship.call("_tukar_halaman_beg", 1)
	await _tunggu(150)
	_semak(_slot_q(ship.grid_beg) == ["item_0009:1"],
		"SHIP bawah: halaman 2 papar stack kecil 1 (%s)" % str(_slot_q(ship.grid_beg)))
	ship.queue_free()
	kapal.queue_free()
	await _tunggu(60)

	# ---------- Bag ----------
	var beg := KapalPalsu.new()
	add_child(beg)
	beg.simpanan = _typed([_item("item_0009", 10)])
	_set_inv([_item("item_0003", 9), _item("item_0043", 1)])
	var bag = SHIP_PANEL.new()
	add_child(bag)
	bag.sediakan(beg, "beg")
	bag.visible = true
	await _tunggu(100)
	_semak_pager_panel("BAG", bag, bag.pager_kapal, bag.pager_beg)
	_semak_butang_belah("BAG", bag, bag.grid_kapal, bag.label_berat_pemain, null, 0, "pertama")
	_semak(bag.butang_down_beg == null and bag.butang_up_beg == null,
		"BAG: Player Inventory bawah kekal < n/n > tanpa Up/Down berulang")
	await _tekan_belah(bag, _entri_id(beg.simpanan, "item_0009"), true)
	_semak(_kuantiti_entri(beg.simpanan, "item_0009") == [5, 5],
		"BAG atas: 10 -> 5 + 5")
	await _tekan_belah(bag, _entri_id(_senarai_inv(), "item_0003"), false)
	_semak(_kuantiti_entri(_senarai_inv(), "item_0003") == [5, 4],
		"BAG bawah: 9 -> 5 + 4")
	await _tunggu(300)
	_semak(_slot_q(bag.grid_kapal) == ["item_0009:5", "item_0009:5"],
		"BAG atas: grid papar dua stack 5+5 selepas render (%s)" % str(_slot_q(bag.grid_kapal)))
	bag.segarkan()
	await _tunggu(150)
	_semak(_kuantiti_entri(beg.simpanan, "item_0009") == [5, 5]
			and _slot_q(bag.grid_kapal) == ["item_0009:5", "item_0009:5"],
		"BAG atas: dua stack 5+5 kekal selepas segarkan/susun semula")
	# Simpan/muat beg (ke_data/dari_data melalui spawn) tidak boleh cantum balik.
	var skrip_beg = load("res://scene/level_3/build_system/beg/BegBarang.gd")
	var beg_simpan = skrip_beg.spawn(self, Vector2.ZERO, beg.simpanan.duplicate(true))
	await _tunggu(100)
	_semak(beg_simpan != null and _kuantiti_entri(beg_simpan.simpanan, "item_0009") == [5, 5],
		"BAG atas: spawn/simpan kekal dua stack 5+5")
	if beg_simpan != null:
		var data_beg: Dictionary = beg_simpan.ke_data()
		var beg_muat = skrip_beg.dari_data(self, data_beg)
		await _tunggu(100)
		_semak(beg_muat != null and _kuantiti_entri(beg_muat.simpanan, "item_0009") == [5, 5],
			"BAG atas: muat semula dari data kekal dua stack 5+5 (%s)"
			% str(_kuantiti_entri(beg_muat.simpanan, "item_0009") if beg_muat != null else []))
		if beg_muat != null:
			beg_muat.queue_free()
		beg_simpan.queue_free()
	bag.queue_free()
	beg.queue_free()
	await _tunggu(60)

	# ---------- Player Inventory (mod pemain) ----------
	_set_inv([_item("item_0009", 10), _item("item_0003", 9), _item("item_0010", 1)])
	var player = SHIP_PANEL.new()
	add_child(player)
	player.sediakan(null, "pemain")
	player.visible = true
	await _tunggu(100)
	_semak_pager_rapat("PLAYER", player, player.pager_beg, null,
		player.butang_sebelum_beg, player.label_halaman_beg, player.butang_selepas_beg, null)
	_semak_butang_belah("PLAYER", player, player.grid_beg, null, null, 0, "pertama")
	await _tekan_belah(player, _entri_id(_senarai_inv(), "item_0009"), false)
	_semak(_kuantiti_entri(_senarai_inv(), "item_0009") == [5, 5],
		"PLAYER: 10 -> 5 + 5")
	await _tekan_belah(player, _entri_id(_senarai_inv(), "item_0003"), false)
	_semak(_kuantiti_entri(_senarai_inv(), "item_0003") == [5, 4],
		"PLAYER: 9 -> 5 + 4")
	var bil_p: int = _senarai_inv().size()
	await _tekan_belah(player, _entri_id(_senarai_inv(), "item_0010"), false)
	_semak(_senarai_inv().size() == bil_p,
		"PLAYER: item 1 unit tiada tindakan")
	# Halaman 1 penuh 20 item: split masih jadi ke halaman 2.
	var inv_p_penuh: Array = []
	for i in 20:
		inv_p_penuh.append(_item("item_0009", 3))
	_set_inv(inv_p_penuh)
	player.set("_halaman_beg", 0)
	player.segarkan()
	await _tunggu(120)
	await _tekan_belah(player, _senarai_inv()[0], false)
	await _tunggu(200)
	_semak(_senarai_inv().size() == 21 and _total_id(_senarai_inv(), "item_0009") == 60,
		"PLAYER: halaman 1 penuh -> split jadi ke halaman 2, jumlah kekal 60")
	player.call("_tukar_halaman_beg", 1)
	await _tunggu(150)
	_semak(_slot_q(player.grid_beg) == ["item_0009:1"],
		"PLAYER: halaman 2 papar stack kecil 1 (%s)" % str(_slot_q(player.grid_beg)))
	player.queue_free()
	await _tunggu(60)

	# ---------- Storage ----------
	_set_inv([_item("item_0009", 10), _item("item_0003", 9)])
	var storage = STORAGE_SCENE.instantiate()
	add_child(storage)
	await _tunggu(100)
	storage.menu_ui.show()
	await _tunggu(80)
	storage.simpanan = _typed([_item("item_0009", 10), _item("item_0003", 9),
		_item("item_0043", 1)])
	storage.call("_kemas_kini_senarai")
	await _tunggu(80)
	_semak_pager_rapat("STORAGE atas", storage.menu_ui, storage.pager_simpanan,
		storage.butang_down_simpanan, storage.butang_sebelum_simpanan,
		storage.label_halaman_simpanan, storage.butang_selepas_simpanan, storage.butang_up_simpanan)
	_semak_pager_rapat("STORAGE bawah", storage.menu_ui, storage.pager_beg,
		null, storage.butang_sebelum_beg, storage.label_halaman_beg, storage.butang_selepas_beg, null)
	_semak_butang_belah("STORAGE", storage.menu_ui, storage.grid_simpanan,
		storage.label_berat_pemain, storage.butang_belah, 0, "pertama")
	var berat_st_asal: float = _berat(storage.simpanan)
	await _tekan_belah(storage, _entri_id(storage.simpanan, "item_0009"), true)
	_semak(_kuantiti_entri(storage.simpanan, "item_0009") == [5, 5],
		"STORAGE atas: 10 -> 5 + 5")
	await _tekan_belah(storage, _entri_id(storage.simpanan, "item_0003"), true)
	_semak(_kuantiti_entri(storage.simpanan, "item_0003") == [5, 4],
		"STORAGE atas: 9 -> 5 + 4")
	_semak(is_equal_approx(_berat(storage.simpanan), berat_st_asal),
		"STORAGE: berat kekal selepas split")
	await _tekan_belah(storage, _entri_id(_senarai_inv(), "item_0009"), false)
	_semak(_kuantiti_entri(_senarai_inv(), "item_0009") == [5, 5],
		"STORAGE bawah: 10 -> 5 + 5 dalam Player Inventory")
	await _tekan_belah(storage, _entri_id(_senarai_inv(), "item_0003"), false)
	_semak(_kuantiti_entri(_senarai_inv(), "item_0003") == [5, 4],
		"STORAGE bawah: 9 -> 5 + 4 dalam Player Inventory")
	# Kekal dua stack selepas render, segarkan dan simpan/muat state storage.
	await _tunggu(300)
	var slot_st := _slot_q(storage.grid_simpanan)
	_semak(_bil_slot_id(storage.grid_simpanan, "item_0009", 5) == 2
			and _bil_slot_id(storage.grid_simpanan, "item_0003", 5) == 1
			and _bil_slot_id(storage.grid_simpanan, "item_0003", 4) == 1,
		"STORAGE atas: grid papar stack 5+5 dan 5+4 selepas render (%s)" % str(slot_st))
	storage.call("_kemas_kini_senarai")
	await _tunggu(150)
	_semak(_bil_slot_id(storage.grid_simpanan, "item_0009", 5) == 2,
		"STORAGE atas: dua stack 5+5 kekal selepas kemas kini/susun semula")
	var data_st: Dictionary = storage.call("get_data_simpanan_tambahan")
	storage.simpanan.clear()
	storage.call("pakai_data_simpanan_tambahan", data_st)
	await _tunggu(150)
	_semak(_kuantiti_entri(storage.simpanan, "item_0009") == [5, 5]
			and _kuantiti_entri(storage.simpanan, "item_0003") == [5, 4]
			and _bil_slot_id(storage.grid_simpanan, "item_0009", 5) == 2,
		"STORAGE atas: dua stack kekal selepas simpan/muat state & render")
	# Halaman 1 penuh 20 item: storage tiada had entri, split ke halaman 2.
	var penuh_st: Array[Dictionary] = []
	for i in 20:
		penuh_st.append(_item("item_0009", 3))
	storage.simpanan = penuh_st
	storage.set("_halaman_simpanan", 0)
	storage.call("_kemas_kini_senarai")
	await _tunggu(120)
	await _tekan_belah(storage, storage.simpanan[0], true)
	await _tunggu(200)
	_semak(storage.simpanan.size() == 21
			and _kuantiti_entri(storage.simpanan, "item_0009")[0] == 2
			and _kuantiti_entri(storage.simpanan, "item_0009")[20] == 1,
		"STORAGE atas: halaman 1 penuh -> split jadi 2 + 1 di halaman 2")
	storage.call("_tukar_halaman_simpanan", 1)
	await _tunggu(150)
	_semak(_slot_q(storage.grid_simpanan) == ["item_0009:1"],
		"STORAGE atas: halaman 2 papar stack kecil 1 (%s)" % str(_slot_q(storage.grid_simpanan)))
	storage.queue_free()
	await _tunggu(60)

	# ---------- Timer makanan: aktif & bekas berhenti ----------
	var kini: float = Time.get_unix_time_from_system()
	var ikan := {"id": "item_0034", "nama": "Cooked Fish", "ikon": null,
		"ikon_path": "", "scene_path": "", "kuantiti": 5,
		"masa_tamat": [kini + 100.0, kini + 200.0, kini + 300.0, kini + 400.0, kini + 500.0]}
	var aktif := [ikan]
	var hasil_a: Dictionary = SUSUN.belah_entri(aktif, 0)
	_semak(not hasil_a.is_empty() and int(ikan.get("kuantiti", 0)) == 3
			and int((hasil_a.get("baharu", {}) as Dictionary).get("kuantiti", 0)) == 2,
		"TIMER aktif: 5 -> 3 + 2")
	_semak((ikan.get("masa_tamat", []) as Array).size() == 3
			and ((hasil_a.get("baharu", {}) as Dictionary).get("masa_tamat", []) as Array).size() == 2,
		"TIMER aktif: setiap separuh ada cap masa sendiri")
	var beku := {"id": "item_0034", "nama": "Cooked Fish", "ikon": null,
		"ikon_path": "", "scene_path": "", "kuantiti": 5,
		"masa_tamat": [kini + 100.0, kini + 200.0, kini + 300.0, kini + 400.0, kini + 500.0],
		"timer_pause_mula": kini}
	var beku_s: Array = [beku]
	var hasil_b: Dictionary = SUSUN.belah_entri(beku_s, 0)
	var baharu_b: Dictionary = hasil_b.get("baharu", {})
	_semak(not hasil_b.is_empty() and int(beku.get("kuantiti", 0)) == 3
			and int(baharu_b.get("kuantiti", 0)) == 2
			and beku.has("timer_pause_mula") and baharu_b.has("timer_pause_mula")
			and (beku.get("masa_tamat", []) as Array).size() == 3
			and (baharu_b.get("masa_tamat", []) as Array).size() == 2,
		"TIMER beku: 5 -> 3 + 2, status berhenti & cap masa dikekalkan")

	# Pulihkan inventori asal
	_set_inv(inv_asal)

# ==========================================================
# MP
# ==========================================================
func _dir_data() -> String:
	return DATA_DIR + "/godot/app_userdata/ShootingStar"

func _baca_json(nama: String):
	var f := FileAccess.open(_dir_data() + "/" + nama, FileAccess.READ)
	if f == null:
		return null
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	return data

func _qty_json(senarai, id: String) -> Array:
	var hasil: Array = []
	if typeof(senarai) != TYPE_ARRAY:
		return hasil
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			hasil.append(int(e.get("kuantiti", 0)))
	return hasil

func _tulis_json(nama: String, data) -> void:
	var dir := _dir_data()
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir + "/" + nama, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()

func _tulis_fixture_mp() -> void:
	_tulis_json("pemain_lokasi.json", {})
	_tulis_json("pemain_vital.json", {})
	_tulis_json("pemain_inventori.json", {EMAIL: [
		_entri_data("item_0009", 10), _entri_data("item_0003", 9),
		_entri_data("item_0001", 8), _entri_data("item_0043", 1),
	]})
	_tulis_json("kapal_server.json", {
		"id_seterusnya": 2,
		"kapal": {"1": {
			"id": 1, "jenis": "kapal_kecil", "nama": "UjiSplit", "pemilik": EMAIL,
			"x": POS_KAPAL.x, "y": POS_KAPAL.y, "rot": 0.0,
			"hp": 50.0, "hp_maks": 50.0, "tenaga": 100.0, "tenaga_maks": 100.0,
			"rosak": false, "railgun_aktif": false, "alat_aktif": false,
			"penunggang": 0, "upgrade": {},
			"simpanan": [_entri_data("item_0009", 10), _entri_data("item_0003", 9),
				_entri_data("item_0043", 1)],
		}},
	})
	_tulis_json("storage_state.json", [{
		"x": POS_STOR.x, "y": POS_STOR.y, "hp": 2,
		"simpanan": [_entri_data("item_0009", 10), _entri_data("item_0003", 9),
			_entri_data("item_0043", 1)],
	}])
	_tulis_json("beg_server.json", {
		"id_seterusnya": 2,
		"beg": {"1": {
			"id": 1, "x": POS_BEG.x, "y": POS_BEG.y, "baki": 600.0,
			"simpanan": [_entri_data("item_0009", 10), _entri_data("item_0043", 1)],
		}},
	})

func _mula_server() -> void:
	var exe := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://")
	_pid = OS.create_process("env", PackedStringArray([
		"XDG_DATA_HOME=" + DATA_DIR, exe, "--headless", "--path", proj,
		"res://server/server.tscn", "--", "--port=%d" % PORT,
		"--enet-port=%d" % PORT_ENET, "--seed=12345", "--grace-putus=1.0",
	]), false)

func _henti_server() -> void:
	if _pid > 0:
		OS.kill(_pid)
		_pid = -1

func _on_init(_d) -> void:
	_init = true

func _pemain_tempatan() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and is_instance_valid(p) and bool(p.get_meta("local", false)):
			return p as Node2D
	return null

func _kapal_server_id(id: int) -> Node2D:
	for k in get_tree().get_nodes_in_group("Spaceship"):
		if k is Node2D and is_instance_valid(k) and int(k.get_meta("id_server", 0)) == id:
			return k as Node2D
	return null

func _beg_server_id(id: int) -> Node2D:
	for b in get_tree().get_nodes_in_group("BegBarang"):
		if b is Node2D and is_instance_valid(b) and int(b.get_meta("id_server", 0)) == id:
			return b as Node2D
	return null

func _storage_dekat(pos: Vector2) -> Node2D:
	for s in get_tree().get_nodes_in_group("Storage"):
		if s is Node2D and is_instance_valid(s) and bool(s.get_meta("server_spawned", false)) \
				and (s as Node2D).global_position.distance_to(pos) <= 8.0:
			return s as Node2D
	return null

func _jiwa_inv() -> Array:
	return _senarai_inv()

func _sambung_dan_muat_level() -> bool:
	if not NetworkManager.init_received.is_connected(_on_init):
		NetworkManager.init_received.connect(_on_init)
	for cubaan in 3:
		_init = false
		NetworkManager.aktif = false
		var ralat := NetworkManager.connect_server(URL, EMAIL, "Split")
		if ralat == OK:
			var akhir := Time.get_ticks_msec() + 15000
			while Time.get_ticks_msec() < akhir and not _init:
				await get_tree().process_frame
		if _init:
			break
		NetworkManager.putuskan()
		await _tunggu(800)
	if not _init:
		return false
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	_level = LEVEL_SCENE.instantiate()
	add_child(_level)
	return await _tunggu_syarat(9000, func(): return _level != null and _level.get_node_or_null("MultiplayerWorld") != null and _pemain_tempatan() != null)

func _letak_pemain(pemain: Node2D, pos: Vector2) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	pemain.global_position = pos
	if pemain is CharacterBody2D:
		(pemain as CharacterBody2D).velocity = Vector2.ZERO
	await _tunggu(350)

func _uji_mp() -> void:
	OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	_tulis_fixture_mp()
	_mula_server()
	await _tunggu(8000)
	_semak(await _sambung_dan_muat_level(), "MP1: sambung dan muat level berjaya")
	var pemain := _pemain_tempatan()
	if pemain == null:
		return
	pemain.global_position = POS_PEMAIN
	var ok_data: bool = await _tunggu_syarat(8000, func(): return _kapal_server_id(1) != null and _beg_server_id(1) != null and _storage_dekat(POS_STOR) != null and _total_id(_senarai_inv(), "item_0009") == 10 and _total_id(_senarai_inv(), "item_0003") == 9 and _total_id(_senarai_inv(), "item_0001") == 8)
	_semak(ok_data, "MP2: kapal, beg, storage dan inventori fixture diterima")
	if not ok_data:
		return
	await _tunggu(700)
	pemain.global_position = POS_PEMAIN
	await _tunggu(600)

	# --- SHIP panel MP: kapal_belah (genap, ganjil, non-stack) ---
	await _letak_pemain(pemain, POS_KAPAL + Vector2(0.0, 20.0))
	var kapal := _kapal_server_id(1)
	kapal.call("buka_panel_inventori")
	await _tunggu(150)
	var ship_panel = kapal.get("_panel_inventori")
	_semak(ship_panel != null and ship_panel.visible, "MP3: panel Ship Inventory terbuka")
	if ship_panel == null:
		return
	_semak_butang_belah("MP SHIP", ship_panel, ship_panel.grid_kapal, ship_panel.label_berat_kapal)
	await _tekan_belah(ship_panel, _entri_id(kapal.get("simpanan"), "item_0009"), true)
	var ok_ship_even: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(kapal.get("simpanan"), "item_0009") == [5, 5])
	_semak(ok_ship_even, "MP SHIP: kapal_belah 10 -> 5 + 5")
	# Kekal dua stack selepas sync server, render lama, segarkan & buka semula.
	await _tunggu(1000)
	_semak(_kuantiti_entri(kapal.get("simpanan"), "item_0009") == [5, 5]
			and _bil_slot_id(ship_panel.grid_kapal, "item_0009", 5) == 2,
		"MP SHIP: dua stack 5+5 kekal selepas sync & render (%s)"
		% str(_slot_q(ship_panel.grid_kapal)))
	ship_panel.segarkan()
	await _tunggu(200)
	_semak(_bil_slot_id(ship_panel.grid_kapal, "item_0009", 5) == 2,
		"MP SHIP: dua stack 5+5 kekal selepas segarkan/susun semula")
	var dk = _baca_json("kapal_server.json")
	var sk_kapal = dk.get("kapal", {}).get("1", {}).get("simpanan", []) if typeof(dk) == TYPE_DICTIONARY else []
	_semak(_qty_json(sk_kapal, "item_0009") == [5, 5],
		"MP SHIP: fail server kapal simpan dua stack 5+5 (%s)"
		% str(_qty_json(sk_kapal, "item_0009")))
	kapal.call("_tutup_panel_inventori")
	await _tunggu(150)
	kapal.call("buka_panel_inventori")
	await _tunggu(250)
	ship_panel = kapal.get("_panel_inventori")
	_semak(ship_panel != null and ship_panel.visible
			and _kuantiti_entri(kapal.get("simpanan"), "item_0009") == [5, 5]
			and _bil_slot_id(ship_panel.grid_kapal, "item_0009", 5) == 2,
		"MP SHIP: dua stack 5+5 kekal selepas panel ditutup & dibuka semula")
	await _tekan_belah(ship_panel, _entri_id(kapal.get("simpanan"), "item_0003"), true)
	var ok_ship_odd: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(kapal.get("simpanan"), "item_0003") == [5, 4])
	_semak(ok_ship_odd, "MP SHIP: kapal_belah 9 -> 5 + 4")
	await _tekan_belah(ship_panel, _entri_id(kapal.get("simpanan"), "item_0043"), true)
	await _tunggu(500)
	_semak(_kuantiti_entri(kapal.get("simpanan"), "item_0043") == [1],
		"MP SHIP: item non-stack 1 unit tiada tindakan")
	kapal.call("_tutup_panel_inventori")
	await _tunggu(100)

	# --- BAG panel MP: beg_belah ---
	await _letak_pemain(pemain, POS_BEG + Vector2(0.0, -10.0))
	var beg := _beg_server_id(1)
	beg.call("_togol_panel")
	await _tunggu(150)
	var bag_panel = beg.get("_panel")
	_semak(bag_panel != null and bag_panel.visible, "MP4: panel BAG INVENTORY terbuka")
	if bag_panel != null:
		_semak_butang_belah("MP BAG", bag_panel, bag_panel.grid_kapal,
			bag_panel.label_berat_pemain, null, 0, "pertama")
		await _tekan_belah(bag_panel, _entri_id(beg.get("simpanan"), "item_0009"), true)
		var ok_bag: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(beg.get("simpanan"), "item_0009") == [5, 5])
		_semak(ok_bag, "MP BAG: beg_belah 10 -> 5 + 5")
		await _tunggu(1000)
		_semak(_kuantiti_entri(beg.get("simpanan"), "item_0009") == [5, 5]
				and _bil_slot_id(bag_panel.grid_kapal, "item_0009", 5) == 2,
			"MP BAG: dua stack 5+5 kekal selepas sync & render (%s)"
			% str(_slot_q(bag_panel.grid_kapal)))
		bag_panel.segarkan()
		await _tunggu(200)
		_semak(_bil_slot_id(bag_panel.grid_kapal, "item_0009", 5) == 2,
			"MP BAG: dua stack 5+5 kekal selepas segarkan/susun semula")
		var db = _baca_json("beg_server.json")
		var sb = db.get("beg", {}).get("1", {}).get("simpanan", []) if typeof(db) == TYPE_DICTIONARY else []
		_semak(_qty_json(sb, "item_0009") == [5, 5],
			"MP BAG: fail server beg simpan dua stack 5+5 (%s)"
			% str(_qty_json(sb, "item_0009")))
		beg.call("_tutup_panel")
	await _tunggu(150)

	# --- PLAYER panel MP: inventori_belah ---
	var player_panel = SHIP_PANEL.new()
	add_child(player_panel)
	player_panel.sediakan(null, "pemain")
	player_panel.visible = true
	await _tunggu(120)
	_semak_butang_belah("MP PLAYER", player_panel, player_panel.grid_beg, null, null, 0, "pertama")
	await _tekan_belah(player_panel, _entri_id(_senarai_inv(), "item_0009"), false)
	var ok_player: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(_senarai_inv(), "item_0009") == [5, 5] and _total_id(_senarai_inv(), "item_0009") == 10)
	_semak(ok_player, "MP PLAYER: inventori_belah 10 -> 5 + 5")
	await _tunggu(1000)
	_semak(_kuantiti_entri(_senarai_inv(), "item_0009") == [5, 5]
			and _bil_slot_id(player_panel.grid_beg, "item_0009", 5) == 2,
		"MP PLAYER: dua stack 5+5 kekal selepas sync & render (%s)"
		% str(_slot_q(player_panel.grid_beg)))
	player_panel.segarkan()
	await _tunggu(200)
	_semak(_bil_slot_id(player_panel.grid_beg, "item_0009", 5) == 2,
		"MP PLAYER: dua stack 5+5 kekal selepas segarkan/susun semula")
	var dp = _baca_json("pemain_inventori.json")
	var sp_json = dp.get(EMAIL, []) if typeof(dp) == TYPE_DICTIONARY else []
	_semak(_qty_json(sp_json, "item_0009") == [5, 5],
		"MP PLAYER: fail server inventori simpan dua stack 5+5 (%s)"
		% str(_qty_json(sp_json, "item_0009")))
	player_panel.queue_free()
	await _tunggu(100)

	# --- STORAGE panel MP: storage_aksi sumber simpanan & pemain ---
	var storage := _storage_dekat(POS_STOR)
	if storage == null:
		_semak(false, "MP5: node storage server wujud")
		return
	storage.menu_ui.show()
	await _letak_pemain(pemain, POS_STOR + Vector2(-25.0, 25.0))
	await _tunggu(150)
	storage.call("_kemas_kini_senarai")
	await _tunggu(100)
	_semak_butang_belah("MP STORAGE", storage.menu_ui, storage.grid_simpanan,
		storage.label_berat_pemain, storage.butang_belah, 0, "pertama")
	await _tekan_belah(storage, _entri_id(storage.simpanan, "item_0009"), true)
	var ok_st_even: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(storage.simpanan, "item_0009") == [5, 5])
	_semak(ok_st_even, "MP STORAGE atas: storage_aksi belah 10 -> 5 + 5")
	await _tunggu(1000)
	_semak(_kuantiti_entri(storage.simpanan, "item_0009") == [5, 5]
			and _bil_slot_id(storage.grid_simpanan, "item_0009", 5) == 2,
		"MP STORAGE atas: dua stack 5+5 kekal selepas sync & render (%s)"
		% str(_slot_q(storage.grid_simpanan)))
	storage.call("_kemas_kini_senarai")
	await _tunggu(200)
	_semak(_bil_slot_id(storage.grid_simpanan, "item_0009", 5) == 2,
		"MP STORAGE atas: dua stack 5+5 kekal selepas kemas kini/susun semula")
	var ds = _baca_json("storage_state.json")
	var ss_st = []
	if typeof(ds) == TYPE_ARRAY and not (ds as Array).is_empty() and typeof(ds[0]) == TYPE_DICTIONARY:
		ss_st = (ds[0] as Dictionary).get("simpanan", [])
	_semak(_qty_json(ss_st, "item_0009") == [5, 5],
		"MP STORAGE atas: fail server storage simpan dua stack 5+5 (%s)"
		% str(_qty_json(ss_st, "item_0009")))
	await _tekan_belah(storage, _entri_id(storage.simpanan, "item_0003"), true)
	var ok_st_odd: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(storage.simpanan, "item_0003") == [5, 4])
	_semak(ok_st_odd, "MP STORAGE atas: storage_aksi belah 9 -> 5 + 4")
	await _tekan_belah(storage, _entri_id(_senarai_inv(), "item_0001"), false)
	var ok_st_p1: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(_senarai_inv(), "item_0001") == [4, 4] and _total_id(_senarai_inv(), "item_0001") == 8)
	_semak(ok_st_p1, "MP STORAGE bawah: sumber pemain 8 -> 4 + 4")
	await _tekan_belah(storage, _entri_id(_senarai_inv(), "item_0003"), false)
	var ok_st_p2: bool = await _tunggu_syarat(5000, func(): return _kuantiti_entri(_senarai_inv(), "item_0003") == [5, 4] and _total_id(_senarai_inv(), "item_0003") == 9)
	_semak(ok_st_p2, "MP STORAGE bawah: sumber pemain 9 -> 5 + 4")
	storage.menu_ui.hide()
	await _tunggu(100)

	NetworkManager.putuskan()
	NetworkManager.aktif = false
	await _tunggu(300)
	if is_instance_valid(_level):
		_level.queue_free()
		_level = null

func _jalan() -> void:
	await _tunggu(80)
	var net_aktif: bool = bool(NetworkManager.aktif)
	if MODE == "mp":
		await _uji_mp()
		_henti_server()
		if NetworkManager.init_received.is_connected(_on_init):
			NetworkManager.init_received.disconnect(_on_init)
		OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	else:
		await _uji_sp()
	NetworkManager.aktif = net_aktif
	print("MOD=%s LULUS=%s" % [MODE.to_upper(), str(lulus)])
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
