extends "res://server/server_teras.gd"

const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")
const InventoriSusunRef := preload("res://scene/Inventory/InventoriSusun.gd")
## Throttle tick spoil MP sama seperti InventoryManager SP (0.25 s).
var _masa_tick_tamat_makanan := 0

## Ikon rasmi item ikut id (fallback untuk data lama tanpa ikon_path/ikon dan
## sumber yang masih guna medan "ikon"). Nilai sama seperti scene Item SP.
const IKON_ITEM_MENGIKUT_ID := {
	"item_0001": "res://scene/Item/0001BasicIronOre/Image_959.png",
	"item_0002": "res://scene/Item/0002MeteoriteIce/Image_393.png",
	"item_0003": "res://scene/Item/0003RawSilica/Image_495.png",
	"item_0004": "res://scene/Item/0004Geode/Image_129.png",
	"item_0005": "res://scene/Item/0005SpaceFishFillet/Image_596.png",
	"item_0006": "res://scene/Item/0006BioluminescentOil/Image_32.png",
	"item_0007": "res://scene/Item/0007CosmicScale/Image_176.png",
	"item_0008": "res://scene/Item/0008HuskSlime/Image_husk_slime.png",
	"item_0009": "res://scene/Item/0009Steel/Image_steel.png",
	"item_0010": "res://scene/Item/0010BottleOfWater/Image_water_bottle.png",
	"item_0011": "res://scene/Item/0011OxygenCan/Image_oxygen_can.png",
	"item_0012": "res://scene/Item/0012ProteinDrink/Image_protein_drink.png",
	"item_0013": "res://scene/Item/0013HPPill/Image_hp_pill.png",
	"item_0014": "res://scene/Item/0014MagneticShield/Image_shield.png",
	"item_0015": "res://scene/Item/0015StarlightHoney/Image_starlight_honey.png",
	"item_0016": "res://scene/Item/0016BeePollen/Image_bee_pollen.png",
	"item_0017": "res://scene/Item/0017Beeswax/Image_beeswax.png",
	"item_0018": "res://scene/Item/0018RoyalJelly/Image_royal_jelly.png",
	"item_0019": "res://scene/Item/0019AmberBeeHead/Image_amber_bee_head.png",
	"item_0020": "res://scene/Item/0020AmberBeeBody/Image_amber_bee_body.png",
	"item_0021": "res://scene/Item/0021AmberBeeLeg/Image_amber_bee_leg.png",
	"item_0022": "res://scene/Item/0022AmberBeeWing/Image_amber_bee_wing.png",
	"item_0023": "res://scene/Item/0023NilaBeeHead/Image_nila_bee_head.png",
	"item_0024": "res://scene/Item/0024NilaBeeBody/Image_nila_bee_body.png",
	"item_0025": "res://scene/Item/0025NilaBeeLeg/Image_nila_bee_leg.png",
	"item_0026": "res://scene/Item/0026NilaBeeWing/Image_nila_bee_wing.png",
	"item_0027": "res://scene/Item/0027MagmaBeeHead/Image_magma_bee_head.png",
	"item_0028": "res://scene/Item/0028MagmaBeeBody/Image_magma_bee_body.png",
	"item_0029": "res://scene/Item/0029MagmaBeeLeg/Image_magma_bee_leg.png",
	"item_0030": "res://scene/Item/0030MagmaBeeWing/Image_magma_bee_wing.png",
	"item_0031": "res://assets/koloni_ant/drop_kitin.png",
	"item_0032": "res://assets/koloni_ant/drop_rahang.png",
	"item_0033": "res://assets/koloni_ant/drop_asid.png",
	"item_0034": "res://scene/Item/0034IkanMasak/Image_ikan_masak.png",
	"item_0035": "res://scene/Item/0035FishSoup/Image_fish_soup.png",
	"item_0036": "res://scene/Item/0036SpoiledFood/Image_spoiled_food.png",
	"item_0038": "res://assets/aurora/icon_baju.png",
	"item_0039": "res://assets/aurora/icon_helmet.png",
	"item_0040": "res://assets/aurora/icon_shoe.png",
	"item_0041": "res://assets/aurora/icon_glove.png",
	"item_0042": "res://assets/aurora/icon_backpack.png",
	"item_0043": "res://scene/Item/0043Pistol/Image_pistol.png",
	"item_0046": "res://scene/Item/0046Oxyfuel/Image_oxyfuel.png",
	"item_0047": "res://scene/Item/0047Flashlight/flashlight_256.png",
	"item_0048": "res://scene/Item/0048ElectronicComponent/electronic_component_256.png",
	"item_0049": "res://scene/Item/0049Cable/cable_256.png",
	"item_0050": "res://scene/Item/0050Fuse/fuse_256.png",
	"item_0051": "res://scene/Item/0051Battery/battery_256.png",
}

