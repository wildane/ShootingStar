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
## Pemulihan makanan/minuman beransur: 3 mata bar sesaat. Satu ikan masak
## (+50 hunger) pulih ~17 saat; satu botol air (+45 thirsty) pulih ~15 saat.
const KADAR_PULIH_HUNGER: float = 3.0
const KADAR_PULIH_THIRSTY: float = 3.0
## Auto makan/minum bila bar jatuh ke ambang ini atau bawah.
const AMBANG_AUTO: float = 30.0
## Item yang boleh dimakan/diminum melalui butang Use. Id sama untuk SP & MP.
## "timer" = makanan rosak selepas "masa" saat (Bottle of Water tiada).
const ITEM_MAKANAN: Dictionary = {
	"item_0005": {"nama": "Space Fish Fillet", "hunger": 25.0, "thirsty": 0.0, "timer": true, "masa": 300.0},
	"item_0034": {"nama": "Cooked Fish", "hunger": 50.0, "thirsty": 0.0, "timer": true, "masa": 600.0},
	"item_0010": {"nama": "Bottle of Water", "hunger": 0.0, "thirsty": 45.0, "timer": false},
	"item_0035": {"nama": "Fish Soup", "hunger": 70.0, "thirsty": 15.0, "timer": true, "masa": 600.0},
}
## Makanan bertimer lalai rosak selepas 10 minit dan bertukar jadi Spoiled Food.
const MASA_TAMAT_MAKANAN: float = 600.0
## Kunci penanda timer makanan sedang berhenti (Storage, kapal, output Kitchen).
## Nilainya cap masa (Unix saat) ketika timer dibekukan; cap masa dalam
## `masa_tamat` kekal dalam bingkai beku itu dan dicairkan bila dikeluarkan.
const KUNCI_JEDA_TAMAT: String = "timer_pause_mula"
## HP daripada makanan: +1 HP setiap 10 saat ketika satu hidangan,
## maksimum +3 HP bagi satu hidangan.
const SELANG_HP_MAKAN: float = 10.0
const HAD_HP_MAKAN: int = 3
## --- Berat dan kelajuan berkesan (kongsi SP & server MP) ---
## Had berat pemain dan kapal. Had kapal merangkumi inventori kapal + inventori
## pemain pemilik kapal.
const HAD_BERAT_PEMAIN: float = 100.0
const HAD_BERAT_KAPAL: float = 500.0
## 90%..100% had = kelajuan separuh; >100% had = tidak boleh bergerak.
const AMBANG_BERAT_PERLAHAN: float = 0.9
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
	"drone_ringan": 5.0, # Light Drone - mesin siap
	"drone_sederhana": 5.0, # Medium Drone - mesin siap
	"drone_berat": 5.0, # Heavy Drone - mesin siap
}
const ID_MAKANAN_BASI: String = "item_0036"
const NAMA_MAKANAN_BASI: String = "Spoiled Food"
const IKON_MAKANAN_BASI: String = "res://scene/Item/0036SpoiledFood/Image_spoiled_food.png"
const SCENE_MAKANAN_BASI: String = "res://scene/Item/0036SpoiledFood/0036SpoiledFood.tscn"

@export var max_hunger: float = 100.0
@export var max_thirsty: float = 100.0
var hunger: float = 100.0
var thirsty: float = 100.0
## Multiplayer: nilai rasmi dari server; komponen klien tidak menolak/mencederakan.
var rangkaian: bool = false
var _baki_lapar: float = 0.0
var _baki_dahaga: float = 0.0
## Baki pemulihan beransur yang belum diserap ke bar (SP) / dihantar server (MP).
var _pulih_hunger: float = 0.0
var _pulih_thirsty: float = 0.0
## Janji makan pemain (SP): masa berlalu sejak hidangan bermula dan bilangan
## HP yang sudah diberi bagi hidangan itu (maksimum HAD_HP_MAKAN).
var _masa_hp_makan: float = 0.0
var _hp_dari_makan: int = 0
var _makan_hp_aktif: bool = false

