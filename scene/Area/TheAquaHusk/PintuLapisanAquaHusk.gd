extends Area2D

## Pintu bawah tengah TheAquaHusk ditutup sepenuhnya: tidak boleh digunakan
## untuk masuk atau keluar. Jalan masuk dan keluar TheAquaHusk hanya melalui
## tangga bumbung. Trigger dikekalkan untuk geometri ujian tetapi tiada
## tindakan tukar lapisan; mulut pintu ditutup pejal oleh PenutupPintuBawah
## (layer 6 + 11) untuk pemain ID 1 dan mob, sementara pemain ID 0 di bumbung
## masih boleh melintas di atasnya.

var _kunci: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	monitorable = false
	input_pickable = false
	add_to_group("PintuBawahAqua")


func dalam_jidar(pos_dunia: Vector2) -> bool:
	var bentuk := get_node_or_null("Bentuk") as CollisionShape2D
	if bentuk == null or not (bentuk.shape is RectangleShape2D):
		return false
	var size: Vector2 = (bentuk.shape as RectangleShape2D).size * 0.5
	var lokal: Vector2 = to_local(pos_dunia) - bentuk.position
	return Rect2(-size, size * 2.0).has_point(lokal)


func _process(_delta: float) -> void:
	# Pintu bawah tiada fungsi masuk/keluar.
	pass
