extends "res://server/server_turret.gd"

## Modul storage dikongsi server: simpan/muat, plan, bina, baiki, hancur, roboh dan aksi.

const ResearchStorageRef := preload("res://scene/level_3/build_system/research_table/ResearchStorage.gd")
const FAIL_STORAGE := "user://storage_state.json"
const FAIL_STORAGE_PLAN := "user://storage_plan_state.json"
var _storage: Array = []
var _plan_storage: Array = [] # Array of {x, y}
var _research_storage_unlock_aktif: bool = false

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
		if ItemDibuangRef.dibuang(id):
			continue
		var k := int(e.get("kuantiti", 0))
		if id == "" or id == "<null>" or k <= 0:
			continue
		var nama_item := EquipAurora.nama_kanonik(id, str(e.get("nama", "Item")))
		if not boleh_stack_item(id) or DurabilityRef.ada(id):
			var ulang_st: int = k if not boleh_stack_item(id) else k
			for i in ulang_st:
				var satu_st := {
					"id": id,
					"nama": nama_item,
					"ikon_path": _laluan_ikon_item(e),
					"scene_path": str(e.get("scene_path", "")),
					"kuantiti": 1,
				}
				DurabilityRef.siapkan(satu_st, e)
				if DurabilityRef.ada(id):
					if i == 0 and DurabilityRef.uid(satu_st) != "":
						pass
					elif i == 0:
						DurabilityRef.pastikan_uid(satu_st)
					else:
						satu_st["uid"] = DurabilityRef.uid_baru()
				hasil.append(satu_st)
			continue
		# Kekalkan setiap entri stack berasingan supaya hasil Split Half tidak
		# digabung semula semasa simpan/hantar state.
		var entri_st := {
			"id": id,
			"nama": nama_item,
			"ikon_path": _laluan_ikon_item(e),
			"scene_path": str(e.get("scene_path", "")),
			"kuantiti": k,
		}
		DurabilityRef.siapkan(entri_st, e)
		if StatusPemainRef.adalah_makanan_bertimer(id):
			StatusPemainRef.muat_tamat_berhenti(entri_st, e)
		hasil.append(entri_st)
	DurabilityRef.pastikan_uid_senarai(hasil)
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
		var rot_val := int(e.get("rot", 0))
		_storage.append({"x": pos.x, "y": pos.y, "hp": hp_val, "simpanan": simpanan, "rot": rot_val})
		if scene == null or induk == null:
			continue
		var peti := scene.instantiate() as Node2D
		induk.add_child(peti)
		peti.global_position = pos
		peti.rotation = deg_to_rad(float(rot_val))
		JADUAL.sedia_actual(peti)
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