## Kesan item makanan/minuman ikut id item. Kosong = bukan makanan/minuman.
static func kesan_makanan(id_item: String) -> Dictionary:
	return ITEM_MAKANAN.get(id_item, {})

static func boleh_dimakan(id_item: String) -> bool:
	return ITEM_MAKANAN.has(id_item)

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
static func berat_item(id_item: String) -> float:
	return float(BERAT_ITEM.get(id_item, BERAT_LALAI))

## Jumlah berat bagi senarai inventori/simpanan format {id, kuantiti}.
static func berat_senarai(senarai: Array) -> float:
	var jumlah := 0.0
	for e in senarai:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var banyak := int(e.get("kuantiti", 0))
		if banyak <= 0:
			continue
		jumlah += berat_item(str(e.get("id", ""))) * float(banyak)
	return jumlah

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

## Berat kapal = inventori kapal + inventori pemain pemilik.
static func berat_kapal(senarai_kapal: Array, senarai_pemain: Array) -> float:
	return berat_senarai(senarai_kapal) + berat_senarai(senarai_pemain)

static func faktor_kelajuan_kapal(senarai_kapal: Array, senarai_pemain: Array) -> float:
	return faktor_kelajuan(berat_kapal(senarai_kapal, senarai_pemain), HAD_BERAT_KAPAL)

## --- Timer makanan (kongsi SP & server MP) ---
## Setiap unit makanan bertimer simpan cap masa tamat (Unix saat) dalam
## `masa_tamat` (Array, disusun menaik). Unit baharu diberi cap bergilir
## (t+D, t+2D, ...) supaya satu stack tidak rosak serentak. Pindah item bawa
## cap sedia ada; cantum stack tidak reset atau memendekkan masa yang tinggal.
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

## Lengkapkan array cap masa kepada `qty` unit; unit yang tiada cap diberi
## cap bergilir bermula t+D. Array input diubah dan disusun.
static func _lengkap_tamat(id_item: String, arr: Array, qty: int, t: float) -> void:
	var tempoh: float = masa_tamat_makanan(id_item)
	var ditambah: int = 0
	while arr.size() < qty:
		ditambah += 1
		arr.append(t + tempoh * float(ditambah))
	arr.sort()
	while arr.size() > qty:
		arr.pop_back()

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
## akan dipindah/dibuang, tanpa ubah entri. Jika sumber berhenti, cap dicairkan
## mengikut baki masa. Kosong untuk item bukan makanan bertimer.
static func salin_tamat(data: Dictionary, jumlah: int) -> Array:
	if not adalah_makanan_bertimer(str(data.get("id", ""))) or jumlah <= 0:
		return []
	var id_item := str(data.get("id", ""))
	var qty := maxi(int(data.get("kuantiti", 0)), 0)
	var arr: Array = _array_tamat(data.get("masa_tamat", []))
	var t: float = _sekarang()
	var rujuk: float = _masa_rujukan_tamat(data, t)
	_lengkap_tamat(id_item, arr, qty, rujuk)
	var keluar: Array = arr.slice(0, mini(jumlah, arr.size()))
	if data.has(KUNCI_JEDA_TAMAT):
		var delta: float = maxf(t - rujuk, 0.0)
		for i in keluar.size():
			keluar[i] = float(keluar[i]) + delta
	return keluar

## Pastikan entri timer ada satu cap per unit (data lama diisi masa bergilir).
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
## mengandungi jumlah baharu. `sumber_masa` = cap aktif unit yang dipindah
## (jika ada); jika tiada, unit baharu diberi cap bergilir t+D, t+2D, ...
## `berhenti=true` menandakan destinasi ialah bekas berhenti (Storage/kapal/
## output Kitchen). Bila entri destinasi sudah berhenti, cap sumber ditukar ke
## bingkai beku sedia ada supaya baki masanya kekal.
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
	var ditambah_lama: int = 0
	while arr.size() < lama:
		ditambah_lama += 1
		arr.append(rujuk + tempoh * float(ditambah_lama))
	arr.sort()
	while arr.size() > lama:
		arr.pop_back()
	var sumber: Array = _array_tamat(sumber_masa)
	var anjak: float = maxf(t - rujuk, 0.0)
	for i in jumlah:
		var cap: float
		if i < sumber.size():
			cap = float(sumber[i])
		else:
			cap = t + tempoh * float(i + 1)
		if sudah_berhenti:
			cap -= anjak
		arr.append(cap)
	arr.sort()
	data["masa_tamat"] = arr
	if berhenti and not sudah_berhenti:
		data[KUNCI_JEDA_TAMAT] = t

