extends "res://server/server_fabricator.gd"

## Modul kitchen server: plan, bina, baiki, roboh, aksi dan craft kitchen pemain.

const KitchenActualRef := preload("res://scene/level_3/build_system/kitchen_table/kitchen_table_actual.gd")
const FAIL_KITCHEN_PEMAIN := "user://kitchen_pemain_state.json"
const FAIL_KITCHEN_PLAN := "user://kitchen_plan_state.json"
const FAIL_KITCHEN_NEUTRAL := "user://kitchen_neutral.json"
# Indeks KITCHEN_RESIPI yang dibenarkan untuk Kitchen neutral: Cooked Fish sahaja.
const KITCHEN_NEUTRAL_RESIPI: Array = [4]
var _kitchen_pemain: Array = [] # Array of {x, y, hp, craft}
var _kitchen_neutral: Array = [] # Stesen neutral peta: {x, y, hp, neutral, id, craft}
var _plan_kitchen: Array = [] # Array of {x, y}

func _muat_kitchen_pemain() -> void:
	_kitchen_pemain.clear()
	if not FileAccess.file_exists(FAIL_KITCHEN_PEMAIN):
		return
	var f := FileAccess.open(FAIL_KITCHEN_PEMAIN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var scene := load("res://scene/level_3/build_system/kitchen_table/KitchenTable_Actual.tscn") as PackedScene
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		var hp_val := int(e.get("hp", RepairStrukturRef.HP_LALAI))
		var rot_val := int(e.get("rot", 0))
		var entry := {"x": pos.x, "y": pos.y, "hp": hp_val, "craft": _kitchen_pemain_default(), "rot": rot_val}
		if typeof(e.get("craft", null)) == TYPE_DICTIONARY:
			entry["craft"] = (e.get("craft", {}) as Dictionary).duplicate(true)
		_kitchen_pemain_bersihkan(entry)
		_kitchen_pemain.append(entry)
		if scene == null or induk == null:
			continue
		var kc := scene.instantiate() as Node2D
		induk.add_child(kc)
		kc.global_position = pos
		kc.rotation = deg_to_rad(float(rot_val))
		JADUAL.sedia_actual(kc)
		kc.set_meta("server_spawned", true)
		kc.set_meta(RepairStrukturRef.KUNCI_HP, hp_val)
		var hpmax := RepairStrukturRef.hp_maks(kc)
		if hpmax < 1:
			hpmax = RepairStrukturRef.HP_LALAI
		if hp_val > hpmax:
			hpmax = hp_val
		kc.set_meta(RepairStrukturRef.KUNCI_MAKS, hpmax)
	print("[Server] %d kitchen pemain dimuatkan" % _kitchen_pemain.size())

func _muat_kitchen_neutral() -> void:
	_kitchen_neutral.clear()
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var simpan: Dictionary = {}
	if FileAccess.file_exists(FAIL_KITCHEN_NEUTRAL):
		var f := FileAccess.open(FAIL_KITCHEN_NEUTRAL, FileAccess.READ)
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
		if str(n.get("nama_stesen")) != "Kitchen":
			continue
		var pos: Vector2 = (n as Node2D).global_position
		var craft: Dictionary = _kitchen_pemain_default()
		craft["resipi"] = KITCHEN_NEUTRAL_RESIPI[0]
		var tersimpan = simpan.get(str(n.name), {})
		if typeof(tersimpan) == TYPE_DICTIONARY and typeof(tersimpan.get("craft", null)) == TYPE_DICTIONARY:
			craft = (tersimpan.get("craft", {}) as Dictionary).duplicate(true)
		var entry := {"x": pos.x, "y": pos.y, "hp": RepairStrukturRef.HP_LALAI, "neutral": true, "id": str(n.name), "craft": craft}
		_kitchen_pemain_bersihkan(entry)
		_kitchen_neutral.append(entry)
	print("[Server] %d kitchen neutral dimuatkan" % _kitchen_neutral.size())

func _simpan_kitchen_neutral() -> void:
	var senarai: Array = []
	for s in _kitchen_neutral:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		_kitchen_pemain_bersihkan(s)
		senarai.append({"id": str(s.get("id", "")), "craft": (s.get("craft", _kitchen_pemain_default()) as Dictionary).duplicate(true)})
	var f := FileAccess.open(FAIL_KITCHEN_NEUTRAL, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(senarai))
	f.close()

func _kitchen_neutral_cari(pos: Vector2) -> Dictionary:
	for s in _kitchen_neutral:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		if Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to(pos) <= 8.0:
			return s
	return {}

func _simpan_kitchen_pemain() -> void:
	_simpan_kitchen_neutral()
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var senarai: Array = []
	var craft_map: Dictionary = {}
	for se in _kitchen_pemain:
		if typeof(se) != TYPE_DICTIONARY:
			continue
		_kitchen_pemain_bersihkan(se)
		var k := "%.1f,%.1f" % [float(se.get("x", 0.0)), float(se.get("y", 0.0))]
		craft_map[k] = (se.get("craft", _kitchen_pemain_default()) as Dictionary).duplicate(true)
	for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if n.is_queued_for_deletion():
			continue
		if str(n.get("nama_stesen")) != "Kitchen":
			continue
		var hp_val := int(n.get_meta(RepairStrukturRef.KUNCI_HP, RepairStrukturRef.HP_LALAI))
		var k2 := "%.1f,%.1f" % [(n as Node2D).global_position.x, (n as Node2D).global_position.y]
		var craft: Dictionary = craft_map.get(k2, _kitchen_pemain_default())
		senarai.append({"x": (n as Node2D).global_position.x, "y": (n as Node2D).global_position.y, "hp": hp_val, "craft": craft, "rot": JADUAL.rotasi_nod(n)})
	var f := FileAccess.open(FAIL_KITCHEN_PEMAIN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(senarai))
	f.close()

func _muat_kitchen_plan() -> void:
	_plan_kitchen.clear()
	if not FileAccess.file_exists(FAIL_KITCHEN_PLAN):
		return
	var f := FileAccess.open(FAIL_KITCHEN_PLAN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		_plan_kitchen.append({"x": float(e.get("x", 0.0)), "y": float(e.get("y", 0.0))})

func _simpan_kitchen_plan() -> void:
	var f := FileAccess.open(FAIL_KITCHEN_PLAN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_plan_kitchen))
	f.close()

func _kitchen_plan(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for p in _plan_kitchen:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			return
	_plan_kitchen.append({"x": pos.x, "y": pos.y})
	_simpan_kitchen_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "kitchen_plan", "x": pos.x, "y": pos.y})
	siar_bunyi("rancang_ok", pos, -7.0, 1.0, true, id)

