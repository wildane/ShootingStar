class_name EquipAurora
extends RefCounted

## Set peralatan Aurora (5 bahagian): Body, Head, Leg, Hand, Backpack.
## Setiap bahagian ialah satu item inventori berasingan. Bila dipakai melalui
## UI Equipment, AuroraVisual pada pemain bertukar ikut bahagian yang dipakai
## sahaja; bahagian lain kekal rupa asal.
## Logik kongsi SP & MP. Tiada logik inventory, harvest atau mining diubah.
##
## Item kekal dalam inventori sebagai sumber pemilikan: UI Player Inventory
## menyembunyikannya daripada grid semasa dipakai
## dan memaparkannya di slot Equipment yang sepadan.

## Urutan slot sama seperti UI Equipment.
const SLOTS: Array = ["body", "head", "leg", "hand", "backpack"]

const ITEM: Dictionary = {
	"body": {
		"id": "item_0038",
		"nama": "Basic EVA Suit",
		"ikon_path": "res://assets/aurora/icon_baju.png",
	},
	"head": {
		"id": "item_0039",
		"nama": "Basic EVA Helmet",
		"ikon_path": "res://assets/aurora/icon_helmet.png",
	},
	"leg": {
		"id": "item_0040",
		"nama": "Basic EVA Shoes",
		"ikon_path": "res://assets/aurora/icon_shoe.png",
	},
	"hand": {
		"id": "item_0041",
		"nama": "Basic EVA Glove",
		"ikon_path": "res://assets/aurora/icon_glove.png",
	},
	"backpack": {
		"id": "item_0042",
		"nama": "Basic EVA Jetpack",
		"ikon_path": "res://assets/aurora/icon_backpack.png",
	},
}

## Nama paparan rasmi untuk item lain yang telah ditukar nama (bukan slot EVA).
const NAMA_LAIN: Dictionary = {
	"item_0043": "Basic EVA Blaster",
	"item_0044": "Steel Pickaxe",
	"item_0045": "Steel Drill",
	"item_0046": "Oxyfuel",
	"item_0047": "Flashlight",
	"drone_ringan": "Mk I Combat Drone",
	"drone_sederhana": "Mk II Combat Drone",
	"drone_berat": "Mk III Combat Drone",
}

const IKON: Dictionary = {
	"body": preload("res://assets/aurora/icon_baju.png"),
	"head": preload("res://assets/aurora/icon_helmet.png"),
	"leg": preload("res://assets/aurora/icon_shoe.png"),
	"hand": preload("res://assets/aurora/icon_glove.png"),
	"backpack": preload("res://assets/aurora/icon_backpack.png"),
}

const META_MASK: String = "aurora_dipasang"
const META_SLOT: String = "peralatan_slot"
const META_DURA: String = "peralatan_dura"
const META_UID: String = "peralatan_uid"
const META_CUTOUT: String = "gaya_cutout"
const META_JANTINA: String = "jantina"
const META_KEPALA: String = "kepala"
## Kepala variasi lalai untuk pemain (lelaki dan perempuan).
const KEPALA_LALAI: int = 87
const DefRef := preload("res://scene/astro/DefinisiPeralatan.gd")
const SKRIP_VISUAL: GDScript = preload("res://scene/astro/PengurusVisualPeralatan.gd")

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

## Nama paparan rasmi untuk id item gear EVA dan dron (kosong jika tiada).
static func nama_paparan(id_item: String) -> String:
	var slot: String = slot_untuk_id(id_item)
	if slot != "" and ITEM.has(slot):
		return str((ITEM[slot] as Dictionary).get("nama", ""))
	if NAMA_LAIN.has(id_item):
		return str(NAMA_LAIN[id_item])
	return ""

## Nama kanonik untuk paparan: nama baharu item yang ditukar nama, atau nama
## lama jika item lain. Tidak mengubah id, kunci data atau laluan fail.
static func nama_kanonik(id_item: String, nama_lama: String = "Item") -> String:
	var rasmi: String = nama_paparan(id_item)
	return rasmi if rasmi != "" else nama_lama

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
		"durability": 100,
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

static func _pastikan_visual(pemain: Node) -> Node:
	var visual: Node = pemain.get_node_or_null("AuroraVisual")
	if visual == null:
		visual = SKRIP_VISUAL.new()
		visual.name = "AuroraVisual"
		pemain.add_child(visual)
	return visual