## Buang cap masa paling awal untuk `jumlah` unit yang dikeluarkan.
## `data["kuantiti"]` mesti sudah ditolak. Pulang cap AKTIF yang dikeluarkan.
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
			keluar.append(float(arr.pop_front()))
	while arr.size() > baki:
		arr.pop_back()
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
## senarai server). Buang unit tamat dan pulangkan jumlah yang jadi Spoiled
## Food; pemanggil menambah item Spoiled Food ke inventori pemain.
## Setiap unit dinilai sendiri; entri yang berhenti (bekas) dilangkau.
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
		var rosak: int = 0
		while not arr.is_empty() and float(arr[0]) <= t:
			arr.pop_front()
			rosak += 1
		if rosak > 0:
			qty -= rosak
			jumlah_basi += rosak
			if qty <= 0:
				senarai.remove_at(i)
				continue
			e["kuantiti"] = qty
			while arr.size() > qty:
				arr.pop_back()
		if qty <= 0:
			senarai.remove_at(i)
			continue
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
		pulih_thirsty_semasa: float, id_item: String) -> Dictionary:
	var kesan: Dictionary = kesan_makanan(id_item)
	return {
		"pulih_hunger": maxf(0.0, pulih_hunger_semasa) + maxf(float(kesan.get("hunger", 0.0)), 0.0),
		"pulih_thirsty": maxf(0.0, pulih_thirsty_semasa) + maxf(float(kesan.get("thirsty", 0.0)), 0.0),
		"mula_hp_makan": float(kesan.get("hunger", 0.0)) > 0.0,
	}

## Langkah HP daripada hidangan (kongsi SP & server MP): +1 HP setiap
## SELANG_HP_MAKAN saat sejak hidangan bermula, maksimum HAD_HP_MAKAN bagi
## satu hidangan. Pemanggil mengehadkan HP kepada max_hp.
static func langkah_hp_makan(masa_berlalu: float, hp_dari_makan: int,
		aktif: bool, delta: float) -> Dictionary:
	var m: float = maxf(masa_berlalu, 0.0)
	var hd: int = clampi(hp_dari_makan, 0, HAD_HP_MAKAN)
	var a: bool = aktif and hd < HAD_HP_MAKAN
	var pulih: int = 0
	var dt: float = maxf(delta, 0.0)
	if a and dt > 0.0:
		var sebelum: int = mini(int(floor(m / SELANG_HP_MAKAN)), HAD_HP_MAKAN)
		m += dt
		var selepas: int = mini(int(floor(m / SELANG_HP_MAKAN)), HAD_HP_MAKAN)
		pulih = maxi(selepas - sebelum, 0)
		hd = clampi(hd + pulih, 0, HAD_HP_MAKAN)
		if hd >= HAD_HP_MAKAN:
			a = false
	return {"masa": m, "hp_dari_makan": hd, "aktif": a, "pulih_hp": pulih}

## Langkah status yang sama untuk SP dan server MP.
## Pulang {hunger, thirsty, baki_lapar, baki_dahaga, kerosakan} dengan
## "kerosakan" = bilangan HP yang perlu ditolak melalui sistem HP sedia ada.
static func langkah(hunger_semasa: float, thirsty_semasa: float,
		baki_lapar: float, baki_dahaga: float, delta: float,
		pulih_hunger_semasa: float = 0.0, pulih_thirsty_semasa: float = 0.0) -> Dictionary:
	var h: float = clampf(hunger_semasa, 0.0, MAKS)
	var t: float = clampf(thirsty_semasa, 0.0, MAKS)
	var bl: float = maxf(baki_lapar, 0.0)
	var bd: float = maxf(baki_dahaga, 0.0)
	var ph: float = maxf(pulih_hunger_semasa, 0.0)
	var pt: float = maxf(pulih_thirsty_semasa, 0.0)
	var dt: float = maxf(delta, 0.0)
	if dt > 0.0:
		h = maxf(0.0, h - KADAR_HUNGER * dt)
		t = maxf(0.0, t - KADAR_THIRSTY * dt)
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

