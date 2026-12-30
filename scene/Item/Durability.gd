extends RefCounted

const SkillRef := preload("res://scene/Skill/Skill.gd")

## Logik kongsi SP & MP untuk durability, kos repair dan hasil scrap.
## Semua item di DURABLE tidak stack (satu unit satu slot) dan ada durability
## 0..100. Item lama tanpa medan durability dianggap 100.

const MAX: int = 100
const OVERLAY_PATH: String = "res://assets/ui/durability_broken_overlay_v3.png"
const OVERLAY_TEX: Texture2D = preload("res://assets/ui/durability_broken_overlay_v3.png")

const ID_SHIELD: String = "item_0014"
const ID_DRONE_RINGAN: String = "drone_ringan"
const ID_DRONE_SEDERHANA: String = "drone_sederhana"
const ID_DRONE_BERAT: String = "drone_berat"
const ID_PISTOL: String = "item_0043"
const ID_PICKAXE: String = "item_0044"
const ID_DRILL: String = "item_0045"
const ID_FLASHLIGHT: String = "item_0047"
const ID_BACKPACK: String = "item_0042"
const ID_HELMET: String = "item_0039"
const ID_SUIT: String = "item_0038"
## Space Suit: susut 2 durability setiap 60 s dipakai; tolak 5 setiap 1 damage.
const MASA_SUSUT_SUIT: float = 60.0
const SUSUT_SUIT_DIPAKAI: int = 2
const SUSUT_SUIT_KEROSAKAN: int = 5
## Space Helmet: susut 2 durability setiap 60 s dipakai; tolak 5 setiap 1 damage.
const MASA_SUSUT_HELMET: float = 60.0
const SUSUT_HELMET_DIPAKAI: int = 2
const SUSUT_HELMET_KEROSAKAN: int = 5
## Basic EVA Jetpack: susut 1 durability setiap 18 s terbang; tolak 5 setiap 1 damage.
## 100 durability = 1800 s = 30 minit terbang berterusan.
const MASA_SUSUT_JETPACK: float = 18.0
const SUSUT_JETPACK_DIPAKAI: int = 1
const SUSUT_JETPACK_KEROSAKAN: int = 5
## Flashlight: susut 2 durability setiap 60 s lampu menyala (maks 100 = 50 minit).
const MASA_SUSUT_FLASHLIGHT: float = 60.0
const SUSUT_FLASHLIGHT_DIPAKAI: int = 2
## Kelajuan di angkasa tanpa jetpack aktif = separuh kelajuan asal.
const FAKTOR_KELAJUAN_TANPA_JETPACK: float = 0.5

const DURABLE: Array = [
	"item_0014", "item_0038", "item_0039", "item_0040",
	"item_0041", "item_0042", "item_0043", "item_0044", "item_0045", "item_0047",
	"drone_ringan", "drone_sederhana", "drone_berat",
]

const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const PemainTempatanRef := preload("res://scene/astro/PemainTempatan.gd")
const PenandaRef := preload("res://scene/Item/PenandaDurability.gd")
const GunUpgradeRef := preload("res://scene/astro/GunUpgrade.gd")
const PerisaiMagnetikRef := preload("res://scene/astro/PerisaiMagnetik.gd")

static var _uid_kaunter: int = 0

static func ada(id_item: String) -> bool:
	return DURABLE.has(id_item)

## Id unik per salinan item durable (satu unit satu uid).
static func uid_baru() -> String:
	_uid_kaunter += 1
	return "%d_%d_%d" % [int(Time.get_unix_time_from_system() * 1000.0), Time.get_ticks_usec(), _uid_kaunter]

static func uid(data) -> String:
	if typeof(data) != TYPE_DICTIONARY:
		return ""
	var u: String = str((data as Dictionary).get("uid", ""))
	return "" if u == "<null>" else u

static func pastikan_uid(data: Dictionary) -> String:
	if data.is_empty():
		return ""
	var u: String = uid(data)
	if u == "":
		u = uid_baru()
		data["uid"] = u
	return u

## Pastikan semua item durable dalam senarai ada uid unik. Uid kosong atau
## bertindih diganti uid baharu; salinan pertama dengan uid asal dikekalkan dan
## tiada entri dibuang. Pulangkan true jika ada perubahan.
static func pastikan_uid_senarai(senarai) -> bool:
	if typeof(senarai) != TYPE_ARRAY:
		return false
	var berubah: bool = false
	var dilihat: Dictionary = {}
	for e in (senarai as Array):
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = e
		if not ada(str(d.get("id", ""))):
			continue
		var u: String = uid(d)
		if u == "" or dilihat.has(u):
			var baru: String = uid_baru()
			while dilihat.has(baru):
				baru = uid_baru()
			d["uid"] = baru
			u = baru
			berubah = true
		dilihat[u] = true
	return berubah

