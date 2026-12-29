extends RefCounted

## Logik kongsi SP & MP untuk Sort inventori dan paparan Weight.
## Sort: ikut jenis item dahulu (kategori item), kemudian nama A-Z.
## Stack id yang sama digabung menjadi satu stack tanpa reset timer.

const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")
const DurabilityRef := preload("res://scene/Item/Durability.gd")

## Kategori item diambil daripada skrip/scene item sedia ada.
const KATEGORI_ITEM: Dictionary = {
	"item_0001": "Common",
	"item_0002": "Common",
	"item_0003": "Uncommon",
	"item_0004": "Rare",
	"item_0005": "Common",
	"item_0006": "Common",
	"item_0007": "Uncommon",
	"item_0008": "Common",
	"item_0009": "Refined",
	"item_0010": "Refined",
	"item_0011": "Refined",
	"item_0012": "Refined",
	"item_0013": "Refined",
	"item_0014": "Refined",
	"item_0015": "Common",
	"item_0016": "Common",
	"item_0017": "Uncommon",
	"item_0018": "Rare",
	"item_0019": "Bee Part",
	"item_0020": "Bee Part",
	"item_0021": "Bee Part",
	"item_0022": "Bee Part",
	"item_0023": "Bee Part",
	"item_0024": "Bee Part",
	"item_0025": "Bee Part",
	"item_0026": "Bee Part",
	"item_0027": "Bee Part",
	"item_0028": "Bee Part",
	"item_0029": "Bee Part",
	"item_0030": "Bee Part",
	"item_0031": "Common",
	"item_0032": "Uncommon",
	"item_0033": "Uncommon",
	"item_0034": "Common",
	"item_0035": "Common",
	"item_0036": "Common",
	"item_0038": "Equipment",
	"item_0039": "Equipment",
	"item_0040": "Equipment",
	"item_0041": "Equipment",
	"item_0042": "Equipment",
	"item_0043": "Weapon",
	"item_0044": "Tool",
	"item_0045": "Tool",
	"item_0046": "Refined",
	"item_0047": "Tool",
	"item_0048": "Refined",
	"item_0049": "Refined",
	"item_0050": "Refined",
	"item_0051": "Refined",
	"drone_ringan": "Drone",
	"drone_sederhana": "Drone",
	"drone_berat": "Drone",
}

static func kategori_item(id_item: String) -> String:
	return str(KATEGORI_ITEM.get(id_item, "Common"))

## Equipment, Aurora, dron, weapon dan tool tidak boleh stack: satu item satu slot.
static func boleh_stack(id_item: String) -> bool:
	if DurabilityRef.ada(id_item):
		return false
	var kategori := kategori_item(id_item)
	return not (kategori == "Equipment" or kategori == "Weapon" or kategori == "Drone" or kategori == "Tool")

static func separuh_besar(jumlah: int) -> int:
	return maxi(jumlah - floori(float(jumlah) / 2.0), 0)

static func separuh_kecil(jumlah: int) -> int:
	return maxi(floori(float(jumlah) / 2.0), 0)

## Boleh split separuh hanya untuk item stack yang ada sekurang-kurangnya 2 unit.
static func boleh_belah(data: Dictionary) -> bool:
	var id_item := str(data.get("id", ""))
	var banyak := int(data.get("kuantiti", 0))
	return not id_item.is_empty() and id_item != "<null>" and banyak >= 2 and boleh_stack(id_item)

## Benar bila dua entri boleh digabung: id sama, item boleh stack dan kuantiti sah.
static func boleh_gabung_entri(sumber: Dictionary, sasaran: Dictionary) -> bool:
	if sumber.is_empty() or sasaran.is_empty() or is_same(sumber, sasaran):
		return false
	var id_item := str(sumber.get("id", ""))
	if id_item.is_empty() or id_item == "<null>" or str(sasaran.get("id", "")) != id_item:
		return false
	if not boleh_stack(id_item):
		return false
	return int(sumber.get("kuantiti", 0)) > 0 and int(sasaran.get("kuantiti", 0)) >= 0

