extends Node

const AnimasiMasukRef := preload("res://scene/kesan/AnimasiMasuk.gd")

@export_group("Health Settings")
@export var max_hp: int = 5
@export var panic_duration: float = 1.5

@export_group("Mayat")
## Scene mayat yang ditinggalkan di tempat ikan mati. GalaxyFish, PutterFish
## dan Piranha berkongsi logik serta animasi mati yang sama; hanya PNG mayat
## berbeza melalui export ini.
@export var mayat_scene: PackedScene = preload("res://scene/Mob/MayatGalaxyFish.tscn")

var hp: int = 5
@onready var parent_fish = get_parent()

# Nama lama dikekalkan sebagai fallback jika mayat_scene dikosongkan.
const MAYAT_GALAXY_FISH := preload("res://scene/Mob/MayatGalaxyFish.tscn")

func _ready() -> void:
	hp = max_hp

func take_damage(amount: float) -> void:
	if parent_fish.is_dying: return
	
	hp -= int(amount)
	print("CHASE -> Galaxy Fish hits left: ", hp, " / ", max_hp)
	
	if hp <= 0:
		play_death_sequence()
	else:
		if parent_fish.has_method("trigger_panic_movement"):
			parent_fish.trigger_panic_movement()
			
		if parent_fish.sprite:
			var tw = create_tween()
			tw.tween_property(parent_fish.sprite, "modulate", Color(2.0, 0.3, 0.3, 1.0), 0.1)
			tw.tween_property(parent_fish.sprite, "modulate", Color.WHITE, 0.2)

# Animasi mati: ikan tersentak, kemudian perlahan-lahan berpusing ke posisi
# perut ke atas sambil hanyut sedikit, sebelum bertukar menjadi mayat.
func play_death_sequence() -> void:
	parent_fish.is_dying = true
	Sfx.mainkan_di("letupan", parent_fish.global_position, -10.0, 1.15)
	
	if parent_fish.has_node("DetectionArea"):
		var area = parent_fish.get_node("DetectionArea")
		area.set_deferred("monitoring", false)
		area.set_deferred("monitorable", false)

	var sprite: Sprite2D = parent_fish.sprite
	var rotasi_awal: float = parent_fish.rotation
	var arah: Vector2 = parent_fish.move_direction
	if arah == Vector2.ZERO:
		arah = Vector2.RIGHT
	# Simpan parameter animasi supaya server boleh siarkan nilai awal yang
	# sama tepat kepada klien (posisi, rotasi dan arah renang terakhir).
	parent_fish.set_meta("mati_anim", {
		"pos_awal": parent_fish.global_position,
		"rot_awal": rotasi_awal,
		"arah": arah,
	})
	var posisi_akhir: Vector2 = parent_fish.global_position + arah.normalized() * 16.0
	# Golek ikut arah badan supaya pusingan nampak natural, bukan selalu ke kanan.
	var arah_golek: float = 1.0 if arah.x >= 0.0 else -1.0

	_bunga_mati()

	if sprite:
		# Kilat putih pendek pada saat kena tembakan terakhir.
		var kilat := create_tween()
		kilat.tween_property(sprite, "modulate", Color(2.4, 2.4, 2.4, 1.0), 0.06)
		kilat.tween_property(sprite, "modulate", Color(0.85, 0.9, 0.85, 1.0), 0.24)

		# Badan terbalik perlahan (cermin sisi badan) + hanyut sedikit ikut
		# arah renang terakhir. Sprite mayat memang sudah digambar perut ke
		# atas, jadi silang-lindah nanti nampak sama.
		var mati := create_tween().set_parallel(true)
		mati.tween_property(sprite, "scale:x", -absf(sprite.scale.x), 0.5) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		mati.tween_property(parent_fish, "rotation", rotasi_awal + 0.12 * arah_golek, 0.9) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		mati.tween_property(parent_fish, "global_position", posisi_akhir, 0.9) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	await get_tree().create_timer(0.9).timeout

	# Multiplayer: mayat/drop diurus server. Klien hanya buang visual.
	if not (parent_fish != null and is_instance_valid(parent_fish) and parent_fish.get_meta("dari_server", false)):
		# Tinggalkan mayat: semua hasil ikan kini datang daripada harvest mayat,
		# bukan drop terus semasa mati.
		tinggal_mayat()

	# Silang-lindah lembut: ikan pudar sementara mayat muncul.
	if sprite:
		var pudar := create_tween()
		pudar.tween_property(sprite, "modulate:a", 0.0, 0.3)
	await get_tree().create_timer(0.3).timeout
	parent_fish.queue_free()


