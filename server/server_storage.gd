extends "res://server/server_turret.gd"

## Modul storage dikongsi server: simpan/muat, plan, bina, baiki, hancur, roboh dan aksi.

const FAIL_STORAGE := "user://storage_state.json"
const FAIL_STORAGE_PLAN := "user://storage_plan_state.json"
var _storage: Array = []
var _plan_storage: Array = [] # Array of {x, y}

# ==========================================================
# STORAGE DIKONGSI (server-authoritative)
# ==========================================================
# Peraturan sama seperti single player (storage_actual.gd): kandungan dikumpul
# ikut id barang, tiada had jenis, kuantiti integer positif, buang item apabila
# habis. Klien hanya hantar tindakan; server yang sahkan beg dan peti.
func _storage_bersih_simpanan(mentah) -> Array:
	var hasil: Array = []
	if typeof(mentah) != TYPE_ARRAY:
		return hasil
	for e in mentah:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var id := str(e.get("id", ""))
		var k := int(e.get("kuantiti", 0))
		if id == "" or id == "<null>" or k <= 0:
			continue
		if not boleh_stack_item(id):
			for i in k:
				var satu_st := {
					"id": id,
					"nama": str(e.get("nama", "Item")),
					"ikon_path": _laluan_ikon_item(e),
					"scene_path": str(e.get("scene_path", "")),
					"kuantiti": 1,
				}
				hasil.append(satu_st)
			continue
		# Kekalkan setiap entri stack berasingan supaya hasil Split Half tidak
		# digabung semula semasa simpan/hantar state.
		var entri_st := {
			"id": id,
			"nama": str(e.get("nama", "Item")),
			"ikon_path": _laluan_ikon_item(e),
			"scene_path": str(e.get("scene_path", "")),
			"kuantiti": k,
		}
		if StatusPemainRef.adalah_makanan_bertimer(id):
			StatusPemainRef.muat_tamat_berhenti(entri_st, e)
		hasil.append(entri_st)
	return hasil

func _storage_cari(pos: Vector2) -> Dictionary:
	for s in _storage:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		if Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to(pos) <= 8.0:
			return s
	return {}

func _storage_nod(pos: Vector2) -> Node2D:
	if _dunia == null or not is_instance_valid(_dunia):
		return null
	for n in _dunia.get_tree().get_nodes_in_group("Storage"):
		if not is_instance_valid(n) or not (n is Node2D) or n.is_queued_for_deletion():
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if (n as Node2D).global_position.distance_to(pos) <= 8.0:
			return n as Node2D
	return null

func _muat_storage_plan() -> void:
	_plan_storage.clear()
	if not FileAccess.file_exists(FAIL_STORAGE_PLAN):
		return
	var f := FileAccess.open(FAIL_STORAGE_PLAN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		_plan_storage.append({"x": float(e.get("x", 0.0)), "y": float(e.get("y", 0.0))})

func _simpan_storage_plan() -> void:
	var f := FileAccess.open(FAIL_STORAGE_PLAN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_plan_storage))
	f.close()

func _muat_storage() -> void:
	_storage.clear()
	if not FileAccess.file_exists(FAIL_STORAGE):
		return
	var f := FileAccess.open(FAIL_STORAGE, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var scene := load("res://scene/level_3/build_system/storage/Storage_Actual.tscn") as PackedScene
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		var hp_val := int(e.get("hp", RepairStrukturRef.HP_LALAI))
		var simpanan: Array = _storage_bersih_simpanan(e.get("simpanan", []))
		_storage.append({"x": pos.x, "y": pos.y, "hp": hp_val, "simpanan": simpanan})
		if scene == null or induk == null:
			continue
		var peti := scene.instantiate() as Node2D
		induk.add_child(peti)
		peti.global_position = pos
		peti.set_meta("server_spawned", true)
		peti.set_meta(RepairStrukturRef.KUNCI_HP, hp_val)
		var hpmax := RepairStrukturRef.hp_maks(peti)
		if hpmax < 1:
			hpmax = RepairStrukturRef.HP_LALAI
		if hp_val > hpmax:
			hpmax = hp_val
		peti.set_meta(RepairStrukturRef.KUNCI_MAKS, hpmax)
	print("[Server] %d storage dimuatkan" % _storage.size())

func _simpan_storage() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var senarai: Array = []
	for s in _storage:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		var bersih: Array = _storage_bersih_simpanan(s.get("simpanan", []))
		s["simpanan"] = bersih
		senarai.append({
			"x": float(s.get("x", 0.0)),
			"y": float(s.get("y", 0.0)),
			"hp": int(s.get("hp", RepairStrukturRef.HP_LALAI)),
			"simpanan": bersih.duplicate(true),
		})
	var f := FileAccess.open(FAIL_STORAGE, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(senarai))
	f.close()

func _storage_data(state: Dictionary) -> Dictionary:
	return {
		"type": "kesan",
		"kesan": "storage_state",
		"x": float(state.get("x", 0.0)),
		"y": float(state.get("y", 0.0)),
		"simpanan": _storage_bersih_simpanan(state.get("simpanan", [])),
	}

func _hantar_storage_state(pos: Vector2) -> void:
	var state := _storage_cari(pos)
	if state.is_empty():
		return
	var data := _storage_data(state)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), data)

