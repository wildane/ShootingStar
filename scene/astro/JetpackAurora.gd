extends Sprite2D

## Jetpack Aurora (anak kepada sprite kepala CutKepala).
## Muncul hanya bila Basic EVA Jetpack (item_0042) dipakai. Dalam Base tiada
## api biru; dalam Angkasa idle guna helai flame_idle (4 frame loop), dan
## semasa terbang guna helai flame_fly (4 frame loop). Visual sahaja: tiada
## logik gerakan, kelajuan atau collision diubah.
## Susun atur ikut preview: kepala 430x430, jetpack 760x560 di bawah kepala
## (pusat jetpack 185 px di bawah pusat kepala).

const T_BADAN: Texture2D = preload("res://assets/aurora/cutout/jetpack_body.png")
const T_API_IDLE: Texture2D = preload("res://assets/aurora/cutout/flame_idle_sheet.png")
const T_API_FLY: Texture2D = preload("res://assets/aurora/cutout/flame_fly_sheet.png")
const ID_BACKPACK: String = "item_0042"
const BILANGAN_FRAME: int = 4
const FPS_IDLE: float = 10.0
const FPS_FLY: float = 16.0
## Nisbah susun atur preview (kanvas kepala 430, jetpack 760x560, anjak 185).
const NISBAH_LEBAR: float = 760.0 / 430.0
const NISBAH_TINGGI: float = 560.0 / 430.0
const NISBAH_ANJAK_Y: float = 185.0 / 430.0
## Saiz bingkai kepala dalam koordinat dunia (963x989 kanvas Aurora).
const KOTAK_LEBAR: float = 963.0 * 0.2510431154381085
const KOTAK_TINGGI: float = 989.0 * 0.2523219814241486
const LEBAR_TEKSTUR: float = 1024.0

var _mod: String = ""
var _masa: float = 0.0

func _ready() -> void:
	centered = true
	visible = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	z_index = -1

func _process(delta: float) -> void:
	var kepala := get_parent() as Sprite2D
	var cut := kepala.get_parent() as Node2D if kepala != null else null
	var aurora := cut.get_parent() as Node2D if cut != null else null
	var pemain := aurora.get_parent() as Node if aurora != null else null
	if kepala == null or cut == null or aurora == null or pemain == null \
			or not is_instance_valid(pemain):
		visible = false
		return
	if not kepilkan_ada_backpack(aurora):
		visible = false
		_mod = ""
		return
	if not kepala.visible or not cut.visible or not aurora.visible:
		visible = false
		return
	# Susun atur ikut saiz bingkai kepala semasa (skala CutKepala berubah
	# bila tekstur kepala bertukar).
	var skala_kepala: float = maxf(absf(kepala.scale.x), 0.0001)
	var kotak_lebar: float = KOTAK_LEBAR / skala_kepala
	var kotak_tinggi: float = KOTAK_TINGGI / skala_kepala
	scale = Vector2(NISBAH_LEBAR * kotak_lebar / LEBAR_TEKSTUR,
		NISBAH_TINGGI * kotak_tinggi / LEBAR_TEKSTUR)
	position = Vector2(0.0, NISBAH_ANJAK_Y * kotak_tinggi)
	rotation = 0.0
	flip_h = false
	flip_v = false
	var di_angkasa: bool = _di_angkasa(pemain)
	var mod_baru: String = "badan"
	if di_angkasa:
		mod_baru = "terbang" if _sedang_terbang(pemain) else "diam"
	if mod_baru != _mod:
		_mod = mod_baru
		_masa = 0.0
		if _mod == "badan":
			texture = T_BADAN
			hframes = 1
			frame = 0
		elif _mod == "diam":
			texture = T_API_IDLE
			hframes = BILANGAN_FRAME
			frame = 0
		else:
			texture = T_API_FLY
			hframes = BILANGAN_FRAME
			frame = 0
	if _mod != "badan":
		var fps: float = FPS_FLY if _mod == "terbang" else FPS_IDLE
		_masa += delta
		frame = int(_masa * fps) % BILANGAN_FRAME
	visible = true

func kepilkan_ada_backpack(aurora: Node) -> bool:
	if aurora.has_method("item_slot"):
		return str(aurora.call("item_slot", "backpack")) == ID_BACKPACK
	if aurora.has_method("get_slot_items"):
		var items = aurora.call("get_slot_items")
		if typeof(items) == TYPE_DICTIONARY:
			return str((items as Dictionary).get("backpack", "")) == ID_BACKPACK
	return false

func _di_angkasa(pemain: Node) -> bool:
	var sm := pemain.get_node_or_null("StateMachine")
	if sm == null:
		return false
	var semasa = sm.get("state_sekarang")
	if semasa == null:
		return false
	return str(semasa.name).to_lower().contains("angkasa")

func _sedang_terbang(pemain: Node) -> bool:
	var angkasa := pemain.get_node_or_null("SpriteAngkasa") as Sprite2D
	if angkasa == null:
		return false
	var gerak = angkasa.get("_gerak_aktif")
	if gerak != null:
		return bool(gerak)
	if angkasa.texture != null:
		return angkasa.texture.resource_path.get_file() == "astro_float_move.png"
	return false