## Gabung sehingga `diminta` unit daripada `sumber` ke `sasaran` yang id sama.
## Timer makanan aktif/beku dikekalkan ikut logik gabung sedia ada. Mutasi
## kedua-dua entri; pulangkan bilangan unit yang dipindah (0 jika tiada).
static func gabung_ke_entri(sumber: Dictionary, sasaran: Dictionary, diminta: int,
		sasaran_berhenti: bool = false) -> int:
	if diminta <= 0 or not boleh_gabung_entri(sumber, sasaran):
		return 0
	var pindah := mini(int(sumber.get("kuantiti", 0)), diminta)
	if pindah <= 0:
		return 0
	var id_item := str(sumber.get("id", ""))
	var masa_aktif: Array = []
	if StatusPemainRef.adalah_makanan_bertimer(id_item):
		masa_aktif = StatusPemainRef.salin_tamat(sumber, pindah)
	sumber["kuantiti"] = int(sumber.get("kuantiti", 0)) - pindah
	StatusPemainRef.potong_tamat(sumber, pindah)
	sasaran["kuantiti"] = int(sasaran.get("kuantiti", 0)) + pindah
	if str(sasaran.get("nama", "")).is_empty() and not str(sumber.get("nama", "")).is_empty():
		sasaran["nama"] = str(sumber.get("nama", "Item"))
	if str(sasaran.get("ikon_path", "")).is_empty() and not str(sumber.get("ikon_path", "")).is_empty():
		sasaran["ikon_path"] = str(sumber.get("ikon_path", ""))
	if str(sasaran.get("scene_path", "")).is_empty() and not str(sumber.get("scene_path", "")).is_empty():
		sasaran["scene_path"] = str(sumber.get("scene_path", ""))
	if not sasaran.has("ikon") and sumber.has("ikon"):
		sasaran["ikon"] = sumber.get("ikon")
	if StatusPemainRef.adalah_makanan_bertimer(id_item):
		StatusPemainRef.tambah_tamat(sasaran, pindah, masa_aktif, -1.0, sasaran_berhenti)
	return pindah

## Split separuh entri pada `indeks`. Separuh besar kekal di entri asal,
## separuh kecil ditambah sebagai entri baharu di hujung senarai (slot kosong).
## Timer makanan aktif/beku dipecah tanpa reset masa. Pulang {} bila tidak sah.
static func belah_entri(senarai: Array, indeks: int) -> Dictionary:
	if senarai == null or indeks < 0 or indeks >= senarai.size():
		return {}
	if typeof(senarai[indeks]) != TYPE_DICTIONARY:
		return {}
	var data: Dictionary = senarai[indeks]
	if not boleh_belah(data):
		return {}
	var jumlah := int(data.get("kuantiti", 0))
	var kecil := separuh_kecil(jumlah)
	var besar := jumlah - kecil
	if kecil <= 0 or besar <= 0:
		return {}
	var id_item := str(data.get("id", ""))
	var baru: Dictionary = data.duplicate(true)
	if StatusPemainRef.adalah_makanan_bertimer(id_item):
		if StatusPemainRef.adalah_berhenti_tamat(data):
			StatusPemainRef.siapkan_tamat(data)
			var arr: Array = (data.get("masa_tamat", []) as Array).duplicate()
			arr.sort()
			var ambil: int = mini(kecil, arr.size())
			var ts_baru: Array = arr.slice(arr.size() - ambil, arr.size())
			var sisa: Array = arr.slice(0, arr.size() - ambil)
			data["kuantiti"] = besar
			data["masa_tamat"] = sisa
			baru["kuantiti"] = kecil
			baru["masa_tamat"] = ts_baru
		else:
			var ts_aktif: Array = StatusPemainRef.salin_tamat(data, kecil)
			data["kuantiti"] = besar
			StatusPemainRef.potong_tamat(data, kecil)
			baru["kuantiti"] = kecil
			baru.erase("masa_tamat")
			StatusPemainRef.tambah_tamat(baru, kecil, ts_aktif)
	else:
		data["kuantiti"] = besar
		baru["kuantiti"] = kecil
	senarai.append(baru)
	return {
		"asal": data, "baharu": baru, "indeks": indeks,
		"indeks_baharu": senarai.size() - 1, "besar": besar, "kecil": kecil,
	}