func _process(delta: float) -> void:
	if rangkaian:
		return
	_langkah_tempatan(delta)

## Satu langkah SP. Pulang bilangan HP yang ditolak (untuk ujian).
func _langkah_tempatan(delta: float) -> int:
	var hc: Node = get_parent().get_node_or_null("HealthComponent") if get_parent() != null else null
	if hc != null and (bool(hc.get("is_dead")) or int(hc.get("hp")) <= 0):
		return 0
	var hasil: Dictionary = langkah(hunger, thirsty, _baki_lapar, _baki_dahaga, delta,
		_pulih_hunger, _pulih_thirsty)
	hunger = clampf(float(hasil["hunger"]), 0.0, max_hunger)
	thirsty = clampf(float(hasil["thirsty"]), 0.0, max_thirsty)
	_baki_lapar = float(hasil["baki_lapar"])
	_baki_dahaga = float(hasil["baki_dahaga"])
	_pulih_hunger = float(hasil.get("pulih_hunger", _pulih_hunger))
	_pulih_thirsty = float(hasil.get("pulih_thirsty", _pulih_thirsty))
	# HP daripada hidangan: +1 setiap 10 saat ketika makan, maks +3/hidangan.
	var hp_makan: Dictionary = langkah_hp_makan(_masa_hp_makan, _hp_dari_makan,
		_makan_hp_aktif, delta)
	_masa_hp_makan = float(hp_makan["masa"])
	_hp_dari_makan = int(hp_makan["hp_dari_makan"])
	_makan_hp_aktif = bool(hp_makan["aktif"])
	var pulih_hp: int = int(hp_makan["pulih_hp"])
	if pulih_hp > 0 and hc != null and not bool(hc.get("is_dead")):
		var hp_baharu: int = mini(int(hc.get("hp")) + pulih_hp, int(hc.get("max_hp")))
		if hp_baharu != int(hc.get("hp")):
			hc.set("hp", hp_baharu)
	_auto_makan_minum()
	var rosak: int = int(hasil["kerosakan"])
	var tik_lapar: int = int(hasil.get("tik_lapar", 0))
	var tik_dahaga: int = int(hasil.get("tik_dahaga", 0))
	if rosak > 0 and hc != null:
		for _i in rosak:
			if bool(hc.get("is_dead")) or int(hc.get("hp")) <= 0:
				break
			hc.call("take_damage", 1.0)
	# Popup visual setiap tick timer; HP tidak ditolak bila flag false.
	for _i in tik_lapar:
		_papar_popup_status("HP -1 due to hunger")
	for _i in tik_dahaga:
		_papar_popup_status("HP -1 due to thirsty")
	return rosak

func _papar_popup_status(teks: String) -> void:
	if not is_inside_tree():
		return
	var ibu := get_parent()
	if ibu == null or not is_instance_valid(ibu) or not (ibu is Node2D):
		return
	DropComponent.tunjuk_popup_terapung(null, teks, (ibu as Node2D).global_position, self)

## Respawn: penuhkan semula Hunger dan Thirsty (100/100) serta kosongkan timer.
func reset_penuh() -> void:
	hunger = max_hunger
	thirsty = max_thirsty
	_baki_lapar = 0.0
	_baki_dahaga = 0.0
	_pulih_hunger = 0.0
	_pulih_thirsty = 0.0
	_masa_hp_makan = 0.0
	_hp_dari_makan = 0
	_makan_hp_aktif = false

