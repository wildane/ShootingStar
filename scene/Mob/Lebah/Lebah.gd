class_name Lebah
extends CharacterBody2D

## Lebah biome: tiga spesies berkongsi skrip ini.
## - pekerja : terbang antara bunga nektar dan sarang, mengumpul madu.
## - pengawal: berlegar di keliling sarang dan menyerang pemain yang datang.
## - ratu    : menjaga sarang, melahirkan pengawal, menyengat dengan kuat.
## Setiap lebah mencari nod dalam kumpulan "SarangLebah" terdekat, jadi ia
## tak perlu dirujuk secara manual dalam scene.

@export_group("Jenis Lebah")
@export_enum("pekerja", "pengawal", "ratu") var spesies: String = "pekerja"

@export_group("Pergerakan")
@export var kelajuan_ziarah: float = 34.0
@export var kelajuan_kejar: float = 80.0
@export var jarak_sarang: float = 520.0
@export var masa_ubah_arah: float = 2.4

@export_group("Pertahanan")
@export var radius_kesedaran: float = 110.0
@export var jarak_sengat: float = 15.0
@export var damage_sengat: int = 1
@export var jeda_sengat: float = 0.9
@export var tolakan_sengat: float = 18.0

@export_group("Ratu")
## Scene pengawal yang dilahirkan ratu / sarang (diisi pada scene ratu).
@export var scene_pengawal: PackedScene
@export var jeda_lahir: float = 8.0
@export var maks_pengawal: int = 4

var is_dying: bool = false
var sarang: Node2D = null
var bunga: Node2D = null
var pemain: Node2D = null
var membawa_madu: bool = false
var move_direction: Vector2 = Vector2.RIGHT
var current_speed: float = 0.0

var _fasa: String = "ke_bunga"
var _masa_hinggap: float = 0.0
var _masa_sengat: float = 0.0
var _masa_lahir: float = 0.0
var _masa_ubah: float = 0.0
var _masa_fasa: float = 0.0
var _marah: float = 0.0
var _skala_asal: Vector2 = Vector2.ONE

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("Lebah")
	if spesies == "pengawal":
		add_to_group("PengawalLebah")
	if sprite:
		_skala_asal = sprite.scale
	_masa_sengat = randf_range(0.0, 0.6)
	_pilih_arah()
	call_deferred("_cari_sarang")


func _cari_sarang() -> void:
	var terbaik: Node2D = null
	var jarak_terbaik: float = INF
	for nod in get_tree().get_nodes_in_group("SarangLebah"):
		if nod is Node2D and is_instance_valid(nod):
			var j: float = global_position.distance_to((nod as Node2D).global_position)
			if j < jarak_terbaik:
				jarak_terbaik = j
				terbaik = nod
	sarang = terbaik
	if sarang == null:
		_fasa = "merayau"
		return
	_fasa = "ke_bunga" if spesies == "pekerja" else "jaga"
	if spesies == "pekerja":
		_pilih_bunga()


func _physics_process(delta: float) -> void:
	if is_dying:
		return
	_masa_sengat = maxf(_masa_sengat - delta, 0.0)
	_marah = maxf(_marah - delta, 0.0)
	_masa_lahir += delta
	_masa_fasa += delta

	pemain = get_tree().get_first_node_in_group("Player")
	current_speed = 0.0
	match spesies:
		"pekerja":
			_proses_pekerja(delta)
		"pengawal":
			_proses_pengawal(delta)
		"ratu":
			_proses_ratu(delta)
		_:
			_merayau(delta, kelajuan_ziarah)
	_gerak(delta)


func _gerak(delta: float) -> void:
	velocity = move_direction * current_speed
	if velocity != Vector2.ZERO:
		move_and_slide()
		if get_slide_collision_count() > 0:
			move_direction = move_direction.bounce(get_slide_collision(0).get_normal()).normalized()
			_masa_ubah = 0.0
	if move_direction != Vector2.ZERO:
		rotation = lerp_angle(rotation, move_direction.angle(), 7.0 * delta)


