extends Node2D

## Ujian headless: data sesi multiplayer tidak boleh masuk ke slot save
## single player. Simulasi: main MP -> keluar ke menu -> tekan Continue.
## Semak fail slot SP asal tidak berubah dan inventori dipulihkan dari fail SP.

const MENU := preload("res://scene/main_menu/main_menu.tscn")
const SLOT_ID := "uji_mp_isolation"
const URL_STEEL := "res://scene/Item/0009Steel/Steel.tscn"
const URL_SILICA := "res://scene/Item/0003RawSilica/0003RawSilica.tscn"

var lulus: bool = true
var _hash_awal: String = ""
var _teks_awal: String = ""

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _laluan_slot(id: String) -> String:
	return "user://saves/data_%s.json" % id

func _baca_teks(laluan: String) -> String:
	var f := FileAccess.open(laluan, FileAccess.READ)
	if f == null:
		return ""
	var t := f.get_as_text()
	f.close()
	return t

func _ada_item(id_barang: String) -> bool:
	for e in InventoryManager.senarai_barang:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_barang:
			return true
	return false

func _bersih_slot_uji() -> void:
	SaveManager.hapus_slot(SLOT_ID)
	for akhiran in [".bak", ".tmp"]:
		var p: String = _laluan_slot(SLOT_ID) + str(akhiran)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)

func _item_mp() -> Dictionary:
	return {
		"id": "item_0003", "nama": "Raw Silica",
		"ikon": null, "ikon_path": "", "scene_path": URL_SILICA,
		"kuantiti": 9,
			"masa_tamat": [Time.get_unix_time_from_system() - 50.0],
	}

