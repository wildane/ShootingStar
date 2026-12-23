class_name BatuLombongBiome
extends Area2D

## Batu yang boleh dilombong di sekitar sarang lebah.
## Cara melombong sama dengan meteorit: pemain terbang dekat, batu dipukul
## setiap saat, bergegar, berkilat dan retak sehingga hancur.
## Bezanya, batu ini TIDAK hanyut dan TIDAK menjatuhkan sebarang item.

@export var tekstur: Texture2D
@export var skala: float = 0.12
@export var hp_maks: int = 5
@export var isipadu_bunyi: float = -6.0

var hp: int = 5
var is_being_mined: bool = false
var mine_timer: float = 0.0
## Dikira sama macam meteorit supaya tutorial boleh guna bacaan yang sama.
var jumlah_dilombong: int = 0

var _sprite: Sprite2D = null
var _spark: CPUParticles2D = null
var _gegar_kuat: float = 0.0
var _kilat_timer: float = 0.0

const GEGAR_LOMBONG: float = 0.35
const GEGAR_KETUKAN: float = 1.6
const GEGAR_REDUP: float = 4.0
const MASA_KILAT: float = 0.09
## Satu ketukan setiap saat, sama dengan meteorit.
const SELANG_KETUKAN: float = 1.0
const WARNA_KILAT: Color = Color(1.8, 1.8, 1.8)


func _ready() -> void:
	add_to_group("BatuLombong")
	hp = hp_maks
	collision_layer = 8
	collision_mask = 1
	monitoring = true

	_sprite = Sprite2D.new()
	_sprite.texture = tekstur
	_sprite.scale = Vector2.ONE * skala
	add_child(_sprite)

	# Badan pejal supaya pemain berhenti pada batu macam pada meteorit.
	var badan := StaticBody2D.new()
	badan.collision_layer = 8
	badan.collision_mask = 8
	var bentuk_badan := CollisionShape2D.new()
	var bulatan_badan := CircleShape2D.new()
	bulatan_badan.radius = 22.0
	bentuk_badan.shape = bulatan_badan
	badan.add_child(bentuk_badan)
	add_child(badan)

	var bentuk := CollisionShape2D.new()
	var bulatan := CircleShape2D.new()
	bulatan.radius = 26.0
	bentuk.shape = bulatan
	add_child(bentuk)

	_bina_percikan()

	body_entered.connect(_on_masuk)
	area_entered.connect(_on_masuk)
	body_exited.connect(_on_keluar)
	area_exited.connect(_on_keluar)
	# Batu tenang tidak perlu _process setiap bingkai; bangun bila disentuh/dipukul.
	set_process(false)


func _process(delta: float) -> void:
	if is_being_mined:
		_gegar_kuat = maxf(_gegar_kuat, GEGAR_LOMBONG)
		mine_timer += delta
		if mine_timer >= SELANG_KETUKAN:
			mine_timer = 0.0
			take_damage()
	else:
		mine_timer = 0.0

	_gegar_kuat = maxf(0.0, _gegar_kuat - delta * GEGAR_REDUP)
	if _sprite != null:
		_sprite.position = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _gegar_kuat

	if _kilat_timer > 0.0:
		_kilat_timer = maxf(0.0, _kilat_timer - delta)
		if _kilat_timer == 0.0:
			if _sprite != null:
				_sprite.modulate = Color.WHITE
			if _spark != null and not is_being_mined:
				_spark.emitting = false
				_spark.visible = false
	if not is_being_mined and _gegar_kuat <= 0.0 and _kilat_timer <= 0.0:
		if _sprite != null:
			_sprite.position = Vector2.ZERO
		set_process(false)


func _bina_percikan() -> void:
	_spark = CPUParticles2D.new()
	_spark.emitting = false
	_spark.visible = false
	_spark.amount = 15
	_spark.lifetime = 0.3
	_spark.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_spark.emission_sphere_radius = 20.0
	_spark.direction = Vector2(0, -1)
	_spark.spread = 180.0
	_spark.gravity = Vector2.ZERO
	_spark.initial_velocity_min = 50.0
	_spark.initial_velocity_max = 100.0
	_spark.color = Color(0.42, 1.0, 1.0, 1.0)
	add_child(_spark)


func take_damage() -> void:
	set_process(true)
	hp -= 1
	jumlah_dilombong += 1
	_kilat()
	_gegar_kuat = maxf(_gegar_kuat, GEGAR_KETUKAN)
	Sfx.mainkan_di("lombong", global_position, isipadu_bunyi)
	if hp <= 0:
		hancur()


func _kilat() -> void:
	if _sprite != null:
		_sprite.modulate = WARNA_KILAT
	_kilat_timer = MASA_KILAT
	if _spark != null:
		_spark.emitting = true
		_spark.visible = true


## Batu hancur. Tiada item dijatuhkan (drop kosong) dan tiada serpihan:
## batu terus hilang bila HP habis.
func hancur() -> void:
	Sfx.mainkan_di("pecah", global_position, -3.0)
	_lepas_pemain()
	queue_free()


func _lepas_pemain() -> void:
	for p in get_tree().get_nodes_in_group("Player"):
		if is_instance_valid(p) and p.has_meta("batu_lombong_aktif") \
				and p.get_meta("batu_lombong_aktif") == self:
			p.remove_meta("batu_lombong_aktif")


func _serpihan_letup() -> void:
	var ibu := get_parent()
	if ibu == null:
		return
	var debu := CPUParticles2D.new()
	debu.position = position
	debu.amount = 12
	debu.lifetime = 0.45
	debu.one_shot = true
	debu.explosiveness = 1.0
	debu.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	debu.emission_sphere_radius = 12.0
	debu.direction = Vector2(0, -1)
	debu.spread = 180.0
	debu.gravity = Vector2.ZERO
	debu.initial_velocity_min = 40.0
	debu.initial_velocity_max = 90.0
	debu.scale_amount_min = 0.4
	debu.scale_amount_max = 1.0
	debu.color = Color(0.55, 0.75, 0.85)
	ibu.add_child(debu)
	debu.emitting = true
	debu.finished.connect(debu.queue_free)


func _on_masuk(target: Node2D) -> void:
	if not _ialah_pemain(target):
		return
	set_process(true)
	# Satu batu sahaja dilombong pada satu masa, sama macam meteorit.
	if target.has_meta("batu_lombong_aktif"):
		var batu_lain = target.get_meta("batu_lombong_aktif")
		if is_instance_valid(batu_lain) and batu_lain != self \
				and not (batu_lain as Node).is_queued_for_deletion():
			return
	target.set_meta("batu_lombong_aktif", self)
	is_being_mined = true
	take_damage()


func _on_keluar(target: Node2D) -> void:
	if not _ialah_pemain(target):
		return
	if target.has_meta("batu_lombong_aktif") and target.get_meta("batu_lombong_aktif") == self:
		target.remove_meta("batu_lombong_aktif")
	is_being_mined = false
	if _spark != null:
		_spark.emitting = false
		_spark.visible = false


func _ialah_pemain(target: Node2D) -> bool:
	if target == null:
		return false
	# Pemain dalam kapal tidak boleh melombong. Dia kena turun dulu.
	if target.is_in_group("DalamKapal"):
		return false
	return target.is_in_group("Player") or target.name == "Player"
