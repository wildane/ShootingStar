class_name SarangLebah
extends Area2D

## Sarang lebah: sumber madu yang dijaga. Pemain boleh mengetuk sarang
## (sentuh = harvest segera, kemudian setiap `sela_harvest` saat) untuk
## mengambil madu. Setiap ketukan menaikkan kemarahan koloni: pengawal
## keluar menyerang, dan ratu muncul bila madu hampir habis.

signal madu_habis

@export_group("Madu")
@export var madu_maks: int = 14
@export var madu_awal: int = 3
@export var sela_harvest: float = 1.0
## Bila madu tinggal sebanyak ini, ratu keluar mempertahankan sarang.
@export var madu_ratu_keluar: int = 2

@export_group("Pertahanan")
@export var scene_pengawal: PackedScene
@export var scene_ratu: PackedScene
@export var maks_pengawal: int = 4
@export var sela_lahir_pengawal: float = 2.2
@export var masa_marah: float = 9.0

@export_group("Bunyi")
@export var sela_dengung: float = 4.5

var madu: int = 0
var marah: float = 0.0
var ratu_keluar: bool = false
var habis: bool = false

var _masa: float = 0.0
var _pemain_di_dalam: bool = false
var _masa_lahir: float = 0.0
var _masa_dengung: float = 0.0
var _skala_asal: Vector2 = Vector2.ONE

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")


func _ready() -> void:
	add_to_group("SarangLebah")
	madu = madu_awal
	if sprite:
		_skala_asal = sprite.scale
	_masa_dengung = randf_range(1.0, sela_dengung)
	body_entered.connect(_on_masuk)
	area_entered.connect(_on_masuk)
	body_exited.connect(_on_keluar)
	area_exited.connect(_on_keluar)


func _process(delta: float) -> void:
	marah = maxf(marah - delta, 0.0)
	_masa_lahir += delta

	# Dengung koloni yang bekerja di dalam sarang.
	_masa_dengung -= delta
	if _masa_dengung <= 0.0:
		_masa_dengung = sela_dengung + randf_range(-1.2, 1.8)
		if not habis:
			Sfx.mainkan_di("lebah", global_position, -26.0, 0.8)

	if _pemain_di_dalam and not habis:
		_masa += delta
		if _masa >= sela_harvest:
			_masa = 0.0
			harvest()

	# Sarang terus melahirkan pengawal selagi marah.
	if marah > 0.0 and not habis and _masa_lahir >= sela_lahir_pengawal:
		_masa_lahir = 0.0
		_lahir_pengawal()


# Satu kutipan madu. Dipanggil oleh pemain (sentuh) atau oleh lebah pekerja
# yang menghantar nektar (tambah_madu).
func harvest() -> void:
	if habis:
		return
	if madu <= 0:
		_habis()
		return
	madu -= 1
	marah = masa_marah
	Sfx.mainkan_di("madu", global_position, -7.0)
	_denyut()
	_lahir_pengawal()
	_semak_ratu()
	if madu <= 0:
		_habis()


# Lebah pekerja menyimpan nektar ke dalam sarang.
func tambah_madu(banyak: int) -> void:
	if habis:
		return
	madu = mini(madu + maxi(banyak, 0), madu_maks)


func ada_marah() -> bool:
	return marah > 0.0 or habis


## Koloni dibangunkan (ada lebah ditembak): sarang marah serta-merta,
## melahirkan seorang pengawal, dan berdengung sebagai amaran.
func bangunkan(masa: float = 10.0) -> void:
	if habis:
		return
	marah = maxf(marah, masa)
	_lahir_pengawal()
	Sfx.mainkan_di("lebah_amaran", global_position, -8.0)


## Koloni tenang: berhenti melahirkan pengawal dan berhenti menyerang.
## Dipanggil lebah yang patah balik (lihat Lebah._patah_balik).
func tenang() -> void:
	if habis:
		return
	marah = 0.0


