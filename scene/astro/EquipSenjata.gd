class_name EquipSenjata
extends RefCounted

## Logik kongsi SP & MP untuk slot Tool / Weapon: drone dan Gun masuk slot
## Weapon; item lain (tool) masuk slot Tool. Satu item satu slot. Item yang
## sedang dipakai tidak lagi berada dalam beg; unequip mengembalikannya ke beg.

const SLOTS: Array = ["tool", "weapon"]
const META_SLOT: String = "pilihan_tool_weapon"
const META_DATA: String = "tool_weapon_data"
const ID_PISTOL: String = "item_0043"
const DRONE_IDS: Array = ["drone_ringan", "drone_sederhana", "drone_berat"]
const IKON_DRON: Texture2D = preload("res://scene/WeaponAttachment/Drone/Image_836.png")
const IKON_PISTOL: Texture2D = preload("res://scene/Item/0043Pistol/Image_pistol.png")
const PistolVisualRef := preload("res://scene/astro/PistolVisual.gd")

const DATA_DRONE: Dictionary = {
	"drone_ringan": {
		"nama": "Light Drone",
		"ikon_path": "res://scene/WeaponAttachment/Drone/Image_836.png",
		"scene_path": "res://scene/WeaponAttachment/Drone/item/DroneRinganItem.tscn",
	},
	"drone_sederhana": {
		"nama": "Medium Drone",
		"ikon_path": "res://scene/WeaponAttachment/Drone/Image_836.png",
		"scene_path": "res://scene/WeaponAttachment/Drone/item/DroneSederhanaItem.tscn",
	},
	"drone_berat": {
		"nama": "Heavy Drone",
		"ikon_path": "res://scene/WeaponAttachment/Drone/Image_836.png",
		"scene_path": "res://scene/WeaponAttachment/Drone/item/DroneBeratItem.tscn",
	},
}

const IKON_MENGIKUT_ID: Dictionary = {
	"item_0001": "res://scene/Item/0001BasicIronOre/Image_959.png",
	"item_0002": "res://scene/Item/0002MeteoriteIce/Image_393.png",
	"item_0003": "res://scene/Item/0003RawSilica/Image_495.png",
	"item_0004": "res://scene/Item/0004Geode/Image_129.png",
	"item_0009": "res://scene/Item/0009Steel/Image_steel.png",
}

static func adalah_weapon(id_item: String) -> bool:
	return id_item.begins_with("drone_") or id_item == ID_PISTOL

## Slot yang sah untuk satu id item: \"weapon\" atau \"tool\".
static func slot_untuk_id(id_item: String) -> String:
	if id_item.is_empty():
		return ""
	return "weapon" if adalah_weapon(id_item) else "tool"

static func _item_meta(pemain: Node) -> Dictionary:
	if pemain == null or not is_instance_valid(pemain):
		return {}
	var mentah = pemain.get_meta(META_SLOT, {})
	if typeof(mentah) != TYPE_DICTIONARY:
		return {}
	var hasil: Dictionary = {}
	var d: Dictionary = mentah
	for slot in SLOTS:
		var id_item: String = str(d.get(slot, ""))
		if id_item != "":
			hasil[slot] = id_item
	return hasil

## {slot: id_item} yang sedang di-equip pada pemain.
static func slot_items(pemain: Node) -> Dictionary:
	var hasil: Dictionary = {"tool": "", "weapon": ""}
	var ada: Dictionary = _item_meta(pemain)
	for slot in SLOTS:
		hasil[slot] = str(ada.get(slot, ""))
	return hasil

static func item_slot(pemain: Node, slot: String) -> String:
	if not SLOTS.has(slot):
		return ""
	return str(slot_items(pemain).get(slot, ""))

## Id senjata yang sedang diaktifkan pada tangan pemain ("" = tiada).
static func senjata_aktif(pemain: Node) -> String:
	return PistolVisualRef.senjata_aktif(pemain)

## Benar bila Gun di-equip dalam slot Weapon DAN diaktifkan pada tangan.
static func pistol_aktif(pemain: Node) -> bool:
	return item_slot(pemain, "weapon") == ID_PISTOL and senjata_aktif(pemain) == ID_PISTOL

## Aktifkan atau simpan senjata di tangan. Hanya item yang benar-benar berada
## dalam slot Weapon boleh diaktifkan; selain itu pistol disembunyikan. Logik
## ini dikongsi SP & MP dan sedia untuk logik tembakan kemudian.
static func set_senjata_aktif(pemain: Node, id_item: String) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var sah: bool = id_item == ID_PISTOL and item_slot(pemain, "weapon") == ID_PISTOL
	PistolVisualRef.set_senjata(pemain, ID_PISTOL if sah else "")

static func ada_di_slot(pemain: Node, id_item: String) -> bool:
	if id_item.is_empty():
		return false
	for nilai in slot_items(pemain).values():
		if str(nilai) == id_item:
			return true
	return false

static func _data_meta(pemain: Node) -> Dictionary:
	if pemain == null or not is_instance_valid(pemain):
		return {}
	var mentah = pemain.get_meta(META_DATA, {})
	if typeof(mentah) != TYPE_DICTIONARY:
		return {}
	return (mentah as Dictionary).duplicate(true)

## Data item yang disimpan untuk satu slot (nama, ikon, dll).
static func data_slot(pemain: Node, slot: String) -> Dictionary:
	var peta: Dictionary = _data_meta(pemain)
	var mentah = peta.get(slot, {})
	if typeof(mentah) == TYPE_DICTIONARY:
		return (mentah as Dictionary).duplicate(true)
	return {}