func _kitchen_plan_hapus(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var i := 0
	while i < _plan_kitchen.size():
		if Vector2(float(_plan_kitchen[i]["x"]), float(_plan_kitchen[i]["y"])).distance_to(pos) <= 8.0:
			_plan_kitchen.remove_at(i)
		else:
			i += 1
	_simpan_kitchen_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "kitchen_plan_hapus", "x": pos.x, "y": pos.y})

func _kitchen_pemain_cari(pos: Vector2) -> Dictionary:
	for s in _kitchen_pemain:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		if Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to(pos) <= 8.0:
			return s
	return {}

func _kitchen_pemain_default() -> Dictionary:
	return {"resipi": 0, "kuantiti": 1, "sedang": false, "berhenti": false, "baki": 0, "jumlah": 0, "unit_selesai": 0, "masa": 0.0, "hasil": []}

func _kitchen_pemain_bersihkan(s: Dictionary) -> void:
	if typeof(s.get("craft", null)) == TYPE_DICTIONARY:
		for k in (s.get("craft", {}) as Dictionary).keys():
			if not s.has(k) or (k == "hasil" and typeof(s.get(k, null)) != TYPE_ARRAY):
				s[k] = (s.get("craft", {}) as Dictionary)[k]
	var def := _kitchen_pemain_default()
	for k in def.keys():
		if not s.has(k):
			s[k] = def[k]
	if not s.has("has_power"):
		s["has_power"] = true
	var r: int = _kitchen_resipi_sah(int(s.get("resipi", 0)))
	if bool(s.get("neutral", false)) and not KITCHEN_NEUTRAL_RESIPI.has(r):
		r = int(KITCHEN_NEUTRAL_RESIPI[0])
	s["resipi"] = r
	s["kuantiti"] = clampi(int(s.get("kuantiti", 1)), 1, 99)
	s["sedang"] = bool(s.get("sedang", false))
	s["berhenti"] = bool(s.get("berhenti", false))
	s["baki"] = maxi(0, int(s.get("baki", 0)))
	s["jumlah"] = maxi(0, int(s.get("jumlah", 0)))
	s["unit_selesai"] = maxi(0, int(s.get("unit_selesai", 0)))
	s["masa"] = clampf(float(s.get("masa", 0.0)), 0.0, MASA_LEBUR_KITCHEN)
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
			var timer_item: bool = StatusPemainRef.adalah_makanan_bertimer(id)
			var sedia := false
			for g in hasil:
				if str(g.get("id", "")) == id:
					var masa_aktif: Array = []
					if timer_item:
						masa_aktif = StatusPemainRef.salin_tamat(e, k2)
					g["kuantiti"] = int(g.get("kuantiti", 0)) + k2
					StatusPemainRef.tambah_tamat(g, k2, masa_aktif, -1.0, true)
					sedia = true
					break
			if not sedia and hasil.size() < SAIZ_SLOT_SMELTER:
				var entri_hasil := {"id": id, "nama": EquipAurora.nama_kanonik(id, str(e.get("nama", "Item"))), "ikon": str(e.get("ikon", "")), "scene_path": str(e.get("scene_path", "")), "kuantiti": k2}
				if timer_item:
					StatusPemainRef.muat_tamat_berhenti(entri_hasil, e)
				hasil.append(entri_hasil)
	s["hasil"] = hasil
	if not bool(s.get("sedang", false)):
		s["baki"] = 0
		s["jumlah"] = 0
		s["unit_selesai"] = 0
		s["masa"] = 0.0
	var craft := _kitchen_pemain_default()
	for k in craft.keys():
		craft[k] = s.get(k, craft[k])
	s["craft"] = craft