## Tambah pemulihan beransur ke dalam giliran (dipakai SP dan ujian).
func tambah_pemulihan(hunger_tambah: float, thirsty_tambah: float) -> void:
	_pulih_hunger = maxf(0.0, _pulih_hunger) + maxf(hunger_tambah, 0.0)
	_pulih_thirsty = maxf(0.0, _pulih_thirsty) + maxf(thirsty_tambah, 0.0)
	if hunger_tambah > 0.0:
		_masa_hp_makan = 0.0
		_hp_dari_makan = 0
		_makan_hp_aktif = true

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
	var kesan: Dictionary = kesan_makanan(id_item)
	if kesan.is_empty():
		return false
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null or not inv.has_method("tolak_item") or not inv.has_method("bilangan_item"):
		return false
	if int(inv.call("bilangan_item", id_item)) <= 0:
		return false
	if not bool(inv.call("tolak_item", id_item, 1)):
		return false
	var baharu: Dictionary = tambah_pemulihan_status(_pulih_hunger, _pulih_thirsty, id_item)
	_pulih_hunger = float(baharu["pulih_hunger"])
	_pulih_thirsty = float(baharu["pulih_thirsty"])
	if bool(baharu.get("mula_hp_makan", false)):
		_masa_hp_makan = 0.0
		_hp_dari_makan = 0
		_makan_hp_aktif = true
	return true

## Terima nilai rasmi hunger/thirsty (dan pilihan pemulihan) dari server (MP).
func pakai_nilai_server(h: float, t: float,
		pulih_hunger_semasa: float = -1.0, pulih_thirsty_semasa: float = -1.0) -> void:
	hunger = clampf(h, 0.0, max_hunger)
	thirsty = clampf(t, 0.0, max_thirsty)
	if pulih_hunger_semasa >= 0.0:
		_pulih_hunger = pulih_hunger_semasa
	if pulih_thirsty_semasa >= 0.0:
		_pulih_thirsty = pulih_thirsty_semasa

func pakai_data_save(data: Dictionary) -> void:
	if data.has("hunger"):
		hunger = clampf(float(data["hunger"]), 0.0, max_hunger)
	if data.has("thirsty"):
		thirsty = clampf(float(data["thirsty"]), 0.0, max_thirsty)
	_pulih_hunger = maxf(float(data.get("pulih_hunger", 0.0)), 0.0)
	_pulih_thirsty = maxf(float(data.get("pulih_thirsty", 0.0)), 0.0)
	_masa_hp_makan = maxf(float(data.get("masa_hp_makan", 0.0)), 0.0)
	_hp_dari_makan = clampi(int(data.get("hp_dari_makan", 0)), 0, HAD_HP_MAKAN)
	_makan_hp_aktif = bool(data.get("makan_hp_aktif", false)) and _hp_dari_makan < HAD_HP_MAKAN

func data_simpan() -> Dictionary:
	return {
		"hunger": hunger, "thirsty": thirsty,
		"pulih_hunger": _pulih_hunger, "pulih_thirsty": _pulih_thirsty,
		"masa_hp_makan": _masa_hp_makan, "hp_dari_makan": _hp_dari_makan,
		"makan_hp_aktif": _makan_hp_aktif,
	}

## Teks Item Info kongsi (SP & MP): baris Food/Thirsty hanya bila nilai > 0,
## dan Weight = berat satu unit x jumlah stack. Contoh: "Food +50\nWeight 5".
static func teks_maklumat_item(data: Dictionary) -> String:
	var id_item := str(data.get("id", ""))
	var qty: int = maxi(int(data.get("kuantiti", 0)), 0)
	var kesan: Dictionary = kesan_makanan(id_item)
	var baris: Array = []
	var food: float = float(kesan.get("hunger", 0.0))
	var thirsty: float = float(kesan.get("thirsty", 0.0))
	if food > 0.0:
		baris.append("Food +%d" % roundi(food))
	if thirsty > 0.0:
		baris.append("Thirsty +%d" % roundi(thirsty))
	var berat: float = berat_item(id_item) * float(qty)
	var teks_berat: String
	if is_equal_approx(berat, roundf(berat)):
		teks_berat = str(int(roundf(berat)))
	else:
		teks_berat = ("%.2f" % berat).rstrip("0").rstrip(".")
	baris.append("Weight %s" % teks_berat)
	return "\n".join(baris)