## Tambah satu item ke senarai barang jatuh tanpa menyentuh identiti item.
## Uid, durability dan upgrade dibawa bersama; item durable tanpa uid dapat uid.
static func tambah_item_jatuh(senarai: Array, data: Dictionary) -> bool:
	if data.is_empty():
		return false
	var id_item: String = str(data.get("id", ""))
	if id_item == "" or id_item == "<null>":
		return false
	var salinan: Dictionary = data.duplicate(true)
	salinan["id"] = id_item
	salinan["kuantiti"] = 1
	if ada(id_item):
		siapkan(salinan, data)
		pastikan_uid(salinan)
	senarai.append(salinan)
	return true

## Gabungkan item equipment yang dipakai ke senarai barang jatuh.
## Logik kongsi SP & MP. Data moden (`legasi=false`) menambah semua item
## mengikut uid walaupun id jenis sama ada dalam inventori. Untuk data lama
## (`legasi=true`) yang masih menyimpan salinan equipped dalam inventori,
## satu salinan id sama dalam inventori dianggap item yang sama supaya tidak
## berganda; ini hanya fallback data lama dan tidak menjejaskan item ber-uid.
static func gabung_item_jatuh(senarai_jatuh: Array, item_dipakai: Array,
		legasi: bool = false) -> bool:
	if typeof(senarai_jatuh) != TYPE_ARRAY or typeof(item_dipakai) != TYPE_ARRAY:
		return false
	var berubah: bool = false
	var baki: Dictionary = {}
	if legasi:
		for e in senarai_jatuh:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var id_e: String = str((e as Dictionary).get("id", ""))
			if ada(id_e):
				baki[id_e] = int(baki.get(id_e, 0)) + maxi(1, int((e as Dictionary).get("kuantiti", 1)))
	for item in item_dipakai:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var data = (item as Dictionary).get("data", item)
		if typeof(data) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = data
		var id_item: String = str(d.get("id", ""))
		if legasi and ada(id_item):
			var n: int = int(baki.get(id_item, 0))
			if n > 0:
				baki[id_item] = n - 1
				continue
		if tambah_item_jatuh(senarai_jatuh, d):
			berubah = true
	if pastikan_uid_senarai(senarai_jatuh):
		berubah = true
	return berubah

static func cari_indeks_uid(senarai, uid_item: String) -> int:
	if uid_item == "" or typeof(senarai) != TYPE_ARRAY:
		return -1
	for i in (senarai as Array).size():
		var e = senarai[i]
		if typeof(e) == TYPE_DICTIONARY and uid(e) == uid_item:
			return i
	return -1

## Cari indeks entri salinan tepat: utamakan uid, kemudian rujukan yang sama,
## kemudian padanan id+durability+kuantiti untuk data lama tanpa uid.
static func cari_indeks_identiti(senarai, data) -> int:
	if typeof(senarai) != TYPE_ARRAY or typeof(data) != TYPE_DICTIONARY:
		return -1
	var rujukan: Dictionary = data
	var ur: String = uid(rujukan)
	if ur != "":
		return cari_indeks_uid(senarai, ur)
	for i in (senarai as Array).size():
		if typeof(senarai[i]) == TYPE_DICTIONARY and is_same(senarai[i], rujukan):
			return i
	var id_r: String = str(rujukan.get("id", ""))
	var dur_r: int = nilai(rujukan)
	var kq_r: int = int(rujukan.get("kuantiti", 1))
	for i in (senarai as Array).size():
		var e = senarai[i]
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = e
		if str(d.get("id", "")) == id_r and nilai(d) == dur_r and int(d.get("kuantiti", 1)) == kq_r:
			return i
	return -1

## Had durability untuk item ini: 100 asas, Gun berupgrade sehingga 150,
## Magnetic Shield 10.
static func maks(data) -> int:
	if typeof(data) == TYPE_DICTIONARY:
		if str((data as Dictionary).get("id", "")) == ID_SHIELD:
			return PerisaiMagnetikRef.DURA_MAKS
		return GunUpgradeRef.maks_dura(data)
	return MAX

static func nilai(data) -> int:
	if typeof(data) != TYPE_DICTIONARY:
		return MAX
	var d: Dictionary = data
	if not ada(str(d.get("id", ""))):
		return MAX
	return clampi(int(d.get("durability", MAX)), 0, maks(d))

