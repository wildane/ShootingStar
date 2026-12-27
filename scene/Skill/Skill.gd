extends RefCounted

## Sistem Skill Shooting Star: satu jadual berpusat untuk 24 skill, keluk XP,
## milestone, kesan dan hook aksi. SP, SaveManager dan server MP guna fungsi
## yang sama (tiada logik berasingan).

const MAX_LEVEL: int = 20
const XP_PER_LEVEL: int = 80
const KATEGORI: Array[String] = ["Combat", "Mining", "Gathering", "Crafting", "Survival"]

## Senarai 24 skill ikut urutan paparan tab Status.
const SENARAI: Array[Dictionary] = [
	{"id": "firearm", "nama": "Firearm", "kategori": "Combat", "ikon": "res://assets/ui/skill/firearm.png"},
	{"id": "axe_combat", "nama": "Axe Combat", "kategori": "Combat", "ikon": "res://assets/ui/skill/axe_combat.png"},
	{"id": "marksman", "nama": "Marksman", "kategori": "Combat", "ikon": "res://assets/ui/skill/marksman.png"},
	{"id": "drone_operation", "nama": "Drone Operation", "kategori": "Combat", "ikon": "res://assets/ui/skill/drone_operation.png"},
	{"id": "hunting", "nama": "Hunting", "kategori": "Combat", "ikon": "res://assets/ui/skill/hunting.png"},
	{"id": "toughness", "nama": "Toughness", "kategori": "Combat", "ikon": "res://assets/ui/skill/toughness.png"},
	{"id": "mining", "nama": "Mining", "kategori": "Mining", "ikon": "res://assets/ui/skill/mining.png"},
	{"id": "prospecting", "nama": "Prospecting", "kategori": "Mining", "ikon": "res://assets/ui/skill/prospecting.png"},
	{"id": "ship_mining", "nama": "Ship Mining", "kategori": "Mining", "ikon": "res://assets/ui/skill/ship_mining.png"},
	{"id": "harvesting", "nama": "Harvesting", "kategori": "Gathering", "ikon": "res://assets/ui/skill/harvesting.png"},
	{"id": "fishing", "nama": "Fishing", "kategori": "Gathering", "ikon": "res://assets/ui/skill/fishing.png"},
	{"id": "salvage", "nama": "Salvage", "kategori": "Gathering", "ikon": "res://assets/ui/skill/salvage.png"},
	{"id": "smelting", "nama": "Smelting", "kategori": "Crafting", "ikon": "res://assets/ui/skill/smelting.png"},
	{"id": "fabrication", "nama": "Fabrication", "kategori": "Crafting", "ikon": "res://assets/ui/skill/fabrication.png"},
	{"id": "cooking", "nama": "Cooking", "kategori": "Crafting", "ikon": "res://assets/ui/skill/cooking.png"},
	{"id": "construction", "nama": "Construction", "kategori": "Crafting", "ikon": "res://assets/ui/skill/construction.png"},
	{"id": "power_systems", "nama": "Power Systems", "kategori": "Crafting", "ikon": "res://assets/ui/skill/power_systems.png"},
	{"id": "suit_systems", "nama": "Suit Systems", "kategori": "Survival", "ikon": "res://assets/ui/skill/suit_systems.png"},
	{"id": "jetpack", "nama": "Jetpack", "kategori": "Survival", "ikon": "res://assets/ui/skill/jetpack.png"},
	{"id": "athletics", "nama": "Athletics", "kategori": "Survival", "ikon": "res://assets/ui/skill/athletics.png"},
	{"id": "logistics", "nama": "Logistics", "kategori": "Survival", "ikon": "res://assets/ui/skill/logistics.png"},
	{"id": "survivalist", "nama": "Survivalist", "kategori": "Survival", "ikon": "res://assets/ui/skill/survivalist.png"},
	{"id": "exploration", "nama": "Exploration", "kategori": "Survival", "ikon": "res://assets/ui/skill/exploration.png"},
	{"id": "mechanic", "nama": "Mechanic", "kategori": "Survival", "ikon": "res://assets/ui/skill/mechanic.png"},
]

