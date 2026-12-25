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
## Bilangan bingkai mendatar dalam lembaran.
@export var bilangan_frame: int = 12
## Tempoh setiap bingkai (saat). Panjang boleh kurang daripada bilangan_frame;
## bingkai selebihnya guna nilai terakhir. Jumlah = 0.25 saat = 4 ketukan
## kapak sesaat; empat ayunan genap dalam kitaran 1 saat (`sela_harvest`).
@export var tempoh_frame: Array[float] = [
	0.035, 0.0275, 0.025, 0.0225,
	0.0175, 0.0175, 0.0175, 0.0175, 0.0175, 0.0175, 0.0175, 0.0175,
]
## "harvest" untuk mayat, "lombong" untuk meteorit/batu lombong.
@export var mod_aksi: String = "harvest"
## Offset putaran (darjah) ikut arah hadap sprite astronout state tersebut.
## Lembaran pickaxe base menghadap bawah pada 0 darjah (sama SpriteBase),
## manakala lembaran pickaxe Angkasa juga menghadap bawah pada 0 darjah
## (SpriteAngkasa menghadap atas), jadi Angkasa perlu +180 darjah.
@export var offset_arah_base_deg: float = 0.0
@export var offset_arah_angkasa_deg: float = 180.0
## Anjakan kapak ke arah pemain (piksel bingkai, ikut putaran alat) supaya
## kapak kelihatan rapat dengan kepala, bukan jauh di depan.
const OFFSET_HARVEST: Vector2 = Vector2(54.0, -68.0)
## Satu kitaran ayunan harvest = 0.25 s (4 ketukan/saat).
const KITARAN_HARVEST: float = 0.25
## Fail kapak asal mempunyai 2 ketukan/saat (0.5 s setiap ketuk). Pitch 0.7
## melambatkannya kepada ~0.71 s setiap ketuk; animasi ayunan dan kadar +1
## tidak berubah.
const PIC_KAPAK: float = 0.7
## Bunyi gelung kapak hanya bermula selepas ketukan pertama harvest_sekali
## selesai, supaya ketukan tidak bertindih rapat.
const TUNGGU_GELUNG_KAPAK: float = 0.75

var _aktif: bool = false
var _angkasa_aktif: bool = false
var _pernah_sembunyi: bool = false
var _masa: float = 0.0
var _kunci_gelung: String = ""
var _gelung_dimulakan: bool = false
var _tunggu_gelung: float = 0.0


func _ready() -> void:
	visible = false
	hframes = maxi(bilangan_frame, 1)
	vframes = 1
	frame = 0
	texture = tekstur_base if tekstur_base != null else tekstur_angkasa
	offset = OFFSET_HARVEST if mod_aksi == "harvest" else Vector2.ZERO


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
			_kunci_gelung = "%s_%d" % [mod_aksi, astro.get_instance_id()]
			_gelung_dimulakan = false
			# Ayunan pertama menggunakan harvest_sekali (ketuk + chime); gelung
			# kapak mula selepas ketukan pertama selesai supaya tiada ketukan ganda.
			_tunggu_gelung = TUNGGU_GELUNG_KAPAK if mod_aksi == "harvest" else 0.0
		_guna_tekstur(angkasa)
		_kemas_kini_arah(astro, angkasa)
		_sorok_sumber(astro, angkasa, true)
		_pernah_sembunyi = true
		_masa += delta
		frame = _bingkai_pada(_masa)
		_kemas_kini_gelung(astro, delta)
		_guna_tekstur(angkasa)
		visible = true
	elif _aktif or _pernah_sembunyi:
		if _aktif and _gelung_dimulakan:
			Sfx.henti_gelung(_kunci_gelung, 0.10)
		_gelung_dimulakan = false
		_tunggu_gelung = 0.0
		_aktif = false
		visible = false
		if _pernah_sembunyi:
			_pulihkan_sumber(astro, angkasa)
			_pernah_sembunyi = false


## Bunyi gelung kapak (~0.71 s setiap ketuk). Mula selepas ketukan pertama
## selesai supaya kes sekali ketuk (harvest_sekali) sudah mengandungi
## ketuk + chime.
func _kemas_kini_gelung(astro: Node, delta: float) -> void:
	if mod_aksi != "harvest":
		return
	var posisi: Vector2 = (astro as Node2D).global_position if astro is Node2D else Vector2.ZERO
	if not _gelung_dimulakan:
		_tunggu_gelung -= delta
		if _tunggu_gelung > 0.0:
			return
		_gelung_dimulakan = true
		Sfx.mula_gelung(_kunci_gelung, "harvest_kapak_laju", posisi, -4.0,
			PIC_KAPAK, true)
		return
	Sfx.mula_gelung(_kunci_gelung, "harvest_kapak_laju", posisi, -4.0, PIC_KAPAK)


func _guna_tekstur(angkasa: bool) -> void:
	hframes = maxi(bilangan_frame, 1)
	vframes = 1
	var tex: Texture2D = tekstur_angkasa if angkasa else tekstur_base
	var astro := get_parent()
	if astro != null:
		var visual := astro.get_node_or_null("AuroraVisual")
		if visual != null and visual.has_method("tekstur_aksi"):
			var ganti = visual.call("tekstur_aksi", mod_aksi, angkasa)
			if ganti is Texture2D:
				tex = ganti
	if tex != null:
		texture = tex
	offset = OFFSET_HARVEST if mod_aksi == "harvest" else Vector2.ZERO


## Mula semula ayunan dari bingkai pertama tepat pada masa ketukan supaya
## popup "+1" dan ayunan kapak kekal segerak. Bunyi gelung tidak dimulakan
## semula di sini (ulang = false): ia terus berdegup perlahan tanpa ketukan
## rapat berganda.
func tanda_ketukan() -> void:
	_masa = 0.0
	frame = 0
	if mod_aksi == "harvest" and _gelung_dimulakan:
		var astro := get_parent()
		var posisi: Vector2 = (astro as Node2D).global_position if astro is Node2D else Vector2.ZERO
		Sfx.mula_gelung(_kunci_gelung, "harvest_kapak_laju", posisi, -4.0,
			PIC_KAPAK)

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
	# Kapak harvest hanya untuk pemain yang berjalan kaki. Semasa dalam kapal
	# (termasuk kapal lombong), tiada bunyi atau ayunan kapak pemain.
	if mod_aksi == "harvest" and astro.is_in_group("DalamKapal"):
		return false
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
