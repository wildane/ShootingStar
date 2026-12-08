extends Node2D

## Biome lebah: dibina sepenuhnya dalam kod supaya mudah dialih dan dilaras.
## Terdiri daripada nebula latar, satu sarang besar, bunga nektar, kristal
## madu hiasan, koloni lebah pekerja + pengawal, dan debu madu yang hanyut.

const BUNGA_TEX: Texture2D = preload("res://scene/biome_lebah/bunga_nektar.png")
const KRISTAL_TEX: Texture2D = preload("res://scene/biome_lebah/kristal_madu.png")
const NEBULA_TEX: Texture2D = preload("res://scene/biome_lebah/nebula_lebah.png")
const SARANG: PackedScene = preload("res://scene/biome_lebah/SarangLebah.tscn")
const PEKERJA: PackedScene = preload("res://scene/Mob/Lebah/LebahPekerja.tscn")
const PENGAWAL: PackedScene = preload("res://scene/Mob/Lebah/LebahPengawal.tscn")

@export_group("Saiz Biome")
@export var jejari_biome: float = 430.0
@export var jarak_bunga_min: float = 140.0
@export var jarak_bunga_maks: float = 340.0

@export_group("Isi Biome")
@export var jumlah_bunga: int = 8
@export var jumlah_kristal: int = 12
@export var jumlah_pekerja: int = 6
@export var jumlah_pengawal: int = 2
@export var jumlah_debu: int = 44

@export_group("Benih")
@export var benih: int = 20261208

var rng := RandomNumberGenerator.new()
var sarang: Node2D = null


func _ready() -> void:
	add_to_group("BiomeLebah")
	rng.seed = benih
	_bina_nebula()
	_bina_sarang()
	_bina_bunga()
	_bina_kristal()
	_bina_lebah(PEKERJA, jumlah_pekerja)
	_bina_lebah(PENGAWAL, jumlah_pengawal)
	_bina_debu()
	print("[BiomeLebah] siap: ", jumlah_bunga, " bunga, ", jumlah_pekerja, " pekerja, ",
		jumlah_pengawal, " pengawal")


func _bina_nebula() -> void:
	var latar := Sprite2D.new()
	latar.name = "NebulaLebah"
	latar.texture = NEBULA_TEX
	latar.z_index = -20
	latar.modulate = Color(1.0, 0.95, 0.88, 0.72)
	latar.scale = Vector2(1.7, 1.7)
	add_child(latar)


func _bina_sarang() -> void:
	sarang = SARANG.instantiate()
	add_child(sarang)
	sarang.global_position = global_position + Vector2(0.0, -20.0)


func _bina_bunga() -> void:
	for i in jumlah_bunga:
		var bunga := Sprite2D.new()
		bunga.name = "BungaNektar%d" % (i + 1)
		bunga.texture = BUNGA_TEX
		bunga.scale = Vector2.ONE * rng.randf_range(0.18, 0.28)
		bunga.z_index = -2
		bunga.rotation = rng.randf() * TAU
		add_child(bunga)
		var sudut := rng.randf() * TAU
		var jarak := rng.randf_range(jarak_bunga_min, jarak_bunga_maks)
		bunga.global_position = global_position + Vector2(cos(sudut), sin(sudut)) * jarak
		bunga.add_to_group("BungaNektar")

		# Bunga bergoyang perlahan dan berdenyut cahaya.
		var asas: float = bunga.rotation
		var goyang := create_tween().set_loops()
		goyang.tween_property(bunga, "rotation", asas + 0.08, rng.randf_range(1.6, 2.6)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		goyang.tween_property(bunga, "rotation", asas - 0.08, rng.randf_range(1.6, 2.6)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		goyang.tween_property(bunga, "rotation", asas, rng.randf_range(1.6, 2.6)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

		var cahaya := create_tween().set_loops()
		cahaya.tween_property(bunga, "modulate", Color(1.14, 1.1, 1.0, 1.0), rng.randf_range(1.0, 1.7)) \
			.set_trans(Tween.TRANS_SINE)
		cahaya.tween_property(bunga, "modulate", Color.WHITE, rng.randf_range(1.0, 1.7)) \
			.set_trans(Tween.TRANS_SINE)


func _bina_kristal() -> void:
	for i in jumlah_kristal:
		var kristal := Sprite2D.new()
		kristal.name = "KristalMadu%d" % (i + 1)
		kristal.texture = KRISTAL_TEX
		kristal.scale = Vector2.ONE * rng.randf_range(0.14, 0.26)
		kristal.z_index = -3
		kristal.rotation = rng.randf() * TAU
		kristal.modulate = Color(1.0, 0.95, 0.82, 0.95)
		add_child(kristal)
		var sudut := rng.randf() * TAU
		var jarak := rng.randf_range(90.0, jejari_biome * 0.95)
		kristal.global_position = global_position + Vector2(cos(sudut), sin(sudut)) * jarak
		kristal.add_to_group("KristalMadu")


func _bina_lebah(scene: PackedScene, bilangan: int) -> void:
	for i in bilangan:
		var lebah = scene.instantiate()
		add_child(lebah)
		var sudut := rng.randf() * TAU
		var jarak := rng.randf_range(40.0, 150.0)
		lebah.global_position = global_position + Vector2(cos(sudut), sin(sudut)) * jarak


func _bina_debu() -> void:
	var debu := CPUParticles2D.new()
	debu.name = "DebuMadu"
	debu.z_index = -4
	debu.amount = jumlah_debu
	debu.lifetime = 7.0
	debu.preprocess = 3.0
	debu.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	debu.emission_sphere_radius = jejari_biome * 0.85
	debu.direction = Vector2(0, -1)
	debu.spread = 180.0
	debu.gravity = Vector2.ZERO
	debu.initial_velocity_min = 2.0
	debu.initial_velocity_max = 10.0
	debu.scale_amount_min = 0.5
	debu.scale_amount_max = 1.6
	debu.color = Color(1.0, 0.82, 0.42, 0.55)
	add_child(debu)
	debu.emitting = true
