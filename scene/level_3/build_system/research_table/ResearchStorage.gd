extends RefCounted

## Logik penyelidikan "Storage Access" (single player, Fasa 1).
## Satu projek sahaja, 120 saat, bahan diambil dari beg/Storage dalam zon
## bina yang sama (melalui BahanBinaan). State disimpan dalam save perabot.

const PowerGridRef := preload("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")

const ID_UNLOCK := "storage_access"
const ID_BEE_HIVE := "bee_hive"
const NAMA := "Storage Access"
const MASA := 120.0

## Bahan ikut konvensyen perabot SP lain (id, nama, ikon, scene, jumlah).
const KOS: Array[Dictionary] = [
	{
		"id": "item_0009",
		"nama": "Steel",
		"ikon_path": "res://scene/Item/0009Steel/Image_steel.png",
		"scene_path": "res://scene/Item/0009Steel/Steel.tscn",
		"diperlukan": 4,
	},
	{
		"id": "item_0003",
		"nama": "Raw Silica",
		"ikon_path": "res://scene/Item/0003RawSilica/Image_495.png",
		"scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn",
		"diperlukan": 2,
	},
]

static func _def_pekerja() -> Array:
	var hasil: Array = []
	hasil.append({"id": "bee_worker_amber", "nama": "Amber Bee Worker", "koloni": "amber", "ikon_path": "res://scene/Item/0019AmberBeeHead/Image_amber_bee_head.png", "masa": MASA, "kos": [
			{"id": "item_0019", "nama": "Amber Bee Head", "ikon_path": "res://scene/Item/0019AmberBeeHead/Image_amber_bee_head.png", "scene_path": "res://scene/Item/0019AmberBeeHead/0019AmberBeeHead.tscn", "diperlukan": 2},
			{"id": "item_0020", "nama": "Amber Bee Body", "ikon_path": "res://scene/Item/0020AmberBeeBody/Image_amber_bee_body.png", "scene_path": "res://scene/Item/0020AmberBeeBody/0020AmberBeeBody.tscn", "diperlukan": 2},
			{"id": "item_0021", "nama": "Amber Bee Leg", "ikon_path": "res://scene/Item/0021AmberBeeLeg/Image_amber_bee_leg.png", "scene_path": "res://scene/Item/0021AmberBeeLeg/0021AmberBeeLeg.tscn", "diperlukan": 3},
			{"id": "item_0022", "nama": "Amber Bee Wing", "ikon_path": "res://scene/Item/0022AmberBeeWing/Image_amber_bee_wing.png", "scene_path": "res://scene/Item/0022AmberBeeWing/0022AmberBeeWing.tscn", "diperlukan": 2},
	]})
	hasil.append({"id": "bee_worker_nila", "nama": "Nila Bee Worker", "koloni": "nila", "ikon_path": "res://scene/Item/0023NilaBeeHead/Image_nila_bee_head.png", "masa": MASA, "kos": [
			{"id": "item_0023", "nama": "Nila Bee Head", "ikon_path": "res://scene/Item/0023NilaBeeHead/Image_nila_bee_head.png", "scene_path": "res://scene/Item/0023NilaBeeHead/0023NilaBeeHead.tscn", "diperlukan": 2},
			{"id": "item_0024", "nama": "Nila Bee Body", "ikon_path": "res://scene/Item/0024NilaBeeBody/Image_nila_bee_body.png", "scene_path": "res://scene/Item/0024NilaBeeBody/0024NilaBeeBody.tscn", "diperlukan": 2},
			{"id": "item_0025", "nama": "Nila Bee Leg", "ikon_path": "res://scene/Item/0025NilaBeeLeg/Image_nila_bee_leg.png", "scene_path": "res://scene/Item/0025NilaBeeLeg/0025NilaBeeLeg.tscn", "diperlukan": 3},
			{"id": "item_0026", "nama": "Nila Bee Wing", "ikon_path": "res://scene/Item/0026NilaBeeWing/Image_nila_bee_wing.png", "scene_path": "res://scene/Item/0026NilaBeeWing/0026NilaBeeWing.tscn", "diperlukan": 2},
	]})
	hasil.append({"id": "bee_worker_magma", "nama": "Magma Bee Worker", "koloni": "magma", "ikon_path": "res://scene/Item/0027MagmaBeeHead/Image_magma_bee_head.png", "masa": MASA, "kos": [
			{"id": "item_0027", "nama": "Magma Bee Head", "ikon_path": "res://scene/Item/0027MagmaBeeHead/Image_magma_bee_head.png", "scene_path": "res://scene/Item/0027MagmaBeeHead/0027MagmaBeeHead.tscn", "diperlukan": 2},
			{"id": "item_0028", "nama": "Magma Bee Body", "ikon_path": "res://scene/Item/0028MagmaBeeBody/Image_magma_bee_body.png", "scene_path": "res://scene/Item/0028MagmaBeeBody/0028MagmaBeeBody.tscn", "diperlukan": 2},
			{"id": "item_0029", "nama": "Magma Bee Leg", "ikon_path": "res://scene/Item/0029MagmaBeeLeg/Image_magma_bee_leg.png", "scene_path": "res://scene/Item/0029MagmaBeeLeg/0029MagmaBeeLeg.tscn", "diperlukan": 3},
			{"id": "item_0030", "nama": "Magma Bee Wing", "ikon_path": "res://scene/Item/0030MagmaBeeWing/Image_magma_bee_wing.png", "scene_path": "res://scene/Item/0030MagmaBeeWing/0030MagmaBeeWing.tscn", "diperlukan": 2},
	]})
	return hasil