## Cari indeks entri sebenar dalam `senarai`: padanan rujukan dahulu, kemudian
## id + kuantiti (untuk data salinan). Pulang -1 jika tiada.
static func cari_indeks_entri(senarai: Array, data: Dictionary) -> int:
	if data.is_empty():
		return -1
	for i in senarai.size():
		if typeof(senarai[i]) == TYPE_DICTIONARY and is_same(senarai[i], data):
			return i
	for i in senarai.size():
		if typeof(senarai[i]) != TYPE_DICTIONARY:
			continue
		var e: Dictionary = senarai[i]
		if str(e.get("id", "")) == str(data.get("id", "")) \
				and int(e.get("kuantiti", 0)) == int(data.get("kuantiti", 0)):
			return i
	return -1

## Benar bila ada lebih daripada satu stack untuk id yang sama (cth hasil Split Half).
static func ada_banyak_stack(senarai: Array, id_item: String) -> bool:
	if id_item.is_empty():
		return false
	var bil := 0
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item \
				and int(e.get("kuantiti", 0)) > 0:
			bil += 1
			if bil > 1:
				return true
	return false

## Tolak `jumlah` unit daripada entri tepat pada `indeks`. Mutasi senarai dan
## pulangkan bilangan yang ditolak.
static func tolak_entri_kuantiti(senarai: Array, indeks: int, jumlah: int) -> int:
	if jumlah <= 0 or indeks < 0 or indeks >= senarai.size():
		return 0
	if typeof(senarai[indeks]) != TYPE_DICTIONARY:
		return 0
	var e: Dictionary = senarai[indeks]
	var ada := int(e.get("kuantiti", 0))
	var ambil := mini(ada, jumlah)
	if ambil <= 0:
		return 0
	e["kuantiti"] = ada - ambil
	StatusPemainRef.potong_tamat(e, ambil)
	if int(e.get("kuantiti", 0)) <= 0:
		senarai.remove_at(indeks)
	return ambil

static func _kunci_urut(data: Dictionary) -> Array:
	var id_item := str(data.get("id", ""))
	return [
		kategori_item(id_item).to_lower(),
		str(data.get("nama", id_item)).to_lower(),
		id_item,
	]

## Susun senarai di tempatnya (mutasi array asal) dan gabungkan stack id sama.
## Timer aktif kekal aktif; timer bekas berhenti (Storage/kapal/output Kitchen)
## kekal berhenti dengan baki masa yang sama.
static func gabung_dan_urut(senarai: Array) -> void:
	var ikut: Dictionary = {}
	var hasil: Array = []
	for e in senarai:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var id_item := str(e.get("id", ""))
		var banyak := int(e.get("kuantiti", 0))
		if id_item.is_empty() or id_item == "<null>" or banyak <= 0:
			continue
		if not boleh_stack(id_item):
			for i in banyak:
				var satu: Dictionary = (e as Dictionary).duplicate(true)
				satu["kuantiti"] = 1
				hasil.append(satu)
			continue
		if not ikut.has(id_item):
			var salinan: Dictionary = (e as Dictionary).duplicate(true)
			ikut[id_item] = salinan
			hasil.append(salinan)
			continue
		var dst: Dictionary = ikut[id_item]
		dst["kuantiti"] = int(dst.get("kuantiti", 0)) + banyak
		if str(dst.get("nama", "")).is_empty() and not str(e.get("nama", "")).is_empty():
			dst["nama"] = str(e.get("nama", "Item"))
		if str(dst.get("ikon_path", "")).is_empty() and not str(e.get("ikon_path", "")).is_empty():
			dst["ikon_path"] = str(e.get("ikon_path", ""))
		if str(dst.get("scene_path", "")).is_empty() and not str(e.get("scene_path", "")).is_empty():
			dst["scene_path"] = str(e.get("scene_path", ""))
		if StatusPemainRef.adalah_makanan_bertimer(id_item):
			var aktif: Array = StatusPemainRef.salin_tamat(e, banyak)
			var berhenti: bool = StatusPemainRef.adalah_berhenti_tamat(dst) \
				or StatusPemainRef.adalah_berhenti_tamat(e)
			StatusPemainRef.tambah_tamat(dst, banyak, aktif, -1.0, berhenti)
	hasil.sort_custom(func(a, b):
		var ka: Array = _kunci_urut(a)
		var kb: Array = _kunci_urut(b)
		for i in 3:
			if ka[i] != kb[i]:
				return ka[i] < kb[i]
		return false)
	senarai.clear()
	for e in hasil:
		senarai.append(e)