func marah_penuh() -> void:
	marah = 999.0


func baki_madu() -> int:
	return madu


func _semak_ratu() -> void:
	if ratu_keluar or scene_ratu == null:
		return
	if madu > madu_ratu_keluar:
		return
	var ibu := get_parent()
	if ibu == null:
		return
	ratu_keluar = true
	var ratu = scene_ratu.instantiate()
	ibu.add_child(ratu)
	ratu.global_position = global_position + Vector2(randf_range(-30.0, 30.0), -70.0)
	Sfx.mainkan_di("ratu", global_position, -5.0)
	print("[SarangLebah] Ratu lebah keluar mempertahankan sarang!")


func _lahir_pengawal() -> void:
	if scene_pengawal == null:
		return
	if get_tree().get_nodes_in_group("PengawalLebah").size() >= maks_pengawal:
		return
	var ibu := get_parent()
	if ibu == null:
		return
	var pengawal = scene_pengawal.instantiate()
	ibu.add_child(pengawal)
	var arah := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
	pengawal.global_position = global_position + arah * randf_range(30.0, 60.0)
	if pengawal.has_method("jadi_marah"):
		pengawal.jadi_marah(10.0)
	Sfx.mainkan_di("lebah", pengawal.global_position, -13.0, 0.9)


func _habis() -> void:
	if habis:
		return
	habis = true
	madu = 0
	if sprite:
		sprite.modulate = Color(0.62, 0.56, 0.5, 1.0)
	marah_penuh()
	Sfx.mainkan_di("pecah", global_position, -6.0)
	_serpihan_madu()
	var drop := get_node_or_null("DropComponent")
	if drop != null and drop.has_method("trigger_drop"):
		for i in 3:
			drop.trigger_drop()
	_semak_ratu()
	emit_signal("madu_habis")
	print("[SarangLebah] Madu habis; sarang tinggal rangka kosong.")


# Sentuhan kecil pada sarang supaya setiap kutipan madu terasa.
func _denyut() -> void:
	if sprite == null:
		return
	var tw := create_tween()
	tw.tween_property(sprite, "scale", _skala_asal * 1.06, 0.08)
	tw.parallel().tween_property(sprite, "modulate", Color(1.5, 1.35, 1.0, 1.0), 0.08)
	tw.tween_property(sprite, "scale", _skala_asal, 0.16)
	tw.parallel().tween_property(sprite, "modulate", Color.WHITE, 0.16)


func _serpihan_madu() -> void:
	var ibu := get_parent()
	if ibu == null:
		return
	var bunga := CPUParticles2D.new()
	bunga.position = position
	bunga.amount = 18
	bunga.lifetime = 0.7
	bunga.one_shot = true
	bunga.explosiveness = 1.0
	bunga.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	bunga.emission_sphere_radius = 22.0
	bunga.direction = Vector2(0, -1)
	bunga.spread = 180.0
	bunga.gravity = Vector2.ZERO
	bunga.initial_velocity_min = 30.0
	bunga.initial_velocity_max = 90.0
	bunga.scale_amount_min = 0.6
	bunga.scale_amount_max = 1.6
	bunga.color = Color(1.0, 0.78, 0.3, 0.95)
	ibu.add_child(bunga)
	bunga.emitting = true
	bunga.finished.connect(bunga.queue_free)


func _on_masuk(target: Node2D) -> void:
	if not _ialah_pemain(target) or _pemain_di_dalam:
		return
	_pemain_di_dalam = true
	_masa = 0.0
	# Ketukan pertama serta-merta, sama macam meteorit.
	harvest()


func _on_keluar(target: Node2D) -> void:
	if _ialah_pemain(target):
		_pemain_di_dalam = false
		_masa = 0.0


func _ialah_pemain(target: Node2D) -> bool:
	if target == null:
		return false
	return target.is_in_group("Player") or target.name == "Player" or target.name == "SpaceShip"