## Jadual kesan berpusat: setiap kunci efek -> skill, nilai per level dan had.
## Nilai = (level - 1) * per, dihadkan kepada +/- maks. Level 1 = 0.
const EFEK: Dictionary = {
	"firearm_damage": {"skill": "firearm", "label": "Firearm Damage", "per": 0.015, "maks": 0.30, "jenis": "peratus"},
	"firearm_reload": {"skill": "firearm", "label": "Reload Time", "per": -0.005, "maks": 0.10, "jenis": "peratus"},
	"axe_damage": {"skill": "axe_combat", "label": "Axe Damage", "per": 0.015, "maks": 0.30, "jenis": "peratus"},
	"marksman_spread": {"skill": "marksman", "label": "Spread", "per": -0.01, "maks": 0.20, "jenis": "peratus"},
	"marksman_range": {"skill": "marksman", "label": "Effective Range", "per": 0.01, "maks": 0.20, "jenis": "peratus"},
	"drone_damage": {"skill": "drone_operation", "label": "Drone Damage", "per": 0.01, "maks": 0.20, "jenis": "peratus"},
	"drone_fire_rate": {"skill": "drone_operation", "label": "Drone Fire Rate", "per": 0.01, "maks": 0.20, "jenis": "peratus"},
	"hunting_drop": {"skill": "hunting", "label": "Bonus Drop Chance", "per": 0.01, "maks": 0.20, "jenis": "peratus"},
	"toughness_hp": {"skill": "toughness", "label": "Max HP", "per": 2.0, "maks": 38.0, "jenis": "nilai", "unit": "HP"},
	"toughness_regen": {"skill": "toughness", "label": "Rest Regen", "per": 0.05, "maks": 0.95, "jenis": "nilai", "unit": "HP/s"},
	"mining_speed": {"skill": "mining", "label": "Mining Speed", "per": 0.015, "maks": 0.30, "jenis": "peratus"},
	"prospecting_rare": {"skill": "prospecting", "label": "Rare Ore Chance", "per": 0.01, "maks": 0.20, "jenis": "peratus"},
	"ship_mining_speed": {"skill": "ship_mining", "label": "Ship Mining Speed", "per": 0.015, "maks": 0.30, "jenis": "peratus"},
	"harvest_speed": {"skill": "harvesting", "label": "Harvest Speed", "per": 0.01, "maks": 0.20, "jenis": "peratus"},
	"harvest_yield": {"skill": "harvesting", "label": "Harvest Yield", "per": 0.01, "maks": 0.20, "jenis": "peratus"},
	"fishing_speed": {"skill": "fishing", "label": "Fishing Speed", "per": 0.01, "maks": 0.20, "jenis": "peratus"},
	"fishing_yield": {"skill": "fishing", "label": "Fishing Yield", "per": 0.01, "maks": 0.20, "jenis": "peratus"},
	"salvage_efficiency": {"skill": "salvage", "label": "Repair / Scrap Efficiency", "per": 0.01, "maks": 0.20, "jenis": "peratus"},
	"salvage_recovery": {"skill": "salvage", "label": "Recovery Chance", "per": 0.01, "maks": 0.20, "jenis": "peratus"},
	"smelting_time": {"skill": "smelting", "label": "Smelt Time", "per": -0.01, "maks": 0.20, "jenis": "peratus"},
	"fabrication_time": {"skill": "fabrication", "label": "Craft Time", "per": -0.01, "maks": 0.20, "jenis": "peratus"},
	"cooking_value": {"skill": "cooking", "label": "Food Value", "per": 0.02, "maks": 0.40, "jenis": "peratus"},
	"construction_durability": {"skill": "construction", "label": "Structure Durability", "per": 0.015, "maks": 0.30, "jenis": "peratus"},
	"construction_repair_cost": {"skill": "construction", "label": "Repair Cost", "per": -0.01, "maks": 0.20, "jenis": "peratus"},
	"power_usage": {"skill": "power_systems", "label": "Power Usage", "per": -0.01, "maks": 0.20, "jenis": "peratus"},
	"oxygen_usage": {"skill": "suit_systems", "label": "Oxygen Usage", "per": -0.01, "maks": 0.20, "jenis": "peratus"},
	"cold_protection": {"skill": "suit_systems", "label": "Cold Protection", "per": 0.01, "maks": 0.20, "jenis": "peratus"},
	"jetpack_fuel": {"skill": "jetpack", "label": "Jetpack Fuel", "per": -0.01, "maks": 0.20, "jenis": "peratus"},
	"move_speed": {"skill": "athletics", "label": "Move Speed", "per": 0.01, "maks": 0.20, "jenis": "peratus"},
	"item_weight": {"skill": "logistics", "label": "Item Weight", "per": -0.01, "maks": 0.20, "jenis": "peratus"},
	"hunger_rate": {"skill": "survivalist", "label": "Hunger Rate", "per": -0.01, "maks": 0.20, "jenis": "peratus"},
	"thirst_rate": {"skill": "survivalist", "label": "Thirst Rate", "per": -0.01, "maks": 0.20, "jenis": "peratus"},
	"map_radius": {"skill": "exploration", "label": "Map Radius", "per": 0.03, "maks": 0.40, "jenis": "peratus"},
	"mechanic_wear": {"skill": "mechanic", "label": "Machine Wear", "per": -0.01, "maks": 0.20, "jenis": "peratus"},
	"mechanic_repair": {"skill": "mechanic", "label": "Machine Repair", "per": 0.01, "maks": 0.20, "jenis": "peratus"},
}

