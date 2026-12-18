extends Node

## Nyawa lebah biome. Bila habis, lebah terbalik sekejap, tinggalkan mayat
## yang boleh di-harvest (macam mayat Galactic Fish), kemudian hilang.

@export_group("Health Settings")
@export var max_hp: int = 10

@export_group("Pemulihan")
## Nyawa yang pulih setiap saat bila robot tenang dekat sarang.
@export var regen_saat: float = 3.0

@export_group("Mayat")
@export var mayat_scene: PackedScene = preload("res://scene/Mob/Lebah/MayatLebah.tscn")
@export var jumlah_harvest_mayat: int = 2

@export_group("Bunyi")
@export var bunyi_cedera: String = "lebah_sengat"

var hp: int = 10
var _simpan_regen: float = 0.0
@onready var lebah = get_parent()


func _ready() -> void:
	hp = max_hp


func take_damage(amount: float) -> void:
	if lebah.is_dying:
		return
	# Hanya lebah yang ditembak ini yang marah; koloni tidak dibangunkan.
	hp -= int(amount)
	print("Lebah (", lebah.spesies, ") HP: ", hp, "/", max_hp)

	if hp <= 0:
		play_death_sequence()
		return

	if lebah.has_method("jadi_marah"):
		lebah.jadi_marah(7.0)
	if lebah.sprite:
		var tw := create_tween()
		tw.tween_property(lebah.sprite, "modulate", Color(2.0, 0.45, 0.35, 1.0), 0.08)
		tw.tween_property(lebah.sprite, "modulate", Color.WHITE, 0.18)


## Pulih sedikit demi sedikit. Dipanggil Lebah hanya semasa robot tenang dan
## berada dekat sarang, jadi kerosakan kekal sampai ia balik bercas.
func pulih(delta: float) -> void:
	if lebah.is_dying or hp >= max_hp:
		_simpan_regen = 0.0
		return
	_simpan_regen += regen_saat * delta
	if _simpan_regen < 1.0:
		return
	var tambah: int = int(_simpan_regen)
	_simpan_regen -= float(tambah)
	hp = mini(max_hp, hp + tambah)


func play_death_sequence() -> void:
	lebah.is_dying = true
	if lebah.has_method("hentikan_serangan"):
		lebah.hentikan_serangan()
	Sfx.mainkan_di(bunyi_cedera, lebah.global_position, -11.0, 0.85)
	if lebah.has_method("matikan"):
		lebah.matikan()

	var sprite: Sprite2D = lebah.sprite
	if sprite:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(lebah, "rotation", lebah.rotation + 0.7, 0.45) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(sprite, "scale", sprite.scale * 0.72, 0.45) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(sprite, "modulate", Color(0.8, 0.74, 0.62, 1.0), 0.3)

	await get_tree().create_timer(0.45).timeout

	tinggal_mayat()

	if sprite:
		var pudar := create_tween()
		pudar.tween_property(sprite, "modulate:a", 0.0, 0.25)
	await get_tree().create_timer(0.25).timeout
	lebah.queue_free()


## Animasi mati cermin klien: bunyi cedera/ratu dimainkan sendiri kerana
## bunyi biome tidak disiarkan server, visual sama seperti singleplayer,
## tanpa spawn mayat tempatan (mayat diurus server).
func mainkan_mati_klien() -> void:
	if lebah == null or not is_instance_valid(lebah) or lebah.is_dying:
		return
	lebah.is_dying = true
	if lebah.has_method("hentikan_serangan"):
		lebah.hentikan_serangan()
	Sfx.mainkan_di(bunyi_cedera, lebah.global_position, -11.0, 0.85)
	if str(lebah.spesies) == "ratu":
		var bunyi_ratu := str(lebah.bunyi_ratu)
		if bunyi_ratu != "":
			Sfx.mainkan_di(bunyi_ratu, lebah.global_position, -7.0, 0.95)
	var sprite: Sprite2D = lebah.sprite
	if sprite:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(lebah, "rotation", lebah.rotation + 0.7, 0.45) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(sprite, "scale", sprite.scale * 0.72, 0.45) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(sprite, "modulate", Color(0.8, 0.74, 0.62, 1.0), 0.3)
	await get_tree().create_timer(0.45).timeout
	if not is_instance_valid(lebah):
		return
	if sprite:
		var pudar := create_tween()
		pudar.tween_property(sprite, "modulate:a", 0.0, 0.25)
	await get_tree().create_timer(0.25).timeout
	if is_instance_valid(lebah):
		lebah.set_meta("mati_klien_selesai", true)
		lebah.queue_free()


func tinggal_mayat() -> void:
	if mayat_scene == null:
		return
	var ibu := lebah.get_parent()
	if ibu == null:
		return
	var mayat := mayat_scene.instantiate()
	if mayat == null:
		return
	mayat.jumlah_harvest = maxi(jumlah_harvest_mayat, 1)
	ibu.add_child(mayat)
	if mayat is Node2D:
		(mayat as Node2D).global_position = lebah.global_position
		(mayat as Node2D).global_rotation = lebah.global_rotation
	# Mayat guna tekstur dan saiz lebah hidup supaya bentuknya sama.
	var sprite: Sprite2D = lebah.sprite
	if sprite and mayat.has_method("guna_rupa"):
		mayat.guna_rupa(sprite, lebah._skala_asal)