static func set_nilai(data: Dictionary, nilai_baru: int) -> void:
	if not ada(str(data.get("id", ""))):
		return
	data["durability"] = clampi(nilai_baru, 0, maks(data))

## Pastikan item durable ada medan durability (item lama = 100).
static func siapkan(data: Dictionary, sumber: Dictionary = {}) -> Dictionary:
	if not data.is_empty() and ada(str(data.get("id", ""))):
		# Salin upgrade Gun dahulu supaya had durability (100..150) dan ikon
		# lamp dikira sebelum clamp. Tanpa ini, rebuild entri memotong 110..150
		# kepada 100 dan memadam lamp/upgrade_dura.
		if GunUpgradeRef.adalah_gun(data):
			GunUpgradeRef.tampal_upgrade(data, sumber if not sumber.is_empty() else data)
		if not data.has("durability"):
			if not sumber.is_empty() and sumber.has("durability"):
				data["durability"] = int(sumber.get("durability", MAX))
			else:
				data["durability"] = maks(data)
		data["durability"] = clampi(int(data.get("durability", maks(data))), 0, maks(data))
		if uid(data) == "" and not sumber.is_empty():
			var u_src: String = uid(sumber)
			if u_src != "":
				data["uid"] = u_src
	return data

static func salin_dura(sumber: Dictionary, sasaran: Dictionary) -> Dictionary:
	var id_item: String = str(sumber.get("id", ""))
	if ada(id_item):
		GunUpgradeRef.tampal_upgrade(sasaran, sumber)
		sasaran["durability"] = nilai(sumber)
		var u: String = uid(sumber)
		if u != "" and uid(sasaran) == "":
			sasaran["uid"] = u
	return sasaran

## Pecahkan stack lama: item durable dengan kuantiti > 1 jadi satu entri setiap
## unit dengan durability sendiri. Mutasi senarai di tempatnya.
static func pecah_senarai(senarai) -> bool:
	if typeof(senarai) != TYPE_ARRAY:
		return false
	var arr: Array = senarai
	var berubah: bool = false
	var i: int = 0
	while i < arr.size():
		var e = arr[i]
		if typeof(e) != TYPE_DICTIONARY:
			i += 1
			continue
		var d: Dictionary = e
		var id_item: String = str(d.get("id", ""))
		if not ada(id_item):
			i += 1
			continue
		if not d.has("durability"):
			d["durability"] = maks(d)
			berubah = true
		var dur: int = nilai(d)
		pastikan_uid(d)
		var banyak: int = maxi(1, int(d.get("kuantiti", 1)))
		if banyak > 1:
			d["kuantiti"] = 1
			d["durability"] = dur
			for n in range(1, banyak):
				var satu: Dictionary = d.duplicate(true)
				satu["kuantiti"] = 1
				satu["durability"] = dur
				satu["uid"] = uid_baru()
				arr.insert(i + n, satu)
			berubah = true
		i += banyak
	if pastikan_uid_senarai(arr):
		berubah = true
	return berubah

## Durability Space Suit yang ditolak untuk jumlah damage diterima.
static func susut_kerosakan_suit(jumlah: float) -> int:
	if jumlah <= 0.0:
		return 0
	return maxi(1, int(round(jumlah * float(SUSUT_SUIT_KEROSAKAN))))

## Kira timer pemakaian Space Suit (2 durability setiap 60 s).
## Pulangkan {masa, susut}; timer ditetapkan semula bila item tidak dipakai.
static func langkah_masa_suit(masa: float, delta: float, dipakai: bool) -> Dictionary:
	if not dipakai:
		return {"masa": 0.0, "susut": 0}
	var m: float = maxf(masa, 0.0) + maxf(delta, 0.0)
	var susut: int = 0
	while m >= MASA_SUSUT_SUIT:
		m -= MASA_SUSUT_SUIT
		susut += SUSUT_SUIT_DIPAKAI
	return {"masa": m, "susut": susut}

## Durability Space Helmet yang ditolak untuk jumlah damage diterima.
static func susut_kerosakan_helmet(jumlah: float) -> int:
	if jumlah <= 0.0:
		return 0
	return maxi(1, int(round(jumlah * float(SUSUT_HELMET_KEROSAKAN))))

## Kira timer pemakaian Space Helmet (2 durability setiap 60 s).
## Pulangkan {masa, susut}; timer ditetapkan semula bila item tidak dipakai.
static func langkah_masa_helmet(masa: float, delta: float, dipakai: bool) -> Dictionary:
	if not dipakai:
		return {"masa": 0.0, "susut": 0}
	var m: float = maxf(masa, 0.0) + maxf(delta, 0.0)
	var susut: int = 0
	while m >= MASA_SUSUT_HELMET:
		m -= MASA_SUSUT_HELMET
		susut += SUSUT_HELMET_DIPAKAI
	return {"masa": m, "susut": susut}

