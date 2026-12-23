extends Sprite2D

## Animasi float jetpack astronout AngkasaState (pemain tempatan SP/MP dan
## pemain jauh MP). Visual sahaja: tidak ubah gerak, collision, kelajuan
## atau logik jetpack lain.
## SpriteAngkasa sudah diputar ikut arah gerak (offset +90 darjah); helai
## ini menghadap atas pada rotation 0, sama seperti sprite angkasa asal.
## Berhenti = helai float idle (0.34 s/frame), bergerak = helai float move
## (0.16 s/frame). State lain = frame 0 helai move.

const SHEET_IDLE: Texture2D = preload("res://assets/astronout/walk/astro_float_idle.png")
const SHEET_MOVE: Texture2D = preload("res://assets/astronout/walk/astro_float_move.png")
const BILANGAN_FRAME: int = 4
const TEMPOH_IDLE: float = 0.34
const TEMPOH_MOVE: float = 0.16
## Terus dianggap bergerak sedikit selepas kedudukan terakhir berubah,
## supaya pemain jauh MP (kemas kini posisi berkala) tidak berkelip idle.
const MASA_TERUS_BERGERAK: float = 0.12
const JARAK_MIN_BERGERAK: float = 0.01

var _masa: float = 0.0
var _masa_bergerak: float = 0.0
var _pos_akhir: Vector2 = Vector2.ZERO
var _ada_pos: bool = false
var _gerak_aktif: bool = false

func _ready() -> void:
	hframes = BILANGAN_FRAME
	texture = SHEET_MOVE
	frame = 0
	var astro := get_parent() as Node2D
	if astro != null:
		_pos_akhir = astro.global_position
		_ada_pos = true

func _process(delta: float) -> void:
	var astro := get_parent() as Node2D
	if astro == null or not is_instance_valid(astro):
		return
	if not _di_angkasa(astro):
		_reset_luar(astro)
		return
	var pos := astro.global_position
	if _ada_pos and pos.distance_to(_pos_akhir) > JARAK_MIN_BERGERAK:
		_masa_bergerak = MASA_TERUS_BERGERAK
	_pos_akhir = pos
	_ada_pos = true
	if _masa_bergerak > 0.0:
		_masa_bergerak -= delta
		if not _gerak_aktif:
			_gerak_aktif = true
			_masa = 0.0
		texture = SHEET_MOVE
		_masa += delta
		frame = int(_masa / TEMPOH_MOVE) % BILANGAN_FRAME
	else:
		_masa_bergerak = 0.0
		if _gerak_aktif:
			_gerak_aktif = false
			_masa = 0.0
		texture = SHEET_IDLE
		_masa += delta
		frame = int(_masa / TEMPOH_IDLE) % BILANGAN_FRAME

func _reset_luar(astro: Node2D) -> void:
	# BaseState / state lain: kekal frame 0 helai float move.
	_masa = 0.0
	_masa_bergerak = 0.0
	_gerak_aktif = false
	texture = SHEET_MOVE
	frame = 0
	_pos_akhir = astro.global_position
	_ada_pos = true

func _di_angkasa(astro: Node) -> bool:
	var sm := astro.get_node_or_null("StateMachine")
	if sm == null:
		return true
	var semasa = sm.get("state_sekarang")
	if semasa == null:
		return true
	return str(semasa.name).to_lower().contains("angkasa")
