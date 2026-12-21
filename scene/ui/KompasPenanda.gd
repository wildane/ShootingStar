extends Node2D

## Compass marker kecil sebagai anak pemain (SP & MP, client-side sahaja).
## Mengikut pemain bergerak dan diletakkan di atas label nama pemain.
## Anak panah menunjuk ke arah marker pada posisi dunia pemain.

const WARNA_PENANDA := Color("ff5c7a")
const WARNA_AKSEN := Color("67cdeb")
const WARNA_BINGKAI := Color(0.36, 0.9, 1.0, 0.9)
const JEJARI: float = 7.0

var _sudut: float = 0.0


func _ready() -> void:
	add_to_group("KompasPenanda")
	z_index = 108
	z_as_relative = false
	queue_redraw()


func set_sudut(nilai: float) -> void:
	if absf(angle_difference(_sudut, nilai)) > 0.005:
		_sudut = nilai
		queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, JEJARI, Color(0.043, 0.11, 0.165, 0.92))
	draw_arc(Vector2.ZERO, JEJARI, 0.0, TAU, 20, Color(WARNA_BINGKAI, 0.90), 1.2, true)
	draw_set_transform(Vector2.ZERO, _sudut, Vector2.ONE)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, -5.4), Vector2(2.8, 3.4), Vector2(0.0, 1.8), Vector2(-2.8, 3.4),
	]), WARNA_PENANDA)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_circle(Vector2.ZERO, 1.0, WARNA_AKSEN)
