extends "res://server/server_smelter_pemain.gd"

## Modul fabricator server: plan, bina, baiki, roboh, aksi dan craft fabricator pemain.

const FabricatorActualRef := preload("res://scene/level_3/build_system/fabricator/fabricator_actual.gd")
const FAIL_FABRICATOR_PEMAIN := "user://fabricator_pemain_state.json"
const FAIL_FABRICATOR := "user://fabricator_pemain_state.json"
const FAIL_FABRICATOR_PLAN := "user://fabricator_plan_state.json"
const FAIL_FABRICATOR_NEUTRAL := "user://fabricator_neutral.json"
# Indeks FABRICATOR_RESIPI yang dibenarkan untuk Fabricator neutral: Gun, Pickaxe, Drill.
const FABRICATOR_NEUTRAL_RESIPI: Array = [9, 10, 11]
var _fabricator_pemain: Array = [] # Array of {x, y, hp, craft}
var _fabricator_neutral: Array = [] # Stesen neutral peta: {x, y, hp, neutral, id, craft}
var _plan_fabricator: Array = [] # Array of {x, y}

func _muat_fabricator_pemain() -> void:
	_fabricator_pemain.clear()
	if not FileAccess.file_exists(FAIL_FABRICATOR_PEMAIN):
		return
	var f := FileAccess.open(FAIL_FABRICATOR_PEMAIN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var scene := load("res://scene/level_3/build_system/fabricator/Fabricator_Actual.tscn") as PackedScene
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		var hp_val := int(e.get("hp", RepairStrukturRef.HP_LALAI))
		var rot_val := int(e.get("rot", 0))
		var entry := {"x": pos.x, "y": pos.y, "hp": hp_val, "craft": _fabricator_pemain_default(), "rot": rot_val}
		if typeof(e.get("craft", null)) == TYPE_DICTIONARY:
			entry["craft"] = (e.get("craft", {}) as Dictionary).duplicate(true)
		_fabricator_pemain_bersihkan(entry)
		_fabricator_pemain.append(entry)
		if scene == null or induk == null:
			continue
		var fab := scene.instantiate() as Node2D
		induk.add_child(fab)
		fab.global_position = pos
		fab.rotation = deg_to_rad(float(rot_val))
		JADUAL.sedia_actual(fab)
		fab.set_meta("server_spawned", true)
		fab.set_meta(RepairStrukturRef.KUNCI_HP, hp_val)
		var hpmax := RepairStrukturRef.hp_maks(fab)
		if hpmax < 1:
			hpmax = RepairStrukturRef.HP_LALAI
		if hp_val > hpmax:
			hpmax = hp_val
		fab.set_meta(RepairStrukturRef.KUNCI_MAKS, hpmax)
	print("[Server] %d fabrikator pemain dimuatkan" % _fabricator_pemain.size())

func _muat_fabricator_neutral() -> void:
	_fabricator_neutral.clear()
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var simpan: Dictionary = {}
	if FileAccess.file_exists(FAIL_FABRICATOR_NEUTRAL):
		var f := FileAccess.open(FAIL_FABRICATOR_NEUTRAL, FileAccess.READ)
		if f != null:
			var data = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(data) == TYPE_ARRAY:
				for e in data:
					if typeof(e) == TYPE_DICTIONARY:
						simpan[str(e.get("id", ""))] = e
	for n in _dunia.get_tree().get_nodes_in_group("PerabotNeutral"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if str(n.get("nama_stesen")) != "Fabricator":
			continue
		var pos: Vector2 = (n as Node2D).global_position
		var craft: Dictionary = _fabricator_pemain_default()
		craft["resipi"] = FABRICATOR_NEUTRAL_RESIPI[0]
		var tersimpan = simpan.get(str(n.name), {})
		if typeof(tersimpan) == TYPE_DICTIONARY and typeof(tersimpan.get("craft", null)) == TYPE_DICTIONARY:
			craft = (tersimpan.get("craft", {}) as Dictionary).duplicate(true)
		var entry := {"x": pos.x, "y": pos.y, "hp": RepairStrukturRef.HP_LALAI, "neutral": true, "id": str(n.name), "craft": craft}
		_fabricator_pemain_bersihkan(entry)
		_fabricator_neutral.append(entry)
	print("[Server] %d fabricator neutral dimuatkan" % _fabricator_neutral.size())

func _simpan_fabricator_neutral() -> void:
	var senarai: Array = []
	for s in _fabricator_neutral:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		_fabricator_pemain_bersihkan(s)
		senarai.append({"id": str(s.get("id", "")), "craft": (s.get("craft", _fabricator_pemain_default()) as Dictionary).duplicate(true)})
	var f := FileAccess.open(FAIL_FABRICATOR_NEUTRAL, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(senarai))
	f.close()

func _fabricator_neutral_cari(pos: Vector2) -> Dictionary:
	for s in _fabricator_neutral:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		if Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to(pos) <= 8.0:
			return s
	return {}

func _simpan_fabricator_pemain() -> void:
	_simpan_fabricator_neutral()
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var senarai: Array = []
	var craft_map: Dictionary = {}
	for se in _fabricator_pemain:
		if typeof(se) != TYPE_DICTIONARY:
			continue
		_fabricator_pemain_bersihkan(se)
		var k := "%.1f,%.1f" % [float(se.get("x", 0.0)), float(se.get("y", 0.0))]
		craft_map[k] = (se.get("craft", _fabricator_pemain_default()) as Dictionary).duplicate(true)
	for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if n.is_queued_for_deletion():
			continue
		if str(n.get("nama_stesen")) != "Fabricator":
			continue
		var hp_val := int(n.get_meta(RepairStrukturRef.KUNCI_HP, RepairStrukturRef.HP_LALAI))
		var k2 := "%.1f,%.1f" % [(n as Node2D).global_position.x, (n as Node2D).global_position.y]
		var craft: Dictionary = craft_map.get(k2, _fabricator_pemain_default())
		senarai.append({"x": (n as Node2D).global_position.x, "y": (n as Node2D).global_position.y, "hp": hp_val, "craft": craft, "rot": JADUAL.rotasi_nod(n)})
	var f := FileAccess.open(FAIL_FABRICATOR_PEMAIN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(senarai))
	f.close()

func _muat_fabricator_plan() -> void:
	_plan_fabricator.clear()
	if not FileAccess.file_exists(FAIL_FABRICATOR_PLAN):
		return
	var f := FileAccess.open(FAIL_FABRICATOR_PLAN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		_plan_fabricator.append({"x": float(e.get("x", 0.0)), "y": float(e.get("y", 0.0))})

func _simpan_fabricator_plan() -> void:
	var f := FileAccess.open(FAIL_FABRICATOR_PLAN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_plan_fabricator))
	f.close()

func _fabricator_plan(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for p in _plan_fabricator:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			return
	_plan_fabricator.append({"x": pos.x, "y": pos.y})
	_simpan_fabricator_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "fabricator_plan", "x": pos.x, "y": pos.y})
	siar_bunyi("rancang_ok", pos, -7.0, 1.0, true, id)

func _fabricator_plan_hapus(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var i := 0
	while i < _plan_fabricator.size():
		if Vector2(float(_plan_fabricator[i]["x"]), float(_plan_fabricator[i]["y"])).distance_to(pos) <= 8.0:
			_plan_fabricator.remove_at(i)
		else:
			i += 1
	_simpan_fabricator_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "fabricator_plan_hapus", "x": pos.x, "y": pos.y})

