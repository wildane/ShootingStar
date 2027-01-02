extends RefCounted

## Logik penyelidikan "Storage Access" (single player, Fasa 1).
## Satu projek sahaja, 120 saat, bahan diambil dari beg/Storage dalam zon
## bina yang sama (melalui BahanBinaan). State disimpan dalam save perabot.

const PowerGridRef := preload("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")

const ID_UNLOCK := "storage_access"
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

static func kos_bahan() -> Array:
	return KOS.duplicate(true)

static func state_baru() -> Dictionary:
	return {"aktif": false, "masa": 0.0, "unlock": [], "bahan": [], "masa_mula": 0.0}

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
			if id == ID_UNLOCK and not state["unlock"].has(id):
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
	if sudah_unlock(state):
		state["aktif"] = false
		state["masa"] = MASA
	return state

static func sudah_unlock(state: Dictionary) -> bool:
	return (state.get("unlock", []) as Array).has(ID_UNLOCK)

static func sedang_aktif(state: Dictionary) -> bool:
	return bool(state.get("aktif", false)) and not sudah_unlock(state)

static func boleh_mula(state: Dictionary, ada_kuasa: bool, ada_bahan: bool) -> bool:
	if not ada_kuasa or not ada_bahan:
		return false
	return not sudah_unlock(state) and not sedang_aktif(state)

static func mula(state: Dictionary, bahan: Array = [], masa_mula: float = 0.0) -> bool:
	if sudah_unlock(state) or sedang_aktif(state):
		return false
	state["aktif"] = true
	state["masa"] = 0.0
	state["bahan"] = bahan.duplicate(true)
	state["masa_mula"] = maxf(0.0, masa_mula)
	return true

## Majukan penyelidikan. Hanya berjalan bila ada kuasa grid.
## Pulangkan true bila penyelidikan selesai dan unlock baru ditambah.
static func kemajukan(state: Dictionary, delta: float, ada_kuasa: bool) -> bool:
	if not sedang_aktif(state):
		return false
	if not ada_kuasa:
		return false
	state["masa"] = clampf(float(state.get("masa", 0.0)) + maxf(delta, 0.0), 0.0, MASA)
	if float(state["masa"]) >= MASA:
		state["aktif"] = false
		state["masa"] = MASA
		var unlock: Array = state.get("unlock", [])
		if not unlock.has(ID_UNLOCK):
			unlock.append(ID_UNLOCK)
		state["unlock"] = unlock
		return true
	return false

## Batalkan penyelidikan aktif. Bahan yang sudah ditolak tidak dipulangkan
## (sama seperti Cancel/power loss pada Smelter). Progres kembali ke sifar.
static func batal(state: Dictionary) -> void:
	if sudah_unlock(state):
		return
	state["aktif"] = false
	state["masa"] = 0.0

static func progres(state: Dictionary) -> float:
	if sudah_unlock(state):
		return 1.0
	if not sedang_aktif(state):
		return 0.0
	return clampf(float(state.get("masa", 0.0)) / MASA, 0.0, 1.0)

static func data_simpan(state: Dictionary) -> Dictionary:
	var s := bersih_state(state)
	return {
		"research_aktif": bool(s["aktif"]),
		"research_masa": float(s["masa"]),
		"research_unlock": (s["unlock"] as Array).duplicate(),
		"research_bahan": (s["bahan"] as Array).duplicate(true),
		"research_masa_mula": float(s.get("masa_mula", 0.0)),
	}

static func pakai_data_simpan(data: Dictionary) -> Dictionary:
	if typeof(data) != TYPE_DICTIONARY:
		return state_baru()
	return bersih_state({
		"aktif": bool(data.get("research_aktif", false)),
		"masa": float(data.get("research_masa", 0.0)),
		"unlock": data.get("research_unlock", []),
		"bahan": data.get("research_bahan", []),
		"masa_mula": float(data.get("research_masa_mula", 0.0)),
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
