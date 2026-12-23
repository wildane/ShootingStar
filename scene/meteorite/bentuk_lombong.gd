class_name BentukLombong
extends RefCounted

## Bentuk fizik sebenar objek lombong (meteorit dan batu lombong biome).
## Semua semakan sentuhan, had tembus dan ketukan gerudi guna poligon
## CollisionPolygon2D yang mengikut siluet sprite, bukan bulatan anggaran.
## Bila objek tiada poligon (contoh mob), guna CircleShape2D seperti dahulu.

## Margin detection di luar sempadan siluet sebenar (px). Poligon Area2D dan
## semua semakan sentuh lombong (pemain, gerudi, MP) guna nilai yang sama ini.
## Tujuannya supaya detection bercetus SEBELUM collision fizik menghentikan
## pemain atau kapal pada siluet. Collision fizik (StaticBody2D) dan had tembus
## kekal pada siluet sebenar, jadi objek tetap tidak menembusi batu.
const JIDAR_DETEKSI: float = 8.0

## Jidar sentuh gerudi lama untuk objek tanpa poligon (mob, mayat).
const JIDAR_SENTUH_BULATAN: float = 2.0


## Jidar sentuh gerudi (px) dari sempadan objek lombong. Objek berpoligon
## (meteorit, batu lombong biome) guna margin detection yang sama dengan
## poligon Area2D. Objek tanpa poligon (mob, mayat) kekal 2 px seperti dahulu.
static func jidar_sentuh_gerudi(objek: Node) -> float:
	if poligon_dunia(objek).is_empty():
		return JIDAR_SENTUH_BULATAN
	return JIDAR_DETEKSI


## Kembangkan poligon ke luar sebanyak `margin` px. Dipakai untuk poligon
## area detection supaya ia lebih besar daripada poligon collision.
static func poligon_kembang(poly: PackedVector2Array, margin: float) -> PackedVector2Array:
	if poly.size() < 3 or absf(margin) <= 0.001:
		return poly
	var hasil: Array = Geometry2D.offset_polygon(poly, margin)
	if hasil.is_empty():
		return poly
	var terbaik: PackedVector2Array = poly
	var luas_terbaik := -1.0
	for calon in hasil:
		if not (calon is PackedVector2Array):
			continue
		var p := calon as PackedVector2Array
		if p.size() < 3:
			continue
		var luas := 0.0
		for i in p.size():
			var a := p[i]
			var b := p[(i + 1) % p.size()]
			luas += a.x * b.y - b.x * a.y
		luas = absf(luas) * 0.5
		if luas > luas_terbaik:
			luas_terbaik = luas
			terbaik = p
	return terbaik


## Senarai poligon pepejal dalam ruang dunia. Utamakan StaticBody2D (badan
## pejal yang menghalang pemain/kapal), kemudian Area2D, kemudian objek sendiri.
static func poligon_dunia(objek: Node) -> Array[PackedVector2Array]:
	var hasil: Array[PackedVector2Array] = []
	if objek == null or not is_instance_valid(objek) or not (objek is Node2D):
		return hasil
	var sumber: Array[Node] = []
	for anak in objek.get_children():
		if anak is StaticBody2D:
			sumber.append(anak)
	if sumber.is_empty():
		for anak in objek.get_children():
			if anak is Area2D:
				sumber.append(anak)
	if sumber.is_empty():
		sumber.append(objek)
	for ibu in sumber:
		var ada := false
		for anak in ibu.get_children():
			if not (anak is CollisionPolygon2D):
				continue
			var cp := anak as CollisionPolygon2D
			if cp.disabled or cp.polygon.size() < 3:
				continue
			var xf: Transform2D = cp.global_transform
			var poly := PackedVector2Array()
			for p in cp.polygon:
				poly.append(xf * p)
			hasil.append(poly)
			ada = true
		if ada:
			break
	return hasil


static func _jarak_ke_poligon(p: Vector2, poly: PackedVector2Array) -> float:
	var min_d := INF
	var n := poly.size()
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		min_d = minf(min_d, p.distance_to(q))
	return min_d


## Jejari bulatan perlanggaran pertama bila objek tiada poligon (mob dll).
static func jejari_bulatan(objek: Node) -> float:
	if objek == null or not is_instance_valid(objek):
		return 0.0
	var calon: Array[Node] = []
	for anak in objek.get_children():
		if anak is StaticBody2D:
			calon.append(anak)
	if calon.is_empty():
		calon.append(objek)
	for ibu in calon:
		for anak in ibu.get_children():
			if anak is CollisionShape2D:
				var cs := anak as CollisionShape2D
				if cs.shape is CircleShape2D:
					return (cs.shape as CircleShape2D).radius * cs.global_scale.x
	return 0.0


## Jarak bertanda dari titik dunia ke sempadan bentuk objek.
## Negatif bermakna titik sudah masuk ke dalam bentuk.
## Guna poligon sebenar bila ada; jika tiada, guna bulatan fizik objek.
static func jarak_bertanda(objek: Node, titik: Vector2) -> float:
	var polys: Array[PackedVector2Array] = poligon_dunia(objek)
	if not polys.is_empty():
		var d := INF
		var dalam := false
		for poly in polys:
			if Geometry2D.is_point_in_polygon(titik, poly):
				dalam = true
			d = minf(d, _jarak_ke_poligon(titik, poly))
		return -d if dalam else d
	var jejari: float = jejari_bulatan(objek)
	return titik.distance_to((objek as Node2D).global_position) - jejari


## Anjakan untuk menolak pusat bulatan (contoh kapal) keluar dari bentuk objek
## supaya jarak bertanda dari pusat ke sempadan sekurang-kurangnya `sasaran`.
## Pulangkan Vector2.ZERO bila sudah cukup jauh.
static func tolak_bulatan(objek: Node, pusat: Vector2, sasaran: float) -> Vector2:
	var polys: Array[PackedVector2Array] = poligon_dunia(objek)
	if polys.is_empty():
		var jejari: float = jejari_bulatan(objek)
		if jejari <= 0.0:
			return Vector2.ZERO
		var arah := pusat - (objek as Node2D).global_position
		var jarak := arah.length()
		var had := jejari + sasaran
		if jarak >= had:
			return Vector2.ZERO
		var unit := arah / jarak if jarak > 0.001 else Vector2.UP
		return unit * (had - jarak)
	var titik_terdekat := Vector2.INF
	var d_ke := INF
	var dalam := false
	for poly in polys:
		if Geometry2D.is_point_in_polygon(pusat, poly):
			dalam = true
		var n := poly.size()
		for i in n:
			var a := poly[i]
			var b := poly[(i + 1) % n]
			var q := Geometry2D.get_closest_point_to_segment(pusat, a, b)
			var d := pusat.distance_to(q)
			if d < d_ke:
				d_ke = d
				titik_terdekat = q
	if titik_terdekat == Vector2.INF:
		return Vector2.ZERO
	var bertanda := -d_ke if dalam else d_ke
	if bertanda >= sasaran:
		return Vector2.ZERO
	var arah_keluar: Vector2
	if dalam:
		arah_keluar = titik_terdekat - pusat
	else:
		arah_keluar = pusat - titik_terdekat
	if arah_keluar.length() < 0.001:
		arah_keluar = pusat - (objek as Node2D).global_position
	if arah_keluar.length() < 0.001:
		arah_keluar = Vector2.UP
	return arah_keluar.normalized() * (sasaran - bertanda)