func _fabricator_pemain_cari(pos: Vector2) -> Dictionary:
	for s in _fabricator_pemain:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		if Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to(pos) <= 8.0:
			return s
	return {}

func _fabricator_pemain_default() -> Dictionary:
	return {"resipi": 0, "kuantiti": 1, "sedang": false, "berhenti": false, "baki": 0, "jumlah": 0, "unit_selesai": 0, "masa": 0.0, "hasil": []}

func _fabricator_pemain_bersihkan(s: Dictionary) -> void:
	# Gabung craft nested -> top-level (untuk entry lama/baru dimuat).
	if typeof(s.get("craft", null)) == TYPE_DICTIONARY:
		for k in (s.get("craft", {}) as Dictionary).keys():
			if not s.has(k) or (k == "hasil" and typeof(s.get(k, null)) != TYPE_ARRAY):
				s[k] = (s.get("craft", {}) as Dictionary)[k]
	var def := _fabricator_pemain_default()
	for k in def.keys():
		if not s.has(k):
			s[k] = def[k]
	if not s.has("has_power"):
		s["has_power"] = true
	var r: int = _fabricator_resipi_sah(int(s.get("resipi", 0)))
	if bool(s.get("neutral", false)) and not FABRICATOR_NEUTRAL_RESIPI.has(r):
		r = int(FABRICATOR_NEUTRAL_RESIPI[0])
	s["resipi"] = r if r >= 0 else 0
	s["kuantiti"] = clampi(int(s.get("kuantiti", 1)), 1, 99)
	s["sedang"] = bool(s.get("sedang", false))
	s["berhenti"] = bool(s.get("berhenti", false))
	s["baki"] = maxi(0, int(s.get("baki", 0)))
	s["jumlah"] = maxi(0, int(s.get("jumlah", 0)))
	s["unit_selesai"] = maxi(0, int(s.get("unit_selesai", 0)))
	s["masa"] = clampf(float(s.get("masa", 0.0)), 0.0, MASA_LEBUR_FABRICATOR)
	var hasil: Array = []
	var mentah = s.get("hasil", [])
	if typeof(mentah) == TYPE_ARRAY:
		for e in mentah:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var id := str(e.get("id", ""))
			var k2 := int(e.get("kuantiti", 0))
			if id == "" or id == "<null>" or k2 <= 0:
				continue
			var sedia := false
			for g in hasil:
				if str(g.get("id", "")) == id:
					g["kuantiti"] = int(g.get("kuantiti", 0)) + k2
					sedia = true
					break
			if not sedia and hasil.size() < SAIZ_SLOT_SMELTER:
				var satu_f := {"id": id, "nama": EquipAurora.nama_kanonik(id, str(e.get("nama", "Item"))), "ikon": str(e.get("ikon", "")), "scene_path": str(e.get("scene_path", "")), "kuantiti": k2}
				DurabilityRef.siapkan(satu_f, e)
				hasil.append(satu_f)
	s["hasil"] = hasil
	if not bool(s.get("sedang", false)):
		s["baki"] = 0
		s["jumlah"] = 0
		s["unit_selesai"] = 0
		s["masa"] = 0.0
	# Kekal selari nested craft untuk simpan/snapshot.
	var craft := _fabricator_pemain_default()
	for k in craft.keys():
		craft[k] = s.get(k, craft[k])
	s["craft"] = craft

