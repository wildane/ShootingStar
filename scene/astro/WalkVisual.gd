extends Sprite2D

## Animasi astronout BaseState (pemain tempatan SP/MP dan pemain jauh MP).
## Visual sahaja: tidak ubah gerak, collision, kelajuan atau logik lain.
## SpriteBase sedia ada sudah diputar ikut arah gerak; skrip ini hanya
## menukar helai/frame: berjalan = helai jalan (0.14 s/frame), berdiri =
## helai idle (0.34 s/frame), state lain = frame 0 helai jalan.

## 4 frame mendatar setiap helai (400x330 setiap frame):
## jalan: 0 kasut kiri, 1 kasut kanan, 2 kasut kiri, 3 kasut kanan.
## idle: kedua-dua kasut nampak, 4 frame berdiri.
const SHEET_JALAN: Texture2D = preload("res://assets/astronout/walk/astro_walk_base.png")
const SHEET_IDLE: Texture2D = preload("res://assets/astronout/walk/astro_idle_base.png")
const BILANGAN_FRAME: int = 4
const TEMPOH_JALAN: float = 0.14
const TEMPOH_IDLE: float = 0.34
## Terus dianggap bergerak sedikit selepas kedudukan terakhir berubah,
## supaya pemain jauh MP (kemas kini posisi berkala) tidak berkelip idle.
const MASA_TERUS_BERGERAK: float = 0.12
const JARAK_MIN_BERGERAK: float = 0.01

var _masa: float = 0.0
var _masa_bergerak: float = 0.0
var _pos_akhir: Vector2 = Vector2.ZERO
var _ada_pos: bool = false
var _jalan_aktif: bool = false

func _ready() -> void:
	hframes = BILANGAN_FRAME
	texture = SHEET_JALAN
	frame = 0
	var astro := get_parent() as Node2D
	if astro != null:
		_pos_akhir = astro.global_position
		_ada_pos = true

func _process(delta: float) -> void:
	var astro := get_parent() as Node2D
	if astro == null or not is_instance_valid(astro):
		return
	if not _di_base(astro):
		_reset_luar(astro)
		return
	var pos := astro.global_position
	if _ada_pos and pos.distance_to(_pos_akhir) > JARAK_MIN_BERGERAK:
		_masa_bergerak = MASA_TERUS_BERGERAK
	_pos_akhir = pos
	_ada_pos = true
	if _masa_bergerak > 0.0:
		_masa_bergerak -= delta
		if not _jalan_aktif:
			_jalan_aktif = true
			_masa = 0.0
		texture = SHEET_JALAN
		_masa += delta
		frame = int(_masa / TEMPOH_JALAN) % BILANGAN_FRAME
	else:
		_masa_bergerak = 0.0
		if _jalan_aktif:
			_jalan_aktif = false
			_masa = 0.0
		texture = SHEET_IDLE
		_masa += delta
		frame = int(_masa / TEMPOH_IDLE) % BILANGAN_FRAME

func _reset_luar(astro: Node2D) -> void:
	# AngkasaState / state lain: kekal frame 0 seperti sebelum ini.
	_masa = 0.0
	_masa_bergerak = 0.0
	_jalan_aktif = false
	texture = SHEET_JALAN
	frame = 0
	_pos_akhir = astro.global_position
	_ada_pos = true

func _di_base(astro: Node) -> bool:
	var sm := astro.get_node_or_null("StateMachine")
	if sm == null:
		return true
	var semasa = sm.get("state_sekarang")
	if semasa == null:
		return true
	return str(semasa.name).to_lower().contains("base")