func _kitchen_pemain_data(s: Dictionary) -> Dictionary:
	_kitchen_pemain_bersihkan(s)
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
	var masa: float = clampf(float(s.get("masa", 0.0)), 0.0, MASA_LEBUR_KITCHEN)
	keadaan["progres"] = clampf(masa / MASA_LEBUR_KITCHEN, 0.0, 1.0)
	return {"type": "kesan", "kesan": "kitchen_state", "x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)), "keadaan": keadaan}

func _hantar_kitchen_pemain_state(s: Dictionary) -> void:
	var data := _kitchen_pemain_data(s)
	for id in _klien.keys():
		if _klien[id].get("siap", false):
			_hantar(int(id), data)

func _hantar_kitchen_pemain_state_kepada(id: int, s: Dictionary) -> void:
	_hantar(id, _kitchen_pemain_data(s))

func _kitchen_pemain_nod(s: Dictionary) -> Node2D:
	if _dunia == null or not is_instance_valid(_dunia):
		return null
	var pos := Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0)))
	for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if str(n.get("nama_stesen")) != "Kitchen":
			continue
		if (n as Node2D).global_position.distance_to(pos) <= 8.0:
			return n as Node2D
	return null

func _kitchen_pemain_ada_kuasa(s: Dictionary) -> bool:
	var nod := _kitchen_pemain_nod(s)
	if nod == null:
		return true
	if "has_power" in nod:
		return bool(nod.has_power)
	return true

