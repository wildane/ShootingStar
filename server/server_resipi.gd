extends "res://server/server_vital.gd"

## Modul resipi dan helper craft Smelter, Fabricator dan Kitchen.
## Masa lebur dan bahan sama seperti single player (server-authoritative).

const MASA_LEBUR_FABRICATOR := 3.0
const MASA_LEBUR_FABRICATOR_KADAR := 2.0
const MASA_LEBUR_SMELTER := 3.0
const MASA_LEBUR_SMELTER_KADAR := 2.0
const SAIZ_SLOT_SMELTER := 10
const FABRICATOR_RESIPI: Array = [
	{
		"nama": "Mk I Combat Drone",
		"bahan": [
			{"id": "item_0001", "nama": "Basic Iron Ore", "kuantiti": 5, "ikon": "res://scene/Item/0001BasicIronOre/Image_959.png", "scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn"},
		],
		"keluaran": [
			{"id": "drone_ringan", "nama": "Mk I Combat Drone", "kuantiti": 1, "ikon": "res://scene/WeaponAttachment/Drone/Image_836.png", "scene_path": "res://scene/WeaponAttachment/Drone/item/DroneRinganItem.tscn"},
		],
	},
	{
		"nama": "Mk II Combat Drone",
		"bahan": [
			{"id": "item_0001", "nama": "Basic Iron Ore", "kuantiti": 8, "ikon": "res://scene/Item/0001BasicIronOre/Image_959.png", "scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn"},
			{"id": "item_0003", "nama": "Raw Silica", "kuantiti": 3, "ikon": "res://scene/Item/0003RawSilica/Image_495.png", "scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn"},
		],
		"keluaran": [
			{"id": "drone_sederhana", "nama": "Mk II Combat Drone", "kuantiti": 1, "ikon": "res://scene/WeaponAttachment/Drone/Image_836.png", "scene_path": "res://scene/WeaponAttachment/Drone/item/DroneSederhanaItem.tscn"},
		],
	},
	{
		"nama": "Mk III Combat Drone",
		"bahan": [
			{"id": "item_0001", "nama": "Basic Iron Ore", "kuantiti": 12, "ikon": "res://scene/Item/0001BasicIronOre/Image_959.png", "scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn"},
			{"id": "item_0003", "nama": "Raw Silica", "kuantiti": 5, "ikon": "res://scene/Item/0003RawSilica/Image_495.png", "scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn"},
		],
		"keluaran": [
			{"id": "drone_berat", "nama": "Mk III Combat Drone", "kuantiti": 1, "ikon": "res://scene/WeaponAttachment/Drone/Image_836.png", "scene_path": "res://scene/WeaponAttachment/Drone/item/DroneBeratItem.tscn"},
		],
	},
	{
		"nama": "Magnetic Shield",
		"bahan": [
			{"id": "item_0007", "nama": "Cosmic Scale", "kuantiti": 1, "ikon": "res://scene/Item/0007CosmicScale/Image_176.png", "scene_path": "res://scene/Item/0007CosmicScale/0007CosmicScale.tscn"},
			{"id": "item_0009", "nama": "Steel", "kuantiti": 2, "ikon": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn"},
		],
		"keluaran": [
			{"id": "item_0014", "nama": "Magnetic Shield", "kuantiti": 1, "ikon": "res://scene/Item/0014MagneticShield/Image_shield.png", "scene_path": "res://scene/Item/0014MagneticShield/MagneticShield.tscn"},
		],
	},
	{
		"nama": "Basic EVA Suit",
		"bahan": [
			{"id": "item_0009", "nama": "Steel", "kuantiti": 1, "ikon": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn"},
			{"id": "item_0011", "nama": "Oxygen Can", "kuantiti": 1, "ikon": "res://scene/Item/0011OxygenCan/Image_oxygen_can.png", "scene_path": "res://scene/Item/0011OxygenCan/OxygenCan.tscn"},
		],
		"keluaran": [
			{"id": "item_0038", "nama": "Basic EVA Suit", "kuantiti": 1, "ikon": "res://assets/aurora/icon_baju.png", "scene_path": ""},
		],
	},
	{
		"nama": "Basic EVA Helmet",
		"bahan": [
			{"id": "item_0009", "nama": "Steel", "kuantiti": 1, "ikon": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn"},
			{"id": "item_0003", "nama": "Raw Silica", "kuantiti": 1, "ikon": "res://scene/Item/0003RawSilica/Image_495.png", "scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn"},
		],
		"keluaran": [
			{"id": "item_0039", "nama": "Basic EVA Helmet", "kuantiti": 1, "ikon": "res://assets/aurora/icon_helmet.png", "scene_path": ""},
		],
	},
	{
		"nama": "Basic EVA Shoes",
		"bahan": [
			{"id": "item_0009", "nama": "Steel", "kuantiti": 1, "ikon": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn"},
		],
		"keluaran": [
			{"id": "item_0040", "nama": "Basic EVA Shoes", "kuantiti": 1, "ikon": "res://assets/aurora/icon_shoe.png", "scene_path": ""},
		],
	},
	{
		"nama": "Basic EVA Glove",
		"bahan": [
			{"id": "item_0009", "nama": "Steel", "kuantiti": 1, "ikon": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn"},
		],
		"keluaran": [
			{"id": "item_0041", "nama": "Basic EVA Glove", "kuantiti": 1, "ikon": "res://assets/aurora/icon_glove.png", "scene_path": ""},
		],
	},
	{
		"nama": "Basic EVA Jetpack",
		"bahan": [
			{"id": "item_0009", "nama": "Steel", "kuantiti": 1, "ikon": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn"},
			{"id": "item_0046", "nama": "Oxyfuel", "kuantiti": 1, "ikon": "res://scene/Item/0046Oxyfuel/Image_oxyfuel.png", "scene_path": "res://scene/Item/0046Oxyfuel/Oxyfuel.tscn"},
		],
		"keluaran": [
			{"id": "item_0042", "nama": "Basic EVA Jetpack", "kuantiti": 1, "ikon": "res://assets/aurora/icon_backpack.png", "scene_path": ""},
		],
	},
	{
		"nama": "Basic EVA Blaster",
		"bahan": [
			{"id": "item_0009", "nama": "Steel", "kuantiti": 1, "ikon": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn"},
		],
		"keluaran": [
			{"id": "item_0043", "nama": "Basic EVA Blaster", "kuantiti": 1, "ikon": "res://scene/Item/0043Pistol/Image_pistol.png", "scene_path": "res://scene/Item/0043Pistol/0043Pistol.tscn"},
		],
	},
	{
		"nama": "Steel Pickaxe",
		"bahan": [
			{"id": "item_0009", "nama": "Steel", "kuantiti": 1, "ikon": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn"},
		],
		"keluaran": [
			{"id": "item_0044", "nama": "Steel Pickaxe", "kuantiti": 1, "ikon": "res://scene/Item/0044Pickaxe/Image_pickaxe.png", "scene_path": "res://scene/Item/0044Pickaxe/0044Pickaxe.tscn"},
		],
	},
	{
		"nama": "Steel Drill",
		"bahan": [
			{"id": "item_0009", "nama": "Steel", "kuantiti": 1, "ikon": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn"},
		],
		"keluaran": [
			{"id": "item_0045", "nama": "Steel Drill", "kuantiti": 1, "ikon": "res://scene/Item/0045Drill/Image_drill.png", "scene_path": "res://scene/Item/0045Drill/0045Drill.tscn"},
		],
	},
	{
		"nama": "Flashlight",
		"bahan": [
			{"id": "item_0009", "nama": "Steel", "kuantiti": 1, "ikon": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn"},
		],
		"keluaran": [
			{"id": "item_0047", "nama": "Flashlight", "kuantiti": 1, "ikon": "res://scene/Item/0047Flashlight/flashlight_256.png", "scene_path": "res://scene/Item/0047Flashlight/0047Flashlight.tscn"},
		],
	},
	{
		"nama": "Electronic Component",
		"bahan": [
			{"id": "item_0009", "nama": "Steel", "kuantiti": 1, "ikon": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn"},
			{"id": "item_0003", "nama": "Raw Silica", "kuantiti": 1, "ikon": "res://scene/Item/0003RawSilica/Image_495.png", "scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn"},
		],
		"keluaran": [
			{"id": "item_0048", "nama": "Electronic Component", "kuantiti": 1, "ikon": "res://scene/Item/0048ElectronicComponent/electronic_component_256.png", "scene_path": "res://scene/Item/0048ElectronicComponent/ElectronicComponent.tscn"},
		],
	},
]

const SMELTER_RESIPI: Array = [
	{
		"nama": "Steel",
		"bahan": [
			{"id": "item_0001", "nama": "Basic Iron Ore", "kuantiti": 3, "ikon": "res://scene/Item/0001BasicIronOre/Image_959.png", "scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn"},
			{"id": "item_0002", "nama": "Meteorite Ice", "kuantiti": 1, "ikon": "res://scene/Item/0002MeteoriteIce/Image_393.png", "scene_path": "res://scene/Item/0002MeteoriteIce/MeteoriteIce.tscn"},
		],
		"keluaran": [
			{"id": "item_0009", "nama": "Steel", "kuantiti": 1, "ikon": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn"},
		],
	},
	{
		"nama": "Water + Oxygen",
		"bahan": [
			{"id": "item_0002", "nama": "Meteorite Ice", "kuantiti": 2, "ikon": "res://scene/Item/0002MeteoriteIce/Image_393.png", "scene_path": "res://scene/Item/0002MeteoriteIce/MeteoriteIce.tscn"},
		],
		"keluaran": [
			{"id": "item_0010", "nama": "Bottle of Water", "kuantiti": 1, "ikon": "res://scene/Item/0010BottleOfWater/Image_water_bottle.png", "scene_path": "res://scene/Item/0010BottleOfWater/BottleOfWater.tscn"},
			{"id": "item_0011", "nama": "Oxygen Can", "kuantiti": 1, "ikon": "res://scene/Item/0011OxygenCan/Image_oxygen_can.png", "scene_path": "res://scene/Item/0011OxygenCan/OxygenCan.tscn"},
		],
	},
	{
		"nama": "Oxyfuel",
		"bahan": [
			{"id": "item_0006", "nama": "Bioluminescent Oil", "kuantiti": 1, "ikon": "res://scene/Item/0006BioluminescentOil/Image_32.png", "scene_path": "res://scene/Item/0006BioluminescentOil/0006BioluminescentOil.tscn"},
			{"id": "item_0002", "nama": "Meteorite Ice", "kuantiti": 1, "ikon": "res://scene/Item/0002MeteoriteIce/Image_393.png", "scene_path": "res://scene/Item/0002MeteoriteIce/MeteoriteIce.tscn"},
			{"id": "item_0011", "nama": "Oxygen Can", "kuantiti": 1, "ikon": "res://scene/Item/0011OxygenCan/Image_oxygen_can.png", "scene_path": "res://scene/Item/0011OxygenCan/OxygenCan.tscn"},
		],
		"keluaran": [
			{"id": "item_0046", "nama": "Oxyfuel", "kuantiti": 1, "ikon": "res://scene/Item/0046Oxyfuel/Image_oxyfuel.png", "scene_path": "res://scene/Item/0046Oxyfuel/Oxyfuel.tscn"},
		],
	},
	{
		"nama": "Magnetic Shield",
		"bahan": [
			{"id": "item_0009", "nama": "Steel", "kuantiti": 3, "ikon": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn"},
			{"id": "item_0007", "nama": "Cosmic Scale", "kuantiti": 1, "ikon": "res://scene/Item/0007CosmicScale/Image_176.png", "scene_path": "res://scene/Item/0007CosmicScale/0007CosmicScale.tscn"},
		],
		"keluaran": [
			{"id": "item_0014", "nama": "Magnetic Shield", "kuantiti": 1, "ikon": "res://scene/Item/0014MagneticShield/Image_shield.png", "scene_path": "res://scene/Item/0014MagneticShield/MagneticShield.tscn"},
		],
	},
	{
		"nama": "HP Pill",
		"bahan": [
			{"id": "item_0011", "nama": "Oxygen Can", "kuantiti": 2, "ikon": "res://scene/Item/0011OxygenCan/Image_oxygen_can.png", "scene_path": "res://scene/Item/0011OxygenCan/OxygenCan.tscn"},
			{"id": "item_0015", "nama": "Starlight Honey", "kuantiti": 1, "ikon": "res://scene/Item/0015StarlightHoney/Image_starlight_honey.png", "scene_path": "res://scene/Item/0015StarlightHoney/0015StarlightHoney.tscn"},
		],
		"keluaran": [
			{"id": "item_0013", "nama": "HP Pill", "kuantiti": 1, "ikon": "res://scene/Item/0013HPPill/Image_hp_pill.png", "scene_path": "res://scene/Item/0013HPPill/HPPill.tscn"},
		],
	},
]
const MASA_LEBUR_KITCHEN := 3.0
const MASA_LEBUR_KITCHEN_KADAR := 2.0
const KITCHEN_RESIPI: Array = [
	{
		"nama": "Protein Drink",
		"bahan": [
			{"id": "item_0010", "nama": "Bottle of Water", "kuantiti": 1, "ikon": "res://scene/Item/0010BottleOfWater/Image_water_bottle.png", "scene_path": "res://scene/Item/0010BottleOfWater/BottleOfWater.tscn"},
			{"id": "item_0005", "nama": "Space Fish Fillet", "kuantiti": 1, "ikon": "res://scene/Item/0005SpaceFishFillet/Image_596.png", "scene_path": "res://scene/Item/0005SpaceFishFillet/0005SpaceFishFillet.tscn"},
		],
		"keluaran": [
			{"id": "item_0012", "nama": "Protein Drink", "kuantiti": 1, "ikon": "res://scene/Item/0012ProteinDrink/Image_protein_drink.png", "scene_path": "res://scene/Item/0012ProteinDrink/ProteinDrink.tscn"},
		],
	},
	{
		"nama": "HP Pill",
		"bahan": [
			{"id": "item_0008", "nama": "Husk Slime", "kuantiti": 1, "ikon": "res://scene/Item/0008HuskSlime/Image_husk_slime.png", "scene_path": "res://scene/Item/0008HuskSlime/HuskSlime.tscn"},
			{"id": "item_0007", "nama": "Cosmic Scale", "kuantiti": 1, "ikon": "res://scene/Item/0007CosmicScale/Image_176.png", "scene_path": "res://scene/Item/0007CosmicScale/0007CosmicScale.tscn"},
		],
		"keluaran": [
			{"id": "item_0013", "nama": "HP Pill", "kuantiti": 1, "ikon": "res://scene/Item/0013HPPill/Image_hp_pill.png", "scene_path": "res://scene/Item/0013HPPill/HPPill.tscn"},
		],
	},
	{
		"nama": "Royal Jelly",
		"bahan": [
			{"id": "item_0015", "nama": "Starlight Honey", "kuantiti": 3, "ikon": "res://scene/Item/0015StarlightHoney/Image_starlight_honey.png", "scene_path": "res://scene/Item/0015StarlightHoney/0015StarlightHoney.tscn"},
			{"id": "item_0016", "nama": "Bee Pollen", "kuantiti": 2, "ikon": "res://scene/Item/0016BeePollen/Image_bee_pollen.png", "scene_path": "res://scene/Item/0016BeePollen/0016BeePollen.tscn"},
		],
		"keluaran": [
			{"id": "item_0018", "nama": "Royal Jelly", "kuantiti": 1, "ikon": "res://scene/Item/0018RoyalJelly/Image_royal_jelly.png", "scene_path": "res://scene/Item/0018RoyalJelly/0018RoyalJelly.tscn"},
		],
	},
	{
		"nama": "Starlight Honey",
		"bahan": [
			{"id": "item_0016", "nama": "Bee Pollen", "kuantiti": 2, "ikon": "res://scene/Item/0016BeePollen/Image_bee_pollen.png", "scene_path": "res://scene/Item/0016BeePollen/0016BeePollen.tscn"},
			{"id": "item_0010", "nama": "Bottle of Water", "kuantiti": 1, "ikon": "res://scene/Item/0010BottleOfWater/Image_water_bottle.png", "scene_path": "res://scene/Item/0010BottleOfWater/BottleOfWater.tscn"},
		],
		"keluaran": [
			{"id": "item_0015", "nama": "Starlight Honey", "kuantiti": 1, "ikon": "res://scene/Item/0015StarlightHoney/Image_starlight_honey.png", "scene_path": "res://scene/Item/0015StarlightHoney/0015StarlightHoney.tscn"},
		],
	},
	{
		"nama": "Cooked Fish",
		"bahan": [
			{"id": "item_0005", "nama": "Space Fish Fillet", "kuantiti": 1, "ikon": "res://scene/Item/0005SpaceFishFillet/Image_596.png", "scene_path": "res://scene/Item/0005SpaceFishFillet/0005SpaceFishFillet.tscn"},
		],
		"keluaran": [
			{"id": "item_0034", "nama": "Cooked Fish", "kuantiti": 1, "ikon": "res://scene/Item/0034IkanMasak/Image_ikan_masak.png", "scene_path": "res://scene/Item/0034IkanMasak/0034IkanMasak.tscn"},
		],
	},
	{
		"nama": "Fish Soup",
		"bahan": [
			{"id": "item_0005", "nama": "Space Fish Fillet", "kuantiti": 1, "ikon": "res://scene/Item/0005SpaceFishFillet/Image_596.png", "scene_path": "res://scene/Item/0005SpaceFishFillet/0005SpaceFishFillet.tscn"},
			{"id": "item_0010", "nama": "Bottle of Water", "kuantiti": 1, "ikon": "res://scene/Item/0010BottleOfWater/Image_water_bottle.png", "scene_path": "res://scene/Item/0010BottleOfWater/BottleOfWater.tscn"},
		],
		"keluaran": [
			{"id": "item_0035", "nama": "Fish Soup", "kuantiti": 1, "ikon": "res://scene/Item/0035FishSoup/Image_fish_soup.png", "scene_path": "res://scene/Item/0035FishSoup/0035FishSoup.tscn"},
		],
	},
]

func _smelter_kosong() -> Dictionary:
	return {"resipi": 0, "kuantiti": 1, "sedang": false, "berhenti": false, "baki": 0, "jumlah": 0, "unit_selesai": 0, "masa": 0.0, "hasil": []}

## Indeks resipi mesti tepat. Jangan clamp ke resipi terakhir: indeks tidak sah
## dahulu menjadi Basic EVA Jetpack (index 8) secara senyap.
func _fabricator_resipi_sah(indeks: int) -> int:
	if indeks < 0 or indeks >= FABRICATOR_RESIPI.size():
		return -1
	return indeks


func _kitchen_resipi_sah(indeks: int) -> int:
	return clampi(indeks, 0, KITCHEN_RESIPI.size() - 1)

func _smelter_resipi_sah(indeks: int) -> int:
	return clampi(indeks, 0, SMELTER_RESIPI.size() - 1)

func _bilangan_jumlah(keadaan: Dictionary, id_item: String) -> int:
	var jumlah := 0
	for e in keadaan.get("hasil", []):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			jumlah += int(e.get("kuantiti", 0))
	return jumlah

func _stok_inventori(email: String, id_item: String) -> int:
	var jumlah := 0
	for e in _konteks_inventori_email(email):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			jumlah += int(e.get("kuantiti", 0))
	return jumlah

func _ada_ruang_untuk(keadaan: Dictionary, senarai: Array) -> bool:
	var hasil: Array = keadaan.get("hasil", [])
	var jenis_stack: Array = []
	for e in hasil:
		var id_e := str(e.get("id", ""))
		if boleh_stack_item(id_e):
			jenis_stack.append(id_e)
	var jumlah_entri: int = hasil.size()
	for d in senarai:
		var id := str(d.get("id", ""))
		var banyak: int = maxi(1, int(d.get("kuantiti", 1)))
		if not boleh_stack_item(id):
			jumlah_entri += banyak
			if jumlah_entri > SAIZ_SLOT_SMELTER:
				return false
			continue
		if id in jenis_stack:
			continue
		if jumlah_entri >= SAIZ_SLOT_SMELTER:
			return false
		jenis_stack.append(id)
		jumlah_entri += 1
	return true

func _tolak_bahan_inventori(email: String, id_item: String, jumlah: int) -> bool:
	if jumlah <= 0:
		return true
	if _stok_inventori(email, id_item) < jumlah:
		return false
	var senarai: Array = _konteks_inventori_email(email)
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
	return true

## Had unit ikut kapasiti kotak output yang tinggal (sama seperti SP
## _maks_unit_ikut_ruang). Bahan dan hasil stack kongsi satu slot setiap
## jenis; hasil non-stack perlukan satu slot setiap unit.
func _maks_unit_ruang(keadaan: Dictionary, resipi: Dictionary, maks_bahan: int) -> int:
	if maks_bahan <= 0:
		return 0
	var kapasiti: int = SAIZ_SLOT_SMELTER
	var hasil: Array = keadaan.get("hasil", [])
	var entri: int = hasil.size()
	var id_stack: Array = []
	for e in hasil:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var id_e := str(e.get("id", ""))
		if boleh_stack_item(id_e) and not id_stack.has(id_e):
			id_stack.append(id_e)
	for b in resipi.get("bahan", []):
		var id_b := str(b.get("id", ""))
		var banyak_b := maxi(1, int(b.get("kuantiti", 1)))
		if boleh_stack_item(id_b):
			if not id_stack.has(id_b):
				id_stack.append(id_b)
				entri += 1
		else:
			entri += banyak_b
	var entri_hasil_nonstack: int = 0
	for produk in resipi.get("keluaran", []):
		var id_p := str(produk.get("id", ""))
		var banyak_p := maxi(1, int(produk.get("kuantiti", 1)))
		if boleh_stack_item(id_p):
			if not id_stack.has(id_p):
				id_stack.append(id_p)
				entri += 1
		else:
			entri_hasil_nonstack += banyak_p
	if entri > kapasiti:
		return 0
	if entri_hasil_nonstack > 0:
		return clampi((kapasiti - entri) / entri_hasil_nonstack, 0, maks_bahan)
	return maks_bahan

func _masukkan_hasil_smelter(keadaan: Dictionary, produk: Dictionary) -> bool:
	var id := str(produk.get("id", ""))
	if id == "":
		return false
	var banyak: int = maxi(1, int(produk.get("kuantiti", 1)))
	var sekarang: float = Time.get_unix_time_from_system()
	var hasil: Array = keadaan.get("hasil", [])
	if not boleh_stack_item(id):
		if hasil.size() + banyak > SAIZ_SLOT_SMELTER:
			return false
		for i in banyak:
			var satu := {"id": id, "nama": str(produk.get("nama", "Item")), "ikon": str(produk.get("ikon", "")), "scene_path": str(produk.get("scene_path", "")), "kuantiti": 1}
			DurabilityRef.siapkan(satu)
			hasil.append(satu)
		keadaan["hasil"] = hasil
		return true
	for e in hasil:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			e["kuantiti"] = int(e.get("kuantiti", 0)) + banyak
			StatusPemainRef.tambah_tamat(e, banyak, [], sekarang, true)
			return true
	if hasil.size() >= SAIZ_SLOT_SMELTER:
		return false
	var entri := {"id": id, "nama": str(produk.get("nama", "Item")), "ikon": str(produk.get("ikon", "")), "scene_path": str(produk.get("scene_path", "")), "kuantiti": banyak}
	DurabilityRef.siapkan(entri)
	StatusPemainRef.tambah_tamat(entri, banyak, [], sekarang, true)
	hasil.append(entri)
	keadaan["hasil"] = hasil
	return true

func _tolak_bahan_satu_unit_smelter(keadaan: Dictionary, resipi: Dictionary) -> bool:
	for b in resipi.get("bahan", []):
		if _bilangan_jumlah(keadaan, str(b.get("id", ""))) < int(b.get("kuantiti", 1)):
			return false
	var hasil: Array = keadaan.get("hasil", [])
	for b in resipi.get("bahan", []):
		var id := str(b.get("id", ""))
		var perlu := int(b.get("kuantiti", 1))
		for i in range(hasil.size() - 1, -1, -1):
			var e = hasil[i]
			if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != id:
				continue
			var baki := int(e.get("kuantiti", 0)) - perlu
			if baki > 0:
				e["kuantiti"] = baki
				StatusPemainRef.potong_tamat(e, perlu)
			else:
				hasil.remove_at(i)
			break
	keadaan["hasil"] = hasil
	return true

func _mula_unit_fabricator(keadaan: Dictionary) -> bool:
	var indeks: int = _fabricator_resipi_sah(int(keadaan.get("resipi", 0)))
	if indeks < 0:
		return false
	var resipi: Dictionary = FABRICATOR_RESIPI[indeks]
	if not _ada_ruang_untuk(keadaan, resipi.get("keluaran", [])):
		return false
	if not _tolak_bahan_satu_unit_smelter(keadaan, resipi):
		return false
	keadaan["sedang"] = true
	keadaan["masa"] = 0.0
	return true

func _mula_unit_smelter(keadaan: Dictionary) -> bool:
	var resipi: Dictionary = SMELTER_RESIPI[_smelter_resipi_sah(int(keadaan.get("resipi", 0)))]
	if not _ada_ruang_untuk(keadaan, resipi.get("keluaran", [])):
		return false
	if not _tolak_bahan_satu_unit_smelter(keadaan, resipi):
		return false
	keadaan["sedang"] = true
	keadaan["masa"] = 0.0
	return true

func _mula_unit_kitchen(keadaan: Dictionary) -> bool:
	var resipi: Dictionary = KITCHEN_RESIPI[_kitchen_resipi_sah(int(keadaan.get("resipi", 0)))]
	if not _ada_ruang_untuk(keadaan, resipi.get("keluaran", [])):
		return false
	if not _tolak_bahan_satu_unit_smelter(keadaan, resipi):
		return false
	keadaan["sedang"] = true
	keadaan["masa"] = 0.0
	return true

func _dur_resipi_untuk(id_item: String) -> Dictionary:
	var r: Dictionary = DurabilityRef.cari_resipi(FABRICATOR_RESIPI, id_item)
	if r.is_empty():
		r = DurabilityRef.cari_resipi(SMELTER_RESIPI, id_item)
	return r

## Hook Fabricator untuk repair/scrap item (ditindih dalam server_fabricator.gd).
func _dur_fabricator_di(_pos: Vector2) -> Dictionary:
	return {}

func _dur_fabricator_tambah_output(_keadaan: Dictionary, _produk: Dictionary) -> bool:
	return false

func _dur_fabricator_simpan() -> void:
	pass

func _dur_fabricator_hantar_state(_keadaan: Dictionary) -> void:
	pass

## Hook bunyi siap Repair/Scrap Fabricator (ditindih dalam server_fabricator.gd).
func _bunyi_siap_fabricator(_pos: Vector2) -> void:
	pass

## Repair / scrap item di server guna formula kongsi Durability.gd.
## Hanya sah dari Fabricator; hasil scrap masuk slot output kongsi Fabricator.
func _dur_repair_scrap(id: int, data: Dictionary, mod: String) -> void:
	if not _klien.has(id):
		return
	var email := _email_klien(id)
	if email == "":
		return
	if not data.has("x") or not data.has("y"):
		_hantar_inventori(id)
		return
	var pos_fab := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var fab_state: Dictionary = _dur_fabricator_di(pos_fab)
	if fab_state.is_empty():
		_hantar_inventori(id)
		return
	var klien: Dictionary = _klien[id]
	var id_item := str(data.get("id", ""))
	var resipi: Dictionary = _dur_resipi_untuk(id_item)
	if resipi.is_empty() or not DurabilityRef.ada(id_item):
		_hantar_inventori(id)
		return
	var sumber := str(data.get("sumber", "pemain"))
	var dura_req: int = int(data.get("durability", -1))
	var uid_req := str(data.get("uid", ""))
	if mod == "repair":
		var dur: int = -1
		if sumber == "dipakai":
			var jenis := str(data.get("jenis", ""))
			var slot := str(data.get("slot", ""))
			var peta_uid_eq = klien.get("peralatan_uid" if jenis == "aurora" else "tool_weapon_uid", {})
			if uid_req != "" and typeof(peta_uid_eq) == TYPE_DICTIONARY:
				var u_slot_eq := str((peta_uid_eq as Dictionary).get(slot, ""))
				if u_slot_eq != "" and u_slot_eq != uid_req:
					_hantar_inventori(id)
					return
			if jenis == "aurora":
				var peta_a = klien.get("peralatan_dura", {})
				if typeof(peta_a) == TYPE_DICTIONARY:
					dur = int((peta_a as Dictionary).get(slot, DurabilityRef.MAX))
			elif jenis == "senjata":
				var peta_tw = klien.get("tool_weapon_dura", {})
				if typeof(peta_tw) == TYPE_DICTIONARY:
					dur = int((peta_tw as Dictionary).get(slot, DurabilityRef.MAX))
			var maks_eq: int = DurabilityRef.MAX
			if jenis == "senjata":
				var tw_r = klien.get("tool_weapon", {})
				var id_r: String = str((tw_r as Dictionary).get(slot, "")) if typeof(tw_r) == TYPE_DICTIONARY else ""
				var up_r = klien.get("tool_weapon_upgrade", {})
				maks_eq = GunUpgradeRef.maks_dura_untuk(id_r, (up_r as Dictionary).get(slot, {}) if typeof(up_r) == TYPE_DICTIONARY else {})
			if dur < 0 or dur >= maks_eq:
				_hantar_inventori(id)
				return
			var f_rep_srv: float = clampf(_skill_darab_email(email, "salvage_efficiency") / maxf(1.0, _skill_darab_email(email, "mechanic_repair")), 0.1, 1.0)
			var kos: Array = DurabilityRef.kos_repair(resipi, dur, f_rep_srv)
			for b in kos:
				if _inventori_bilangan(email, str(b.get("id", ""))) < int(b.get("kuantiti", 1)):
					_hantar_inventori(id)
					return
			for b in kos:
				_tolak_bahan_inventori(email, str(b.get("id", "")), int(b.get("kuantiti", 1)))
			if jenis == "aurora":
				var peta_a2: Dictionary = klien.get("peralatan_dura", {})
				if typeof(peta_a2) == TYPE_DICTIONARY:
					peta_a2[slot] = DurabilityRef.MAX
					klien["peralatan_dura"] = peta_a2
			elif jenis == "senjata":
				var peta_tw2: Dictionary = klien.get("tool_weapon_dura", {})
				if typeof(peta_tw2) == TYPE_DICTIONARY:
					var tw_eq = klien.get("tool_weapon", {})
					var id_eq: String = str((tw_eq as Dictionary).get(slot, "")) if typeof(tw_eq) == TYPE_DICTIONARY else ""
					var peta_upg_eq = klien.get("tool_weapon_upgrade", {})
					var upg_eq = (peta_upg_eq as Dictionary).get(slot, {}) if typeof(peta_upg_eq) == TYPE_DICTIONARY else {}
					peta_tw2[slot] = GunUpgradeRef.maks_dura_untuk(id_eq, upg_eq)
					klien["tool_weapon_dura"] = peta_tw2
			klien["equip_rev"] = int(klien.get("equip_rev", 0)) + 1
			_klien[id] = klien
			_kotor = true
			_hantar_inventori(id)
			_hantar_equip_dura(id)
			_skill_catat_klien(id, "salvage", 1)
			_skill_catat_klien(id, "machine", 1)
			_bunyi_siap_fabricator(pos_fab)
			return
		var senarai: Array = _konteks_inventori_email(email)
		DurabilityRef.pastikan_uid_senarai(senarai)
		var indeks := -1
		for i in senarai.size():
			if typeof(senarai[i]) != TYPE_DICTIONARY or str(senarai[i].get("id", "")) != id_item:
				continue
			if uid_req != "":
				if DurabilityRef.uid(senarai[i]) != uid_req:
					continue
			elif dura_req >= 0 and DurabilityRef.nilai(senarai[i]) != dura_req:
				continue
			if DurabilityRef.nilai(senarai[i]) < DurabilityRef.maks(senarai[i]):
				indeks = i
				break
		if indeks < 0:
			_hantar_inventori(id)
			return
		var uid_target: String = DurabilityRef.uid(senarai[indeks])
		dur = DurabilityRef.nilai(senarai[indeks])
		var kos2: Array = DurabilityRef.kos_repair(resipi, dur)
		for b2 in kos2:
			if _inventori_bilangan(email, str(b2.get("id", ""))) < int(b2.get("kuantiti", 1)):
				_hantar_inventori(id)
				return
		for b2 in kos2:
			_tolak_bahan_inventori(email, str(b2.get("id", "")), int(b2.get("kuantiti", 1)))
		var senarai2: Array = _konteks_inventori_email(email)
		DurabilityRef.pastikan_uid_senarai(senarai2)
		for e in senarai2:
			if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item and DurabilityRef.nilai(e) < DurabilityRef.maks(e):
				if uid_target != "":
					if DurabilityRef.uid(e) != uid_target:
						continue
				elif dura_req >= 0 and DurabilityRef.nilai(e) != dura_req:
					continue
				DurabilityRef.set_nilai(e, DurabilityRef.maks(e))
				break
		_inventori_klien[email] = senarai2
		_inventori_kotor = true
		_simpan_inventori()
		_hantar_inventori(id)
		_skill_catat_klien(id, "salvage", 1)
		_skill_catat_klien(id, "machine", 1)
		_bunyi_siap_fabricator(pos_fab)
		return
	# Scrap: hanya inventori pemain; item dipilih ikut durability.
	# Hasil masuk slot output kongsi Fabricator, bukan inventori pemain.
	var senarai_s: Array = _konteks_inventori_email(email)
	DurabilityRef.pastikan_uid_senarai(senarai_s)
	var idx_s := -1
	for i in senarai_s.size():
		if typeof(senarai_s[i]) != TYPE_DICTIONARY or str(senarai_s[i].get("id", "")) != id_item:
			continue
		if uid_req != "":
			if DurabilityRef.uid(senarai_s[i]) != uid_req:
				continue
		elif dura_req >= 0 and DurabilityRef.nilai(senarai_s[i]) != dura_req:
			continue
		if str(senarai_s[i].get("sumber", "pemain")) == "dipakai":
			continue
		idx_s = i
		break
	if idx_s < 0:
		_hantar_inventori(id)
		return
	var dur_s: int = DurabilityRef.nilai(senarai_s[idx_s])
	var hasil: Array = DurabilityRef.hasil_scrap(resipi, dur_s,
		_skill_darab_email(email, "salvage_efficiency"),
		_skill_nilai_email(email, "salvage_recovery"), randf())
	if not _ada_ruang_untuk(fab_state, hasil):
		_hantar_inventori(id)
		return
	var e_s: Dictionary = senarai_s[idx_s]
	var ada_s: int = int(e_s.get("kuantiti", 1))
	if not boleh_stack_item(id_item) or DurabilityRef.ada(id_item):
		senarai_s.remove_at(idx_s)
	elif ada_s > 1:
		e_s["kuantiti"] = ada_s - 1
	else:
		senarai_s.remove_at(idx_s)
	_inventori_klien[email] = senarai_s
	_inventori_kotor = true
	_simpan_inventori()
	for b3 in hasil:
		if typeof(b3) != TYPE_DICTIONARY:
			continue
		_dur_fabricator_tambah_output(fab_state, {
			"id": str(b3.get("id", "")),
			"nama": str(b3.get("nama", "Item")),
			"ikon": str(b3.get("ikon", "")),
			"scene_path": "",
			"kuantiti": maxi(1, int(b3.get("kuantiti", 1))),
		})
	_dur_fabricator_simpan()
	_dur_fabricator_hantar_state(fab_state)
	_hantar_inventori(id)
	_skill_catat_klien(id, "salvage", 1)
	_skill_catat_klien(id, "machine", 1)
	_bunyi_siap_fabricator(pos_fab)

