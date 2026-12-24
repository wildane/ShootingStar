extends Node2D

## Ujian optimasi snapshot MP klien:
## - State musuh diguna semula bila sama, disalin cetek bila berubah.
## - Nilai lalai/HP/posisi/keadaan sama seperti sebelum optimasi.
## - Kunci jatah paparan jauh guna integer (tiada string "musuh|..." setiap tick).

const METEOR := preload("res://scene/meteorite/meteoritecluster.tscn")

var lulus: bool = true

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(n: int = 1) -> void:
	for i in n:
		await get_tree().process_frame
		await get_tree().physics_frame

func _buat_dunia_uji() -> Node:
	var ibu := Node2D.new()
	ibu.name = "IbuUji"
	add_child(ibu)
	var ysort := Node2D.new()
	ysort.name = "Y_Sort_Container"
	ibu.add_child(ysort)
	var mw := Node.new()
	mw.name = "MultiplayerWorld"
	mw.set_script(load("res://scene/level_3/MultiplayerWorld.gd"))
	ibu.add_child(mw)
	return mw

func _buat_pemain_konteks(pos: Vector2) -> CharacterBody2D:
	var p := CharacterBody2D.new()
	p.name = "PemainUji"
	p.add_to_group("Player")
	p.set_meta("local", true)
	p.collision_layer = 1
	p.collision_mask = 0
	var c := CollisionShape2D.new()
	var kapsul := CapsuleShape2D.new()
	kapsul.radius = 6.0
	kapsul.height = 18.0
	c.shape = kapsul
	p.add_child(c)
	add_child(p)
	p.global_position = pos
	return p

