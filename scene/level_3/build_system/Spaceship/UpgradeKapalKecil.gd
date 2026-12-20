extends RefCounted

## Peraturan bersama upgrade Small Spaceship (kapal kecil): 4 cabang, 5 level,
## kos bahan yang naik ikut level, dan formula kesan setiap level. Dipakai oleh
## panel upgrade kapal kecil, SpaceshipActual (kesan dalam permainan + simpanan SP)
## dan server multiplayer, jadi nilai yang ditunjuk dan nilai sebenar sentiasa sama.

const LEVEL_MAKS: int = 5
const ID: Array[String] = ["tenaga", "kelajuan", "kerosakan", "hp"]

## Nilai asas kapal kecil (sama dengan SpaceshipActual.tscn dan server_kapal.gd).
const KELAJUAN_ASAS: float = 120.0
const TENAGA_MAKS_ASAS: float = 100.0
const HP_MAKS_ASAS: float = 50.0
const KEROSAKAN_ASAS: float = 1.0

const IKON_TENAGA: String = "res://scene/level_3/build_system/icons/upgrade_efficient_energy.png"
const IKON_KELAJUAN: String = "res://scene/level_3/build_system/icons/upgrade_power_drill.png"
const IKON_KEROSAKAN: String = "res://scene/ui/railgun_icon.svg"
const IKON_HP: String = "res://scene/level_3/build_system/icons/upgrade_reinforced_hull.png"

## Nama, ikon dan penerangan setiap cabang (bahasa Inggeris, sama gaya UI sedia ada).
const MAKLUMAT: Dictionary = {
	"tenaga": {
		"nama": "Energy Capacity",
		"ikon": IKON_TENAGA,
		"teks": "Increases the Small Ship's maximum energy by 25 per level. A larger energy pool lets the ship fly and fire longer between recharges.",
	},
	"kelajuan": {
		"nama": "Engine Speed",
		"ikon": IKON_KELAJUAN,
		"teks": "Increases the Small Ship's movement speed by 12 per level (10% of base speed). The ship reaches places faster with the same energy use per second.",
	},
	"kerosakan": {
		"nama": "Railgun Damage",
		"ikon": IKON_KEROSAKAN,
		"teks": "Increases rail gun damage by 1 per bullet per level. Both ship turrets fire bullets with the new damage.",
	},
	"hp": {
		"nama": "Hull HP",
		"ikon": IKON_HP,
		"teks": "Increases the Small Ship's maximum HP by 20 per level and restores HP to the new maximum.",
	},
}

## Kos bahan asas (harga Level 1). Level berikutnya guna gandaan 1.5x, 2.0x,
## 2.5x, 3.0x pada Level 5. Semua bahan ialah item sedia ada dalam inventori pemain.
const KOS_ASAS: Dictionary = {
	"tenaga": [
		{"id": "item_0009", "nama": "Steel", "ikon": "res://scene/Item/0009Steel/Image_steel.png", "diperlukan": 12},
		{"id": "item_0003", "nama": "Raw Silica", "ikon": "res://scene/Item/0003RawSilica/Image_495.png", "diperlukan": 8},
		{"id": "item_0002", "nama": "Meteorite Ice", "ikon": "res://scene/Item/0002MeteoriteIce/Image_393.png", "diperlukan": 3},
	],
	"kelajuan": [
		{"id": "item_0009", "nama": "Steel", "ikon": "res://scene/Item/0009Steel/Image_steel.png", "diperlukan": 10},
		{"id": "item_0003", "nama": "Raw Silica", "ikon": "res://scene/Item/0003RawSilica/Image_495.png", "diperlukan": 6},
		{"id": "item_0002", "nama": "Meteorite Ice", "ikon": "res://scene/Item/0002MeteoriteIce/Image_393.png", "diperlukan": 4},
	],
	"kerosakan": [
		{"id": "item_0009", "nama": "Steel", "ikon": "res://scene/Item/0009Steel/Image_steel.png", "diperlukan": 15},
		{"id": "item_0003", "nama": "Raw Silica", "ikon": "res://scene/Item/0003RawSilica/Image_495.png", "diperlukan": 6},
		{"id": "item_0002", "nama": "Meteorite Ice", "ikon": "res://scene/Item/0002MeteoriteIce/Image_393.png", "diperlukan": 2},
	],
	"hp": [
		{"id": "item_0009", "nama": "Steel", "ikon": "res://scene/Item/0009Steel/Image_steel.png", "diperlukan": 14},
		{"id": "item_0003", "nama": "Raw Silica", "ikon": "res://scene/Item/0003RawSilica/Image_495.png", "diperlukan": 5},
		{"id": "item_0002", "nama": "Meteorite Ice", "ikon": "res://scene/Item/0002MeteoriteIce/Image_393.png", "diperlukan": 3},
	],
}