func _fabricator_pemain_data(s: Dictionary) -> Dictionary:
	_fabricator_pemain_bersihkan(s)
	var keadaan := {
		"resipi": int(s.get("resipi", 0)),
		"kuantiti": int(s.get("kuantiti", 1)),
		"sedang": bool(s.get("sedang", false)),
		"berhenti": bool(s.get("berhenti", false)),
		"baki": int(s.get("baki", 0)),
		"jumlah": int(s.get("jumlah", 0)),
		"unit_selesai": int(s.get("unit_selesai", 0)),
		"hasil": (s.get("hasil", []) as Array).duplicate(true),
		"has_power": bool(s.get("has_power", true)),
	}
	var masa: float = clampf(float(s.get("masa", 0.0)), 0.0, MASA_LEBUR_FABRICATOR)
	keadaan["progres"] = clampf(masa / MASA_LEBUR_FABRICATOR, 0.0, 1.0)
	return {"type": "kesan", "kesan": "fabricator_state", "x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "keadaan": keadaan}

func _hantar_fabricator_pemain_state(s: Dictionary) -> void:
	var data := _fabricator_pemain_data(s)
	for id in _klien.keys():
		if _klien[id].get("siap", false):
			_hantar(int(id), data)

func _hantar_fabricator_pemain_state_kepada(id: int, s: Dictionary) -> void:
	_hantar(id, _fabricator_pemain_data(s))

func _mula_unit_fabricator_pemain(s: Dictionary) -> bool:
	# Sama seperti base smelter: tolak SATU unit bahan daripada slot output
	# supaya bahan yang dipotong ikut kuantiti sebenar yang diminta.
	return _mula_unit_fabricator(s)

func _fabricator_pemain_nod(s: Dictionary) -> Node2D:
	if _dunia == null or not is_instance_valid(_dunia):
		return null
	var pos := Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0)))
	for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if str(n.get("nama_stesen")) != "Fabricator":
			continue
		if (n as Node2D).global_position.distance_to(pos) <= 8.0:
			return n as Node2D
	return null