## Milestone untuk naik ke tahap tertentu. Kata kunci = nama kaunter dalam skill.
## Teks English dipaparkan dalam UI: "Next: mine 50 iron ore (23/50)".
const MILESTONE: Dictionary = {
	"firearm": {5: {"teks": "hit enemies 50 times", "perlu": 50, "kunci": "hits"}},
	"axe_combat": {5: {"teks": "hit enemies with an axe 50 times", "perlu": 50, "kunci": "aksi"}},
	"marksman": {5: {"teks": "hit enemies from 100 px or more 30 times", "perlu": 30, "kunci": "hits"}},
	"drone_operation": {5: {"teks": "get 20 drone kills", "perlu": 20, "kunci": "kills"}},
	"hunting": {5: {"teks": "kill 30 mobs", "perlu": 30, "kunci": "kills"}},
	"toughness": {5: {"teks": "survive 30 hits", "perlu": 30, "kunci": "hits"}},
	"mining": {
		5: {"teks": "mine 50 iron ore", "perlu": 50, "kunci": "iron_ore"},
		10: {"teks": "mine 20 meteorite ice", "perlu": 20, "kunci": "meteorite_ice"},
	},
	"prospecting": {5: {"teks": "find 20 rare ores", "perlu": 20, "kunci": "rare"}},
	"ship_mining": {5: {"teks": "mine 100 times with a ship", "perlu": 100, "kunci": "aksi"}},
	"harvesting": {5: {"teks": "harvest 50 trees or crops", "perlu": 50, "kunci": "aksi"}},
	"fishing": {5: {"teks": "catch 20 fish", "perlu": 20, "kunci": "aksi"}},
	"salvage": {5: {"teks": "repair or scrap 20 items", "perlu": 20, "kunci": "aksi"}},
	"smelting": {5: {"teks": "smelt 30 iron ingots", "perlu": 30, "kunci": "iron_ingot"}},
	"fabrication": {5: {"teks": "craft 20 items", "perlu": 20, "kunci": "aksi"}},
	"cooking": {5: {"teks": "cook 10 protein drinks", "perlu": 10, "kunci": "protein_drink"}},
	"construction": {5: {"teks": "build 10 structures", "perlu": 10, "kunci": "aksi"}},
	"power_systems": {5: {"teks": "install or use 10 machines", "perlu": 10, "kunci": "aksi"}},
	"suit_systems": {5: {"teks": "spend 300s in the vacuum", "perlu": 300, "kunci": "aksi"}},
	"jetpack": {5: {"teks": "fly with the jetpack for 120s", "perlu": 120, "kunci": "aksi"}},
	"athletics": {5: {"teks": "travel 1000m", "perlu": 1000, "kunci": "aksi"}},
	"logistics": {5: {"teks": "move items to storage 20 times", "perlu": 20, "kunci": "aksi"}},
	"survivalist": {5: {"teks": "eat or drink 30 times", "perlu": 30, "kunci": "aksi"}},
	"exploration": {5: {"teks": "discover 5 new areas", "perlu": 5, "kunci": "aksi"}},
	"mechanic": {5: {"teks": "use or repair machines 20 times", "perlu": 20, "kunci": "aksi"}},
}