## Laluan ikon untuk entri inventori/kapal/storage/beg. Utamakan ikon_path,
## kemudian medan "ikon" (sumber resipi/smelter), kemudian jadual ikut id.
func _laluan_ikon_item(item: Dictionary) -> String:
	if GunUpgradeRef.adalah_gun(item):
		return GunUpgradeRef.laluan_ikon(item)
	var ikon_path := str(item.get("ikon_path", "")).strip_edges()
	if ikon_path != "" and ikon_path != "<null>":
		return ikon_path
	var ikon = item.get("ikon", "")
	if ikon is Texture2D:
		var rp: String = (ikon as Texture2D).resource_path
		if rp != "":
			return rp
	if typeof(ikon) == TYPE_STRING:
		var teks := str(ikon).strip_edges()
		if teks != "" and teks != "<null>":
			return teks
	var id_item := str(item.get("id", ""))
	if IKON_ITEM_MENGIKUT_ID.has(id_item):
		return str(IKON_ITEM_MENGIKUT_ID[id_item])
	return ""

## Modul inventori server: simpan/muat ikut email, tambah, buang dan pindah item.
## Nilai rasmi milik server; klien hanya hantar tindakan.

func _inventori_bilangan(email: String, id_item: String) -> int:
	var total := 0
	for e in _konteks_inventori_email(email):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			total += int(e.get("kuantiti", 0))
	return total

func _konteks_inventori_email(email: String) -> Array:
	if _inventori_klien.has(email) and typeof(_inventori_klien[email]) == TYPE_ARRAY:
		var asal: Array = _inventori_klien[email]
		if DurabilityRef.pastikan_uid_senarai(asal):
			_inventori_klien[email] = asal
			_inventori_kotor = true
		return asal.duplicate(true)
	return []

## Server tambah item ke inventori pemilik email (hanya dari drop yang lulus).
func _inventori_tambah(email: String, item: Dictionary, jumlah: int = 1) -> void:
	if jumlah <= 0:
		return
	var senarai: Array = _konteks_inventori_email(email)
	var id_item := str(item.get("id", ""))
	if id_item == "" or id_item == "<null>":
		return
	var ikon_item := _laluan_ikon_item(item)
	var nama_rasmi: String = EquipAuroraRef.nama_paparan(id_item)
	var nama_item: String = nama_rasmi if nama_rasmi != "" else str(item.get("nama", "Item"))
	if not boleh_stack_item(id_item):
		for i in jumlah:
			var satu_inv := {
				"id": id_item,
				"nama": nama_item,
				"ikon_path": ikon_item,
				"scene_path": str(item.get("scene_path", "")),
				"kuantiti": 1,
			}
			GunUpgradeRef.tampal_upgrade(satu_inv, item)
			DurabilityRef.siapkan(satu_inv, item)
			if DurabilityRef.ada(id_item):
				if i == 0 and DurabilityRef.uid(satu_inv) != "":
					pass
				elif i == 0:
					DurabilityRef.pastikan_uid(satu_inv)
				else:
					satu_inv["uid"] = DurabilityRef.uid_baru()
			if item.has("shield_damage"):
				satu_inv["shield_damage"] = float(item.get("shield_damage", 0.0))
			senarai.append(satu_inv)
		if DurabilityRef.ada(id_item):
			DurabilityRef.pastikan_uid_senarai(senarai)
		_inventori_klien[email] = senarai
		_inventori_kotor = true
		_simpan_inventori()
		return
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			e["kuantiti"] = int(e.get("kuantiti", 1)) + jumlah
			StatusPemainRef.tambah_tamat(e, jumlah, item.get("masa_tamat", []))
			if str(item.get("nama", "")) != "" and str(item.get("nama", "")) != id_item:
				e["nama"] = str(item.get("nama", ""))
			if ikon_item != "" and str(e.get("ikon_path", "")) == "":
				e["ikon_path"] = ikon_item
			if str(item.get("scene_path", "")) != "" and str(e.get("scene_path", "")) == "":
				e["scene_path"] = str(item.get("scene_path", ""))
			_inventori_klien[email] = senarai
			_inventori_kotor = true
			_simpan_inventori()
			return
	var entri_baru := {
		"id": id_item,
		"nama": nama_item,
		"ikon_path": ikon_item,
		"scene_path": str(item.get("scene_path", "")),
		"kuantiti": jumlah,
	}
	DurabilityRef.siapkan(entri_baru, item)
	if item.has("shield_damage"):
		entri_baru["shield_damage"] = float(item.get("shield_damage", 0.0))
	if StatusPemainRef.adalah_makanan_bertimer(id_item):
		StatusPemainRef.tambah_tamat(entri_baru, jumlah, item.get("masa_tamat", []))
	senarai.append(entri_baru)
	_inventori_klien[email] = senarai
	_inventori_kotor = true
	_simpan_inventori()

