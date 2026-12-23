class_name EquipAurora
extends RefCounted

## Set peralatan Aurora (5 bahagian): Body, Head, Leg, Hand, Backpack.
## Setiap bahagian ialah satu item inventori berasingan. Bila dipakai melalui
## UI Equipment, AuroraVisual pada pemain bertukar ikut bahagian yang dipakai
## sahaja; bahagian lain kekal rupa asal.
## Logik kongsi SP & MP. Tiada logik inventory, harvest atau mining diubah.
##
## Item kekal dalam inventori sebagai sumber pemilikan (sama seperti Space
## Suit): UI Player Inventory menyembunyikannya daripada grid semasa dipakai
## dan memaparkannya di slot Equipment yang sepadan.

## Urutan slot sama seperti UI Equipment.
const SLOTS: Array = ["body", "head", "leg", "hand", "backpack"]

const ITEM: Dictionary = {
	"body": {
		"id": "item_0038",
		"nama": "Aurora Body",
		"ikon_path": "res://assets/aurora/icon_baju.png",
	},
	"head": {
		"id": "item_0039",
		"nama": "Aurora Helmet",
		"ikon_path": "res://assets/aurora/icon_helmet.png",
	},
	"leg": {
		"id": "item_0040",
		"nama": "Aurora Shoe",
		"ikon_path": "res://assets/aurora/icon_shoe.png",
	},
	"hand": {
		"id": "item_0041",
		"nama": "Aurora Glove",
		"ikon_path": "res://assets/aurora/icon_glove.png",
	},
	"backpack": {
		"id": "item_0042",
		"nama": "Aurora Backpack",
		"ikon_path": "res://assets/aurora/icon_backpack.png",
	},
}

const IKON: Dictionary = {
	"body": preload("res://assets/aurora/icon_baju.png"),
	"head": preload("res://assets/aurora/icon_helmet.png"),
	"leg": preload("res://assets/aurora/icon_shoe.png"),
	"hand": preload("res://assets/aurora/icon_glove.png"),
	"backpack": preload("res://assets/aurora/icon_backpack.png"),
}

const META_MASK: String = "aurora_dipasang"
const SKRIP_VISUAL: GDScript = preload("res://scene/astro/AuroraVisual.gd")

## Bit setiap slot dalam topeng (bitmask) yang disimpan pada pemain.
static func bit_slot(slot: String) -> int:
	match slot:
		"body":
			return 1
		"head":
			return 2
		"leg":
			return 4
		"hand":
			return 8
		"backpack":
			return 16
	return 0

static func id_untuk_slot(slot: String) -> String:
	if ITEM.has(slot):
		return str(ITEM[slot].get("id", ""))
	return ""

## Slot ("body"/"head"/"leg"/"hand"/"backpack") untuk id item Aurora.
## Kosong jika id bukan item Aurora.
static func slot_untuk_id(id_item: String) -> String:
	for slot in ITEM.keys():
		if str(ITEM[slot].get("id", "")) == id_item:
			return str(slot)
	return ""

static func ikon_path(slot: String) -> String:
	if ITEM.has(slot):
		return str(ITEM[slot].get("ikon_path", ""))
	return ""

## Data item Aurora untuk UI dan inventori (satu unit).
static func data_item(slot: String) -> Dictionary:
	if not ITEM.has(slot):
		return {}
	var maklumat: Dictionary = ITEM[slot]
	return {
		"id": str(maklumat.get("id", "")),
		"nama": str(maklumat.get("nama", "")),
		"ikon": IKON.get(slot),
		"ikon_path": str(maklumat.get("ikon_path", "")),
		"scene_path": "",
		"kuantiti": 1,
	}

static func data_semua_item() -> Array:
	var hasil: Array = []
	for slot in SLOTS:
		hasil.append(data_item(slot))
	return hasil

## Cari entri inventori untuk satu id item (kuantiti > 0). Kosong jika tiada.
static func cari_entri(senarai: Array, id_item: String) -> Dictionary:
	if typeof(senarai) != TYPE_ARRAY:
		return {}
	for e in senarai:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		if str(e.get("id", "")) == id_item and int(e.get("kuantiti", 0)) > 0:
			return e
	return {}

## Topeng bahagian Aurora yang sedang dipakai oleh satu pemain.
static func mask_aktif(pemain: Node) -> int:
	if pemain == null or not is_instance_valid(pemain):
		return 0
	return int(pemain.get_meta(META_MASK, 0))

static func slot_aktif(pemain: Node, slot: String) -> bool:
	var bit: int = bit_slot(slot)
	return bit != 0 and (mask_aktif(pemain) & bit) != 0

## Tetapkan topeng bahagian Aurora pada satu pemain (tempatan atau jauh).
## Visual dipasang/dikemas kini melalui AuroraVisual (kongsi SP & MP).
static func set_mask(pemain: Node, mask: int) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	mask &= 31
	pemain.set_meta(META_MASK, mask)
	var visual: Node = pemain.get_node_or_null("AuroraVisual")
	if visual == null:
		visual = SKRIP_VISUAL.new()
		visual.name = "AuroraVisual"
		pemain.add_child(visual)
	if visual.has_method("set_mask"):
		visual.call("set_mask", mask)

## Pasang atau tanggal satu bahagian Aurora pada pemain.
static func set_slot(pemain: Node, slot: String, aktif: bool) -> void:
	var bit: int = bit_slot(slot)
	if bit == 0:
		return
	var mask: int = mask_aktif(pemain)
	mask = (mask | bit) if aktif else (mask & ~bit)
	set_mask(pemain, mask)
