extends Node

## Pemantau berat tempatan untuk popup amaran gaya "+1":
## - "Weight 90%" (kuning) sekali bila berat menyeberang ke 90% had.
## - "Overweight" (merah) sekali bila berat menyeberang melebihi 100% had.
## Naik/turun kecil dalam zon yang sama tidak memaparkan popup berulang.
## Guna inventori tempatan yang diselaraskan server dalam MP, dan berat kapal
## berkesan (inventori kapal + inventori pemain) semasa memandu kapal.

const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")
const DropComponentRef := preload("res://scene/Mob/DropComponent.gd")
const IKON_BERAT: Texture2D = preload("res://scene/ui/ikon/weight_icon.png")
const WARNA_90: Color = Color(1.0, 0.78, 0.35, 1.0)
const WARNA_OVERWEIGHT: Color = Color(1.0, 0.42, 0.36, 1.0)
const TEKS_90: String = "Weight 90%"
const TEKS_OVERWEIGHT: String = "Overweight"

var _pemain: Node2D = null
var _konteks: String = ""
var _zon: int = 0
var _sedia: bool = false

func _ready() -> void:
	_pemain = get_parent() as Node2D
	set_process(true)

func _process(_delta: float) -> void:
	semak_sekarang()

## Zon berat: 0 = <90%, 1 = 90%..100%, 2 = >100%.
static func zon_berat(berat: float, had: float) -> int:
	if had <= 0.0:
		return 0
	if berat > had:
		return 2
	if berat >= had * StatusPemainRef.AMBANG_BERAT_PERLAHAN:
		return 1
	return 0

func semak_sekarang() -> void:
	if _pemain == null or not is_instance_valid(_pemain) or not _pemain.is_inside_tree():
		return
	if _pemain.has_meta("local") and not bool(_pemain.get_meta("local")):
		return
	var kapal := _kapal_dipandu()
	var dalam_kapal: bool = _pemain.is_in_group("DalamKapal") \
		or bool(_pemain.get_meta("dalam_kapal", false))
	var konteks_baru: String = "pemain"
	var berat: float = 0.0
	var had: float = StatusPemainRef.HAD_BERAT_PEMAIN
	var pos_dunia: Vector2 = _pemain.global_position
	if dalam_kapal:
		# Semasa animasi naik/keluar kapal, pemain mungkin belum ada kapal
		# tempatan yang sah. Tunggu sehingga kapal jelas sebelum tukar konteks.
		if kapal == null or not is_instance_valid(kapal):
			return
		konteks_baru = "kapal:%d" % kapal.get_instance_id()
		had = StatusPemainRef.HAD_BERAT_KAPAL
		if kapal.has_method("berat_kapal_berkesan"):
			berat = float(kapal.call("berat_kapal_berkesan"))
		else:
			berat = _berat_pemain()
		pos_dunia = kapal.global_position
	else:
		berat = _berat_pemain()
	var zon: int = zon_berat(berat, had)
	if not _sedia or konteks_baru != _konteks:
		# Tetapkan garis dasar tanpa popup bila mula menonton atau tukar
		# antara berjalan kaki dan kapal.
		_konteks = konteks_baru
		_zon = zon
		_sedia = true
		return
	if zon > _zon:
		if zon >= 2:
			_papar(TEKS_OVERWEIGHT, WARNA_OVERWEIGHT, pos_dunia)
		elif zon == 1 and _zon < 1:
			_papar(TEKS_90, WARNA_90, pos_dunia)
	_zon = zon

func _berat_pemain() -> float:
	if _pemain == null or not is_instance_valid(_pemain):
		return 0.0
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return 0.0
	var senarai = inv.get("senarai_barang")
	if typeof(senarai) != TYPE_ARRAY:
		return 0.0
	return StatusPemainRef.berat_senarai(senarai)

func _kapal_dipandu() -> Node2D:
	var pokok := get_tree()
	if pokok == null:
		return null
	var calon: Node2D = null
	for n in pokok.get_nodes_in_group("Spaceship"):
		if n == null or not is_instance_valid(n) or not (n is Node2D) or n.is_queued_for_deletion():
			continue
		if bool(n.get_meta("dari_server", false)):
			continue
		if not bool(n.get("_dipandu")):
			continue
		if n.get("_pemain") == _pemain:
			return n as Node2D
		if calon == null:
			calon = n as Node2D
	return calon

func _papar(teks: String, warna: Color, pos_dunia: Vector2) -> void:
	if not is_inside_tree():
		return
	DropComponentRef.tunjuk_popup_terapung(IKON_BERAT, teks, pos_dunia, self, warna)