static func level_maks(_id: String) -> int:
	return LEVEL_MAKS


static func hadkan_level(id: String, level: int) -> int:
	if not ID.has(id):
		return 0
	return clampi(level, 0, LEVEL_MAKS)


## Kos bahan untuk mencapai `level` (1..LEVEL_MAKS). Harga naik ikut level.
static func kos_level(id: String, level: int) -> Array:
	var hasil: Array = []
	if not ID.has(id) or level < 1 or level > LEVEL_MAKS:
		return hasil
	var asas: Array = KOS_ASAS.get(id, [])
	var kadar: float = 1.0 + 0.5 * float(level - 1)
	for baris in asas:
		var salinan: Dictionary = (baris as Dictionary).duplicate()
		salinan["diperlukan"] = int(ceil(float(baris["diperlukan"]) * kadar - 0.0001))
		hasil.append(salinan)
	return hasil


## Kos untuk naik dari `level_semasa` ke level seterusnya. Kosong bila sudah max.
static func kos_untuk_naik(id: String, level_semasa: int) -> Array:
	if not ID.has(id) or level_semasa >= LEVEL_MAKS:
		return []
	return kos_level(id, level_semasa + 1)


## Energy Capacity: tenaga maksimum = 100 + 25 x level (Lv1 125, Lv5 225).
static func tenaga_maks(level: int) -> float:
	return TENAGA_MAKS_ASAS + 25.0 * float(clampi(level, 0, LEVEL_MAKS))


## Engine Speed: kelajuan = 120 + 12 x level (Lv1 132, Lv5 180).
static func kelajuan(level: int) -> float:
	return KELAJUAN_ASAS + 12.0 * float(clampi(level, 0, LEVEL_MAKS))


## Railgun Damage: damage setiap peluru = 1 + 1 x level (Lv1 2, Lv5 6).
## Nilai integer kerana take_damage mob guna int(amount).
static func kerosakan(level: int) -> float:
	return KEROSAKAN_ASAS + float(clampi(level, 0, LEVEL_MAKS))


## Hull HP: HP maksimum = 50 + 20 x level (Lv1 70, Lv5 150).
static func hp_maks(level: int) -> float:
	return HP_MAKS_ASAS + 20.0 * float(clampi(level, 0, LEVEL_MAKS))


## Nama cabang untuk UI.
static func nama(id: String) -> String:
	return str((MAKLUMAT.get(id, {}) as Dictionary).get("nama", id))


## Ikon cabang untuk UI.
static func ikon(id: String) -> String:
	return str((MAKLUMAT.get(id, {}) as Dictionary).get("ikon", ""))


## Penerangan cabang untuk popup.
static func teks(id: String) -> String:
	return str((MAKLUMAT.get(id, {}) as Dictionary).get("teks", ""))


## Ringkasan kesan satu stat pada satu level (bahasa Inggeris).
static func kesan(id: String, level: int) -> String:
	match id:
		"tenaga":
			return "%d max energy" % int(tenaga_maks(level))
		"kelajuan":
			return "%d speed" % int(kelajuan(level))
		"kerosakan":
			return "%d damage per bullet" % int(kerosakan(level))
		"hp":
			return "%d max HP" % int(hp_maks(level))
	return ""
