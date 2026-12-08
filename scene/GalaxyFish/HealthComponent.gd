extends Node

@export_group("Health Settings")
@export var max_hp: int = 5
@export var panic_duration: float = 1.5

var hp: int = 5
@onready var parent_fish = get_parent()

# Mayat yang ditinggalkan di tempat ikan mati. Mayat itu boleh di-harvest
# pemain; bilangan harvest ikut HP maksimum ikan (HP 5 = 5 kali harvest).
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

# Animasi mati: ikan menggelempar (struggle) beberapa kali dengan hentakan
# yang makin lemah, kemudian tenaganya habis dan badan perlahan-lahan
# terbalik (perut ke atas) sebelum bertukar menjadi mayat.
func play_death_sequence() -> void:
	parent_fish.is_dying = true
	Sfx.mainkan_di("letupan", parent_fish.global_position, -10.0, 1.15)

	if parent_fish.has_node("DetectionArea"):
		var area = parent_fish.get_node("DetectionArea")
		area.set_deferred("monitoring", false)
		area.set_deferred("monitorable", false)

	var sprite: Sprite2D = parent_fish.sprite
	var arah: Vector2 = parent_fish.move_direction
	if arah == Vector2.ZERO:
		arah = Vector2.RIGHT
	arah = arah.normalized()
	# Golek ikut arah badan supaya pusingan nampak natural, bukan selalu ke kanan.
	var arah_golek: float = 1.0 if arah.x >= 0.0 else -1.0

	_bunga_mati()

	# Kilat putih pendek pada saat kena tembakan terakhir, kemudian warna
	# kemerahan sepanjang fasa menggelempar.
	if sprite:
		var kilat := create_tween()
		kilat.tween_property(sprite, "modulate", Color(2.4, 2.4, 2.4, 1.0), 0.06)
		kilat.tween_property(sprite, "modulate", Color(1.15, 0.7, 0.7, 1.0), 0.3)

	# Fasa 1: menggelempar macam ikan tercungap di luar air.
	await _fasa_menggelempar(arah, arah_golek)

	# Fasa 2: tenaga habis, badan terbalik dan hanyut sedikit.
	await _fasa_lemah(arah, arah_golek)

	# Tinggalkan mayat: semua hasil ikan kini datang daripada harvest mayat,
	# bukan drop terus semasa mati.
	tinggal_mayat()

	# Silang-lindah lembut: ikan pudar sementara mayat muncul.
	if sprite:
		var pudar := create_tween()
		pudar.tween_property(sprite, "modulate:a", 0.0, 0.3)
	await get_tree().create_timer(0.3).timeout
	parent_fish.queue_free()


# Fasa menggelempar: beberapa hentakan mengejut ke sisi (makin lemah),
# badan tersentak pusing dan sprite mengembang-mengempis seperti ikan
# yang kehabisan udara.
func _fasa_menggelempar(arah: Vector2, arah_golek: float) -> void:
	var sprite: Sprite2D = parent_fish.sprite
	var posisi_asas: Vector2 = parent_fish.global_position
	var rotasi_asas: float = parent_fish.rotation
	var skala_asas: Vector2 = sprite.scale if sprite else Vector2.ONE
	var sisi := arah.orthogonal()

	var bilangan := 4
	for i in range(bilangan):
		# Hentakan pertama paling kuat, seterusnya makin perlahan.
		var kuasa := 1.0 - float(i) / float(bilangan)
		var hala := 1.0 if i % 2 == 0 else -1.0

		var hentak := create_tween().set_parallel(true)
		hentak.tween_property(parent_fish, "global_position",
				posisi_asas + arah * (7.0 * kuasa) + sisi * (9.0 * kuasa * hala), 0.1) \
			.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		hentak.tween_property(parent_fish, "rotation",
				rotasi_asas + 0.28 * kuasa * arah_golek * hala, 0.1) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if sprite:
			hentak.tween_property(sprite, "scale", skala_asas * (1.0 + 0.16 * kuasa), 0.08) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		await hentak.finished

		var balik := create_tween().set_parallel(true)
		balik.tween_property(parent_fish, "global_position", posisi_asas, 0.1) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		balik.tween_property(parent_fish, "rotation", rotasi_asas, 0.1) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if sprite:
			# Badan mengempis sedikit selepas setiap hentakan (tercungap).
			balik.tween_property(sprite, "scale", skala_asas * (1.0 - 0.08 * kuasa), 0.1) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await balik.finished

	if sprite:
		var pulih := create_tween()
		pulih.tween_property(sprite, "scale", skala_asas, 0.12)
		await pulih.finished


# Fasa lemah: badan perlahan terbalik (cermin kiri-kanan sprite supaya perut
# ke atas), senget sedikit dan hanyut ikut arah renang terakhir.
func _fasa_lemah(arah: Vector2, arah_golek: float) -> void:
	var sprite: Sprite2D = parent_fish.sprite
	var posisi_akhir: Vector2 = parent_fish.global_position + arah * 14.0
	var senget: float = parent_fish.rotation + 0.14 * arah_golek

	var lembik := create_tween().set_parallel(true)
	lembik.tween_property(parent_fish, "global_position", posisi_akhir, 0.75) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	lembik.tween_property(parent_fish, "rotation", senget, 0.75) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if sprite:
		lembik.tween_property(sprite, "scale:x", -absf(sprite.scale.x), 0.6) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		lembik.tween_property(sprite, "modulate", Color(0.85, 0.9, 0.85, 1.0), 0.6)
	await lembik.finished


# Spawn mayat di posisi dan orientasi terakhir ikan. Jumlah harvest diset
# sebelum mayat masuk pokok supaya _ready mayat terus membaca nilai yang betul.
func tinggal_mayat() -> void:
	var ibu := parent_fish.get_parent()
	if ibu == null:
		return
	var mayat := MAYAT_GALAXY_FISH.instantiate()
	if mayat == null:
		return
	mayat.jumlah_harvest = maxi(max_hp, 1)
	ibu.add_child(mayat)
	if mayat is Node2D:
		(mayat as Node2D).global_position = parent_fish.global_position
		# Mayat kekal pada orientasi terakhir ikan sebelum mati.
		(mayat as Node2D).global_rotation = parent_fish.global_rotation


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