## Item equipment yang sedang dipakai dalam satu slot (mana-mana set).
static func item_slot(pemain: Node, slot: String) -> String:
	if pemain == null or not is_instance_valid(pemain):
		return ""
	# Visual ialah sumber semasa untuk slot dipakai (sama seperti slot_items).
	# Meta hanya sandaran jika visual belum wujud/tidak lengkap, supaya UI bag
	# dan semakan equip tidak boleh berbeza daripada visual selepas relog MP.
	var visual: Node = pemain.get_node_or_null("AuroraVisual")
	if visual != null and visual.has_method("item_slot"):
		return str(visual.call("item_slot", slot))
	var items = pemain.get_meta(META_SLOT, {})
	if typeof(items) == TYPE_DICTIONARY:
		return str((items as Dictionary).get(str(slot), ""))
	return ""

## Semua item equipment yang sedang dipakai: {slot: id_item}.
static func slot_items(pemain: Node) -> Dictionary:
	if pemain == null or not is_instance_valid(pemain):
		return {}
	var visual: Node = pemain.get_node_or_null("AuroraVisual")
	if visual != null and visual.has_method("get_slot_items"):
		return visual.call("get_slot_items")
	var items = pemain.get_meta(META_SLOT, {})
	return (items as Dictionary).duplicate() if typeof(items) == TYPE_DICTIONARY else {}

static func slot_aktif(pemain: Node, slot: String) -> bool:
	return item_slot(pemain, slot) != ""

## Durability bahagian Aurora yang sedang dipakai (0..100, lalai 100).
static func dura_slot(pemain: Node, slot: String) -> int:
	if pemain == null or not is_instance_valid(pemain) or item_slot(pemain, slot) == "":
		return 100
	var mentah = pemain.get_meta(META_DURA, {})
	if typeof(mentah) == TYPE_DICTIONARY:
		return clampi(int((mentah as Dictionary).get(str(slot), 100)), 0, 100)
	return 100

static func set_dura(pemain: Node, slot: String, nilai: int) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var mentah = pemain.get_meta(META_DURA, {})
	var peta: Dictionary = (mentah as Dictionary).duplicate() if typeof(mentah) == TYPE_DICTIONARY else {}
	if item_slot(pemain, slot) == "":
		peta.erase(str(slot))
	else:
		peta[str(slot)] = clampi(nilai, 0, 100)
	pemain.set_meta(META_DURA, peta)

static func dura_map(pemain: Node) -> Dictionary:
	var hasil: Dictionary = {}
	if pemain == null or not is_instance_valid(pemain):
		return hasil
	for slot in SLOTS:
		if item_slot(pemain, str(slot)) != "":
			hasil[str(slot)] = dura_slot(pemain, str(slot))
	return hasil

static func pakai_dura_map(pemain: Node, peta) -> void:
	if pemain == null or not is_instance_valid(pemain) or typeof(peta) != TYPE_DICTIONARY:
		return
	for slot in SLOTS:
		if item_slot(pemain, str(slot)) != "" and (peta as Dictionary).has(slot):
			set_dura(pemain, str(slot), int((peta as Dictionary).get(slot, 100)))

## Uid salinan tepat yang dipakai dalam satu slot Aurora ("" jika tiada).
static func uid_slot(pemain: Node, slot: String) -> String:
	if pemain == null or not is_instance_valid(pemain) or item_slot(pemain, str(slot)) == "":
		return ""
	var mentah = pemain.get_meta(META_UID, {})
	if typeof(mentah) == TYPE_DICTIONARY:
		return str((mentah as Dictionary).get(str(slot), ""))
	return ""

static func uid_map(pemain: Node) -> Dictionary:
	var hasil: Dictionary = {}
	if pemain == null or not is_instance_valid(pemain):
		return hasil
	for slot in SLOTS:
		var u: String = uid_slot(pemain, str(slot))
		if u != "":
			hasil[str(slot)] = u
	return hasil

static func set_uid(pemain: Node, slot: String, uid_item: String) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var s: String = str(slot)
	if not SLOTS.has(s):
		return
	var mentah = pemain.get_meta(META_UID, {})
	var peta: Dictionary = (mentah as Dictionary).duplicate() if typeof(mentah) == TYPE_DICTIONARY else {}
	if uid_item == "" or item_slot(pemain, s) == "":
		peta.erase(s)
	else:
		peta[s] = uid_item
	pemain.set_meta(META_UID, peta)

static func pakai_uid_map(pemain: Node, peta) -> void:
	if pemain == null or not is_instance_valid(pemain) or typeof(peta) != TYPE_DICTIONARY:
		return
	for slot in SLOTS:
		var s: String = str(slot)
		if item_slot(pemain, s) == "":
			continue
		var u: String = str((peta as Dictionary).get(s, "")) if (peta as Dictionary).has(s) else ""
		set_uid(pemain, s, u)

