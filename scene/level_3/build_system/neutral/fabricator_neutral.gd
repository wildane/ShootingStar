extends "res://scene/level_3/build_system/fabricator/fabricator_actual.gd"

## Fabricator neutral milik peta.
##
## Bukan perabot pemain: tiada kumpulan "Furniture", tiada SaveComponent,
## tiada pendaftaran PowerGrid, sentiasa bertenaga, dan tidak boleh dirobohkan.
## Craft hanya tiga resipi: Gun, Steel Pickaxe (Axe) dan Steel Drill.
## Repair/Scrap item kekal seperti Fabricator biasa.

const KUMPULAN_NEUTRAL: String = "PerabotNeutral"
const NAMA_RESIPI_CRAFT: Array = ["Basic EVA Blaster", "Steel Pickaxe", "Steel Drill"]
const NAMA_KAD_CRAFT: Array = ["KadPistol", "KadPickaxe", "KadDrill"]
# Indeks resipi yang sama dengan FABRICATOR_RESIPI di server MP.
const RESIPI_SERVER: Array = [9, 10, 11]
var _resipi_dur_semua: Array = []


func _ready() -> void:
	super._ready()
	_sembunyi_kad_lain()
	_jadikan_neutral()
	if butang_demolish != null:
		butang_demolish.visible = false
	_kemas_kini_warna_visual()
	_kemas_kini_ui()


## Dipanggil fabricator_actual._ready() sebelum menu Craft dibina dalam super().
## Hadkan resipi Craft kepada Gun/Steel Pickaxe/Steel Drill dan sediakan kadnya.
func _sediakan_kad_aurora() -> void:
	_resipi_dur_semua = senarai_resipi.duplicate()
	var dipilih: Array[Dictionary] = []
	for nama in NAMA_RESIPI_CRAFT:
		for r in senarai_resipi:
			if str(r.get("nama", "")) == str(nama):
				dipilih.append(r)
				break
	senarai_resipi = dipilih
	var bekas := get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi")
	if bekas == null:
		return
	var contoh := bekas.get_node_or_null("KadPil") as Control
	if contoh == null:
		return
	for nama_kad in NAMA_KAD_CRAFT:
		if bekas.get_node_or_null(str(nama_kad)) != null:
			continue
		var kad := contoh.duplicate() as Control
		if kad == null:
			continue
		kad.name = str(nama_kad)
		kad.owner = null
		kad.visible = true
		bekas.add_child(kad)


func _senarai_nama_kad() -> Array:
	return NAMA_KAD_CRAFT.duplicate()


func _resipi_dur() -> Array:
	return _resipi_dur_semua if not _resipi_dur_semua.is_empty() else senarai_resipi


func _sembunyi_kad_lain() -> void:
	var bekas := get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi")
	if bekas == null:
		return
	for anak in bekas.get_children():
		if anak is Control and str(anak.name).begins_with("Kad") \
				and not NAMA_KAD_CRAFT.has(str(anak.name)):
			(anak as Control).visible = false


func _jadikan_neutral() -> void:
	remove_from_group("Furniture")
	add_to_group(KUMPULAN_NEUTRAL)
	var simpan := get_node_or_null("SaveComponent")
	if simpan != null:
		remove_child(simpan)
		simpan.free()
	PowerGridRef.nyahdaftar_perabot(self)
	has_power = true


func set_power_status(_status_elektrik: bool, _pembekal: Node2D = null) -> void:
	has_power = true


## Dalam mod Craft butang Demolish disembunyikan; dalam Repair/Scrap ia jadi
## butang Back seperti Fabricator biasa.
func _kemas_mod_perabot() -> void:
	super._kemas_mod_perabot()
	if butang_demolish != null:
		butang_demolish.visible = _mod_perabot != "craft"
		if _mod_perabot != "craft":
			butang_demolish.text = "Back"


func _roboh_sekarang() -> void:
	pass


func _resipi_ke_server(lokal: int) -> int:
	if lokal < 0 or lokal >= RESIPI_SERVER.size():
		return -1
	return int(RESIPI_SERVER[lokal])


func _resipi_ke_lokal(server: int) -> int:
	var i: int = RESIPI_SERVER.find(server)
	return i if i >= 0 else 0


func _pakai_keadaan(keadaan: Dictionary) -> void:
	var k: Dictionary = keadaan.duplicate(true)
	k["resipi"] = _resipi_ke_lokal(int(k.get("resipi", RESIPI_SERVER[0])))
	super._pakai_keadaan(k)


func _hantar_tindakan(badan: Dictionary) -> void:
	var data := {"type": "fabricator_aksi"}
	var niat: Dictionary = _niat_tempahan()
	data["resipi"] = _resipi_ke_server(int(niat.get("resipi", _resipi_server)))
	data["kuantiti"] = int(niat.get("kuantiti", _kuantiti_server))
	data["x"] = global_position.x
	data["y"] = global_position.y
	for k in badan.keys():
		data[k] = badan[k]
	NetworkManager.send(data)