# Animasi mati untuk cermin klien (ikan dari_server). Visual dan masanya sama
# dengan play_death_sequence(), tetapi tiada spawn mayat dan tiada ubah HP.
# Nod dibiarkan hidup sehingga server buang ikan daripada snapshot.
func mainkan_animasi_mati_klien(pos_awal: Vector2, rotasi_awal: float, arah: Vector2) -> void:
	parent_fish.is_dying = true
	parent_fish.global_position = pos_awal
	parent_fish.global_rotation = rotasi_awal
	Sfx.mainkan_di("letupan", parent_fish.global_position, -10.0, 1.15)

	if parent_fish.has_node("DetectionArea"):
		var area = parent_fish.get_node("DetectionArea")
		area.set_deferred("monitoring", false)
		area.set_deferred("monitorable", false)

	var sprite: Sprite2D = parent_fish.sprite
	if arah == Vector2.ZERO:
		arah = Vector2.RIGHT
	var posisi_akhir: Vector2 = parent_fish.global_position + arah.normalized() * 16.0
	var arah_golek: float = 1.0 if arah.x >= 0.0 else -1.0

	_bunga_mati()

	if sprite:
		var kilat := create_tween()
		kilat.tween_property(sprite, "modulate", Color(2.4, 2.4, 2.4, 1.0), 0.06)
		kilat.tween_property(sprite, "modulate", Color(0.85, 0.9, 0.85, 1.0), 0.24)

		var mati := create_tween().set_parallel(true)
		mati.tween_property(sprite, "scale:x", -absf(sprite.scale.x), 0.5) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		mati.tween_property(parent_fish, "rotation", rotasi_awal + 0.12 * arah_golek, 0.9) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		mati.tween_property(parent_fish, "global_position", posisi_akhir, 0.9) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	await get_tree().create_timer(0.9).timeout

	if not is_instance_valid(parent_fish):
		return

	# Klien tidak spawn mayat sendiri; server yang spawn dan siarkan mayat.
	if sprite:
		var pudar := create_tween()
		pudar.tween_property(sprite, "modulate:a", 0.0, 0.3)
	await get_tree().create_timer(0.3).timeout
	if is_instance_valid(parent_fish):
		parent_fish.set_meta("mati_klien_selesai", true)


# Spawn mayat di posisi dan orientasi terakhir ikan. Jumlah harvest diset
# sebelum mayat masuk pokok supaya _ready mayat terus membaca nilai yang betul.
func tinggal_mayat() -> void:
	var ibu := parent_fish.get_parent()
	if ibu == null:
		return
	var scene_mayat: PackedScene = mayat_scene if mayat_scene != null else MAYAT_GALAXY_FISH
	var mayat := scene_mayat.instantiate()
	if mayat == null:
		return
	mayat.jumlah_harvest = maxi(max_hp, 1)
	ibu.add_child(mayat)
	if mayat is Node2D:
		(mayat as Node2D).global_position = parent_fish.global_position
		# Mayat kekal pada orientasi terakhir ikan sebelum mati.
		(mayat as Node2D).global_rotation = parent_fish.global_rotation
		# Simpan posisi/rotasi asas untuk apungan yang sama di semua klien.
		mayat.set_meta("posisi_asas", (mayat as Node2D).global_position)
		mayat.set_meta("rotasi_asas", (mayat as Node2D).global_rotation)
	AnimasiMasukRef.mainkan(mayat, AnimasiMasukRef.JENIS_MAYAT)


# Serpihan tenaga kecil yang keluar bila ikan mati.
func _bunga_mati() -> void:
	var ibu := parent_fish.get_parent()
	if ibu == null:
		return
	var bunga := CPUParticles2D.new()
	bunga.amount = 14
	bunga.lifetime = 0.6
	bunga.one_shot = true
	bunga.explosiveness = 1.0
	bunga.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	bunga.emission_sphere_radius = 8.0
	bunga.direction = Vector2(0, -1)
	bunga.spread = 180.0
	bunga.gravity = Vector2.ZERO
	bunga.initial_velocity_min = 20.0
	bunga.initial_velocity_max = 60.0
	bunga.scale_amount_min = 0.4
	bunga.scale_amount_max = 1.0
	bunga.color = Color(0.6, 0.85, 0.95, 0.9)
	ibu.add_child(bunga)
	bunga.global_position = parent_fish.global_position
	bunga.emitting = true
	bunga.finished.connect(bunga.queue_free)