static func data_items(pemain: Node) -> Dictionary:
	return _data_meta(pemain)

## Data item lalai jika snapshot penuh tiada (cth. selepas relog MP).
static func data_lalai(id_item: String) -> Dictionary:
	if id_item.is_empty():
		return {}
	if DATA_DRONE.has(id_item):
		var d: Dictionary = DATA_DRONE[id_item]
		return {
			"id": id_item,
			"nama": str(d.get("nama", id_item)),
			"ikon": IKON_DRON,
			"ikon_path": str(d.get("ikon_path", "")),
			"scene_path": str(d.get("scene_path", "")),
			"kuantiti": 1,
		}
	if id_item == ID_PISTOL:
		return {
			"id": id_item,
			"nama": "Gun",
			"ikon": IKON_PISTOL,
			"ikon_path": "res://scene/Item/0043Pistol/Image_pistol.png",
			"scene_path": "res://scene/Item/0043Pistol/0043Pistol.tscn",
			"kuantiti": 1,
		}
	var ikon_path: String = str(IKON_MENGIKUT_ID.get(id_item, ""))
	var ikon: Texture2D = null
	if ikon_path != "" and ResourceLoader.exists(ikon_path):
		var tex = load(ikon_path)
		if tex is Texture2D:
			ikon = tex as Texture2D
	return {
		"id": id_item,
		"nama": id_item,
		"ikon": ikon,
		"ikon_path": ikon_path,
		"scene_path": "",
		"kuantiti": 1,
	}

static func _data_bersih(data: Dictionary, id_item: String) -> Dictionary:
	var lalai: Dictionary = data_lalai(id_item)
	var hasil: Dictionary = {
		"id": id_item,
		"nama": str(data.get("nama", lalai.get("nama", id_item))),
		"ikon": data.get("ikon"),
		"ikon_path": str(data.get("ikon_path", lalai.get("ikon_path", ""))),
		"scene_path": str(data.get("scene_path", lalai.get("scene_path", ""))),
		"kuantiti": 1,
	}
	if not (hasil["ikon"] is Texture2D) and str(hasil.get("ikon_path", "")) != "":
		var laluan := str(hasil["ikon_path"])
		if ResourceLoader.exists(laluan):
			var tex = load(laluan)
			if tex is Texture2D:
				hasil["ikon"] = tex as Texture2D
	if not (hasil["ikon"] is Texture2D) and lalai.get("ikon") is Texture2D:
		hasil["ikon"] = lalai["ikon"]
	return hasil

## Set satu slot. `data` (jika ada) disimpan sebagai snapshot untuk UI.
static func set_slot(pemain: Node, slot: String, id_item: String, data: Dictionary = {}) -> void:
	if pemain == null or not is_instance_valid(pemain) or not SLOTS.has(slot):
		return
	var items: Dictionary = slot_items(pemain)
	items[slot] = id_item
	var bersih: Dictionary = {}
	for s in SLOTS:
		var v := str(items.get(s, ""))
		if v != "":
			bersih[s] = v
	pemain.set_meta(META_SLOT, bersih)
	var peta: Dictionary = _data_meta(pemain)
	if id_item == "":
		peta.erase(slot)
	elif not data.is_empty():
		peta[slot] = _data_bersih(data, id_item)
	elif not peta.has(slot) or str((peta.get(slot, {}) as Dictionary).get("id", "")) != id_item:
		peta[slot] = data_lalai(id_item)
	pemain.set_meta(META_DATA, peta)
	if slot == "weapon":
		# Equip atau tukar item Weapon: pistol sentiasa bermula tersimpan.
		PistolVisualRef.set_senjata(pemain, "")

## Tetapkan kedua-dua slot sekali gus (sync pemain jauh / pulih relog).
static func set_slot_items(pemain: Node, items: Dictionary, data_map: Dictionary = {}) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var bersih: Dictionary = {}
	var lama: Dictionary = _data_meta(pemain)
	var peta: Dictionary = {}
	for slot in SLOTS:
		var id_item: String = str(items.get(slot, "")) if typeof(items) == TYPE_DICTIONARY else ""
		if id_item == "":
			continue
		bersih[slot] = id_item
		if typeof(data_map) == TYPE_DICTIONARY and typeof(data_map.get(slot, null)) == TYPE_DICTIONARY:
			peta[slot] = _data_bersih(data_map.get(slot, {}), id_item)
		elif typeof(lama.get(slot, null)) == TYPE_DICTIONARY \
				and str((lama.get(slot, {}) as Dictionary).get("id", "")) == id_item:
			peta[slot] = lama.get(slot)
		else:
			peta[slot] = data_lalai(id_item)
	pemain.set_meta(META_SLOT, bersih)
	pemain.set_meta(META_DATA, peta)
	# Sinkron slot (termasuk relog MP): pistol kekal tersimpan sehingga
	# pemain mengaktifkannya melalui butang Weapon Attachment.
	PistolVisualRef.set_senjata(pemain, "")

## Data JSON-safe untuk simpan SP (tanpa Texture2D).
static func data_untuk_simpan(pemain: Node) -> Dictionary:
	var hasil: Dictionary = {}
	var peta: Dictionary = _data_meta(pemain)
	for slot in SLOTS:
		var mentah = peta.get(slot, null)
		if typeof(mentah) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = mentah
		hasil[slot] = {
			"id": str(d.get("id", "")),
			"nama": str(d.get("nama", "")),
			"ikon_path": str(d.get("ikon_path", "")),
			"scene_path": str(d.get("scene_path", "")),
		}
	return hasil