func _fabricator_pemain_ada_kuasa(s: Dictionary) -> bool:
	var nod := _fabricator_pemain_nod(s)
	if nod == null:
		return true
	if "has_power" in nod:
		return bool(nod.has_power)
	return true

func _tick_fabricator_pemain(delta: float) -> void:
	if _dunia != null and is_instance_valid(_dunia):
		PowerGrid.proses(_dunia.get_tree())
	var ada_perubahan := false
	var ada_sedang := false
	var pos_siap: Array[Vector2] = []
	var semua_state: Array = []
	for s in _fabricator_pemain:
		semua_state.append(s)
	for s in _fabricator_neutral:
		semua_state.append(s)
	for s in semua_state:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		_fabricator_pemain_bersihkan(s)
		if bool(s.get("sedang", false)) and not _fabricator_pemain_ada_kuasa(s):
			s["sedang"] = false
			s["berhenti"] = false
			s["baki"] = 0
			s["jumlah"] = 0
			s["unit_selesai"] = 0
			s["masa"] = 0.0
			ada_perubahan = true
			continue
		if not bool(s.get("sedang", false)):
			continue
		var indeks_resipi: int = _fabricator_resipi_sah(int(s.get("resipi", 0)))
		if indeks_resipi < 0:
			s["sedang"] = false
			s["masa"] = 0.0
			continue
		var resipi: Dictionary = FABRICATOR_RESIPI[indeks_resipi]
		var masa_lalu: float = float(s.get("masa", 0.0)) + delta * MASA_LEBUR_FABRICATOR_KADAR
		while masa_lalu >= MASA_LEBUR_FABRICATOR and bool(s.get("sedang", false)):
			masa_lalu -= MASA_LEBUR_FABRICATOR
			var siap := true
			for produk in resipi.get("keluaran", []):
				if not _masukkan_hasil_smelter(s, produk):
					siap = false
					break
			if not siap:
				s["sedang"] = false
				s["berhenti"] = false
				s["baki"] = 0
				s["jumlah"] = 0
				s["unit_selesai"] = 0
				s["masa"] = 0.0
				ada_perubahan = true
				break
			s["baki"] = maxi(0, int(s.get("baki", 0)) - 1)
			s["unit_selesai"] = int(s.get("unit_selesai", 0)) + 1
			# Satu bunyi siap bagi setiap unit, bukan hanya di hujung batch.
			pos_siap.append(Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))))
			if int(s["baki"]) > 0:
				if bool(s.get("berhenti", false)):
					s["baki"] = 0
				elif _mula_unit_fabricator(s):
					ada_perubahan = true
					continue
				else:
					s["baki"] = 0
			s["sedang"] = false
			s["berhenti"] = false
			s["masa"] = 0.0
			s["jumlah"] = 0
			s["unit_selesai"] = 0
			masa_lalu = 0.0
			ada_perubahan = true
			break
		if bool(s.get("sedang", false)):
			s["masa"] = clampf(masa_lalu, 0.0, MASA_LEBUR_FABRICATOR)
			ada_sedang = true
			# jangan siar setiap frame; snapshot/kesan berkala cukup
		else:
			s["masa"] = 0.0
	for s in semua_state:
		if typeof(s) == TYPE_DICTIONARY:
			s["has_power"] = _fabricator_pemain_ada_kuasa(s)
			_fabricator_pemain_bersihkan(s)
	var perlu_simpan := ada_perubahan
	if ada_sedang:
		_masa_simpan_craft += delta
		if _masa_simpan_craft >= 1.0:
			_masa_simpan_craft = 0.0
			perlu_simpan = true
	else:
		_masa_simpan_craft = 0.0
	if perlu_simpan:
		_simpan_fabricator_pemain()
	if ada_perubahan:
		for s in semua_state:
			if typeof(s) == TYPE_DICTIONARY:
				_hantar_fabricator_pemain_state(s)
	for pos in pos_siap:
		siar_bunyi("dapat_item", pos, -4.0, 1.0, true)

