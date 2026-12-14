extends "res://scene/level_3/build_system/smelter/smelter_actual.gd"

## Meja dapur. UI dan logik craft sama seperti Smelter: bahan dipindah ke kotak
## output dahulu, 4 kad setiap halaman, bar kemajuan per unit, Cancel yang
## siapkan unit semasa dahulu, dan 10 kotak output. Beza hanya senarai resipi.
## Menu ini tiada bahagian description.

const ID_PROTEIN := "item_0012"
const LALUAN_PROTEIN := "res://scene/Item/0012ProteinDrink/ProteinDrink.tscn"
const IKON_PROTEIN := "res://scene/Item/0012ProteinDrink/Image_protein_drink.png"
const LALUAN_FILLET := "res://scene/Item/0005SpaceFishFillet/Image_596.png"
const LALUAN_SLIME := "res://scene/Item/0008HuskSlime/Image_husk_slime.png"
const LALUAN_SCALE_IMG := "res://scene/Item/0007CosmicScale/Image_176.png"
const IKON_POLEN := "res://scene/Item/0016BeePollen/Image_bee_pollen.png"
const LALUAN_POLEN := "res://scene/Item/0016BeePollen/0016BeePollen.tscn"
const IKON_JELI := "res://scene/Item/0018RoyalJelly/Image_royal_jelly.png"
const LALUAN_JELI := "res://scene/Item/0018RoyalJelly/0018RoyalJelly.tscn"


func _ready() -> void:
	nama_stesen = "Kitchen"
	power_required = 200.0
	# Resipi dapur: semua guna barang yang sudah ada dalam projek.
	senarai_resipi = [
		{
			"nama": "Protein Drink",
			"bahan": [
				{"id": "item_0010", "nama": "Bottle of Water", "kuantiti": 1, "ikon": IKON_AIR},
				{"id": "item_0005", "nama": "Space Fish Fillet", "kuantiti": 1, "ikon": LALUAN_FILLET},
			],
			"keluaran": [
				{"id": ID_PROTEIN, "nama": "Protein Drink", "kuantiti": 1, "ikon": IKON_PROTEIN, "scene_path": LALUAN_PROTEIN},
			],
		},
		{
			"nama": "HP Pill",
			"bahan": [
				{"id": "item_0008", "nama": "Husk Slime", "kuantiti": 1, "ikon": LALUAN_SLIME},
				{"id": "item_0007", "nama": "Cosmic Scale", "kuantiti": 1, "ikon": LALUAN_SCALE_IMG},
			],
			"keluaran": [
				{"id": ID_PIL, "nama": "HP Pill", "kuantiti": 1, "ikon": IKON_PIL, "scene_path": LALUAN_PIL},
			],
		},
		{
			"nama": "Royal Jelly",
			"bahan": [
				{"id": "item_0015", "nama": "Starlight Honey", "kuantiti": 3, "ikon": IKON_MADU},
				{"id": "item_0016", "nama": "Bee Pollen", "kuantiti": 2, "ikon": IKON_POLEN},
			],
			"keluaran": [
				{"id": "item_0018", "nama": "Royal Jelly", "kuantiti": 1, "ikon": IKON_JELI, "scene_path": LALUAN_JELI},
			],
		},
		{
			"nama": "Starlight Honey",
			"bahan": [
				{"id": "item_0016", "nama": "Bee Pollen", "kuantiti": 2, "ikon": IKON_POLEN},
				{"id": "item_0010", "nama": "Bottle of Water", "kuantiti": 1, "ikon": IKON_AIR},
			],
			"keluaran": [
				{"id": "item_0015", "nama": "Starlight Honey", "kuantiti": 1, "ikon": IKON_MADU, "scene_path": LALUAN_MADU},
			],
		},
	]
	super()


# Fail simpan lama guna kunci "dapur_...". Bawa masuk ke kunci asas supaya
# kerja yang belum siap tidak hilang selepas kemas kini.
func pakai_data_simpanan_tambahan(data: Dictionary) -> void:
	for pasangan in [
		["dapur_hasil", "smelter_hasil"],
		["dapur_baki_batch", "smelter_baki_batch"],
		["dapur_jumlah_batch", "smelter_jumlah_batch"],
		["dapur_unit_selesai", "smelter_unit_selesai"],
		["dapur_masa_berlalu", "smelter_masa_berlalu"],
	]:
		if data.has(pasangan[0]) and not data.has(pasangan[1]):
			data[pasangan[1]] = data[pasangan[0]]
	super(data)


# Kos bina ikut KitchenTable_Preview.tscn: 1 Meteorite Ice + 3 Basic Iron Ore.
func kos_bina() -> Array:
	return [
		{"id": "item_0002", "nama": "Meteorite Ice", "ikon": load("res://scene/Item/0002MeteoriteIce/Image_393.png"), "scene_path": "res://scene/Item/0002MeteoriteIce/MeteoriteIce.tscn", "diperlukan": 1},
		{"id": "item_0001", "nama": "Basic Iron Ore", "ikon": load("res://scene/Item/0001BasicIronOre/Image_959.png"), "scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn", "diperlukan": 3},
	]
