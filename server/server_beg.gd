extends "res://server/server_inventori.gd"

## Modul beg barang server (Part 14): beg authoritatif yang muncul bila
## pemain/perabot/kapal musnah. Struktur `simpanan` sama dengan kapal/storage:
## {id, nama, ikon_path, scene_path, kuantiti}. Semua beg despawn 10 minit
## selepas muncul; barang yang belum diambil hilang bersama beg.

const FAIL_BEG := "user://beg_server.json"
const LETAK_BEG := preload("res://scene/level_3/build_system/beg/LetakBeg.gd")
const JARAK_BEG := 120.0
const MASA_DESPAWN_BEG := 600.0
const JARAK_BEG_TICK := 0.0
## Jarak selamat beg daripada badan objek dan entiti lain (sama SP).
const JARAK_DROP_BEG_MIN := 14.0
const JARAK_DROP_BEG_PEMAIN := 18.0
const JARAK_DROP_BEG_MOB := 20.0
const JARAK_DROP_BEG_BEG := 18.0
const JARAK_DROP_BEG_KAPAL := 10.0
const JEJARI_KAPAL_BEG := 16.0

var _beg: Dictionary = {} # str(id) -> {id, x, y, baki, simpanan}
var _beg_id_seterusnya := 1
var _beg_kotor := false

func _beg_norm(d: Dictionary, id: int) -> Dictionary:
	var simpanan: Array = []
	var mentah = d.get("simpanan", [])
	if typeof(mentah) == TYPE_ARRAY:
		for e in mentah:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var id_item := str(e.get("id", ""))
			var banyak := int(e.get("kuantiti", 0))
			if id_item == "" or id_item == "<null>" or banyak <= 0:
				continue
			var ikon_path := _laluan_ikon_item(e)
			var nama_item := EquipAurora.nama_kanonik(id_item, str(e.get("nama", "Item")))
			var boleh_stack: bool = boleh_stack_item(id_item)
			var ulang: int = 1 if boleh_stack else banyak
			for _j in ulang:
				var jumlah: int = banyak if boleh_stack else 1
				var entri_beg := {
					"id": id_item,
					"nama": nama_item,
					"ikon_path": ikon_path,
					"scene_path": str(e.get("scene_path", "")),
					"kuantiti": jumlah,
				}
				DurabilityRef.siapkan(entri_beg, e)
				if StatusPemainRef.adalah_makanan_bertimer(id_item):
					StatusPemainRef.tambah_tamat(entri_beg, jumlah, e.get("masa_tamat", []))
				simpanan.append(entri_beg)
	DurabilityRef.pastikan_uid_senarai(simpanan)
	return {
		"id": id,
		"x": float(d.get("x", 0.0)),
		"y": float(d.get("y", 0.0)),
		"baki": clampf(float(d.get("baki", MASA_DESPAWN_BEG)), 0.0, MASA_DESPAWN_BEG),
		"id_lapisan": maxi(0, int(d.get("id_lapisan", 0))),
		"simpanan": simpanan,
	}