## Durability Basic EVA Jetpack yang ditolak untuk jumlah damage diterima.
static func susut_kerosakan_jetpack(jumlah: float) -> int:
	if jumlah <= 0.0:
		return 0
	return maxi(1, int(round(jumlah * float(SUSUT_JETPACK_KEROSAKAN))))

## Kira timer terbang Basic EVA Jetpack (1 durability setiap 18 s).
## Pulangkan {masa, susut}; timer ditetapkan semula bila jet tidak aktif.
static func langkah_masa_jetpack(masa: float, delta: float, terbang: bool) -> Dictionary:
	if not terbang:
		return {"masa": 0.0, "susut": 0}
	var m: float = maxf(masa, 0.0) + maxf(delta, 0.0)
	var susut: int = 0
	while m >= MASA_SUSUT_JETPACK:
		m -= MASA_SUSUT_JETPACK
		susut += SUSUT_JETPACK_DIPAKAI
	return {"masa": m, "susut": susut}

## Kira timer Flashlight (2 durability setiap 60 s menyala).
## Pulangkan {masa, susut}; timer ditetapkan semula bila lampu padam.
static func langkah_masa_flashlight(masa: float, delta: float, menyala: bool) -> Dictionary:
	if not menyala:
		return {"masa": 0.0, "susut": 0}
	var m: float = maxf(masa, 0.0) + maxf(delta, 0.0)
	var susut: int = 0
	while m >= MASA_SUSUT_FLASHLIGHT:
		m -= MASA_SUSUT_FLASHLIGHT
		susut += SUSUT_FLASHLIGHT_DIPAKAI
	return {"masa": m, "susut": susut}

## Faktor kelajuan di angkasa ikut jetpack: 1.0 jika Basic EVA Jetpack
## dipakai dan durability > 0; 0.5 jika tiada atau durability 0.
static func faktor_kelajuan_jetpack(item_backpack: String, durability: int) -> float:
	if item_backpack == ID_BACKPACK and durability > 0:
		return 1.0
	return FAKTOR_KELAJUAN_TANPA_JETPACK

## Faktor kelajuan jetpack daripada peta equipment/durability (SP & server MP).
static func faktor_kelajuan_jetpack_peta(items, durability) -> float:
	var id_jet: String = ""
	if typeof(items) == TYPE_DICTIONARY:
		id_jet = str((items as Dictionary).get("backpack", ""))
	var dura: int = MAX
	if typeof(durability) == TYPE_DICTIONARY and (durability as Dictionary).has("backpack"):
		dura = int((durability as Dictionary).get("backpack", MAX))
	return faktor_kelajuan_jetpack(id_jet, dura)

static func kurangkan(data: Dictionary, n: int = 1) -> int:
	if data.is_empty() or not ada(str(data.get("id", ""))) or n <= 0:
		return nilai(data)
	var baru: int = maxi(0, nilai(data) - n)
	data["durability"] = baru
	return baru

## Kos repair ikut durability hilang. Setiap bahan resipi:
## ceil(qty * (100 - durability) / 400), minimum 1.
static func kos_repair(resipi: Dictionary, durability: int, faktor: float = 1.0) -> Array:
	var hasil: Array = []
	var hilang: int = clampi(MAX - clampi(durability, 0, MAX), 0, MAX)
	var f: float = clampf(faktor, 0.1, 1.0)
	for b in resipi.get("bahan", []):
		if typeof(b) != TYPE_DICTIONARY:
			continue
		var qty: int = maxi(1, int(b.get("kuantiti", 1)))
		var perlu: int = maxi(1, int(ceil(float(qty * hilang) / 400.0 * f - 0.0000001)))
		hasil.append({
			"id": str(b.get("id", "")),
			"nama": str(b.get("nama", "Item")),
			"ikon": b.get("ikon", ""),
			"kuantiti": perlu,
		})
	return hasil

