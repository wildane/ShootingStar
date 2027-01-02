extends RefCounted

## Data dan peraturan bersama Meja Penyelidikan (single player, klien MP dan
## server guna fail yang sama). Definisi projek, kos, masa dan syarat dibuka
## disimpan sekali di sini supaya semua pihak mengira hasil yang sama.
## Single player tidak menggunakan UI penyelidikan ini; laluan asal kekal.

const DEFINISI: Array[Dictionary] = [
	{
		"id": "drone_ringan",
		"nama": "Mk I Combat Drone Blueprint",
		"penerangan": "Unlocks the Mk I Combat Drone blueprint for the Fabricator.",
		"masa": 6.0,
		"prasyarat": [],
		"kos": [
			{"id": "item_0001", "nama": "Basic Iron Ore", "ikon_path": "res://scene/Item/0001BasicIronOre/Image_959.png", "scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn", "jumlah": 5},
		],
		"hasil": {"jenis": "blueprint", "id": "drone_ringan", "nama": "Mk I Combat Drone"},
	},
	{
		"id": "perisai_magnet",
		"nama": "Magnetic Shield Blueprint",
		"penerangan": "Unlocks the Magnetic Shield blueprint for the Fabricator.",
		"masa": 10.0,
		"prasyarat": [],
		"kos": [
			{"id": "item_0007", "nama": "Cosmic Scale", "ikon_path": "res://scene/Item/0007CosmicScale/Image_176.png", "scene_path": "res://scene/Item/0007CosmicScale/0007CosmicScale.tscn", "jumlah": 1},
			{"id": "item_0009", "nama": "Steel", "ikon_path": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn", "jumlah": 2},
		],
		"hasil": {"jenis": "blueprint", "id": "item_0014", "nama": "Magnetic Shield"},
	},
	{
		"id": "drone_sederhana",
		"nama": "Mk II Combat Drone Blueprint",
		"penerangan": "Unlocks the Mk II Combat Drone blueprint for the Fabricator.",
		"masa": 8.0,
		"prasyarat": ["drone_ringan"],
		"kos": [
			{"id": "item_0001", "nama": "Basic Iron Ore", "ikon_path": "res://scene/Item/0001BasicIronOre/Image_959.png", "scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn", "jumlah": 8},
			{"id": "item_0003", "nama": "Raw Silica", "ikon_path": "res://scene/Item/0003RawSilica/Image_495.png", "scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn", "jumlah": 3},
		],
		"hasil": {"jenis": "blueprint", "id": "drone_sederhana", "nama": "Mk II Combat Drone"},
	},
	{
		"id": "drone_berat",
		"nama": "Mk III Combat Drone Blueprint",
		"penerangan": "Unlocks the Mk III Combat Drone blueprint for the Fabricator.",
		"masa": 10.0,
		"prasyarat": ["drone_sederhana"],
		"kos": [
			{"id": "item_0001", "nama": "Basic Iron Ore", "ikon_path": "res://scene/Item/0001BasicIronOre/Image_959.png", "scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn", "jumlah": 12},
			{"id": "item_0003", "nama": "Raw Silica", "ikon_path": "res://scene/Item/0003RawSilica/Image_495.png", "scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn", "jumlah": 5},
		],
		"hasil": {"jenis": "blueprint", "id": "drone_berat", "nama": "Mk III Combat Drone"},
	},
	{
		"id": "bee_worker_amber",
		"nama": "Amber Bee Worker",
		"penerangan": "Unlocks the Amber Bee Worker worker bee for your colony.",
		"masa": 120.0,
		"prasyarat": [],
		"kos": [
			{"id": "item_0019", "nama": "Amber Bee Head", "ikon_path": "res://scene/Item/0019AmberBeeHead/Image_amber_bee_head.png", "scene_path": "res://scene/Item/0019AmberBeeHead/0019AmberBeeHead.tscn", "jumlah": 2},
			{"id": "item_0020", "nama": "Amber Bee Body", "ikon_path": "res://scene/Item/0020AmberBeeBody/Image_amber_bee_body.png", "scene_path": "res://scene/Item/0020AmberBeeBody/0020AmberBeeBody.tscn", "jumlah": 2},
			{"id": "item_0021", "nama": "Amber Bee Leg", "ikon_path": "res://scene/Item/0021AmberBeeLeg/Image_amber_bee_leg.png", "scene_path": "res://scene/Item/0021AmberBeeLeg/0021AmberBeeLeg.tscn", "jumlah": 3},
			{"id": "item_0022", "nama": "Amber Bee Wing", "ikon_path": "res://scene/Item/0022AmberBeeWing/Image_amber_bee_wing.png", "scene_path": "res://scene/Item/0022AmberBeeWing/0022AmberBeeWing.tscn", "jumlah": 2},
		],
		"hasil": {"jenis": "unlock", "id": "bee_worker_amber", "nama": "Amber Bee Worker"},
	},
	{
		"id": "bee_worker_nila",
		"nama": "Nila Bee Worker",
		"penerangan": "Unlocks the Nila Bee Worker worker bee for your colony.",
		"masa": 120.0,
		"prasyarat": [],
		"kos": [
			{"id": "item_0023", "nama": "Nila Bee Head", "ikon_path": "res://scene/Item/0023NilaBeeHead/Image_nila_bee_head.png", "scene_path": "res://scene/Item/0023NilaBeeHead/0023NilaBeeHead.tscn", "jumlah": 2},
			{"id": "item_0024", "nama": "Nila Bee Body", "ikon_path": "res://scene/Item/0024NilaBeeBody/Image_nila_bee_body.png", "scene_path": "res://scene/Item/0024NilaBeeBody/0024NilaBeeBody.tscn", "jumlah": 2},
			{"id": "item_0025", "nama": "Nila Bee Leg", "ikon_path": "res://scene/Item/0025NilaBeeLeg/Image_nila_bee_leg.png", "scene_path": "res://scene/Item/0025NilaBeeLeg/0025NilaBeeLeg.tscn", "jumlah": 3},
			{"id": "item_0026", "nama": "Nila Bee Wing", "ikon_path": "res://scene/Item/0026NilaBeeWing/Image_nila_bee_wing.png", "scene_path": "res://scene/Item/0026NilaBeeWing/0026NilaBeeWing.tscn", "jumlah": 2},
		],
		"hasil": {"jenis": "unlock", "id": "bee_worker_nila", "nama": "Nila Bee Worker"},
	},
	{
		"id": "bee_worker_magma",
		"nama": "Magma Bee Worker",
		"penerangan": "Unlocks the Magma Bee Worker worker bee for your colony.",
		"masa": 120.0,
		"prasyarat": [],
		"kos": [
			{"id": "item_0027", "nama": "Magma Bee Head", "ikon_path": "res://scene/Item/0027MagmaBeeHead/Image_magma_bee_head.png", "scene_path": "res://scene/Item/0027MagmaBeeHead/0027MagmaBeeHead.tscn", "jumlah": 2},
			{"id": "item_0028", "nama": "Magma Bee Body", "ikon_path": "res://scene/Item/0028MagmaBeeBody/Image_magma_bee_body.png", "scene_path": "res://scene/Item/0028MagmaBeeBody/0028MagmaBeeBody.tscn", "jumlah": 2},
			{"id": "item_0029", "nama": "Magma Bee Leg", "ikon_path": "res://scene/Item/0029MagmaBeeLeg/Image_magma_bee_leg.png", "scene_path": "res://scene/Item/0029MagmaBeeLeg/0029MagmaBeeLeg.tscn", "jumlah": 3},
			{"id": "item_0030", "nama": "Magma Bee Wing", "ikon_path": "res://scene/Item/0030MagmaBeeWing/Image_magma_bee_wing.png", "scene_path": "res://scene/Item/0030MagmaBeeWing/0030MagmaBeeWing.tscn", "jumlah": 2},
		],
		"hasil": {"jenis": "unlock", "id": "bee_worker_magma", "nama": "Magma Bee Worker"},
	},
	{
		"id": "bee_hive",
		"nama": "Bee Hive",
		"penerangan": "Unlocks the Bee Hive furniture for your colony.",
		"masa": 120.0,
		"prasyarat": [],
		"kos": [
			{"id": "item_0019", "nama": "Amber Bee Head", "ikon_path": "res://scene/Item/0019AmberBeeHead/Image_amber_bee_head.png", "scene_path": "res://scene/Item/0019AmberBeeHead/0019AmberBeeHead.tscn", "jumlah": 1},
			{"id": "item_0020", "nama": "Amber Bee Body", "ikon_path": "res://scene/Item/0020AmberBeeBody/Image_amber_bee_body.png", "scene_path": "res://scene/Item/0020AmberBeeBody/0020AmberBeeBody.tscn", "jumlah": 1},
			{"id": "item_0009", "nama": "Steel", "ikon_path": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn", "jumlah": 2},
			{"id": "item_0003", "nama": "Raw Silica", "ikon_path": "res://scene/Item/0003RawSilica/Image_495.png", "scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn", "jumlah": 2},
		],
		"hasil": {"jenis": "unlock", "id": "bee_hive", "nama": "Bee Hive"},
	},
]

## Kos bina meja ikut ResearchTable_Preview.tscn: 3 Basic Iron Ore.
static func kos_bina_data() -> Array:
	return [
		{
			"id": "item_0001",
			"nama": "Basic Iron Ore",
			"ikon_path": "res://scene/Item/0001BasicIronOre/Image_959.png",
			"scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn",
			"jumlah": 3,
		},
	]

static func cari(id: String) -> Dictionary:
	for d in DEFINISI:
		if str(d.get("id", "")) == id:
			return d
	return {}

static func id_sah(id: String) -> bool:
	return not cari(id).is_empty()

static func kos_definisi(def: Dictionary) -> Array:
	var hasil: Array = []
	for b in def.get("kos", []):
		if typeof(b) != TYPE_DICTIONARY:
			continue
		hasil.append({
			"id": str(b.get("id", "")),
			"nama": str(b.get("nama", "")),
			"ikon_path": str(b.get("ikon_path", "")),
			"scene_path": str(b.get("scene_path", "")),
			"jumlah": int(b.get("jumlah", 0)),
		})
	return hasil

static func default_state() -> Dictionary:
	var dibuka: Array = []
	for d in DEFINISI:
		if (d.get("prasyarat", []) as Array).is_empty():
			dibuka.append(str(d.get("id", "")))
	return {
		"dibuka": dibuka,
		"aktif": "",
		"masa": 0.0,
		"selesai": [],
		"dibayar": {},
		"pilih": "",
	}

static func boleh_dibuka(id: String, state: Dictionary) -> bool:
	var def := cari(id)
	if def.is_empty():
		return false
	if (state.get("dibuka", []) as Array).has(id):
		return true
	for prasyarat in def.get("prasyarat", []):
		if not (state.get("selesai", []) as Array).has(str(prasyarat)):
			return false
	return true

static func _bersih_id(mentah, sah: bool = true) -> Array:
	var hasil: Array = []
	if typeof(mentah) != TYPE_ARRAY:
		return hasil
	for x in mentah:
		var id := str(x)
		if id == "" or hasil.has(id):
			continue
		if sah and not id_sah(id):
			continue
		hasil.append(id)
	return hasil

## Normalise state daripada fail/klien supaya id tidak sah atau data rosak
## tidak merosakkan aliran penyelidikan.
static func bersih_state(mentah) -> Dictionary:
	var state := default_state()
	if typeof(mentah) == TYPE_DICTIONARY:
		var m: Dictionary = mentah
		if m.has("dibuka"):
			for id in _bersih_id(m.get("dibuka", [])):
				if not state["dibuka"].has(id):
					state["dibuka"].append(id)
		if m.has("selesai"):
			state["selesai"] = _bersih_id(m.get("selesai", []))
		if m.has("aktif"):
			var aktif := str(m.get("aktif", ""))
			if id_sah(aktif) and not state["selesai"].has(aktif):
				state["aktif"] = aktif
		if m.has("masa"):
			state["masa"] = maxf(0.0, float(m.get("masa", 0.0)))
		if m.has("pilih"):
			var pilih := str(m.get("pilih", ""))
			if id_sah(pilih):
				state["pilih"] = pilih
		var bayar_mentah = m.get("dibayar", {})
		if typeof(bayar_mentah) == TYPE_DICTIONARY:
			var dibayar := {}
			for kunci in bayar_mentah.keys():
				var id := str(kunci)
				if not id_sah(id):
					continue
				var nilai = bayar_mentah[kunci]
				if typeof(nilai) == TYPE_DICTIONARY:
					var kos_bersih: Array = []
					for b in nilai.get("kos", []):
						if typeof(b) == TYPE_DICTIONARY:
							kos_bersih.append({
								"id": str(b.get("id", "")),
								"nama": str(b.get("nama", "")),
								"jumlah": int(b.get("jumlah", 0)),
							})
					dibayar[id] = {
						"kos": kos_bersih,
						"oleh": str(nilai.get("oleh", "")),
					}
				elif typeof(nilai) == TYPE_ARRAY:
					var kos_lama: Array = []
					for b in nilai:
						if typeof(b) == TYPE_DICTIONARY:
							kos_lama.append({
								"id": str(b.get("id", "")),
								"nama": str(b.get("nama", "")),
								"jumlah": int(b.get("jumlah", 0)),
							})
					dibayar[id] = {"kos": kos_lama, "oleh": ""}
			state["dibayar"] = dibayar
	# Buka projek yang syaratnya sudah selesai.
	for def in DEFINISI:
		var id := str(def.get("id", ""))
		if state["dibuka"].has(id) or state["selesai"].has(id):
			continue
		var sedia := true
		for prasyarat in def.get("prasyarat", []):
			if not state["selesai"].has(str(prasyarat)):
				sedia = false
				break
		if sedia:
			state["dibuka"].append(id)
	if state["aktif"] != "":
		var semasa := cari(state["aktif"])
		if semasa.is_empty():
			state["aktif"] = ""
			state["masa"] = 0.0
		else:
			state["masa"] = clampf(float(state["masa"]), 0.0, maxf(0.01, float(semasa.get("masa", 1.0))))
	return state

static func status_untuk(id: String, state: Dictionary) -> String:
	if (state.get("selesai", []) as Array).has(id):
		return "selesai"
	if str(state.get("aktif", "")) == id:
		return "aktif"
	if boleh_dibuka(id, state):
		return "tersedia"
	return "dikunci"

static func progres(state: Dictionary) -> float:
	var aktif := str(state.get("aktif", ""))
	if aktif == "":
		return 0.0
	var def := cari(aktif)
	if def.is_empty():
		return 0.0
	return clampf(float(state.get("masa", 0.0)) / maxf(0.01, float(def.get("masa", 1.0))), 0.0, 1.0)

static func maklum_balas(state_mentah) -> Dictionary:
	var state := bersih_state(state_mentah)
	var aktif := str(state.get("aktif", ""))
	var def_aktif := cari(aktif)
	var progres_nilai := progres(state)
	var senarai: Array = []
	for def in DEFINISI:
		var id := str(def.get("id", ""))
		var status := status_untuk(id, state)
		var d: Dictionary = def.duplicate(true)
		d["status"] = status
		d["dibuka"] = boleh_dibuka(id, state)
		d["bayaran"] = (state.get("dibayar", {}) as Dictionary).get(id, {})
		if status == "aktif":
			d["progres"] = progres_nilai
		elif status == "selesai":
			d["progres"] = 1.0
		else:
			d["progres"] = 0.0
		senarai.append(d)
	return {
		"aktif": aktif,
		"masa": float(state.get("masa", 0.0)),
		"masa_maks": float(def_aktif.get("masa", 0.0)) if not def_aktif.is_empty() else 0.0,
		"progres": progres_nilai,
		"dibuka": (state.get("dibuka", []) as Array).duplicate(),
		"selesai": (state.get("selesai", []) as Array).duplicate(),
		"dibayar": (state.get("dibayar", {}) as Dictionary).duplicate(true),
		"pilih": str(state.get("pilih", "")),
		"senarai": senarai,
	}
