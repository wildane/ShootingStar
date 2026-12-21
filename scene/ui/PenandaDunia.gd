extends Node2D

## Marker waypoint dalam dunia sebenar (SP & MP).
## Gaya sama dengan marker waypoint pada map: bulatan gelap, cincin putih,
## berlian merah jambu dan titik tengah putih. Dipaparkan pada posisi dunia
## yang sama dengan marker map dan dibuang apabila pemain sampai dekat.

const WARNA_PENANDA := Color("ff5c7a")
const SKALA_DUNIA: float = 2.0


func _ready() -> void:
	add_to_group("PenandaDunia")
	z_index = 100
	queue_redraw()


func _draw() -> void:
	var jejari: float = 7.0 * SKALA_DUNIA
	draw_circle(Vector2.ZERO, jejari, Color(0.08, 0.02, 0.04, 0.92))
	draw_arc(Vector2.ZERO, jejari, 0.0, TAU, 24,
		Color(1.0, 0.95, 0.97, 0.95), 1.6 * SKALA_DUNIA, true)
	var hujung: float = 9.0 * SKALA_DUNIA
	var lebar: float = 5.0 * SKALA_DUNIA
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, -hujung), Vector2(lebar, 0.0),
		Vector2(0.0, hujung), Vector2(-lebar, 0.0),
	]), WARNA_PENANDA)
	draw_circle(Vector2.ZERO, 2.0 * SKALA_DUNIA, Color(1.0, 1.0, 1.0, 0.98))
