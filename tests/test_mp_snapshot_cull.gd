extends Node2D

## Ujian headless BUG 32: culling snapshot klien, dedupe nilai sama, dan
## keadaan akhir masih sampai bila objek dekat / selepas teleport.
## Tidak menggunakan server; menguji logik MultiplayerWorld secara langsung.

const PEMAIN := preload("res://scene/astro/astro2.tscn")
const HUSK := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")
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

	# 1) Snapshot pemain jauh: sama berulang = skip; berubah dekat = apply.
	var data_pemain := {
		"7": {"x": 130.0, "y": 120.0, "state": "base", "rot": 0.5, "rot_visual": 0.5,
			"nama": "Rakan", "dalam_kapal": false, "bergerak": false,
			"lombong": {"hidup": false}},
	}
	mw.call("reset_metrik_klien")
	mw.call("_on_world_update", data_pemain)
	for i in 9:
		mw.call("_on_world_update", data_pemain)
	var m1: Dictionary = mw.call("metrik_klien")
	_semak(m1["snapshot"] == 10, "10 snapshot dunia diterima")
	_semak(m1["langkau_sama"] >= 9, "snapshot pemain sama dilangkau (%s)" % m1["langkau_sama"])
	_semak(m1["item"] > m1["apply"] * 5, "apply objek jauh/sama jauh lebih sedikit (%s/%s)" % [m1["apply"], m1["item"]])

	# Berubah dekat: state base -> angkasa mesti sampai serta-merta.
	var data_angkasa := data_pemain.duplicate(true)
	data_angkasa["7"]["state"] = "angkasa"
	data_angkasa["7"]["x"] = 131.0
	mw.call("_on_world_update", data_angkasa)
	await _tunggu(2)
	var nod_jauh = mw.get("_pemain_jauh")["7"]
	var sm = nod_jauh.get_node("StateMachine")
	_semak(str(sm.get("state_sekarang").name) == "AngkasaState", "tukar state base->angkasa sampai dekat")
	_semak(mw.get("_posisi_sasaran")["7"] == Vector2(131.0, 120.0), "posisi sasaran baharu disimpan")

	# Jauh: snapshot berubah (posisi sahaja) tidak apply nod terus, tetapi sasaran
	# disimpan dan selepas teleport dekat + physics, posisi terkini sampai.
	pemain.global_position = Vector2(5000.0, 5000.0)
	mw.call("reset_metrik_klien")
	var data_jauh := data_angkasa.duplicate(true)
	data_jauh["7"]["x"] = 900.0
	data_jauh["7"]["y"] = 900.0
	mw.call("_on_world_update", data_jauh)
	await _tunggu(1)
	var m_jauh: Dictionary = mw.call("metrik_klien")
	_semak(m_jauh["langkau_jauh"] >= 1, "snapshot pemain jauh dilangkau untuk paparan")
	_semak(mw.get("_posisi_sasaran")["7"] == Vector2(900.0, 900.0), "sasaran jauh tetap dikemas kini")
	# Teleport dekat: posisi nod mesti sampai tanpa menunggu timer jauh.
	pemain.global_position = Vector2(890.0, 900.0)
	await _tunggu(3)
	_semak(nod_jauh.global_position.distance_to(Vector2(900.0, 900.0)) < 1.0,
		"selepas teleport dekat, posisi pemain jauh sampai (%s)" % nod_jauh.global_position)

	# 2) Musuh jauh dan dekat: keadaan/HP berubah sampai; posisi jauh ditangguh.
	var senarai_musuh: Array = []
	for id in range(1, 31):
		senarai_musuh.append({
			"id": id, "jenis": "husk",
			"x": 100000.0 if id > 2 else 150.0,
			"y": 100000.0 if id > 2 else 100.0,
			"rot": 0.0, "hp": 5, "jenis_state": 2, "keadaan": 0,
		})
	var data_musuh := {"musuh": senarai_musuh, "sarang": [], "serangan": {}}
	mw.call("reset_metrik_klien")
	mw.call("_on_musuh_update", data_musuh)
	for i in 9:
		mw.call("_on_musuh_update", data_musuh)
	var m2: Dictionary = mw.call("metrik_klien")
	_semak(m2["item"] == 300, "30 musuh x 10 snapshot = 300 item dikira (%s)" % m2["item"])
	_semak(m2["apply"] <= 32, "apply musuh sama dielak (%s/%s)" % [m2["apply"], m2["item"]])
	_semak(m2["langkau_sama"] >= 270, "kebanyakan item musuh sama dilangkau (%s)" % m2["langkau_sama"])
	# Spawn berperingkat: tunggu giliran spawn selesai (maks 3 nod/bingkai).
	for i in 30:
		if mw.get("_musuh").size() == 30:
			break
		await _tunggu(1)
	_semak(mw.get("_musuh").size() == 30, "semua 30 musuh berjaya di-spawn (join/awal)")

	# Perubahan HP/state musuh dekat mesti sampai walaupun snapshot sama posisi.
	var musuh_dekat = mw.get("_musuh")["1"]
	senarai_musuh[0]["hp"] = 2
	senarai_musuh[0]["keadaan"] = 1
	mw.call("_on_musuh_update", {"musuh": senarai_musuh, "sarang": [], "serangan": {}})
	_semak(int(musuh_dekat.get("hp")) == 2, "HP musuh dekat dikemas kini bila berubah")

	# 3) Meteorit jauh: posisi berubah disimpan; bila dekat, sampai.
	var met_list := [
		{"id": 11, "x": 100000.0, "y": 100000.0, "rot": 0.0, "hp": 10},
		{"id": 12, "x": 140.0, "y": 105.0, "rot": 0.0, "hp": 10},
	]
	pemain.global_position = Vector2(100.0, 100.0)
	mw.call("reset_metrik_klien")
	mw.call("_on_dunia_update", {"meteorit": met_list, "mayat": []})
	for i in 9:
		mw.call("_on_dunia_update", {"meteorit": met_list, "mayat": []})
	var m3: Dictionary = mw.call("metrik_klien")
	_semak(m3["item"] == 20, "2 meteorit x 10 snapshot = 20 item (%s)" % m3["item"])
	_semak(m3["langkau_sama"] >= 18, "meteorit sama dilangkau (%s)" % m3["langkau_sama"])
	var met_dekat = mw.get("_meteorit")["12"]
	_semak(met_dekat != null and met_dekat.global_position.distance_to(Vector2(140.0, 105.0)) < 0.5,
		"meteorit dekat berada di posisi server")
	met_list[0]["x"] = 990.0
	met_list[0]["y"] = 990.0
	mw.call("_on_dunia_update", {"meteorit": met_list, "mayat": []})
	_semak(mw.get("_meteorit_sasaran")["11"]["pos"] == Vector2(990.0, 990.0), "sasaran meteorit jauh dikemas kini")
	met_list[0]["hp"] = 6
	mw.call("_on_dunia_update", {"meteorit": met_list, "mayat": []})
	_semak(int((mw.get("_meteorit")["11"] as Node).get("hp")) == 6, "HP meteorit berubah sampai (termasuk jauh)")

	# 4) Keadaan mesin (kesan) sama berulang = skip; berubah = apply; jauh ditangguh
	# dan sampai bila pemain kembali dekat.
	var mw_ibu: Node = mw.get_parent()
	var storage_scene := load("res://scene/level_3/build_system/storage/Storage_Actual.tscn") as PackedScene
	var stor := storage_scene.instantiate() as Node2D
	stor.set_meta("server_spawned", true)
	(mw_ibu.get_node("Y_Sort_Container")).add_child(stor)
	stor.global_position = Vector2(150.0, 100.0)
	await _tunggu(2)
	mw.call("reset_metrik_klien")
	var state_stor := {"type": "kesan", "kesan": "storage_state", "x": 150.0, "y": 100.0,
		"simpanan": [{"id": "item_0009", "nama": "Steel", "kuantiti": 4}]}
	mw.call("_on_kesan_update", state_stor)
	for i in 9:
		mw.call("_on_kesan_update", state_stor)
	var m4: Dictionary = mw.call("metrik_klien")
	_semak(m4["item"] == 10, "10 kesan storage_state dikira (%s)" % m4["item"])
	_semak(m4["langkau_sama"] >= 9, "storage_state sama dilangkau (%s)" % m4["langkau_sama"])
	var simpanan = stor.get("simpanan")
	_semak(typeof(simpanan) == TYPE_ARRAY and simpanan.size() == 1 and int(simpanan[0].get("kuantiti", 0)) == 4,
		"kandungan storage dekat sampai")

	# Jauh: perubahan pertama apply, perubahan kedua dalam tempoh 0.5 s ditangguh,
	# kemudian state terkini sampai selepas teleport dekat.
	pemain.global_position = Vector2(5000.0, 5000.0)
	await _tunggu(1)
	var state_far := state_stor.duplicate(true)
	state_far["simpanan"][0]["kuantiti"] = 5
	mw.call("_on_kesan_update", state_far)
	var state_far2 := state_stor.duplicate(true)
	state_far2["simpanan"][0]["kuantiti"] = 9
	mw.call("_on_kesan_update", state_far2)
	var simpanan_jauh = stor.get("simpanan")
	_semak(int(simpanan_jauh[0].get("kuantiti", 0)) == 5, "storage_state jauh berubah kedua ditangguh dahulu")
	pemain.global_position = Vector2(150.0, 100.0)
	await _tunggu(3)
	simpanan = stor.get("simpanan")
	_semak(int(simpanan[0].get("kuantiti", 0)) == 9, "storage_state terkini sampai selepas teleport dekat")

	# 5) Kapal: item sama = skip, dekat = kadar penuh, jauh berubah ditangguh lalu
	# sampai bila dekat. Kapal dekat/own tidak diubah.
	NetworkManager.aktif = true
	var kapal_data := {"id": 21, "jenis": "kapal_kecil", "pemilik": "A", "x": 160.0, "y": 100.0,
		"rot": 0.0, "vx": 0.0, "vy": 0.0, "rv": 0.0, "hp": 10.0, "hp_maks": 10.0,
		"tenaga": 100.0, "tenaga_maks": 100.0, "rosak": false, "railgun_aktif": false,
		"alat_aktif": false, "alat_hidup": false, "alat_menyentuh": false,
		"warna": "", "warna_alur": "", "penunggang": "", "simpanan": [], "upgrade": {}}
	var kapal_jauh_data := kapal_data.duplicate(true)
	kapal_jauh_data["id"] = 22
	kapal_jauh_data["x"] = 100000.0
	kapal_jauh_data["y"] = 100000.0
	mw.call("reset_metrik_klien")
	mw.call("_on_kapal_update", {"kapal": [kapal_data, kapal_jauh_data]})
	for i in 9:
		mw.call("_on_kapal_update", {"kapal": [kapal_data, kapal_jauh_data]})
	var m5: Dictionary = mw.call("metrik_klien")
	_semak(m5["item"] == 20, "2 kapal x 10 snapshot = 20 item (%s)" % m5["item"])
	_semak(m5["langkau_sama"] >= 18, "kapal sama dilangkau (%s)" % m5["langkau_sama"])
	var kapal_dekat = mw.get("_kapal_server")["21"]
	_semak(kapal_dekat != null and kapal_dekat.global_position.distance_to(Vector2(160.0, 100.0)) < 1.0,
		"kapal dekat di posisi server")
	var kapal_data2 := kapal_data.duplicate(true)
	kapal_data2["x"] = 170.0
	kapal_data2["hp"] = 8.0
	mw.call("_on_kapal_update", {"kapal": [kapal_data2, kapal_jauh_data]})
	await _tunggu(2)
	_semak(float(kapal_dekat.get("hp")) == 8.0, "kapal dekat terima HP snapshot baharu")
	var buf_kapal: Array = kapal_dekat.get("_buf_snapshot_kapal")
	_semak(buf_kapal.size() > 0 and (buf_kapal[buf_kapal.size() - 1] as Dictionary).get("pos") == Vector2(170.0, 100.0),
		"kapal dekat simpan sasaran posisi baharu (bug 21 kekal)")
	# Kapal jauh berubah dua kali: perubahan kedua ditangguh, kemudian sampai
	# bila pemain dekat.
	pemain.global_position = Vector2(5000.0, 100000.0)
	await _tunggu(1)
	var kapal_jauh2 := kapal_jauh_data.duplicate(true)
	kapal_jauh2["x"] = 99000.0
	kapal_jauh2["hp"] = 9.0
	mw.call("_on_kapal_update", {"kapal": [kapal_data2, kapal_jauh2]})
	var kapal_jauh3 := kapal_jauh_data.duplicate(true)
	kapal_jauh3["x"] = 98000.0
	kapal_jauh3["hp"] = 7.0
	mw.call("_on_kapal_update", {"kapal": [kapal_data2, kapal_jauh3]})
	kapal_jauh_data = kapal_jauh3
	await _tunggu(1)
	var kapal_far = mw.get("_kapal_server")["22"]
	_semak(float(kapal_far.get("hp")) == 9.0, "kapal jauh perubahan kedua ditangguh dahulu")
	pemain.global_position = Vector2(98000.0, 100000.0)
	await _tunggu(3)
	_semak(float(kapal_far.get("hp")) == 7.0, "kapal jauh dapat state terkini bila dekat")
	_semak((kapal_far.get("_buf_snapshot_kapal") as Array).size() > 0
		and (kapal_far.get("_buf_snapshot_kapal")[-1] as Dictionary).get("pos") == Vector2(98000.0, 100000.0),
		"kapal jauh dapat posisi terkini bila dekat")

	# 6) Sapuan pembersihan: objek hilang dari snapshot dibuang, tiada state tersangkut.
	mw.call("_on_musuh_update", {"musuh": [], "sarang": [], "serangan": {}})
	mw.call("_on_dunia_update", {"meteorit": [], "mayat": []})
	mw.call("_on_kapal_update", {"kapal": []})
	await _tunggu(8)
	_semak(mw.get("_musuh").is_empty(), "musuh tiada dalam snapshot dibuang")
	_semak(mw.get("_meteorit").is_empty(), "meteorit tiada dalam snapshot dibuang")
	_semak(mw.get("_kapal_server").is_empty(), "kapal tiada dalam snapshot dibuang")

	NetworkManager.aktif = false
	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)


func _langkah_kapal(mw: Node, _kapal: Node) -> void:
	# Kapal menggunakan proses sendiri; bantu kemas kini state MP yang ditangguh.
	mw.call("_kemas_kini_pos_cull")
	mw.call("_proses_kapal_tertunda")