func _tick_kitchen_pemain(delta: float) -> void:
	if _dunia != null and is_instance_valid(_dunia):
		PowerGrid.proses(_dunia.get_tree())
	var ada_perubahan := false
	var ada_sedang := false
	var pos_siap: Array[Vector2] = []
	var semua_state: Array = []
	for s in _kitchen_pemain:
		semua_state.append(s)
	for s in _kitchen_neutral:
		semua_state.append(s)
	for s in semua_state:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		_kitchen_pemain_bersihkan(s)
		if bool(s.get("sedang", false)) and not _kitchen_pemain_ada_kuasa(s):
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
		var resipi: Dictionary = KITCHEN_RESIPI[_kitchen_resipi_sah(int(s.get("resipi", 0)))]
		var masa_lalu: float = float(s.get("masa", 0.0)) + delta * MASA_LEBUR_KITCHEN_KADAR
		while masa_lalu >= MASA_LEBUR_KITCHEN and bool(s.get("sedang", false)):
			masa_lalu -= MASA_LEBUR_KITCHEN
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
			# Satu bunyi siap bagi setiap unit (termasuk Kitchen neutral).
			pos_siap.append(Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))))
			if int(s["baki"]) > 0:
				if bool(s.get("berhenti", false)):
					s["baki"] = 0
				elif _mula_unit_kitchen(s):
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
			s["masa"] = clampf(masa_lalu, 0.0, MASA_LEBUR_KITCHEN)
			ada_sedang = true
		else:
			s["masa"] = 0.0
	for s in semua_state:
		if typeof(s) == TYPE_DICTIONARY:
			s["has_power"] = _kitchen_pemain_ada_kuasa(s)
			_kitchen_pemain_bersihkan(s)
	var perlu_simpan := ada_perubahan
	if ada_sedang:
		_masa_simpan_craft += delta
		if _masa_simpan_craft >= 1.0:
			_masa_simpan_craft = 0.0
			perlu_simpan = true
	else:
		_masa_simpan_craft = 0.0
	if perlu_simpan:
		_simpan_kitchen_pemain()
	if ada_perubahan:
		for s in semua_state:
			if typeof(s) == TYPE_DICTIONARY:
				_hantar_kitchen_pemain_state(s)
	for pos in pos_siap:
		siar_bunyi("dapat_item", pos, -4.0, 1.0, true)

func _kitchen_pemain_aksi(id: int, data: Dictionary, pos: Vector2, s: Dictionary, email: String) -> void:
	_kitchen_pemain_bersihkan(s)
	var aksi := str(data.get("aksi", ""))
	if aksi == "sync":
		_hantar_kitchen_pemain_state_kepada(id, s)
		return
	var resipi_mentah: int = int(data.get("resipi", s.get("resipi", 0)))
	var resipi: int = _kitchen_resipi_sah(resipi_mentah)
	if (aksi == "pilih_resipi" or aksi == "kuantiti" or aksi == "craft") \
			and bool(s.get("neutral", false)) and not KITCHEN_NEUTRAL_RESIPI.has(resipi_mentah):
		_hantar_kitchen_pemain_state_kepada(id, s)
		return
	if aksi == "pilih_resipi" or aksi == "kuantiti":
		if not bool(s.get("sedang", false)):
			if resipi != int(s.get("resipi", 0)):
				s["resipi"] = resipi
				s["kuantiti"] = 1
			if aksi == "kuantiti":
				s["kuantiti"] = clampi(int(data.get("kuantiti", s.get("kuantiti", 1))), 1, 99)
		_simpan_kitchen_pemain()
		_hantar_kitchen_pemain_state(s)
		return
	if aksi == "cancel":
		if bool(s.get("sedang", false)) and not bool(s.get("berhenti", false)):
			s["berhenti"] = true
		_simpan_kitchen_pemain()
		_hantar_kitchen_pemain_state(s)
		return
	if aksi == "ambil":
		var id_ambil := str(data.get("id", ""))
		var hasil: Array = s.get("hasil", [])
		for i in hasil.size():
			var e = hasil[i]
			if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != id_ambil:
				continue
			var banyak := int(e.get("kuantiti", 0))
			var masa_ambil := StatusPemainRef.salin_tamat(e, banyak)
			hasil.remove_at(i)
			s["hasil"] = hasil
			if banyak > 0:
				_inventori_tambah(email, {"id": id_ambil, "nama": str(e.get("nama", "Item")), "ikon_path": str(e.get("ikon", "")), "scene_path": str(e.get("scene_path", "")), "masa_tamat": masa_ambil}, banyak)
				_hantar_inventori(id)
		_simpan_kitchen_pemain()
		_hantar_kitchen_pemain_state(s)
		return
	if aksi == "craft":
		if bool(s.get("sedang", false)):
			return
		if resipi != int(s.get("resipi", 0)):
			s["resipi"] = resipi
			s["kuantiti"] = 1
		if not _kitchen_pemain_ada_kuasa(s):
			_simpan_kitchen_pemain()
			_hantar_kitchen_pemain_state(s)
			return
		var minta: int = clampi(int(data.get("kuantiti", s.get("kuantiti", 1))), 1, 99)
		s["kuantiti"] = minta
		var r: Dictionary = KITCHEN_RESIPI[resipi]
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
			_simpan_kitchen_pemain()
			_hantar_kitchen_pemain_state(s)
			return
		var perlu_beg: int = maxi(0, dapat - unit_kotak)
		var semua_cukup := true
		for b in r.get("bahan", []):
			if _stok_inventori(email, str(b.get("id", ""))) < int(b.get("kuantiti", 1)) * perlu_beg:
				semua_cukup = false
				break
		if not semua_cukup:
			_hantar_inventori(id)
			_simpan_kitchen_pemain()
			_hantar_kitchen_pemain_state(s)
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
			_simpan_kitchen_pemain()
			_hantar_kitchen_pemain_state(s)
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
		if not _mula_unit_kitchen(s):
			s["baki"] = 0
			s["jumlah"] = 0
			s["sedang"] = false
		var keluaran_skill: Array = r.get("keluaran", [])
		var id_keluar_skill := str(keluaran_skill[0].get("id", "")) if not keluaran_skill.is_empty() and typeof(keluaran_skill[0]) == TYPE_DICTIONARY else ""
		_skill_catat_klien(id, "cook", dapat, "protein_drink" if id_keluar_skill == "item_0012" else "")
		_hantar_inventori(id)
		_simpan_kitchen_pemain()
		_hantar_kitchen_pemain_state(s)
		return
	_hantar_kitchen_pemain_state_kepada(id, s)