## Hook aksi -> skill, XP (1-3) dan kaunter. Semua pemberian XP melalui catat().
const AKSI: Dictionary = {
	"firearm_hit": {"skill": "firearm", "xp": 1, "kaunter": "hits"},
	"marksman_hit": {"skill": "marksman", "xp": 2, "kaunter": "hits"},
	"axe_hit": {"skill": "axe_combat", "xp": 2, "kaunter": "aksi"},
	"drone_hit": {"skill": "drone_operation", "xp": 1, "kaunter": "aksi"},
	"drone_kill": {"skill": "drone_operation", "xp": 3, "kaunter": "kills"},
	"mob_kill": {"skill": "hunting", "xp": 3, "kaunter": "kills"},
	"damage_taken": {"skill": "toughness", "xp": 1, "kaunter": "hits"},
	"mine_ore": {"skill": "mining", "xp": 1, "kaunter": "ore"},
	"mine_iron": {"skill": "mining", "xp": 1, "kaunter": "iron_ore"},
	"mine_ice": {"skill": "mining", "xp": 1, "kaunter": "meteorite_ice"},
	"prospect_rare": {"skill": "prospecting", "xp": 3, "kaunter": "rare"},
	"ship_mine": {"skill": "ship_mining", "xp": 1, "kaunter": "aksi"},
	"harvest": {"skill": "harvesting", "xp": 1, "kaunter": "aksi"},
	"fish": {"skill": "fishing", "xp": 2, "kaunter": "aksi"},
	"salvage": {"skill": "salvage", "xp": 2, "kaunter": "aksi"},
	"smelt": {"skill": "smelting", "xp": 2, "kaunter": "aksi"},
	"craft": {"skill": "fabrication", "xp": 2, "kaunter": "aksi"},
	"cook": {"skill": "cooking", "xp": 2, "kaunter": "aksi"},
	"build": {"skill": "construction", "xp": 3, "kaunter": "aksi"},
	"power_use": {"skill": "power_systems", "xp": 1, "kaunter": "aksi"},
	"vacuum": {"skill": "suit_systems", "xp": 1, "kaunter": "aksi"},
	"jetpack": {"skill": "jetpack", "xp": 1, "kaunter": "aksi"},
	"travel": {"skill": "athletics", "xp": 1, "kaunter": "aksi"},
	"carry": {"skill": "logistics", "xp": 1, "kaunter": "aksi"},
	"survive": {"skill": "survivalist", "xp": 1, "kaunter": "aksi"},
	"explore": {"skill": "exploration", "xp": 3, "kaunter": "aksi"},
	"machine": {"skill": "mechanic", "xp": 1, "kaunter": "aksi"},
}

## Data skill kosong: semua 24 skill level 1, XP 0.
static func lalai() -> Dictionary:
	var skills: Dictionary = {}
	for s in SENARAI:
		skills[str(s["id"])] = {"level": 1, "xp": 0, "counters": {}}
	return {"skills": skills}

## Normalisasi data skill (termasuk save lama tanpa skill -> default selamat).
static func normalis_data(nilai) -> Dictionary:
	var hasil: Dictionary = lalai()
	if typeof(nilai) != TYPE_DICTIONARY:
		return hasil
	var d: Dictionary = nilai
	var sumber: Dictionary = {}
	if typeof(d.get("skills", null)) == TYPE_DICTIONARY:
		sumber = d.get("skills", {})
	else:
		# Terima juga bentuk rata {id: {level, xp, counters}}.
		sumber = d
	var skills: Dictionary = hasil["skills"]
	for id in skills.keys():
		var mentah = sumber.get(id, null)
		if typeof(mentah) != TYPE_DICTIONARY:
			continue
		var m: Dictionary = mentah
		var level: int = clampi(int(m.get("level", 1)), 1, MAX_LEVEL)
		var xp: int = maxi(0, int(m.get("xp", 0)))
		var kaunter: Dictionary = {}
		if typeof(m.get("counters", null)) == TYPE_DICTIONARY:
			for k in (m.get("counters", {}) as Dictionary).keys():
				kaunter[str(k)] = maxi(0, int((m.get("counters", {}) as Dictionary)[k]))
		skills[id] = {"level": level, "xp": xp, "counters": kaunter}
	return hasil

