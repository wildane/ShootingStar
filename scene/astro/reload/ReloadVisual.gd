extends Sprite2D

## Ikon reload: anak terus pemain, mengikut posisi pistol dan berpusing
## 360° sekali sepanjang tempoh reload, kemudian tersembunyi.

const TEKSTUR: Texture2D = preload("res://scene/astro/reload/icon_reload.png")
const SKALA: float = 0.055

var aktif: bool = false
var masa_total: float = 1.0
var masa: float = 0.0


func _ready() -> void:
	texture = TEKSTUR
	centered = true
	visible = false
	z_index = 4
	scale = Vector2(SKALA, SKALA)
	set_process(false)


func mula(durasi: float = 1.0) -> void:
	masa_total = maxf(durasi, 0.001)
	masa = 0.0
	aktif = true
	visible = true
	rotation = 0.0
	_ikut_pistol()
	set_process(true)


func henti() -> void:
	aktif = false
	visible = false
	rotation = 0.0
	set_process(false)


func _ikut_pistol() -> void:
	var pemain := get_parent() as Node2D
	if pemain == null or not is_instance_valid(pemain):
		return
	var pistol := pemain.get_node_or_null("Pistol") as Node2D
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
	rotation = TAU * nisbah
	if masa >= masa_total:
		henti()
