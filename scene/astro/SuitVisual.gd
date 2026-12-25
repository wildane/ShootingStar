extends Sprite2D

## Visual Space Suit pada pemain. Node ini menyalin tekstur, frame dan
## transform sprite pemain yang sedang kelihatan (SpriteAngkasa di angkasa,
## SpriteBase di pangkalan), kemudian shader memberi warna dan glow keemasan.
## Dikawal oleh EquipSuit.set_aktif() dan dikongsi SP/MP.

const BAHAN_SUIT: Shader = preload("res://scene/astro/suit_glow.gdshader")
const LEBAR_GLOW_SKRIN: float = 2.5
const WARNA_SUIT := Color(1.0, 0.80, 0.30, 1.0)

var aktif: bool = false
var _masa: float = 0.0
var _bahan: ShaderMaterial

func _ready() -> void:
	_bahan = ShaderMaterial.new()
	_bahan.shader = BAHAN_SUIT
	_bahan.set_shader_parameter("warna_suit", WARNA_SUIT)
	material = _bahan
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 1
	visible = false

func _process(delta: float) -> void:
	_masa += delta
	_salin_sprite_aktif()

func set_aktif(nilai: bool) -> void:
	aktif = nilai
	visible = nilai and _cari_sprite_aktif() != null

func _salin_sprite_aktif() -> void:
	var sumber := _cari_sprite_aktif()
	if not aktif or sumber == null:
		visible = false
		return
	visible = true
	texture = sumber.texture
	hframes = sumber.hframes
	vframes = sumber.vframes
	frame = sumber.frame
	frame_coords = sumber.frame_coords
	centered = sumber.centered
	offset = sumber.offset
	flip_h = sumber.flip_h
	flip_v = sumber.flip_v
	position = sumber.position
	scale = sumber.scale
	rotation = sumber.rotation
	_kemas_kini_kilauan()

func _kemas_kini_kilauan() -> void:
	if _bahan == null:
		return
	var skala: float = absf(scale.x)
	if skala <= 0.0:
		skala = 0.03
	_bahan.set_shader_parameter("lebar_glow", LEBAR_GLOW_SKRIN / skala)
	var denyut := sin(_masa * 3.0) * 0.08
	_bahan.set_shader_parameter("keamatan", 1.0 + denyut)

func _cari_sprite_aktif() -> Sprite2D:
	var pemain: Node = get_parent()
	if pemain == null:
		return null
	var terjumpa: Sprite2D = null
	for anak in pemain.get_children():
		if not (anak is Sprite2D) or anak == self:
			continue
		var nama: String = str(anak.name)
		# Hanya sprite badan pemain. Jangan salin pistol, alat atau lombok
		# (anak Sprite2D lain) menjadi visual Space Suit.
		if nama != "SpriteAngkasa" and nama != "SpriteBase":
			continue
		var sprite: Sprite2D = anak as Sprite2D
		if sprite.visible and sprite.texture != null:
			terjumpa = sprite
	return terjumpa