## XP yang perlu untuk naik dari `level` ke `level + 1`: 80 * level.
static func xp_untuk_level(level: int) -> int:
	return XP_PER_LEVEL * maxi(level, 1)

static func data_skill(state: Dictionary, id: String) -> Dictionary:
	if state == null:
		return {"level": 1, "xp": 0, "counters": {}}
	var skills = state.get("skills", {})
	if typeof(skills) == TYPE_DICTIONARY and typeof((skills as Dictionary).get(id, null)) == TYPE_DICTIONARY:
		return (skills as Dictionary)[id]
	return {"level": 1, "xp": 0, "counters": {}}

static func level(state: Dictionary, id: String) -> int:
	return clampi(int(data_skill(state, id).get("level", 1)), 1, MAX_LEVEL)

static func xp(state: Dictionary, id: String) -> int:
	return maxi(0, int(data_skill(state, id).get("xp", 0)))

static func kaunter(state: Dictionary, id: String, kunci: String) -> int:
	var counters = data_skill(state, id).get("counters", {})
	if typeof(counters) != TYPE_DICTIONARY:
		return 0
	return maxi(0, int((counters as Dictionary).get(kunci, 0)))

static func _lulus_milestone(state: Dictionary, id: String, tahap: int) -> bool:
	var senarai = MILESTONE.get(id, {})
	if typeof(senarai) != TYPE_DICTIONARY:
		return true
	var m = (senarai as Dictionary).get(tahap, {})
	if typeof(m) != TYPE_DICTIONARY or (m as Dictionary).is_empty():
		return true
	return kaunter(state, id, str(m.get("kunci", "aksi"))) >= int(m.get("perlu", 0))

static func _semak_naik(state: Dictionary, id: String) -> bool:
	var skills = state.get("skills", {})
	if typeof(skills) != TYPE_DICTIONARY or not (skills as Dictionary).has(id):
		return false
	var d: Dictionary = (skills as Dictionary)[id]
	var ubah: bool = false
	while int(d.get("level", 1)) < MAX_LEVEL:
		var tahap: int = int(d.get("level", 1))
		var perlu: int = xp_untuk_level(tahap)
		if int(d.get("xp", 0)) < perlu:
			break
		if not _lulus_milestone(state, id, tahap + 1):
			break
		d["xp"] = int(d.get("xp", 0)) - perlu
		d["level"] = tahap + 1
		ubah = true
	return ubah

## Tambah XP untuk satu aksi (melalui jadual AKSI). XP dan kaunter sentiasa
## disimpan walaupun level tersekat oleh milestone. Pulang true jika berubah.
static func catat(state: Dictionary, aksi: String, jumlah: int = 1, kunci_tambahan: String = "") -> bool:
	if state == null or not state.has("skills") or jumlah <= 0:
		return false
	if not AKSI.has(aksi):
		return false
	var spec: Dictionary = AKSI[aksi]
	var id: String = str(spec.get("skill", ""))
	var skills = state.get("skills", {})
	if typeof(skills) != TYPE_DICTIONARY or not (skills as Dictionary).has(id):
		return false
	var d: Dictionary = (skills as Dictionary)[id]
	var kaunter: Dictionary = d.get("counters", {})
	if typeof(kaunter) != TYPE_DICTIONARY:
		kaunter = {}
		(d as Dictionary)["counters"] = kaunter
	var kira: Dictionary = {"aksi": jumlah}
	var kunci: String = str(spec.get("kaunter", "aksi"))
	if kunci != "aksi":
		kira[kunci] = int(kira.get(kunci, 0)) + jumlah
	if kunci_tambahan != "" and kunci_tambahan != "aksi":
		kira[kunci_tambahan] = int(kira.get(kunci_tambahan, 0)) + jumlah
	for k in kira.keys():
		kaunter[k] = int(kaunter.get(k, 0)) + int(kira[k])
	if int(d.get("level", 1)) < MAX_LEVEL:
		d["xp"] = int(d.get("xp", 0)) + int(spec.get("xp", 1)) * jumlah
	_semak_naik(state, id)
	return true

