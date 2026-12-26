class_name EquipSuit
extends RefCounted

## Logik kongsi SP & MP untuk Space Suit: id item, cari pemain tempatan,
## dan pasang/tanggal visual suit pada pemain.
##
## Item suit kekal dalam inventori sebagai sumber pemilikan (jadi SP save dan
## inventori server MP kekal sama), tetapi UI Player Inventory menyembunyikannya
## daripada grid semasa suit dipakai dan memaparkannya di slot equip.

const ID_SUIT: String = "item_0037"
const NAMA_SUIT: String = "Space Suit"
const IKON_SUIT_PATH: String = "res://scene/Item/0037SpaceSuit/Image_space_suit.svg"
const SCENE_SUIT_PATH: String = "res://scene/Item/0037SpaceSuit/SpaceSuit.tscn"
const META_AKTIF: String = "suit_dipasang"
const META_DURA: String = "suit_dura"
const SKRIP_VISUAL: GDScript = preload("res://scene/astro/SuitVisual.gd")
const IKON_SUIT: Texture2D = preload("res://scene/Item/0037SpaceSuit/Image_space_suit.svg")

## Data item Space Suit untuk UI dan ujian (satu unit).
static func data_suit() -> Dictionary:
	return {
		"id": ID_SUIT,
		"nama": NAMA_SUIT,
		"ikon": IKON_SUIT,
		"ikon_path": IKON_SUIT_PATH,
		"scene_path": SCENE_SUIT_PATH,
		"kuantiti": 1,
		"durability": 100,
	}

## Durability Space Suit yang sedang dipakai (0..100, lalai 100).
static func dura_aktif(pemain: Node) -> int:
	if pemain == null or not is_instance_valid(pemain):
		return 100
	return clampi(int(pemain.get_meta(META_DURA, 100)), 0, 100)

static func set_dura_aktif(pemain: Node, nilai: int) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	pemain.set_meta(META_DURA, clampi(nilai, 0, 100))

## Data Space Suit aktif termasuk durability semasa.
static func data_suit_aktif(pemain: Node) -> Dictionary:
	var d: Dictionary = data_suit()
	d["durability"] = dura_aktif(pemain)
	return d

## Cari entri suit dalam senarai inventori. Kosong jika tiada.
static func cari_entri_suit(senarai: Array) -> Dictionary:
	if typeof(senarai) != TYPE_ARRAY:
		return {}
	for e in senarai:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		if str(e.get("id", "")) == ID_SUIT and int(e.get("kuantiti", 0)) > 0:
			return e
	return {}

static func ada_suit(senarai: Array) -> bool:
	return not cari_entri_suit(senarai).is_empty()

## Pemain tempatan (SP: pemain dalam group Player; MP: yang bertanda local).
static func cari_pemain_tempatan(pokok: SceneTree) -> Node:
	if pokok == null:
		return null
	var mp: bool = NetworkManager.aktif and not NetworkManager.mod_server
	for p in pokok.get_nodes_in_group("Player"):
		if p == null or not is_instance_valid(p) or p.is_queued_for_deletion():
			continue
		if bool(p.get_meta("local", false)) or not mp:
			return p
	return null

static func suit_aktif(pemain: Node) -> bool:
	if pemain == null or not is_instance_valid(pemain):
		return false
	return bool(pemain.get_meta(META_AKTIF, false))

## Pasang atau tanggal visual Space Suit pada satu pemain (tempatan atau jauh).
static func set_aktif(pemain: Node, aktif: bool) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	pemain.set_meta(META_AKTIF, aktif)
	if aktif and not pemain.has_meta(META_DURA):
		pemain.set_meta(META_DURA, 100)
	var visual: Node = pemain.get_node_or_null("SuitVisual")
	if aktif:
		if visual == null:
			visual = SKRIP_VISUAL.new()
			visual.name = "SuitVisual"
			pemain.add_child(visual)
		if visual.has_method("set_aktif"):
			visual.call("set_aktif", true)
	elif visual != null and visual.has_method("set_aktif"):
		visual.call("set_aktif", false)