func _muat_beg() -> void:
	_beg.clear()
	_beg_id_seterusnya = 1
	if not FileAccess.file_exists(FAIL_BEG):
		return
	var f := FileAccess.open(FAIL_BEG, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return
	var senarai = data.get("beg", {})
	if typeof(senarai) == TYPE_DICTIONARY:
		for kunci in senarai.keys():
			var d = senarai[kunci]
			if typeof(d) != TYPE_DICTIONARY:
				continue
			var id := int(d.get("id", int(str(kunci))))
			if id <= 0:
				continue
			var beg := _beg_norm(d, id)
			if (beg["simpanan"] as Array).is_empty():
				continue
			_beg[str(id)] = beg
			_beg_id_seterusnya = maxi(_beg_id_seterusnya, id + 1)
	elif typeof(senarai) == TYPE_ARRAY:
		for d in senarai:
			if typeof(d) != TYPE_DICTIONARY:
				continue
			var id := int(d.get("id", 0))
			if id <= 0:
				id = _beg_id_seterusnya
			var beg := _beg_norm(d, id)
			if (beg["simpanan"] as Array).is_empty():
				continue
			_beg[str(id)] = beg
			_beg_id_seterusnya = maxi(_beg_id_seterusnya, id + 1)
	_beg_id_seterusnya = maxi(_beg_id_seterusnya, int(data.get("id_seterusnya", 1)))
	if not _beg.is_empty():
		print("[Server] %d beg dimuatkan" % _beg.size())

func _simpan_beg() -> void:
	_beg_kotor = false
	var senarai := {}
	for id in _beg.keys():
		var b: Dictionary = _beg[id]
		senarai[str(id)] = {
			"id": int(b.get("id", int(str(id)))),
			"x": float(b.get("x", 0.0)),
			"y": float(b.get("y", 0.0)),
			"baki": float(b.get("baki", 0.0)),
			"id_lapisan": maxi(0, int(b.get("id_lapisan", 0))),
			"simpanan": b.get("simpanan", []),
		}
	var f := FileAccess.open(FAIL_BEG, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"id_seterusnya": _beg_id_seterusnya, "beg": senarai}))
	f.close()

func _beg_data(b: Dictionary) -> Dictionary:
	return {
		"id": int(b.get("id", 0)),
		"x": float(b.get("x", 0.0)),
		"y": float(b.get("y", 0.0)),
		"baki": float(b.get("baki", 0.0)),
		"id_lapisan": maxi(0, int(b.get("id_lapisan", 0))),
		"simpanan": b.get("simpanan", []),
	}

func _semua_beg_data() -> Array:
	var senarai: Array = []
	for id in _beg.keys():
		senarai.append(_beg_data(_beg[id]))
	senarai.sort_custom(func(a, b): return int(a.get("id", 0)) < int(b.get("id", 0)))
	return senarai

func _hantar_beg_kepada(id: int) -> void:
	if not _klien.has(id):
		return
	_hantar(id, _snap_berikut({"type": "beg", "beg": _semua_beg_data()}))

func _hantar_beg() -> void:
	var data := _snap_berikut({"type": "beg", "beg": _semua_beg_data()})
	for cid in _klien.keys():
		if bool(_klien[cid].get("siap", false)):
			_hantar(int(cid), data)

## Cipta beg baharu di server. Pulangkan id beg (0 jika tiada barang).
func _beg_spawn(pos: Vector2, senarai: Array, baki: float = MASA_DESPAWN_BEG, id_lapisan: int = 0) -> int:
	var mentah: Dictionary = {"x": pos.x, "y": pos.y, "baki": baki,
		"id_lapisan": maxi(0, id_lapisan), "simpanan": senarai}
	var id := _beg_id_seterusnya
	var beg := _beg_norm(mentah, id)
	if (beg["simpanan"] as Array).is_empty():
		return 0
	_beg_id_seterusnya += 1
	_beg[str(id)] = beg
	_beg_kotor = true
	_simpan_beg()
	_hantar_beg()
	return id

