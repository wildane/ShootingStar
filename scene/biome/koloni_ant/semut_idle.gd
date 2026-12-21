extends Node2D

## Semut idle (Part 1): jalan perlahan secara rawak dalam radius kecil
## sekitar sarang. Sprite berpusing ikut arah gerak. Tiada serangan,
## HP atau drop lagi. Koordinat adalah lokal kepada root KoloniAnt,
## jadi semut sentiasa kekal dalam kawasan biome walaupun root dialih.

@export var jenis: String = "worker"
@export var kelajuan: float = 18.0
@export var jejari_jalan: float = 150.0
@export var benih: int = 1

var _rng := RandomNumberGenerator.new()
var _sasaran: Vector2 = Vector2.ZERO
var _menunggu: float = 0.0
@onready var _sprite: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D


func _ready() -> void:
	add_to_group("SemutAnt")
	_rng.seed = benih
	_pilih_sasaran()


func _pilih_sasaran() -> void:
	var sudut := _rng.randf() * TAU
	var jarak := _rng.randf_range(10.0, jejari_jalan)
	_sasaran = Vector2(cos(sudut), sin(sudut)) * jarak


func _process(delta: float) -> void:
	if _menunggu > 0.0:
		_menunggu -= delta
		if _menunggu <= 0.0:
			_pilih_sasaran()
		return
	var ke := _sasaran - position
	var jarak := ke.length()
	if jarak <= 1.5:
		_menunggu = _rng.randf_range(0.8, 2.4)
		return
	var arah := ke / jarak
	var langkah := minf(kelajuan * delta, jarak)
	var pos_sebelum := position
	position += arah * langkah
	# Had keselamatan: sentiasa dalam radius kecil sekitar sarang.
	var had := jejari_jalan + 40.0
	position.x = clampf(position.x, -had, had)
	position.y = clampf(position.y, -had, had)
	# Ikut bentuk pulau sebenar: jangan langkah keluar dari tanah pulau.
	var ibu := get_parent()
	if ibu != null and ibu.has_method("dalam_asteroid") \
			and not bool(ibu.call("dalam_asteroid", global_position)):
		position = pos_sebelum
	if _sprite != null:
		# Tekstur semut menghadap atas (-Y), jadi tambah 90 darjah.
		_sprite.rotation = arah.angle() + PI * 0.5