func _storage_plan(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for p in _plan_storage:
		if typeof(p) == TYPE_DICTIONARY and Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			return
	_plan_storage.append({"x": pos.x, "y": pos.y})
	_simpan_storage_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "storage_plan", "x": pos.x, "y": pos.y})
	siar_bunyi("rancang_ok", pos, -7.0, 1.0, true, id)

func _storage_plan_hapus(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var i := 0
	while i < _plan_storage.size():
		if Vector2(float(_plan_storage[i]["x"]), float(_plan_storage[i]["y"])).distance_to(pos) <= 8.0:
			_plan_storage.remove_at(i)
		else:
			i += 1
	_simpan_storage_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "storage_plan_hapus", "x": pos.x, "y": pos.y})

func _storage_bina(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		_hantar(id, {"type": "ralat", "mesej": "email kosong"})
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	if _dunia == null or not is_instance_valid(_dunia):
		_hantar(id, {"type": "ralat", "mesej": "dunia tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(pos) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var ada_plan := false
	for p in _plan_storage:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			ada_plan = true
			break
	if not ada_plan:
		_hantar(id, {"type": "ralat", "mesej": "plan tiada"})
		return
	for s in _storage:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			_hantar(id, {"type": "ralat", "mesej": "tempat diduduki"})
			return
	var kos: Array = StorageActualRef.kos_bina_data()
	for d in kos:
		if _inventori_bilangan(email, str(d["id"])) < int(d["jumlah"]):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup: " + str(d["id"])})
			return
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d["id"]), int(d["jumlah"])):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik["jumlah"]))
			_hantar_inventori(id)
			return
	var scene := load("res://scene/level_3/build_system/storage/Storage_Actual.tscn") as PackedScene
	if scene == null:
		for d in kos:
			_inventori_tambah(email, d, int(d["jumlah"]))
		_hantar_inventori(id)
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var peti := scene.instantiate() as Node2D
	induk.add_child(peti)
	peti.global_position = pos
	peti.set_meta("server_spawned", true)
	var hp_maks := RepairStrukturRef.hp_maks(peti)
	peti.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	peti.set_meta(RepairStrukturRef.KUNCI_MAKS, hp_maks)
	var i := 0
	while i < _plan_storage.size():
		if Vector2(float(_plan_storage[i]["x"]), float(_plan_storage[i]["y"])).distance_to(pos) <= 8.0:
			_plan_storage.remove_at(i)
		else:
			i += 1
	_simpan_storage_plan()
	_storage.append({"x": pos.x, "y": pos.y, "hp": hp_maks, "simpanan": []})
	_simpan_storage()
	_hantar_inventori(id)
	for kid in _klien.keys():
		var cid := int(kid)
		if _klien[cid].get("siap", false):
			_hantar(cid, {"type": "kesan", "kesan": "storage_bina", "x": pos.x, "y": pos.y, "hp": hp_maks, "simpanan": []})
			_hantar(cid, {"type": "kesan", "kesan": "storage_plan_hapus", "x": pos.x, "y": pos.y})
	print("[Server] Storage dibina di ", pos)

func _storage_repair(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var peti := _storage_nod(pos)
	if peti == null:
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(peti.global_position) > 200.0:
			return
	if not RepairStrukturRef.rosak(peti):
		return
	var kos: Array = RepairStrukturRef.kos_repair(peti)
	for d in kos:
		if _inventori_bilangan(email, str(d.get("id", ""))) < int(d.get("diperlukan", 0)):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup"})
			return
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d.get("id", "")), int(d.get("diperlukan", 0))):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik.get("diperlukan", 0)))
			_hantar_inventori(id)
			return
	var hp_maks := RepairStrukturRef.hp_maks(peti)
	peti.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	for s in _storage:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			s["hp"] = hp_maks
	_simpan_storage()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "storage_hp", "x": pos.x, "y": pos.y, "hp": hp_maks})

func _storage_set_hp(pos: Vector2, hp: int) -> void:
	for s in _storage:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			s["hp"] = hp
	var peti := _storage_nod(pos)
	if peti != null:
		peti.set_meta(RepairStrukturRef.KUNCI_HP, hp)
	_simpan_storage()
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "storage_hp", "x": pos.x, "y": pos.y, "hp": hp})