static func _def_bee_hive() -> Array:
	var hasil: Array = []
	hasil.append({"id": ID_BEE_HIVE, "nama": "Bee Hive", "ikon_path": "res://scene/level_3/build_system/BeeHive/BeeHive.svg", "masa": MASA, "kos": [
			{"id": "item_0019", "nama": "Amber Bee Head", "ikon_path": "res://scene/Item/0019AmberBeeHead/Image_amber_bee_head.png", "scene_path": "res://scene/Item/0019AmberBeeHead/0019AmberBeeHead.tscn", "diperlukan": 1},
			{"id": "item_0020", "nama": "Amber Bee Body", "ikon_path": "res://scene/Item/0020AmberBeeBody/Image_amber_bee_body.png", "scene_path": "res://scene/Item/0020AmberBeeBody/0020AmberBeeBody.tscn", "diperlukan": 1},
			{"id": "item_0009", "nama": "Steel", "ikon_path": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn", "diperlukan": 2},
			{"id": "item_0003", "nama": "Raw Silica", "ikon_path": "res://scene/Item/0003RawSilica/Image_495.png", "scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn", "diperlukan": 2},
	]})
	return hasil

static func semua_projek() -> Array:
	var hasil: Array = _def_pekerja()
	hasil.append_array(_def_bee_hive())
	return hasil

static func maklumat_projek(id: String) -> Dictionary:
	for d in semua_projek():
		if str(d.get("id", "")) == id:
			return d
	return {}

static func projek_pekerja() -> Array:
	return _def_pekerja()

## Unlock yang sudah aktif dalam sesi ini (SP: state meja, MP: payload server).
static var _unlock_sesi: Dictionary = {}

static func tambah_unlock_sesi(ids) -> void:
	if typeof(ids) != TYPE_ARRAY:
		return
	for x in ids:
		var id := str(x)
		if id_projek_sah(id):
			_unlock_sesi[id] = true

static func tambah_unlock_daripada_state(state: Dictionary) -> void:
	tambah_unlock_sesi(state.get("unlock", []))

static func ada_unlock_sesi(id: String) -> bool:
	return bool(_unlock_sesi.get(id, false))

static func reset_unlock_sesi() -> void:
	_unlock_sesi.clear()

static func kos_bahan_projek(id: String) -> Array:
	if id == ID_UNLOCK:
		return kos_bahan()
	var d := maklumat_projek(id)
	return (d.get("kos", []) as Array).duplicate(true)

static func id_projek_sah(id: String) -> bool:
	return id == ID_UNLOCK or not maklumat_projek(id).is_empty()

static func _pekerja_kosong() -> Dictionary:
	var p: Dictionary = {}
	for d in semua_projek():
		p[str(d["id"])] = {"aktif": false, "masa": 0.0, "bahan": [], "masa_mula": 0.0}
	return p

static func _sub(state: Dictionary, id: String) -> Dictionary:
	if not state.has("pekerja") or typeof(state["pekerja"]) != TYPE_DICTIONARY:
		state["pekerja"] = _pekerja_kosong()
	var p: Dictionary = state["pekerja"]
	if not p.has(id) or typeof(p[id]) != TYPE_DICTIONARY:
		p[id] = {"aktif": false, "masa": 0.0, "bahan": [], "masa_mula": 0.0}
	return p[id]

static func sudah_unlock_projek(state: Dictionary, id: String) -> bool:
	if id == ID_UNLOCK:
		return sudah_unlock(state)
	return (state.get("unlock", []) as Array).has(id)

static func pekerja_unlock(state: Dictionary, koloni: String) -> bool:
	return sudah_unlock_projek(state, "bee_worker_" + koloni.to_lower())

static func bee_hive_unlock(state: Dictionary) -> bool:
	return sudah_unlock_projek(state, ID_BEE_HIVE)

static func unlock_pekerja(state: Dictionary) -> Dictionary:
	var h: Dictionary = {}
	for d in _def_pekerja():
		var id := str(d["id"])
		h[str(d["koloni"])] = sudah_unlock_projek(state, id)
	return h

static func sedang_aktif_projek(state: Dictionary, id: String) -> bool:
	if sudah_unlock_projek(state, id):
		return false
	if id == ID_UNLOCK:
		return bool(state.get("aktif", false))
	return bool(_sub(state, id).get("aktif", false))

static func ada_aktif(state: Dictionary) -> bool:
	if sedang_aktif_projek(state, ID_UNLOCK):
		return true
	for d in semua_projek():
		if sedang_aktif_projek(state, str(d["id"])):
			return true
	return false

static func masa_projek(id: String) -> float:
	var d := maklumat_projek(id)
	return float(d.get("masa", MASA)) if not d.is_empty() else MASA

static func boleh_mula_projek(state: Dictionary, id: String, ada_kuasa: bool, ada_bahan: bool) -> bool:
	if not ada_kuasa or not ada_bahan or not id_projek_sah(id):
		return false
	if sudah_unlock_projek(state, id):
		return false
	return not ada_aktif(state)

static func mula_projek(state: Dictionary, id: String, bahan: Array = [], masa_mula: float = 0.0) -> bool:
	if not id_projek_sah(id) or sudah_unlock_projek(state, id) or ada_aktif(state):
		return false
	if id == ID_UNLOCK:
		state["aktif"] = true
		state["masa"] = 0.0
		state["bahan"] = bahan.duplicate(true)
		state["masa_mula"] = maxf(0.0, masa_mula)
	else:
		var sub := _sub(state, id)
		sub["aktif"] = true
		sub["masa"] = 0.0
		sub["bahan"] = bahan.duplicate(true)
		sub["masa_mula"] = maxf(0.0, masa_mula)
	return true

static func kemajukan_projek(state: Dictionary, id: String, delta: float, ada_kuasa: bool) -> bool:
	if not sedang_aktif_projek(state, id) or not ada_kuasa:
		return false
	var maks := masa_projek(id)
	if id == ID_UNLOCK:
		state["masa"] = clampf(float(state.get("masa", 0.0)) + maxf(delta, 0.0), 0.0, maks)
		if float(state["masa"]) >= maks:
			state["aktif"] = false
			state["masa"] = maks
			var u: Array = state.get("unlock", [])
			if not u.has(ID_UNLOCK):
				u.append(ID_UNLOCK)
			state["unlock"] = u
			return true
		return false
	var sub := _sub(state, id)
	sub["masa"] = clampf(float(sub.get("masa", 0.0)) + maxf(delta, 0.0), 0.0, maks)
	if float(sub["masa"]) >= maks:
		sub["aktif"] = false
		sub["masa"] = maks
		var u2: Array = state.get("unlock", [])
		if not u2.has(id):
			u2.append(id)
		state["unlock"] = u2
		return true
	return false

static func batal_projek(state: Dictionary, id: String) -> void:
	if sudah_unlock_projek(state, id):
		return
	if id == ID_UNLOCK:
		state["aktif"] = false
		state["masa"] = 0.0
	else:
		var sub := _sub(state, id)
		sub["aktif"] = false
		sub["masa"] = 0.0

static func progres_projek(state: Dictionary, id: String) -> float:
	if sudah_unlock_projek(state, id):
		return 1.0
	if not sedang_aktif_projek(state, id):
		return 0.0
	var m := float(state.get("masa", 0.0)) if id == ID_UNLOCK else float(_sub(state, id).get("masa", 0.0))
	return clampf(m / masa_projek(id), 0.0, 1.0)

static func kos_bahan() -> Array:
	return KOS.duplicate(true)

static func state_baru() -> Dictionary:
	return {"aktif": false, "masa": 0.0, "unlock": [], "bahan": [], "masa_mula": 0.0, "pekerja": _pekerja_kosong()}

static func bersih_state(mentah) -> Dictionary:
	var state := state_baru()
	if typeof(mentah) != TYPE_DICTIONARY:
		return state
	var m: Dictionary = mentah
	state["aktif"] = bool(m.get("aktif", false))
	state["masa"] = clampf(float(m.get("masa", 0.0)), 0.0, MASA)
	var unlock_mentah = m.get("unlock", [])
	if typeof(unlock_mentah) == TYPE_ARRAY:
		for x in unlock_mentah:
			var id := str(x)
			if id_projek_sah(id) and not state["unlock"].has(id):
				state["unlock"].append(id)
	state["masa_mula"] = maxf(0.0, float(m.get("masa_mula", 0.0)))
	var bahan_mentah = m.get("bahan", [])
	var bahan_bersih: Array = []
	if typeof(bahan_mentah) == TYPE_ARRAY:
		for b in bahan_mentah:
			if typeof(b) != TYPE_DICTIONARY:
				continue
			bahan_bersih.append({
				"id": str(b.get("id", "")),
				"nama": str(b.get("nama", "")),
				"jumlah": int(b.get("jumlah", b.get("diperlukan", 0))),
			})
	state["bahan"] = bahan_bersih
	var p_mentah = m.get("pekerja", {})
	var p_bersih: Dictionary = {}
	for def in semua_projek():
		var pid := str(def["id"])
		var raw = p_mentah.get(pid, {}) if typeof(p_mentah) == TYPE_DICTIONARY else {}
		var sub := {"aktif": false, "masa": 0.0, "bahan": [], "masa_mula": 0.0}
		if typeof(raw) == TYPE_DICTIONARY:
			sub["aktif"] = bool(raw.get("aktif", false))
			sub["masa"] = clampf(float(raw.get("masa", 0.0)), 0.0, masa_projek(pid))
			sub["masa_mula"] = maxf(0.0, float(raw.get("masa_mula", 0.0)))
			var bm = raw.get("bahan", [])
			var bb: Array = []
			if typeof(bm) == TYPE_ARRAY:
				for b in bm:
					if typeof(b) == TYPE_DICTIONARY:
						bb.append({"id": str(b.get("id", "")), "nama": str(b.get("nama", "")), "jumlah": int(b.get("jumlah", b.get("diperlukan", 0)))})
			sub["bahan"] = bb
		if sudah_unlock_projek(state, pid):
			sub["aktif"] = false
			sub["masa"] = masa_projek(pid)
		p_bersih[pid] = sub
	state["pekerja"] = p_bersih
	if sudah_unlock(state):
		state["aktif"] = false
		state["masa"] = MASA
	return state

static func sudah_unlock(state: Dictionary) -> bool:
	return (state.get("unlock", []) as Array).has(ID_UNLOCK)

static func sedang_aktif(state: Dictionary) -> bool:
	return bool(state.get("aktif", false)) and not sudah_unlock(state)

static func boleh_mula(state: Dictionary, ada_kuasa: bool, ada_bahan: bool) -> bool:
	return boleh_mula_projek(state, ID_UNLOCK, ada_kuasa, ada_bahan)

static func mula(state: Dictionary, bahan: Array = [], masa_mula: float = 0.0) -> bool:
	return mula_projek(state, ID_UNLOCK, bahan, masa_mula)

## Majukan penyelidikan. Hanya berjalan bila ada kuasa grid.
## Pulangkan true bila penyelidikan selesai dan unlock baru ditambah.
static func kemajukan(state: Dictionary, delta: float, ada_kuasa: bool) -> bool:
	return kemajukan_projek(state, ID_UNLOCK, delta, ada_kuasa)

## Batalkan penyelidikan aktif. Bahan yang sudah ditolak tidak dipulangkan
## (sama seperti Cancel/power loss pada Smelter). Progres kembali ke sifar.
static func batal(state: Dictionary) -> void:
	batal_projek(state, ID_UNLOCK)

static func progres(state: Dictionary) -> float:
	return progres_projek(state, ID_UNLOCK)

static func data_simpan(state: Dictionary) -> Dictionary:
	var s := bersih_state(state)
	return {
		"research_aktif": bool(s["aktif"]),
		"research_masa": float(s["masa"]),
		"research_unlock": (s["unlock"] as Array).duplicate(),
		"research_bahan": (s["bahan"] as Array).duplicate(true),
		"research_masa_mula": float(s.get("masa_mula", 0.0)),
		"research_pekerja": _pekerja_simpan(s),
	}

static func _pekerja_simpan(state: Dictionary) -> Dictionary:
	var h: Dictionary = {}
	for d in semua_projek():
		var id := str(d["id"])
		var sub := _sub(state, id)
		h[id] = {"aktif": bool(sub.get("aktif", false)), "masa": float(sub.get("masa", 0.0)),
			"bahan": (sub.get("bahan", []) as Array).duplicate(true), "masa_mula": float(sub.get("masa_mula", 0.0))}
	return h

static func pakai_data_simpan(data: Dictionary) -> Dictionary:
	if typeof(data) != TYPE_DICTIONARY:
		return state_baru()
	return bersih_state({
		"aktif": bool(data.get("research_aktif", false)),
		"masa": float(data.get("research_masa", 0.0)),
		"unlock": data.get("research_unlock", []),
		"bahan": data.get("research_bahan", []),
		"masa_mula": float(data.get("research_masa_mula", 0.0)),
		"pekerja": data.get("research_pekerja", {}),
	})

## Kunci rangkaian PowerGrid untuk satu perabot. semua meja atas rangkaian
## yang sama mendapat kunci yang sama; klien dan server kira dengan fungsi ini.
static func kunci_grid(nod: Node2D) -> String:
	if nod == null or not is_instance_valid(nod) or nod.get_tree() == null:
		return ""
	var sel: Dictionary = PowerGridRef.sel_rangkaian_nod(nod.get_tree(), nod)
	if not sel.is_empty():
		var arr: Array = []
		for c in sel.keys():
			var v: Vector2i = c
			arr.append("%d,%d" % [v.x, v.y])
		arr.sort()
		return "grid:" + ",".join(arr).sha256_text()
	var grid := nod.get_tree().get_first_node_in_group("BuildGrid")
	if grid != null and grid.has_method("sel_dunia"):
		var sel_grid = grid.call("sel_dunia", nod.global_position)
		if typeof(sel_grid) == TYPE_VECTOR2I:
			return "pos:%d,%d" % [sel_grid.x, sel_grid.y]
	return "pos:%d,%d" % [roundi(nod.global_position.x / 16.0), roundi(nod.global_position.y / 16.0)]


## Fasa 2B: bahan daripada Storage pada grid yang sama (server MP).
## `senarai_storan` ialah senarai array simpanan (satu array per Storage).
static func stok_storan(senarai_storan: Array) -> Dictionary:
	var stok: Dictionary = {}
	for simpanan in senarai_storan:
		if typeof(simpanan) != TYPE_ARRAY:
			continue
		for e in simpanan:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var id := str(e.get("id", ""))
			var q := int(e.get("kuantiti", 0))
			if id == "" or q <= 0:
				continue
			stok[id] = int(stok.get(id, 0)) + q
	return stok

static func stok_inventori(inventori: Array) -> Dictionary:
	var stok: Dictionary = {}
	if typeof(inventori) != TYPE_ARRAY:
		return stok
	for e in inventori:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var id := str(e.get("id", ""))
		var q := int(e.get("kuantiti", 0))
		if id == "" or q <= 0:
			continue
		stok[id] = int(stok.get(id, 0)) + q
	return stok

static func _perlu_bahan(data: Dictionary) -> int:
	if data.has("diperlukan"):
		return int(data.get("diperlukan", 0))
	return int(data.get("kuantiti", 0))

## Ikut BahanBinaan SP: jumlah tersedia = inventori pemain + Storage grid.
static func kurang_bahan_mp(inventori: Array, senarai_storan: Array, kos: Array = []) -> Array:
	var stok := stok_inventori(inventori)
	var stok_s := stok_storan(senarai_storan)
	for id in stok_s.keys():
		stok[id] = int(stok.get(id, 0)) + int(stok_s[id])
	var kurang: Array = []
	for b in (kos if not kos.is_empty() else KOS):
		if typeof(b) != TYPE_DICTIONARY:
			continue
		var id := str(b.get("id", ""))
		var perlu := _perlu_bahan(b)
		var ada := int(stok.get(id, 0))
		if ada < perlu:
			kurang.append({"id": id, "nama": str(b.get("nama", id)), "perlu": perlu, "ada": ada, "kurang": perlu - ada})
	return kurang

static func cukup_bahan_mp(inventori: Array, senarai_storan: Array, kos: Array = []) -> bool:
	return kurang_bahan_mp(inventori, senarai_storan, kos).is_empty()

static func kurang_storan(senarai_storan: Array, kos: Array = []) -> Array:
	return kurang_bahan_mp([], senarai_storan, kos)

static func cukup_storan(senarai_storan: Array, kos: Array = []) -> bool:
	return cukup_bahan_mp([], senarai_storan, kos)

## Tolak bahan seperti BahanBinaan.tolak_bahan: inventori pemain dahulu,
## kemudian Storage grid. Semua disemak dahulu; tiada tolakan separuh jalan.
static func tolak_bahan_mp(inventori: Array, senarai_storan: Array, kos: Array = []) -> bool:
	if not cukup_bahan_mp(inventori, senarai_storan, kos):
		return false
	for b in (kos if not kos.is_empty() else KOS):
		if typeof(b) != TYPE_DICTIONARY:
			continue
		var id := str(b.get("id", ""))
		var baki := _perlu_bahan(b)
		if baki <= 0:
			continue
		# 1) Inventori pemain dahulu.
		if typeof(inventori) == TYPE_ARRAY:
			var i_inv: int = inventori.size() - 1
			while i_inv >= 0 and baki > 0:
				var e_inv = inventori[i_inv]
				if typeof(e_inv) == TYPE_DICTIONARY and str(e_inv.get("id", "")) == id:
					var ada_inv := int(e_inv.get("kuantiti", 0))
					var ambil_inv := mini(ada_inv, baki)
					if ambil_inv > 0:
						e_inv["kuantiti"] = ada_inv - ambil_inv
						baki -= ambil_inv
						if int(e_inv.get("kuantiti", 0)) <= 0:
							inventori.remove_at(i_inv)
				i_inv -= 1
		# 2) Baki dari Storage pada grid sama.
		for simpanan in senarai_storan:
			if baki <= 0:
				break
			if typeof(simpanan) != TYPE_ARRAY:
				continue
			var i_s: int = simpanan.size() - 1
			while i_s >= 0 and baki > 0:
				var e_s = simpanan[i_s]
				if typeof(e_s) == TYPE_DICTIONARY and str(e_s.get("id", "")) == id:
					var ada_s := int(e_s.get("kuantiti", 0))
					var ambil_s := mini(ada_s, baki)
					if ambil_s > 0:
						e_s["kuantiti"] = ada_s - ambil_s
						baki -= ambil_s
						if int(e_s.get("kuantiti", 0)) <= 0:
							simpanan.remove_at(i_s)
				i_s -= 1
	return true

static func tolak_storan(senarai_storan: Array, kos: Array = []) -> bool:
	return tolak_bahan_mp([], senarai_storan, kos)