## Tetapkan item equipment untuk satu slot (generik, mana-mana set).
static func set_item(pemain: Node, slot: String, id_item: String) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	if not DefRef.SLOTS.has(str(slot)):
		return
	var visual: Node = _pastikan_visual(pemain)
	if visual.has_method("set_item"):
		visual.call("set_item", str(slot), str(id_item))
	if str(id_item) == "":
		set_uid(pemain, str(slot), "")

## Tetapkan peta {slot: id_item} sekali gus (untuk sync pemain jauh MP).
static func set_slot_items(pemain: Node, items: Dictionary) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var visual: Node = _pastikan_visual(pemain)
	if visual.has_method("set_slot_items"):
		visual.call("set_slot_items", items)
	if typeof(items) == TYPE_DICTIONARY:
		for slot in SLOTS:
			if str((items as Dictionary).get(str(slot), "")) == "":
				set_uid(pemain, str(slot), "")

## Kira bitmask Aurora daripada peta {slot: id_item}.
static func mask_dari_items(items: Dictionary) -> int:
	var mask := 0
	for slot in SLOTS:
		if str(items.get(str(slot), "")) != "":
			mask |= bit_slot(str(slot))
	return mask

## Tetapkan bitmask bahagian Aurora pada satu pemain (tempatan atau jauh).
## Visual dipasang/dikemas kini melalui pengurus visual (kongsi SP & MP).
static func set_mask(pemain: Node, mask: int) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	mask &= 31
	pemain.set_meta(META_MASK, mask)
	var visual: Node = _pastikan_visual(pemain)
	if visual.has_method("set_mask"):
		visual.call("set_mask", mask)

## Pasang atau tanggal satu bahagian Aurora pada pemain.
static func set_slot(pemain: Node, slot: String, aktif: bool) -> void:
	var bit: int = bit_slot(slot)
	if bit == 0:
		return
	var id_aurora: String = id_untuk_slot(slot)
	if aktif:
		set_item(pemain, slot, id_aurora)
		return
	if item_slot(pemain, slot) == id_aurora:
		set_item(pemain, slot, "")

## Mod visual cut-out (lelaki/perempuan). Lalai: mod frame-swap lama.
static func set_gaya_cutout(pemain: Node, aktif: bool) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	pemain.set_meta(META_CUTOUT, aktif)

static func gaya_cutout(pemain: Node) -> bool:
	if pemain == null or not is_instance_valid(pemain):
		return true
	if pemain.has_meta(META_CUTOUT):
		return bool(pemain.get_meta(META_CUTOUT))
	return true

## Pastikan pemain mempunyai node visual peralatan (AuroraVisual/CutoutVisual)
## sejak awal, walaupun belum memakai sebarang item.
static func pastikan_visual(pemain: Node) -> Node:
	if pemain == null or not is_instance_valid(pemain):
		return null
	return _pastikan_visual(pemain)

## Tetapkan jantina visual: "lelaki" atau "perempuan". Menetapkan jantina
## turut mengaktifkan mod cut-out (pemilihan pemain belum dibina).
static func set_jantina(pemain: Node, jantina: String) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var j: String = str(jantina).to_lower()
	if j != "lelaki" and j != "perempuan":
		return
	pemain.set_meta(META_JANTINA, j)

static func jantina(pemain: Node) -> String:
	if pemain == null or not is_instance_valid(pemain):
		return "lelaki"
	var j: String = str(pemain.get_meta(META_JANTINA, "lelaki")).to_lower()
	return j if j == "perempuan" else "lelaki"

## Nombor kepala variasi yang sah (81..90). Nilai lain = 0 (tidak sah).
static func kepala_sah(nilai) -> int:
	var n: int = int(nilai)
	return n if n >= 81 and n <= 90 else 0

## Tetapkan pilihan kepala variasi untuk satu pemain (81..90).
## 0 atau nilai tidak sah = kekalkan kepala lalai (87).
static func set_kepala(pemain: Node, nilai) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var n: int = kepala_sah(nilai)
	if n == 0:
		if pemain.has_meta(META_KEPALA):
			pemain.remove_meta(META_KEPALA)
		return
	pemain.set_meta(META_KEPALA, n)

## Pilihan kepala variasi pemain: 81..90, lalai 87.
static func kepala(pemain: Node) -> int:
	if pemain == null or not is_instance_valid(pemain):
		return KEPALA_LALAI
	var n: int = kepala_sah(pemain.get_meta(META_KEPALA, 0))
	return n if n != 0 else KEPALA_LALAI
