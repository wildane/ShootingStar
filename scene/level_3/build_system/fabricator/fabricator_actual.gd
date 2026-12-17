extends "res://scene/level_3/build_system/smelter/smelter_actual.gd"

## Fabrikator. UI dan logik craft sama seperti Smelter: bahan dipindah ke kotak
## output dahulu, 4 kad setiap halaman, bar kemajuan per unit, Cancel yang
## siapkan unit semasa dahulu, dan 10 kotak output. Menu ini tiada bahagian
## description. Beza hanya senarai resipi.

@export var boleh_craft_drone: bool = false

const IKON_DRON: String = "res://scene/WeaponAttachment/Drone/Image_836.png"
const LALUAN_DRON_RINGAN: String = "res://scene/WeaponAttachment/Drone/item/DroneRinganItem.tscn"
const LALUAN_DRON_SEDERHANA: String = "res://scene/WeaponAttachment/Drone/item/DroneSederhanaItem.tscn"
const LALUAN_DRON_BERAT: String = "res://scene/WeaponAttachment/Drone/item/DroneBeratItem.tscn"
const IKON_SILIKA := "res://scene/Item/0003RawSilica/Image_495.png"
const LALUAN_SLIME := "res://scene/Item/0008HuskSlime/Image_husk_slime.png"


func _ready() -> void:
	nama_stesen = "Fabricator"
	power_required = 20.0
	# Resipi fabrikasi: dron dan Magnetic Shield daripada barang sedia ada.
	senarai_resipi = [
		{
			"nama": "Light Drone",
			"bahan": [
				{"id": "item_0001", "nama": "Basic Iron Ore", "kuantiti": 5, "ikon": LALUAN_BESI},
			],
			"keluaran": [
				{"id": "drone_ringan", "nama": "Light Drone", "kuantiti": 1, "ikon": IKON_DRON, "scene_path": LALUAN_DRON_RINGAN},
			],
		},
		{
			"nama": "Medium Drone",
			"bahan": [
				{"id": "item_0001", "nama": "Basic Iron Ore", "kuantiti": 8, "ikon": LALUAN_BESI},
				{"id": "item_0003", "nama": "Raw Silica", "kuantiti": 3, "ikon": IKON_SILIKA},
			],
			"keluaran": [
				{"id": "drone_sederhana", "nama": "Medium Drone", "kuantiti": 1, "ikon": IKON_DRON, "scene_path": LALUAN_DRON_SEDERHANA},
			],
		},
		{
			"nama": "Heavy Drone",
			"bahan": [
				{"id": "item_0001", "nama": "Basic Iron Ore", "kuantiti": 12, "ikon": LALUAN_BESI},
				{"id": "item_0003", "nama": "Raw Silica", "kuantiti": 5, "ikon": IKON_SILIKA},
			],
			"keluaran": [
				{"id": "drone_berat", "nama": "Heavy Drone", "kuantiti": 1, "ikon": IKON_DRON, "scene_path": LALUAN_DRON_BERAT},
			],
		},
		{
			"nama": "Magnetic Shield",
			"bahan": [
				{"id": "item_0007", "nama": "Cosmic Scale", "kuantiti": 1, "ikon": IKON_SKALA},
				{"id": "item_0009", "nama": "Steel", "kuantiti": 2, "ikon": IKON_STEEL},
			],
			"keluaran": [
				{"id": ID_SHIELD, "nama": "Magnetic Shield", "kuantiti": 1, "ikon": IKON_SHIELD, "scene_path": LALUAN_SHIELD},
			],
		},
	]
	super()


# Fail simpan lama guna kunci "fabrikator_...". Bawa masuk ke kunci asas.
func pakai_data_simpanan_tambahan(data: Dictionary) -> void:
	for pasangan in [
		["fabrikator_hasil", "smelter_hasil"],
		["fabrikator_baki_batch", "smelter_baki_batch"],
		["fabrikator_jumlah_batch", "smelter_jumlah_batch"],
		["fabrikator_unit_selesai", "smelter_unit_selesai"],
		["fabrikator_masa_berlalu", "smelter_masa_berlalu"],
	]:
		if data.has(pasangan[0]) and not data.has(pasangan[1]):
			data[pasangan[1]] = data[pasangan[0]]
	super(data)


# Kos bina ikut Fabricator_Preview.tscn: 5 Basic Iron Ore.
# Sumber tunggal: server multiplayer juga guna fungsi statik ini.
static func kos_bina_data() -> Array:
	return [
		{"id": "item_0001", "nama": "Basic Iron Ore", "ikon_path": "res://scene/Item/0001BasicIronOre/Image_959.png", "scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn", "jumlah": 5},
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
	var data := {"type": "fabricator_aksi"}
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
		NetworkManager.send({"type": "fabricator_demolish", "x": global_position.x, "y": global_position.y})
		return
	super()
