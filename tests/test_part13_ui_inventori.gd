extends Node2D

## Ujian Part 13: UI inventory kapal & storage (SP + MP).
## SP: --mod=sp
## MP: --mod=mp --url=ws://127.0.0.1:8899 --data-dir=/tmp/.../ShootingStar

const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const BEG_SCRIPT := preload("res://scene/level_3/build_system/beg/BegBarang.gd")
const STORAGE_SCENE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")

class KapalPalsu extends Node2D:
	var simpanan: Array[Dictionary] = []
	func _cari(id: String):
		for e in simpanan:
			if str(e.get("id", "")) == id:
				return e
		return null
	func boleh_simpan(_id: String) -> bool:
		return true
	func bilangan_simpanan(id: String) -> int:
		var e = _cari(id)
		return int(e.get("kuantiti", 0)) if e != null else 0
	func tambah_simpanan(data: Dictionary, banyak: int = 1) -> int:
		var e = _cari(str(data.get("id", "")))
		if e == null:
			var baru: Dictionary = {"id": str(data.get("id", "")), "nama": str(data.get("nama", "Item")),
				"ikon": data.get("ikon"), "ikon_path": str(data.get("ikon_path", "")),
				"scene_path": str(data.get("scene_path", "")), "kuantiti": 0}
			simpanan.append(baru)
			e = baru
		var ed: Dictionary = e
		ed["kuantiti"] = int(ed.get("kuantiti", 0)) + banyak
		return banyak
	func tolak_simpanan(id: String, banyak: int) -> int:
		var e = _cari(id)
		if e == null:
			return 0
		var ed: Dictionary = e
		var ada := int(ed.get("kuantiti", 0))
		var ambil := mini(ada, banyak)
		ed["kuantiti"] = ada - ambil
		if int(ed["kuantiti"]) <= 0:
			simpanan.erase(ed)
		return ambil

var URL := "ws://127.0.0.1:8899"
var MODE := "sp"
var DATA_DIR := ""
var lulus: bool = true
var _ws: WebSocketPeer = null
var _simpan: Dictionary = {}
var _beg_n: int = 0
var _inv_n: int = 0
var _kapal_n: int = 0
var _init: bool = false

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			URL = arg.trim_prefix("--url=")
		elif arg.begins_with("--mod="):
			MODE = arg.trim_prefix("--mod=")
		elif arg.begins_with("--data-dir="):
			DATA_DIR = arg.trim_prefix("--data-dir=")
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _item(id: String, nama: String, ikon_path: String, scene_path: String, q: int) -> Dictionary:
	return {"id": id, "nama": nama, "ikon": load(ikon_path), "ikon_path": ikon_path,
		"scene_path": scene_path, "kuantiti": q}

func _steel(q: int) -> Dictionary:
	return _item("item_0009", "Steel", "res://scene/Item/0009Steel/Image_steel.png",
		"res://scene/Item/0009Steel/Steel.tscn", q)

func _silica(q: int) -> Dictionary:
	return _item("item_0003", "Raw Silica", "res://scene/Item/0003RawSilica/Image_495.png",
		"res://scene/Item/0003RawSilica/0003RawSilica.tscn", q)

func _typed(senarai: Array) -> Array[Dictionary]:
	var hasil: Array[Dictionary] = []
	for e in senarai:
		hasil.append(e)
	return hasil

func _set_inv(senarai: Array) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))

func _jumlah(senarai: Array, id: String) -> int:
	var n := 0
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n

func _pemain(pos: Vector2) -> CharacterBody2D:
	var p := CharacterBody2D.new()
	p.name = "PemainUjian"
	p.add_to_group("Player")
	p.set_meta("local", true)
	add_child(p)
	p.global_position = pos
	return p

func _beg_di(pos: Vector2) -> Array:
	var hasil: Array = []
	for b in get_tree().get_nodes_in_group("BegBarang"):
		if b is Node2D and (b as Node2D).global_position.distance_to(pos) <= 80.0:
			hasil.append(b)
	return hasil

