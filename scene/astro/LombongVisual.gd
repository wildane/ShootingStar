extends Sprite2D

## Animasi perlombongan astronout (top-down) untuk AngkasaState.
## Hanya papar bila pemain sedang melombong meteorit berjalan kaki.
## Logik visual sahaja: tidak ubah gerak, collision, HP, drop atau kelajuan.
## SP dan MP guna logik yang sama: pemain jauh ikut meta "lombong_jauh_aktif"
## yang ditetapkan MultiplayerWorld daripada keadaan "lombong" server.
## Satu helai sahaja (alat menghadap atas pada rotation 0); sprite diputar
## ikut rotation SpriteAngkasa, sama seperti sprite astronaut biasa.
## Helai ini hanya mengandungi gerudi + kesan angin/asap (tiada tangan, lengan,
## bahu atau badan astronaut) untuk semua pemain SP/MP.

const SHEET: Texture2D = preload("res://assets/astronout/mining/td_sheet_atas_alat.png")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")

## 6 frame mendatar (160x160 setiap satu). Satu kitaran penuh = 1 saat,
## sama dengan selang ketukan meteorit (1 s).
const BILANGAN_FRAME: int = 6
const TEMPOH_FRAME: float = 1.0 / 6.0
## Anjakan alat ke arah pemain (piksel bingkai, ikut putaran sprite) supaya
## gerudi kelihatan rapat dengan kepala, bukan jauh di depan.
const OFFSET_ALAT: Vector2 = Vector2(0.0, 32.0)
## Getaran kecil gerudi setiap frame, sama seperti animasi badan lombong asal
## (DefinisiPeralatan.ANIMASI_BAHAGIAN["lombong"]["badan"]).
const GOYANG_ALAT: Array = [
	Vector2.ZERO, Vector2(-0.5, -0.2), Vector2(0.9, -0.2),
	Vector2(-0.3, -0.1), Vector2(0.9, -0.2), Vector2(-0.5, -0.2),
]

var _aktif: bool = false
var _masa: float = 0.0
var _kunci_gelung: String = ""
var _gelung_dimulakan: bool = false
var _tangan_sekarang: String = "right_hand"

func _ready() -> void:
	visible = false
	hframes = BILANGAN_FRAME
	frame = 0
	texture = SHEET
	offset = OFFSET_ALAT

func _process(delta: float) -> void:
	var astro := get_parent() as Node2D
	if astro == null or not is_instance_valid(astro):
		return
	var aktif: bool = _di_angkasa(astro) and _sedang_lombong(astro)
	if aktif:
		var baru: bool = not _aktif
		if baru:
			_aktif = true
			_masa = 0.0
			frame = 0
			_kunci_gelung = "lombong_%d" % astro.get_instance_id()
			_gelung_dimulakan = true
			_tangan_sekarang = EquipSenjataRef.tangan_untuk_aksi(astro, "lombong")
			_kemas_kini_arah(astro)
			texture = _tekstur_lombong(astro)
			# Gerudi mula dari awal setiap sesi melombong dan berulang
			# sepanjang animasi melombong berjalan.
			Sfx.mula_gelung(_kunci_gelung, "mining_drill", astro.global_position, -5.0, 1.0, true)
		else:
			_tangan_sekarang = EquipSenjataRef.tangan_untuk_aksi(astro, "lombong")
			_kemas_kini_arah(astro)
			Sfx.kemas_kini_gelung(_kunci_gelung, astro.global_position)
		_masa += delta
		frame = int(_masa / TEMPOH_FRAME) % BILANGAN_FRAME
		var kiri: bool = _tangan_sekarang == "left_hand"
		flip_h = kiri
		var goyang: Vector2 = GOYANG_ALAT[clampi(frame, 0, GOYANG_ALAT.size() - 1)] as Vector2
		if kiri:
			goyang.x = -goyang.x
		offset = OFFSET_ALAT + goyang
		visible = true
		_sorok_sprite_angkasa(astro, true)
	elif _aktif:
		if _gelung_dimulakan:
			Sfx.henti_gelung(_kunci_gelung, 0.12)
		_gelung_dimulakan = false
		_aktif = false
		visible = false
		offset = OFFSET_ALAT
		_sorok_sprite_angkasa(astro, false)

## Tekstur aksi daripada spesifikasi equipment (data-driven); fallback helai asal.
func _tekstur_lombong(astro: Node) -> Texture2D:
	var visual := astro.get_node_or_null("AuroraVisual")
	if visual != null and visual.has_method("tekstur_aksi"):
		var tex = visual.call("tekstur_aksi", "lombong", true)
		if tex is Texture2D:
			return tex
	return SHEET

func _di_angkasa(astro: Node) -> bool:
	var sm := astro.get_node_or_null("StateMachine")
	if sm == null:
		return false
	var semasa = sm.get("state_sekarang")
	return semasa != null and str(semasa.name).to_lower().contains("angkasa")

func _sedang_lombong(astro: Node) -> bool:
	if astro.is_in_group("DalamKapal") or bool(astro.get_meta("dalam_kapal", false)):
		return false
	if bool(astro.get_meta("local", false)):
		if EquipSenjataRef.tangan_untuk_aksi(astro, "lombong") == "":
			return false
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
