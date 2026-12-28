extends Control

## Lukis bar kecil durability di bawah ikon slot, overlay retak merah apabila
## durability 0, dan badge kuning "L" bila Gun ada lamp terpasang. Saiz slot/UI
## tidak diubah; node ini menutup slot.

const DurRef := preload("res://scene/Item/Durability.gd")
const GunUpgradeRef := preload("res://scene/astro/GunUpgrade.gd")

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
	var maks: int = maxi(1, DurRef.maks(data))
	var nisbah: float = clampf(float(dur) / float(maks), 0.0, 1.0)
	var warna: Color = Color(0.95, 0.25, 0.25, 1.0)
	if dur > 30:
		warna = Color(0.35, 0.9, 0.55, 1.0)
	elif dur > 0:
		warna = Color(0.95, 0.8, 0.25, 1.0)
	if nisbah > 0.0:
		draw_rect(Rect2(x, y, lebar * nisbah, tinggi), warna)
	if GunUpgradeRef.lamp_terpasang(data):
		_lukis_lencana_l()

## Badge kecil huruf "L" kuning di penjuru kanan atas ikon (rujuk mockup).
func _lukis_lencana_l() -> void:
	var sisi: float = clampf(minf(size.x, size.y) * 0.34, 7.0, 16.0)
	var jidar: float = 1.0
	var rect := Rect2(size.x - sisi - jidar, jidar, sisi, sisi)
	draw_rect(rect, Color(1.0, 0.83, 0.23, 1.0))
	draw_rect(rect, Color(0.42, 0.30, 0.02, 1.0), false, 1.0)
	var fon: Font = ThemeDB.fallback_font
	if fon == null:
		return
	var saiz_fon: int = maxi(6, int(round(sisi * 0.82)))
	var teks: String = "L"
	var lebar_teks: float = fon.get_string_size(teks, HORIZONTAL_ALIGNMENT_LEFT, -1, saiz_fon).x
	var tinggi_fon: float = fon.get_ascent(saiz_fon) - fon.get_descent(saiz_fon)
	var pos := Vector2(rect.position.x + (sisi - lebar_teks) * 0.5,
		rect.position.y + sisi * 0.5 + tinggi_fon * 0.5)
	draw_string(fon, pos, teks, HORIZONTAL_ALIGNMENT_LEFT, -1, saiz_fon, Color(0.08, 0.06, 0.02, 1.0))