## Ambil tepat satu unit (pilihan ikut durability) dari inventori server.
func _inventori_ambil_satu(email: String, id_item: String, dura: int = -1, uid_req: String = "") -> Dictionary:
	var senarai: Array = _konteks_inventori_email(email)
	DurabilityRef.pastikan_uid_senarai(senarai)
	for i in range(senarai.size() - 1, -1, -1):
		var e = senarai[i]
		if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != id_item:
			continue
		if uid_req != "":
			if DurabilityRef.uid(e) != uid_req:
				continue
		elif dura >= 0 and DurabilityRef.ada(id_item) and DurabilityRef.nilai(e) != dura:
			continue
		var ada := int(e.get("kuantiti", 0))
		if ada <= 0:
			continue
		var salinan: Dictionary = e.duplicate(true)
		salinan["kuantiti"] = 1
		DurabilityRef.siapkan(salinan, e)
		e["kuantiti"] = ada - 1
		StatusPemainRef.potong_tamat(e, 1)
		if int(e["kuantiti"]) <= 0:
			senarai.remove_at(i)
		_inventori_klien[email] = senarai
		_inventori_kotor = true
		_simpan_inventori()
		return salinan
	return {}

## Hantar inventori semasa (server-authoritative) kepada klien pemilik.
func _hantar_inventori(id: int) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	_hantar(id, {"type": "inventori", "items": _konteks_inventori_email(email)})