## Gabung stack ke slot sasaran yang id sama (server-authoritative).
## data: {id, sumber, sumber_indeks, sasaran, sasaran_indeks, kapal?, x, y?}
## Token: "pemain", "kapal", "beg", "storan". Had berat destinasi sama
## seperti SP; lebihan kekal di slot sumber. Timer ikut logik gabung SP.
func _inventori_gabung(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "" or not _klien.has(id):
		return
	var id_item := str(data.get("id", ""))
	var sumber := str(data.get("sumber", ""))
	var sasaran := str(data.get("sasaran", ""))
	var kid := int(data.get("kapal", data.get("kapal_id", data.get("beg", 0))))
	var id_beg := str(kid)
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var sah_s: bool = sumber in ["pemain", "kapal", "beg", "storan"]
	var sah_t: bool = sasaran in ["pemain", "kapal", "beg", "storan"]
	var tolak := func():
		_hantar_inventori(id)
		if sumber == "kapal" or sasaran == "kapal":
			if _kapal.has(kid):
				_hantar_kapal_kepada(id)
		if sumber == "beg" or sasaran == "beg":
			if _beg.has(id_beg):
				_hantar_beg_kepada(id)
		if sumber == "storan" or sasaran == "storan":
			var st_tolak = _storage_cari(pos)
			if not st_tolak.is_empty():
				_hantar(id, _storage_data(st_tolak))
	if id_item == "" or id_item == "<null>" or not sah_s or not sah_t \
			or not InventoriSusunRef.boleh_stack(id_item):
		tolak.call()
		return
	# Semak akses mengikut peraturan sedia ada untuk setiap kontena.
	if sumber == "kapal" or sasaran == "kapal":
		if not _kapal.has(kid):
			tolak.call()
			return
		var k_akses: Dictionary = _kapal[kid]
		var rosak_k := bool(k_akses.get("rosak", false))
		if rosak_k and (sasaran == "kapal" or sumber == "kapal" and sasaran == "kapal"):
			tolak.call()
			return
		if int(k_akses.get("penunggang", 0)) != id:
			var dalam_kapal := bool(_klien[id].get("dalam_kapal", false))
			var boleh_akses := false
			if not dalam_kapal:
				var boleh_rosak := rosak_k and sumber == "kapal" and sasaran == "pemain"
				var boleh_dekat := not rosak_k
				if boleh_rosak or boleh_dekat:
					var pos_k := Vector2(float(k_akses["x"]), float(k_akses["y"]))
					var pos_p: Vector2 = _klien[id].get("pos", Vector2.ZERO)
					var had: float = JARAK_BEG if rosak_k else JARAK_DEKAT_KAPAL
					boleh_akses = pos_p.distance_to(pos_k) <= had
			if not boleh_akses:
				tolak.call()
				return
	if sumber == "beg" or sasaran == "beg":
		if not _beg.has(id_beg) or bool(_klien[id].get("dalam_kapal", false)):
			tolak.call()
			return
		var b_akses: Dictionary = _beg[id_beg]
		var pos_b := Vector2(float(b_akses.get("x", 0.0)), float(b_akses.get("y", 0.0)))
		var pos_pb: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if pos_pb.distance_to(pos_b) > JARAK_BEG:
			tolak.call()
			return
	if sumber == "storan" or sasaran == "storan":
		var st_akses = _storage_cari(pos)
		if st_akses.is_empty():
			tolak.call()
			return
		var pos_ps: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if pos_ps.distance_to(Vector2(float(st_akses["x"]), float(st_akses["y"]))) > 200.0:
			tolak.call()
			return
	var arr_pemain: Array = _konteks_inventori_email(email)
	var arr_kapal: Array = []
	var arr_beg: Array = []
	var arr_storan: Array = []
	if sumber == "kapal" or sasaran == "kapal":
		var k_ref: Dictionary = _kapal[kid]
		var simpan_k = k_ref.get("simpanan", [])
		arr_kapal = simpan_k if typeof(simpan_k) == TYPE_ARRAY else []
	if sumber == "beg" or sasaran == "beg":
		var b_ref: Dictionary = _beg[id_beg]
		var simpan_b = b_ref.get("simpanan", [])
		arr_beg = simpan_b if typeof(simpan_b) == TYPE_ARRAY else []
	if sumber == "storan" or sasaran == "storan":
		var st_ref = _storage_cari(pos)
		arr_storan = _storage_bersih_simpanan(st_ref.get("simpanan", []))
	var arr_s: Array = arr_pemain if sumber == "pemain" else (arr_kapal if sumber == "kapal" else (arr_beg if sumber == "beg" else arr_storan))
	var arr_t: Array = arr_pemain if sasaran == "pemain" else (arr_kapal if sasaran == "kapal" else (arr_beg if sasaran == "beg" else arr_storan))
	var idx_s := int(data.get("sumber_indeks", -1))
	var idx_t := int(data.get("sasaran_indeks", -1))
	if (sumber == sasaran and idx_s == idx_t) or idx_s < 0 or idx_t < 0 \
			or idx_s >= arr_s.size() or idx_t >= arr_t.size():
		tolak.call()
		return
	if typeof(arr_s[idx_s]) != TYPE_DICTIONARY or typeof(arr_t[idx_t]) != TYPE_DICTIONARY:
		tolak.call()
		return
	var entri_s: Dictionary = arr_s[idx_s]
	var entri_t: Dictionary = arr_t[idx_t]
	if str(entri_s.get("id", "")) != id_item or str(entri_t.get("id", "")) != id_item \
			or not InventoriSusunRef.boleh_gabung_entri(entri_s, entri_t):
		tolak.call()
		return
	var diminta := int(entri_s.get("kuantiti", 0))
	var jumlah := diminta
	if sumber != sasaran:
		if sasaran == "pemain":
			var berat_p: float = StatusPemainRef.berat_senarai(arr_pemain)
			jumlah = StatusPemainRef.kuantiti_ikut_baki_berat(
				berat_p, StatusPemainRef.HAD_BERAT_PEMAIN, id_item, diminta)
		elif sasaran == "kapal":
			var k_berat: Dictionary = _kapal[kid]
			jumlah = StatusPemainRef.kuantiti_ikut_baki_berat(
				_kapal_berat(k_berat), StatusPemainRef.HAD_BERAT_KAPAL, id_item, diminta)
	if jumlah < 0:
		jumlah = 0
	var pindah := 0
	if jumlah > 0:
		var berhenti: bool = sasaran == "kapal" or sasaran == "storan"
		pindah = InventoriSusunRef.gabung_ke_entri(entri_s, entri_t, jumlah, berhenti)
	if pindah > 0 and int(entri_s.get("kuantiti", 0)) <= 0:
		for i in arr_s.size():
			if typeof(arr_s[i]) == TYPE_DICTIONARY and is_same(arr_s[i], entri_s):
				arr_s.remove_at(i)
				break
	var ubah_pemain: bool = sumber == "pemain" or sasaran == "pemain"
	var ubah_kapal: bool = sumber == "kapal" or sasaran == "kapal"
	var ubah_beg: bool = sumber == "beg" or sasaran == "beg"
	var ubah_storan: bool = sumber == "storan" or sasaran == "storan"
	if pindah > 0:
		if ubah_pemain:
			_inventori_klien[email] = arr_pemain
			_inventori_kotor = true
			_simpan_inventori()
		if ubah_kapal:
			var k_set: Dictionary = _kapal[kid]
			k_set["simpanan"] = arr_kapal
			_kapal[kid] = k_set
			_kapal_kotor = true
			_simpan_kapal()
		if ubah_beg:
			var b_set: Dictionary = _beg[id_beg]
			b_set["simpanan"] = arr_beg
			_beg[id_beg] = b_set
			_beg_kotor = true
			_simpan_beg()
		if ubah_storan:
			var st_set = _storage_cari(pos)
			if not st_set.is_empty():
				st_set["simpanan"] = arr_storan
				_simpan_storage()
	if ubah_pemain:
		_hantar_inventori(id)
	if ubah_kapal and _kapal.has(kid):
		_hantar_kapal()
	if ubah_beg and _beg.has(id_beg):
		_hantar_beg()
	if ubah_storan:
		_hantar_storage_state(pos)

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
	var rotasi := int(data.get("rot", 0))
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
	peti.rotation = deg_to_rad(float(rotasi))
	JADUAL.sedia_actual(peti)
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
	_storage.append({"x": pos.x, "y": pos.y, "hp": hp_maks, "simpanan": [], "rot": rotasi})
	_simpan_storage()
	_hantar_inventori(id)
	for kid in _klien.keys():
		var cid := int(kid)
		if _klien[cid].get("siap", false):
			_hantar(cid, {"type": "kesan", "kesan": "storage_bina", "x": pos.x, "y": pos.y, "hp": hp_maks, "simpanan": [], "rot": rotasi})
			_hantar(cid, {"type": "kesan", "kesan": "storage_plan_hapus", "x": pos.x, "y": pos.y, "rot": rotasi})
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
	var kos: Array = RepairStrukturRef.kos_repair(peti, _faktor_repair_struktur_email(email))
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
		DurabilityRef.pastikan_uid_senarai(senarai)
		var uid_req := str(data.get("uid", ""))
		var idx_exact: int = -1
		var indeks := -1
		var idx_dura := -1
		if uid_req != "":
			idx_exact = DurabilityRef.cari_indeks_uid(senarai, uid_req)
			if idx_exact >= 0 and str((senarai as Array)[idx_exact].get("id", "")) != id_item:
				idx_exact = -1
			indeks = idx_exact
		else:
			idx_exact = _cari_indeks_entri_ikut_id(senarai, id_item, int(data.get("indeks", -1)))
			indeks = idx_exact
			if idx_exact < 0 and DurabilityRef.ada(id_item) and data.has("durability"):
				var dura_cari: int = int(data.get("durability", 100))
				for i in senarai.size():
					if typeof(senarai[i]) == TYPE_DICTIONARY and str(senarai[i].get("id", "")) == id_item and DurabilityRef.nilai(senarai[i]) == dura_cari:
						idx_dura = i
						indeks = i
						break
			if indeks < 0:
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
		if DurabilityRef.ada(id_item):
			pindah = 1 if jumlah_raw <= 0 else mini(jumlah_raw, maxi(1, ada))
		if idx_exact >= 0 or idx_dura >= 0:
			if pindah <= 0 or pindah > ada:
				_hantar(id, _storage_data(state))
				_hantar_inventori(id)
				return
		elif pindah <= 0 or pindah > ada_total or ada <= 0:
			_hantar(id, _storage_data(state))
			_hantar_inventori(id)
			return
		var masa_simpan_st: Array = StatusPemainRef.salin_tamat(sumber, pindah)
		if idx_exact >= 0 or idx_dura >= 0:
			if InventoriSusunRef.tolak_entri_kuantiti(senarai, indeks, pindah) != pindah:
				_hantar(id, _storage_data(state))
				_hantar_inventori(id)
				return
			_inventori_klien[email] = senarai
			_inventori_kotor = true
			_simpan_inventori()
		elif not _tolak_bahan_inventori(email, id_item, pindah):
			_hantar(id, _storage_data(state))
			_hantar_inventori(id)
			return
		var simpanan: Array = _storage_bersih_simpanan(state.get("simpanan", []))
		if not boleh_stack_item(id_item):
			for i in pindah:
				var st_baru := {
					"id": id_item,
					"nama": str(sumber.get("nama", "Item")),
					"ikon_path": _laluan_ikon_item(sumber),
					"scene_path": str(sumber.get("scene_path", "")),
					"kuantiti": 1,
				}
				DurabilityRef.siapkan(st_baru, sumber)
				if DurabilityRef.ada(id_item):
					if i == 0 and DurabilityRef.uid(st_baru) != "":
						pass
					elif i == 0:
						DurabilityRef.pastikan_uid(st_baru)
					else:
						st_baru["uid"] = DurabilityRef.uid_baru()
				simpanan.append(st_baru)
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
		DurabilityRef.pastikan_uid_senarai(simpanan)
		state["simpanan"] = simpanan
		_skill_catat_klien(id, "carry", maxi(pindah, 1))
		_simpan_storage()
		_hantar_storage_state(pos)
		_hantar_inventori(id)
		return
	if aksi == "ambil":
		var simpanan2: Array = _storage_bersih_simpanan(state.get("simpanan", []))
		var uid_req2 := str(data.get("uid", ""))
		var idx_exact2: int = -1
		var indeks2 := -1
		var idx_dura2 := -1
		if uid_req2 != "":
			idx_exact2 = DurabilityRef.cari_indeks_uid(simpanan2, uid_req2)
			if idx_exact2 >= 0 and str((simpanan2 as Array)[idx_exact2].get("id", "")) != id_item:
				idx_exact2 = -1
			indeks2 = idx_exact2
		else:
			idx_exact2 = _cari_indeks_entri_ikut_id(simpanan2, id_item, int(data.get("indeks", -1)))
			indeks2 = idx_exact2
			if idx_exact2 < 0 and DurabilityRef.ada(id_item) and data.has("durability"):
				var dura_a: int = int(data.get("durability", 100))
				for i in simpanan2.size():
					if typeof(simpanan2[i]) == TYPE_DICTIONARY and str(simpanan2[i].get("id", "")) == id_item and DurabilityRef.nilai(simpanan2[i]) == dura_a:
						idx_dura2 = i
						indeks2 = i
						break
			if indeks2 < 0:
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
		if DurabilityRef.ada(id_item):
			pindah2 = 1 if jumlah_raw <= 0 else mini(jumlah_raw, maxi(1, int(entri.get("kuantiti", 0))))
		if idx_exact2 >= 0 or idx_dura2 >= 0:
			if pindah2 <= 0 or pindah2 > int(entri.get("kuantiti", 0)):
				_hantar(id, _storage_data(state))
				_hantar_inventori(id)
				return
		elif pindah2 <= 0 or pindah2 > ada_total2:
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
		if idx_exact2 >= 0 or idx_dura2 >= 0:
			baki2 -= InventoriSusunRef.tolak_entri_kuantiti(simpanan2, indeks2, pindah2)
		else:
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
		_inventori_tambah(email, DurabilityRef.salin_dura(entri, {
			"id": id_item,
			"nama": str(entri.get("nama", "Item")),
			"ikon_path": _laluan_ikon_item(entri),
			"scene_path": str(entri.get("scene_path", "")),
			"masa_tamat": masa_ambil_st,
		}), pindah2)
		_simpan_storage()
		_hantar_storage_state(pos)
		_hantar_inventori(id)
		return
	_hantar(id, _storage_data(state))
	_hantar_inventori(id)


# ----------------------------------------------------------
# Fasa 3A: akses Storage MP untuk perabot terpilih selepas unlock
# ----------------------------------------------------------
func _mp_storage_zon_sama(rujukan) -> Array:
	if not _research_storage_unlock_aktif:
		return []
	if _dunia == null or not is_instance_valid(_dunia):
		return []
	var pos: Vector2
	if rujukan is Node2D and is_instance_valid(rujukan):
		pos = (rujukan as Node2D).global_position
	elif rujukan is Vector2:
		pos = rujukan
	else:
		return []
	var pokok := _dunia.get_tree()
	var grid := pokok.get_first_node_in_group("BuildGrid")
	if grid == null or not grid.has_method("zon_sama"):
		return []
	var calon: Array = []
	for n in pokok.get_nodes_in_group("Storage"):
		if not is_instance_valid(n) or not (n is Node2D) or n.is_queued_for_deletion():
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		var st := _storage_cari((n as Node2D).global_position)
		if st.is_empty():
			continue
		var sudah := false
		for c in calon:
			if is_same(c["st"], st):
				sudah = true
				break
		if not sudah:
			calon.append({"st": st, "pos": (n as Node2D).global_position})
	var hasil: Array = []
	if grid.has_method("zon_komponen") and grid.has_method("sel_dunia"):
		var komp: Dictionary = grid.zon_komponen(pos)
		for c in calon:
			if komp.has(grid.sel_dunia(c["pos"])):
				hasil.append(c["st"])
	else:
		for c in calon:
			if grid.zon_sama(pos, c["pos"]):
				hasil.append(c["st"])
	return hasil

func _mp_kos_darab(bahan: Array, unit: int) -> Array:
	var hasil: Array = []
	if unit <= 0:
		return hasil
	for b in bahan:
		if typeof(b) != TYPE_DICTIONARY:
			continue
		var perlu := maxi(1, int(b.get("kuantiti", 1))) * unit
		if perlu <= 0:
			continue
		hasil.append({
			"id": str(b.get("id", "")),
			"nama": str(b.get("nama", "")),
			"diperlukan": perlu,
			"ikon": str(b.get("ikon", "")),
			"scene_path": str(b.get("scene_path", "")),
		})
	return hasil

func _mp_kos_norm(senarai: Array) -> Array:
	var hasil: Array = []
	for d in senarai:
		if typeof(d) != TYPE_DICTIONARY:
			continue
		var perlu := int(d.get("diperlukan", d.get("kuantiti", d.get("jumlah", 0))))
		if perlu <= 0:
			continue
		hasil.append({
			"id": str(d.get("id", "")),
			"nama": str(d.get("nama", "")),
			"diperlukan": perlu,
			"ikon": d.get("ikon", ""),
			"scene_path": str(d.get("scene_path", "")),
		})
	return hasil

func _mp_bahan_arrs(rujukan) -> Array:
	var arrs: Array = []
	for st in _mp_storage_zon_sama(rujukan):
		if typeof(st) != TYPE_DICTIONARY:
			continue
		var simpanan = st.get("simpanan", [])
		if typeof(simpanan) != TYPE_ARRAY:
			simpanan = []
			st["simpanan"] = simpanan
		arrs.append(simpanan)
	return arrs

func _mp_bahan_bilangan(email: String, id_item: String, rujukan = null) -> int:
	var inv: Array = _konteks_inventori_email(email)
	var jumlah := int(ResearchStorageRef.stok_inventori(inv).get(id_item, 0))
	var arrs := _mp_bahan_arrs(rujukan)
	if not arrs.is_empty():
		jumlah += int(ResearchStorageRef.stok_storan(arrs).get(id_item, 0))
	return jumlah

func _mp_bahan_cukup(email: String, kos: Array, rujukan = null) -> bool:
	var inv: Array = _konteks_inventori_email(email)
	var arrs := _mp_bahan_arrs(rujukan)
	return ResearchStorageRef.cukup_bahan_mp(inv, arrs, _mp_kos_norm(kos))

func _mp_bahan_tolak(email: String, kos: Array, rujukan = null, id_klien: int = -1) -> bool:
	var inv: Array = _konteks_inventori_email(email)
	var stor := _mp_storage_zon_sama(rujukan)
	var arrs: Array = []
	for st in stor:
		var simpanan = st.get("simpanan", [])
		if typeof(simpanan) != TYPE_ARRAY:
			simpanan = []
			st["simpanan"] = simpanan
		arrs.append(simpanan)
	if not ResearchStorageRef.tolak_bahan_mp(inv, arrs, _mp_kos_norm(kos)):
		return false
	_inventori_klien[email] = inv
	_inventori_kotor = true
	_simpan_inventori()
	if id_klien >= 0:
		_hantar_inventori(id_klien)
	if not stor.is_empty():
		_simpan_storage()
		for st in stor:
			if typeof(st) == TYPE_DICTIONARY:
				_hantar_storage_state(Vector2(float(st.get("x", 0.0)), float(st.get("y", 0.0))))
	return true