# ---- pekerja ---------------------------------------------------------

func _proses_pekerja(delta: float) -> void:
	if _marah > 0.0 and _dekat_sarang():
		_kejar(pemain, kelajuan_kejar, delta)
		return

	match _fasa:
		"kutip":
			# Hinggap pada bunga: badan berdenyut sambil mengumpul nektar.
			current_speed = 5.0
			_arah_hover(delta, 1.8)
			if sprite:
				sprite.scale = _skala_asal * (1.0 + 0.08 * sin(_masa_fasa * 9.0))
			_masa_hinggap -= delta
			if _masa_hinggap <= 0.0:
				if sprite:
					sprite.scale = _skala_asal
				membawa_madu = true
				_fasa = "ke_sarang"
				Sfx.mainkan_di("lebah", global_position, -18.0, 1.25)
		"ke_sarang":
			if not _sah(sarang):
				_cari_sarang()
				return
			if global_position.distance_to(sarang.global_position) <= jarak_sengat + 10.0:
				if sarang.has_method("tambah_madu"):
					sarang.tambah_madu(1)
				membawa_madu = false
				Sfx.mainkan_di("madu", global_position, -20.0, 1.2)
				_fasa = "ke_bunga"
				_pilih_bunga()
			else:
				_hala_ke(sarang.global_position, kelajuan_ziarah, delta)
		"ke_bunga":
			if not _sah(bunga):
				_pilih_bunga()
				if not _sah(bunga):
					_merayau(delta, kelajuan_ziarah)
					return
			if global_position.distance_to(bunga.global_position) <= jarak_sengat + 8.0:
				_fasa = "kutip"
				_masa_hinggap = 1.1
				_masa_fasa = 0.0
				Sfx.mainkan_di("lebah", global_position, -20.0, 1.05)
			else:
				_hala_ke(bunga.global_position, kelajuan_ziarah, delta)
		_:
			_merayau(delta, kelajuan_ziarah)


# ---- pengawal --------------------------------------------------------

func _proses_pengawal(delta: float) -> void:
	var sarang_marah: bool = _sah(sarang) and sarang.has_method("ada_marah") and sarang.ada_marah()
	var dekat: bool = is_instance_valid(pemain) and global_position.distance_to(pemain.global_position) <= radius_kesedaran
	if _dekat_sarang() and (_marah > 0.0 or sarang_marah or dekat):
		_kejar(pemain, kelajuan_kejar, delta)
		return
	_jaga_sarang(delta, 74.0)


# ---- ratu ------------------------------------------------------------

func _proses_ratu(delta: float) -> void:
	if _sah(sarang) and sarang.has_method("ada_marah") and sarang.ada_marah() and _masa_lahir >= jeda_lahir:
		_masa_lahir = 0.0
		_lahir_pengawal()
	if _dekat_sarang() and is_instance_valid(pemain) \
			and global_position.distance_to(pemain.global_position) <= radius_kesedaran:
		_kejar(pemain, kelajuan_kejar * 0.8, delta)
		return
	_jaga_sarang(delta, 52.0)


# ---- pergerakan bersama ---------------------------------------------

func _jaga_sarang(delta: float, jejari: float) -> void:
	if not _sah(sarang):
		_merayau(delta, kelajuan_ziarah)
		return
	# Berlegar mengelilingi sarang pada sudut yang berbeza setiap lebah.
	var sudut: float = _masa_fasa * 0.35 + float(get_instance_id() % 628) * 0.01
	var sasaran: Vector2 = sarang.global_position + Vector2(cos(sudut), sin(sudut)) * jejari
	_hala_ke(sasaran, kelajuan_ziarah * 0.9, delta)


func _kejar(target: Node2D, laju: float, delta: float) -> void:
	if not is_instance_valid(target):
		return
	var j: float = global_position.distance_to(target.global_position)
	if j <= jarak_sengat:
		move_direction = (target.global_position - global_position).normalized()
		_sengat(target)
		# Berundur sedikit selepas menyengat supaya tidak tersangkut.
		move_direction = -move_direction
		current_speed = laju * 0.55
		return
	_hala_ke(target.global_position, laju, delta)


