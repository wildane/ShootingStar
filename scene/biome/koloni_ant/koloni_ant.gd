extends Asteroid

## Biome Koloni Ant (Part 2): planet/pulau terapung.
## Guna semula logik Asteroid sedia ada (bentuk poligon, dalam_asteroid dan
## tukar state BaseState/AngkasaState). Bentuk tanah ialah poligon tak seragam
## dengan tepi bergerigi, bukan petak. Semut dan hiasan kekal dalam pulau.
## Belum ada serangan, HP atau drop.

@export var saiz_biome: float = 3000.0
@export var jejari_jalan: float = 150.0


func _ready() -> void:
	add_to_group("BiomeKoloniAnt")
	_permukaan = get_node_or_null("Tanah") as Polygon2D
	_tepi = get_node_or_null("Tepi") as Line2D
	_tepi_glow = get_node_or_null("TepiGlow") as Line2D
	_bina_bentuk()
	_kemas_hiasan()


## Bentuk pulau: poligon radial tak seragam dengan tepi bergerigi/organik.
## Saiz purata ~3000px (jejari ~1500px).
func _bina_bentuk() -> void:
	_poligon = PackedVector2Array()
	_poligon_dalam = PackedVector2Array()
	var n: int = maxi(24, bilangan_sisi)
	var r_dasar: float = maxf(jejari, 1.0)
	for i in range(n):
		var sudut: float = TAU * float(i) / float(n)
		var gerigi: float = 0.03 if (i % 2 == 0) else -0.03
		var r: float = r_dasar * (1.0 \
			+ 0.09 * sin(sudut * 5.0 + 0.5) \
			+ 0.05 * cos(sudut * 8.0 + 1.2) \
			+ 0.035 * sin(sudut * 15.0) \
			+ gerigi)
		r = maxf(r, r_dasar * 0.82)
		var r_dalam: float = maxf(r - ketebalan, r_dasar * 0.15)
		var arah := Vector2(cos(sudut), sin(sudut))
		_poligon.append(arah * r)
		_poligon_dalam.append(arah * r_dalam)
	_kemas_kini_rupa()
	queue_redraw()


# Tanah dilukis oleh Polygon2D "Tanah"; elak isian berganda dari root.
func _draw() -> void:
	pass


## Semua hiasan (Patch*) dipotong ikut bentuk pulau supaya tak jatuh keluar.
func _kemas_hiasan() -> void:
	if _poligon_dalam.size() < 3:
		return
	for anak in get_children():
		if not (anak is Polygon2D):
			continue
		var p := anak as Polygon2D
		if not p.name.begins_with("Patch"):
			continue
		var bahagian := Geometry2D.intersect_polygons(p.polygon, _poligon_dalam)
		if bahagian.is_empty():
			p.visible = false
			continue
		var terbaik: PackedVector2Array = bahagian[0]
		var luas_terbaik: float = _luas_poligon(terbaik)
		for b in bahagian:
			var luas: float = _luas_poligon(b)
			if luas > luas_terbaik:
				luas_terbaik = luas
				terbaik = b
		p.polygon = terbaik


func _luas_poligon(titik: PackedVector2Array) -> float:
	var luas: float = 0.0
	var n: int = titik.size()
	for i in range(n):
		var a: Vector2 = titik[i]
		var b: Vector2 = titik[(i + 1) % n]
		luas += a.x * b.y - b.x * a.y
	return absf(luas) * 0.5


## Titik bentuk pulau dalam koordinat dunia (untuk lukisan map).
func poligon_map() -> PackedVector2Array:
	var hasil := PackedVector2Array()
	for p in _poligon:
		hasil.append(to_global(p))
	return hasil