## Hasil scrap ikut durability. durability > 0:
## max(1, floor(qty * durability / 100)) setiap bahan. durability == 0:
## 1 unit bahan asas pertama sahaja.
static func hasil_scrap(resipi: Dictionary, durability: int, faktor: float = 1.0,
		peluang_recovery: float = 0.0, roll: float = -1.0) -> Array:
	var hasil: Array = []
	var bahan: Array = resipi.get("bahan", [])
	var f: float = clampf(faktor, 1.0, 2.0)
	if clampi(durability, 0, MAX) <= 0:
		for b in bahan:
			if typeof(b) == TYPE_DICTIONARY:
				hasil.append({
					"id": str(b.get("id", "")),
					"nama": str(b.get("nama", "Item")),
					"ikon": b.get("ikon", ""),
					"kuantiti": 1,
				})
				break
		return hasil
	for b in bahan:
		if typeof(b) != TYPE_DICTIONARY:
			continue
		var qty: int = maxi(1, int(b.get("kuantiti", 1)))
		var dapat: int = maxi(1, int(floor(float(qty * clampi(durability, 0, MAX)) / 100.0 * f + 0.0000001)))
		hasil.append({
			"id": str(b.get("id", "")),
			"nama": str(b.get("nama", "Item")),
			"ikon": b.get("ikon", ""),
			"kuantiti": dapat,
		})
	if not hasil.is_empty() and clampi(durability, 0, MAX) > 0:
		var r: float = randf() if roll < 0.0 else clampf(roll, 0.0, 1.0)
		if r < clampf(peluang_recovery, 0.0, 1.0):
			hasil[0]["kuantiti"] = int(hasil[0].get("kuantiti", 1)) + 1
	return hasil

## Resipi pertama yang menghasilkan id_item dalam senarai perabot.
static func cari_resipi(resipi_list: Array, id_item: String) -> Dictionary:
	if id_item == "":
		return {}
	for r in resipi_list:
		if typeof(r) != TYPE_DICTIONARY:
			continue
		for k in r.get("keluaran", []):
			if typeof(k) == TYPE_DICTIONARY and str(k.get("id", "")) == id_item:
				return r
	return {}

static func boleh_repair(resipi_list: Array, id_item: String) -> bool:
	return ada(id_item) and not cari_resipi(resipi_list, id_item).is_empty()

static func boleh_scrap(resipi_list: Array, id_item: String) -> bool:
	return boleh_repair(resipi_list, id_item)

## Teks durability untuk ruang detail item (English): " - Durability 80/100".
static func teks_butiran(data: Dictionary) -> String:
	if not ada(str(data.get("id", ""))):
		return ""
	return " - Durability %d/%d" % [nilai(data), maks(data)]

## Lampirkan bar kecil + overlay retak pada slot (saiz slot tidak berubah).
static func pasang_penanda(slot: Control, data: Dictionary) -> void:
	if slot == null or not is_instance_valid(slot) or data.is_empty():
		return
	if not ada(str(data.get("id", ""))):
		return
	var p = PenandaRef.new()
	p.name = "PenandaDurability"
	p.data = data
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.z_index = 2

# ==========================================================
# DATA PERALATAN DIPAKAI (SP & MP)
# ==========================================================
static func data_alat(pemain: Node, slot: String) -> Dictionary:
	if pemain == null or not is_instance_valid(pemain):
		return {}
	var d: Dictionary = EquipSenjataRef.data_slot(pemain, slot)
	if d.is_empty() or str(d.get("id", "")) != EquipSenjataRef.item_slot(pemain, slot):
		var id_item: String = EquipSenjataRef.item_slot(pemain, slot)
		if id_item == "":
			return {}
		d = EquipSenjataRef.data_lalai(id_item)
	d = siapkan(d)
	if uid(d) == "":
		var u_al: String = EquipSenjataRef.uid_slot(pemain, slot)
		if u_al != "":
			d["uid"] = u_al
	return d

static func data_aurora(pemain: Node, slot: String) -> Dictionary:
	if pemain == null or not is_instance_valid(pemain):
		return {}
	if EquipAuroraRef.item_slot(pemain, slot) == "":
		return {}
	var d: Dictionary = EquipAuroraRef.data_item(slot)
	if d.is_empty():
		return {}
	d["durability"] = EquipAuroraRef.dura_slot(pemain, slot)
	var u_a: String = EquipAuroraRef.uid_slot(pemain, slot)
	if u_a != "":
		d["uid"] = u_a
	return d

