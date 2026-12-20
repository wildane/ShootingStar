extends RefCounted

## Logik bersama SP dan MP untuk memilih titik letak beg yang kosong.
##
## Calon disemak bermula dari radius paling dekat di sekeliling titik asal.
## Jika semua arah pada satu radius penuh, radius ditambah sedikit demi
## sedikit sehingga jumpa tempat kosong. Jika masih tiada, titik cadangan
## (lalai: titik asal) dipulangkan sebagai pilihan terakhir.

const JARAK_DROP_MIN: float = 14.0
const LANGKAH_RADIUS: float = 16.0
const RADIUS_MAKS: float = 512.0
## Jejari badan beg untuk semakan bentuk dengan objek pejal.
const JEJARI_BEG: float = 5.0

## Arah utama dahulu (0 darjah = arah yang dipilih), kemudian arah lain.
const SUDUT_DARJAH := [
	0.0, 22.5, -22.5, 45.0, -45.0, 67.5, -67.5, 90.0, -90.0,
	112.5, -112.5, 135.0, -135.0, 157.5, -157.5, 180.0,
]

## Pilih arah utama: jauh daripada pemain terdekat yang bukan di titik asal.
static func arah_utamaan(pos_asal: Vector2, posisi_pemain: Array) -> Vector2:
	var arah := Vector2.RIGHT
	var jarak_terdekat := INF
	for p in posisi_pemain:
		if typeof(p) != TYPE_VECTOR2:
			continue
		var j: float = (p as Vector2).distance_to(pos_asal)
		if j > 0.01 and j < jarak_terdekat:
			jarak_terdekat = j
			arah = pos_asal - (p as Vector2)
	if arah.length() <= 0.01:
		return Vector2.RIGHT
	return arah.normalized()

## Cari titik kosong terdekat dari `pos_asal` menggunakan semakan `semak`.
## `semak` menerima Vector2 dan memulangkan true jika calon kosong.
static func cari(pos_asal: Vector2, jejari_badan: float, arah: Vector2,
		semak: Callable, cadangan: Vector2 = Vector2.INF) -> Vector2:
	var arah_bersih := arah
	if arah_bersih.length() <= 0.01:
		arah_bersih = Vector2.RIGHT
	else:
		arah_bersih = arah_bersih.normalized()
	var jarak_awal: float = maxf(jejari_badan, 6.0) + JARAK_DROP_MIN
	var radius: float = jarak_awal
	while radius <= RADIUS_MAKS:
		for darjah in SUDUT_DARJAH:
			var calon: Vector2 = pos_asal + arah_bersih.rotated(deg_to_rad(float(darjah))) * radius
			if bool(semak.call(calon)):
				return calon
		radius += LANGKAH_RADIUS
	if cadangan == Vector2.INF:
		return pos_asal
	return cadangan
