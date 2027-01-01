extends Node

## Status hunger dan thirsty pemain (0..100, mula 100).
## Logik yang sama digunakan oleh single player (komponen ini) dan server MP
## (server_vital.gd) supaya kadar dan kesan bila 0 tidak berbeza.
## Bila 0, kesan menggunakan HP sedia ada melalui HealthComponent/take_damage
## (SP) atau aliran kerosakan vital server (MP); tiada sistem HP kedua.

const MAKS: float = 100.0
## Hunger turun penuh dalam 25 minit, Thirsty dalam 20 minit.
const KADAR_HUNGER: float = 100.0 / (25.0 * 60.0)
const KADAR_THIRSTY: float = 100.0 / (20.0 * 60.0)
## Bila 0: 1 HP lesap setiap 20 s (lapar) / 12 s (dahaga).
const SELANG_KEROSAKAN_LAPAR: float = 20.0
const SELANG_KEROSAKAN_DAHAGA: float = 12.0
## Flag utama: Hunger/Thirsty kosong menolak HP ikut kadar sedia ada.
const DAMAGE_BILA_KOSONG: bool = true
## Oxygen: penuh 100, habis dalam 2 minit di angkasa tanpa helmet.
## Bila 0: 1 HP lesap setiap 5 s. Zon beroksigen (The Gate, Ant Island, Bee Biome) dan
## helmet Aurora menghalang penyusutan. Dengan Basic EVA Suit + Basic EVA Helmet
## berdura > 0, Oxygen diisi semula 0 -> 100 dalam 5 s di mana-mana lokasi
## (termasuk asteroid dan angkasa). Zon selamat The Gate/Ant Island kekal
## seperti sebelum ini tanpa gear lengkap.
const KADAR_OXYGEN: float = 100.0 / (2.0 * 60.0)
const MASA_ISIAN_OXYGEN: float = 5.0
const KADAR_ISIAN_OXYGEN: float = 100.0 / MASA_ISIAN_OXYGEN
const SELANG_KEROSAKAN_OXYGEN: float = 5.0
const SELANG_AMARAN_NAFAS: float = 5.0
const OXYGEN_DAMAGE_BILA_KOSONG: bool = true
const RADIUS_OXYGEN_GATE: float = 160.0
const RADIUS_OXYGEN_ANT: float = 1700.0
const RADIUS_OXYGEN_BEE: float = 700.0
const ID_HELMET_AURORA: String = "item_0039"
const ID_BADAN_AURORA: String = "item_0038"
const PowerGridRef := preload("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const DurabilityRef := preload("res://scene/Item/Durability.gd")
## Pemulihan makanan/minuman beransur: 3 mata bar sesaat. Satu ikan masak
## (+50 hunger) pulih ~17 saat; satu botol air (+45 thirsty) pulih ~15 saat.
const KADAR_PULIH_HUNGER: float = 3.0
const KADAR_PULIH_THIRSTY: float = 3.0
## Auto makan/minum bila bar jatuh ke ambang ini atau bawah.
const AMBANG_AUTO: float = 30.0
## Item yang boleh dimakan/diminum melalui butang Use. Id sama untuk SP & MP.
## "timer" = makanan rosak selepas "masa" saat (Bottle of Water tiada).
## Space Fish Fillet ialah bahan mentah: tiada Food/Thirsty, Use disabled,
## tetapi timer spoil 5 minitnya kekal.
const ID_HP_PILL: String = "item_0013"
const ID_PROTEIN_DRINK: String = "item_0012"
const ITEM_MAKANAN: Dictionary = {
	"item_0005": {"nama": "Space Fish Fillet", "hunger": 0.0, "thirsty": 0.0, "timer": true, "masa": 300.0},
	"item_0034": {"nama": "Cooked Fish", "hunger": 50.0, "thirsty": 0.0, "timer": true, "masa": 600.0},
	"item_0010": {"nama": "Bottle of Water", "hunger": 0.0, "thirsty": 45.0, "timer": false},
	"item_0035": {"nama": "Fish Soup", "hunger": 70.0, "thirsty": 15.0, "timer": true, "masa": 600.0},
	"item_0012": {"nama": "Protein Drink", "hunger": 0.0, "thirsty": 0.0, "hp": 1, "timer": false},
	"item_0013": {"nama": "HP Pill", "hunger": 0.0, "thirsty": 0.0, "hp": 3, "timer": false},
}
## Makanan bertimer lalai rosak selepas 10 minit dan bertukar jadi Spoiled Food.
const MASA_TAMAT_MAKANAN: float = 600.0
## Kunci penanda timer makanan sedang berhenti (Storage, kapal, output Kitchen).
## Nilainya cap masa (Unix saat) ketika timer dibekukan; cap masa dalam
## `masa_tamat` kekal dalam bingkai beku itu dan dicairkan bila dikeluarkan.
const KUNCI_JEDA_TAMAT: String = "timer_pause_mula"
## Regenerasi HP daripada Hunger: 30 Hunger ditukar jadi 1 HP dalam 5 saat.
## Kadar = 6 Hunger sesaat. Berhenti bila Hunger 0 atau HP penuh.
const HUNGER_PER_HP: float = 30.0
const KADAR_HUNGER_KE_HP: float = 6.0
## Warna dan saiz baris stat Item Info (kongsi SP & MP).
const SAIZ_FON_MAKLUMAT: int = 7
const WARNA_MAKLUMAT_FOOD: Color = Color(1.0, 0.62, 0.22, 1.0)
const WARNA_MAKLUMAT_HP: Color = Color(0.45, 1.0, 0.55, 1.0)
const WARNA_MAKLUMAT_THIRSTY: Color = Color(0.42, 0.72, 1.0, 1.0)
const WARNA_MAKLUMAT_WEIGHT: Color = Color(1.0, 1.0, 1.0, 1.0)
## --- Berat dan kelajuan berkesan (kongsi SP & server MP) ---
## Had berat pemain dan kapal. Had kapal merangkumi inventori kapal + inventori
## pemain pemilik kapal.
const HAD_BERAT_PEMAIN: float = 1000.0
const HAD_BERAT_KAPAL: float = 10000.0
## 90%..100% had = kelajuan separuh; >100% had = tidak boleh bergerak.
const AMBANG_BERAT_PERLAHAN: float = 0.9
## Warna kuning amaran berat, sama dengan HUD Weight.
const WARNA_BERAT_AMARAN: Color = Color(1.0, 0.78, 0.35, 1.0)
const BERAT_LALAI: float = 1.0
## Kategori berat: makanan/air/hasil tani kecil/bahan asas = 1; bijih/batu/
## alatan/senjata = 2; bar logam/bahagian mesin = 3; mesin siap = 5.
const BERAT_ITEM: Dictionary = {
	"item_0001": 2.0, # Basic Iron Ore - bijih
	"item_0002": 1.0, # Meteorite Ice - bahan asas
	"item_0003": 1.0, # Raw Silica - bahan asas
	"item_0004": 2.0, # Rock Anomaly (Geode) - batu
	"item_0005": 1.0, # Space Fish Fillet - makanan
	"item_0006": 1.0, # Bioluminescent Oil - bahan asas
	"item_0007": 1.0, # Cosmic Scale - bahan asas
	"item_0008": 1.0, # Husk Slime - bahan asas
	"item_0009": 3.0, # Steel - bar logam
	"item_0010": 1.0, # Bottle of Water - air
	"item_0011": 1.0, # Oxygen Can - air
	"item_0012": 1.0, # Protein Drink - air/makanan
	"item_0013": 1.0, # HP Pill - makanan
	"item_0014": 2.0, # Magnetic Shield - alatan
	"item_0015": 1.0, # Starlight Honey - hasil tani kecil
	"item_0016": 1.0, # Bee Pollen - hasil tani kecil
	"item_0017": 1.0, # Beeswax - bahan asas
	"item_0018": 1.0, # Royal Jelly - hasil tani kecil
	"item_0019": 1.0, # Amber Bee Head - bahan asas
	"item_0020": 1.0, # Amber Bee Body - bahan asas
	"item_0021": 1.0, # Amber Bee Leg - bahan asas
	"item_0022": 1.0, # Amber Bee Wing - bahan asas
	"item_0023": 1.0, # Nila Bee Head - bahan asas
	"item_0024": 1.0, # Nila Bee Body - bahan asas
	"item_0025": 1.0, # Nila Bee Leg - bahan asas
	"item_0026": 1.0, # Nila Bee Wing - bahan asas
	"item_0027": 1.0, # Magma Bee Head - bahan asas
	"item_0028": 1.0, # Magma Bee Body - bahan asas
	"item_0029": 1.0, # Magma Bee Leg - bahan asas
	"item_0030": 1.0, # Magma Bee Wing - bahan asas
	"item_0031": 1.0, # Ant Chitin - bahan asas
	"item_0032": 1.0, # Ant Mandible - bahan asas
	"item_0033": 1.0, # Ant Acid - bahan asas
	"item_0034": 1.0, # Cooked Fish - makanan
	"item_0035": 1.0, # Fish Soup - makanan
	"item_0036": 1.0, # Spoiled Food - makanan
	"item_0038": 5.0, # Basic EVA Suit - peralatan
	"item_0039": 5.0, # Basic EVA Helmet - peralatan
	"item_0040": 5.0, # Basic EVA Shoes - peralatan
	"item_0041": 5.0, # Basic EVA Glove - peralatan
	"item_0042": 5.0, # Basic EVA Jetpack - peralatan
	"item_0043": 2.0, # Pistol - senjata
	"item_0044": 2.0, # Pickaxe - alatan
	"item_0045": 2.0, # Drill - alatan
	"item_0046": 2.0, # Oxyfuel - bahan api refined
	"item_0047": 2.0, # Flashlight - alatan
	"item_0048": 1.0, # Electronic Component - komponen refined
	"item_0049": 1.0, # Cable - komponen refined
	"item_0050": 1.0, # Fuse - komponen refined
	"item_0051": 1.0, # Battery - komponen refined
	"drone_ringan": 5.0, # Mk I Combat Drone - mesin siap
	"drone_sederhana": 5.0, # Mk II Combat Drone - mesin siap
	"drone_berat": 5.0, # Mk III Combat Drone - mesin siap
}
const ID_MAKANAN_BASI: String = "item_0036"
const NAMA_MAKANAN_BASI: String = "Spoiled Food"
const IKON_MAKANAN_BASI: String = "res://scene/Item/0036SpoiledFood/Image_spoiled_food.png"
const SCENE_MAKANAN_BASI: String = "res://scene/Item/0036SpoiledFood/0036SpoiledFood.tscn"

@export var max_hunger: float = 100.0
@export var max_thirsty: float = 100.0
@export var max_oxygen: float = 100.0
var hunger: float = 100.0
var thirsty: float = 100.0
var oxygen: float = 100.0
var o2_supply_aktif: bool = false
var _baki_oxygen: float = 0.0
## Timer amaran "Can't breathe"; -1 = belum aktif (bukan menyusut).
var _masa_amaran_nafas: float = -1.0
## Multiplayer: nilai rasmi dari server; komponen klien tidak menolak/mencederakan.
var rangkaian: bool = false
var _baki_lapar: float = 0.0
var _baki_dahaga: float = 0.0
## Baki pemulihan beransur yang belum diserap ke bar (SP) / dihantar server (MP).
var _pulih_hunger: float = 0.0
var _pulih_thirsty: float = 0.0
## Hunger yang sudah ditukar kepada HP (0..HUNGER_PER_HP) untuk 1 HP seterusnya.
var _progres_hp: float = 0.0
var _progres_regen_skill: float = 0.0
## Timer pemakaian Space Suit (2 durability setiap 60 s, SP).
var _masa_suit_dura: float = 0.0
## Timer pemakaian Space Helmet (2 durability setiap 60 s, SP).
var _masa_helmet_dura: float = 0.0
var _masa_skill_vakum: float = 0.0
var _masa_skill_hidup: float = 0.0

## Kesan item makanan/minuman ikut id item. Kosong = bukan makanan/minuman.
static func _skill_darab(kunci: String) -> float:
	var pokok := Engine.get_main_loop() as SceneTree
	if pokok == null:
		return 1.0
	var sm = pokok.root.get_node_or_null("SkillManager")
	if sm == null:
		return 1.0
	return float(sm.call("darab", kunci))

static func _skill_nilai(kunci: String) -> float:
	var pokok := Engine.get_main_loop() as SceneTree
	if pokok == null:
		return 0.0
	var sm = pokok.root.get_node_or_null("SkillManager")
	if sm == null:
		return 0.0
	return float(sm.call("efek", kunci))

static func kesan_makanan(id_item: String, faktor_cooking: float = -1.0) -> Dictionary:
	var mentah = ITEM_MAKANAN.get(id_item, {})
	if typeof(mentah) != TYPE_DICTIONARY or (mentah as Dictionary).is_empty():
		return {}
	var hasil: Dictionary = (mentah as Dictionary).duplicate(true)
	var faktor: float = _skill_darab("cooking_value") if faktor_cooking < 0.0 else faktor_cooking
	if absf(faktor - 1.0) > 0.0001:
		if hasil.has("hunger"):
			hasil["hunger"] = float(hasil["hunger"]) * faktor
		if hasil.has("thirsty"):
			hasil["thirsty"] = float(hasil["thirsty"]) * faktor
	return hasil

static func boleh_dimakan(id_item: String) -> bool:
	var kesan: Dictionary = kesan_makanan(id_item)
	if kesan.is_empty():
		return false
	return float(kesan.get("hunger", 0.0)) > 0.0 \
		or float(kesan.get("thirsty", 0.0)) > 0.0 \
		or float(kesan.get("hp", 0.0)) > 0.0

## HP Pill dan Protein Drink hanya boleh di-Use dari inventori Player.
static func hanya_dari_inventori_pemain(id_item: String) -> bool:
	return id_item == ID_HP_PILL or id_item == ID_PROTEIN_DRINK

## Jumlah HP yang dipulihkan oleh satu item (kongsi SP & MP).
static func hp_pulih_item(id_item: String) -> int:
	var mentah = ITEM_MAKANAN.get(id_item, {})
	if typeof(mentah) != TYPE_DICTIONARY:
		return 0
	return maxi(roundi(float((mentah as Dictionary).get("hp", 0.0))), 0)

## HP selepas makan satu item, dihadkan kepada max_hp. Pemain mati kekal mati.
static func hp_selepas_makan(hp_semasa: int, max_hp: int, id_item: String) -> int:
	if hp_semasa <= 0:
		return hp_semasa
	return mini(hp_semasa + hp_pulih_item(id_item), maxi(max_hp, 1))

static func adalah_makanan_bertimer(id_item: String) -> bool:
	return bool(ITEM_MAKANAN.get(id_item, {}).get("timer", false))

## Tempoh spoil (saat) satu unit makanan bertimer ikut id item.
static func masa_tamat_makanan(id_item: String) -> float:
	if not adalah_makanan_bertimer(id_item):
		return 0.0
	return maxf(float(ITEM_MAKANAN.get(id_item, {}).get("masa", MASA_TAMAT_MAKANAN)), 0.0)

## Pilih satu item terbaik untuk satu kesan (hunger atau thirsty): nilai
## pemulihan paling besar; seri dipilih ikut susunan inventori (indeks kecil
## dahulu). `kedudukan_item.call(id)` pulangkan indeks inventori atau -1.
static func _pilih_terbaik(kunci_kesan: String, kedudukan_item: Callable) -> String:
	var terbaik := ""
	var nilai_terbaik := 0.0
	var indeks_terbaik := 2147483647
	for id in ITEM_MAKANAN:
		var nilai: float = float(ITEM_MAKANAN[id].get(kunci_kesan, 0.0))
		if nilai <= 0.0:
			continue
		var indeks: int = int(kedudukan_item.call(str(id)))
		if indeks < 0:
			continue
		if nilai > nilai_terbaik + 0.0001 \
				or (absf(nilai - nilai_terbaik) <= 0.0001 and indeks < indeks_terbaik):
			terbaik = str(id)
			nilai_terbaik = nilai
			indeks_terbaik = indeks
	return terbaik

## Pilih item auto untuk hunger/thirsty yang sudah <= AMBANG_AUTO dan belum
## ada pemulihan tergilir. Logik sama untuk SP dan server MP.
## Makanan: pulih Hunger tertinggi. Minuman: pulih Thirsty tertinggi.
## Seri: ikut susunan inventori 1 hingga akhir melalui `kedudukan_item`.
static func pilihan_auto(hunger_semasa: float, thirsty_semasa: float,
		pulih_hunger_semasa: float, pulih_thirsty_semasa: float,
		kedudukan_item: Callable) -> Array:
	var hasil: Array = []
	if pulih_hunger_semasa <= 0.0001 and hunger_semasa <= AMBANG_AUTO:
		var id_h: String = _pilih_terbaik("hunger", kedudukan_item)
		if id_h != "":
			hasil.append(id_h)
	if pulih_thirsty_semasa <= 0.0001 and thirsty_semasa <= AMBANG_AUTO:
		var id_t: String = _pilih_terbaik("thirsty", kedudukan_item)
		if id_t != "":
			hasil.append(id_t)
	return hasil

## Berat satu unit item. Item tidak dikenali dianggap bahan asas (1).
static func berat_item(id_item: String, faktor_item: float = -1.0) -> float:
	var faktor: float = _skill_darab("item_weight") if faktor_item < 0.0 else faktor_item
	return float(BERAT_ITEM.get(id_item, BERAT_LALAI)) * faktor

## Jumlah berat bagi senarai inventori/simpanan format {id, kuantiti}.
static func berat_senarai(senarai: Array, faktor_item: float = -1.0) -> float:
	var jumlah := 0.0
	for e in senarai:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var banyak := int(e.get("kuantiti", 0))
		if banyak <= 0:
			continue
		jumlah += berat_item(str(e.get("id", "")), faktor_item) * float(banyak)
	return jumlah

## Bilangan unit sebenar yang boleh dipindah ke destinasi berdasarkan baki
## berat. `diminta` = kuantiti yang hendak dipindah; `had <= 0` = tiada had
## (contoh Storage/Beg). Baki 0 atau destinasi sudah melebihi had pulangkan 0
## untuk item berberat; item 0 berat sentiasa penuh.
static func kuantiti_ikut_baki_berat(berat_destinasi: float, had: float,
		id_item: String, diminta: int, faktor_item: float = -1.0) -> int:
	if diminta <= 0:
		return 0
	if had <= 0.0:
		return diminta
	var berat_unit: float = berat_item(id_item, faktor_item)
	if berat_unit <= 0.0:
		return diminta
	var baki: float = had - maxf(berat_destinasi, 0.0)
	if baki <= 0.0:
		return 0
	var muat: int = int(floor((baki + 0.000001) / berat_unit))
	return clampi(muat, 0, diminta)

## True bila berat sudah sampai ambang amaran 90% had.
static func berat_amaran(berat: float, had: float) -> bool:
	return had > 0.0 and berat >= had * AMBANG_BERAT_PERLAHAN

## True bila berat sudah penuh (sama dengan atau melebihi had).
static func berat_penuh(berat: float, had: float) -> bool:
	return had > 0.0 and berat >= had - 0.0001

## Teks amaran penuh dan warnanya (kongsi panel Ship dan Player).
const TEKS_OVERWEIGHT: String = "Overweight!"
const WARNA_OVERWEIGHT: Color = Color(1.0, 0.42, 0.36, 1.0)

## Pilih saiz fon paling besar (dari saiz_asas hingga saiz_min) yang masih
## muat dalam lebar kawasan yang ada.
static func saiz_fon_untuk_lebar(teks: String, font: Font, lebar_maks: float,
		saiz_asas: int, saiz_min: int = 4) -> int:
	var asas: int = maxi(saiz_asas, 1)
	var minimum: int = clampi(saiz_min, 1, asas)
	if font == null or teks == "" or lebar_maks <= 0.0:
		return asas
	for saiz in range(asas, minimum - 1, -1):
		if font.get_string_size(teks, HORIZONTAL_ALIGNMENT_LEFT, -1, saiz).x <= lebar_maks:
			return saiz
	return minimum

## Faktor kelajuan ikut berat: 1.0 (<90%), 0.5 (90%..100%), 0.0 (>100%).
static func faktor_kelajuan(berat: float, had: float) -> float:
	if had <= 0.0:
		return 1.0
	if berat > had:
		return 0.0
	if berat >= had * AMBANG_BERAT_PERLAHAN:
		return 0.5
	return 1.0

## Peratus kelajuan berkesan untuk paparan stat (100, 50 atau 0).
static func peratus_kelajuan(berat: float, had: float) -> int:
	return int(round(faktor_kelajuan(berat, had) * 100.0))

## Faktor kelajuan jetpack untuk paparan/gerakan: base/kapal/stesen kekal 1.0;
## di angkasa 1.0 dengan Basic EVA Jetpack berdura, 0.5 tanpa atau durability 0.
static func faktor_kelajuan_jetpack(angkasa: bool, item_backpack: String,
		durability: int) -> float:
	if not angkasa:
		return 1.0
	return DurabilityRef.faktor_kelajuan_jetpack(item_backpack, durability)

## Faktor kelajuan jetpack daripada peta equipment/durability (SP & server MP).
static func faktor_kelajuan_jetpack_peta(angkasa: bool, items, durability) -> float:
	if not angkasa:
		return 1.0
	return DurabilityRef.faktor_kelajuan_jetpack_peta(items, durability)

## Kelajuan berkesan (px/s) selepas penalti berat dan jetpack: penuh, separuh
## atau 0. Nilai asas datang daripada state/kapal sebenar, bukan pemalar di sini.
static func kelajuan_berkesan(kelajuan_asas: float, berat: float, had: float,
		faktor_jetpack: float = 1.0) -> int:
	var faktor: float = faktor_kelajuan(berat, had) * clampf(faktor_jetpack, 0.0, 1.0)
	return int(round(maxf(kelajuan_asas, 0.0) * faktor))

## Berat kapal = inventori kapal + inventori pemain pemilik.
static func berat_kapal(senarai_kapal: Array, senarai_pemain: Array) -> float:
	return berat_senarai(senarai_kapal) + berat_senarai(senarai_pemain)

static func faktor_kelajuan_kapal(senarai_kapal: Array, senarai_pemain: Array) -> float:
	return faktor_kelajuan(berat_kapal(senarai_kapal, senarai_pemain), HAD_BERAT_KAPAL)

## --- Timer makanan (kongsi SP & server MP) ---
## Setiap unit makanan bertimer simpan cap masa tamat (Unix saat) dalam
## `masa_tamat` (Array, disusun menaik). Unit baharu diberi cap bergilir
## t+D, t+2D, ... (D = tempoh seunit, `masa`); cantum stack kekalkan cap lama
## dan unit baharu sambung selepas cap paling lewat (max + D). Bila kuantiti
## berkurang, cap paling awal dikekalkan supaya timer baki stack tidak berubah.
## Pindah item bawa cap sedia ada dan tidak reset masa.
## Dalam bekas berhenti (Storage/kapal/output Kitchen), `timer_pause_mula`
## merekod saat beku. Bila dikeluarkan, cap dicairkan ikut baki masa.
static func _array_tamat(mentah) -> Array:
	var arr: Array = []
	if typeof(mentah) == TYPE_ARRAY:
		for v in mentah:
			if typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT:
				arr.append(float(v))
	elif typeof(mentah) == TYPE_FLOAT or typeof(mentah) == TYPE_INT:
		arr.append(float(mentah))
	arr.sort()
	return arr

static func _sekarang(sekarang: float = -1.0) -> float:
	return sekarang if sekarang >= 0.0 else Time.get_unix_time_from_system()

## Lengkapkan array cap masa kepada `qty` unit dengan cap bergilir.
## Cap sedia ada dikekalkan (tanpa potong) supaya pindah/belah stack tidak
## ubah timer. Unit yang tiada cap disambung selepas cap paling lewat
## (max + D, max + 2D, ...); jika tiada cap, mula pada t + D.
static func _lengkap_tamat(id_item: String, arr: Array, qty: int, t: float) -> void:
	var tempoh: float = masa_tamat_makanan(id_item)
	arr.sort()
	while arr.size() > qty:
		arr.pop_back()
	var terakhir: float = t
	if not arr.is_empty():
		terakhir = maxf(t, float(arr[arr.size() - 1]))
	while arr.size() < qty:
		terakhir += tempoh
		arr.append(terakhir)
	arr.sort()

static func _masa_rujukan_tamat(data: Dictionary, sekarang: float = -1.0) -> float:
	if data.has(KUNCI_JEDA_TAMAT):
		return float(data.get(KUNCI_JEDA_TAMAT, 0.0))
	return _sekarang(sekarang)

static func adalah_berhenti_tamat(data: Dictionary) -> bool:
	return data.has(KUNCI_JEDA_TAMAT)

## Bekukan timer entri (mula berhenti) pada saat `sekarang`. Jika entri sudah
## berhenti, kekalkan bingkai beku asal supaya baki masa tidak berubah.
static func bekukan_tamat(data: Dictionary, sekarang: float = -1.0) -> void:
	var id_item := str(data.get("id", ""))
	if not adalah_makanan_bertimer(id_item):
		return
	var t: float = _sekarang(sekarang)
	if data.has(KUNCI_JEDA_TAMAT):
		t = float(data.get(KUNCI_JEDA_TAMAT, t))
	var qty := maxi(int(data.get("kuantiti", 0)), 0)
	var arr: Array = _array_tamat(data.get("masa_tamat", []))
	_lengkap_tamat(id_item, arr, qty, t)
	data["masa_tamat"] = arr
	data[KUNCI_JEDA_TAMAT] = t

## Salin keadaan timer daripada entri sumber yang berada dalam bekas berhenti
## (simpanan/load) dan pastikan timer berhenti. Data lama tanpa penanda beku
## dianggap mula berhenti sekarang tanpa mengubah cap masa yang tersimpan.
static func muat_tamat_berhenti(data: Dictionary, sumber: Dictionary) -> void:
	var id_item := str(data.get("id", ""))
	if not adalah_makanan_bertimer(id_item):
		return
	if typeof(sumber.get("masa_tamat", null)) == TYPE_ARRAY:
		data["masa_tamat"] = (sumber.get("masa_tamat", []) as Array).duplicate()
	if typeof(sumber.get(KUNCI_JEDA_TAMAT, null)) == TYPE_FLOAT \
			or typeof(sumber.get(KUNCI_JEDA_TAMAT, null)) == TYPE_INT:
		data[KUNCI_JEDA_TAMAT] = float(sumber.get(KUNCI_JEDA_TAMAT))
	bekukan_tamat(data)

## Cairkan timer entri (berhenti -> aktif) pada saat `sekarang`.
static func cairkan_tamat(data: Dictionary, sekarang: float = -1.0) -> void:
	if not data.has(KUNCI_JEDA_TAMAT):
		return
	var id_item := str(data.get("id", ""))
	var pause: float = float(data.get(KUNCI_JEDA_TAMAT, 0.0))
	var t: float = _sekarang(sekarang)
	var delta: float = maxf(t - pause, 0.0)
	if adalah_makanan_bertimer(id_item):
		var arr: Array = _array_tamat(data.get("masa_tamat", []))
		for i in arr.size():
			arr[i] = float(arr[i]) + delta
		data["masa_tamat"] = arr
	data.erase(KUNCI_JEDA_TAMAT)

## Salinan cap masa AKTIF (Unix saat pada masa kini) untuk sejumlah unit yang
## akan dikeluarkan (cap paling lewat, selaras potong_tamat), tanpa ubah entri.
## Jika sumber berhenti, cap dicairkan mengikut baki masa. Kosong untuk item
## bukan makanan bertimer.
static func salin_tamat(data: Dictionary, jumlah: int) -> Array:
	if not adalah_makanan_bertimer(str(data.get("id", ""))) or jumlah <= 0:
		return []
	var id_item := str(data.get("id", ""))
	var qty := maxi(int(data.get("kuantiti", 0)), 0)
	var arr: Array = _array_tamat(data.get("masa_tamat", []))
	var t: float = _sekarang()
	var rujuk: float = _masa_rujukan_tamat(data, t)
	_lengkap_tamat(id_item, arr, qty, rujuk)
	var ambil: int = mini(jumlah, arr.size())
	var keluar: Array = arr.slice(arr.size() - ambil, arr.size())
	if data.has(KUNCI_JEDA_TAMAT):
		var delta: float = maxf(t - rujuk, 0.0)
		for i in keluar.size():
			keluar[i] = float(keluar[i]) + delta
	return keluar

## Pastikan entri timer ada satu cap per unit (data lama diisi tempoh penuh).
static func siapkan_tamat(data: Dictionary, sekarang: float = -1.0) -> Array:
	var id_item := str(data.get("id", ""))
	if not adalah_makanan_bertimer(id_item):
		return []
	var qty := maxi(int(data.get("kuantiti", 0)), 0)
	var arr: Array = _array_tamat(data.get("masa_tamat", []))
	var t: float = _masa_rujukan_tamat(data, sekarang)
	_lengkap_tamat(id_item, arr, qty, t)
	data["masa_tamat"] = arr
	return arr

## Tambah cap masa untuk `jumlah` unit baharu. `data["kuantiti"]` mesti sudah
## mengandungi jumlah baharu. `sumber_masa` = cap unit yang dipindah (jika
## ada); cap itu dikekalkan tanpa reset. Unit baharu tanpa cap sambung selepas
## cap paling lewat (max + D, max + 2D, ...) supaya spoil bergilir satu unit
## setiap D. `berhenti=true` menandakan destinasi ialah bekas berhenti
## (Storage/kapal/output Kitchen). Bila entri destinasi sudah berhenti, cap
## sumber ditukar ke bingkai beku sedia ada supaya baki masanya kekal.
static func tambah_tamat(data: Dictionary, jumlah: int,
		sumber_masa = [], sekarang: float = -1.0, berhenti: bool = false) -> void:
	var id_item := str(data.get("id", ""))
	if not adalah_makanan_bertimer(id_item) or jumlah <= 0:
		return
	var total := maxi(int(data.get("kuantiti", 0)), 0)
	var lama: int = maxi(total - jumlah, 0)
	var t: float = _sekarang(sekarang)
	var sudah_berhenti: bool = data.has(KUNCI_JEDA_TAMAT)
	var rujuk: float = float(data.get(KUNCI_JEDA_TAMAT, t)) if sudah_berhenti else t
	var arr: Array = _array_tamat(data.get("masa_tamat", []))
	var tempoh: float = masa_tamat_makanan(id_item)
	_lengkap_tamat(id_item, arr, lama, rujuk)
	var terakhir: float = float(arr[arr.size() - 1]) if not arr.is_empty() else rujuk
	var sumber: Array = _array_tamat(sumber_masa)
	var anjak: float = maxf(t - rujuk, 0.0)
	for i in jumlah:
		var cap: float
		if i < sumber.size():
			cap = float(sumber[i])
			if sudah_berhenti:
				cap -= anjak
		else:
			terakhir += tempoh
			cap = terakhir
		arr.append(cap)
		terakhir = maxf(terakhir, cap)
	arr.sort()
	data["masa_tamat"] = arr
	if berhenti and not sudah_berhenti:
		data[KUNCI_JEDA_TAMAT] = t

## Buang cap masa paling lewat untuk `jumlah` unit yang dikurangkan (makan,
## guna, buang atau pindah). Cap paling awal dikekalkan supaya timer baki
## stack tidak berubah. `data["kuantiti"]` mesti sudah ditolak. Pulang cap
## AKTIF yang dikeluarkan.
static func potong_tamat(data: Dictionary, jumlah: int, sekarang: float = -1.0) -> Array:
	var keluar: Array = []
	var id_item := str(data.get("id", ""))
	if not adalah_makanan_bertimer(id_item) or jumlah <= 0:
		return keluar
	var baki := maxi(int(data.get("kuantiti", 0)), 0)
	var t: float = _sekarang(sekarang)
	var sudah_berhenti: bool = data.has(KUNCI_JEDA_TAMAT)
	var rujuk: float = float(data.get(KUNCI_JEDA_TAMAT, t)) if sudah_berhenti else t
	var arr: Array = _array_tamat(data.get("masa_tamat", []))
	var asal: int = baki + jumlah
	_lengkap_tamat(id_item, arr, asal, rujuk)
	for _i in jumlah:
		if not arr.is_empty():
			keluar.append(float(arr.pop_back()))
	while arr.size() > baki:
		arr.pop_back()
	keluar.sort()
	if sudah_berhenti:
		var delta: float = maxf(t - rujuk, 0.0)
		for i in keluar.size():
			keluar[i] = float(keluar[i]) + delta
	if baki <= 0:
		data.erase("masa_tamat")
		data.erase(KUNCI_JEDA_TAMAT)
	else:
		data["masa_tamat"] = arr
	return keluar

## Proses tamat tempoh untuk satu senarai entri (SP InventoryManager atau
## senarai server). Setiap panggilan menukar satu unit tamat bagi setiap entri
## kepada Spoiled Food; baki stack kekal dengan cap masa asal (tidak di-reset
## ke tempoh penuh). Entri yang berhenti (bekas) dilangkau.
static func proses_tamat_senarai(senarai: Array, sekarang: float = -1.0) -> int:
	var jumlah_basi: int = 0
	var t: float = _sekarang(sekarang)
	var i: int = 0
	while i < senarai.size():
		var e = senarai[i]
		if typeof(e) != TYPE_DICTIONARY:
			i += 1
			continue
		var id_item := str(e.get("id", ""))
		var qty := maxi(int(e.get("kuantiti", 0)), 0)
		if qty <= 0:
			senarai.remove_at(i)
			continue
		if not adalah_makanan_bertimer(id_item):
			i += 1
			continue
		if e.has(KUNCI_JEDA_TAMAT):
			i += 1
			continue
		var arr: Array = _array_tamat(e.get("masa_tamat", []))
		_lengkap_tamat(id_item, arr, qty, t)
		if not arr.is_empty() and float(arr[0]) <= t:
			arr.pop_front()
			qty -= 1
			jumlah_basi += 1
			if qty <= 0:
				senarai.remove_at(i)
				continue
			e["kuantiti"] = qty
			while arr.size() > qty:
				arr.pop_back()
		if arr.is_empty():
			e.erase("masa_tamat")
		else:
			e["masa_tamat"] = arr
		i += 1
	return jumlah_basi

## Baki masa untuk unit paling awal (saat), -1 jika item tiada timer.
## Untuk entri berhenti, baki dibaca pada saat beku (tidak berkurangan).
static func baki_masa_saat(data: Dictionary, sekarang: float = -1.0) -> float:
	if not adalah_makanan_bertimer(str(data.get("id", ""))):
		return -1.0
	var arr: Array = _array_tamat(data.get("masa_tamat", []))
	if arr.is_empty():
		return -1.0
	var t: float = _masa_rujukan_tamat(data, sekarang)
	return maxf(float(arr[0]) - t, 0.0)

## Teks baki masa untuk Item Info (contoh "09:59"). Kosong jika tiada timer.
static func teks_baki_masa(data: Dictionary) -> String:
	var baki: float = baki_masa_saat(data)
	if baki < 0.0:
		return ""
	var saat: int = int(ceil(baki))
	return "%02d:%02d" % [int(saat / 60), saat % 60]

## Kesan satu item pada giliran pemulihan (SP dan server MP).
static func tambah_pemulihan_status(pulih_hunger_semasa: float,
		pulih_thirsty_semasa: float, id_item: String, faktor_cooking: float = -1.0) -> Dictionary:
	var kesan: Dictionary = kesan_makanan(id_item, faktor_cooking)
	return {
		"pulih_hunger": maxf(0.0, pulih_hunger_semasa) + maxf(float(kesan.get("hunger", 0.0)), 0.0),
		"pulih_thirsty": maxf(0.0, pulih_thirsty_semasa) + maxf(float(kesan.get("thirsty", 0.0)), 0.0),
	}

## Regenerasi HP daripada Hunger (kongsi SP & server MP): 30 Hunger -> 1 HP
## dalam 5 saat (6 Hunger sesaat). Hanya bermula bila Hunger cukup 30 (atau
## progres sudah berjalan); berhenti bila HP penuh atau Hunger 0. Hunger di
## bawah 30 tidak diserap, supaya makanan yang baru dimakan menaikkan bar
## Hunger seperti biasa.
## `progres_hp` = Hunger yang sudah dikumpul untuk HP seterusnya (0..30).
## Regen HP skill Toughness (Rest Regen): kadar HP/s, simpan pecahan.
static func langkah_regen_skill(hp_semasa: int, max_hp: int, progres: float,
		kadar: float, delta: float) -> Dictionary:
	var hp: int = clampi(hp_semasa, 0, maxi(max_hp, 1))
	var prog: float = maxf(progres, 0.0)
	var dt: float = maxf(delta, 0.0)
	if hp <= 0 or hp >= max_hp or kadar <= 0.0 or dt <= 0.0:
		return {"hp": hp, "progres": 0.0}
	prog += kadar * dt
	var tambah: int = int(floor(prog + 0.000001))
	if tambah > 0:
		var baru: int = mini(max_hp, hp + tambah)
		prog = maxf(0.0, prog - float(baru - hp))
		hp = baru
	if hp >= max_hp:
		prog = 0.0
	return {"hp": hp, "progres": prog}

static func langkah_regen_hp(hp_semasa: int, max_hp: int, hunger_semasa: float,
		progres_hp: float, delta: float) -> Dictionary:
	var hp: int = clampi(hp_semasa, 0, maxi(max_hp, 1))
	var h: float = maxf(hunger_semasa, 0.0)
	var prog: float = clampf(progres_hp, 0.0, HUNGER_PER_HP)
	var sisa: float = maxf(delta, 0.0)
	if hp <= 0 or hp >= max_hp or h <= 0.0:
		return {"hp": hp, "hunger": h, "progres_hp": 0.0, "pulih_hp": 0}
	if prog <= 0.0001 and h < HUNGER_PER_HP - 0.0001:
		return {"hp": hp, "hunger": h, "progres_hp": 0.0, "pulih_hp": 0}
	var pulih: int = 0
	while sisa > 0.0 and hp < max_hp and h > 0.0:
		if prog <= 0.0001 and h < HUNGER_PER_HP - 0.0001:
			break
		var masa_tunggu: float = (HUNGER_PER_HP - prog) / KADAR_HUNGER_KE_HP
		var guna: float = minf(sisa, masa_tunggu)
		var hunger_guna: float = guna * KADAR_HUNGER_KE_HP
		if hunger_guna >= h - 0.000001:
			prog += h
			h = 0.0
			sisa = 0.0
			if prog >= HUNGER_PER_HP - 0.0001:
				hp += 1
				pulih += 1
			break
		h -= hunger_guna
		prog += hunger_guna
		sisa -= guna
		if prog >= HUNGER_PER_HP - 0.0001:
			hp += 1
			pulih += 1
			prog = 0.0
	if hp >= max_hp or h <= 0.0:
		prog = 0.0
	return {"hp": hp, "hunger": h, "progres_hp": prog, "pulih_hp": pulih}

## Adakah Hunger -> HP aktif pada bingkai ini? (kongsi SP & server MP)
static func regen_hp_aktif(hp_semasa: int, max_hp: int, hunger_semasa: float,
		progres_hp: float) -> bool:
	if hp_semasa <= 0 or hp_semasa >= max_hp or hunger_semasa <= 0.0:
		return false
	return hunger_semasa >= HUNGER_PER_HP - 0.0001 or progres_hp > 0.0001

## Langkah status yang sama untuk SP dan server MP.
## Pulang {hunger, thirsty, baki_lapar, baki_dahaga, kerosakan} dengan
## "kerosakan" = bilangan HP yang perlu ditolak melalui sistem HP sedia ada.
static func langkah(hunger_semasa: float, thirsty_semasa: float,
		baki_lapar: float, baki_dahaga: float, delta: float,
		pulih_hunger_semasa: float = 0.0, pulih_thirsty_semasa: float = 0.0,
		regen_hp_aktif: bool = false, faktor_hunger: float = -1.0,
		faktor_thirst: float = -1.0) -> Dictionary:
	var f_hunger: float = _skill_darab("hunger_rate") if faktor_hunger < 0.0 else faktor_hunger
	var f_thirst: float = _skill_darab("thirst_rate") if faktor_thirst < 0.0 else faktor_thirst
	var h: float = clampf(hunger_semasa, 0.0, MAKS)
	var t: float = clampf(thirsty_semasa, 0.0, MAKS)
	var bl: float = maxf(baki_lapar, 0.0)
	var bd: float = maxf(baki_dahaga, 0.0)
	var ph: float = maxf(pulih_hunger_semasa, 0.0)
	var pt: float = maxf(pulih_thirsty_semasa, 0.0)
	var dt: float = maxf(delta, 0.0)
	if dt > 0.0:
		# Semasa Hunger -> HP aktif, Hunger hanya ditukar pada kadar 6/s (tiada
		# susutan lapar berasingan) supaya 30 Hunger tepat = 1 HP dalam 5 saat.
		if not regen_hp_aktif:
			h = maxf(0.0, h - KADAR_HUNGER * dt * f_hunger)
		t = maxf(0.0, t - KADAR_THIRSTY * dt * f_thirst)
		# Pemulihan beransur dari makanan/minuman yang dimakan.
		if ph > 0.0:
			if h >= MAKS:
				ph = 0.0
			else:
				var beri_h: float = minf(minf(ph, KADAR_PULIH_HUNGER * dt), MAKS - h)
				h += beri_h
				ph -= beri_h
				if ph < 0.0001 or h >= MAKS - 0.0001:
					ph = 0.0
		if pt > 0.0:
			if t >= MAKS:
				pt = 0.0
			else:
				var beri_t: float = minf(minf(pt, KADAR_PULIH_THIRSTY * dt), MAKS - t)
				t += beri_t
				pt -= beri_t
				if pt < 0.0001 or t >= MAKS - 0.0001:
					pt = 0.0
		if h <= 0.0:
			bl += dt
		else:
			bl = 0.0
		if t <= 0.0:
			bd += dt
		else:
			bd = 0.0
	# Timer tick asal dikira sentiasa: SP/MP guna bilangan tick untuk popup
	# visual "HP -1 due to ..." walaupun flag damage dimatikan.
	var tik_lapar: int = 0
	var tik_dahaga: int = 0
	while bl >= SELANG_KEROSAKAN_LAPAR:
		bl -= SELANG_KEROSAKAN_LAPAR
		tik_lapar += 1
	while bd >= SELANG_KEROSAKAN_DAHAGA:
		bd -= SELANG_KEROSAKAN_DAHAGA
		tik_dahaga += 1
	var rosak: int = (tik_lapar + tik_dahaga) if DAMAGE_BILA_KOSONG else 0
	return {
		"hunger": h, "thirsty": t,
		"baki_lapar": bl, "baki_dahaga": bd,
		"pulih_hunger": ph, "pulih_thirsty": pt,
		"kerosakan": rosak,
		"tik_lapar": tik_lapar, "tik_dahaga": tik_dahaga,
	}

## Satu langkah Oxygen (kongsi SP dan server MP). `menyusut` true hanya di
## angkasa, tanpa helmet dan di luar zon beroksigen. `mengisi` true bila
## pemain pakai Basic EVA Suit + Basic EVA Helmet berdura > 0, di mana-mana
## lokasi; kadar isian sama rata 20/s (0 -> 100 dalam 5 s). Bila Oxygen 0,
## timer mengira 1 tick setiap SELANG_KEROSAKAN_OXYGEN untuk tolak HP + popup.
static func langkah_oxygen(oxygen_semasa: float, baki_oxygen: float, delta: float,
		menyusut: bool, mengisi: bool = false, faktor_oxygen: float = -1.0) -> Dictionary:
	var f_oxygen: float = _skill_darab("oxygen_usage") if faktor_oxygen < 0.0 else faktor_oxygen
	var ox: float = clampf(oxygen_semasa, 0.0, MAKS)
	var baki: float = maxf(baki_oxygen, 0.0)
	var dt: float = maxf(delta, 0.0)
	var tik: int = 0
	if mengisi:
		baki = 0.0
		if dt > 0.0:
			ox = minf(MAKS, ox + KADAR_ISIAN_OXYGEN * dt)
	elif not menyusut:
		baki = 0.0
	elif dt > 0.0:
		if ox > 0.0:
			ox = maxf(0.0, ox - KADAR_OXYGEN * dt * f_oxygen)
			baki = 0.0
		else:
			baki += dt
			while baki >= SELANG_KEROSAKAN_OXYGEN:
				baki -= SELANG_KEROSAKAN_OXYGEN
				tik += 1
	var rosak: int = tik if OXYGEN_DAMAGE_BILA_KOSONG else 0
	return {
		"oxygen": ox, "baki_oxygen": baki,
		"kerosakan": rosak, "tik_oxygen": tik,
	}

## Amaran "Can't breathe": satu popup serta-merta bila Oxygen mula susut,
## kemudian setiap SELANG_AMARAN_NAFAS (5 s) sepanjang menyusut. Pulangkan
## {masa, popup}; masa -1 bermaksud timer tidak aktif.
static func langkah_amaran_nafas(masa: float, menyusut: bool, delta: float) -> Dictionary:
	if not menyusut:
		return {"masa": -1.0, "popup": 0}
	var m: float = maxf(masa, 0.0) if masa >= 0.0 else 0.0
	var jumlah: int = 1 if masa < 0.0 else 0
	m += maxf(delta, 0.0)
	while m >= SELANG_AMARAN_NAFAS - 0.000001:
		m = maxf(m - SELANG_AMARAN_NAFAS, 0.0)
		jumlah += 1
	return {"masa": m, "popup": jumlah}

## True bila posisi berada di kawasan selamat untuk isian semula Oxygen:
## The Gate atau Ant Island sahaja (Bee Biome tidak mengisi semula).
static func kawasan_selamat_oxygen(pos: Vector2, dunia: Node) -> bool:
	if dunia == null or not is_instance_valid(dunia):
		return false
	var gate: Node2D = null
	var nod_gate: Node = dunia.get_node_or_null("Y_Sort_Container/GateWalls")
	if nod_gate == null:
		nod_gate = dunia.find_child("GateWalls", true, false)
	if nod_gate is Node2D:
		gate = nod_gate as Node2D
	if gate != null and pos.distance_to(gate.global_position) <= RADIUS_OXYGEN_GATE:
		return true
	var pokok := dunia.get_tree()
	if pokok != null:
		for n in pokok.get_nodes_in_group("BiomeKoloniAnt"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if n.has_method("dalam_asteroid") and bool(n.call("dalam_asteroid", pos)):
				return true
			if pos.distance_to((n as Node2D).global_position) <= RADIUS_OXYGEN_ANT:
				return true
	return false

## True bila Basic EVA Helmet + Basic EVA Suit dipakai serentak dan kedua-dua
## durability masih > 0 (syarat isian semula Oxygen).
static func perlindungan_oxygen_berdura(item_head: String, item_body: String,
		dura_head: int, dura_body: int) -> bool:
	return item_head == ID_HELMET_AURORA and item_body == ID_BADAN_AURORA \
		and dura_head > 0 and dura_body > 0

## Versi peta equipment/durability untuk server MP.
static func perlindungan_oxygen_peta(peralatan, dura) -> bool:
	if typeof(peralatan) != TYPE_DICTIONARY:
		return false
	var p: Dictionary = peralatan
	var d: Dictionary = dura if typeof(dura) == TYPE_DICTIONARY else {}
	var dura_head: int = int(d.get("head", 100)) if d.has("head") else 100
	var dura_body: int = int(d.get("body", 100)) if d.has("body") else 100
	return perlindungan_oxygen_berdura(str(p.get("head", "")),
		str(p.get("body", "")), dura_head, dura_body)

## True bila posisi berada dalam kawasan beroksigen: sekitar The Gate,
## Ant Island atau Bee Biome. Zon dikenal pasti dari pokok dunia (SP dan server MP).
## True bila posisi berada atas tile jaringan grid yang mempunyai Oxygen Diffuser.
static func dalam_rangkaian_oksigen(pos: Vector2, dunia: Node) -> bool:
	if dunia == null or not is_instance_valid(dunia):
		return false
	var pokok := dunia.get_tree()
	if pokok == null:
		return false
	return PowerGridRef.kedudukan_dalam_oksigen(pos, pokok)

static func kawasan_beroksigen(pos: Vector2, dunia: Node) -> bool:
	if kawasan_selamat_oxygen(pos, dunia):
		return true
	if dalam_rangkaian_oksigen(pos, dunia):
		return true
	if dunia == null or not is_instance_valid(dunia):
		return false
	var pokok := dunia.get_tree()
	if pokok != null:
		for n in pokok.get_nodes_in_group("BiomeLebah"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			var jejari: float = RADIUS_OXYGEN_BEE
			if n.get("jejari_biome") != null:
				jejari = float(n.get("jejari_biome"))
			if pos.distance_to((n as Node2D).global_position) <= jejari:
				return true
	return false

func _dunia_untuk_pemain(pemain: Node) -> Node:
	if pemain == null or not is_instance_valid(pemain):
		return null
	var pokok := pemain.get_tree()
	if pokok != null and pokok.current_scene != null:
		return pokok.current_scene
	if pemain.owner != null:
		return pemain.owner
	return pemain.get_parent()

## SP: Oxygen menyusut di angkasa/asteroid (BaseState atau AngkasaState) bila
## tiada perlindungan lengkap (Basic EVA Helmet + Basic EVA Suit) dan berada
## di luar tiga zon beroksigen: The Gate, Ant Island, Bee Biome.
func _menyusut_oxygen() -> bool:
	var pemain: Node = get_parent()
	if pemain == null or not is_instance_valid(pemain):
		return false
	var ada_helm: bool = EquipAuroraRef.item_slot(pemain, "head") == ID_HELMET_AURORA
	var ada_badan: bool = EquipAuroraRef.item_slot(pemain, "body") == ID_BADAN_AURORA
	if ada_helm and ada_badan:
		return false
	if pemain is Node2D and kawasan_beroksigen((pemain as Node2D).global_position, _dunia_untuk_pemain(pemain)):
		return false
	return true

## SP: Oxygen diisi semula di mana-mana lokasi (termasuk asteroid dan
## angkasa) dengan Basic EVA Helmet + Basic EVA Suit yang kedua-duanya
## berdura > 0. Zon selamat The Gate/Ant Island kekal seperti sebelum ini.
func _mengisi_oxygen() -> bool:
	var pemain: Node = get_parent()
	if pemain == null or not is_instance_valid(pemain):
		return false
	if _dalam_rangkaian_oksigen_pemain():
		return true
	return perlindungan_oxygen_berdura(
		EquipAuroraRef.item_slot(pemain, "head"),
		EquipAuroraRef.item_slot(pemain, "body"),
		EquipAuroraRef.dura_slot(pemain, "head"),
		EquipAuroraRef.dura_slot(pemain, "body"))

func _dalam_rangkaian_oksigen_pemain() -> bool:
	var pemain: Node = get_parent()
	if pemain == null or not is_instance_valid(pemain) or not (pemain is Node2D):
		return false
	return dalam_rangkaian_oksigen((pemain as Node2D).global_position,
		_dunia_untuk_pemain(pemain))

func _process(delta: float) -> void:
	if rangkaian:
		return
	_langkah_tempatan(delta)

## Satu langkah SP. Pulang bilangan HP yang ditolak (untuk ujian).
func _langkah_tempatan(delta: float) -> int:
	var hc: Node = get_parent().get_node_or_null("HealthComponent") if get_parent() != null else null
	if hc != null and (bool(hc.get("is_dead")) or int(hc.get("hp")) <= 0):
		return 0
	_kemas_kini_suit_dura(delta)
	_kemas_kini_helmet_dura(delta)
	var regen_aktif: bool = hc != null and regen_hp_aktif(
		int(hc.get("hp")), int(hc.get("max_hp")), hunger, _progres_hp)
	var hasil: Dictionary = langkah(hunger, thirsty, _baki_lapar, _baki_dahaga, delta,
		_pulih_hunger, _pulih_thirsty, regen_aktif)
	hunger = clampf(float(hasil["hunger"]), 0.0, max_hunger)
	thirsty = clampf(float(hasil["thirsty"]), 0.0, max_thirsty)
	_baki_lapar = float(hasil["baki_lapar"])
	_baki_dahaga = float(hasil["baki_dahaga"])
	_pulih_hunger = float(hasil.get("pulih_hunger", _pulih_hunger))
	_pulih_thirsty = float(hasil.get("pulih_thirsty", _pulih_thirsty))
	# Hunger -> HP: 30 Hunger ditukar jadi 1 HP dalam 5 saat; berhenti bila
	# Hunger 0 atau HP penuh.
	if hc != null and not bool(hc.get("is_dead")):
		var regen: Dictionary = langkah_regen_hp(int(hc.get("hp")), int(hc.get("max_hp")),
			hunger, _progres_hp, delta)
		hunger = clampf(float(regen["hunger"]), 0.0, max_hunger)
		_progres_hp = float(regen["progres_hp"])
		if int(regen["hp"]) != int(hc.get("hp")):
			hc.set("hp", int(regen["hp"]))
	if hc != null:
		var regen_skill: Dictionary = langkah_regen_skill(
			int(hc.get("hp")), int(hc.get("max_hp")), _progres_regen_skill,
			_skill_nilai("toughness_regen"), delta)
		_progres_regen_skill = float(regen_skill["progres"])
		if int(regen_skill["hp"]) != int(hc.get("hp")):
			hc.set("hp", int(regen_skill["hp"]))
	_auto_makan_minum()
	var mengisi_oxygen: bool = _mengisi_oxygen()
	var menyusut_oxygen: bool = _menyusut_oxygen() and not mengisi_oxygen
	var sm_vakum = get_node_or_null("/root/SkillManager")
	if sm_vakum != null:
		_masa_skill_vakum += delta
		_masa_skill_hidup += delta
		if _masa_skill_vakum >= 1.0:
			var detik_v: int = int(_masa_skill_vakum)
			_masa_skill_vakum -= float(detik_v)
			if menyusut_oxygen:
				sm_vakum.call("tambah_aksi", "vacuum", detik_v)
		if _masa_skill_hidup >= 30.0:
			_masa_skill_hidup -= 30.0
			sm_vakum.call("tambah_aksi", "survive", 1)
	var hasil_o: Dictionary = langkah_oxygen(oxygen, _baki_oxygen, delta,
		menyusut_oxygen, mengisi_oxygen)
	oxygen = clampf(float(hasil_o["oxygen"]), 0.0, max_oxygen)
	_baki_oxygen = float(hasil_o["baki_oxygen"])
	var amaran_nafas: Dictionary = langkah_amaran_nafas(_masa_amaran_nafas, menyusut_oxygen, delta)
	_masa_amaran_nafas = float(amaran_nafas["masa"])
	var rosak: int = int(hasil["kerosakan"]) + int(hasil_o["kerosakan"])
	var tik_lapar: int = int(hasil.get("tik_lapar", 0))
	var tik_dahaga: int = int(hasil.get("tik_dahaga", 0))
	var tik_oxygen: int = int(hasil_o.get("tik_oxygen", 0))
	if rosak > 0 and hc != null:
		for _i in rosak:
			if bool(hc.get("is_dead")) or int(hc.get("hp")) <= 0:
				break
			hc.call("take_damage", 1.0)
	# Popup visual setiap tick timer; HP tidak ditolak bila flag false.
	for _i in int(amaran_nafas.get("popup", 0)):
		_papar_popup_status("Can't breathe")
	for _i in tik_lapar:
		_papar_popup_status("HP -1 due to hunger")
	for _i in tik_dahaga:
		_papar_popup_status("HP -1 due to thirsty")
	for _i in tik_oxygen:
		_papar_popup_status("HP -1 due to oxygen")
	return rosak

func _papar_popup_status(teks: String) -> void:
	if not is_inside_tree():
		return
	var ibu := get_parent()
	if ibu == null or not is_instance_valid(ibu) or not (ibu is Node2D):
		return
	DropComponent.tunjuk_popup_terapung(null, teks, (ibu as Node2D).global_position, self,
		DropComponent.WARNA_POPUP_TOLAK)

## SP: Space Suit yang dipakai susut 2 durability setiap 60 s.
func _kemas_kini_suit_dura(delta: float) -> void:
	var pemain: Node = get_parent()
	if pemain == null or not is_instance_valid(pemain):
		_masa_suit_dura = 0.0
		return
	var dipakai: bool = EquipAuroraRef.item_slot(pemain, "body") == ID_BADAN_AURORA \
		and not _dalam_rangkaian_oksigen_pemain()
	var hasil: Dictionary = DurabilityRef.langkah_masa_suit(_masa_suit_dura, delta, dipakai)
	_masa_suit_dura = float(hasil["masa"])
	var n: int = int(hasil["susut"])
	while n > 0:
		if EquipAuroraRef.item_slot(pemain, "body") != ID_BADAN_AURORA:
			break
		var ambil: int = mini(n, DurabilityRef.SUSUT_SUIT_DIPAKAI)
		DurabilityRef.kurangkan_aurora(pemain, "body", ambil)
		n -= ambil

## Respawn: penuhkan semula Hunger dan Thirsty (100/100) serta kosongkan timer.
## SP: Basic EVA Helmet yang dipakai susut 2 durability setiap 60 s.
func _kemas_kini_helmet_dura(delta: float) -> void:
	var pemain: Node = get_parent()
	if pemain == null or not is_instance_valid(pemain):
		_masa_helmet_dura = 0.0
		return
	var dipakai: bool = EquipAuroraRef.item_slot(pemain, "head") == ID_HELMET_AURORA \
		and not _dalam_rangkaian_oksigen_pemain()
	var hasil: Dictionary = DurabilityRef.langkah_masa_helmet(_masa_helmet_dura, delta, dipakai)
	_masa_helmet_dura = float(hasil["masa"])
	var n: int = int(hasil["susut"])
	while n > 0:
		if EquipAuroraRef.item_slot(pemain, "head") != ID_HELMET_AURORA:
			break
		var ambil: int = mini(n, DurabilityRef.SUSUT_HELMET_DIPAKAI)
		DurabilityRef.kurangkan_aurora(pemain, "head", ambil)
		n -= ambil

## Respawn: penuhkan semula Hunger dan Thirsty (100/100) serta kosongkan timer.
func reset_penuh() -> void:
	_masa_suit_dura = 0.0
	_masa_helmet_dura = 0.0
	_masa_amaran_nafas = -1.0
	hunger = max_hunger
	thirsty = max_thirsty
	oxygen = max_oxygen
	_baki_oxygen = 0.0
	_baki_lapar = 0.0
	_baki_dahaga = 0.0
	_pulih_hunger = 0.0
	_pulih_thirsty = 0.0
	_progres_hp = 0.0

## Tambah pemulihan beransur ke dalam giliran (dipakai SP dan ujian).
func tambah_pemulihan(hunger_tambah: float, thirsty_tambah: float) -> void:
	_pulih_hunger = maxf(0.0, _pulih_hunger) + maxf(hunger_tambah, 0.0)
	_pulih_thirsty = maxf(0.0, _pulih_thirsty) + maxf(thirsty_tambah, 0.0)

## SP: auto makan/minum item yang ada dalam inventori bila bar <= 30.
## Pilihan item guna logik kongsi yang sama dengan server MP.
func _auto_makan_minum() -> void:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null or not inv.has_method("bilangan_item"):
		return
	var pilihan: Array = pilihan_auto(hunger, thirsty, _pulih_hunger, _pulih_thirsty,
		func(id_item): return _indeks_item_inventori(inv, str(id_item)))
	for id_item in pilihan:
		guna_item(str(id_item))

func _indeks_item_inventori(inv: Node, id_item: String) -> int:
	var senarai = inv.get("senarai_barang")
	if typeof(senarai) != TYPE_ARRAY:
		return -1
	for i in (senarai as Array).size():
		var e = senarai[i]
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item \
				and int(e.get("kuantiti", 0)) > 0:
			return i
	return -1

## SP: guna satu item makanan/minuman dari inventori tempatan.
func guna_item(id_item: String) -> bool:
	if rangkaian:
		return false
	if not boleh_dimakan(id_item):
		return false
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null or not inv.has_method("tolak_item") or not inv.has_method("bilangan_item"):
		return false
	if int(inv.call("bilangan_item", id_item)) <= 0:
		return false
	if not bool(inv.call("tolak_item", id_item, 1)):
		return false
	_kenakan_pemulihan_item(id_item)
	if has_node("/root/SkillManager"):
		SkillManager.tambah_aksi("survive", 1)
	return true

## SP: guna satu item makanan/minuman terus dari bekas storan (beg/kapal).
## Sumber tolak berbeza; kesan pemulihan dan timer spoil sama dengan guna_item().
func guna_item_dari_bekas(bekas: Node, id_item: String) -> bool:
	if rangkaian:
		return false
	if not boleh_dimakan(id_item):
		return false
	if hanya_dari_inventori_pemain(id_item):
		return false
	if bekas == null or not is_instance_valid(bekas):
		return false
	if not bekas.has_method("tolak_simpanan") or not bekas.has_method("bilangan_simpanan"):
		return false
	if int(bekas.call("bilangan_simpanan", id_item)) <= 0:
		return false
	if int(bekas.call("tolak_simpanan", id_item, 1)) <= 0:
		return false
	_kenakan_pemulihan_item(id_item)
	return true

func _kenakan_pemulihan_item(id_item: String) -> void:
	var baharu: Dictionary = tambah_pemulihan_status(_pulih_hunger, _pulih_thirsty, id_item)
	_pulih_hunger = float(baharu["pulih_hunger"])
	_pulih_thirsty = float(baharu["pulih_thirsty"])
	var tambah_hp: int = hp_pulih_item(id_item)
	if tambah_hp > 0:
		var hc := get_parent().get_node_or_null("HealthComponent") if get_parent() != null else null
		if hc != null and not bool(hc.get("is_dead")):
			var hp_lama: int = int(hc.get("hp"))
			var hp_baru: int = hp_selepas_makan(hp_lama, int(hc.get("max_hp")), id_item)
			if hp_baru != hp_lama:
				hc.set("hp", hp_baru)

## Terima nilai rasmi hunger/thirsty (dan pilihan pemulihan) dari server (MP).
func pakai_nilai_server(h: float, t: float,
		pulih_hunger_semasa: float = -1.0, pulih_thirsty_semasa: float = -1.0,
		oxygen_semasa: float = -1.0, baki_oxygen_semasa: float = -1.0) -> void:
	hunger = clampf(h, 0.0, max_hunger)
	thirsty = clampf(t, 0.0, max_thirsty)
	if pulih_hunger_semasa >= 0.0:
		_pulih_hunger = pulih_hunger_semasa
	if pulih_thirsty_semasa >= 0.0:
		_pulih_thirsty = pulih_thirsty_semasa
	if oxygen_semasa >= 0.0:
		oxygen = clampf(oxygen_semasa, 0.0, max_oxygen)
	if baki_oxygen_semasa >= 0.0:
		_baki_oxygen = maxf(baki_oxygen_semasa, 0.0)

func pakai_data_save(data: Dictionary) -> void:
	if data.has("hunger"):
		hunger = clampf(float(data["hunger"]), 0.0, max_hunger)
	if data.has("thirsty"):
		thirsty = clampf(float(data["thirsty"]), 0.0, max_thirsty)
	if data.has("oxygen"):
		oxygen = clampf(float(data["oxygen"]), 0.0, max_oxygen)
	if data.has("baki_oxygen"):
		_baki_oxygen = maxf(float(data["baki_oxygen"]), 0.0)
	_pulih_hunger = maxf(float(data.get("pulih_hunger", 0.0)), 0.0)
	_pulih_thirsty = maxf(float(data.get("pulih_thirsty", 0.0)), 0.0)
	_progres_hp = clampf(float(data.get("progres_hp", 0.0)), 0.0, HUNGER_PER_HP)
	_masa_amaran_nafas = -1.0

func data_simpan() -> Dictionary:
	return {
		"hunger": hunger, "thirsty": thirsty,
		"oxygen": oxygen, "baki_oxygen": _baki_oxygen,
		"pulih_hunger": _pulih_hunger, "pulih_thirsty": _pulih_thirsty,
		"progres_hp": _progres_hp,
	}

## Baris stat Item Info kongsi (SP & MP): [{kunci, teks}]. Food/Thirsty hanya
## bila nilai > 0; Weight = berat satu unit x jumlah stack penuh.
static func baris_maklumat_item(data: Dictionary) -> Array:
	var id_item := str(data.get("id", ""))
	var qty: int = maxi(int(data.get("kuantiti", 0)), 0)
	var kesan: Dictionary = kesan_makanan(id_item)
	var baris: Array = []
	var food: float = float(kesan.get("hunger", 0.0))
	var hp: float = float(kesan.get("hp", 0.0))
	var thirsty: float = float(kesan.get("thirsty", 0.0))
	if food > 0.0:
		baris.append({"kunci": "food", "teks": "Food +%d" % roundi(food)})
	if hp > 0.0:
		baris.append({"kunci": "hp", "teks": "HP +%d" % roundi(hp)})
	if thirsty > 0.0:
		baris.append({"kunci": "thirsty", "teks": "Thirsty +%d" % roundi(thirsty)})
	var berat: float = berat_item(id_item) * float(qty)
	var teks_berat: String
	if is_equal_approx(berat, roundf(berat)):
		teks_berat = str(int(roundf(berat)))
	else:
		teks_berat = ("%.2f" % berat).rstrip("0").rstrip(".")
	baris.append({"kunci": "weight", "teks": "Weight %s" % teks_berat})
	return baris

## Teks Item Info satu baris kongsi (SP & MP) tanpa kod warna. Bahagian yang
## tiada nilai tidak ditambah supaya tiada ruang kosong. Contoh:
## "Food +70   Thirsty +15   Weight 1".
static func teks_maklumat_item(data: Dictionary) -> String:
	var bahagian: Array = []
	for b in baris_maklumat_item(data):
		var teks := str(b.get("teks", ""))
		if teks != "":
			bahagian.append(teks)
	return "   ".join(bahagian)

## Teks Item Info satu baris untuk RichTextLabel: warna Food oren, Thirsty biru
## dan Weight putih melalui kod warna BBCode. Bahagian tiada nilai tidak
## ditambah supaya tiada ruang kosong.
static func teks_maklumat_item_bbcode(data: Dictionary) -> String:
	var bahagian: Array = []
	for b in baris_maklumat_item(data):
		var teks := str(b.get("teks", ""))
		if teks == "":
			continue
		var warna: Color = WARNA_MAKLUMAT_WEIGHT
		match str(b.get("kunci", "")):
			"food":
				warna = WARNA_MAKLUMAT_FOOD
			"hp":
				warna = WARNA_MAKLUMAT_HP
			"thirsty":
				warna = WARNA_MAKLUMAT_THIRSTY
		bahagian.append("[color=#%s]%s[/color]" % [warna.to_html(false), teks])
	return "   ".join(bahagian)

## Laluan scene item untuk membaca teks penerangan (medan description) bila
## data inventori tiada scene_path. Hanya item yang berkaitan info Player.
const SCENE_PENERANGAN_ITEM: Dictionary = {
	"item_0014": "res://scene/Item/0014MagneticShield/MagneticShield.tscn",
	"item_0043": "res://scene/Item/0043Pistol/0043Pistol.tscn",
	"item_0044": "res://scene/Item/0044Pickaxe/0044Pickaxe.tscn",
	"item_0045": "res://scene/Item/0045Drill/0045Drill.tscn",
	"item_0047": "res://scene/Item/0047Flashlight/0047Flashlight.tscn",
	"drone_ringan": "res://scene/WeaponAttachment/Drone/item/DroneRinganItem.tscn",
	"drone_sederhana": "res://scene/WeaponAttachment/Drone/item/DroneSederhanaItem.tscn",
	"drone_berat": "res://scene/WeaponAttachment/Drone/item/DroneBeratItem.tscn",
}
static var _cache_penerangan_item: Dictionary = {}

## Teks penerangan item dari data item (medan description pada scene item).
## Pulang "" jika item tiada penerangan. Hanya membaca data, tidak mengubah item.
static func penerangan_item(data: Dictionary) -> String:
	if data.is_empty():
		return ""
	var terus := str(data.get("description", "")).strip_edges()
	if terus != "":
		return terus
	var id_item := str(data.get("id", ""))
	if id_item == "":
		return ""
	var laluan := str(data.get("scene_path", ""))
	if laluan == "" or not ResourceLoader.exists(laluan):
		laluan = str(SCENE_PENERANGAN_ITEM.get(id_item, ""))
	if laluan == "" or not ResourceLoader.exists(laluan):
		return ""
	if _cache_penerangan_item.has(laluan):
		return str(_cache_penerangan_item[laluan])
	var teks := ""
	var sumber = load(laluan)
	if sumber is PackedScene:
		var nod = (sumber as PackedScene).instantiate()
		if nod != null:
			var mentah = nod.get("description")
			if mentah != null:
				teks = str(mentah).strip_edges()
			nod.free()
	_cache_penerangan_item[laluan] = teks
	return teks
