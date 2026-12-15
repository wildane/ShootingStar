extends RefCounted

## Peraturan bersama upgrade Mining Ship: level 1 hingga 10, kos bahan yang naik
## ikut level, dan formula kesan setiap level. Dipakai oleh SpaceFactory (kad,
## popup, potongan bahan) dan MiningShipActual (kesan dalam permainan), jadi
## nilai yang ditunjuk dan nilai sebenar sentiasa sama.

const LEVEL_MAKS: int = 10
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


## Kos bahan untuk mencapai `level` (1..10). Harga naik ikut level.
static func kos_level(id: String, level: int) -> Array:
	var hasil: Array = []
	if level < 1 or level > LEVEL_MAKS:
		return hasil
	var asas: Array = KOS_ASAS.get(id, [])
	var kadar: float = 1.0 + 0.5 * float(level - 1)
	for baris in asas:
		var salinan: Dictionary = (baris as Dictionary).duplicate()
		salinan["diperlukan"] = int(ceil(float(baris["diperlukan"]) * kadar - 0.0001))
		hasil.append(salinan)
	return hasil


## Kos untuk naik dari `level_semasa` ke level seterusnya. Kosong bila sudah
## Level 10 (tiada level lagi).
static func kos_untuk_naik(id: String, level_semasa: int) -> Array:
	if level_semasa >= LEVEL_MAKS:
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


## Damage gerudi kepada mob setiap ketukan. Asas 3 damage (Reinforced Drill
## Lv1). Setiap level Reinforced Drill selepas Lv1 tambah +1 damage, dan
## Power Drill tambah +2 damage setiap level.
static func damage_gerudi(level_gerudi: int, level_power: int) -> int:
	var bonus_gerudi: int = 0
	if level_gerudi > 1:
		bonus_gerudi = level_gerudi - 1
	return 3 + bonus_gerudi + bonus_power_drill(level_power)