## Part 13: cipta beg baharu atau gabungkan ke beg sedia ada berdekatan.
## Drop berulang di lokasi sama masuk beg yang sama, bukan spawn banyak beg.
func _beg_spawn_gabung(pos: Vector2, senarai: Array, radius: float = 64.0, id_lapisan: int = 0) -> int:
	var bersih: Array = _beg_norm({"x": pos.x, "y": pos.y, "id_lapisan": maxi(0, id_lapisan),
		"simpanan": senarai}, 0).get("simpanan", [])
	if bersih.is_empty():
		return 0
	var id_terdekat := ""
	var jarak_terdekat := radius
	for kid in _beg.keys():
		if not _beg.has(kid):
			continue
		var b: Dictionary = _beg[kid]
		var jarak := Vector2(float(b.get("x", 0.0)), float(b.get("y", 0.0))).distance_to(pos)
		if jarak <= jarak_terdekat:
			jarak_terdekat = jarak
			id_terdekat = str(kid)
	if id_terdekat != "" and _beg.has(id_terdekat):
		var beg: Dictionary = _beg[id_terdekat]
		if not beg.has("id_lapisan"):
			beg["id_lapisan"] = maxi(0, id_lapisan)
		var simpanan: Array = beg.get("simpanan", [])
		for e in bersih:
			if not boleh_stack_item(str(e.get("id", ""))):
				for i in maxi(1, int(e.get("kuantiti", 1))):
					var satu: Dictionary = e.duplicate(true)
					satu["kuantiti"] = 1
					simpanan.append(satu)
				continue
			var ketemu := false
			for lama in simpanan:
				if typeof(lama) == TYPE_DICTIONARY and str(lama.get("id", "")) == str(e.get("id", "")):
					var jum_e := int(e.get("kuantiti", 1))
					lama["kuantiti"] = int(lama.get("kuantiti", 0)) + jum_e
					StatusPemainRef.tambah_tamat(lama, jum_e, e.get("masa_tamat", []))
					ketemu = true
					break
			if not ketemu:
				simpanan.append(e)
		DurabilityRef.pastikan_uid_senarai(simpanan)
		beg["simpanan"] = simpanan
		_beg_kotor = true
		_simpan_beg()
		_hantar_beg()
		return int(id_terdekat)
	return _beg_spawn(pos, bersih, MASA_DESPAWN_BEG, id_lapisan)

## Posisi beg yang tidak bertindih dengan kapal, pemain, musuh, beg lain atau
## objek pejal (sama seperti BegBarang.pos_drop_selamat dalam singleplayer).
func _pos_drop_beg_selamat(pos_asal: Vector2, jejari_badan: float = 6.0,
		kecuali_rid: Array[RID] = [], cadangan: Vector2 = Vector2.INF) -> Vector2:
	var posisi_pemain: Array = []
	for cid in _klien.keys():
		posisi_pemain.append(_klien[cid].get("pos", Vector2.ZERO))
	var arah: Vector2 = LETAK_BEG.arah_utamaan(pos_asal, posisi_pemain)
	var ruang: PhysicsDirectSpaceState2D = null
	var q: PhysicsShapeQueryParameters2D = null
	if _dunia != null and is_instance_valid(_dunia) and _dunia is Node2D:
		var dunia := (_dunia as Node2D).get_world_2d()
		if dunia != null:
			ruang = dunia.direct_space_state
	if ruang != null:
		var bentuk := CircleShape2D.new()
		bentuk.radius = LETAK_BEG.JEJARI_BEG
		q = PhysicsShapeQueryParameters2D.new()
		q.shape = bentuk
		q.collision_mask = 1 | 2 | 8 | 16 | 128
		q.collide_with_bodies = true
		q.collide_with_areas = false
		q.exclude = kecuali_rid
	var titik_cadangan: Vector2 = pos_asal if cadangan == Vector2.INF else cadangan
	return LETAK_BEG.cari(pos_asal, jejari_badan, arah,
		func(calon: Vector2) -> bool:
			return _pos_beg_bebas_server(calon, ruang, q),
		titik_cadangan)