func _kitchen_bina(id: int, data: Dictionary) -> void:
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
	for p in _plan_kitchen:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= 8.0:
			ada_plan = true
			break
	if not ada_plan:
		_hantar(id, {"type": "ralat", "mesej": "plan tiada"})
		return
	for s in _kitchen_pemain:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			_hantar(id, {"type": "ralat", "mesej": "tempat diduduki"})
			return
	for s in _kitchen_neutral:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			_hantar(id, {"type": "ralat", "mesej": "tempat diduduki"})
			return
	var kos: Array = KitchenActualRef.kos_bina_data()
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
	var scene := load("res://scene/level_3/build_system/kitchen_table/KitchenTable_Actual.tscn") as PackedScene
	if scene == null:
		for d in kos:
			_inventori_tambah(email, d, int(d["jumlah"]))
		_hantar_inventori(id)
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var kc := scene.instantiate() as Node2D
	induk.add_child(kc)
	kc.global_position = pos
	kc.rotation = deg_to_rad(float(rotasi))
	JADUAL.sedia_actual(kc)
	kc.set_meta("server_spawned", true)
	var hp_maks := RepairStrukturRef.hp_maks(kc)
	kc.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	kc.set_meta(RepairStrukturRef.KUNCI_MAKS, hp_maks)
	var i := 0
	while i < _plan_kitchen.size():
		if Vector2(float(_plan_kitchen[i]["x"]), float(_plan_kitchen[i]["y"])).distance_to(pos) <= 8.0:
			_plan_kitchen.remove_at(i)
		else:
			i += 1
	_simpan_kitchen_plan()
	var entry_kc := {"x": pos.x, "y": pos.y, "hp": hp_maks, "craft": _kitchen_pemain_default(), "rot": rotasi}
	_kitchen_pemain_bersihkan(entry_kc)
	_kitchen_pemain.append(entry_kc)
	_simpan_kitchen_pemain()
	_hantar_inventori(id)
	for kid in _klien.keys():
		var cid := int(kid)
		if _klien[cid].get("siap", false):
			_hantar(cid, {"type": "kesan", "kesan": "kitchen_bina", "x": pos.x, "y": pos.y, "hp": hp_maks, "rot": rotasi})
			_hantar(cid, {"type": "kesan", "kesan": "kitchen_plan_hapus", "x": pos.x, "y": pos.y, "rot": rotasi})
	_hantar_kitchen_pemain_state(entry_kc)

func _kitchen_repair(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var kc: Node = null
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if not bool(n.get_meta("server_spawned", false)):
				continue
			if str(n.get("nama_stesen")) != "Kitchen":
				continue
			if (n as Node2D).global_position.distance_to(pos) <= 8.0:
				kc = n
				break
	if kc == null:
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((kc as Node2D).global_position) > 200.0:
			return
	if not RepairStrukturRef.rosak(kc):
		return
	var kos := RepairStrukturRef.kos_repair(kc, _faktor_repair_struktur_email(email))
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
	var hp_maks := RepairStrukturRef.hp_maks(kc)
	kc.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	for s in _kitchen_pemain:
		if Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to(pos) <= 8.0:
			s["hp"] = hp_maks
	_simpan_kitchen_pemain()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "kitchen_hp", "x": pos.x, "y": pos.y, "hp": hp_maks})