## Bersihkan slot equipment/senjata yang masih mengingati uid atau id salinan
## yang sudah tiada dalam inventori pemain. `senarai_lain` (contoh inventori
## kapal) dipakai untuk mengesan uid yang jelas bukan lagi milik slot equipped.
## Logik sama untuk SP dan MP; pulangkan true jika ada slot dibersihkan.
static func bersih_uid_hantu(pemain: Node, senarai: Array, senarai_lain: Array = []) -> bool:
	if pemain == null or not is_instance_valid(pemain):
		return false
	var uid_ada: Dictionary = {}
	var id_ada: Dictionary = {}
	for e in senarai:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = e
		var id_e: String = str(d.get("id", ""))
		if id_e == "" or int(d.get("kuantiti", 0)) <= 0:
			continue
		id_ada[id_e] = int(id_ada.get(id_e, 0)) + int(d.get("kuantiti", 1))
		var u_e: String = uid(d)
		if u_e != "":
			uid_ada[u_e] = true
	var uid_lain: Dictionary = {}
	for e2 in senarai_lain:
		if typeof(e2) != TYPE_DICTIONARY:
			continue
		var u_l: String = uid(e2)
		if u_l != "":
			uid_lain[u_l] = true
	var legacy: bool = not bool(pemain.get_meta("equip_dipindah", false))
	var berubah: bool = false
	for slot_v in EquipSenjataRef.SLOTS:
		var s_tw: String = str(slot_v)
		var id_tw: String = EquipSenjataRef.item_slot(pemain, s_tw)
		if id_tw == "":
			continue
		var u_tw: String = EquipSenjataRef.uid_slot(pemain, s_tw)
		if u_tw == "":
			u_tw = uid(EquipSenjataRef.data_slot(pemain, s_tw))
		var hantu: bool = u_tw != "" and uid_lain.has(u_tw)
		if not hantu and legacy:
			if u_tw != "":
				hantu = not uid_ada.has(u_tw)
			else:
				hantu = int(id_ada.get(id_tw, 0)) <= 0
		if hantu:
			EquipSenjataRef.set_slot(pemain, s_tw, "", {})
			berubah = true
	for slot_a in EquipAuroraRef.SLOTS:
		var s_au: String = str(slot_a)
		var id_au: String = EquipAuroraRef.item_slot(pemain, s_au)
		if id_au == "":
			continue
		var u_au: String = EquipAuroraRef.uid_slot(pemain, s_au)
		var hantu_a: bool = u_au != "" and uid_lain.has(u_au)
		if not hantu_a and legacy:
			if u_au != "":
				hantu_a = not uid_ada.has(u_au)
			else:
				hantu_a = int(id_ada.get(id_au, 0)) <= 0
		if hantu_a:
			EquipAuroraRef.set_slot(pemain, s_au, false)
			EquipAuroraRef.set_uid(pemain, s_au, "")
			EquipAuroraRef.set_dura(pemain, s_au, MAX)
			berubah = true
	return berubah

## Semua item peralatan/senjata yang sedang dipakai: [{slot, jenis, data}].
static func senarai_dipakai(pemain: Node) -> Array:
	var hasil: Array = []
	if pemain == null or not is_instance_valid(pemain):
		return hasil
	for slot in EquipAuroraRef.SLOTS:
		var da: Dictionary = data_aurora(pemain, str(slot))
		if not da.is_empty():
			hasil.append({"slot": str(slot), "jenis": "aurora", "data": da})
	for slot in EquipSenjataRef.SLOTS:
		var dt: Dictionary = data_alat(pemain, str(slot))
		if not dt.is_empty():
			hasil.append({"slot": str(slot), "jenis": "senjata", "data": dt})
	return hasil

## Kurangkan durability item yang sedang dipakai (alat/senjata).
## Pulangkan durability baru (-1 jika tiada item sedemikian).
static func kurangkan_alat(pemain: Node, slot: String, n: int = 1) -> int:
	var d: Dictionary = data_alat(pemain, slot)
	if d.is_empty():
		return -1
	var id_item: String = str(d.get("id", ""))
	if not ada(id_item):
		return -1
	if _mp_klien():
		# MP: server kurangkan dan simpan durability; klien tunggu snapshot.
		_minta_kurang_server(slot, "senjata", n)
		return nilai(d)
	var n_berkesan: int = SkillRef.susut_berkesan(n, SkillRef.darab_tempatan("mechanic_wear"), randf())
	if n_berkesan <= 0:
		return nilai(d)
	var baru: int = kurangkan(d, n_berkesan)
	if baru > 0:
		EquipSenjataRef.set_dura_slot(pemain, slot, baru)
	else:
		patah_alat(pemain, slot, d)
	return baru

static func patah_alat(pemain: Node, slot: String, data: Dictionary = {}) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	if data.is_empty():
		data = data_alat(pemain, slot)
	var id_item: String = str(data.get("id", ""))
	EquipSenjataRef.set_slot(pemain, slot, "", {})
	if id_item == "":
		return
	_token_ke_beg(pemain, data, slot, "left_hand" if slot == "left_hand" or slot == "right_hand" else "drone")
	_auto_slot_salinan(pemain, slot, id_item, "senjata")

