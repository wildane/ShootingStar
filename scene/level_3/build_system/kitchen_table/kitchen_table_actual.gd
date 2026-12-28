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
const ID_IKAN_MASAK := "item_0034"
const IKON_IKAN_MASAK := "res://scene/Item/0034IkanMasak/Image_ikan_masak.png"
const LALUAN_IKAN_MASAK := "res://scene/Item/0034IkanMasak/0034IkanMasak.tscn"
const ID_SUP_IKAN := "item_0035"
const IKON_SUP_IKAN := "res://scene/Item/0035FishSoup/Image_fish_soup.png"
const LALUAN_SUP_IKAN := "res://scene/Item/0035FishSoup/0035FishSoup.tscn"


func _ready() -> void:
	nama_stesen = "Kitchen"
	add_to_group("Kitchen")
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
		{
			"nama": "Cooked Fish",
			"bahan": [
				{"id": "item_0005", "nama": "Space Fish Fillet", "kuantiti": 1, "ikon": LALUAN_FILLET},
			],
			"keluaran": [
				{"id": ID_IKAN_MASAK, "nama": "Cooked Fish", "kuantiti": 1, "ikon": IKON_IKAN_MASAK, "scene_path": LALUAN_IKAN_MASAK},
			],
		},
		{
			"nama": "Fish Soup",
			"bahan": [
				{"id": "item_0005", "nama": "Space Fish Fillet", "kuantiti": 1, "ikon": LALUAN_FILLET},
				{"id": "item_0010", "nama": "Bottle of Water", "kuantiti": 1, "ikon": IKON_AIR},
			],
			"keluaran": [
				{"id": ID_SUP_IKAN, "nama": "Fish Soup", "kuantiti": 1, "ikon": IKON_SUP_IKAN, "scene_path": LALUAN_SUP_IKAN},
			],
		},
	]
	super()


## Kitchen ada 6 kad resipi (5 kad sedia ada + kad Fish Soup).
## Hook bunyi khusus Kitchen sahaja. Perabot lain kekal bunyi asal.
func _bunyi_menu_dibuka() -> void:
	Sfx.mainkan_perabot_buka()

func _bunyi_menu_ditutup() -> void:
	Sfx.mainkan_perabot_tutup()

func _bunyi_menu_ditutup_tambahan() -> void:
	Sfx.mainkan_perabot_tutup()

func _bunyi_halaman_ditukar() -> void:
	Sfx.mainkan_perabot_halaman()

## Loop proses Kitchen: WAV penuh 3.0 saat (sama dengan MASA_LEBUR).
## Unit baharu dalam batch yang sama memulakan semula gelung dari awal.
var _unit_bunyi_terakhir: int = -1

func _kemas_bunyi_craft() -> void:
	var patut: bool = menu_ui != null and menu_ui.visible and sedang_lebur \
		and not _berhenti_selepas_unit
	if patut:
		var ulang: bool = _unit_bunyi_terakhir >= 0 \
			and _unit_selesai != _unit_bunyi_terakhir
		Sfx.mula_perabot_proses(self, ulang)
		_unit_bunyi_terakhir = _unit_selesai
	else:
		Sfx.henti_perabot_proses(self)
		_unit_bunyi_terakhir = -1

func _exit_tree() -> void:
	Sfx.henti_perabot_proses(self)
	super()

func _senarai_nama_kad() -> Array:
	return ["KadSteel", "KadAir", "KadShield", "KadPil", "KadIkan", "KadSup"]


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
# Sumber tunggal: server multiplayer juga guna fungsi statik ini.
static func kos_bina_data() -> Array:
	return [
		{"id": "item_0002", "nama": "Meteorite Ice", "ikon_path": "res://scene/Item/0002MeteoriteIce/Image_393.png", "scene_path": "res://scene/Item/0002MeteoriteIce/MeteoriteIce.tscn", "jumlah": 1},
		{"id": "item_0001", "nama": "Basic Iron Ore", "ikon_path": "res://scene/Item/0001BasicIronOre/Image_959.png", "scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn", "jumlah": 3},
	]

func kos_bina() -> Array:
	var hasil: Array = []
	for d in kos_bina_data():
		hasil.append({
			"id": str(d["id"]),
			"nama": str(d["nama"]),
			"ikon": load(str(d["ikon_path"])),
			"scene_path": str(d["scene_path"]),
			"diperlukan": int(d["jumlah"]),
		})
	return hasil


func _hantar_tindakan(badan: Dictionary) -> void:
	var data := {"type": "kitchen_aksi"}
	var niat: Dictionary = _niat_tempahan()
	data["resipi"] = int(niat.get("resipi", _resipi_server))
	data["kuantiti"] = int(niat.get("kuantiti", _kuantiti_server))
	if bool(get_meta("server_spawned", false)):
		data["x"] = global_position.x
		data["y"] = global_position.y
	for k in badan.keys():
		data[k] = badan[k]
	NetworkManager.send(data)


func _roboh_sekarang() -> void:
	if NetworkManager.aktif and not NetworkManager.mod_server and bool(get_meta("server_spawned", false)):
		NetworkManager.send({"type": "kitchen_demolish", "x": global_position.x, "y": global_position.y})
		return
	super()