func _slot_grid(grid: GridContainer, id: String):
	for anak in grid.get_children():
		if anak.get("data") != null and typeof(anak.get("data")) == TYPE_DICTIONARY and str(anak.data.get("id", "")) == id:
			return anak
	return null

func _pilih_slot(panel, id: String, dari_kapal: bool):
	var grid = panel.get("grid_kapal") if dari_kapal else panel.get("grid_beg")
	var slot = _slot_grid(grid, id)
	assert(slot != null)
	panel.set("_slot_ditekan", slot)
	panel.set("_seret_aktif", false)
	panel.set("_slot_tap_terakhir", null)
	panel.set("_masa_tap_terakhir", 0.0)
	panel.call("_selesai_tekan", Vector2.ZERO)
	return slot

func _pilih_slot_storan(storage, id: String, dari_simpanan: bool):
	var grid = storage.get("grid_simpanan") if dari_simpanan else storage.get("grid_beg")
	var slot = _slot_grid(grid, id)
	assert(slot != null)
	storage.set("_slot_ditekan", slot)
	storage.set("_seret_aktif", false)
	storage.set("_slot_tap_terakhir", null)
	storage.set("_masa_tap_terakhir", 0.0)
	storage.call("_selesai_tekan", Vector2.ZERO)
	return slot

func _pager_ok(pager: HBoxContainer, nama_down: String, nama_up: String) -> bool:
	var nama: Array = []
	for a in pager.get_children():
		nama.append(str(a.name))
	return nama.size() >= 5 and nama[0] == nama_down and nama[nama.size() - 1] == nama_up

