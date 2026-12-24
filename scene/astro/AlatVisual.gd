extends Sprite2D

## Komponen visual alat astronout (pickaxe, drill dan lain-lain) untuk
## AngkasaState dan BaseState. Satu modul boleh dipakai untuk mining atau
## harvest; tukar tekstur dan `tempoh_frame` di Inspector untuk tukar pickaxe
## kepada drill tanpa tulis logik baharu.
##
## Logik visual sahaja: tidak ubah gerak, collision, HP, drop atau kelajuan.
## Logik sentuh/arah hadap kekal di BentukLombong dan pemanggil masing-masing.
## SP dan MP guna komponen yang sama:
## - Tempatan: ikut meta tindakan pada pemain.
## - Pemain jauh MP: ikut meta "lombong_jauh_aktif" atau "harvest_jauh_aktif".

## Tekstur lembaran untuk BaseState (versi ada kaki, tiada api jet).
@export var tekstur_base: Texture2D = null
## Tekstur lembaran untuk AngkasaState (versi api kecil, tiada kaki).
@export var tekstur_angkasa: Texture2D = null
## Versi alat sahaja (tanpa badan astronaut asal) bila set Aurora lengkap.
const TEKSTUR_BASE_AURORA: Texture2D = preload("res://assets/astronout/harvest/pickaxe_swing_base_alat.png")
const TEKSTUR_ANGKASA_AURORA: Texture2D = preload("res://assets/astronout/harvest/pickaxe_swing_space_alat.png")
## Bilangan bingkai mendatar dalam lembaran.
@export var bilangan_frame: int = 12
## Tempoh setiap bingkai (saat). Panjang boleh kurang daripada bilangan_frame;
## bingkai selebihnya guna nilai terakhir.
@export var tempoh_frame: Array[float] = [
	0.055, 0.042, 0.042, 0.035,
	0.028, 0.028, 0.028, 0.028, 0.028, 0.028, 0.028, 0.028,
]
## "harvest" untuk mayat, "lombong" untuk meteorit/batu lombong.
@export var mod_aksi: String = "harvest"
## Offset putaran (darjah) ikut arah hadap sprite astronout state tersebut.
## Lembaran pickaxe base menghadap bawah pada 0 darjah (sama SpriteBase),
## manakala lembaran pickaxe Angkasa juga menghadap bawah pada 0 darjah
## (SpriteAngkasa menghadap atas), jadi Angkasa perlu +180 darjah.
@export var offset_arah_base_deg: float = 0.0
@export var offset_arah_angkasa_deg: float = 180.0

var _aktif: bool = false
var _angkasa_aktif: bool = false
var _pernah_sembunyi: bool = false
var _masa: float = 0.0


func _ready() -> void:
	visible = false
	hframes = maxi(bilangan_frame, 1)
	vframes = 1
	frame = 0
	texture = tekstur_base if tekstur_base != null else tekstur_angkasa


func _process(delta: float) -> void:
	var astro := get_parent() as Node2D
	if astro == null or not is_instance_valid(astro):
		return
	var aktif: bool = _sedang_aksi(astro)
	var angkasa: bool = _di_angkasa(astro)
	if aktif:
		if not _aktif or angkasa != _angkasa_aktif:
			_aktif = true
			_angkasa_aktif = angkasa
			_masa = 0.0
			frame = 0
		_guna_tekstur(angkasa)
		_kemas_kini_arah(astro, angkasa)
		_sorok_sumber(astro, angkasa, true)
		_pernah_sembunyi = true
		_masa += delta
		frame = _bingkai_pada(_masa)
		_guna_tekstur(angkasa)
		visible = true
	elif _aktif or _pernah_sembunyi:
		_aktif = false
		visible = false
		if _pernah_sembunyi:
			_pulihkan_sumber(astro, angkasa)
			_pernah_sembunyi = false


func _guna_tekstur(angkasa: bool) -> void:
	hframes = maxi(bilangan_frame, 1)
	vframes = 1
	var tex: Texture2D = tekstur_angkasa if angkasa else tekstur_base
	if _aurora_lengkap(get_parent()):
		tex = TEKSTUR_ANGKASA_AURORA if angkasa else TEKSTUR_BASE_AURORA
	if tex != null:
		texture = tex

func _aurora_lengkap(astro: Node) -> bool:
	if astro == null:
		return false
	var visual := astro.get_node_or_null("AuroraVisual")
	return visual != null and visual.has_method("badan_lengkap") and bool(visual.call("badan_lengkap"))


## Bingkai untuk `masa` (saat) mengikut senarai tempoh_frame, berulang.
func _bingkai_pada(masa: float) -> int:
	if bilangan_frame <= 0 or tempoh_frame.is_empty():
		return 0
	var jumlah := 0.0
	for t in tempoh_frame:
		if t > 0.0:
			jumlah += t
	if jumlah <= 0.0:
		return 0
	var sisa: float = fposmod(masa, jumlah)
	var kumul := 0.0
	var n: int = mini(tempoh_frame.size(), bilangan_frame)
	for i in n:
		kumul += maxf(tempoh_frame[i], 0.0)
		if sisa < kumul:
			return i
	return maxi(bilangan_frame - 1, 0)


func _di_angkasa(astro: Node) -> bool:
	var sm = astro.get_node_or_null("StateMachine")
	if sm == null:
		return true
	var semasa = sm.get("state_sekarang")
	if semasa == null:
		return true
	return str(semasa.name).to_lower().contains("angkasa")


func _sedang_aksi(astro: Node) -> bool:
	var lokal: bool = bool(astro.get_meta("local", false))
	if mod_aksi == "lombong":
		if lokal:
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
	if mod_aksi == "harvest":
		if lokal:
			if bool(astro.get_meta("harvest_aktif", false)):
				return true
			if astro.has_meta("mayat_harvest_aktif"):
				var mayat = astro.get_meta("mayat_harvest_aktif")
				if mayat != null and is_instance_valid(mayat):
					return true
			return false
		return bool(astro.get_meta("harvest_jauh_aktif", false))
	return false


func _sumber_sprite(astro: Node, angkasa: bool) -> Node2D:
	var nama := "SpriteAngkasa" if angkasa else "SpriteBase"
	return astro.get_node_or_null(nama) as Node2D


func _offset_arah(angkasa: bool) -> float:
	return deg_to_rad(offset_arah_angkasa_deg if angkasa else offset_arah_base_deg)


func _kemas_kini_arah(astro: Node, angkasa: bool) -> void:
	var sumber := _sumber_sprite(astro, angkasa)
	var asas := 0.0
	if sumber != null:
		asas = sumber.rotation
	elif astro is Node2D:
		asas = (astro as Node2D).rotation
	rotation = asas + _offset_arah(angkasa)


func _sorok_sumber(astro: Node, angkasa: bool, sorok: bool) -> void:
	var sumber := _sumber_sprite(astro, angkasa) as CanvasItem
	if sumber == null:
		return
	if sorok:
		sumber.visible = false
	else:
		sumber.visible = true


func _pulihkan_sumber(astro: Node, angkasa: bool) -> void:
	_sorok_sumber(astro, angkasa, false)
