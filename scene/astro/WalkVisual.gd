extends Sprite2D

## Animasi jalan astronout BaseState (pemain tempatan SP/MP dan pemain jauh MP).
## Visual sahaja: tidak ubah gerak, collision, kelajuan atau logik lain.
## SpriteBase sedia ada sudah diputar ikut arah gerak; skrip ini hanya
## menukar frame semasa pemain bergerak. Berhenti = frame 0 (rujukan).

## 4 frame mendatar: 0 kasut kiri, 1 kasut kanan, 2 kasut kiri, 3 kasut kanan.
const BILANGAN_FRAME: int = 4
const TEMPOH_FRAME: float = 0.14
## Terus dianggap bergerak sedikit selepas kedudukan terakhir berubah,
## supaya pemain jauh MP (kemas kini posisi berkala) tidak berkelip idle.
const MASA_TERUS_BERGERAK: float = 0.12
const JARAK_MIN_BERGERAK: float = 0.01

var _masa: float = 0.0
var _masa_bergerak: float = 0.0
var _pos_akhir: Vector2 = Vector2.ZERO
var _ada_pos: bool = false

func _ready() -> void:
	hframes = BILANGAN_FRAME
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
		_reset_idle(astro)
		return
	var pos := astro.global_position
	if _ada_pos and pos.distance_to(_pos_akhir) > JARAK_MIN_BERGERAK:
		_masa_bergerak = MASA_TERUS_BERGERAK
	_pos_akhir = pos
	_ada_pos = true
	if _masa_bergerak > 0.0:
		_masa_bergerak -= delta
		_masa += delta
		frame = int(_masa / TEMPOH_FRAME) % BILANGAN_FRAME
	else:
		_masa = 0.0
		frame = 0

func _reset_idle(astro: Node2D) -> void:
	_masa = 0.0
	_masa_bergerak = 0.0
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
