extends Node

const URL_IKAN := "res://scene/Item/0035FishSoup/0035FishSoup.tscn"
const URL_MASAK := "res://scene/Item/0034IkanMasak/0034IkanMasak.tscn"
var lulus := true

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _baca_slot(id: String) -> Dictionary:
	var f := FileAccess.open("user://saves/data_%s.json" % id, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	return d if typeof(d) == TYPE_DICTIONARY else {}

func _cari_item(id: String) -> Dictionary:
	for e in InventoryManager.senarai_barang:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			return e
	return {}

func _caps(e: Dictionary) -> Array:
	var out: Array = []
	if typeof(e.get("masa_tamat", null)) == TYPE_ARRAY:
		for v in e.get("masa_tamat", []):
			out.append(float(v))
	return out

func _ready() -> void:
	call_deferred("_jalan")

func _jalan() -> void:
	var now: float = Time.get_unix_time_from_system()
	var id_slot := "uji_sp_timer"
	SaveManager.slot_aktif = id_slot
	var data := {
		"versi_simpanan": 1,
		"inventory_items": [
			{"scene_path": URL_IKAN, "kuantiti": 4,
				"masa_tamat": [now + 120.0, now + 300.0, now + 1500.0, now + 9999.0]},
			{"scene_path": URL_MASAK, "kuantiti": 2,
				"masa_tamat": [now + 60.0]},
		],
		"placed_objects": [], "plans": [], "bags": [], "spawner_data": {},
	}
	var f := FileAccess.open("user://saves/data_%s.json" % id_slot, FileAccess.WRITE)
	_semak(f != null, "SPT0: fail save lama ditulis")
	if f == null:
		await _selesai()
		return
	f.store_string(JSON.stringify(data))
	f.close()

	# 1) Restore SP: cap berlebih dibersihkan, cap baki sah kekal.
	SaveManager.load_game(self)
	await get_tree().process_frame
	var sup := _cari_item("item_0035")
	var masak := _cari_item("item_0034")
	var cs := _caps(sup)
	var cm := _caps(masak)
	_semak(not sup.is_empty() and int(sup.get("kuantiti", 0)) == 4 and cs.size() == 4,
		"SPT1: Fish Soup qty=4, 4 cap selepas restore")
	_semak(cs.size() == 4 and cs[0] >= now + 90.0 and cs[0] <= now + 140.0 \
		and cs[1] >= now + 270.0 and cs[1] <= now + 320.0,
		"SPT2: cap awal yang sah dikekalkan (baki ~120s dan ~300s kekal)")
	_semak(cs.size() == 4 \
		and cs[2] >= now + 1480.0 and cs[2] <= now + 1520.0 \
		and cs[3] >= now + 9970.0 and cs[3] <= now + 10030.0,
		"SPT3: cap sedia ada 1500s/9999s dikekalkan tanpa potong")
	_semak(not masak.is_empty() and int(masak.get("kuantiti", 0)) == 2 and cm.size() == 2
		and cm[0] >= now + 40.0 and cm[0] <= now + 80.0 \
		and cm[1] >= now + 630.0 and cm[1] <= now + 700.0,
		"SPT4: Cooked Fish cap hilang dilengkapkan selepas cap lewat (max+D ~660s)")
	var baki_sup: float = float(cs[0]) - now if not cs.is_empty() else -1.0
	_semak(baki_sup > 90.0 and baki_sup < 150.0,
		"SPT5: baki masa unit paling awal Fish Soup kekal betul (~%.0fs)" % baki_sup)

	# 2) Tiada lagi hook cleanup lama: muat inventori tidak menulis semula fail save.
	var disk := _baca_slot(id_slot)
	var disk_inv: Array = disk.get("inventory_items", []) if typeof(disk.get("inventory_items", null)) == TYPE_ARRAY else []
	var disk_sup: Array = []
	var disk_qty := 0
	for e in disk_inv:
		if str((e as Dictionary).get("scene_path", "")) == URL_IKAN:
			disk_qty = int((e as Dictionary).get("kuantiti", 0))
			if typeof((e as Dictionary).get("masa_tamat", null)) == TYPE_ARRAY:
				disk_sup = (e as Dictionary).get("masa_tamat", [])
	_semak(disk_qty == 4 and disk_sup.size() == 4 \
		and float(disk_sup[0]) >= now + 90.0 and float(disk_sup[0]) <= now + 140.0 \
		and float(disk_sup[2]) >= now + 1400.0 and float(disk_sup[3]) >= now + 9900.0,
		"SPT6: fail save tidak ditulis semula semasa muat (tiada hook cleanup lama)")

	# 3) proses_tamat_makanan tidak lagi cleanup cap lama atau simpan automatik.
	var laluan_slot := "user://saves/data_%s.json" % id_slot
	var hash_disk_sebelum := FileAccess.get_sha256(laluan_slot)
	var sup2 := _cari_item("item_0035")
	sup2["masa_tamat"] = [now + 100.0, now + 200.0, now + 5000.0, now + 7777.0]
	sup2["kuantiti"] = 4
	var basi := InventoryManager.proses_tamat_makanan(now)
	var cs2 := _caps(sup2)
	_semak(basi == 0 and cs2.size() == 4 \
		and cs2[0] >= now + 95.0 and cs2[0] <= now + 105.0 \
		and cs2[1] >= now + 195.0 and cs2[1] <= now + 205.0 \
		and cs2[2] >= now + 4970.0 and cs2[2] <= now + 5030.0 \
		and cs2[3] >= now + 7747.0 and cs2[3] <= now + 7807.0,
		"SPT7: proses_tamat_makanan kekalkan semua cap sedia ada tanpa reset")
	_semak(FileAccess.get_sha256(laluan_slot) == hash_disk_sebelum,
		"SPT8: tiada simpan automatik bila cleanup lama tiada")

	# 4) Spoil masih berfungsi seperti asal (tidak diubah).
	sup2["masa_tamat"] = [now - 5.0, now + 500.0]
	sup2["kuantiti"] = 2
	var basi2 := InventoryManager.proses_tamat_makanan(now)
	var baki_qty := int(_cari_item("item_0035").get("kuantiti", 0))
	var basi_item := _cari_item("item_0036")
	_semak(basi2 == 1 and baki_qty == 1 and not basi_item.is_empty() \
		and int(basi_item.get("kuantiti", 0)) >= 1,
		"SPT9: logik spoil kekal (1 unit tamat -> Spoiled Food, baki 1)")
	await _selesai()

func _selesai() -> void:
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