func _fabricator_pemain_aksi(id: int, data: Dictionary, pos: Vector2, s: Dictionary, email: String) -> void:
	_fabricator_pemain_bersihkan(s)
	var aksi := str(data.get("aksi", ""))
	if aksi == "sync":
		_hantar_fabricator_pemain_state_kepada(id, s)
		return
	var resipi: int = _fabricator_resipi_sah(int(data.get("resipi", s.get("resipi", 0))))
	if aksi == "pilih_resipi" or aksi == "kuantiti":
		if resipi < 0 or (bool(s.get("neutral", false)) and not FABRICATOR_NEUTRAL_RESIPI.has(resipi)):
			_hantar_fabricator_pemain_state_kepada(id, s)
			return
		if not bool(s.get("sedang", false)):
			if resipi != int(s.get("resipi", 0)):
				s["resipi"] = resipi
				s["kuantiti"] = 1
			if aksi == "kuantiti":
				s["kuantiti"] = clampi(int(data.get("kuantiti", s.get("kuantiti", 1))), 1, 99)
		_simpan_fabricator_pemain()
		_hantar_fabricator_pemain_state(s)
		return
	if aksi == "cancel":
		if bool(s.get("sedang", false)) and not bool(s.get("berhenti", false)):
			s["berhenti"] = true
		_simpan_fabricator_pemain()
		_hantar_fabricator_pemain_state(s)
		return
	if aksi == "ambil":
		var id_ambil := str(data.get("id", ""))
		var hasil: Array = s.get("hasil", [])
		for i in hasil.size():
			var e = hasil[i]
			if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != id_ambil:
				continue
			var banyak := int(e.get("kuantiti", 0))
			hasil.remove_at(i)
			s["hasil"] = hasil
			if banyak > 0:
				var ambil_fab: Dictionary = {"id": id_ambil, "nama": str(e.get("nama", "Item")), "ikon_path": str(e.get("ikon", "")), "scene_path": str(e.get("scene_path", ""))}
				DurabilityRef.siapkan(ambil_fab, e)
				_inventori_tambah(email, ambil_fab, banyak)
				_hantar_inventori(id)
		_simpan_fabricator_pemain()
		_hantar_fabricator_pemain_state(s)
		return
		_hantar_fabricator_pemain_state_kepada(id, s)
		return
	if aksi == "craft":
		if resipi < 0 or (bool(s.get("neutral", false)) and not FABRICATOR_NEUTRAL_RESIPI.has(resipi)):
			_hantar_fabricator_pemain_state_kepada(id, s)
			return
		if bool(s.get("sedang", false)):
			return
		if resipi != int(s.get("resipi", 0)):
			s["resipi"] = resipi
			s["kuantiti"] = 1
		if not _fabricator_pemain_ada_kuasa(s):
			_simpan_fabricator_pemain()
			_hantar_fabricator_pemain_state(s)
			return
		var minta: int = clampi(int(data.get("kuantiti", s.get("kuantiti", 1))), 1, 99)
		s["kuantiti"] = minta
		var r: Dictionary = FABRICATOR_RESIPI[resipi]
		# Kira bahan dalam kotak output dahulu, kemudian tambah beg pemain.
		var unit_kotak := 99
		for b in r.get("bahan", []):
			var perlu := maxi(1, int(b.get("kuantiti", 1)))
			unit_kotak = mini(unit_kotak, int(floor(float(_bilangan_jumlah(s, str(b.get("id", "")))) / float(perlu))))
		unit_kotak = maxi(0, unit_kotak)
		var unit_beg := 99
		for b in r.get("bahan", []):
			var perlu := maxi(1, int(b.get("kuantiti", 1)))
			unit_beg = mini(unit_beg, int(floor(float(_stok_inventori(email, str(b.get("id", "")))) / float(perlu))))
		unit_beg = maxi(0, unit_beg)
		var dapat: int = _maks_unit_ruang(s, r, mini(minta, unit_kotak + unit_beg))
		if dapat <= 0:
			_simpan_fabricator_pemain()
			_hantar_fabricator_pemain_state(s)
			return
		# Guna bahan yang sudah ada dalam kotak dahulu; tarik baki dari beg.
		var perlu_beg: int = maxi(0, dapat - unit_kotak)
		var semua_cukup := true
		for b in r.get("bahan", []):
			if _stok_inventori(email, str(b.get("id", ""))) < int(b.get("kuantiti", 1)) * perlu_beg:
				semua_cukup = false
				break
		if not semua_cukup:
			_hantar_inventori(id)
			_simpan_fabricator_pemain()
			_hantar_fabricator_pemain_state(s)
			return
		var ditolak: Array = []
		var perlu_jenis := 0
		for b in r.get("bahan", []):
			var id_b := str(b.get("id", ""))
			var jum := int(b.get("kuantiti", 1)) * perlu_beg
			if jum <= 0:
				continue
			perlu_jenis += 1
			if _tolak_bahan_inventori(email, id_b, jum):
				ditolak.append({"id": id_b, "jum": jum})
		if ditolak.size() < perlu_jenis:
			for b in r.get("bahan", []):
				var id_b := str(b.get("id", ""))
				if id_b == "":
					continue
				for d in ditolak:
					if str(d["id"]) == id_b and int(d["jum"]) > 0:
						_inventori_tambah(email, {"id": id_b, "nama": str(b.get("nama", "Item")), "ikon_path": str(b.get("ikon", "")), "scene_path": str(b.get("scene_path", ""))}, int(d["jum"]))
			_hantar_inventori(id)
			_simpan_fabricator_pemain()
			_hantar_fabricator_pemain_state(s)
			return
		for b in r.get("bahan", []):
			var id_b := str(b.get("id", ""))
			var jum := int(b.get("kuantiti", 1)) * perlu_beg
			if jum <= 0:
				continue
			_masukkan_hasil_smelter(s, {"id": id_b, "nama": str(b.get("nama", "Item")), "ikon": str(b.get("ikon", "")), "scene_path": str(b.get("scene_path", "")), "kuantiti": jum})
		s["jumlah"] = dapat
		s["baki"] = dapat
		s["unit_selesai"] = 0
		s["masa"] = 0.0
		if not _mula_unit_fabricator(s):
			s["baki"] = 0
			s["jumlah"] = 0
			s["sedang"] = false
		_skill_catat_klien(id, "craft", dapat)
		_hantar_inventori(id)
		_simpan_fabricator_pemain()
		_hantar_fabricator_pemain_state(s)
		return
	_hantar_fabricator_pemain_state_kepada(id, s)

