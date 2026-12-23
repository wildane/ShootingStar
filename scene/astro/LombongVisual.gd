extends Sprite2D

## Animasi perlombongan astronout (top-down) untuk AngkasaState.
## Hanya papar bila pemain sedang melombong meteorit berjalan kaki.
## Logik visual sahaja: tidak ubah gerak, collision, HP, drop atau kelajuan.
## SP dan MP guna logik yang sama: pemain jauh ikut meta "lombong_jauh_aktif"
## yang ditetapkan MultiplayerWorld daripada keadaan "lombong" server.

const SHEET_ATAS: Texture2D = preload("res://assets/astronout/mining/td_sheet_atas.png")
const SHEET_BAWAH: Texture2D = preload("res://assets/astronout/mining/td_sheet_bawah.png")
const SHEET_KIRI: Texture2D = preload("res://assets/astronout/mining/td_sheet_kiri.png")
const SHEET_KANAN: Texture2D = preload("res://assets/astronout/mining/td_sheet_kanan.png")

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
	texture = SHEET_ATAS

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
		_masa += delta
		frame = int(_masa / TEMPOH_FRAME) % BILANGAN_FRAME
		visible = true
		_sorok_sprite_angkasa(astro, true)
	elif _aktif:
		_aktif = false
		visible = false
		_sorok_sprite_angkasa(astro, false)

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

## Pilih helaian ikut arah hadap. SpriteAngkasa menghadap atas pada rotation 0.
func _kemas_kini_arah(astro: Node) -> void:
	var sprite_angkasa := astro.get_node_or_null("SpriteAngkasa") as Node2D
	var sudut: float = 0.0 if sprite_angkasa == null else sprite_angkasa.rotation
	var arah := Vector2.UP.rotated(sudut)
	var teks: Texture2D = SHEET_ATAS
	if absf(arah.x) > absf(arah.y):
		teks = SHEET_KANAN if arah.x > 0.0 else SHEET_KIRI
	else:
		teks = SHEET_BAWAH if arah.y > 0.0 else SHEET_ATAS
	if texture != teks:
		texture = teks

## Sorok/tunjuk sprite angkasa asal (dan zarah jet anaknya) semasa animasi.
func _sorok_sprite_angkasa(astro: Node, sorok: bool) -> void:
	var sprite_angkasa := astro.get_node_or_null("SpriteAngkasa") as CanvasItem
	if sprite_angkasa == null:
		return
	if sorok:
		sprite_angkasa.visible = false
	elif _di_angkasa(astro):
		sprite_angkasa.visible = true