func _pos_beg_bebas_server(calon: Vector2,
		ruang: PhysicsDirectSpaceState2D, q: PhysicsShapeQueryParameters2D) -> bool:
	for cid in _klien.keys():
		var pos_p: Vector2 = _klien[cid].get("pos", Vector2.ZERO)
		if pos_p.distance_to(calon) < JARAK_DROP_BEG_PEMAIN:
			return false
	for kid_b in _beg.keys():
		var b: Dictionary = _beg[kid_b]
		if Vector2(float(b.get("x", 0.0)), float(b.get("y", 0.0))).distance_to(calon) < JARAK_DROP_BEG_BEG:
			return false
	if q != null and ruang != null:
		q.transform = Transform2D(0.0, calon)
		if not ruang.intersect_shape(q, 1).is_empty():
			return false
	if _dunia == null or not is_instance_valid(_dunia):
		return true
	var pokok := _dunia.get_tree()
	for s in pokok.get_nodes_in_group("Spaceship"):
		if s == null or not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		var r: float = JEJARI_KAPAL_BEG
		var bentuk := (s as Node).get_node_or_null("CollisionShape2D") as CollisionShape2D
		if bentuk != null and bentuk.shape is CircleShape2D:
			var rr: float = (bentuk.shape as CircleShape2D).radius
			if rr > 0.0:
				r = rr
		if (s as Node2D).global_position.distance_to(calon) < r + JARAK_DROP_BEG_KAPAL:
			return false
	for g in ["enemy", "enemy_mp", "Raider", "Lebah"]:
		for m in pokok.get_nodes_in_group(g):
			if m == null or not is_instance_valid(m) or not (m is Node2D) or m.is_queued_for_deletion():
				continue
			if (m as Node2D).global_position.distance_to(calon) < JARAK_DROP_BEG_MOB:
				return false
	return true

## Buang semua barang daripada inventori pemain ke beg di posisinya (mati).
func _beg_drop_inventori_pemain(id: int, email: String, id_lapisan: int = -1) -> int:
	var senarai: Array = _konteks_inventori_email(email)
	if senarai.is_empty():
		return 0
	var pos := Vector2.ZERO
	if _klien.has(id):
		pos = _klien[id].get("pos", Vector2.ZERO)
	var lap: int = id_lapisan
	if lap < 0 and _klien.has(id):
		lap = int(_klien[id].get("id_lapisan_kawasan", 0))
	# Beg pemain mati mesti di coordinate tepat lokasi mati; lapisan ikut
	# lapisan pemain semasa mati supaya beg atas bumbung nampak di atasnya.
	var id_beg := _beg_spawn(pos, senarai, MASA_DESPAWN_BEG, maxi(0, lap))
	_inventori_klien[email] = []
	_inventori_kotor = true
	_simpan_inventori()
	_hantar_inventori(id)
	return id_beg

