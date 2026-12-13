class_name ZonBinaan
extends RefCounted

## Zon larangan bina dan larangan spawn (contoh: seluruh ruang dalam Space
## Factory).
##
## Zon ialah Area2D biasa yang diletak oleh bangunan berkenaan (Space Factory
## mencipta satu dalam _bina_rupa). Ia HANYA penanda: tiada badan fizik pejal,
## jadi pemain, kapal dan mob bebas masuk dan keluar.
##
## Semua zon masuk kumpulan `zon_binaan`, supaya senang ditambah di level lain
## dan mudah dicari. Layer yang digunakan ialah layer 6 (nilai bit 32), iaitu
## layer yang tidak dipakai dinding, pemain, mob, lantai atau perabot.
##
## Semakan dibuat dengan query ruang fizik (bukan senarai nod), jadi kosnya
## kecil dan tepat pada bentuk Area2D sebenar.

## Kumpulan semua nod zon. Tambah Area2D ke kumpulan ini untuk menanda zon
## baharu di level lain.
const KUMPULAN: String = "zon_binaan"
## Nombor layer untuk zon. Jangan tukar tanpa menyemak semua mask lain.
const LAYER: int = 6
## Nilai bit layer 6 (untuk collision_layer pada Area2D zon).
const NILAI_LAYER: int = 1 << (LAYER - 1)

## Titik berada di dalam mana-mana zon?
static func titik_dalam_zon(dunia: World2D, titik: Vector2) -> bool:
	if dunia == null:
		return false
	var ruang := dunia.direct_space_state
	if ruang == null:
		return false
	var params := PhysicsPointQueryParameters2D.new()
	params.position = titik
	params.collision_mask = NILAI_LAYER
	params.collide_with_areas = true
	params.collide_with_bodies = false
	return not ruang.intersect_point(params, 4).is_empty()

## Tapak berbentuk bulatan (badan mob) bersentuhan dengan zon?
static func bulatan_kena_zon(dunia: World2D, titik: Vector2, jejari: float) -> bool:
	if dunia == null:
		return false
	var ruang := dunia.direct_space_state
	if ruang == null:
		return false
	var bentuk := CircleShape2D.new()
	bentuk.radius = maxf(1.0, jejari)
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = bentuk
	params.transform = Transform2D(0.0, titik)
	params.collision_mask = NILAI_LAYER
	params.collide_with_areas = true
	params.collide_with_bodies = false
	return not ruang.intersect_shape(params, 4).is_empty()

## Segi empat (tapak binaan) bersentuhan dengan zon? Sesiapa sahaja bahagian
## tapak yang masuk zon sudah cukup untuk menolak penempatan.
static func rect_kena_zon(dunia: World2D, tapak: Rect2) -> bool:
	if dunia == null:
		return false
	var ruang := dunia.direct_space_state
	if ruang == null:
		return false
	var bentuk := RectangleShape2D.new()
	bentuk.size = Vector2(maxf(1.0, tapak.size.x), maxf(1.0, tapak.size.y))
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = bentuk
	params.transform = Transform2D(0.0, tapak.get_center())
	params.collision_mask = NILAI_LAYER
	params.collide_with_areas = true
	params.collide_with_bodies = false
	return not ruang.intersect_shape(params, 4).is_empty()

## Tapak Area2D preview perabot (kolider pertama) bersentuhan dengan zon?
static func tapak_kena_zon(area: Area2D) -> bool:
	if area == null or not is_instance_valid(area):
		return false
	return rect_kena_zon(area.get_world_2d(), tapak_dunia(area))

## Rect dunia bagi kolider pertama preview. Kalau tiada kolider, guna satu
## titik pada posisi preview (lebih ketat daripada meluluskan).
static func tapak_dunia(area: Area2D) -> Rect2:
	for anak in area.get_children():
		if anak is CollisionShape2D and anak.shape != null:
			var bentuk := anak as CollisionShape2D
			var setempat: Rect2 = bentuk.shape.get_rect()
			var xf: Transform2D = bentuk.global_transform
			var sudut: Array[Vector2] = [
				xf * setempat.position,
				xf * Vector2(setempat.end.x, setempat.position.y),
				xf * setempat.end,
				xf * Vector2(setempat.position.x, setempat.end.y),
			]
			var min_v: Vector2 = sudut[0]
			var max_v: Vector2 = sudut[0]
			for s in sudut:
				min_v = min_v.min(s)
				max_v = max_v.max(s)
			return Rect2(min_v, max_v - min_v)
	return Rect2(area.global_position, Vector2.ZERO)

## Cipta satu zon segi empat tepat pada induk. Dipakai oleh bangunan yang
## menanda kawasannya sendiri (contoh: Space Factory).
static func cipta_segi(induk: Node2D, nama: String, saiz: Vector2,
		posisi_setempat: Vector2 = Vector2.ZERO) -> Area2D:
	var zon := Area2D.new()
	zon.name = nama
	zon.add_to_group(KUMPULAN)
	# Hanya penanda: tiada mask, tidak memantau apa-apa, tidak menyekat badan.
	zon.collision_layer = NILAI_LAYER
	zon.collision_mask = 0
	zon.monitoring = false
	zon.monitorable = true
	zon.position = posisi_setempat
	var bentuk := CollisionShape2D.new()
	var segi := RectangleShape2D.new()
	segi.size = saiz
	bentuk.shape = segi
	zon.add_child(bentuk)
	induk.add_child(zon)
	return zon
