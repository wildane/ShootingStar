extends Control

## Lukis bar kecil durability di bawah ikon slot dan overlay retak merah
## apabila durability 0. Saiz slot/UI tidak diubah; node ini menutup slot.

const DurRef := preload("res://scene/Item/Durability.gd")

var data: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)

func _draw() -> void:
	if data.is_empty() or not DurRef.ada(str(data.get("id", ""))):
		return
	var dur: int = DurRef.nilai(data)
	if dur <= 0 and DurRef.OVERLAY_TEX != null:
		var jidar: float = maxf(1.0, minf(size.x, size.y) * 0.05)
		var rect := Rect2(Vector2(jidar, jidar), size - Vector2(jidar * 2.0, jidar * 2.0))
		if rect.size.x > 0.0 and rect.size.y > 0.0:
			draw_texture_rect(DurRef.OVERLAY_TEX, rect, false)
	if size.x < 4.0 or size.y < 4.0:
		return
	var tinggi: float = 3.0
	var x: float = 2.0
	var lebar: float = maxf(1.0, size.x - 4.0)
	var y: float = size.y - tinggi - 1.0
	draw_rect(Rect2(x, y, lebar, tinggi), Color(0.0, 0.0, 0.0, 0.8))
	var nisbah: float = clampf(float(dur) / float(DurRef.MAX), 0.0, 1.0)
	var warna: Color = Color(0.95, 0.25, 0.25, 1.0)
	if dur > 30:
		warna = Color(0.35, 0.9, 0.55, 1.0)
	elif dur > 0:
		warna = Color(0.95, 0.8, 0.25, 1.0)
	if nisbah > 0.0:
		draw_rect(Rect2(x, y, lebar * nisbah, tinggi), warna)