func _beg_ambil(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "" or not _klien.has(id):
		return
	var id_beg := str(int(data.get("beg", data.get("id_beg", 0))))
	if not _beg.has(id_beg):
		_hantar_beg_kepada(id)
		return
	# Pemain dalam kapal tidak boleh mengambil barang beg.
	if bool(_klien[id].get("dalam_kapal", false)):
		_hantar_beg_kepada(id)
		return
	var beg: Dictionary = _beg[id_beg]
	var pos_beg := Vector2(float(beg.get("x", 0.0)), float(beg.get("y", 0.0)))
	var pos_pemain: Vector2 = _klien[id].get("pos", Vector2.ZERO)
	if pos_pemain.distance_to(pos_beg) > JARAK_BEG:
		_hantar_beg_kepada(id)
		return
	var id_item := str(data.get("id", ""))
	var jumlah := int(data.get("jumlah", 1))
	if id_item == "" or id_item == "<null>" or jumlah <= 0:
		_hantar_beg_kepada(id)
		return
	# Had berat pemain: 100. Ambil hanya kuantiti yang muat dalam baki.
	var berat_p: float = StatusPemainRef.berat_senarai(
		_konteks_inventori_email(email))
	jumlah = StatusPemainRef.kuantiti_ikut_baki_berat(
		berat_p, StatusPemainRef.HAD_BERAT_PEMAIN, id_item, jumlah)
	if jumlah <= 0:
		_hantar_beg_kepada(id)
		return
	var dura_req := int(data.get("durability", -1))
	var uid_req := str(data.get("uid", ""))
	var senarai: Array = beg.get("simpanan", [])
	DurabilityRef.pastikan_uid_senarai(senarai)
	var idx_ambil: int = -1
	if uid_req != "":
		idx_ambil = DurabilityRef.cari_indeks_uid(senarai, uid_req)
		if idx_ambil >= 0 and str((senarai as Array)[idx_ambil].get("id", "")) != id_item:
			idx_ambil = -1
	else:
		idx_ambil = _cari_indeks_entri_ikut_id(senarai, id_item, int(data.get("indeks", -1)))
		if idx_ambil >= 0 and DurabilityRef.ada(id_item) and dura_req >= 0 \
				and DurabilityRef.nilai(senarai[idx_ambil]) != dura_req:
			idx_ambil = -1
		if idx_ambil < 0:
			for i in senarai.size():
				var e_cari = senarai[i]
				if typeof(e_cari) != TYPE_DICTIONARY or str(e_cari.get("id", "")) != id_item:
					continue
				if DurabilityRef.ada(id_item) and dura_req >= 0 \
						and DurabilityRef.nilai(e_cari) != dura_req:
					continue
				idx_ambil = i
				break
	if idx_ambil < 0:
		_hantar_beg_kepada(id)
		return
	var e_idx: Dictionary = senarai[idx_ambil]
	var ada_idx := int(e_idx.get("kuantiti", 0))
	if ada_idx < jumlah:
		_hantar_beg_kepada(id)
		return
	var salinan := DurabilityRef.salin_dura(e_idx, {
		"id": id_item,
		"nama": str(e_idx.get("nama", "Item")),
		"ikon_path": _laluan_ikon_item(e_idx),
		"scene_path": str(e_idx.get("scene_path", "")),
		"masa_tamat": StatusPemainRef.salin_tamat(e_idx, jumlah),
	})
	if InventoriSusunRef.tolak_entri_kuantiti(senarai, idx_ambil, jumlah) < jumlah:
		_hantar_beg_kepada(id)
		return
	beg["simpanan"] = senarai
	_beg[str(id_beg)] = beg
	_beg_kotor = true
	_inventori_tambah(email, salinan, jumlah)
	_simpan_beg()
	_hantar_beg()
	_hantar_inventori(id)

## Pindah barang dari inventori pemain ke beg (Up pada BAG INVENTORY).
## Server authoritatif: tolak unit dari inventori, gabung ke simpanan beg.
func _beg_simpan(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "" or not _klien.has(id):
		return
	var id_beg := str(int(data.get("beg", data.get("id_beg", 0))))
	if not _beg.has(id_beg):
		_hantar_beg_kepada(id)
		return
	if bool(_klien[id].get("dalam_kapal", false)):
		_hantar_beg_kepada(id)
		return
	var beg: Dictionary = _beg[id_beg]
	var pos_beg := Vector2(float(beg.get("x", 0.0)), float(beg.get("y", 0.0)))
	var pos_pemain: Vector2 = _klien[id].get("pos", Vector2.ZERO)
	if pos_pemain.distance_to(pos_beg) > JARAK_BEG:
		_hantar_beg_kepada(id)
		return
	var id_item := str(data.get("id", ""))
	var jumlah := int(data.get("jumlah", 1))
	if id_item == "" or id_item == "<null>" or jumlah <= 0:
		_hantar_beg_kepada(id)
		return
	var dura_req := int(data.get("durability", -1))
	var uid_req := str(data.get("uid", ""))
	var senarai: Array = _konteks_inventori_email(email)
	DurabilityRef.pastikan_uid_senarai(senarai)
	var idx_simpan: int = -1
	if uid_req != "":
		idx_simpan = DurabilityRef.cari_indeks_uid(senarai, uid_req)
		if idx_simpan >= 0 and str((senarai as Array)[idx_simpan].get("id", "")) != id_item:
			idx_simpan = -1
		if idx_simpan < 0:
			_hantar_beg_kepada(id)
			return
	else:
		idx_simpan = _cari_indeks_entri_ikut_id(senarai, id_item, int(data.get("indeks", -1)))
		if idx_simpan >= 0 and DurabilityRef.ada(id_item) and dura_req >= 0 \
				and DurabilityRef.nilai(senarai[idx_simpan]) != dura_req:
			idx_simpan = -1
		if idx_simpan < 0 and DurabilityRef.ada(id_item) and dura_req >= 0:
			for i in senarai.size():
				var e_cari = senarai[i]
				if typeof(e_cari) == TYPE_DICTIONARY and str(e_cari.get("id", "")) == id_item \
						and DurabilityRef.nilai(e_cari) == dura_req:
					idx_simpan = i
					break
	if idx_simpan >= 0:
		if int(senarai[idx_simpan].get("kuantiti", 0)) < jumlah:
			_hantar_beg_kepada(id)
			return
	elif _inventori_bilangan(email, id_item) < jumlah:
		_hantar_beg_kepada(id)
		return
	var diambil: Array = []
	var baki: int = jumlah
	if idx_simpan >= 0:
		var e_idx: Dictionary = senarai[idx_simpan]
		var ada_idx := int(e_idx.get("kuantiti", 0))
		diambil.append(DurabilityRef.salin_dura(e_idx, {
			"id": id_item,
			"nama": str(e_idx.get("nama", "Item")),
			"ikon_path": _laluan_ikon_item(e_idx),
			"scene_path": str(e_idx.get("scene_path", "")),
			"masa_tamat": StatusPemainRef.salin_tamat(e_idx, jumlah),
			"jumlah": jumlah,
		}))
		e_idx["kuantiti"] = ada_idx - jumlah
		StatusPemainRef.potong_tamat(e_idx, jumlah)
		if int(e_idx["kuantiti"]) <= 0:
			senarai.remove_at(idx_simpan)
		baki = 0
	else:
		for i in range(senarai.size() - 1, -1, -1):
			if baki <= 0:
				break
			var e = senarai[i]
			if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != id_item:
				continue
			if DurabilityRef.ada(id_item) and dura_req >= 0 \
					and DurabilityRef.nilai(e) != dura_req:
				continue
			var ada := int(e.get("kuantiti", 0))
			if ada <= 0:
				continue
			var ambil: int = mini(ada, baki)
			diambil.append(DurabilityRef.salin_dura(e, {
				"id": id_item,
				"nama": str(e.get("nama", "Item")),
				"ikon_path": _laluan_ikon_item(e),
				"scene_path": str(e.get("scene_path", "")),
				"masa_tamat": StatusPemainRef.salin_tamat(e, ambil),
			}))
			diambil[diambil.size() - 1]["jumlah"] = ambil
			e["kuantiti"] = ada - ambil
			StatusPemainRef.potong_tamat(e, ambil)
			if int(e["kuantiti"]) <= 0:
				senarai.remove_at(i)
			baki -= ambil
	if baki > 0:
		_hantar_beg_kepada(id)
		return
	_inventori_klien[email] = senarai
	_inventori_kotor = true
	_simpan_inventori()
	var simpanan: Array = beg.get("simpanan", [])
	var boleh_stack: bool = boleh_stack_item(id_item)
	for unit in diambil:
		var jum := int(unit.get("jumlah", 1))
		var salinan := DurabilityRef.salin_dura(unit, {
			"id": id_item,
			"nama": str(unit.get("nama", "Item")),
			"ikon_path": str(unit.get("ikon_path", "")),
			"scene_path": str(unit.get("scene_path", "")),
			"kuantiti": jum,
		})
		if StatusPemainRef.adalah_makanan_bertimer(id_item):
			StatusPemainRef.tambah_tamat(salinan, jum, unit.get("masa_tamat", []))
		if boleh_stack:
			var ketemu := false
			for lama in simpanan:
				if typeof(lama) == TYPE_DICTIONARY and str(lama.get("id", "")) == id_item:
					lama["kuantiti"] = int(lama.get("kuantiti", 0)) + jum
					StatusPemainRef.tambah_tamat(lama, jum, unit.get("masa_tamat", []))
					ketemu = true
					break
			if not ketemu:
				simpanan.append(salinan)
		else:
			for _j in jum:
				var satu: Dictionary = salinan.duplicate(true)
				satu["kuantiti"] = 1
				simpanan.append(satu)
	DurabilityRef.pastikan_uid_senarai(simpanan)
	beg["simpanan"] = simpanan
	_beg[id_beg] = beg
	_beg_kotor = true
	_simpan_beg()
	_hantar_beg()
	_hantar_inventori(id)

func _tick_beg(delta: float) -> void:
	if _beg.is_empty():
		return
	var berubah := false
	# Salin kunci kerana beg boleh dibuang semasa iterasi.
	for kunci in _beg.keys():
		if not _beg.has(kunci):
			continue
		var beg: Dictionary = _beg[kunci]
		beg["baki"] = maxf(0.0, float(beg.get("baki", 0.0)) - delta)
		_beg[kunci] = beg
		if float(beg["baki"]) <= 0.0:
			# Barang yang belum diambil hilang selamanya bersama beg.
			_beg.erase(kunci)
			berubah = true
	if berubah:
		_beg_kotor = true
		_simpan_beg()
		_hantar_beg()

## Split separuh stack item dalam beg. Server semak jarak dan beg wujud.
func _beg_belah(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "" or not _klien.has(id):
		return
	var id_beg := str(int(data.get("beg", data.get("id_beg", 0))))
	if not _beg.has(id_beg):
		_hantar_beg_kepada(id)
		return
	if bool(_klien[id].get("dalam_kapal", false)):
		_hantar_beg_kepada(id)
		return
	var beg: Dictionary = _beg[id_beg]
	var pos_beg := Vector2(float(beg.get("x", 0.0)), float(beg.get("y", 0.0)))
	var pos_pemain: Vector2 = _klien[id].get("pos", Vector2.ZERO)
	if pos_pemain.distance_to(pos_beg) > JARAK_BEG:
		_hantar_beg_kepada(id)
		return
	var id_item := str(data.get("id", ""))
	var indeks := int(data.get("indeks", -1))
	var jumlah := int(data.get("jumlah", -1))
	var senarai: Array = beg.get("simpanan", [])
	var idx: int = _cari_indeks_entri_belah(senarai, id_item, indeks, jumlah)
	if idx >= 0 and InventoriSusunRef.boleh_belah(senarai[idx]):
		var hasil: Dictionary = InventoriSusunRef.belah_entri(senarai, idx)
		if not hasil.is_empty():
			beg["simpanan"] = senarai
			_beg[id_beg] = beg
			_beg_kotor = true
			_simpan_beg()
	_hantar_beg()

## Bug 002-1: pemain menutup inventori beg. Server authoritatif: beg yang
## kosong terus dibuang; beg berisi kekal sehingga timer 600 s tamat.
func _beg_tutup(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "" or not _klien.has(id):
		return
	var id_beg := str(int(data.get("beg", data.get("id_beg", 0))))
	if not _beg.has(id_beg):
		_hantar_beg_kepada(id)
		return
	var beg: Dictionary = _beg[id_beg]
	var pos_beg := Vector2(float(beg.get("x", 0.0)), float(beg.get("y", 0.0)))
	var pos_pemain: Vector2 = _klien[id].get("pos", Vector2.ZERO)
	if pos_pemain.distance_to(pos_beg) > JARAK_BEG:
		_hantar_beg_kepada(id)
		return
	if not (beg.get("simpanan", []) as Array).is_empty():
		_hantar_beg_kepada(id)
		return
	_beg.erase(id_beg)
	_beg_kotor = true
	_simpan_beg()
	_hantar_beg()