func _fabricator_bina(id: int, data: Dictionary) -> void:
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
	for p in _plan_fabricator:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			ada_plan = true
			break
	if not ada_plan:
		_hantar(id, {"type": "ralat", "mesej": "plan tiada"})
		return
	for s in _fabricator_pemain:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			_hantar(id, {"type": "ralat", "mesej": "tempat diduduki"})
			return
	for s in _fabricator_neutral:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			_hantar(id, {"type": "ralat", "mesej": "tempat diduduki"})
			return
	var kos: Array = FabricatorActualRef.kos_bina_data()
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
	var scene := load("res://scene/level_3/build_system/fabricator/Fabricator_Actual.tscn") as PackedScene
	if scene == null:
		for d in kos:
			_inventori_tambah(email, d, int(d["jumlah"]))
		_hantar_inventori(id)
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var fab := scene.instantiate() as Node2D
	induk.add_child(fab)
	fab.global_position = pos
	fab.rotation = deg_to_rad(float(rotasi))
	JADUAL.sedia_actual(fab)
	fab.set_meta("server_spawned", true)
	var hp_maks := RepairStrukturRef.hp_maks(fab)
	fab.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	fab.set_meta(RepairStrukturRef.KUNCI_MAKS, hp_maks)
	var i := 0
	while i < _plan_fabricator.size():
		if Vector2(float(_plan_fabricator[i]["x"]), float(_plan_fabricator[i]["y"])).distance_to(pos) <= 8.0:
			_plan_fabricator.remove_at(i)
		else:
			i += 1
	_simpan_fabricator_plan()
	var entry_fab := {"x": pos.x, "y": pos.y, "hp": hp_maks, "craft": _fabricator_pemain_default(), "rot": rotasi}
	_fabricator_pemain_bersihkan(entry_fab)
	_fabricator_pemain.append(entry_fab)
	_simpan_fabricator_pemain()
	_hantar_inventori(id)
	for kid in _klien.keys():
		var cid := int(kid)
		if _klien[cid].get("siap", false):
			_hantar(cid, {"type": "kesan", "kesan": "fabricator_bina", "x": pos.x, "y": pos.y, "hp": hp_maks, "rot": rotasi})
			_hantar(cid, {"type": "kesan", "kesan": "fabricator_plan_hapus", "x": pos.x, "y": pos.y, "rot": rotasi})
	_hantar_fabricator_pemain_state(entry_fab)