func _storage_hapus_state(pos: Vector2) -> void:
	var i := 0
	while i < _storage.size():
		if Vector2(float(_storage[i]["x"]), float(_storage[i]["y"])).distance_to(pos) <= 8.0:
			_storage.remove_at(i)
		else:
			i += 1
	_simpan_storage()

func _storage_hancur_server(pos: Vector2) -> void:
	var peti := _storage_nod(pos)
	var state := _storage_cari(pos)
	var pos_beg := pos
	if peti != null and is_instance_valid(peti) and peti is Node2D:
		pos_beg = (peti as Node2D).global_position
	if not state.is_empty() and typeof(state.get("simpanan", null)) == TYPE_ARRAY:
		_beg_spawn(pos_beg, state.get("simpanan", []))
	if peti != null and not peti.is_queued_for_deletion():
		peti.queue_free()
	_storage_hapus_state(pos)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "storage_hapus", "x": pos.x, "y": pos.y, "rosak": true})
	print("[Server] Storage musnah di ", pos)

func _storage_demolish(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var peti := _storage_nod(pos)
	if peti == null:
		_hantar(id, {"type": "ralat", "mesej": "nod tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(peti.global_position) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var damaged := RepairStrukturRef.rosak(peti)
	if not damaged:
		var kos: Array = StorageActualRef.kos_bina_data()
		for bahan in kos:
			_inventori_tambah(email, {
				"id": str(bahan.get("id", "")),
				"nama": str(bahan.get("nama", "")),
				"ikon_path": str(bahan.get("ikon_path", "")),
				"scene_path": str(bahan.get("scene_path", "")),
			}, int(bahan.get("jumlah", 0)))
	var spos := peti.global_position
	var state := _storage_cari(spos)
	if not state.is_empty() and typeof(state.get("simpanan", null)) == TYPE_ARRAY:
		_beg_spawn(spos, state.get("simpanan", []))
	if not peti.is_queued_for_deletion():
		peti.queue_free()
	_storage_hapus_state(spos)
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "storage_hapus", "x": spos.x, "y": spos.y, "rosak": damaged})

func _storage_aksi(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var state := _storage_cari(pos)
	if state.is_empty():
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(Vector2(float(state["x"]), float(state["y"]))) > 200.0:
			_hantar(id, _storage_data(state))
			_hantar_inventori(id)
			return
	var aksi := str(data.get("aksi", ""))
	var id_item := str(data.get("id", ""))
	var jumlah_raw := int(data.get("jumlah", 1))
	if id_item == "" or id_item == "<null>" or jumlah_raw == 0 or jumlah_raw < -1:
		_hantar(id, _storage_data(state))
		_hantar_inventori(id)
		return
	var ambil_semua := jumlah_raw == -1
	if aksi == "belah":
		var sumber_belah := str(data.get("sumber", "simpanan"))
		var indeks_belah := int(data.get("indeks", -1))
		var jumlah_belah := int(data.get("jumlah", -1))
		if sumber_belah == "pemain":
			var senarai_p: Array = _konteks_inventori_email(email)
			var idx_p: int = _cari_indeks_entri_belah(senarai_p, id_item, indeks_belah, jumlah_belah)
			if idx_p >= 0 and InventoriSusunRef.boleh_belah(senarai_p[idx_p]):
				var hasil_p: Dictionary = InventoriSusunRef.belah_entri(senarai_p, idx_p)
				if not hasil_p.is_empty():
					_inventori_klien[email] = senarai_p
					_inventori_kotor = true
					_simpan_inventori()
			_hantar_storage_state(pos)
			_hantar_inventori(id)
			return
		var simpanan_b: Array = _storage_bersih_simpanan(state.get("simpanan", []))
		var idx_b: int = _cari_indeks_entri_belah(simpanan_b, id_item, indeks_belah, jumlah_belah)
		if idx_b >= 0 and InventoriSusunRef.boleh_belah(simpanan_b[idx_b]):
			var hasil_b: Dictionary = InventoriSusunRef.belah_entri(simpanan_b, idx_b)
			if not hasil_b.is_empty():
				state["simpanan"] = simpanan_b
				_simpan_storage()
		_hantar_storage_state(pos)
		_hantar_inventori(id)
		return
	if aksi == "simpan":
		var senarai: Array = _konteks_inventori_email(email)
		var indeks := -1
		for i in senarai.size():
			if typeof(senarai[i]) == TYPE_DICTIONARY and str(senarai[i].get("id", "")) == id_item:
				indeks = i
				break
		if indeks < 0:
			_hantar(id, _storage_data(state))
			_hantar_inventori(id)
			return
		var sumber: Dictionary = senarai[indeks]
		var ada := int(sumber.get("kuantiti", 0))
		var ada_total := _inventori_bilangan(email, id_item)
		var pindah := ada_total if ambil_semua else jumlah_raw
		if pindah <= 0 or pindah > ada_total or ada <= 0:
			_hantar(id, _storage_data(state))
			_hantar_inventori(id)
			return
		var masa_simpan_st: Array = StatusPemainRef.salin_tamat(sumber, pindah)
		if not _tolak_bahan_inventori(email, id_item, pindah):
			_hantar(id, _storage_data(state))
			_hantar_inventori(id)
			return
		var simpanan: Array = _storage_bersih_simpanan(state.get("simpanan", []))
		if not boleh_stack_item(id_item):
			for i in pindah:
				simpanan.append({
					"id": id_item,
					"nama": str(sumber.get("nama", "Item")),
					"ikon_path": _laluan_ikon_item(sumber),
					"scene_path": str(sumber.get("scene_path", "")),
					"kuantiti": 1,
				})
		else:
			var ketemu := false
			for e in simpanan:
				if str(e.get("id", "")) == id_item:
					e["kuantiti"] = int(e.get("kuantiti", 0)) + pindah
					StatusPemainRef.tambah_tamat(e, pindah, masa_simpan_st, -1.0, true)
					ketemu = true
					break
			if not ketemu:
				var entri_st_simpan := {
					"id": id_item,
					"nama": str(sumber.get("nama", "Item")),
					"ikon_path": _laluan_ikon_item(sumber),
					"scene_path": str(sumber.get("scene_path", "")),
					"kuantiti": pindah,
				}
				if StatusPemainRef.adalah_makanan_bertimer(id_item):
					StatusPemainRef.tambah_tamat(entri_st_simpan, pindah, masa_simpan_st, -1.0, true)
				simpanan.append(entri_st_simpan)
		state["simpanan"] = simpanan
		_simpan_storage()
		_hantar_storage_state(pos)
		_hantar_inventori(id)
		return
	if aksi == "ambil":
		var simpanan2: Array = _storage_bersih_simpanan(state.get("simpanan", []))
		var indeks2 := -1
		for i in simpanan2.size():
			if str(simpanan2[i].get("id", "")) == id_item:
				indeks2 = i
				break
		if indeks2 < 0:
			_hantar(id, _storage_data(state))
			_hantar_inventori(id)
			return
		var entri: Dictionary = simpanan2[indeks2]
		var ada_total2 := 0
		for e2 in simpanan2:
			if str(e2.get("id", "")) == id_item:
				ada_total2 += int(e2.get("kuantiti", 0))
		var pindah2 := ada_total2 if ambil_semua else jumlah_raw
		if pindah2 <= 0 or pindah2 > ada_total2:
			_hantar(id, _storage_data(state))
			_hantar_inventori(id)
			return
		# Had berat pemain: 100. Ambil hanya kuantiti yang muat dalam baki.
		var berat_p: float = StatusPemainRef.berat_senarai(
			_konteks_inventori_email(email))
		pindah2 = StatusPemainRef.kuantiti_ikut_baki_berat(
			berat_p, StatusPemainRef.HAD_BERAT_PEMAIN, id_item, pindah2)
		if pindah2 <= 0:
			_hantar(id, _storage_data(state))
			_hantar_inventori(id)
			return
		var masa_ambil_st: Array = StatusPemainRef.salin_tamat(entri, pindah2)
		var baki2 := pindah2
		for i in range(simpanan2.size() - 1, -1, -1):
			if baki2 <= 0:
				break
			var e2: Dictionary = simpanan2[i]
			if str(e2.get("id", "")) != id_item:
				continue
			var ada2 := int(e2.get("kuantiti", 0))
			var ambil2 := mini(ada2, baki2)
			e2["kuantiti"] = ada2 - ambil2
			StatusPemainRef.potong_tamat(e2, ambil2)
			baki2 -= ambil2
			if int(e2.get("kuantiti", 0)) <= 0:
				simpanan2.remove_at(i)
		state["simpanan"] = simpanan2
		_inventori_tambah(email, {
			"id": id_item,
			"nama": str(entri.get("nama", "Item")),
			"ikon_path": _laluan_ikon_item(entri),
			"scene_path": str(entri.get("scene_path", "")),
			"masa_tamat": masa_ambil_st,
		}, pindah2)
		_simpan_storage()
		_hantar_storage_state(pos)
		_hantar_inventori(id)
		return
	_hantar(id, _storage_data(state))
	_hantar_inventori(id)
