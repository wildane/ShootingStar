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
const ID_PISTOL := "item_0043"
const IKON_PISTOL := "res://scene/Item/0043Pistol/Image_pistol.png"
const LALUAN_PISTOL := "res://scene/Item/0043Pistol/0043Pistol.tscn"
const ID_PICKAXE := "item_0044"
const IKON_PICKAXE := "res://scene/Item/0044Pickaxe/Image_pickaxe.png"
const LALUAN_PICKAXE := "res://scene/Item/0044Pickaxe/0044Pickaxe.tscn"
const ID_DRILL := "item_0045"
const IKON_DRILL := "res://scene/Item/0045Drill/Image_drill.png"
const LALUAN_DRILL := "res://scene/Item/0045Drill/0045Drill.tscn"
const ID_OXYGEN := "item_0011"
const IKON_OXYGEN := "res://scene/Item/0011OxygenCan/Image_oxygen_can.png"
const ID_SILICA := "item_0003"


func _ready() -> void:
	nama_stesen = "Fabricator"
	power_required = 20.0
	# Resipi fabrikasi: dron dan Magnetic Shield daripada barang sedia ada.
	senarai_resipi = [
		{
			"nama": "Mk I Combat Drone",
			"bahan": [
				{"id": "item_0001", "nama": "Basic Iron Ore", "kuantiti": 5, "ikon": LALUAN_BESI},
			],
			"keluaran": [
				{"id": "drone_ringan", "nama": "Mk I Combat Drone", "kuantiti": 1, "ikon": IKON_DRON, "scene_path": LALUAN_DRON_RINGAN},
			],
		},
		{
			"nama": "Mk II Combat Drone",
			"bahan": [
				{"id": "item_0001", "nama": "Basic Iron Ore", "kuantiti": 8, "ikon": LALUAN_BESI},
				{"id": "item_0003", "nama": "Raw Silica", "kuantiti": 3, "ikon": IKON_SILIKA},
			],
			"keluaran": [
				{"id": "drone_sederhana", "nama": "Mk II Combat Drone", "kuantiti": 1, "ikon": IKON_DRON, "scene_path": LALUAN_DRON_SEDERHANA},
			],
		},
		{
			"nama": "Mk III Combat Drone",
			"bahan": [
				{"id": "item_0001", "nama": "Basic Iron Ore", "kuantiti": 12, "ikon": LALUAN_BESI},
				{"id": "item_0003", "nama": "Raw Silica", "kuantiti": 5, "ikon": IKON_SILIKA},
			],
			"keluaran": [
				{"id": "drone_berat", "nama": "Mk III Combat Drone", "kuantiti": 1, "ikon": IKON_DRON, "scene_path": LALUAN_DRON_BERAT},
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
	# Resipi item Aurora: 1 Steel setiap satu; Suit + Oxygen Can, Helmet + Raw Silica.
	for resipi_aurora in _resipi_aurora():
		senarai_resipi.append(resipi_aurora)
	# Pistol: 1 Steel sahaja. Diletak selepas Aurora supaya indeks resipi
	# sepadan dengan FABRICATOR_RESIPI di server MP.
	senarai_resipi.append({
		"nama": "Basic EVA Blaster",
		"bahan": [
			{"id": ID_STEEL, "nama": "Steel", "kuantiti": 1, "ikon": IKON_STEEL},
		],
		"keluaran": [
			{"id": ID_PISTOL, "nama": "Basic EVA Blaster", "kuantiti": 1, "ikon": IKON_PISTOL, "scene_path": LALUAN_PISTOL},
		],
	})
	# Pickaxe dan Drill: 1 Steel setiap satu, indeks sepadan server MP.
	senarai_resipi.append({
		"nama": "Pickaxe",
		"bahan": [
			{"id": ID_STEEL, "nama": "Steel", "kuantiti": 1, "ikon": IKON_STEEL},
		],
		"keluaran": [
			{"id": ID_PICKAXE, "nama": "Pickaxe", "kuantiti": 1, "ikon": IKON_PICKAXE, "scene_path": LALUAN_PICKAXE},
		],
	})
	senarai_resipi.append({
		"nama": "Drill",
		"bahan": [
			{"id": ID_STEEL, "nama": "Steel", "kuantiti": 1, "ikon": IKON_STEEL},
		],
		"keluaran": [
			{"id": ID_DRILL, "nama": "Drill", "kuantiti": 1, "ikon": IKON_DRILL, "scene_path": LALUAN_DRILL},
		],
	})
	# Fail scene hanya ada 4 kad asas (KadSteel..KadPil). Klon kad untuk
	# setiap resipi Aurora dan Pistol sebelum menu craft dibina dalam super().
	_sediakan_kad_aurora()
	super()
	_susun_baris_bawah()


## Susun baris aksi baharu (Scrap | < 1/2 > | Repair) di atas grid output,
## dengan Scrap di kiri, pager di tengah dan Repair di kanan. Baris bawah
## kekal Close (kiri) dan Back/Demolish (kanan) sahaja. Saiz butang, panel
## dan senarai tidak berubah; senarai item mengisi ruang menegak sedia ada.
func _susun_baris_bawah() -> void:
	if menu_ui == null:
		return
	var vbox := menu_ui.get_node_or_null("VBoxContainer") as VBoxContainer
	var baris := menu_ui.get_node_or_null("VBoxContainer/HBoxContainer") as HBoxContainer
	var halaman := menu_ui.get_node_or_null("VBoxContainer/HalamanResipi") as HBoxContainer
	if vbox == null or baris == null or halaman == null:
		return
	# Baris aksi: Scrap | jarak | pager | jarak | Repair.
	vbox.remove_child(halaman)
	var baris_aksi := HBoxContainer.new()
	baris_aksi.name = "BarisRepairScrap"
	baris_aksi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris_aksi.add_theme_constant_override("separation", 4)
	if _butang_scrap != null:
		halaman.remove_child(_butang_scrap)
		baris_aksi.add_child(_butang_scrap)
	var jarak_kiri := Control.new()
	jarak_kiri.name = "JarakKiri"
	jarak_kiri.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jarak_kiri.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris_aksi.add_child(jarak_kiri)
	halaman.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	baris_aksi.add_child(halaman)
	var jarak_kanan := Control.new()
	jarak_kanan.name = "JarakKanan"
	jarak_kanan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jarak_kanan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris_aksi.add_child(jarak_kanan)
	if _butang_repair != null:
		halaman.remove_child(_butang_repair)
		baris_aksi.add_child(_butang_repair)
	vbox.add_child(baris_aksi)
	var output := vbox.get_node_or_null("BekasKotakOutput") as Control
	if output != null:
		vbox.move_child(baris_aksi, output.get_index())
	# Baris bawah: Close di kiri, Demolish/Back di kanan, saiz asal dikekalkan.
	baris.add_theme_constant_override("separation", 2)
	if butang_tutup is Control:
		(butang_tutup as Control).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if butang_demolish is Control:
		(butang_demolish as Control).size_flags_horizontal = Control.SIZE_SHRINK_END
	var jarak_bawah := Control.new()
	jarak_bawah.name = "JarakBawah"
	jarak_bawah.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jarak_bawah.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris.add_child(jarak_bawah)
	if butang_demolish is Control:
		baris.move_child(jarak_bawah, butang_demolish.get_index())
	var senarai := vbox.get_node_or_null("SenaraiResipi") as Control
	if senarai != null:
		senarai.size_flags_vertical = Control.SIZE_EXPAND_FILL


## Bunyi siap Craft/Repair/Scrap: sekali di hujung aksi, SP sahaja.
## Klien MP mendengar bunyi yang disiarkan server.
func _bunyi_siap_kerja() -> void:
	Sfx.mainkan_dapat_item_ui()


## Resipi Aurora ikut pemetaan EquipAurora (item_0038..item_0042).
func _resipi_aurora() -> Array[Dictionary]:
	var hasil: Array[Dictionary] = []
	for slot in EquipAuroraRef.SLOTS:
		var data: Dictionary = EquipAuroraRef.data_item(str(slot))
		var id_item: String = str(data.get("id", ""))
		var nama: String = str(data.get("nama", ""))
		if id_item == "" or nama == "":
			continue
		var bahan: Array = [
			{"id": ID_STEEL, "nama": "Steel", "kuantiti": 1, "ikon": IKON_STEEL},
		]
		if str(slot) == "body":
			bahan.append({"id": ID_OXYGEN, "nama": "Oxygen Can", "kuantiti": 1, "ikon": IKON_OXYGEN})
		elif str(slot) == "head":
			bahan.append({"id": ID_SILICA, "nama": "Raw Silica", "kuantiti": 1, "ikon": IKON_SILIKA})
		elif str(slot) == "backpack":
			bahan.append({"id": ID_OXYFUEL, "nama": "Oxyfuel", "kuantiti": 1, "ikon": IKON_OXYFUEL})
		hasil.append({
			"nama": nama,
			"bahan": bahan,
			"keluaran": [
				{"id": id_item, "nama": nama, "kuantiti": 1, "ikon": EquipAuroraRef.ikon_path(str(slot)), "scene_path": ""},
			],
		})
	return hasil


func _nama_kad_aurora(slot: String) -> String:
	match slot:
		"body":
			return "KadAuroraBody"
		"head":
			return "KadAuroraHead"
		"leg":
			return "KadAuroraLeg"
		"hand":
			return "KadAuroraHand"
		"backpack":
			return "KadAuroraBackpack"
	return "KadAurora_" + slot


func _senarai_nama_kad() -> Array:
	var nama: Array = ["KadSteel", "KadAir", "KadShield", "KadPil"]
	for slot in EquipAuroraRef.SLOTS:
		nama.append(_nama_kad_aurora(str(slot)))
	nama.append("KadPistol")
	nama.append("KadPickaxe")
	nama.append("KadDrill")
	return nama


func _sediakan_kad_aurora() -> void:
	var bekas := get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi")
	if bekas == null:
		return
	var contoh := bekas.get_node_or_null("KadPil") as Control
	if contoh == null:
		return
	var senarai_kad: Array = []
	for slot in EquipAuroraRef.SLOTS:
		senarai_kad.append(_nama_kad_aurora(str(slot)))
	senarai_kad.append("KadPistol")
	senarai_kad.append("KadPickaxe")
	senarai_kad.append("KadDrill")
	for nama in senarai_kad:
		if bekas.get_node_or_null(str(nama)) != null:
			continue
		var kad := contoh.duplicate() as Control
		if kad == null:
			continue
		kad.name = str(nama)
		kad.owner = null
		kad.visible = true
		bekas.add_child(kad)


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
