class_name BatuLombongBiome
extends Area2D

const BentukLombongRef := preload("res://scene/meteorite/bentuk_lombong.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")
const DurabilityRef := preload("res://scene/Item/Durability.gd")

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
var _pemain_sentuh: Node2D = null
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

## Poligon siluet bijih_asteroid.png (skala 0.12) untuk collision pejal dan
## area sentuh. Sama untuk semua batu lombong biome.
const POLIGON_BATU: Array = [
	[Vector2(-0.240, -28.680), Vector2(-1.800, -28.200), Vector2(-2.160, -28.200), Vector2(-9.960, -24.120), Vector2(-9.960, -24.000), Vector2(-16.440, -21.360), Vector2(-16.680, -21.360), Vector2(-20.520, -16.680), Vector2(-20.520, -16.440), Vector2(-23.640, -13.320), Vector2(-23.760, -13.320), Vector2(-27.240, -7.560), Vector2(-27.360, -7.560), Vector2(-28.560, -1.560), Vector2(-28.680, -1.560), Vector2(-29.400, 3.240), Vector2(-29.400, 4.080), Vector2(-29.160, 4.800), Vector2(-29.160, 5.160), Vector2(-27.120, 8.760), Vector2(-27.000, 8.760), Vector2(-26.520, 10.080), Vector2(-26.400, 10.080), Vector2(-24.360, 15.240), Vector2(-24.360, 15.480), Vector2(-23.280, 16.320), Vector2(-23.280, 16.440), Vector2(-18.360, 19.440), Vector2(-18.120, 19.440), Vector2(-15.960, 21.840), Vector2(-15.960, 21.960), Vector2(-11.160, 23.640), Vector2(-10.800, 23.640), Vector2(-7.200, 25.800), Vector2(-7.200, 25.920), Vector2(-6.120, 26.280), Vector2(-6.120, 26.400), Vector2(1.440, 28.800), Vector2(2.400, 28.800), Vector2(17.160, 23.880), Vector2(17.520, 23.880), Vector2(18.240, 23.400), Vector2(18.480, 23.400), Vector2(21.360, 19.680), Vector2(21.360, 19.440), Vector2(21.840, 19.080), Vector2(22.080, 19.080), Vector2(23.040, 18.000), Vector2(23.280, 18.000), Vector2(25.440, 15.720), Vector2(25.560, 15.720), Vector2(26.880, 12.360), Vector2(26.880, 12.000), Vector2(29.160, 6.960), Vector2(29.280, 6.960), Vector2(29.280, 3.720), Vector2(29.400, 3.720), Vector2(29.280, 1.440), Vector2(29.280, 0.720), Vector2(28.440, -0.720), Vector2(28.320, -0.720), Vector2(28.440, -0.840), Vector2(28.440, -6.240), Vector2(28.200, -6.720), Vector2(28.200, -7.080), Vector2(25.080, -12.000), Vector2(25.080, -12.240), Vector2(23.280, -13.920), Vector2(23.160, -13.920), Vector2(22.200, -15.360), Vector2(22.200, -15.600), Vector2(20.520, -17.160), Vector2(20.520, -17.280), Vector2(15.120, -21.480), Vector2(14.880, -21.480), Vector2(13.320, -23.160), Vector2(13.320, -23.280), Vector2(11.640, -24.360), Vector2(11.640, -24.480), Vector2(8.520, -25.920), Vector2(8.520, -26.040), Vector2(4.680, -27.480), Vector2(4.680, -27.600), Vector2(1.800, -28.440), Vector2(1.800, -28.560), Vector2(-0.240, -28.800)],
	[Vector2(-19.440, -26.040), Vector2(-19.920, -25.920), Vector2(-20.160, -25.920), Vector2(-20.640, -25.320), Vector2(-20.760, -25.320), Vector2(-21.000, -24.360), Vector2(-21.120, -24.360), Vector2(-20.880, -23.640), Vector2(-20.880, -23.400), Vector2(-19.560, -22.800), Vector2(-19.080, -22.800), Vector2(-18.840, -23.040), Vector2(-18.480, -23.040), Vector2(-17.760, -24.000), Vector2(-17.640, -24.000), Vector2(-17.640, -25.200), Vector2(-17.880, -25.440), Vector2(-17.880, -25.680), Vector2(-18.720, -26.040), Vector2(-18.720, -26.160), Vector2(-19.440, -26.160)],
	[Vector2(21.480, -25.080), Vector2(20.520, -24.600), Vector2(20.280, -24.600), Vector2(19.560, -23.760), Vector2(19.440, -23.760), Vector2(19.200, -22.920), Vector2(19.080, -22.920), Vector2(19.200, -21.840), Vector2(19.200, -21.480), Vector2(21.120, -20.520), Vector2(21.960, -20.520), Vector2(23.280, -21.120), Vector2(23.520, -21.120), Vector2(24.120, -22.080), Vector2(24.240, -22.080), Vector2(24.240, -23.280), Vector2(23.880, -24.120), Vector2(23.880, -24.360), Vector2(23.160, -24.960), Vector2(23.160, -25.080), Vector2(21.480, -25.200)],
	[Vector2(26.400, -19.440), Vector2(26.040, -19.320), Vector2(25.800, -19.320), Vector2(25.440, -18.840), Vector2(25.320, -18.840), Vector2(25.200, -18.120), Vector2(25.080, -18.120), Vector2(25.320, -17.400), Vector2(25.320, -17.160), Vector2(25.920, -16.680), Vector2(27.000, -16.680), Vector2(27.840, -17.520), Vector2(27.960, -17.520), Vector2(27.840, -18.720), Vector2(27.840, -18.960), Vector2(27.000, -19.440), Vector2(27.000, -19.560), Vector2(26.400, -19.560)]
]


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
	# Bentuk guna poligon siluet sprite, bukan bulatan anggaran.
	var badan := StaticBody2D.new()
	badan.collision_layer = 8
	badan.collision_mask = 8
	for poligon in POLIGON_BATU:
		var bentuk_badan := CollisionPolygon2D.new()
		bentuk_badan.polygon = PackedVector2Array(poligon)
		badan.add_child(bentuk_badan)
	add_child(badan)

	# Area detection dikembangkan JIDAR_DETEKSI px ke luar, lebih besar
	# daripada poligon collision StaticBody2D di atas.
	for poligon in POLIGON_BATU:
		var bentuk := CollisionPolygon2D.new()
		bentuk.polygon = BentukLombongRef.poligon_kembang(
			PackedVector2Array(poligon), BentukLombongRef.JIDAR_DETEKSI)
		add_child(bentuk)

	_bina_percikan()

	if NetworkManager.mod_server:
		# Server: sentuhan proksi pemain tidak boleh mencetuskan lombong
		# tempatan (sama seperti meteorit).
		set_deferred("monitoring", false)
		set_deferred("monitorable", false)
	else:
		body_entered.connect(_on_masuk)
		area_entered.connect(_on_masuk)
		body_exited.connect(_on_keluar)
		area_exited.connect(_on_keluar)
	# Batu tenang tidak perlu _process setiap bingkai; bangun bila disentuh/dipukul.
	set_process(false)