## Berat inventori pemain daripada InventoryManager tempatan (SP atau cermin MP).
static func berat_pemain(akar: Node) -> float:
	if akar == null or not akar.is_inside_tree():
		return 0.0
	var inv = akar.get_node_or_null("/root/InventoryManager")
	if inv == null:
		return 0.0
	var senarai = inv.get("senarai_barang")
	if typeof(senarai) != TYPE_ARRAY:
		return 0.0
	return StatusPemainRef.berat_senarai(senarai)

## Cari kapal tempatan pemain (SP: kapal terdekat pemain; MP: kapal milik email
## pemain). Pulangkan null jika tiada.
static func cari_kapal_pemain(akar: Node) -> Node:
	if akar == null or not akar.is_inside_tree():
		return null
	var email := ""
	var mp: bool = NetworkManager.aktif and not NetworkManager.mod_server
	if mp:
		email = str(NetworkManager.email)
	var pusat := Vector2.ZERO
	var ada_pusat: bool = false
	for p in akar.get_tree().get_nodes_in_group("Player"):
		if p is Node2D and is_instance_valid(p) and not p.is_queued_for_deletion() \
				and (bool(p.get_meta("local", false)) or not NetworkManager.aktif):
			pusat = (p as Node2D).global_position
			ada_pusat = true
			break
	if not ada_pusat and akar is Node2D:
		pusat = (akar as Node2D).global_position
		ada_pusat = true
	var terbaik: Node = null
	var jarak_terbaik: float = INF
	for n in akar.get_tree().get_nodes_in_group("Spaceship"):
		if n == null or not is_instance_valid(n) or not (n is Node2D) or n.is_queued_for_deletion():
			continue
		if mp and n.has_method("pemilik_kapal") \
				and str(n.call("pemilik_kapal")) != email:
			continue
		var jarak: float = 0.0
		if ada_pusat:
			jarak = (n as Node2D).global_position.distance_to(pusat)
		if terbaik == null or jarak < jarak_terbaik:
			terbaik = n
			jarak_terbaik = jarak
	return terbaik

## Berat kapal pemain: guna kaedah berkesan kapal (SP & MP kongsi) atau kira
## daripada simpanan kapal + inventori pemain.
static func berat_kapal_pemain(akar: Node) -> float:
	var kapal := cari_kapal_pemain(akar)
	if kapal == null:
		return 0.0
	if kapal.has_method("berat_kapal_berkesan"):
		return float(kapal.call("berat_kapal_berkesan"))
	var simpanan = kapal.get("simpanan")
	var inv_list: Array = []
	var inv = akar.get_node_or_null("/root/InventoryManager") if akar.is_inside_tree() else null
	if inv != null and typeof(inv.get("senarai_barang")) == TYPE_ARRAY:
		inv_list = inv.get("senarai_barang")
	return StatusPemainRef.berat_kapal(
		simpanan if typeof(simpanan) == TYPE_ARRAY else [], inv_list)

## Nombor sahaja x/max; tiada perkataan Player/Ship (UI Item Info/panel).
static func teks_berat_pemain(berat: float) -> String:
	return "%d/%d" % [int(round(berat)), int(round(StatusPemainRef.HAD_BERAT_PEMAIN))]

static func teks_berat_kapal(berat: float) -> String:
	return "%d/%d" % [int(round(berat)), int(round(StatusPemainRef.HAD_BERAT_KAPAL))]
