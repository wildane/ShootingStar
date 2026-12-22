extends Node

## Pemantau berat tempatan untuk popup amaran gaya "+1":
## - "Weight 90%" (kuning) bila berat 90%..100% had DAN pemain cuba bergerak.
## - "Overweight" (merah) bila berat melebihi 100% had DAN pemain cuba bergerak.
## Setiap popup ada cooldown 3 saat sendiri. Pemain yang tidak cuba bergerak
## tidak memaparkan popup walaupun berat melepasi had.
## Guna inventori tempatan yang diselaraskan server dalam MP, dan berat kapal
## berkesan (inventori kapal + inventori pemain) semasa memandu kapal.

const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")
const DropComponentRef := preload("res://scene/Mob/DropComponent.gd")
const IKON_BERAT: Texture2D = preload("res://scene/ui/ikon/weight_icon.png")
const WARNA_90: Color = Color(1.0, 0.78, 0.35, 1.0)
const WARNA_OVERWEIGHT: Color = Color(1.0, 0.42, 0.36, 1.0)
const TEKS_90: String = "Weight 90%"
const TEKS_OVERWEIGHT: String = "Overweight"
const COOLDOWN_SAAT: float = 3.0

var _pemain: Node2D = null
var _masa: float = 0.0
var _masa_terakhir_90: float = -COOLDOWN_SAAT
var _masa_terakhir_overweight: float = -COOLDOWN_SAAT

func _ready() -> void:
	_pemain = get_parent() as Node2D
	set_process(true)

func _process(delta: float) -> void:
	_masa += delta

## Zon berat: 0 = <90%, 1 = 90%..100%, 2 = >100%.
static func zon_berat(berat: float, had: float) -> int:
	if had <= 0.0:
		return 0
	if berat > had:
		return 2
	if berat >= had * StatusPemainRef.AMBANG_BERAT_PERLAHAN:
		return 1
	return 0

## Dipanggil state pemain / kapal setiap tick dengan true bila ada input gerak.
## Popup hanya keluar pada cubaan bergerak sebenar (bukan sekadar berat naik).
func cuba_gerak(aktif: bool = true) -> void:
	if not aktif:
		return
	var keadaan: Dictionary = _keadaan_semasa()
	if keadaan.is_empty():
		return
	var berat: float = float(keadaan["berat"])
	var had: float = float(keadaan["had"])
	var pos_dunia: Vector2 = keadaan["pos"]
	if berat > had:
		if _masa - _masa_terakhir_overweight >= COOLDOWN_SAAT:
			_masa_terakhir_overweight = _masa
			_papar(TEKS_OVERWEIGHT, WARNA_OVERWEIGHT, pos_dunia)
	elif StatusPemainRef.berat_amaran(berat, had):
		if _masa - _masa_terakhir_90 >= COOLDOWN_SAAT:
			_masa_terakhir_90 = _masa
			_papar(TEKS_90, WARNA_90, pos_dunia)

## Kekal untuk keserasian; tiada popup automatik tanpa cubaan bergerak.
func semak_sekarang() -> void:
	pass

func _keadaan_semasa() -> Dictionary:
	if _pemain == null or not is_instance_valid(_pemain) or not _pemain.is_inside_tree():
		return {}
	if _pemain.has_meta("local") and not bool(_pemain.get_meta("local")):
		return {}
	var kapal := _kapal_dipandu()
	var dalam_kapal: bool = _pemain.is_in_group("DalamKapal") \
		or bool(_pemain.get_meta("dalam_kapal", false))
	if dalam_kapal:
		# Semasa animasi naik/keluar kapal, pemain mungkin belum ada kapal
		# tempatan yang sah. Tunggu sehingga kapal jelas.
		if kapal == null or not is_instance_valid(kapal):
			return {}
		var berat_kapal: float = 0.0
		if kapal.has_method("berat_kapal_berkesan"):
			berat_kapal = float(kapal.call("berat_kapal_berkesan"))
		else:
			berat_kapal = _berat_pemain()
		return {
			"berat": berat_kapal,
			"had": StatusPemainRef.HAD_BERAT_KAPAL,
			"pos": kapal.global_position,
		}
	return {
		"berat": _berat_pemain(),
		"had": StatusPemainRef.HAD_BERAT_PEMAIN,
		"pos": _pemain.global_position,
	}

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
