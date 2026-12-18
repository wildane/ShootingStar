extends RefCounted

## Peraturan bersama upgrade Mining Ship: level 1 hingga 10, kos bahan yang naik
## ikut level, dan formula kesan setiap level. Dipakai oleh SpaceFactory (kad,
## popup, potongan bahan), MiningShipActual (kesan dalam permainan) dan server
## multiplayer, jadi nilai yang ditunjuk dan nilai sebenar sentiasa sama.
## Reinforced Drill (gerudi) hanya boleh dibeli SEKALI (Level 1 sahaja).

const LEVEL_MAKS: int = 10
const LEVEL_MAKS_GERUDI: int = 1
const ID: Array[String] = ["gerudi", "efisien_tenaga", "reinforced_hull",
	"harvest_module", "power_drill"]

const IKON_GERUDI: String = "res://scene/level_3/build_system/icons/upgrade_reinforced_drill.png"
const IKON_EFISIEN: String = "res://scene/level_3/build_system/icons/upgrade_efficient_energy.png"
const IKON_HULL: String = "res://scene/level_3/build_system/icons/upgrade_reinforced_hull.png"
const IKON_HARVEST: String = "res://scene/level_3/build_system/icons/upgrade_harvest_module.png"
const IKON_POWER: String = "res://scene/level_3/build_system/icons/upgrade_power_drill.png"

## Kos bahan asas (harga Level 1). Level berikutnya guna gandaan 1.5x, 2.0x,
## 2.5x ... sehingga 5.5x pada Level 10.
const KOS_ASAS: Dictionary = {
	"gerudi": [
		{"id": "item_0009", "nama": "Steel", "ikon": "res://scene/Item/0009Steel/Image_steel.png", "diperlukan": 10},
		{"id": "item_0003", "nama": "Raw Silica", "ikon": "res://scene/Item/0003RawSilica/Image_495.png", "diperlukan": 6},
		{"id": "item_0002", "nama": "Meteorite Ice", "ikon": "res://scene/Item/0002MeteoriteIce/Image_393.png", "diperlukan": 2},
	],
	"efisien_tenaga": [
		{"id": "item_0009", "nama": "Steel", "ikon": "res://scene/Item/0009Steel/Image_steel.png", "diperlukan": 8},
		{"id": "item_0003", "nama": "Raw Silica", "ikon": "res://scene/Item/0003RawSilica/Image_495.png", "diperlukan": 8},
		{"id": "item_0002", "nama": "Meteorite Ice", "ikon": "res://scene/Item/0002MeteoriteIce/Image_393.png", "diperlukan": 2},
	],
	"reinforced_hull": [
		{"id": "item_0009", "nama": "Steel", "ikon": "res://scene/Item/0009Steel/Image_steel.png", "diperlukan": 12},
		{"id": "item_0003", "nama": "Raw Silica", "ikon": "res://scene/Item/0003RawSilica/Image_495.png", "diperlukan": 4},
		{"id": "item_0002", "nama": "Meteorite Ice", "ikon": "res://scene/Item/0002MeteoriteIce/Image_393.png", "diperlukan": 3},
	],
	"harvest_module": [
		{"id": "item_0009", "nama": "Steel", "ikon": "res://scene/Item/0009Steel/Image_steel.png", "diperlukan": 10},
		{"id": "item_0003", "nama": "Raw Silica", "ikon": "res://scene/Item/0003RawSilica/Image_495.png", "diperlukan": 8},
		{"id": "item_0002", "nama": "Meteorite Ice", "ikon": "res://scene/Item/0002MeteoriteIce/Image_393.png", "diperlukan": 4},
	],
	"power_drill": [
		{"id": "item_0009", "nama": "Steel", "ikon": "res://scene/Item/0009Steel/Image_steel.png", "diperlukan": 12},
		{"id": "item_0003", "nama": "Raw Silica", "ikon": "res://scene/Item/0003RawSilica/Image_495.png", "diperlukan": 10},
		{"id": "item_0002", "nama": "Meteorite Ice", "ikon": "res://scene/Item/0002MeteoriteIce/Image_393.png", "diperlukan": 4},
	],
}


## Had level bagi satu id upgrade: Reinforced Drill sekali sahaja, lain-lain 10.
static func level_maks(id: String) -> int:
	if id == "gerudi":
		return LEVEL_MAKS_GERUDI
	return LEVEL_MAKS


## Hadkan nilai level simpanan/server kepada had id itu (0..level_maks).
static func hadkan_level(id: String, level: int) -> int:
	return clampi(level, 0, level_maks(id))


## Kos bahan untuk mencapai `level` (1..had id). Harga naik ikut level.
static func kos_level(id: String, level: int) -> Array:
	var hasil: Array = []
	if level < 1 or level > level_maks(id):
		return hasil
	var asas: Array = KOS_ASAS.get(id, [])
	var kadar: float = 1.0 + 0.5 * float(level - 1)
	for baris in asas:
		var salinan: Dictionary = (baris as Dictionary).duplicate()
		salinan["diperlukan"] = int(ceil(float(baris["diperlukan"]) * kadar - 0.0001))
		hasil.append(salinan)
	return hasil


## Kos untuk naik dari `level_semasa` ke level seterusnya. Kosong bila sudah
## mencapai had id itu (Reinforced Drill Lv1, lain-lain Level 10).
static func kos_untuk_naik(id: String, level_semasa: int) -> Array:
	if level_semasa >= level_maks(id):
		return []
	return kos_level(id, level_semasa + 1)


## Efficient Energy: peratus tenaga bergerak yang dijimatkan (0.20 pada Lv1,
## 0.40 pada Lv5, 0.65 pada Lv10).
static func tokokan_tenaga(level: int) -> float:
	var l: int = clampi(level, 0, LEVEL_MAKS)
	if l <= 0:
		return 0.0
	return 0.15 + 0.05 * float(l)


## Faktor penggunaan tenaga bergerak (Lv1 0.80, Lv5 0.60, Lv10 0.35).
static func faktor_tenaga(level: int) -> float:
	return 1.0 - tokokan_tenaga(level)


## Reinforced Hull: HP maksimum = 50 + 25 x level (Lv1 75, Lv5 175, Lv10 300).
static func hp_maks(level: int) -> float:
	return 50.0 + 25.0 * float(maxi(level, 0))


## Harvest Module: tambahan hasil = 25% x level (Lv1 25%, Lv5 125%, Lv10 250%).
static func peratus_harvest(level: int) -> float:
	return 0.25 * float(maxi(level, 0))


## Pengganda jumlah drop (Lv1 1.25x, Lv5 2.25x, Lv10 3.50x).
static func pengganda_harvest(level: int) -> float:
	return 1.0 + peratus_harvest(level)


## Power Drill: tambah 2 damage setiap ketukan bagi setiap level (Lv1 +2,
## Lv5 +10, Lv10 +20).
static func bonus_power_drill(level: int) -> int:
	return 2 * maxi(level, 0)


## Damage gerudi kepada mob setiap ketukan. Reinforced Drill sekali (Lv1)
## memberi 3 damage asas; Power Drill menambah +2 damage setiap level.
## Formula lama yang menambah damage ikut level Reinforced Drill dibuang.
static func damage_gerudi(_level_gerudi: int, level_power: int) -> int:
	return 3 + bonus_power_drill(clampi(level_power, 0, LEVEL_MAKS))
