class_name CritterBiome
extends Node2D

## Penghuni kecil biome: robot kumbang, capung dan ngengat yang terbang bebas.
## Mereka tidak menyerang dan tidak boleh dimusnahkan; mereka wujud supaya
## biome terasa hidup. Semua data (tekstur, warna, bunyi) diberi oleh
## BiomeLebah, jadi satu skrip cukup untuk semua jenis.

@export var tekstur: Texture2D
@export var skala: float = 0.08
@export var warna: Color = Color.WHITE
@export var kelajuan: float = 24.0
@export var jarak_roam: float = 130.0
@export var bunyi: String = "kumbang"
@export var sela_bunyi: float = 7.0
@export var isipadu_bunyi: float = -22.0
## LOD visual: critter jauh tidak dikemas kini (tiada kesan gameplay).
const LOD_JARAK: float = 1200.0
const LOD_JARAK2: float = LOD_JARAK * LOD_JARAK

var _sprite: Sprite2D = null
var _rumah: Vector2 = Vector2.ZERO
var _sasaran: Vector2 = Vector2.ZERO
var _masa_bunyi: float = 0.0
var _goyang: float = 0.0
static var _lod_frame: int = -1
static var _lod_pokok: int = 0
static var _lod_ada: bool = false
static var _lod_pos: Vector2 = Vector2.ZERO

static func _pos_pemain_terdekat(pokok: SceneTree) -> Variant:
	if pokok == null:
		return null
	var f: int = Engine.get_process_frames()
	var pid: int = pokok.get_instance_id()
	if f != _lod_frame or pid != _lod_pokok:
		_lod_frame = f
		_lod_pokok = pid
		_lod_ada = false
		var terbaik: Node2D = null
		for p in pokok.get_nodes_in_group("Player"):
			if p is Node2D and is_instance_valid(p):
				if terbaik == null or bool(p.get_meta("local", false)):
					terbaik = p as Node2D
				if bool(p.get_meta("local", false)):
					break
		if terbaik != null:
			_lod_ada = true
			_lod_pos = terbaik.global_position
	return _lod_pos if _lod_ada else null


func _ready() -> void:
	_rumah = global_position
	_sasaran = _rumah
	_sprite = Sprite2D.new()
	_sprite.texture = tekstur
	_sprite.scale = Vector2.ONE * skala
	_sprite.modulate = warna
	add_child(_sprite)
	_goyang = randf() * TAU
	_masa_bunyi = randf_range(1.0, maxf(sela_bunyi, 1.0))
	_pilih_sasaran()


func _process(delta: float) -> void:
	var pos_p = _pos_pemain_terdekat(get_tree())
	if pos_p != null and global_position.distance_squared_to(pos_p) > LOD_JARAK2:
		return
	_goyang += delta
	if _sprite != null:
		# Naik turun kecil supaya tidak nampak seperti pelekat di skrin.
		_sprite.position.y = sin(_goyang * 3.2) * 2.0
	var arah: Vector2 = _sasaran - global_position
	if arah.length() < 4.0:
		_pilih_sasaran()
	else:
		global_position += arah.normalized() * kelajuan * delta
		if _sprite != null and arah.length() > 1.0:
			# Imej robot menghadap ke atas, jadi tambah 90 darjah.
			_sprite.rotation = lerp_angle(_sprite.rotation, arah.angle() + PI * 0.5, 6.0 * delta)

	_masa_bunyi -= delta
	if _masa_bunyi <= 0.0:
		_masa_bunyi = sela_bunyi * randf_range(0.7, 1.4)
		Sfx.mainkan_di(bunyi, global_position, isipadu_bunyi)


func _pilih_sasaran() -> void:
	var sudut: float = randf() * TAU
	var jarak: float = randf_range(jarak_roam * 0.3, jarak_roam)
	_sasaran = _rumah + Vector2(cos(sudut), sin(sudut)) * jarak
