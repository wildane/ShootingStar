extends RefCounted

## Logik kongsi SP & MP untuk upgrade/custom Gun di Upgrade Station.
## Semua kos, syarat dan mutasi data disimpan di sini supaya SP dan server MP
## guna fungsi yang sama tepat.

const ID_GUN: String = "item_0043"
const ID_FLASHLIGHT: String = "item_0047"
const ID_SILICA: String = "item_0003"
const ID_STEEL: String = "item_0009"
const DURA_ASAS: int = 100
const MAX_LEVEL: int = 5
const BONUS_SETIAP_LEVEL: int = 10
const BONUS_MAKS: int = 50
const AKSI_LAMP: String = "lamp"
const AKSI_DURA: String = "dura"

const IKON_GUN: Texture2D = preload("res://scene/Item/0043Pistol/Image_pistol.png")
const IKON_GUN_LAMP: Texture2D = preload("res://scene/Item/0043Pistol/Image_pistol_lamp.png")
const LALUAN_IKON_GUN: String = "res://scene/Item/0043Pistol/Image_pistol.png"
const LALUAN_IKON_GUN_LAMP: String = "res://scene/Item/0043Pistol/Image_pistol_lamp.png"

const DATA_BAHAN: Dictionary = {
	"item_0009": {"nama": "Steel", "ikon": "res://scene/Item/0009Steel/Image_steel.png"},
	"item_0047": {"nama": "Flashlight", "ikon": "res://scene/Item/0047Flashlight/flashlight_256.png"},
	"item_0003": {"nama": "Raw Silica", "ikon": "res://scene/Item/0003RawSilica/Image_495.png"},
}

const KOS_LAMP: Array = [
	{"id": "item_0047", "kuantiti": 1},
	{"id": "item_0003", "kuantiti": 1},
	{"id": "item_0009", "kuantiti": 2},
]
const KOS_DURA: Array = [
	{"id": "item_0009", "kuantiti": 1},
	{"id": "item_0003", "kuantiti": 1},
]

static func adalah_gun(data) -> bool:
	return typeof(data) == TYPE_DICTIONARY and str((data as Dictionary).get("id", "")) == ID_GUN

static func lamp_terpasang(data) -> bool:
	return adalah_gun(data) and bool((data as Dictionary).get("lamp", false))

static func level_dura(data) -> int:
	if not adalah_gun(data):
		return 0
	return clampi(int((data as Dictionary).get("upgrade_dura", 0)), 0, MAX_LEVEL)

static func maks_dura(data) -> int:
	if not adalah_gun(data):
		return DURA_ASAS
	return DURA_ASAS + level_dura(data) * BONUS_SETIAP_LEVEL

## Had durability untuk id + peta upgrade (server guna peta tool_weapon_upgrade).
static func maks_dura_untuk(id_item: String, upgrade = null) -> int:
	if id_item != ID_GUN:
		return DURA_ASAS
	var lvl: int = 0
	if typeof(upgrade) == TYPE_DICTIONARY:
		lvl = clampi(int((upgrade as Dictionary).get("upgrade_dura", 0)), 0, MAX_LEVEL)
	return DURA_ASAS + lvl * BONUS_SETIAP_LEVEL

## Subset medan upgrade untuk simpan/sync (kosong jika tiada upgrade).
static func data_upgrade(data) -> Dictionary:
	if not adalah_gun(data):
		return {}
	var d: Dictionary = data
	var hasil: Dictionary = {}
	if bool(d.get("lamp", false)):
		hasil["lamp"] = true
	var lvl: int = clampi(int(d.get("upgrade_dura", 0)), 0, MAX_LEVEL)
	if lvl > 0:
		hasil["upgrade_dura"] = lvl
	return hasil

## Selaraskan ikon Gun dengan keadaan lamp dalam data yang sama.
static func _selaras_ikon(data: Dictionary) -> void:
	data["ikon_path"] = laluan_ikon(data)
	if data.get("ikon", null) is Texture2D:
		data["ikon"] = ikon(data)