func _hala_ke(titik: Vector2, laju: float, delta: float) -> void:
	var arah: Vector2 = titik - global_position
	if arah.length() < 1.0:
		current_speed = 0.0
		return
	move_direction = move_direction.lerp(arah.normalized(), clampf(6.0 * delta, 0.0, 1.0)).normalized()
	current_speed = laju


func _merayau(delta: float, laju: float) -> void:
	_masa_ubah += delta
	if _masa_ubah >= masa_ubah_arah:
		_masa_ubah = 0.0
		_pilih_arah()
	current_speed = laju * 0.7


func _arah_hover(delta: float, laju: float) -> void:
	move_direction = move_direction.rotated(laju * delta)
	current_speed = 4.0


func _pilih_arah() -> void:
	move_direction = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
	if move_direction == Vector2.ZERO:
		move_direction = Vector2.RIGHT


func _pilih_bunga() -> void:
	var calon: Array = []
	for nod in get_tree().get_nodes_in_group("BungaNektar"):
		if not (nod is Node2D) or not is_instance_valid(nod):
			continue
		if _sah(sarang) and (nod as Node2D).global_position.distance_to(sarang.global_position) > jarak_sarang:
			continue
		calon.append(nod)
	if calon.is_empty():
		bunga = null
		_fasa = "merayau"
		return
	# Bunga rawak supaya lebah bertaburan, bukan beratur pada satu bunga.
	bunga = calon.pick_random()
	_fasa = "ke_bunga"


# ---- pertahanan ------------------------------------------------------

func _dekat_sarang() -> bool:
	if not _sah(sarang):
		return true
	return global_position.distance_to(sarang.global_position) <= jarak_sarang


func _sengat(target: Node2D) -> void:
	if _masa_sengat > 0.0 or not is_instance_valid(target):
		return
	_masa_sengat = jeda_sengat
	Sfx.mainkan_di("lebah_sengat", global_position, -9.0)
	var hc = target.get_node_or_null("HealthComponent")
	if hc != null and hc.has_method("take_damage"):
		hc.take_damage(damage_sengat)
	elif target.has_method("take_damage"):
		target.take_damage(damage_sengat)
	# Tolak pemain sedikit supaya sengatan terasa.
	var arah: Vector2 = (target.global_position - global_position).normalized()
	if arah == Vector2.ZERO:
		arah = Vector2.RIGHT
	var tw := create_tween()
	tw.tween_property(target, "global_position", target.global_position + arah * tolakan_sengat, 0.15) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# Dipanggil HealthComponent bila lebah cedera.
func jadi_marah(masa: float = 6.0) -> void:
	_marah = maxf(_marah, masa)
	if spesies == "pekerja":
		_fasa = "ke_sarang" if membawa_madu else "ke_bunga"


func _lahir_pengawal() -> void:
	if scene_pengawal == null:
		return
	if get_tree().get_nodes_in_group("PengawalLebah").size() >= maks_pengawal:
		return
	var ibu := get_parent()
	if ibu == null:
		return
	var baharu = scene_pengawal.instantiate()
	ibu.add_child(baharu)
	baharu.global_position = global_position + Vector2(randf_range(-26.0, 26.0), randf_range(-26.0, 26.0))
	if baharu.has_method("jadi_marah"):
		baharu.jadi_marah(8.0)
	Sfx.mainkan_di("lebah", baharu.global_position, -14.0, 0.85)


# Dipanggil HealthComponent sebelum lebah hilang.
func matikan() -> void:
	if spesies != "ratu":
		return
	Sfx.mainkan_di("ratu", global_position, -7.0, 0.95)
	if _sah(sarang) and sarang.has_method("marah_penuh"):
		sarang.marah_penuh()
	for i in 2:
		_lahir_pengawal()


func _sah(nod) -> bool:
	return nod != null and is_instance_valid(nod) and (nod as Node).is_inside_tree()