# ==========================================================
# SP
# ==========================================================
func _uji_sp() -> void:
	var inv := get_node("/root/InventoryManager")
	var pemain := _pemain(Vector2(1000.0, 1000.0))
	var sm = pemain.get_node_or_null("StateMachine")
	if sm != null:
		sm.set_physics_process(false)
	await get_tree().process_frame

	# --- Kapal ---
	var kapal := KapalPalsu.new()
	add_child(kapal)
	kapal.global_position = Vector2(1000.0, 1000.0)
	_set_inv([_steel(3), _silica(2)])
	var panel = SHIP_PANEL.new()
	add_child(panel)
	panel.sediakan(kapal, "kapal")
	await get_tree().process_frame
	_semak(panel.butang_use != null and panel.butang_use.visible and panel.butang_use.disabled \
		and panel.butang_drop != null and panel.butang_drop.visible and panel.butang_drop.disabled \
		and panel.butang_drop_semua != null and panel.butang_drop_semua.visible \
		and panel.butang_drop_semua.disabled,
		"SP1: butang Use/Drop/Drop All kelihatan dan disabled bila tiada item dipilih")
	_semak(panel.butang_down_kapal.text == "" and panel.butang_up_kapal.text == "" \
		and panel.butang_down_kapal.icon != null and panel.butang_up_kapal.icon != null \
		and panel.butang_down_kapal.tooltip_text == "Down" and panel.butang_up_kapal.tooltip_text == "Up" \
		and panel.butang_down_kapal.custom_minimum_size == panel.butang_sebelum_kapal.custom_minimum_size \
		and panel.butang_up_kapal.custom_minimum_size == panel.butang_selepas_kapal.custom_minimum_size,
		"SP2: butang Down/Up guna ikon anak panah dan saiz sama dengan Prev/Next")
	_semak(_pager_ok(panel.pager_kapal, "ButangDownSimpanan", "ButangUpSimpanan") \
		and panel.pager_kapal.get_child(0) == panel.butang_down_kapal \
		and panel.pager_kapal.get_child(panel.pager_kapal.get_child_count() - 1) == panel.butang_up_kapal,
		"SP3: Down di kiri Prev, Up di kanan Next pada baris pager sama")
	panel.butang_up_kapal.pressed.emit()
	await get_tree().process_frame
	_semak(_jumlah(inv.senarai_barang, "item_0009") == 0 and _jumlah(inv.senarai_barang, "item_0003") == 0 \
		and kapal.simpanan.size() == 2 and int(kapal.simpanan[0].get("kuantiti", 0)) == 3 \
		and int(kapal.simpanan[1].get("kuantiti", 0)) == 2,
		"SP4: butang Up pindah SEMUA item pemain ke kapal")
	panel.butang_down_kapal.pressed.emit()
	await get_tree().process_frame
	_semak(kapal.simpanan.is_empty() and _jumlah(inv.senarai_barang, "item_0009") == 3 \
		and _jumlah(inv.senarai_barang, "item_0003") == 2,
		"SP5: butang Down pindah SEMUA item kapal ke pemain")
	kapal.simpanan = _typed([_steel(3), _silica(2)])
	_set_inv([])
	panel.call("segarkan")
	await get_tree().process_frame
	var slot = _pilih_slot(panel, "item_0009", true)
	var gaya: StyleBoxFlat = slot.get_theme_stylebox("panel")
	_semak(slot.terpilih and gaya.border_width_top == 3 \
		and gaya.border_color == SHIP_PANEL.WARNA_BINGKAI_TERPILIH,
		"SP6: tekan item -> slot terpilih highlight jelas (bingkai 3px)")
	_semak(panel.butang_drop.visible and panel.butang_drop_semua.visible \
		and panel.butang_drop.text == "Drop" and panel.butang_drop_semua.text == "Drop All",
		"SP7: butang Drop/Drop All muncul bila item dipilih")
	panel.butang_drop.pressed.emit()
	await get_tree().process_frame
	var bags := _beg_di(Vector2(1000.0, 1000.0))
	var beg = bags[0] if bags.size() > 0 else null
	_semak(kapal.call("bilangan_simpanan", "item_0009") == 2 \
		and kapal.call("bilangan_simpanan", "item_0003") == 2 \
		and beg != null and beg.call("bilangan_simpanan", "item_0009") == 1,
		"SP8: Drop buang 1 unit Steel sahaja; Silica & baki Steel kekal")
	var slot2 = _slot_grid(panel.get("grid_kapal"), "item_0009")
	_semak(slot2 != null and slot2.terpilih and panel.butang_drop.visible,
		"SP9: highlight slot dan butang Drop kekal selepas segar semula")
	panel.butang_drop_semua.pressed.emit()
	await get_tree().process_frame
	bags = _beg_di(Vector2(1000.0, 1000.0))
	beg = bags[0] if bags.size() > 0 else null
	_semak(kapal.call("bilangan_simpanan", "item_0009") == 0 \
		and kapal.call("bilangan_simpanan", "item_0003") == 2 \
		and beg != null and beg.call("bilangan_simpanan", "item_0009") == 3 \
		and bags.size() == 1,
		"SP10: Drop All buang semua stack Steel terpilih sahaja; Silica kekal; beg sama")
	_pilih_slot(panel, "item_0003", true)
	panel.butang_drop_semua.pressed.emit()
	await get_tree().process_frame
	bags = _beg_di(Vector2(1000.0, 1000.0))
	beg = bags[0] if bags.size() > 0 else null
	_semak(kapal.simpanan.is_empty() and beg != null and beg.call("bilangan_simpanan", "item_0003") == 2 \
		and beg.call("bilangan_simpanan", "item_0009") == 3 and bags.size() == 1,
		"SP11: drop berulang masuk beg yang SAMA (tiada beg baharu)")
	# Beg dibuka dan item diambil semula.
	beg.call("_togol_panel")
	await get_tree().process_frame
	var beg_panel = beg.get("_panel")
	_semak(beg_panel != null and beg_panel.visible and str(beg_panel.get("mod_sumber")) == "beg",
		"SP12: beg boleh dibuka melalui butang inventori")
	beg_panel.call("_pindah_satu", beg.call("_cari_entri", "item_0003"), true)
	beg_panel.call("_pindah_satu", beg.call("_cari_entri", "item_0003"), true)
	await get_tree().process_frame
	_semak(_jumlah(inv.senarai_barang, "item_0003") == 2 \
		and beg.call("bilangan_simpanan", "item_0003") == 0 \
		and beg.call("bilangan_simpanan", "item_0009") == 3,
		"SP13: ambil item dari beg semula (Silica 2), item lain dalam beg kekal")
	panel.queue_free()
	beg.queue_free()
	kapal.queue_free()
	await get_tree().process_frame

	# --- Storage ---
	pemain.global_position = Vector2(3000.0, 3000.0)
	_set_inv([_steel(3), _silica(2)])
	var storage = STORAGE_SCENE.instantiate()
	add_child(storage)
	storage.global_position = Vector2(3000.0, 3000.0)
	await get_tree().process_frame
	storage.menu_ui.show()
	await get_tree().process_frame
	_semak(_pager_ok(storage.pager_simpanan, "ButangDownSimpanan", "ButangUpSimpanan") \
		and storage.butang_down_simpanan.text == "" and storage.butang_up_simpanan.text == "" \
		and storage.butang_down_simpanan.icon != null and storage.butang_up_simpanan.icon != null \
		and storage.butang_down_simpanan.custom_minimum_size == storage.butang_sebelum_simpanan.custom_minimum_size \
		and storage.butang_up_simpanan.custom_minimum_size == storage.butang_selepas_simpanan.custom_minimum_size,
		"SP14: storage: Down kiri Prev, Up kanan Next, ikon anak panah, saiz sama")
	_semak(storage.butang_use != null and storage.butang_use.visible and storage.butang_use.disabled \
		and storage.butang_drop != null and storage.butang_drop.visible and storage.butang_drop.disabled \
		and storage.butang_drop_semua != null and storage.butang_drop_semua.visible \
		and storage.butang_drop_semua.disabled,
		"SP15: storage: Use/Drop/Drop All kelihatan dan disabled sebelum pilih item")
	storage.butang_up_simpanan.pressed.emit()
	await get_tree().process_frame
	_semak(_jumlah(inv.senarai_barang, "item_0009") == 0 and _jumlah(inv.senarai_barang, "item_0003") == 0 \
		and storage.bilangan_storan("item_0009") == 3 and storage.bilangan_storan("item_0003") == 2,
		"SP16: storage: butang Up pindah SEMUA item pemain ke storage")
	storage.butang_down_simpanan.pressed.emit()
	await get_tree().process_frame
	_semak((storage.get("simpanan") as Array).is_empty() \
		and _jumlah(inv.senarai_barang, "item_0009") == 3 and _jumlah(inv.senarai_barang, "item_0003") == 2,
		"SP17: storage: butang Down pindah SEMUA item storage ke pemain")
	storage.set("simpanan", _typed([_steel(3), _silica(2)]))
	_set_inv([])
	storage.call("_kemas_kini_senarai")
	await get_tree().process_frame
	var sslot = _pilih_slot_storan(storage, "item_0009", true)
	var sgaya: StyleBoxFlat = sslot.get_theme_stylebox("panel")
	_semak(sslot.terpilih and sgaya.border_width_top == 3 \
		and storage.butang_use.visible and storage.butang_use.disabled \
		and storage.butang_drop.visible and storage.butang_drop_semua.visible,
		"SP18: storage: tekan item -> highlight slot & Use/Drop/Drop All kekal kelihatan (Use disabled untuk Steel)")
	storage.butang_drop.pressed.emit()
	await get_tree().process_frame
	bags = _beg_di(Vector2(3000.0, 3000.0))
	beg = bags[0] if bags.size() > 0 else null
	_semak(storage.bilangan_storan("item_0009") == 2 and storage.bilangan_storan("item_0003") == 2 \
		and beg != null and beg.call("bilangan_simpanan", "item_0009") == 1,
		"SP19: storage: Drop buang 1 unit Steel; Silica & baki Steel kekal")
	_pilih_slot_storan(storage, "item_0003", true)
	storage.butang_drop_semua.pressed.emit()
	await get_tree().process_frame
	bags = _beg_di(Vector2(3000.0, 3000.0))
	beg = bags[0] if bags.size() > 0 else null
	_semak(storage.bilangan_storan("item_0003") == 0 and storage.bilangan_storan("item_0009") == 2 \
		and beg != null and beg.call("bilangan_simpanan", "item_0003") == 2 \
		and beg.call("bilangan_simpanan", "item_0009") == 1 and bags.size() == 1,
		"SP20: storage: Drop All stack Silica sahaja; Steel 2 kekal; beg sama")
	storage.butang_drop.pressed.emit()
	await get_tree().process_frame
	_semak(storage.bilangan_storan("item_0009") == 2 and bags.size() == 1,
		"SP21: Drop selepas pilihan kosong tidak ubah storage")
	if beg != null:
		beg.queue_free()
	storage.queue_free()
	pemain.queue_free()
	await get_tree().process_frame