## Salin medan upgrade daripada `sumber` ke `sasaran`.
static func tampal_upgrade(sasaran: Dictionary, sumber) -> Dictionary:
	if sasaran.is_empty() or not adalah_gun(sasaran):
		return sasaran
	if typeof(sumber) != TYPE_DICTIONARY:
		return sasaran
	var s: Dictionary = sumber
	if bool(s.get("lamp", false)):
		sasaran["lamp"] = true
	else:
		sasaran.erase("lamp")
	var lvl: int = clampi(int(s.get("upgrade_dura", 0)), 0, MAX_LEVEL)
	if lvl > 0:
		sasaran["upgrade_dura"] = lvl
	else:
		sasaran.erase("upgrade_dura")
	_selaras_ikon(sasaran)
	return sasaran

static func _bahan_kos(senarai_kos: Array) -> Array:
	var hasil: Array = []
	for b in senarai_kos:
		var id_b: String = str(b.get("id", ""))
		var info: Dictionary = DATA_BAHAN.get(id_b, {})
		hasil.append({
			"id": id_b,
			"nama": str(info.get("nama", id_b)),
			"kuantiti": maxi(1, int(b.get("kuantiti", 1))),
			"ikon": str(info.get("ikon", "")),
		})
	return hasil

static func kos_lamp() -> Array:
	return _bahan_kos(KOS_LAMP)

static func kos_dura() -> Array:
	return _bahan_kos(KOS_DURA)

static func kos_aksi(aksi: String) -> Array:
	if aksi == AKSI_LAMP:
		return kos_lamp()
	if aksi == AKSI_DURA:
		return kos_dura()
	return []

## Bilangan item `id_item` dalam senarai inventori ringkas.
static func bilangan(senarai: Array, id_item: String) -> int:
	var jumlah: int = 0
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str((e as Dictionary).get("id", "")) == id_item:
			jumlah += int((e as Dictionary).get("kuantiti", 0))
	return jumlah

static func cukup_bahan(senarai: Array, kos: Array) -> bool:
	for b in kos:
		if bilangan(senarai, str(b.get("id", ""))) < int(b.get("kuantiti", 1)):
			return false
	return true

## Tolak bahan daripada senarai (SP: InventoryManager.senarai_barang; MP:
## salinan inventori server). Pemanggil mesti semak cukup_bahan dahulu.
static func tolak_bahan(senarai: Array, kos: Array) -> bool:
	if not cukup_bahan(senarai, kos):
		return false
	for b in kos:
		var id_b: String = str(b.get("id", ""))
		var baki: int = maxi(1, int(b.get("kuantiti", 1)))
		for i in range(senarai.size() - 1, -1, -1):
			if baki <= 0:
				break
			var e = senarai[i]
			if typeof(e) != TYPE_DICTIONARY or str((e as Dictionary).get("id", "")) != id_b:
				continue
			var ada: int = int((e as Dictionary).get("kuantiti", 0))
			if ada <= 0:
				continue
			var ambil: int = mini(ada, baki)
			baki -= ambil
			if ada - ambil <= 0:
				senarai.remove_at(i)
			else:
				(e as Dictionary)["kuantiti"] = ada - ambil
	return true

## Boleh upgrade? Pulangkan {ok, sebab}.
static func boleh_aksi(data: Dictionary, aksi: String) -> Dictionary:
	if not adalah_gun(data):
		return {"ok": false, "sebab": "Not a Gun"}
	if aksi == AKSI_LAMP:
		if lamp_terpasang(data):
			return {"ok": false, "sebab": "Lamp already installed"}
		return {"ok": true, "sebab": ""}
	if aksi == AKSI_DURA:
		if level_dura(data) >= MAX_LEVEL:
			return {"ok": false, "sebab": "Max durability upgrade"}
		return {"ok": true, "sebab": ""}
	return {"ok": false, "sebab": "Unknown action"}

