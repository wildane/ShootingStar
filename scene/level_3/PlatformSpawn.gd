extends Node2D
class_name PlatformSpawn

## Platform bulat di titik spawn/respawn pemain dalam base (SP & MP).
## Tekstur 256x256 dipaparkan ~18px (lebih besar sedikit daripada pemain).
## Animasi spawn/respawn: glow biru berkembang + beam cahaya naik, kemudian pudar.
## Tiada collision ditambah: pemain boleh berdiri dan bergerak bebas di atasnya.

## Titik mula/respawn asal pemain dalam base. Digunakan oleh SP dan MP.
const POSISI_SPAWN := Vector2(141.0, 250.0)
const SAIZ_PIKSEL: float = 18.0
const TEKSTUR_PLATFORM: Texture2D = preload("res://assets/ui/platform_spawn.png")
const TEMPOH_KESAN: float = 1.1
const WARNA_GLOW := Color(0.35, 0.78, 1.0, 1.0)
const WARNA_BEAM := Color(0.62, 0.92, 1.0, 1.0)

var sedang_beranimasi: bool = false
var bilangan_kesan: int = 0
var masa_kesan_terakhir: int = 0

var _masa_kesan: float = 0.0
var _skala_asas: float = 1.0
var _asas: Sprite2D = null
var _glow: Sprite2D = null
var _beam: Sprite2D = null

func _ready() -> void:
	add_to_group("PlatformSpawn")
	_bina_visual()
	_kemas_kini_kesan()

## Saiz paparan platform dalam piksel dunia (diameter ~18px).
func saiz_paparan() -> float:
	return SAIZ_PIKSEL

func _bina_visual() -> void:
	if _asas != null and is_instance_valid(_asas):
		return
	var saiz_teks: Vector2 = TEKSTUR_PLATFORM.get_size() if TEKSTUR_PLATFORM != null else Vector2(256.0, 256.0)
	var diameter: float = maxf(maxf(saiz_teks.x, saiz_teks.y), 1.0)
	_skala_asas = SAIZ_PIKSEL / diameter

	_asas = Sprite2D.new()
	_asas.name = "Asas"
	_asas.texture = TEKSTUR_PLATFORM
	_asas.scale = Vector2(_skala_asas, _skala_asas)
	_asas.z_index = 0
	_asas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_asas)

	var bahan := CanvasItemMaterial.new()
	bahan.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_glow = Sprite2D.new()
	_glow.name = "Glow"
	_glow.texture = TEKSTUR_PLATFORM
	_glow.material = bahan
	_glow.scale = Vector2(_skala_asas, _skala_asas)
	_glow.modulate = Color(WARNA_GLOW.r, WARNA_GLOW.g, WARNA_GLOW.b, 0.0)
	_glow.z_index = 1
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_glow.visible = false
	add_child(_glow)

	_beam = Sprite2D.new()
	_beam.name = "Beam"
	_beam.texture = TEKSTUR_PLATFORM
	_beam.material = bahan
	_beam.scale = Vector2(_skala_asas * 0.30, _skala_asas * 1.20)
	_beam.position = Vector2(0.0, -6.0)
	_beam.modulate = Color(WARNA_BEAM.r, WARNA_BEAM.g, WARNA_BEAM.b, 0.0)
	_beam.z_index = 2
	_beam.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_beam.visible = false
	add_child(_beam)

## Mainkan animasi spawn/respawn. Dipanggil setiap kali pemain spawn atau respawn.
func mainkan_kesan_spawn() -> void:
	if _asas == null or not is_instance_valid(_asas):
		_bina_visual()
	_masa_kesan = 0.0
	sedang_beranimasi = true
	bilangan_kesan += 1
	masa_kesan_terakhir = Time.get_ticks_msec()
	if _glow != null:
		_glow.visible = true
	if _beam != null:
		_beam.visible = true
	_kemas_kini_kesan()

func mainkan_animasi() -> void:
	mainkan_kesan_spawn()

func _process(delta: float) -> void:
	if not sedang_beranimasi:
		return
	_masa_kesan += delta
	if _masa_kesan >= TEMPOH_KESAN:
		_masa_kesan = TEMPOH_KESAN
		_kemas_kini_kesan()
		sedang_beranimasi = false
		if _glow != null:
			_glow.visible = false
		if _beam != null:
			_beam.visible = false
		return
	_kemas_kini_kesan()

func _kemas_kini_kesan() -> void:
	if _glow == null or _beam == null:
		return
	var t: float = clampf(_masa_kesan / TEMPOH_KESAN, 0.0, 1.0)
	# Glow biru berkembang keluar sambil cerah kemudian pudar.
	var skala_glow: float = lerpf(0.90, 2.10, 1.0 - pow(1.0 - t, 2.0))
	var naik_glow: float = clampf(t / 0.18, 0.0, 1.0)
	var pudar_glow: float = clampf((1.0 - t) / 0.72, 0.0, 1.0)
	var alfa_glow: float = 0.95 * naik_glow * pudar_glow
	_glow.scale = Vector2(_skala_asas * skala_glow, _skala_asas * skala_glow)
	_glow.modulate = Color(WARNA_GLOW.r, WARNA_GLOW.g, WARNA_GLOW.b, alfa_glow)

	# Beam cahaya naik ke atas, menirus dan pudar.
	var t_naik: float = clampf(t / 0.72, 0.0, 1.0)
	var e_naik: float = 1.0 - pow(1.0 - t_naik, 2.0)
	var alfa_beam: float = 0.95 * clampf(t / 0.12, 0.0, 1.0) * (1.0 - clampf((t - 0.30) / 0.70, 0.0, 1.0))
	_beam.position = Vector2(0.0, lerpf(-5.0, -28.0, e_naik))
	_beam.scale = Vector2(
		_skala_asas * lerpf(0.34, 0.16, e_naik),
		_skala_asas * lerpf(1.10, 2.30, e_naik)
	)
	_beam.modulate = Color(WARNA_BEAM.r, WARNA_BEAM.g, WARNA_BEAM.b, alfa_beam)
