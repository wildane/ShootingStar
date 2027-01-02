extends Node2D

## Ujian unit state Research Storage MP (per grid PowerGrid), guna logik
## ResearchStorage yang sama dengan SP Fasa 1. Tiada server diperlukan.

const RS := preload("res://scene/level_3/build_system/research_table/ResearchStorage.gd")

var lulus: bool = true

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _ready() -> void:
	var grid_a := "grid:aaa"
	var grid_b := "grid:bbb"
	var states: Dictionary = {grid_a: RS.state_baru(), grid_b: RS.state_baru()}
	_semak(RS.state_baru().has("bahan") and RS.state_baru().has("masa_mula"),
		"M1: state MP simpan bahan dan masa mula")
	var st_a: Dictionary = states[grid_a]
	var dibayar := [{"id": "item_0009", "nama": "Steel", "jumlah": 4},
		{"id": "item_0003", "nama": "Raw Silica", "jumlah": 2}]
	_semak(RS.boleh_mula(st_a, false, true) == false,
		"M2: tiada kuasa grid tidak boleh mula")
	_semak(RS.mula(st_a, dibayar, 1234.5) and RS.sedang_aktif(st_a),
		"M3: sesiapa boleh mula dan bahan disimpan dalam state")
	_semak((st_a["bahan"] as Array).size() == 2 and is_equal_approx(float(st_a["masa_mula"]), 1234.5),
		"M4: bahan dan masa mula direkod")
	_semak(not RS.mula(st_a, dibayar, 9999.0),
		"M5: satu research aktif satu masa per grid")
	_semak(not RS.sedang_aktif(states[grid_b]) and not RS.sudah_unlock(states[grid_b]),
		"M6: grid lain tidak terjejas (state per grid)")
	_semak(not RS.kemajukan(st_a, 30.0, false) and float(st_a["masa"]) == 0.0,
		"M7: tiada kuasa grid tidak memajukan progres")
	RS.kemajukan(st_a, 60.0, true)
	_semak(is_equal_approx(RS.progres(st_a), 0.5),
		"M8: progres MP ikut masa (60/120)")
	var data := RS.data_simpan(st_a)
	_semak(data.has("research_bahan") and data.has("research_masa_mula")
		and bool(data.get("research_aktif", false)),
		"M9: data simpan MP lengkap (bahan, masa mula, aktif, progres)")
	var pulih := RS.pakai_data_simpan(data)
	_semak(is_equal_approx(float(pulih["masa"]), 60.0) and (pulih["bahan"] as Array).size() == 2
		and is_equal_approx(float(pulih["masa_mula"]), 1234.5),
		"M10: state MP kekal selepas simpan/muat")
	_semak(RS.kemajukan(pulih, 60.0, true) and RS.sudah_unlock(pulih),
		"M11: 120 saat selesai dan unlock per grid")
	var data_unlock := RS.data_simpan(pulih)
	var pulih2 := RS.pakai_data_simpan(data_unlock)
	_semak(RS.sudah_unlock(pulih2) and not RS.mula(pulih2),
		"M12: unlock kekal selepas save dan tidak boleh mula semula")
	# Kunci grid fallback: kedudukan sel sama = kunci sama, sel berbeza = beza.
	var n1 := Node2D.new()
	var n2 := Node2D.new()
	var n3 := Node2D.new()
	add_child(n1)
	add_child(n2)
	add_child(n3)
	n1.global_position = Vector2(24.0, 40.0)
	n2.global_position = Vector2(24.0, 40.0)
	n3.global_position = Vector2(104.0, 40.0)
	var k1 := RS.kunci_grid(n1)
	_semak(k1 != "" and k1 == RS.kunci_grid(n2) and k1 != RS.kunci_grid(n3),
		"M13: kunci grid sama untuk rangkaian sama, beza untuk grid lain")
	# Fasa 2B: bahan dari Storage pada grid sama.
	var st1 := [{"id": "item_0009", "nama": "Steel", "kuantiti": 5},
		{"id": "item_0003", "nama": "Raw Silica", "kuantiti": 3}]
	var senarai_storan := [st1]
	_semak(int(RS.stok_storan(senarai_storan).get("item_0009", 0)) == 5
		and int(RS.stok_storan(senarai_storan).get("item_0003", 0)) == 3,
		"S1: stok Storage dikira ikut grid")
	_semak(RS.cukup_storan(senarai_storan) and RS.kurang_storan(senarai_storan).is_empty(),
		"S2: Storage cukup untuk 4 Steel + 2 Raw Silica")
	_semak(RS.tolak_storan(senarai_storan)
		and int(RS.stok_storan(senarai_storan).get("item_0009", 0)) == 1
		and int(RS.stok_storan(senarai_storan).get("item_0003", 0)) == 1,
		"S3: bahan ditolak dari Storage (4 Steel + 2 Raw Silica)")
	var kurang := RS.kurang_storan(senarai_storan)
	_semak(kurang.size() == 2 and int(kurang[0].get("kurang", 0)) == 3
		and int(kurang[1].get("kurang", 0)) == 1,
		"S4: kes tak cukup senarai bahan yang kurang (Steel 3, Raw Silica 1)")
	var st_kurang := [{"id": "item_0009", "nama": "Steel", "kuantiti": 3},
		{"id": "item_0003", "nama": "Raw Silica", "kuantiti": 1}]
	_semak(not RS.tolak_storan([st_kurang])
		and int(RS.stok_storan([st_kurang]).get("item_0009", 0)) == 3
		and int(RS.stok_storan([st_kurang]).get("item_0003", 0)) == 1,
		"S5: Storage tak cukup tidak mula dan tiada tolakan bahan")
	# Dua permintaan (dua klien) pada stok tepat: hanya satu tolakan berlaku.
	var st_tepat := [{"id": "item_0009", "nama": "Steel", "kuantiti": 4},
		{"id": "item_0003", "nama": "Raw Silica", "kuantiti": 2}]
	var arr_tepat := [st_tepat]
	var tolak_1: bool = RS.tolak_storan(arr_tepat)
	var tolak_2: bool = RS.tolak_storan(arr_tepat)
	_semak(tolak_1 and not tolak_2 and RS.stok_storan(arr_tepat).is_empty(),
		"S6: dua klien tidak tolak bahan dua kali (server sekali sahaja)")
	# Fasa 2C: order SP - inventori pemain dahulu, kemudian Storage grid.
	var inv_cukup: Array = [
		{"id": "item_0009", "nama": "Steel", "kuantiti": 4},
		{"id": "item_0003", "nama": "Raw Silica", "kuantiti": 2},
	]
	var stor_a: Array = [
		{"id": "item_0009", "nama": "Steel", "kuantiti": 10},
		{"id": "item_0003", "nama": "Raw Silica", "kuantiti": 10},
	]
	_semak(RS.tolak_bahan_mp(inv_cukup, [stor_a])
		and inv_cukup.is_empty()
		and int(RS.stok_storan([stor_a]).get("item_0009", 0)) == 10
		and int(RS.stok_storan([stor_a]).get("item_0003", 0)) == 10,
		"S7: inventori cukup - Storage tidak disentuh")
	var inv_separa: Array = [
		{"id": "item_0009", "nama": "Steel", "kuantiti": 2},
		{"id": "item_0003", "nama": "Raw Silica", "kuantiti": 1},
	]
	var stor_b: Array = [
		{"id": "item_0009", "nama": "Steel", "kuantiti": 10},
		{"id": "item_0003", "nama": "Raw Silica", "kuantiti": 10},
	]
	_semak(RS.tolak_bahan_mp(inv_separa, [stor_b])
		and inv_separa.is_empty()
		and int(RS.stok_storan([stor_b]).get("item_0009", 0)) == 8
		and int(RS.stok_storan([stor_b]).get("item_0003", 0)) == 9,
		"S8: inventori separa - baki diambil dari Storage (Steel 8, Raw Silica 9)")
	var inv_kurang: Array = [
		{"id": "item_0009", "nama": "Steel", "kuantiti": 1},
	]
	var stor_kurang: Array = [
		{"id": "item_0009", "nama": "Steel", "kuantiti": 2},
		{"id": "item_0003", "nama": "Raw Silica", "kuantiti": 1},
	]
	var kurang_dua := RS.kurang_bahan_mp(inv_kurang, [stor_kurang])
	_semak(kurang_dua.size() == 2 and int(kurang_dua[0].get("kurang", 0)) == 1
		and int(kurang_dua[1].get("kurang", 0)) == 1,
		"S9: kedua-dua tak cukup - senarai bahan kurang (Steel 1, Raw Silica 1)")
	_semak(not RS.tolak_bahan_mp(inv_kurang, [stor_kurang])
		and int(RS.stok_inventori(inv_kurang).get("item_0009", 0)) == 1
		and int(RS.stok_storan([stor_kurang]).get("item_0009", 0)) == 2
		and int(RS.stok_storan([stor_kurang]).get("item_0003", 0)) == 1,
		"S10: kedua-dua tak cukup - tiada bahan ditolak separuh")
	print("UJIAN RESEARCH STORAGE MP: " + ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)
