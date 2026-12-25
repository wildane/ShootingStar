extends RefCounted

## Logik kongsi SP & MP untuk Sort inventori dan paparan Weight.
## Sort: ikut jenis item dahulu (kategori item), kemudian nama A-Z.
## Stack id yang sama digabung menjadi satu stack tanpa reset timer.

const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")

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
	"item_0037": "Equipment",
	"item_0038": "Equipment",
	"item_0039": "Equipment",
	"item_0040": "Equipment",
	"item_0041": "Equipment",
	"item_0042": "Equipment",
	"item_0043": "Weapon",
	"item_0044": "Tool",
	"item_0045": "Tool",
	"drone_ringan": "Drone",
	"drone_sederhana": "Drone",
	"drone_berat": "Drone",
}

static func kategori_item(id_item: String) -> String:
	return str(KATEGORI_ITEM.get(id_item, "Common"))

## Equipment, Aurora, dron, weapon dan tool tidak boleh stack: satu item satu slot.
static func boleh_stack(id_item: String) -> bool:
	var kategori := kategori_item(id_item)
	return not (kategori == "Equipment" or kategori == "Weapon" or kategori == "Drone" or kategori == "Tool")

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