func _jalan() -> void:
	await _tunggu(60)
	_bersih_slot_uji()

	# 1. Sediakan slot save SP asal (Steel x7) dan jadikan ia slot terbaru.
	var data_sp := {
		"versi_simpanan": 1,
		"inventory_items": [{"scene_path": URL_STEEL, "kuantiti": 7}],
		"placed_objects": [], "plans": [], "bags": [], "spawner_data": {},
		"player_data": {"pos_x": 111.0, "pos_y": 222.0},
	}
	var f := FileAccess.open(_laluan_slot(SLOT_ID), FileAccess.WRITE)
	_semak(f != null, "U1: fail save SP ujian ditulis")
	if f == null:
		await _selesai()
		return
	f.store_string(JSON.stringify(data_sp, "\t"))
	f.close()
	var katalog: Dictionary = SaveManager._baca_katalog()
	katalog[SLOT_ID] = {"nama": "Uji MP Isolation",
		"masa": Time.get_unix_time_from_system() + 86400.0}
	SaveManager._tulis_katalog(katalog)
	_hash_awal = FileAccess.get_sha256(_laluan_slot(SLOT_ID))
	_teks_awal = _baca_teks(_laluan_slot(SLOT_ID))
	_semak(_hash_awal != "" and _teks_awal != "", "U2: hash dan kandungan save SP direkod")

	# 2. Simulasi sesi SP sebelumnya: slot dan data_player aktif, inventori SP.
	SaveManager.slot_aktif = SLOT_ID
	SaveManager.data_player = {"pos_x": 111.0, "pos_y": 222.0}
	InventoryManager.senarai_barang.clear()
	InventoryManager.senarai_barang.append({
		"id": "item_0009", "nama": "Steel", "ikon": null,
		"ikon_path": "", "scene_path": URL_STEEL, "kuantiti": 7,
	})

	# 3. Masuk multiplayer (seperti main_menu._on_network_init).
	NetworkManager.aktif = true
	SaveManager.mula_sesi_mp()
	_semak(SaveManager.slot_aktif == "" and SaveManager.data_player.is_empty()
		and InventoryManager.senarai_barang.is_empty(),
		"U3: mula MP kosongkan slot, data_player dan inventori SP")
	InventoryManager.senarai_barang.append(_item_mp())
	_semak(_ada_item("item_0003"), "U4: inventori MP disimulasikan (Raw Silica x9)")
	# Walaupun slot dipaksa, guard MP menghalang simpan.
	SaveManager.slot_aktif = SLOT_ID
	var simpan_mp_ditolak: bool = not SaveManager.simpan_ke_slot(SLOT_ID)
	InventoryManager.proses_tamat_makanan(Time.get_unix_time_from_system())
	_semak(simpan_mp_ditolak and FileAccess.get_sha256(_laluan_slot(SLOT_ID)) == _hash_awal,
		"U5: fail SP tidak berubah semasa sesi MP")

	# 4. Keluar MP ke menu (SaveMenu._ke_menu_utama panggil putuskan).
	NetworkManager.putuskan()
	_semak(not NetworkManager.aktif, "U6: NetworkManager tidak aktif selepas keluar MP")
	_semak(SaveManager.slot_aktif == "" and SaveManager.data_player.is_empty()
		and InventoryManager.senarai_barang.is_empty(),
		"U7: keluar MP kosongkan slot, data_player dan inventori MP")
	_semak(SaveManager.sesi_mp, "U8: penanda sesi MP aktif selepas keluar MP")

	# 5. Inventori MP dan slot tersisa tidak boleh mengubah fail SP.
	InventoryManager.senarai_barang.append(_item_mp())
	SaveManager.slot_aktif = SLOT_ID
	InventoryManager.proses_tamat_makanan(Time.get_unix_time_from_system())
	_semak(FileAccess.get_sha256(_laluan_slot(SLOT_ID)) == _hash_awal
		and _baca_teks(_laluan_slot(SLOT_ID)) == _teks_awal,
		"U9: data MP tidak mengubah fail save SP")

	# 5b. Selepas keluar MP, semua laluan simpan SP tetap ditolak.
	var bilangan_slot_awal := SaveManager.senarai_slot().size()
	var auto_ada_awal := FileAccess.file_exists("user://saves/data_autosave1.json")
	_semak(not SaveManager.save_game(), "U9b: save_game ditolak selepas keluar MP")
	_semak(not SaveManager.save_autosave(), "U9c: save_autosave ditolak selepas keluar MP")
	_semak(not SaveManager.simpan_ke_slot(SLOT_ID), "U9d: simpan_ke_slot ditolak selepas keluar MP")
	_semak(SaveManager.simpan_slot_baru("Uji MP") == "", "U9e: simpan_slot_baru ditolak selepas keluar MP")
	_semak(FileAccess.get_sha256(_laluan_slot(SLOT_ID)) == _hash_awal
		and SaveManager.senarai_slot().size() == bilangan_slot_awal
		and FileAccess.file_exists("user://saves/data_autosave1.json") == auto_ada_awal,
		"U9f: tiada fail slot atau autosave baharu selepas keluar MP")

	# 5c. Putus paksa semasa MP juga kosongkan slot, data_player dan inventori.
	NetworkManager.aktif = true
	SaveManager.slot_aktif = SLOT_ID
	SaveManager.data_player = {"pos_x": 111.0, "pos_y": 222.0}
	InventoryManager.senarai_barang.append(_item_mp())
	NetworkManager._putus_paksa("uji putus MP")
	_semak(not NetworkManager.aktif and SaveManager.slot_aktif == ""
		and SaveManager.data_player.is_empty() and InventoryManager.senarai_barang.is_empty()
		and SaveManager.sesi_mp,
		"U9g: putus paksa MP kosongkan slot, data_player dan inventori")

	# 6. Tekan Continue di menu utama.
	var menu = MENU.instantiate()
	add_child(menu)
	await _tunggu(160)
	menu.set("scene_sasaran", null)
	menu.call("_on_teruskan")
	await _tunggu(120)
	_semak(SaveManager.slot_aktif == SLOT_ID, "U10: Continue pilih slot SP terbaru (%s)" % SaveManager.slot_aktif)
	_semak(not SaveManager.sesi_mp, "U11: Continue tukar semula ke mod SP")
	_semak(InventoryManager.senarai_barang.is_empty(),
		"U12: Continue bersihkan inventori MP sebelum muat slot SP")

	# 7. Muat slot SP (seperti level_3._ready -> SaveManager.load_game).
	var bekas := Node2D.new()
	bekas.name = "Y_Sort_Container"
	add_child(bekas)
	SaveManager.load_game(self)
	await _tunggu(120)
	_semak(_ada_item("item_0009") and not _ada_item("item_0003"),
		"U13: inventori dipulihkan dari fail SP (Steel ada, Raw Silica MP tiada)")
	var qty := 0
	for e in InventoryManager.senarai_barang:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == "item_0009":
			qty = int(e.get("kuantiti", 0))
	_semak(qty == 7, "U14: kuantiti Steel dari save SP = 7 (%d)" % qty)
	_semak(is_equal_approx(float(SaveManager.data_player.get("pos_x", -1.0)), 111.0),
		"U15: data_player SP dipulihkan dari fail slot SP")
	_semak(FileAccess.get_sha256(_laluan_slot(SLOT_ID)) == _hash_awal
		and _baca_teks(_laluan_slot(SLOT_ID)) == _teks_awal,
		"U16: save SP asal tidak berubah (hash dan kandungan sama)")

	# 8. SP biasa: simpan dan muat semula masih berfungsi selepas Continue.
	InventoryManager.senarai_barang.append({
		"id": "item_0003", "nama": "Raw Silica", "ikon": null,
		"ikon_path": "", "scene_path": URL_SILICA, "kuantiti": 2,
	})
	_semak(SaveManager.save_game(), "U17: SP save_game berjaya selepas Continue")
	var teks_selepas := _baca_teks(_laluan_slot(SLOT_ID))
	_semak(teks_selepas != _teks_awal and teks_selepas.contains("0003RawSilica.tscn"),
		"U18: fail slot SP dikemas kini dengan inventori SP semasa")
	InventoryManager.senarai_barang.clear()
	SaveManager.slot_aktif = SLOT_ID
	SaveManager.sesi_mp = false
	SaveManager.load_game(self)
	await _tunggu(120)
	var ada_silica := false
	var qty_steel := 0
	for e in InventoryManager.senarai_barang:
		if typeof(e) == TYPE_DICTIONARY:
			if str(e.get("id", "")) == "item_0003":
				ada_silica = true
			if str(e.get("id", "")) == "item_0009":
				qty_steel = int(e.get("kuantiti", 0))
	_semak(ada_silica and qty_steel == 7,
		"U19: load_game SP pulihkan Steel 7 dan Raw Silica 2")

	menu.queue_free()
	await _tunggu(80)
	await _selesai()

func _selesai() -> void:
	# Pulihkan autoload dan bersihkan fail ujian.
	SaveManager.slot_aktif = ""
	SaveManager.data_player = {}
	SaveManager.sesi_mp = false
	NetworkManager.aktif = false
	InventoryManager.senarai_barang.clear()
	InventoryManager.inventory_dikemaskini.emit()
	_bersih_slot_uji()
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
