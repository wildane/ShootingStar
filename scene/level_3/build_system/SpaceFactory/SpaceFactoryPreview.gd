extends "res://scene/level_3/build_system/SolarModule/SolarModule.gd"

## Preview kilang angkasa.
##
## Kilang ini perabot luar lantai, sama konsep dengan panel solar: ia tidak
## perlu diletak atas lantai, cuma perlukan ruang kosong tanpa struktur binaan
## dan tanpa perabot lain. Kilang tidak perlukan sambungan kuasa, jadi hologram
## sentiasa biru selagi tempat itu sah.

## Jarak pemain ke rancangan untuk kad Build boleh dibuka. Kilang besar, jadi
## pemain hanya boleh berdiri di tepi tapak 128 px.
var jarak_dekat: float = 100.0

# Kilang sentiasa dianggap bersambung kuasa supaya semakan tempat parent
# (SolarModule.gd) hanya bergantung pada ruang kosong.
func _semak_sambungan_kuasa() -> void:
	_ada_sambungan = true
	_inverter_penyambung = null

# Tiada bulatan inverter untuk kilang: hanya kotak tapak.
func _draw() -> void:
	if rancangan != null and rancangan.aktif:
		return
	var saiz: Vector2 = _rect_tapak().size
	var warna := Color(0.35, 0.75, 1.0, 0.6) if boleh_pasang else Color(1.0, 0.35, 0.35, 0.7)
	draw_rect(Rect2(-saiz * 0.5, saiz), warna, false, 2.0)
