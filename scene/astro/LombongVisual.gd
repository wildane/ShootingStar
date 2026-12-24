extends Sprite2D

## Animasi perlombongan astronout (top-down) untuk AngkasaState.
## Hanya papar bila pemain sedang melombong meteorit berjalan kaki.
## Logik visual sahaja: tidak ubah gerak, collision, HP, drop atau kelajuan.
## SP dan MP guna logik yang sama: pemain jauh ikut meta "lombong_jauh_aktif"
## yang ditetapkan MultiplayerWorld daripada keadaan "lombong" server.
## Satu helai sahaja (visor menghadap atas pada rotation 0); sprite diputar
## ikut rotation SpriteAngkasa, sama seperti sprite astronaut biasa.

const SHEET: Texture2D = preload("res://assets/astronout/mining/td_sheet_atas.png")
## Apabila set badan Aurora lengkap dipakai, badan astronaut asal dalam helai
## ini tidak dipaparkan; hanya gerudi (tekstur alat) dengan lapisan Aurora.
const SHEET_ALAT: Texture2D = preload("res://assets/astronout/mining/td_sheet_atas_alat.png")

## 6 frame mendatar (160x160 setiap satu). Satu kitaran penuh = 1 saat,
## sama dengan selang ketukan meteorit (1 s).
const BILANGAN_FRAME: int = 6
const TEMPOH_FRAME: float = 1.0 / 6.0

var _aktif: bool = false
var _masa: float = 0.0

func _ready() -> void:
	visible = false
	hframes = BILANGAN_FRAME
	frame = 0
	texture = SHEET

func _process(delta: float) -> void:
	var astro := get_parent() as Node2D
	if astro == null or not is_instance_valid(astro):
		return
	var aktif: bool = _di_angkasa(astro) and _sedang_lombong(astro)
	if aktif:
		if not _aktif:
			_aktif = true
			_masa = 0.0
			frame = 0
		_kemas_kini_arah(astro)
		texture = SHEET_ALAT if _aurora_lengkap(astro) else SHEET
		_masa += delta
		frame = int(_masa / TEMPOH_FRAME) % BILANGAN_FRAME
		visible = true
		_sorok_sprite_angkasa(astro, true)
	elif _aktif:
		_aktif = false
		visible = false
		_sorok_sprite_angkasa(astro, false)

func _aurora_lengkap(astro: Node) -> bool:
	var sm := astro.get_node_or_null("StateMachine")
	if sm == null:
		return false
	var visual := astro.get_node_or_null("AuroraVisual")
	return visual != null and visual.has_method("badan_lengkap") and bool(visual.call("badan_lengkap"))

func _di_angkasa(astro: Node) -> bool:
	var sm := astro.get_node_or_null("StateMachine")
	if sm == null:
		return false
	var semasa = sm.get("state_sekarang")
	return semasa != null and str(semasa.name).to_lower().contains("angkasa")

func _sedang_lombong(astro: Node) -> bool:
	if bool(astro.get_meta("local", false)):
		if bool(astro.get_meta("lombong_aktif", false)):
			return true
		if astro.has_meta("batu_lombong_aktif"):
			var batu = astro.get_meta("batu_lombong_aktif")
			if batu != null and is_instance_valid(batu):
				return true
		if astro.has_meta("sentuh_meteorit") and str(astro.get_meta("sentuh_meteorit")) != "":
			return true
		return false
	return bool(astro.get_meta("lombong_jauh_aktif", false))

## Putar sprite ikut arah hadap, sama seperti SpriteAngkasa:
## SpriteAngkasa menghadap atas (Vector2.UP) pada rotation 0, jadi rotation
## sprite lombong sama dengan rotation SpriteAngkasa.
func _kemas_kini_arah(astro: Node) -> void:
	var sprite_angkasa := astro.get_node_or_null("SpriteAngkasa") as Node2D
	if sprite_angkasa == null:
		return
	rotation = sprite_angkasa.rotation

## Sorok/tunjuk sprite angkasa asal (dan zarah jet anaknya) semasa animasi.
func _sorok_sprite_angkasa(astro: Node, sorok: bool) -> void:
	var sprite_angkasa := astro.get_node_or_null("SpriteAngkasa") as CanvasItem
	if sprite_angkasa == null:
		return
	if sorok:
		sprite_angkasa.visible = false
	elif _di_angkasa(astro):
		sprite_angkasa.visible = true