## Tambah kaunter sahaja (contoh detik vakum/terbang) tanpa memberi XP.
static func catat_kaunter(state: Dictionary, id: String, kunci: String, jumlah: int = 1) -> bool:
	if state == null or not state.has("skills") or jumlah <= 0:
		return false
	var skills = state.get("skills", {})
	if typeof(skills) != TYPE_DICTIONARY or not (skills as Dictionary).has(id):
		return false
	var d: Dictionary = (skills as Dictionary)[id]
	var kaunter = d.get("counters", {})
	if typeof(kaunter) != TYPE_DICTIONARY:
		kaunter = {}
		d["counters"] = kaunter
	(kaunter as Dictionary)[kunci] = int((kaunter as Dictionary).get(kunci, 0)) + jumlah
	_semak_naik(state, id)
	return true

## Semak semula kenaikan level (contoh selepas milestone kaunter bertambah).
static func semak_naik(state: Dictionary, id: String) -> bool:
	return _semak_naik(state, id)

## Nilai satu kesan berpusat: (level - 1) * per, dihadkan kepada +/- maks.
static func nilai(state: Dictionary, kunci: String) -> float:
	if not EFEK.has(kunci):
		return 0.0
	var spec: Dictionary = EFEK[kunci]
	var lv: int = level(state, str(spec.get("skill", "")))
	var mentah: float = float(lv - 1) * float(spec.get("per", 0.0))
	var had: float = absf(float(spec.get("maks", 0.0)))
	if float(spec.get("per", 0.0)) < 0.0:
		return -minf(absf(mentah), had)
	return minf(mentah, had)

static func darab(state: Dictionary, kunci: String) -> float:
	return 1.0 + nilai(state, kunci)

## Kadar masa untuk efek negatif (contoh Smelt Time -6% -> 1 / 0.94).
static func kadar_masa(state: Dictionary, kunci: String) -> float:
	return 1.0 / maxf(0.5, 1.0 + nilai(state, kunci))

## Teks milestone tersekat untuk satu skill. Kosong jika tiada sekatan.
static func info_milestone(state: Dictionary, id: String) -> Dictionary:
	var d: Dictionary = data_skill(state, id)
	var lv: int = clampi(int(d.get("level", 1)), 1, MAX_LEVEL)
	if lv >= MAX_LEVEL:
		return {}
	if int(d.get("xp", 0)) < xp_untuk_level(lv):
		return {}
	var senarai = MILESTONE.get(id, {})
	if typeof(senarai) != TYPE_DICTIONARY:
		return {}
	var m = (senarai as Dictionary).get(lv + 1, {})
	if typeof(m) != TYPE_DICTIONARY or (m as Dictionary).is_empty():
		return {}
	if _lulus_milestone(state, id, lv + 1):
		return {}
	var kunci: String = str(m.get("kunci", "aksi"))
	var perlu: int = int(m.get("perlu", 0))
	return {
		"teks": str(m.get("teks", "")),
		"sekarang": kaunter(state, id, kunci),
		"perlu": perlu,
		"ayat": "Next: %s (%d/%d)" % [str(m.get("teks", "")), kaunter(state, id, kunci), perlu],
	}

## Teks milestone tersekat (ayat penuh) atau "".
static func teks_milestone(state: Dictionary, id: String) -> String:
	var info: Dictionary = info_milestone(state, id)
	return str(info.get("ayat", ""))

static func _format_angka(nilai_efek: float, jenis: String, unit: String) -> String:
	if jenis == "peratus":
		var p: float = nilai_efek * 100.0
		if absf(p) < 0.05:
			return "+0%"
		if absf(p - round(p)) < 0.05:
			return "%+d%%" % int(round(p))
		return "%+.1f%%" % p
	if absf(nilai_efek - round(nilai_efek)) < 0.05:
		return "%+d %s" % [int(round(nilai_efek)), unit]
	return "%+.1f %s" % [nilai_efek, unit]

