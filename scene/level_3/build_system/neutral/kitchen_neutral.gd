extends "res://scene/level_3/build_system/kitchen_table/kitchen_table_actual.gd"

## Kitchen neutral milik peta.
##
## Bukan perabot pemain: tiada kumpulan "Furniture", tiada SaveComponent,
## tiada pendaftaran PowerGrid, sentiasa bertenaga, dan tidak boleh dirobohkan.
## Craft hanya satu resipi: Cooked Fish.

const KUMPULAN_NEUTRAL: String = "PerabotNeutral"
const NAMA_KAD_CRAFT: String = "KadIkan"
# Cooked Fish ialah indeks 4 dalam KITCHEN_RESIPI di server MP.
const RESIPI_SERVER: int = 4


func _ready() -> void:
	super._ready()
	if senarai_resipi.size() > RESIPI_SERVER:
		senarai_resipi = [senarai_resipi[RESIPI_SERVER]]
	else:
		senarai_resipi = []
	resipi_semasa = 0
	kuantiti_pilihan = 1
	_sembunyi_kad_lain()
	_jadikan_neutral()
	if butang_demolish != null:
		butang_demolish.visible = false
	_kemas_kini_warna_visual()
	_kemas_kini_ui()


func _senarai_nama_kad() -> Array:
	return [NAMA_KAD_CRAFT]


func _sembunyi_kad_lain() -> void:
	var bekas := get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi")
	if bekas == null:
		return
	for anak in bekas.get_children():
		if anak is Control and str(anak.name).begins_with("Kad") \
				and str(anak.name) != NAMA_KAD_CRAFT:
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


func _kemas_mod_perabot() -> void:
	super._kemas_mod_perabot()
	if butang_demolish != null:
		butang_demolish.visible = false


func _roboh_sekarang() -> void:
	pass


func _pakai_keadaan(keadaan: Dictionary) -> void:
	var k: Dictionary = keadaan.duplicate(true)
	# Klien neutral hanya ada satu kad (Cooked Fish, indeks tempatan 0).
	k["resipi"] = 0
	super._pakai_keadaan(k)


func _hantar_tindakan(badan: Dictionary) -> void:
	var data := {"type": "kitchen_aksi"}
	data["resipi"] = RESIPI_SERVER
	data["kuantiti"] = int(_niat_tempahan().get("kuantiti", _kuantiti_server))
	data["x"] = global_position.x
	data["y"] = global_position.y
	for k in badan.keys():
		data[k] = badan[k]
	NetworkManager.send(data)
