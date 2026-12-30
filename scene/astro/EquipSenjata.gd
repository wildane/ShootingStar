class_name EquipSenjata
extends RefCounted

## Logik kongsi SP & MP untuk slot peralatan pemain:
## - left_hand / right_hand: Drill, Pickaxe, Flashlight atau Gun
## - drone: Mk I/II/III Combat Drone
## - attachment: Magnetic Shield
## Satu item satu slot. Item yang sedang dipakai tidak lagi berada dalam beg;
## unequip mengembalikannya ke beg. Tool/Gun auto masuk Right Hand dahulu,
## kemudian Left Hand jika Right Hand sudah berisi.

const SLOTS: Array = ["left_hand", "right_hand", "drone", "attachment"]
const SLOTS_TANGAN: Array = ["left_hand", "right_hand"]
const META_SLOT: String = "pilihan_tool_weapon"
const META_DATA: String = "tool_weapon_data"
const META_UID: String = "tool_weapon_uid"
const ID_PISTOL: String = "item_0043"
const ID_KAPAK: String = "item_0044"
const ID_GERUDI: String = "item_0045"
const ID_FLASHLIGHT: String = "item_0047"
const ID_SHIELD: String = "item_0014"
const DRONE_IDS: Array = ["drone_ringan", "drone_sederhana", "drone_berat"]
const IKON_DRON: Texture2D = preload("res://scene/WeaponAttachment/Drone/Image_836.png")
const IKON_PISTOL: Texture2D = preload("res://scene/Item/0043Pistol/Image_pistol.png")
const IKON_KAPAK: Texture2D = preload("res://scene/Item/0044Pickaxe/Image_pickaxe.png")
const IKON_GERUDI: Texture2D = preload("res://scene/Item/0045Drill/Image_drill.png")
const IKON_FLASHLIGHT: Texture2D = preload("res://scene/Item/0047Flashlight/flashlight_256.png")
const PistolVisualRef := preload("res://scene/astro/PistolVisual.gd")
const FlashlightVisualRef := preload("res://scene/astro/FlashlightVisual.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const GunUpgradeRef := preload("res://scene/astro/GunUpgrade.gd")
const PerisaiMagnetikRef := preload("res://scene/astro/PerisaiMagnetik.gd")

const DATA_DRONE: Dictionary = {
	"drone_ringan": {
		"nama": "Mk I Combat Drone",
		"ikon_path": "res://scene/WeaponAttachment/Drone/Image_836.png",
		"scene_path": "res://scene/WeaponAttachment/Drone/item/DroneRinganItem.tscn",
	},
	"drone_sederhana": {
		"nama": "Mk II Combat Drone",
		"ikon_path": "res://scene/WeaponAttachment/Drone/Image_836.png",
		"scene_path": "res://scene/WeaponAttachment/Drone/item/DroneSederhanaItem.tscn",
	},
	"drone_berat": {
		"nama": "Mk III Combat Drone",
		"ikon_path": "res://scene/WeaponAttachment/Drone/Image_836.png",
		"scene_path": "res://scene/WeaponAttachment/Drone/item/DroneBeratItem.tscn",
	},
}

const DATA_LAMPIRAN: Dictionary = {
	"item_0014": {
		"nama": "Magnetic Shield",
		"ikon_path": "res://scene/Item/0014MagneticShield/Image_shield.png",
		"scene_path": "res://scene/Item/0014MagneticShield/MagneticShield.tscn",
	},
}

const DATA_ALAT: Dictionary = {
	"item_0043": {
		"nama": "Basic EVA Blaster",
		"ikon_path": "res://scene/Item/0043Pistol/Image_pistol.png",
		"scene_path": "res://scene/Item/0043Pistol/0043Pistol.tscn",
	},
	"item_0044": {
		"nama": "Steel Pickaxe",
		"ikon_path": "res://scene/Item/0044Pickaxe/Image_pickaxe.png",
		"scene_path": "res://scene/Item/0044Pickaxe/0044Pickaxe.tscn",
	},
	"item_0045": {
		"nama": "Steel Drill",
		"ikon_path": "res://scene/Item/0045Drill/Image_drill.png",
		"scene_path": "res://scene/Item/0045Drill/0045Drill.tscn",
	},
	"item_0047": {
		"nama": "Flashlight",
		"ikon_path": "res://scene/Item/0047Flashlight/flashlight_256.png",
		"scene_path": "res://scene/Item/0047Flashlight/0047Flashlight.tscn",
	},
}

## Nama paparan rasmi untuk dron atau alat (kosong jika bukan item EquipSenjata).
static func nama_paparan(id_item: String) -> String:
	if DATA_DRONE.has(id_item):
		return str((DATA_DRONE[id_item] as Dictionary).get("nama", ""))
	if DATA_ALAT.has(id_item):
		return str((DATA_ALAT[id_item] as Dictionary).get("nama", ""))
	if DATA_LAMPIRAN.has(id_item):
		return str((DATA_LAMPIRAN[id_item] as Dictionary).get("nama", ""))
	return EquipAuroraRef.nama_paparan(id_item)

static func nama_kanonik(id_item: String, nama_lama: String = "Item") -> String:
	var rasmi: String = nama_paparan(id_item)
	return rasmi if rasmi != "" else nama_lama

const IKON_MENGIKUT_ID: Dictionary = {
	"item_0001": "res://scene/Item/0001BasicIronOre/Image_959.png",
	"item_0002": "res://scene/Item/0002MeteoriteIce/Image_393.png",
	"item_0003": "res://scene/Item/0003RawSilica/Image_495.png",
	"item_0004": "res://scene/Item/0004Geode/Image_129.png",
	"item_0009": "res://scene/Item/0009Steel/Image_steel.png",
	"item_0048": "res://scene/Item/0048ElectronicComponent/electronic_component_256.png",
	"item_0049": "res://scene/Item/0049Cable/cable_256.png",
	"item_0050": "res://scene/Item/0050Fuse/fuse_256.png",
	"item_0051": "res://scene/Item/0051Battery/battery_256.png",
}

static func adalah_drone(id_item: String) -> bool:
	return DRONE_IDS.has(id_item)

## Tool/Gun yang sah untuk Left Hand / Right Hand.
static func adalah_alat_tangan(id_item: String) -> bool:
	return id_item == ID_PISTOL or id_item == ID_KAPAK or id_item == ID_GERUDI or id_item == ID_FLASHLIGHT

## Magnetic Shield yang sah untuk slot Attachment.
static func adalah_lampiran(id_item: String) -> bool:
	return id_item == ID_SHIELD

## Keserasian lama: dron dan Gun dikira Weapon.
static func adalah_weapon(id_item: String) -> bool:
	return adalah_drone(id_item) or id_item == ID_PISTOL

## Jenis alat ikut id: "drone", "pistol", "kapak", "gerudi" atau "".
static func jenis_alat(id_item: String) -> String:
	if adalah_drone(id_item):
		return "drone"
	if id_item == ID_PISTOL:
		return "pistol"
	if id_item == ID_KAPAK:
		return "kapak"
	if id_item == ID_GERUDI:
		return "gerudi"
	if id_item == ID_FLASHLIGHT:
		return "flashlight"
	return ""

## Slot lalai untuk satu id: drone -> "drone", tool/Gun -> "right_hand".
static func slot_untuk_id(id_item: String) -> String:
	if id_item.is_empty():
		return ""
	if adalah_drone(id_item):
		return "drone"
	if adalah_alat_tangan(id_item):
		return "right_hand"
	if adalah_lampiran(id_item):
		return "attachment"
	return ""

## Benar bila `slot` sah untuk id item tersebut (Drone khusus, tool/Gun dua tangan).
static func slot_sah_untuk_id(id_item: String, slot: String) -> bool:
	var s: String = _normalis_slot(slot)
	if s.is_empty():
		return false
	if adalah_drone(id_item):
		return s == "drone"
	if adalah_alat_tangan(id_item):
		return SLOTS_TANGAN.has(s)
	if adalah_lampiran(id_item):
		return s == "attachment"
	return false

## Auto pilih slot tangan: Right Hand dahulu, kemudian Left Hand.
## Jika kedua-dua penuh, kekalkan Right Hand (cara tukar sedia ada: item lama
## dipulangkan ke beg oleh pemanggil).
static func slot_tangan_auto(pemain: Node, id_item: String) -> String:
	var items: Dictionary = slot_items(pemain)
	var kanan: String = str(items.get("right_hand", ""))
	var kiri: String = str(items.get("left_hand", ""))
	if kanan == "":
		return "right_hand"
	if kiri == "":
		return "left_hand"
	return "right_hand"

## Tukar nama slot lama (tool/weapon) atau alias ringkas kepada slot baharu.
static func _normalis_slot(slot: String) -> String:
	match str(slot):
		"left", "left_hand", "kiri":
			return "left_hand"
		"right", "right_hand", "kanan", "tool":
			return "right_hand"
		"drone", "weapon":
			return "drone"
		"attachment", "lampiran":
			return "attachment"
	return ""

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
	var hasil: Dictionary = {"left_hand": "", "right_hand": "", "drone": "", "attachment": ""}
	var ada: Dictionary = _item_meta(pemain)
	for slot in SLOTS:
		hasil[slot] = str(ada.get(slot, ""))
	return hasil

static func item_slot(pemain: Node, slot: String) -> String:
	var s: String = _normalis_slot(slot)
	if not SLOTS.has(s):
		return ""
	return str(slot_items(pemain).get(s, ""))

## Id senjata yang sedang diaktifkan pada tangan pemain ("" = tiada).
static func senjata_aktif(pemain: Node) -> String:
	return PistolVisualRef.senjata_aktif(pemain)

static func tangan_senjata_aktif(pemain: Node) -> String:
	return PistolVisualRef.tangan_senjata(pemain)

## Benar bila Gun di-equip dalam Left Hand atau Right Hand. Pistol sentiasa
## aktif automatik apabila Gun berada di tangan (tiada toggle on/off).
static func pistol_aktif(pemain: Node) -> bool:
	return tangan_guna(pemain, ID_PISTOL) != ""

static func tangan_guna(pemain: Node, id_item: String) -> String:
	var items: Dictionary = slot_items(pemain)
	for slot in SLOTS_TANGAN:
		if str(items.get(slot, "")) == id_item:
			return str(slot)
	return ""

## Selaraskan pistol dengan slot tangan: aktif automatik bila Gun ada di
## Left Hand / Right Hand, tersimpan bila tiada. Tiada toggle on/off.
static func set_senjata_aktif(pemain: Node, _id_item: String = "") -> void:
	_selaraskan_pistol(pemain)

static func _selaraskan_pistol(pemain: Node) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var tangan: String = tangan_guna(pemain, ID_PISTOL)
	PistolVisualRef.set_senjata(pemain, ID_PISTOL if tangan != "" else "", tangan)
	var kanan_fl: bool = item_slot(pemain, "right_hand") == ID_FLASHLIGHT
	var kiri_fl: bool = item_slot(pemain, "left_hand") == ID_FLASHLIGHT
	FlashlightVisualRef.set_flashlight(pemain, kanan_fl, kiri_fl)

static func ada_di_slot(pemain: Node, id_item: String) -> bool:
	if id_item.is_empty():
		return false
	for nilai in slot_items(pemain).values():
		if str(nilai) == id_item:
			return true
	return false

## Id alat wajib untuk satu aksi: "lombong" = Drill, "harvest" = Pickaxe.
static func _id_untuk_aksi(aksi: String) -> String:
	if aksi == "lombong":
		return ID_GERUDI
	if aksi == "harvest":
		return ID_KAPAK
	return ""

## Pemain sedang dalam kapal (termasuk kapal lombong): aksi tangan mesti mati.
static func dalam_kapal(pemain: Node) -> bool:
	if pemain == null or not is_instance_valid(pemain):
		return false
	return pemain.is_in_group("DalamKapal") or bool(pemain.get_meta("dalam_kapal", false))

## Tangan yang menggerakkan aksi: "lombong" ikut Drill, "harvest" ikut Pickaxe.
## Pulangkan "" bila alat tiada dalam Left Hand atau Right Hand (tiada fallback
## yang membolehkan aksi tanpa alat) atau pemain sedang menaiki kapal.
static func _pemain_mati(pemain: Node) -> bool:
	if pemain == null or not is_instance_valid(pemain):
		return false
	var hc = pemain.get_node_or_null("HealthComponent")
	return hc != null and bool(hc.get("is_dead"))

static func tangan_untuk_aksi(pemain: Node, aksi: String) -> String:
	if dalam_kapal(pemain) or _pemain_mati(pemain):
		return ""
	var cari: String = _id_untuk_aksi(aksi)
	if cari == "":
		return ""
	var items: Dictionary = slot_items(pemain)
	for slot in SLOTS_TANGAN:
		if str(items.get(slot, "")) == cari:
			var d: Dictionary = data_slot(pemain, str(slot))
			if not d.is_empty() and int(d.get("durability", 100)) <= 0:
				return ""
			return str(slot)
	return ""

## Benar bila pemain ada alat yang diwajibkan untuk aksi ini di salah satu
## tangan. Dipakai untuk semakan alat khusus (kapak tidak boleh lombong dan
## Drill tidak boleh harvest).
static func ada_alat_untuk_aksi(pemain: Node, aksi: String) -> bool:
	return tangan_untuk_aksi(pemain, aksi) != ""

## Benar bila pemain boleh buat aksi tangan: ada alat yang betul, ATAU ada
## sekurang-kurangnya satu tangan kosong. Kapak + Gun (tangan penuh tanpa
## Drill) kekal tidak boleh lombong; Drill + Gun tidak boleh harvest.
static func boleh_aksi_tangan(pemain: Node, aksi: String) -> bool:
	if dalam_kapal(pemain) or _pemain_mati(pemain):
		return false
	if _id_untuk_aksi(aksi) == "":
		return false
	if tangan_untuk_aksi(pemain, aksi) != "":
		return true
	return tangan_kosong_dari_map(slot_items(pemain))

## Selang ketukan: tangan kosong 2x lebih lama daripada alat.
static func sela_aksi(sela_alat: float, guna_alat: bool) -> float:
	var sela: float = maxf(sela_alat, 0.0)
	return sela if guna_alat else sela * 2.0

## Jumlah drop untuk satu ketukan: alat dapat penuh (termasuk bonus modul),
## tangan kosong dapat separuh dibundar bawah, minimum 1.
static func jumlah_drop_untuk_aksi(banyak_drop_alat: int, guna_alat: bool) -> int:
	var asas: int = maxi(banyak_drop_alat, 1)
	if guna_alat:
		return asas
	return maxi(1, int(floor(float(asas) / 2.0)))

## Alias khusus untuk tangan kosong: 1->1, 3->1, 4->2.
static func jumlah_drop_tangan_kosong(banyak_drop_alat: int) -> int:
	return jumlah_drop_untuk_aksi(banyak_drop_alat, false)

## Benar bila sekurang-kurangnya satu tangan kosong (Left Hand atau Right
## Hand). Tangan lagi satu bebas memegang Flashlight/alat lain.
static func tangan_kosong_dari_map(items: Dictionary) -> bool:
	return str(items.get("left_hand", "")) == "" or str(items.get("right_hand", "")) == ""

## Syarat harvest konsol/kongsi SP & MP: pemain mesti berjalan kaki, hidup,
## dan sekurang-kurangnya satu tangan kosong.
static func tangan_kosong(pemain: Node) -> bool:
	if pemain == null or not is_instance_valid(pemain):
		return false
	if dalam_kapal(pemain) or _pemain_mati(pemain):
		return false
	return tangan_kosong_dari_map(slot_items(pemain))

## Alias nama untuk pemanggil lama/ujian.
static func ada_tangan_kosong(pemain: Node) -> bool:
	return tangan_kosong(pemain)

static func _data_meta(pemain: Node) -> Dictionary:
	if pemain == null or not is_instance_valid(pemain):
		return {}
	var mentah = pemain.get_meta(META_DATA, {})
	if typeof(mentah) != TYPE_DICTIONARY:
		return {}
	return (mentah as Dictionary).duplicate(true)

## Data item yang disimpan untuk satu slot (nama, ikon, dll).
static func data_slot(pemain: Node, slot: String) -> Dictionary:
	var s: String = _normalis_slot(slot)
	var peta: Dictionary = _data_meta(pemain)
	var mentah = peta.get(s, {})
	if typeof(mentah) == TYPE_DICTIONARY:
		return (mentah as Dictionary).duplicate(true)
	return {}

static func data_items(pemain: Node) -> Dictionary:
	return _data_meta(pemain)

## Uid salinan tepat yang dipakai dalam slot ("" jika tiada).
static func uid_slot(pemain: Node, slot: String) -> String:
	var s: String = _normalis_slot(slot)
	if pemain == null or not is_instance_valid(pemain) or not SLOTS.has(s):
		return ""
	if str(slot_items(pemain).get(s, "")) == "":
		return ""
	var mentah = pemain.get_meta(META_UID, {})
	if typeof(mentah) == TYPE_DICTIONARY:
		return str((mentah as Dictionary).get(s, ""))
	return ""

static func uid_map(pemain: Node) -> Dictionary:
	var hasil: Dictionary = {}
	for slot in SLOTS:
		var u: String = uid_slot(pemain, str(slot))
		if u != "":
			hasil[str(slot)] = u
	return hasil

static func set_uid_slot(pemain: Node, slot: String, uid_item: String) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var s: String = _normalis_slot(slot)
	if not SLOTS.has(s):
		return
	var mentah = pemain.get_meta(META_UID, {})
	var peta_uid: Dictionary = (mentah as Dictionary).duplicate() if typeof(mentah) == TYPE_DICTIONARY else {}
	if uid_item == "" or str(slot_items(pemain).get(s, "")) == "":
		peta_uid.erase(s)
	else:
		peta_uid[s] = uid_item
	pemain.set_meta(META_UID, peta_uid)
	var peta: Dictionary = _data_meta(pemain)
	if typeof(peta.get(s, null)) == TYPE_DICTIONARY and str(slot_items(pemain).get(s, "")) != "":
		var d: Dictionary = peta[s]
		if uid_item == "":
			d.erase("uid")
		else:
			d["uid"] = uid_item
		peta[s] = d
		pemain.set_meta(META_DATA, peta)

static func pakai_uid_map(pemain: Node, peta) -> void:
	if pemain == null or not is_instance_valid(pemain) or typeof(peta) != TYPE_DICTIONARY:
		return
	for slot in SLOTS:
		var s: String = str(slot)
		if str(slot_items(pemain).get(s, "")) == "":
			continue
		var u: String = str((peta as Dictionary).get(s, "")) if (peta as Dictionary).has(s) else ""
		set_uid_slot(pemain, s, u)

## Had durability slot: Magnetic Shield 10, item lain ikut GunUpgrade (100/150).
static func _maks_dura_data(data) -> int:
	if typeof(data) == TYPE_DICTIONARY and str((data as Dictionary).get("id", "")) == ID_SHIELD:
		return PerisaiMagnetikRef.DURA_MAKS
	return GunUpgradeRef.maks_dura(data)

## Data item lalai jika snapshot penuh tiada (cth. selepas relog MP).
static func data_lalai(id_item: String) -> Dictionary:
	if id_item.is_empty():
		return {}
	if DATA_LAMPIRAN.has(id_item):
		var l: Dictionary = DATA_LAMPIRAN[id_item]
		var ikon_l: Texture2D = null
		var laluan_l: String = str(l.get("ikon_path", ""))
		if laluan_l != "" and ResourceLoader.exists(laluan_l):
			var tex_l = load(laluan_l)
			if tex_l is Texture2D:
				ikon_l = tex_l as Texture2D
		return {
			"id": id_item,
			"nama": str(l.get("nama", id_item)),
			"ikon": ikon_l,
			"ikon_path": laluan_l,
			"scene_path": str(l.get("scene_path", "")),
			"kuantiti": 1,
			"durability": PerisaiMagnetikRef.DURA_MAKS,
		}
	if DATA_DRONE.has(id_item):
		var d: Dictionary = DATA_DRONE[id_item]
		return {
			"id": id_item,
			"nama": str(d.get("nama", id_item)),
			"ikon": IKON_DRON,
			"ikon_path": str(d.get("ikon_path", "")),
			"scene_path": str(d.get("scene_path", "")),
			"kuantiti": 1,
			"durability": 100,
		}
	if DATA_ALAT.has(id_item):
		var a: Dictionary = DATA_ALAT[id_item]
		var ikon_alat: Texture2D = null
		if id_item == ID_PISTOL:
			ikon_alat = IKON_PISTOL
		elif id_item == ID_KAPAK:
			ikon_alat = IKON_KAPAK
		elif id_item == ID_GERUDI:
			ikon_alat = IKON_GERUDI
		elif id_item == ID_FLASHLIGHT:
			ikon_alat = IKON_FLASHLIGHT
		return {
			"id": id_item,
			"nama": str(a.get("nama", id_item)),
			"ikon": ikon_alat,
			"ikon_path": str(a.get("ikon_path", "")),
			"scene_path": str(a.get("scene_path", "")),
			"kuantiti": 1,
			"durability": 100,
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
	var nama_data: String = str(data.get("nama", lalai.get("nama", id_item)))
	var hasil: Dictionary = {
		"id": id_item,
		"nama": nama_kanonik(id_item, nama_data),
		"ikon": data.get("ikon"),
		"ikon_path": str(data.get("ikon_path", lalai.get("ikon_path", ""))),
		"scene_path": str(data.get("scene_path", lalai.get("scene_path", ""))),
		"kuantiti": 1,
		"durability": maxi(0, int(data.get("durability", lalai.get("durability", 100)))),
	}
	GunUpgradeRef.tampal_upgrade(hasil, data)
	hasil["durability"] = clampi(int(hasil.get("durability", 100)), 0, _maks_dura_data(hasil))
	var u_data: String = str(data.get("uid", ""))
	if u_data != "" and u_data != "<null>":
		hasil["uid"] = u_data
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
	if pemain == null or not is_instance_valid(pemain):
		return
	var s: String = _normalis_slot(slot)
	if not SLOTS.has(s):
		return
	if id_item != "" and not slot_sah_untuk_id(id_item, s):
		return
	var items: Dictionary = slot_items(pemain)
	items[s] = id_item
	var bersih: Dictionary = {}
	for k in SLOTS:
		var v := str(items.get(k, ""))
		if v != "":
			bersih[k] = v
	pemain.set_meta(META_SLOT, bersih)
	var peta: Dictionary = _data_meta(pemain)
	var peta_uid_mentah = pemain.get_meta(META_UID, {})
	var peta_uid: Dictionary = (peta_uid_mentah as Dictionary).duplicate() if typeof(peta_uid_mentah) == TYPE_DICTIONARY else {}
	var id_lama_slot: String = str((peta.get(s, {}) as Dictionary).get("id", "")) if typeof(peta.get(s, null)) == TYPE_DICTIONARY else ""
	if id_item == "":
		peta.erase(s)
		peta_uid.erase(s)
	else:
		if id_lama_slot != id_item:
			peta_uid.erase(s)
		if not data.is_empty():
			peta[s] = _data_bersih(data, id_item)
			var u_d: String = str(data.get("uid", ""))
			if u_d != "" and u_d != "<null>":
				peta_uid[s] = u_d
		elif not peta.has(s) or str((peta.get(s, {}) as Dictionary).get("id", "")) != id_item:
			peta[s] = data_lalai(id_item)
	pemain.set_meta(META_DATA, peta)
	pemain.set_meta(META_UID, peta_uid)
	# Pistol ikut slot tangan secara automatik: keluar bila Gun di tangan,
	# tersimpan bila Gun dikeluarkan.
	_selaraskan_pistol(pemain)

## Kemas kini durability sahaja tanpa menyentuh slot/visual (untuk drain).
static func set_dura_slot(pemain: Node, slot: String, dura: int) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var s: String = _normalis_slot(slot)
	if not SLOTS.has(s):
		return
	var peta: Dictionary = _data_meta(pemain)
	var d: Dictionary = peta.get(s, {})
	if d.is_empty():
		return
	d["durability"] = clampi(dura, 0, _maks_dura_data(d))
	peta[s] = d
	pemain.set_meta(META_DATA, peta)

## Kemas kini medan upgrade + durability satu slot equipped (dipakai Upgrade Station).
static func set_upgrade_slot(pemain: Node, slot: String, data: Dictionary) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var s: String = _normalis_slot(slot)
	if not SLOTS.has(s):
		return
	var id_sem: String = item_slot(pemain, s)
	if id_sem == "" or not data.is_empty() and str(data.get("id", id_sem)) != id_sem:
		return
	var peta: Dictionary = _data_meta(pemain)
	var d_lama = peta.get(s, null)
	var d: Dictionary = (d_lama as Dictionary).duplicate(true) if typeof(d_lama) == TYPE_DICTIONARY else data_lalai(id_sem)
	d["id"] = id_sem
	GunUpgradeRef.tampal_upgrade(d, data)
	if data.has("durability"):
		d["durability"] = clampi(int(data.get("durability", d.get("durability", 100))), 0, GunUpgradeRef.maks_dura(d))
	peta[s] = _data_bersih(d, id_sem)
	pemain.set_meta(META_DATA, peta)
	_selaraskan_pistol(pemain)

## Terapkan peta upgrade equipped dari server MP ({slot: {lamp, upgrade_dura}}).
## Slot yang tiada dalam peta mesti dibersihkan (Gun tanpa upgrade) supaya
## sisa lamp/level Gun lama tidak melekat pada Gun baharu dalam slot sama.
static func pakai_upgrade_map(pemain: Node, peta_upg) -> void:
	if pemain == null or not is_instance_valid(pemain) or typeof(peta_upg) != TYPE_DICTIONARY:
		return
	for slot in SLOTS:
		var s: String = str(slot)
		if item_slot(pemain, s) == "":
			continue
		var upg = (peta_upg as Dictionary).get(s, null)
		var data_baru: Dictionary = upg if typeof(upg) == TYPE_DICTIONARY else {}
		# Drain durability biasa menghantar peta upgrade sama; jangan reset
		# pistol/auto-fire bila tiada perubahan upgrade sebenar.
		var d_lama: Dictionary = data_slot(pemain, s)
		var lamp_lama: bool = GunUpgradeRef.lamp_terpasang(d_lama)
		var lvl_lama: int = GunUpgradeRef.level_dura(d_lama)
		var gun_sem: bool = item_slot(pemain, s) == ID_PISTOL
		var lamp_baru: bool = gun_sem and bool(data_baru.get("lamp", false))
		var lvl_baru: int = clampi(int(data_baru.get("upgrade_dura", 0)), 0, GunUpgradeRef.MAX_LEVEL) if gun_sem else 0
		if lamp_lama == lamp_baru and lvl_lama == lvl_baru:
			continue
		set_upgrade_slot(pemain, s, data_baru)

static func _id_tangan_sah(id_item: String) -> bool:
	return adalah_alat_tangan(id_item)

## Tetapkan semua slot sekali gus (sync pemain jauh / pulih relog).
## Menyokong data lama {tool, weapon}: tool -> Right Hand, weapon dron -> Drone,
## weapon Gun -> Right Hand (atau Left Hand jika Right Hand penuh).
static func set_slot_items(pemain: Node, items: Dictionary, data_map: Dictionary = {}) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var bahan: Dictionary = {}
	if typeof(items) == TYPE_DICTIONARY:
		for k in SLOTS:
			if items.has(k):
				bahan[k] = str(items.get(k, ""))
		# Data lama: tool + weapon.
		var lama_tool: String = str(items.get("tool", ""))
		var lama_weapon: String = str(items.get("weapon", ""))
		if lama_tool != "":
			if not bahan.has("right_hand") or str(bahan.get("right_hand", "")) == "":
				bahan["right_hand"] = lama_tool
			elif not bahan.has("left_hand") or str(bahan.get("left_hand", "")) == "":
				bahan["left_hand"] = lama_tool
		if lama_weapon != "":
			if adalah_drone(lama_weapon):
				if not bahan.has("drone") or str(bahan.get("drone", "")) == "":
					bahan["drone"] = lama_weapon
			elif adalah_alat_tangan(lama_weapon):
				if not bahan.has("right_hand") or str(bahan.get("right_hand", "")) == "":
					bahan["right_hand"] = lama_weapon
				elif not bahan.has("left_hand") or str(bahan.get("left_hand", "")) == "":
					bahan["left_hand"] = lama_weapon
	var bersih: Dictionary = {}
	var lama: Dictionary = _data_meta(pemain)
	var peta: Dictionary = {}
	for slot in SLOTS:
		var id_item: String = str(bahan.get(slot, ""))
		if id_item == "" or not slot_sah_untuk_id(id_item, slot):
			continue
		bersih[slot] = id_item
		var data_mentah = null
		if typeof(data_map) == TYPE_DICTIONARY:
			if typeof(data_map.get(slot, null)) == TYPE_DICTIONARY:
				data_mentah = data_map.get(slot, {})
			elif slot == "right_hand" and typeof(data_map.get("tool", null)) == TYPE_DICTIONARY \
					and str((data_map.get("tool", {}) as Dictionary).get("id", "")) == id_item:
				data_mentah = data_map.get("tool", {})
			elif slot == "left_hand" and typeof(data_map.get("tool", null)) == TYPE_DICTIONARY \
					and str((data_map.get("tool", {}) as Dictionary).get("id", "")) == id_item:
				data_mentah = data_map.get("tool", {})
			elif slot == "drone" and typeof(data_map.get("weapon", null)) == TYPE_DICTIONARY \
					and str((data_map.get("weapon", {}) as Dictionary).get("id", "")) == id_item:
				data_mentah = data_map.get("weapon", {})
			elif slot in SLOTS_TANGAN and typeof(data_map.get("weapon", null)) == TYPE_DICTIONARY \
					and str((data_map.get("weapon", {}) as Dictionary).get("id", "")) == id_item:
				data_mentah = data_map.get("weapon", {})
		if typeof(data_mentah) == TYPE_DICTIONARY:
			peta[slot] = _data_bersih(data_mentah, id_item)
		elif typeof(lama.get(slot, null)) == TYPE_DICTIONARY \
				and str((lama.get(slot, {}) as Dictionary).get("id", "")) == id_item:
			peta[slot] = lama.get(slot)
		else:
			peta[slot] = data_lalai(id_item)
	pemain.set_meta(META_SLOT, bersih)
	pemain.set_meta(META_DATA, peta)
	# Uid ikut snapshot data bila ada; slot tanpa uid dibersihkan.
	var peta_uid_mentah = pemain.get_meta(META_UID, {})
	var peta_uid: Dictionary = (peta_uid_mentah as Dictionary).duplicate() if typeof(peta_uid_mentah) == TYPE_DICTIONARY else {}
	for slot in SLOTS:
		if not bersih.has(slot):
			peta_uid.erase(str(slot))
			continue
		var d_slot: Dictionary = peta.get(slot, {}) if typeof(peta.get(slot, null)) == TYPE_DICTIONARY else {}
		var u_slot: String = str(d_slot.get("uid", ""))
		if u_slot != "" and u_slot != "<null>":
			peta_uid[str(slot)] = u_slot
		elif typeof(lama.get(slot, null)) == TYPE_DICTIONARY \
				and str((lama.get(slot, {}) as Dictionary).get("id", "")) == str(bersih.get(slot, "")):
			var u_lama: String = str(peta_uid.get(str(slot), ""))
			if u_lama != "":
				peta_uid[str(slot)] = u_lama
		if typeof(lama.get(slot, null)) == TYPE_DICTIONARY \
				and str((lama.get(slot, {}) as Dictionary).get("id", "")) != str(bersih.get(slot, "")):
			peta_uid.erase(str(slot))
	pemain.set_meta(META_UID, peta_uid)
	# Sinkron penuh (relog/MP): pistol kekal aktif automatik bila Gun di tangan.
	_selaraskan_pistol(pemain)

## Data JSON-safe untuk simpan SP (tanpa Texture2D).
static func data_untuk_simpan(pemain: Node) -> Dictionary:
	var hasil: Dictionary = {}
	var peta: Dictionary = _data_meta(pemain)
	for slot in SLOTS:
		var mentah = peta.get(slot, null)
		if typeof(mentah) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = mentah
		var id_slot: String = str(d.get("id", ""))
		var entri_simpan: Dictionary = {
			"id": id_slot,
			"nama": nama_kanonik(id_slot, str(d.get("nama", ""))),
			"ikon_path": str(d.get("ikon_path", "")),
			"scene_path": str(d.get("scene_path", "")),
			"durability": clampi(int(d.get("durability", 100)), 0, _maks_dura_data(d)),
		}
		if id_slot == GunUpgradeRef.ID_GUN:
			GunUpgradeRef.tampal_upgrade(entri_simpan, d)
		var u_slot: String = str(d.get("uid", ""))
		if u_slot == "":
			u_slot = uid_slot(pemain, str(slot))
		if u_slot != "":
			entri_simpan["uid"] = u_slot
		hasil[slot] = entri_simpan
	return hasil