static func kurangkan_aurora(pemain: Node, slot: String, n: int = 1) -> int:
	if pemain == null or not is_instance_valid(pemain):
		return -1
	var d: Dictionary = data_aurora(pemain, slot)
	if d.is_empty() or not ada(str(d.get("id", ""))):
		return -1
	if _mp_klien():
		# MP: server kurangkan dan simpan durability; klien tunggu snapshot.
		_minta_kurang_server(slot, "aurora", n)
		return nilai(d)
	var n_berkesan: int = SkillRef.susut_berkesan(n, SkillRef.darab_tempatan("mechanic_wear"), randf())
	if n_berkesan <= 0:
		return nilai(d)
	var baru: int = maxi(0, nilai(d) - n_berkesan)
	EquipAuroraRef.set_dura(pemain, slot, baru)
	if baru <= 0:
		patah_aurora(pemain, slot)
	return baru

static func patah_aurora(pemain: Node, slot: String) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var d: Dictionary = data_aurora(pemain, slot)
	var id_item: String = str(d.get("id", ""))
	if id_item == "":
		return
	d["durability"] = 0
	EquipAuroraRef.set_item(pemain, slot, "")
	EquipAuroraRef.set_dura(pemain, slot, MAX)
	_token_ke_beg(pemain, d, slot, "aurora")
	_auto_slot_salinan(pemain, slot, id_item, "aurora")

## Cari salinan id sama dalam beg dengan durability > 0 paling tinggi.
## Pulangkan {indeks, data} atau {} jika tiada salinan boleh dipakai.
static func _cari_calon_slot(pemain: Node, id_item: String) -> Dictionary:
	if pemain == null or not is_instance_valid(pemain) or id_item == "":
		return {}
	var inv = _inventori_pemain(pemain)
	if inv == null:
		return {}
	var mentah = inv.get("senarai_barang")
	if typeof(mentah) != TYPE_ARRAY:
		return {}
	var arr: Array = mentah
	pastikan_uid_senarai(arr)
	var indeks: int = -1
	var dura_terbaik: int = 0
	for i in arr.size():
		if typeof(arr[i]) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = arr[i]
		if str(d.get("id", "")) != id_item or int(d.get("kuantiti", 0)) <= 0:
			continue
		var dur: int = nilai(d)
		if ada(id_item) and dur <= 0:
			continue
		if indeks < 0 or dur > dura_terbaik:
			indeks = i
			dura_terbaik = dur
	if indeks < 0:
		return {}
	var salinan: Dictionary = (arr[indeks] as Dictionary).duplicate(true)
	salinan["kuantiti"] = 1
	return {"indeks": indeks, "data": salinan}

static func _inventori_pemain(pemain: Node):
	if pemain == null or not is_instance_valid(pemain):
		return null
	var inv = pemain.get_node_or_null("/root/InventoryManager") if pemain.is_inside_tree() else null
	if inv == null and pemain.is_inside_tree():
		inv = pemain.get_tree().root.get_node_or_null("InventoryManager")
	return inv

## Auto masukkan salinan jenis sama (durability tertinggi) ke slot selepas
## salinan equipped rosak/musnah. Tiada popup atau aksi pemain (SP & MP).
static func _auto_slot_salinan(pemain: Node, slot: String, id_item: String, jenis: String) -> bool:
	if pemain == null or not is_instance_valid(pemain) or id_item == "" or not ada(id_item):
		return false
	var calon: Dictionary = _cari_calon_slot(pemain, id_item)
	if calon.is_empty():
		return false
	var inv = _inventori_pemain(pemain)
	if inv == null:
		return false
	var mentah = inv.get("senarai_barang")
	if typeof(mentah) != TYPE_ARRAY:
		return false
	var arr: Array = mentah
	var indeks: int = int(calon.get("indeks", -1))
	if indeks < 0 or indeks >= arr.size() or typeof(arr[indeks]) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = calon.get("data", {})
	if data.is_empty():
		return false
	var asal: Dictionary = arr[indeks]
	var qty: int = maxi(1, int(asal.get("kuantiti", 1)))
	if qty > 1:
		asal["kuantiti"] = qty - 1
	else:
		arr.remove_at(indeks)
	if jenis == "aurora":
		EquipAuroraRef.set_item(pemain, slot, id_item)
		EquipAuroraRef.set_dura(pemain, slot, nilai(data))
		var u_a: String = uid(data)
		if u_a != "":
			EquipAuroraRef.set_uid(pemain, slot, u_a)
	else:
		EquipSenjataRef.set_slot(pemain, slot, id_item, data)
	if inv.has_method("kemas_kini_selepas_batch"):
		inv.kemas_kini_selepas_batch()
	elif inv.has_signal("inventory_dikemaskini"):
		inv.emit_signal("inventory_dikemaskini")
	return true