func _process(delta: float) -> void:
	_kemas_kini_lombong_pemain()
	if is_being_mined:
		_gegar_kuat = maxf(_gegar_kuat, GEGAR_LOMBONG)
		mine_timer += delta
		var tangan_tool: String = ""
		if _pemain_sentuh != null and is_instance_valid(_pemain_sentuh):
			tangan_tool = EquipSenjataRef.tangan_untuk_aksi(_pemain_sentuh, "lombong")
		var sela: float = EquipSenjataRef.sela_aksi(SELANG_KETUKAN, tangan_tool != "")
		if mine_timer >= sela:
			mine_timer = 0.0
			if _pemain_sentuh != null and is_instance_valid(_pemain_sentuh):
				if tangan_tool != "":
					DurabilityRef.kurangkan_alat(_pemain_sentuh, tangan_tool, 1)
					if not EquipSenjataRef.boleh_aksi_tangan(_pemain_sentuh, "lombong"):
						_henti_melombong(_pemain_sentuh)
						return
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
	if not is_being_mined and _pemain_sentuh == null and _gegar_kuat <= 0.0 and _kilat_timer <= 0.0:
		if _sprite != null:
			_sprite.position = Vector2.ZERO
		set_process(false)


## Semakan arah hadap + sentuh yang sedang aktif (sama seperti meteorit).
func _kemas_kini_lombong_pemain() -> void:
	if NetworkManager.mod_server:
		_pemain_sentuh = null
		if is_being_mined:
			_henti_melombong(null)
		return
	var pemain := _pemain_sentuh
	if pemain == null or not is_instance_valid(pemain):
		_pemain_sentuh = null
		if is_being_mined:
			_henti_melombong(null)
		return
	if BentukLombongRef.pemain_mengadap_lombong(pemain, self) \
			and EquipSenjataRef.boleh_aksi_tangan(pemain, "lombong"):
		if SuluhanRef.aksi_disekat_gelap(pemain, global_position, self):
			if is_being_mined:
				_henti_melombong(pemain)
			if pemain.has_meta("batu_lombong_aktif") and pemain.get_meta("batu_lombong_aktif") == self:
				pemain.remove_meta("batu_lombong_aktif")
			SuluhanRef.tunjuk_tolak(pemain, "lombong", global_position)
			return
		if is_being_mined:
			return
		if pemain.has_meta("batu_lombong_aktif"):
			var batu_lain = pemain.get_meta("batu_lombong_aktif")
			if is_instance_valid(batu_lain) and batu_lain != self \
					and not (batu_lain as Node).is_queued_for_deletion():
				return
		pemain.set_meta("batu_lombong_aktif", self)
		is_being_mined = true
		mine_timer = 0.0
		take_damage()
	else:
		if is_being_mined:
			_henti_melombong(pemain)
		elif pemain.has_meta("batu_lombong_aktif") and pemain.get_meta("batu_lombong_aktif") == self:
			pemain.remove_meta("batu_lombong_aktif")


