extends Node2D

## Ikon reload dua lapisan: anak terus pemain, mengikut posisi pistol.
## Lapisan "Ring" berpusing 360° sekali sepanjang reload; "Bullet" diam di
## tengah. Kedua-dua lapisan guna saiz dan titik tengah yang sama.

const TEKSTUR_RING: Texture2D = preload("res://scene/astro/reload/icon_reload_ring.png")
const TEKSTUR_BULLET: Texture2D = preload("res://scene/astro/reload/icon_reload_bullet.png")
const SKALA: float = 0.055

var aktif: bool = false
var masa_total: float = 1.0
var masa: float = 0.0
var tangan: String = "right_hand"
var _ring: Sprite2D = null
var _bullet: Sprite2D = null


func _ready() -> void:
	z_index = 4
	visible = false
	_pastikan_lapisan()
	set_process(false)


func _pastikan_lapisan() -> void:
	if _ring == null or not is_instance_valid(_ring):
		_ring = get_node_or_null("Ring") as Sprite2D
		if _ring == null:
			_ring = Sprite2D.new()
			_ring.name = "Ring"
			add_child(_ring)
		_ring.texture = TEKSTUR_RING
		_ring.centered = true
		_ring.position = Vector2.ZERO
		_ring.scale = Vector2(SKALA, SKALA)
	if _bullet == null or not is_instance_valid(_bullet):
		_bullet = get_node_or_null("Bullet") as Sprite2D
		if _bullet == null:
			_bullet = Sprite2D.new()
			_bullet.name = "Bullet"
			add_child(_bullet)
		_bullet.texture = TEKSTUR_BULLET
		_bullet.centered = true
		_bullet.position = Vector2.ZERO
		_bullet.scale = Vector2(SKALA, SKALA)


func mula(durasi: float = 1.0, tangan_baru: String = "right_hand") -> void:
	_pastikan_lapisan()
	tangan = tangan_baru if tangan_baru == "left_hand" or tangan_baru == "right_hand" else "right_hand"
	masa_total = maxf(durasi, 0.001)
	masa = 0.0
	aktif = true
	visible = true
	if _ring != null:
		_ring.rotation = 0.0
	if _bullet != null:
		_bullet.rotation = 0.0
	_ikut_pistol()
	set_process(true)


func henti() -> void:
	aktif = false
	visible = false
	if _ring != null:
		_ring.rotation = 0.0
	if _bullet != null:
		_bullet.rotation = 0.0
	set_process(false)


func _ikut_pistol() -> void:
	var pemain := get_parent() as Node2D
	if pemain == null or not is_instance_valid(pemain):
		return
	var pistol := pemain.get_node_or_null("Pistol") as Node2D
	if tangan == "left_hand":
		var kiri := pemain.get_node_or_null("PistolKiri") as Node2D
		if kiri != null and is_instance_valid(kiri) and bool(kiri.get("_aktif")) \
				and str(kiri.get("_tangan_tetap")) == "left_hand":
			pistol = kiri
	if pistol != null and is_instance_valid(pistol):
		position = pistol.position
	else:
		position = Vector2.ZERO


func _process(delta: float) -> void:
	if not aktif:
		return
	_ikut_pistol()
	masa += delta
	var nisbah: float = clampf(masa / masa_total, 0.0, 1.0)
	if _ring != null:
		_ring.rotation = TAU * nisbah
	if _bullet != null:
		_bullet.rotation = 0.0
	if masa >= masa_total:
		henti()