## Teks efek sekarang dalam English, contoh "Mining Speed +6%".
static func teks_efek(state: Dictionary, id: String) -> String:
	var bahagian: Array[String] = []
	for kunci in EFEK.keys():
		var spec: Dictionary = EFEK[kunci]
		if str(spec.get("skill", "")) != id:
			continue
		var v: float = nilai(state, str(kunci))
		# Elak "-0%" apabila level 1.
		var mentah: float = 0.0 if absf(v) < 0.000001 else v
		bahagian.append("%s %s" % [str(spec.get("label", kunci)),
			_format_angka(mentah, str(spec.get("jenis", "peratus")), str(spec.get("unit", "")))])
	return ", ".join(bahagian)

## Ringkasan ringkas untuk tanda perubahan UI/autosave.
static func tanda(state: Dictionary) -> String:
	var bahagian: Array[String] = []
	for s in SENARAI:
		var id: String = str(s["id"])
		var d: Dictionary = data_skill(state, id)
		bahagian.append("%s:%d:%d:%s" % [id, int(d.get("level", 1)), int(d.get("xp", 0)),
			str(d.get("counters", {}))])
	return "|".join(bahagian)

static func kategori_skill(kategori: String) -> Array[Dictionary]:
	var hasil: Array[Dictionary] = []
	for s in SENARAI:
		if str(s.get("kategori", "")) == kategori:
			hasil.append(s)
	return hasil


## --- Helper skill untuk sistem gameplay (SP & MP) ---
static func _manager_tempatan() -> Node:
	var pokok := Engine.get_main_loop() as SceneTree
	if pokok == null:
		return null
	return pokok.root.get_node_or_null("SkillManager")

static func nilai_tempatan(kunci: String) -> float:
	var sm := _manager_tempatan()
	if sm == null:
		return 0.0
	return float(sm.call("efek", kunci))

static func darab_tempatan(kunci: String) -> float:
	var sm := _manager_tempatan()
	if sm == null:
		return 1.0
	return float(sm.call("darab", kunci))

static func kadar_masa_tempatan(kunci: String) -> float:
	var sm := _manager_tempatan()
	if sm == null:
		return 1.0
	return float(sm.call("kadar_masa", kunci))

static func catat_tempatan(aksi: String, jumlah: int = 1, kunci_tambahan: String = "") -> bool:
	var sm := _manager_tempatan()
	if sm == null:
		return false
	return bool(sm.call("tambah_aksi", aksi, jumlah, kunci_tambahan))

static func faktor_serakan(efek: float) -> float:
	return clampf(1.0 + efek, 0.0, 1.0)

static func sudut_serakan_deg(efek: float, asas_deg: float, roll: float) -> float:
	var r := clampf(roll, 0.0, 1.0)
	return (r * 2.0 - 1.0) * asas_deg * faktor_serakan(efek)

static func arah_serakan(arah: Vector2, efek: float, asas_deg: float, roll: float) -> Vector2:
	if arah.length() <= 0.001:
		arah = Vector2.RIGHT
	return arah.normalized().rotated(deg_to_rad(sudut_serakan_deg(efek, asas_deg, roll))).normalized()

static func bilangan_drop_bonus(efek: float, roll: float) -> int:
	return 2 if clampf(roll, 0.0, 1.0) < clampf(efek, 0.0, 1.0) else 1

static func susut_berkesan(n: int, faktor_wear: float, roll: float) -> int:
	if n <= 0:
		return 0
	var f := clampf(faktor_wear, 0.0, 1.0)
	if f >= 0.999999:
		return n
	var disimpan := 1 if clampf(roll, 0.0, 1.0) < (1.0 - f) else 0
	return maxi(0, n - disimpan)

static func kos_dengan_faktor(kos: int, faktor: float) -> int:
	if kos <= 0:
		return 0
	return maxi(1, int(round(float(kos) * clampf(faktor, 0.1, 2.0))))
