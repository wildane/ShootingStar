class_name KetukanDunia
extends RefCounted

## Penapis ketukan untuk objek dunia yang membuka menu (perabot, bangunan,
## pintu, konsol).
##
## Satu ketukan boleh sampai ke objek itu DUA kali:
##   1. melalui _input, iaitu klik tetikus atau tetikus maya daripada sentuhan
##      (emulate_mouse_from_touch pada telefon), dan
##   2. melalui physics picking Area2D (isyarat input_event) untuk sentuhan
##      sebenar.
##
## Penapis masa 0.2 s dalam setiap perabot menahan salinan kedua selagi kedua-
## dua sampai dalam 0.2 s. Bila telefon tersekat, physics picking untuk sentuhan
## yang sama boleh diproses lebih lewat, jadi salinan kedua terlepas dan menu
## yang baru dibuka terus ditutup semula.
##
## Rekod di sini menandakan gerak isyarat yang sudah membuka menu. Salinan
## kedua pada posisi yang sama dalam JEDA_KEMBAR detik ditelan sekali. Ketukan
## baharu selepas itu berjalan seperti biasa, dan ketukan di tempat lain tidak
## terjejas langsung.

## Tempoh salinan kedua masih dianggap gerak isyarat yang sama (saat).
const JEDA_KEMBAR: float = 0.25
## Beza posisi skrin yang masih dikira ketukan yang sama (px).
const TOLERANSI: float = 8.0

static var _pos: Vector2 = Vector2.INF
static var _masa: int = -100000
static var _ada: bool = false


## Tandakan bahawa satu ketukan di pos ini baru sahaja mengendalikan objek.
static func tanda_buka(pos: Vector2) -> void:
	_pos = pos
	_masa = Time.get_ticks_msec()
	_ada = true


## Benar bila ketukan ini ialah salinan kedua bagi gerak isyarat yang sama.
## Salinan itu ditelan sekali, jadi ketukan seterusnya berjalan seperti biasa.
static func ketukan_kembar(pos: Vector2) -> bool:
	if not _ada:
		return false
	if Time.get_ticks_msec() - _masa > int(JEDA_KEMBAR * 1000.0):
		_ada = false
		return false
	if pos.distance_to(_pos) > TOLERANSI:
		return false
	_ada = false
	return true


## Buang rekod (contoh: menu ditutup atau pemain jauh dari objek).
static func lupakan() -> void:
	_ada = false
