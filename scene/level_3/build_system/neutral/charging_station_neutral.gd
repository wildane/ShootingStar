extends "res://scene/level_3/build_system/ChargingStation/ChargingStationActual.gd"

## Stesen cas neutral milik pangkalan permulaan.
##
## Sama seperti relau neutral: bukan kumpulan "Furniture" (raider mengabaikan
## dan rangkaian kuasa pemain tidak mengawalnya), sentiasa bertenaga supaya
## terus mengecas pemain yang berada dalam radius, dan tiada butang demolish.

const KUMPULAN_NEUTRAL: String = "PerabotNeutral"

func _ready() -> void:
	super._ready()
	_pulihkan_bentuk_neutral()

	remove_from_group("Furniture")
	add_to_group(KUMPULAN_NEUTRAL)
	# Jangan simpan ke slot simpanan (elak pendua selepas load).
	var simpan := get_node_or_null("SaveComponent")
	if simpan != null:
		remove_child(simpan)
		simpan.free()
	# Tidak memerlukan inverter pemain.
	PowerGridRef.nyahdaftar_perabot(self)
	has_power = true

	if butang_demolish != null:
		butang_demolish.visible = false

	_kemas_kini_warna_visual()
	_kemas_kini_label_status()

# Bentuk asal stesen neutral: bukan grid 16px, ikut saiz kecil pangkalan.
func _pulihkan_bentuk_neutral() -> void:
	var badan := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if badan != null:
		badan.position = Vector2(0.0, -8.0)
		if badan.shape is RectangleShape2D:
			(badan.shape as RectangleShape2D).size = Vector2(20.0, 12.5)
	var kawasan := get_node_or_null("Area2D") as Area2D
	if kawasan != null:
		kawasan.position = Vector2.ZERO
		kawasan.rotation = 0.0
		for anak in kawasan.get_children():
			if anak is CollisionShape2D:
				(anak as CollisionShape2D).position = Vector2(0.0, -8.0)
				if (anak as CollisionShape2D).shape is RectangleShape2D:
					((anak as CollisionShape2D).shape as RectangleShape2D).size = Vector2(20.0, 16.25)

# Stesen neutral tiada sambungan kuasa, jadi sentiasa dianggap bertenaga.
func set_power_status(_status_elektrik: bool, _pembekal: Node2D = null) -> void:
	has_power = true