# ==========================================================
# MP
# ==========================================================
func _proses_ws() -> void:
	if _ws == null:
		return
	_ws.poll()
	while _ws.get_available_packet_count() > 0:
		var d = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
		if typeof(d) != TYPE_DICTIONARY:
			continue
		var jenis := str(d.get("type", ""))
		if jenis == "ping":
			_ws.send_text(JSON.stringify({"type": "pong"}))
			continue
		_simpan[jenis] = d
		if jenis == "init":
			_init = true
		elif jenis == "beg":
			_beg_n += 1
		elif jenis == "inventori":
			_inv_n += 1
		elif jenis == "kapal":
			_kapal_n += 1

func _pump(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		_proses_ws()
		await get_tree().process_frame

func _tunggu_mp(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		_proses_ws()
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())

func _hantar(d: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(d))

func _senarai_beg() -> Array:
	var d = _simpan.get("beg", {})
	if typeof(d) != TYPE_DICTIONARY:
		return []
	var s = d.get("beg", [])
	return s if typeof(s) == TYPE_ARRAY else []

func _beg_id(id: int) -> Dictionary:
	for b in _senarai_beg():
		if typeof(b) == TYPE_DICTIONARY and int(b.get("id", 0)) == id:
			return b
	return {}

func _kapal_id(id: int) -> Dictionary:
	var d = _simpan.get("kapal", {})
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("kapal", null)) != TYPE_ARRAY:
		return {}
	for k in d["kapal"]:
		if typeof(k) == TYPE_DICTIONARY and int(k.get("id", 0)) == id:
			return k
	return {}