func _jalan() -> void:
	var pemain := _buat_pemain_konteks(Vector2(100.0, 100.0))
	var mw := _buat_dunia_uji()
	await _tunggu(2)

	# 1) Spawn musuh dengan state lengkap; semak nilai.
	var item := {
		"id": 5, "jenis": "husk", "x": 140.0, "y": 110.0, "rot": 0.2,
		"vx": 0.0, "vy": 0.0, "hp": 5,
		"jenis_state": 1, "keadaan": 2, "marah": 3.5, "fasa": "bersedia", "amaran": 0.4,
	}
	mw.call("_on_musuh_update", {"musuh": [item], "sarang": [], "serangan": {}})
	await _tunggu(1)
	var sasaran: Dictionary = mw.get("_musuh_sasaran")
	_semak(sasaran.has("5") and int(sasaran["5"]["hp"]) == 5, "1: musuh baharu di-spawn")
	var state_ref: Dictionary = sasaran["5"]["state"]
	_semak(int(state_ref["jenis_state"]) == 1 and int(state_ref["keadaan"]) == 2
		and is_equal_approx(float(state_ref["marah"]), 3.5)
		and str(state_ref["fasa"]) == "bersedia" and is_equal_approx(float(state_ref["amaran"]), 0.4),
		"2: state awal musuh sama seperti snapshot")
	_semak(mw.get("_musuh").has("5"), "3: cermin musuh wujud")

	# 2) Snapshot sama berulang: state diguna semula (tiada salinan baharu).
	mw.call("reset_metrik_klien")
	mw.call("_on_musuh_update", {"musuh": [item], "sarang": [], "serangan": {}})
	_semak(sasaran["5"]["state"] == state_ref, "4: state sama diguna semula (rujukan sama)")
	var m: Dictionary = mw.call("metrik_klien")
	_semak(int(m["langkau_sama"]) >= 1, "5: snapshot sama dilangkau")

	# 3) Perubahan satu medan: state lama tidak dicemari (salin cetek).
	var ref_lama: Dictionary = sasaran["5"]["state"]
	var item2 := item.duplicate(true)
	item2["marah"] = 1.0
	item2["hp"] = 2
	mw.call("_on_musuh_update", {"musuh": [item2], "sarang": [], "serangan": {}})
	var state_baru: Dictionary = sasaran["5"]["state"]
	_semak(is_equal_approx(float(state_baru["marah"]), 1.0) and int(sasaran["5"]["hp"]) == 2,
		"6: perubahan marah/HP sampai")
	_semak(is_equal_approx(float(ref_lama["marah"]), 3.5),
		"7: state lama tidak dicemari selepas salinan")
	_semak(int(state_baru["keadaan"]) == 2 and str(state_baru["fasa"]) == "bersedia",
		"8: medan state lain dikekalkan")
	_semak(int((mw.get("_musuh")["5"] as Node).get("hp")) == 2, "9: HP nod cermin dikemas kini")

	# 4) Medan state tiada dalam item: nilai lama dikekalkan.
	var item3 := {"id": 5, "jenis": "husk", "x": 140.0, "y": 110.0, "rot": 0.2, "hp": 2}
	mw.call("_on_musuh_update", {"musuh": [item3], "sarang": [], "serangan": {}})
	_semak(is_equal_approx(float((sasaran["5"]["state"] as Dictionary)["marah"]), 1.0)
		and int((sasaran["5"]["state"] as Dictionary)["jenis_state"]) == 1,
		"10: state lama dikekalkan bila medan tiada")

	# 5) Musuh baharu tanpa medan state: nilai lalai sama.
	var item4 := {"id": 6, "jenis": "husk", "x": 150.0, "y": 110.0, "rot": 0.0, "hp": 4}
	mw.call("_on_musuh_update", {"musuh": [item3, item4], "sarang": [], "serangan": {}})
	var st4: Dictionary = sasaran["6"]["state"]
	_semak(int(st4.get("jenis_state", -1)) == 2 and int(st4.get("keadaan", -1)) == 0
		and is_equal_approx(float(st4.get("marah", -1.0)), 0.0)
		and str(st4.get("fasa", "x")) == "" and is_equal_approx(float(st4.get("amaran", -1.0)), 0.0),
		"11: state lalai musuh baharu sama")

	# 6) Kunci jatah paparan jauh integer dan tiada kunci string musuh.
	var k_musuh: int = mw.call("_kunci_jauh", 3, "5")
	var k_met: int = mw.call("_kunci_jauh", 4, "5")
	_semak(typeof(k_musuh) == TYPE_INT and k_musuh != k_met, "12: kunci jauh integer berbeza ikut jenis")
	_semak(bool(mw.call("_boleh_papar_jauh", k_musuh, Vector2(140.0, 110.0))),
		"13: jatah paparan jauh terima kunci integer")
	var ada_string := false
	for k in (mw.get("_masa_papar_jauh") as Dictionary).keys():
		if typeof(k) == TYPE_STRING and (str(k).begins_with("musuh|") or str(k).begins_with("meteorit|")
				or str(k).begins_with("pemain|") or str(k).begins_with("label|")):
			ada_string = true
	_semak(not ada_string, "14: tiada kunci string hot-path dalam jatah paparan jauh")

	# 7) Masuk kawasan ramai musuh (26 lebah): spawn dipecah ikut bingkai,
	# bukan semua sekali gus; akhirnya semua tetap muncul dan tiada pendua.
	# Tunggu giliran spawn kecil (musuh id 6) selesai dahulu supaya kiraan tepat.
	for i in 5:
		if (mw.get("_spawn_musuh_tertunda") as Array).is_empty():
			break
		await _tunggu(1)
	var jumlah_awal: int = (mw.get("_musuh") as Dictionary).size()
	var ramai: Array = []
	for i in 26:
		ramai.append({"id": 1000 + i, "jenis": "lebah", "x": 100.0 + float(i), "y": 100.0,
			"rot": 0.0, "vx": 1.0, "vy": 0.0, "hp": 3, "jenis_state": 0, "keadaan": 0})
	mw.call("_on_musuh_update", {"type": "musuh_laju", "musuh": ramai})
	var serta: int = (mw.get("_musuh") as Dictionary).size() - jumlah_awal
	_semak(serta == 0,
		"15: 26 lebah baharu tidak spawn serta-merta dalam handler (%d)" % serta)
	await _tunggu(1)
	var satu_bingkai: int = (mw.get("_musuh") as Dictionary).size() - jumlah_awal
	_semak(satu_bingkai >= 1 and satu_bingkai <= 6,
		"16: spawn musuh dihadkan beberapa nod sebingkai, bukan 26 (%d)" % satu_bingkai)
	for i in 40:
		if (mw.get("_musuh") as Dictionary).size() >= jumlah_awal + 26:
			break
		await _tunggu(1)
	_semak((mw.get("_musuh") as Dictionary).size() == jumlah_awal + 26,
		"17: semua 26 lebah muncul selepas beberapa bingkai (%d)" % ((mw.get("_musuh") as Dictionary).size() - jumlah_awal))
	mw.call("_on_musuh_update", {"type": "musuh_laju", "musuh": ramai})
	await _tunggu(6)
	_semak((mw.get("_musuh") as Dictionary).size() == jumlah_awal + 26,
		"18: snapshot laju berulang tidak spawn/duplikat lebah (%d)" % ((mw.get("_musuh") as Dictionary).size() - jumlah_awal))

	NetworkManager.aktif = false
	pemain.queue_free()
	mw.get_parent().queue_free()
	await _tunggu(2)
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