## Klien minta buang item (cth buang 1). Server semak stok dahulu.
func _inventori_buang(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var id_item := str(data.get("id", ""))
	var jumlah := int(data.get("jumlah", 1))
	if id_item == "" or jumlah <= 0:
		_hantar_inventori(id)
		return
	var uid_req := str(data.get("uid", ""))
	if uid_req != "":
		var senarai_u: Array = _konteks_inventori_email(email)
		DurabilityRef.pastikan_uid_senarai(senarai_u)
		var idx_u: int = DurabilityRef.cari_indeks_uid(senarai_u, uid_req)
		if idx_u < 0 or str((senarai_u as Array)[idx_u].get("id", "")) != id_item:
			_hantar_inventori(id)
			return
		var e_u: Dictionary = senarai_u[idx_u]
		var ada_u := int(e_u.get("kuantiti", 0))
		var ambil_u := mini(ada_u, jumlah)
		if ambil_u <= 0:
			_hantar_inventori(id)
			return
		e_u["kuantiti"] = ada_u - ambil_u
		StatusPemainRef.potong_tamat(e_u, ambil_u)
		if int(e_u["kuantiti"]) <= 0:
			senarai_u.remove_at(idx_u)
		_inventori_klien[email] = senarai_u
		_inventori_kotor = true
		_simpan_inventori()
		_hantar_inventori(id)
		return
	var senarai: Array = _konteks_inventori_email(email)
	if _inventori_bilangan(email, id_item) < jumlah:
		_hantar_inventori(id)
		return
	var baki := jumlah
	for i in range(senarai.size() - 1, -1, -1):
		if baki <= 0:
			break
		var e = senarai[i]
		if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != id_item:
			continue
		var ada := int(e.get("kuantiti", 0))
		var ambil := mini(ada, baki)
		e["kuantiti"] = ada - ambil
		StatusPemainRef.potong_tamat(e, ambil)
		baki -= ambil
		if int(e["kuantiti"]) <= 0:
			senarai.remove_at(i)
	_inventori_klien[email] = senarai
	_inventori_kotor = true
	_simpan_inventori()
	_hantar_inventori(id)

## Klien minta pindah item antara beg dan kapal: {id, jumlah, arah}.
## Arah "ke_kapal" tolak dari beg jika stok cukup. Arah "ke_beg" hanya jika
## ada sumber stok di kapal; klien tidak hantar inventori kapal penuh, jadi
## server tolak (dan hantar inventori semula) jika tiada bukti stok.
## Tick timer makanan server: tukar 1 makanan tamat kepada 1 Spoiled Food dalam
## inventori pemain. Semua klien nampak inventori yang sama (server hantar).
func _tick_tamat_makanan(sekarang: float = -1.0) -> int:
	if sekarang < 0.0:
		var ms := Time.get_ticks_msec()
		if ms - _masa_tick_tamat_makanan < 250:
			return 0
		_masa_tick_tamat_makanan = ms
	var t: float = sekarang if sekarang >= 0.0 else Time.get_unix_time_from_system()
	var jumlah_basi: int = 0
	for email in _inventori_klien.keys():
		var mentah = _inventori_klien[email]
		if typeof(mentah) != TYPE_ARRAY:
			continue
		var senarai: Array = mentah
		var rosak: int = StatusPemainRef.proses_tamat_senarai(senarai, t)
		if rosak <= 0:
			continue
		jumlah_basi += rosak
		var jumpa := false
		for e in senarai:
			if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == StatusPemainRef.ID_MAKANAN_BASI:
				e["kuantiti"] = int(e.get("kuantiti", 0)) + rosak
				jumpa = true
				break
		if not jumpa:
			senarai.append({
				"id": StatusPemainRef.ID_MAKANAN_BASI,
				"nama": StatusPemainRef.NAMA_MAKANAN_BASI,
				"ikon_path": StatusPemainRef.IKON_MAKANAN_BASI,
				"scene_path": StatusPemainRef.SCENE_MAKANAN_BASI,
				"kuantiti": rosak,
			})
		_inventori_klien[email] = senarai
		_inventori_kotor = true
		_simpan_inventori()
		for id_klien in _klien.keys():
			if _klien.has(id_klien) and _email_klien(int(id_klien)) == str(email) \
					and bool(_klien[id_klien].get("siap", false)):
				_hantar_inventori(int(id_klien))
	return jumlah_basi

## Cari indeks entri untuk split: utamakan indeks dihantar klien, padanan
## id + kuantiti (menolak entri split id sama yang lain).
func _cari_indeks_entri_belah(senarai: Array, id_item: String, indeks: int, jumlah: int = -1) -> int:
	if indeks >= 0 and indeks < senarai.size():
		var e = senarai[indeks]
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item \
				and (jumlah < 0 or int(e.get("kuantiti", 0)) == jumlah):
			return indeks
	for i in senarai.size():
		var e2 = senarai[i]
		if typeof(e2) == TYPE_DICTIONARY and str(e2.get("id", "")) == id_item \
				and (jumlah < 0 or int(e2.get("kuantiti", 0)) == jumlah):
			return i
	return -1

## Cari indeks entri sumber ikut indeks klien (jika sah) dan id item.
## Dipakai pindah stack berbilang (hasil Split Half) supaya stack tepat ditolak.
func _cari_indeks_entri_ikut_id(senarai: Array, id_item: String, indeks: int) -> int:
	if indeks >= 0 and indeks < senarai.size():
		var e = senarai[indeks]
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			return indeks
	return -1

## Split separuh item dalam inventori pemain (server-authoritative).
func _inventori_belah(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var id_item := str(data.get("id", ""))
	var indeks := int(data.get("indeks", -1))
	var jumlah := int(data.get("jumlah", -1))
	var senarai: Array = _konteks_inventori_email(email)
	var idx: int = _cari_indeks_entri_belah(senarai, id_item, indeks, jumlah)
	if idx >= 0 and InventoriSusunRef.boleh_belah(senarai[idx]):
		var hasil: Dictionary = InventoriSusunRef.belah_entri(senarai, idx)
		if not hasil.is_empty():
			_inventori_klien[email] = senarai
			_inventori_kotor = true
			_simpan_inventori()
	_hantar_inventori(id)

func _inventori_pindah(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var id_item := str(data.get("id", ""))
	var jumlah := int(data.get("jumlah", 1))
	var arah := str(data.get("arah", ""))
	if id_item == "" or jumlah <= 0 or not (arah == "ke_kapal" or arah == "ke_beg"):
		_hantar_inventori(id)
		return
	var senarai: Array = _konteks_inventori_email(email)
	if arah == "ke_kapal":
		DurabilityRef.pastikan_uid_senarai(senarai)
		var uid_req := str(data.get("uid", ""))
		var idx_p := -1
		if uid_req != "":
			idx_p = DurabilityRef.cari_indeks_uid(senarai, uid_req)
			if idx_p < 0 or str((senarai as Array)[idx_p].get("id", "")) != id_item:
				_hantar_inventori(id)
				return
		else:
			for i in senarai.size():
				var e = senarai[i]
				if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
					idx_p = i
					break
		if idx_p < 0:
			_hantar_inventori(id)
			return
		var e_p: Dictionary = senarai[idx_p]
		var ada := int(e_p.get("kuantiti", 0))
		if ada < jumlah:
			_hantar_inventori(id)
			return
		e_p["kuantiti"] = ada - jumlah
		if int(e_p["kuantiti"]) <= 0:
			senarai.remove_at(idx_p)
		_inventori_klien[email] = senarai
		_inventori_kotor = true
		_simpan_inventori()
		_hantar_inventori(id)
		return
	# ke_beg (atau tiada stok): tolak dan pulangkan inventori baharu.
	_hantar_inventori(id)

## Simpan inventori ke fail (ikut email).
func _simpan_inventori() -> void:
	_inventori_kotor = false
	var data := {}
	for email in _inventori_klien.keys():
		data[email] = _inventori_klien[email]
	var f := FileAccess.open(FAIL_INVENTORI, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()

func _muat_inventori() -> void:
	_inventori_klien.clear()
	if not FileAccess.file_exists(FAIL_INVENTORI):
		return
	var f := FileAccess.open(FAIL_INVENTORI, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return
	var ada_ikon_dibaiki := false
	var ada_dibuang := false
	var ada_uid_baru := false
	for kunci in data.keys():
		var email := str(kunci)
		var v = data[kunci]
		if not SkripNetwork.email_sah(email) or typeof(v) != TYPE_ARRAY:
			continue
		var senarai: Array = []
		for e in v:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var id_item := str(e.get("id", ""))
			if ItemDibuangRef.dibuang(id_item):
				ada_dibuang = true
				continue
			var kuantiti := int(e.get("kuantiti", 0))
			if id_item == "" or id_item == "<null>" or kuantiti <= 0:
				continue
			var ikon_path := _laluan_ikon_item(e)
			if str(e.get("ikon_path", "")) == "" and ikon_path != "":
				ada_ikon_dibaiki = true
			var nama_rasmi: String = EquipAuroraRef.nama_paparan(id_item)
			var entri_muat := {
				"id": id_item,
				"nama": nama_rasmi if nama_rasmi != "" else str(e.get("nama", "Item")),
				"ikon_path": ikon_path,
				"scene_path": str(e.get("scene_path", "")),
				"kuantiti": kuantiti,
			}
			var uid_e := str(e.get("uid", "")).strip_edges()
			if uid_e == "<null>":
				uid_e = ""
			if uid_e != "":
				entri_muat["uid"] = uid_e
			GunUpgradeRef.tampal_upgrade(entri_muat, e)
			DurabilityRef.siapkan(entri_muat, e)
			if e.has("shield_damage"):
				entri_muat["shield_damage"] = float(e.get("shield_damage", 0.0))
			if StatusPemainRef.adalah_makanan_bertimer(id_item):
				StatusPemainRef.tambah_tamat(entri_muat, kuantiti, e.get("masa_tamat", []))
			if (not boleh_stack_item(id_item) or DurabilityRef.ada(id_item)) and kuantiti > 1:
				for i in kuantiti:
					var satu: Dictionary = entri_muat.duplicate(true)
					satu["kuantiti"] = 1
					if DurabilityRef.ada(id_item):
						if i == 0 and DurabilityRef.uid(satu) != "":
							pass
						elif i == 0:
							DurabilityRef.pastikan_uid(satu)
							ada_uid_baru = true
						else:
							satu["uid"] = DurabilityRef.uid_baru()
							ada_uid_baru = true
					senarai.append(satu)
			else:
				if DurabilityRef.ada(id_item) and DurabilityRef.uid(entri_muat) == "":
					DurabilityRef.pastikan_uid(entri_muat)
					ada_uid_baru = true
				senarai.append(entri_muat)
		if DurabilityRef.pastikan_uid_senarai(senarai):
			ada_uid_baru = true
		_inventori_klien[email] = senarai
	if ada_ikon_dibaiki or ada_dibuang or ada_uid_baru:
		_inventori_kotor = true
		_simpan_inventori()
	print("[Server] %d inventori pemain dimuatkan" % _inventori_klien.size())