## Terapkan upgrade pada satu dict Gun dan tolak bahan daripada senarai.
## Digunakan oleh SP (Gun dalam beg / equipped) dan server MP (Gun dalam
## inventori / slot tangan). `data` diubah di tempat; `senarai` diubah di tempat.
static func cuba_aksi(data: Dictionary, senarai_bahan: Array, aksi: String) -> Dictionary:
	var semak: Dictionary = boleh_aksi(data, aksi)
	if not bool(semak.get("ok", false)):
		return {"ok": false, "sebab": str(semak.get("sebab", "Cannot upgrade"))}
	var kos: Array = kos_aksi(aksi)
	if not cukup_bahan(senarai_bahan, kos):
		return {"ok": false, "sebab": "Not enough materials"}
	if not tolak_bahan(senarai_bahan, kos):
		return {"ok": false, "sebab": "Not enough materials"}
	if aksi == AKSI_LAMP:
		data["lamp"] = true
	elif aksi == AKSI_DURA:
		var lvl_baru: int = mini(level_dura(data) + 1, MAX_LEVEL)
		data["upgrade_dura"] = lvl_baru
		var maks_lama: int = DURA_ASAS + (lvl_baru - 1) * BONUS_SETIAP_LEVEL
		var maks_baru: int = DURA_ASAS + lvl_baru * BONUS_SETIAP_LEVEL
		var dura_lama: int = clampi(int(data.get("durability", DURA_ASAS)), 0, maks_lama)
		data["durability"] = clampi(dura_lama + BONUS_SETIAP_LEVEL, 0, maks_baru)
	_selaras_ikon(data)
	return {"ok": true, "sebab": "", "data": data, "kos": kos}

## Cari Gun dalam senarai inventori ikut uid (kosong = Gun pertama) dan upgrade.
static func cuba_inventori(senarai: Array, uid_sasaran: String, aksi: String) -> Dictionary:
	var indeks: int = -1
	if uid_sasaran != "":
		for i in senarai.size():
			var e = senarai[i]
			if typeof(e) == TYPE_DICTIONARY and str((e as Dictionary).get("uid", "")) == uid_sasaran:
				indeks = i
				break
	else:
		for i in senarai.size():
			var e = senarai[i]
			if adalah_gun(e) and int((e as Dictionary).get("kuantiti", 0)) > 0:
				indeks = i
				break
	if indeks < 0 or typeof(senarai[indeks]) != TYPE_DICTIONARY:
		return {"ok": false, "sebab": "Gun not found"}
	var data: Dictionary = senarai[indeks]
	if not adalah_gun(data):
		return {"ok": false, "sebab": "Not a Gun"}
	return cuba_aksi(data, senarai, aksi)

## Ikon paparan Gun (dengan lamp jika terpasang) untuk inventory/UI.
static func ikon(data) -> Texture2D:
	if typeof(data) == TYPE_DICTIONARY:
		var d: Dictionary = data
		if adalah_gun(d):
			if lamp_terpasang(d):
				if IKON_GUN_LAMP != null:
					return IKON_GUN_LAMP
			if IKON_GUN != null:
				return IKON_GUN
		var t = d.get("ikon")
		if t is Texture2D:
			return t
	return null

static func laluan_ikon(data) -> String:
	if adalah_gun(data):
		return LALUAN_IKON_GUN_LAMP if lamp_terpasang(data) else LALUAN_IKON_GUN
	if typeof(data) == TYPE_DICTIONARY:
		return str((data as Dictionary).get("ikon_path", ""))
	return ""

## Status ringkas English untuk panel UI / tooltip.
static func status_teks(data: Dictionary) -> String:
	if not adalah_gun(data):
		return ""
	var lvl: int = level_dura(data)
	var maks: int = maks_dura(data)
	var dura: int = clampi(int(data.get("durability", DURA_ASAS)), 0, maks)
	return "Durability %d/%d | Upgrade Lv %d/%d | Lamp: %s" % [
		dura, maks, lvl, MAX_LEVEL, "Installed" if lamp_terpasang(data) else "None"
	]