func _kitchen_demolish(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var kc: Node = null
	var tanpa_meta := false
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if str(n.get("nama_stesen")) != "Kitchen":
				continue
			if (n as Node2D).global_position.distance_to(pos) > 8.0:
				continue
			if not bool(n.get_meta("server_spawned", false)):
				tanpa_meta = true
				continue
			kc = n
			break
	if kc == null:
		_hantar(id, {"type": "ralat", "mesej": "bukan struktur server" if tanpa_meta else "nod tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((kc as Node2D).global_position) > 200.0:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var damaged := RepairStrukturRef.rosak(kc)
	if not damaged:
		var kos := KitchenActualRef.kos_bina_data()
		for bahan in kos:
			var item := {
				"id": str(bahan.get("id", "")),
				"nama": str(bahan.get("nama", "")),
				"ikon_path": str(bahan.get("ikon_path", "")),
				"scene_path": str(bahan.get("scene_path", "")),
			}
			_inventori_tambah(email, item, int(bahan.get("jumlah", 0)))
	PowerGrid.nyahdaftar_perabot(kc)
	var spos := (kc as Node2D).global_position
	var state_drop := _kitchen_pemain_cari(spos)
	if not state_drop.is_empty() and typeof(state_drop.get("hasil", null)) == TYPE_ARRAY:
		_beg_spawn(spos, state_drop.get("hasil", []))
	kc.queue_free()
	var i := 0
	while i < _kitchen_pemain.size():
		if Vector2(float(_kitchen_pemain[i]["x"]), float(_kitchen_pemain[i]["y"])).distance_to(spos) <= 8.0:
			_kitchen_pemain.remove_at(i)
		else:
			i += 1
	_simpan_kitchen_pemain()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "kitchen_hapus", "x": spos.x, "y": spos.y, "rosak": damaged, "email": email})
	PowerGrid.tanda_kotor_semua("kitchen_demolish")

func _kitchen_aksi(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	if data.has("x") and data.has("y"):
		var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
		var sn := _kitchen_neutral_cari(pos)
		if not sn.is_empty():
			_kitchen_pemain_aksi(id, data, pos, sn, email)
			return
		var s := _kitchen_pemain_cari(pos)
		if not s.is_empty():
			_kitchen_pemain_aksi(id, data, pos, s, email)
			return
	_hantar(id, {"type": "ralat", "mesej": "kitchen tiada"})

func _kitchen_set_hp(pos: Vector2, hp: int) -> void:
	for s in _kitchen_pemain:
		if Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= 8.0:
			s["hp"] = hp
	var kc := _kitchen_pemain_nod({"x": pos.x, "y": pos.y})
	if kc != null:
		kc.set_meta(RepairStrukturRef.KUNCI_HP, hp)
	_simpan_kitchen_pemain()
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "kitchen_hp", "x": pos.x, "y": pos.y, "hp": hp})

func _kitchen_hancur_server(pos: Vector2) -> void:
	var nod: Node = null
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if not bool(n.get_meta("server_spawned", false)):
				continue
			if str(n.get("nama_stesen")) != "Kitchen":
				continue
			if (n as Node2D).global_position.distance_to(pos) <= 8.0:
				nod = n
				break
	var state_drop := _kitchen_pemain_cari(pos)
	if not state_drop.is_empty() and typeof(state_drop.get("hasil", null)) == TYPE_ARRAY:
		_beg_spawn(pos, state_drop.get("hasil", []))
	if nod != null:
		PowerGrid.nyahdaftar_perabot(nod)
		if not nod.is_queued_for_deletion():
			nod.queue_free()
	var i := 0
	while i < _kitchen_pemain.size():
		if Vector2(float(_kitchen_pemain[i]["x"]), float(_kitchen_pemain[i]["y"])).distance_to(pos) <= 8.0:
			_kitchen_pemain.remove_at(i)
		else:
			i += 1
	_simpan_kitchen_pemain()
	PowerGrid.tanda_kotor_semua("kitchen_hancur")
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "kitchen_hapus", "x": pos.x, "y": pos.y, "rosak": true})