func _fabricator_repair(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var fab: Node = null
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if not bool(n.get_meta("server_spawned", false)):
				continue
			if str(n.get("nama_stesen")) != "Fabricator":
				continue
			if (n as Node2D).global_position.distance_to(pos) <= 8.0:
				fab = n
				break
	if fab == null:
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((fab as Node2D).global_position) > 200.0:
			return
	if not RepairStrukturRef.rosak(fab):
		return
	var kos := RepairStrukturRef.kos_repair(fab, _faktor_repair_struktur_email(email))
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
	var hp_maks := RepairStrukturRef.hp_maks(fab)
	fab.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	for s in _fabricator_pemain:
		if Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to(pos) <= 8.0:
			s["hp"] = hp_maks
	_simpan_fabricator_pemain()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "fabricator_hp", "x": pos.x, "y": pos.y, "hp": hp_maks})

func _fabricator_demolish(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var fab: Node = null
	var tanpa_meta := false
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if str(n.get("nama_stesen")) != "Fabricator":
				continue
			if (n as Node2D).global_position.distance_to(pos) > 8.0:
				continue
			if not bool(n.get_meta("server_spawned", false)):
				tanpa_meta = true
				continue
			fab = n
			break
	if fab == null:
		_hantar(id, {"type": "ralat", "mesej": "bukan struktur server" if tanpa_meta else "nod tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((fab as Node2D).global_position) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var damaged := RepairStrukturRef.rosak(fab)
	if not damaged:
		var kos := FabricatorActualRef.kos_bina_data()
		for bahan in kos:
			var item := {
				"id": str(bahan.get("id", "")),
				"nama": str(bahan.get("nama", "")),
				"ikon_path": str(bahan.get("ikon_path", "")),
				"scene_path": str(bahan.get("scene_path", "")),
			}
			_inventori_tambah(email, item, int(bahan.get("jumlah", 0)))
	PowerGrid.nyahdaftar_perabot(fab)
	var spos := (fab as Node2D).global_position
	var state_drop := _fabricator_pemain_cari(spos)
	if not state_drop.is_empty() and typeof(state_drop.get("hasil", null)) == TYPE_ARRAY:
		_beg_spawn(spos, state_drop.get("hasil", []))
	fab.queue_free()
	var i := 0
	while i < _fabricator_pemain.size():
		if Vector2(float(_fabricator_pemain[i]["x"]), float(_fabricator_pemain[i]["y"])).distance_to(spos) <= 8.0:
			_fabricator_pemain.remove_at(i)
		else:
			i += 1
	_simpan_fabricator_pemain()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "fabricator_hapus", "x": spos.x, "y": spos.y, "rosak": damaged})
	PowerGrid.tanda_kotor_semua("fabricator_demolish")

## Hook Repair/Scrap item: guna state Fabricator di posisi pemain dan
## simpan hasil scrap ke slot output kongsi (hasil craft) Fabricator itu.
func _dur_fabricator_di(pos: Vector2) -> Dictionary:
	var sn := _fabricator_neutral_cari(pos)
	if not sn.is_empty():
		return sn
	return _fabricator_pemain_cari(pos)

func _dur_fabricator_tambah_output(keadaan: Dictionary, produk: Dictionary) -> bool:
	return _masukkan_hasil_smelter(keadaan, produk)

func _dur_fabricator_simpan() -> void:
	_simpan_fabricator_pemain()

func _dur_fabricator_hantar_state(keadaan: Dictionary) -> void:
	_hantar_fabricator_pemain_state(keadaan)

func _bunyi_siap_fabricator(pos: Vector2) -> void:
	siar_bunyi("dapat_item", pos, -4.0, 1.0, true)

func _fabricator_aksi(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	if data.has("x") and data.has("y"):
		var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
		var sn := _fabricator_neutral_cari(pos)
		if not sn.is_empty():
			_fabricator_pemain_aksi(id, data, pos, sn, email)
			return
		var s := _fabricator_pemain_cari(pos)
		if not s.is_empty():
			_fabricator_pemain_aksi(id, data, pos, s, email)
			return
	_hantar(id, {"type": "ralat", "mesej": "fabrikator tiada"})