func _senarai_inv() -> Array:
	var d = _simpan.get("inventori", {})
	if typeof(d) != TYPE_DICTIONARY:
		return []
	var s = d.get("items", [])
	return s if typeof(s) == TYPE_ARRAY else []

func _sambung(email: String) -> String:
	_ws = WebSocketPeer.new()
	_ws.connect_to_url(URL)
	var akhir := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < akhir and _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		_proses_ws()
		await get_tree().process_frame
	if _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return ""
	_ws.send_text(JSON.stringify({"type": "join", "email": email, "name": "Part13"}))
	if not await _tunggu_mp(6000, func(): return _init):
		return ""
	return str((_simpan["init"] as Dictionary).get("id", ""))

func _uji_mp() -> void:
	var id := await _sambung("part13@shootingstar.test")
	_semak(id != "", "MP0: klien bersambung ke server ujian dan terima init")
	if id == "":
		return
	await _pump(150)
	_semak(_init and id != "", "MP1: init diterima dan fixture server dimuat")
	# Naik kapal id 1 di (140,250).
	_hantar({"type": "pos", "x": 140.0, "y": 250.0})
	await _pump(200)
	_hantar({"type": "kapal_naik", "id": 1})
	var naik := await _tunggu_mp(3000, func(): return int(_kapal_id(1).get("penunggang", 0)) != 0)
	_semak(naik, "MP2: pemain naik kapal id 1 (penunggang disahkan server)")
	# Drop 1 unit Steel dari kapal.
	_beg_n = 0
	_kapal_n = 0
	_hantar({"type": "inventori_drop", "sumber": "kapal", "kapal": 1, "id": "item_0009", "jumlah": 1})
	var drop1 := await _tunggu_mp(3000, func(): return _beg_n > 0 and _kapal_n > 0 \
		and _jumlah(_kapal_id(1).get("simpanan", []), "item_0009") == 2)
	await _pump(100)
	var b := {}
	if _senarai_beg().size() > 0:
		b = _senarai_beg()[0]
	_semak(drop1 and _jumlah(_kapal_id(1).get("simpanan", []), "item_0003") == 2 \
		and _jumlah(b.get("simpanan", []), "item_0009") == 1,
		"MP3: inventori_drop kapal buang 1 Steel; Silica kekal; beg baharu tercipta")
	var id_beg := int(b.get("id", 0))
	# Drop All Steel sahaja.
	_kapal_n = 0
	_hantar({"type": "inventori_drop", "sumber": "kapal", "kapal": 1, "id": "item_0009", "jumlah": -1})
	var dropall := await _tunggu_mp(3000, func(): return _kapal_n > 0 \
		and _jumlah(_kapal_id(1).get("simpanan", []), "item_0009") == 0 \
		and id_beg > 0 and _jumlah(_beg_id(id_beg).get("simpanan", []), "item_0009") == 3)
	_semak(dropall and _jumlah(_kapal_id(1).get("simpanan", []), "item_0003") == 2 \
		and _senarai_beg().size() == 1,
		"MP4: Drop All Steel terpilih sahaja; Silica kekal; drop masuk beg SAMA")
	_kapal_n = 0
	_hantar({"type": "inventori_drop", "sumber": "kapal", "kapal": 1, "id": "item_0003", "jumlah": -1})
	var dropall2 := await _tunggu_mp(3000, func(): return _kapal_n > 0 \
		and _jumlah(_kapal_id(1).get("simpanan", []), "item_0003") == 0 \
		and _jumlah(_beg_id(id_beg).get("simpanan", []), "item_0003") == 2)
	var b_all := _beg_id(id_beg)
	_semak(dropall2 and _jumlah(b_all.get("simpanan", []), "item_0009") == 3 and _senarai_beg().size() == 1,
		"MP5: drop Silica masuk beg sama; Steel 3 kekal; jumlah beg tetap 1")
	# Turun kapal dahulu (beg tidak boleh diambil semasa dalam kapal).
	_hantar({"type": "kapal_keluar"})
	await _pump(200)
	# Ambil item dari beg (buka semula).
	_beg_n = 0
	_inv_n = 0
	_hantar({"type": "beg_ambil", "beg": id_beg, "id": "item_0009", "jumlah": 2})
	var ambil := await _tunggu_mp(3000, func(): return _beg_n > 0 and _inv_n > 0 \
		and _jumlah(_beg_id(id_beg).get("simpanan", []), "item_0009") == 1)
	_semak(ambil and _jumlah(_senarai_inv(), "item_0009") == 2 \
		and _jumlah(_beg_id(id_beg).get("simpanan", []), "item_0003") == 2,
		"MP6: beg boleh diambil semula (Steel 2 ke inventori); item lain kekal")
	# Uji storage Up/Down + Drop dari storage.
	_hantar({"type": "pos", "x": 160.0, "y": 250.0})
	await _pump(200)
	# Down: ambil semua Silica dari storage (fixture Steel 3, Silica 2).
	_inv_n = 0
	_hantar({"type": "storage_aksi", "x": 160.0, "y": 250.0, "aksi": "ambil", "id": "item_0003", "jumlah": -1})
	var down := await _tunggu_mp(3000, func(): return _inv_n > 0 \
		and _jumlah(_senarai_inv(), "item_0003") == 2)
	await _pump(100)
	var st := {}
	var e_st = _simpan.get("kesan", {})
	# kesan terakhir disimpan; ambil simpanan daripada mesej storage_state jika ada
	if typeof(e_st) == TYPE_DICTIONARY and str(e_st.get("kesan", "")) == "storage_state":
		st = e_st
	_semak(down and _jumlah(_senarai_inv(), "item_0003") == 2 \
		and (_jumlah(st.get("simpanan", []), "item_0003") == 0 or st.is_empty()),
		"MP7: storage Down (ambil -1) pindah SEMUA Silica ke pemain")
	# Up: simpan semua Steel yang dipegang pemain (2 unit) ke storage.
	_inv_n = 0
	_hantar({"type": "storage_aksi", "x": 160.0, "y": 250.0, "aksi": "simpan", "id": "item_0009", "jumlah": -1})
	var up := await _tunggu_mp(3000, func(): return _inv_n > 0 \
		and _jumlah(_senarai_inv(), "item_0009") == 0)
	await _pump(100)
	_semak(up, "MP8: storage Up (simpan -1) pindah SEMUA Steel pemain ke storage")
	# Drop dari storage: Steel 1 (storage tinggal 2, Silica dan item lain kekal).
	_beg_n = 0
	_hantar({"type": "inventori_drop", "sumber": "storan", "x": 160.0, "y": 250.0, "id": "item_0009", "jumlah": 1})
	var drop_st := await _tunggu_mp(3000, func(): return _beg_n > 0 \
		and _jumlah(_beg_id(id_beg).get("simpanan", []), "item_0009") == 2)
	_semak(drop_st and _jumlah(_beg_id(id_beg).get("simpanan", []), "item_0003") == 2 \
		and _senarai_beg().size() == 1,
		"MP9: Drop 1 Steel dari storage -> beg berdekatan SAMA (Steel 2, Silica 2)")
	# Drop dari inventori pemain (pegang Silica 2) -> beg sama.
	_beg_n = 0
	_inv_n = 0
	_hantar({"type": "inventori_drop", "sumber": "pemain", "id": "item_0003", "jumlah": -1})
	var drop_p := await _tunggu_mp(3000, func(): return _beg_n > 0 and _inv_n > 0 \
		and _jumlah(_beg_id(id_beg).get("simpanan", []), "item_0003") == 4)
	_semak(drop_p and _jumlah(_senarai_inv(), "item_0003") == 0 and _senarai_beg().size() == 1,
		"MP10: Drop All Silica dari inventori pemain -> beg SAMA, item lain tidak terjejas")
	# Server tolak drop storage dari jauh.
	_hantar({"type": "pos", "x": 2000.0, "y": 2000.0})
	await _pump(200)
	_beg_n = 0
	_hantar({"type": "inventori_drop", "sumber": "storan", "x": 160.0, "y": 250.0, "id": "item_0009", "jumlah": 1})
	await _pump(250)
	_semak(_beg_n == 0 and _jumlah(_beg_id(id_beg).get("simpanan", []), "item_0009") == 2,
		"MP11: drop storage dari jauh ditolak server")
	# Fail JSON kemas kini.
	if DATA_DIR != "":
		var p := DATA_DIR.path_join("beg_server.json")
		var f := FileAccess.open(p, FileAccess.READ)
		var ok_json := false
		if f != null:
			var data = JSON.parse_string(f.get_as_text())
			f.close()
			ok_json = typeof(data) == TYPE_DICTIONARY and typeof(data.get("beg", null)) == TYPE_DICTIONARY \
				and data["beg"].size() == 1
		_semak(ok_json, "MP12: beg bergabung tersimpan ke beg_server.json (1 beg)")

func _jalan() -> void:
	if MODE == "mp":
		await _uji_mp()
	else:
		await _uji_sp()
	if _ws != null:
		_ws.close()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