## Pulangkan item patah ke Player inventory (SP) atau minta server (MP).
static func _token_ke_beg(pemain: Node, data: Dictionary, slot: String, jenis: String) -> void:
	var mp: bool = _mp_klien()
	var inv = pemain.get_node_or_null("/root/InventoryManager") if pemain.is_inside_tree() else null
	if inv == null and pemain.is_inside_tree():
		inv = pemain.get_tree().root.get_node_or_null("InventoryManager")
	if mp:
		# Server akan pindahkan item yang sama (dengan durability) ke inventori.
		if NetworkManager.has_method("dur_patah"):
			NetworkManager.dur_patah(str(data.get("id", "")), slot, jenis, data)
		if inv != null:
			inv.tambah_item(data, true)
			inv.kemas_kini_selepas_batch()
	else:
		if inv != null:
			inv.tambah_item(data, true)
			inv.kemas_kini_selepas_batch()
	_sync_ke_server()

static func _mp_klien() -> bool:
	var root := (Engine.get_main_loop() as SceneTree).root if Engine.get_main_loop() is SceneTree else null
	if root == null:
		return false
	var nm = root.get_node_or_null("NetworkManager")
	if nm == null:
		return false
	return bool(nm.get("aktif")) and not bool(nm.get("mod_server")) and bool(nm.get("is_ready"))

static func _minta_kurang_server(slot: String, jenis: String, n: int) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root if Engine.get_main_loop() is SceneTree else null
	if root == null:
		return
	var nm = root.get_node_or_null("NetworkManager")
	if nm != null and nm.has_method("dur_guna"):
		nm.call("dur_guna", slot, jenis, n)

## Hantar snapshot durability peralatan yang dipakai ke server MP.
static func equip_dura(pemain: Node) -> Dictionary:
	var hasil: Dictionary = {"tool_weapon": {}, "peralatan": {}}
	if pemain == null or not is_instance_valid(pemain):
		return hasil
	for slot in EquipAuroraRef.SLOTS:
		if EquipAuroraRef.item_slot(pemain, str(slot)) != "":
			(hasil["peralatan"] as Dictionary)[str(slot)] = EquipAuroraRef.dura_slot(pemain, str(slot))
	for slot in EquipSenjataRef.SLOTS:
		var d: Dictionary = data_alat(pemain, str(slot))
		if not d.is_empty():
			(hasil["tool_weapon"] as Dictionary)[str(slot)] = nilai(d)
	return hasil

static func _sync_ke_server() -> void:
	var root := (Engine.get_main_loop() as SceneTree).root if Engine.get_main_loop() is SceneTree else null
	if root == null:
		return
	var nm = root.get_node_or_null("NetworkManager")
	if nm == null or not bool(nm.get("aktif")) or bool(nm.get("mod_server")) or not bool(nm.get("is_ready")):
		return
	if nm.has_method("dur_sync"):
		var pokok := root.get_tree() if root is Node else null
		if pokok == null:
			return
		var pemain: Node = PemainTempatanRef.cari(pokok)
		if pemain != null:
			nm.call("dur_sync", equip_dura(pemain))

## Terapkan durability peralatan daripada snapshot server/client lain.
static func pakai_equip_dura(pemain: Node, data) -> void:
	if pemain == null or not is_instance_valid(pemain) or typeof(data) != TYPE_DICTIONARY:
		return
	var d: Dictionary = data
	var peta_aurora = d.get("peralatan", {})
	if typeof(peta_aurora) == TYPE_DICTIONARY:
		for slot in (peta_aurora as Dictionary).keys():
			if EquipAuroraRef.item_slot(pemain, str(slot)) != "":
				EquipAuroraRef.set_dura(pemain, str(slot), clampi(int((peta_aurora as Dictionary).get(slot, MAX)), 0, MAX))
	var peta_tw = d.get("tool_weapon", {})
	if typeof(peta_tw) == TYPE_DICTIONARY:
		for slot in (peta_tw as Dictionary).keys():
			var dt: Dictionary = data_alat(pemain, str(slot))
			if dt.is_empty():
				continue
			# Jangan clamp kepada MAX (100) di sini: Gun berupgrade boleh sampai
			# 150. set_dura_slot clamp ikut had upgrade slot itu sendiri.
			EquipSenjataRef.set_dura_slot(pemain, str(slot), int((peta_tw as Dictionary).get(slot, MAX)))