func _henti_melombong(pemain: Node2D) -> void:
	is_being_mined = false
	mine_timer = 0.0
	if pemain != null and is_instance_valid(pemain):
		if pemain.has_meta("batu_lombong_aktif") and pemain.get_meta("batu_lombong_aktif") == self:
			pemain.remove_meta("batu_lombong_aktif")
	if _spark != null:
		_spark.emitting = false
		_spark.visible = false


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
	if _pemain_sentuh != null and is_instance_valid(_pemain_sentuh) \
			and SuluhanRef.aksi_disekat_gelap(_pemain_sentuh, global_position, self):
		SuluhanRef.tunjuk_tolak(_pemain_sentuh, "lombong", global_position)
		_henti_melombong(_pemain_sentuh)
		return
	set_process(true)
	hp -= 1
	jumlah_dilombong += 1
	_kilat()
	_gegar_kuat = maxf(_gegar_kuat, GEGAR_KETUKAN)
	# Bunyi gerudi gelung diurus LombongVisual; tiada bunyi ketuk lombong lama.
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
	if NetworkManager.mod_server:
		return
	if not _ialah_pemain(target):
		return
	_pemain_sentuh = target
	set_process(true)
	_kemas_kini_lombong_pemain()


func _on_keluar(target: Node2D) -> void:
	if not _ialah_pemain(target):
		return
	if target == _pemain_sentuh:
		_pemain_sentuh = null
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
