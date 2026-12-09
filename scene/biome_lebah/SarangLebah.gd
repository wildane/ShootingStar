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
@export var scene_ratu: PackedScene
@export var masa_marah: float = 9.0

@export_group("Bunyi")
@export var sela_dengung: float = 4.5
## Nama bunyi dengung sarang. Setiap koloni guna bunyi sendiri, jadi
## mendengar dengung sudah cukup untuk tahu koloni mana yang dekat.
@export var bunyi_dengung: String = "lebah"
@export var bunyi_amaran: String = "lebah_amaran"
@export var bunyi_ratu: String = "ratu"
@export var bunyi_habis: String = "pecah"

@export_group("Papan Nama")
## Nama koloni yang dipaparkan di atas sarang (kosong = tiada label).
@export var nama_koloni: String = ""

var madu: int = 0
var marah: float = 0.0
var ratu_keluar: bool = false
var habis: bool = false
## Sarang pasif semasa seluruh koloni mati (timer respawn 5 minit).
var pasif: bool = false

var _masa: float = 0.0
var _pemain_di_dalam: bool = false
var _masa_dengung: float = 0.0
var _label_pemasa: Label = null
var _skala_asal: Vector2 = Vector2.ONE

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")


func _ready() -> void:
	add_to_group("SarangLebah")
	madu = madu_awal
	if sprite:
		_skala_asal = sprite.scale
	_masa_dengung = randf_range(1.0, sela_dengung)
	_bina_pemasa()
	_bina_nama()
	body_entered.connect(_on_masuk)
	area_entered.connect(_on_masuk)
	body_exited.connect(_on_keluar)
	area_exited.connect(_on_keluar)


func _process(delta: float) -> void:
	marah = maxf(marah - delta, 0.0)

	# Dengung koloni yang bekerja di dalam sarang.
	_masa_dengung -= delta
	if _masa_dengung <= 0.0:
		_masa_dengung = sela_dengung + randf_range(-1.2, 1.8)
		if not habis:
			Sfx.mainkan_di(bunyi_dengung, global_position, -26.0, 0.8)

	if _pemain_di_dalam and not habis:
		_masa += delta
		if _masa >= sela_harvest:
			_masa = 0.0
			harvest()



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
	_semak_ratu()
	if madu <= 0:
		_habis()


# Lebah pekerja menyimpan nektar ke dalam sarang.
func tambah_madu(banyak: int) -> void:
	if habis:
		return
	madu = mini(madu + maxi(banyak, 0), madu_maks)


func ada_marah() -> bool:
	if pasif:
		return false
	return marah > 0.0


## Koloni dibangunkan (ada lebah ditembak): sarang marah serta-merta,
## melahirkan seorang pengawal, dan berdengung sebagai amaran.
func bangunkan(masa: float = 10.0) -> void:
	if habis or pasif:
		return
	marah = maxf(marah, masa)
	Sfx.mainkan_di(bunyi_amaran, global_position, -8.0)


## Koloni tenang: berhenti melahirkan pengawal dan berhenti menyerang.
## Dipanggil lebah yang patah balik (lihat Lebah._patah_balik).
func tenang() -> void:
	marah = 0.0


func baki_madu() -> int:
	return madu


## Sarang pasif: tiada amaran, tiada serangan. Timer respawn dipaparkan.
func set_pasif(nilai: bool) -> void:
	pasif = nilai
	marah = 0.0
	if _label_pemasa != null:
		_label_pemasa.visible = nilai


## Kemas kini teks timer respawn (baki saat).
func paparkan_pemasa(baki: float) -> void:
	if _label_pemasa == null:
		return
	var saat: int = int(ceilf(maxf(baki, 0.0)))
	_label_pemasa.text = "%02d:%02d" % [saat / 60, saat % 60]


func _bina_pemasa() -> void:
	_label_pemasa = Label.new()
	_label_pemasa.name = "PemasaRespawn"
	# Terletak betul-betul di atas badan sarang, bukan melayang jauh di atasnya.
	_label_pemasa.position = Vector2(-46.0, -54.0)
	_label_pemasa.custom_minimum_size = Vector2(92.0, 18.0)
	_label_pemasa.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_pemasa.z_as_relative = false
	_label_pemasa.z_index = 20
	_label_pemasa.visible = false
	_label_pemasa.text = "05:00"
	_label_pemasa.add_theme_font_size_override("font_size", 18)
	_label_pemasa.add_theme_color_override("font_color", Color(1.0, 0.86, 0.4))
	_label_pemasa.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.95))
	_label_pemasa.add_theme_constant_override("outline_size", 5)
	add_child(_label_pemasa)


## Label nama koloni di atas sarang supaya pemain tahu koloni mana dia lawan.
func _bina_nama() -> void:
	if nama_koloni.strip_edges().is_empty():
		return
	var label := Label.new()
	label.name = "NamaKoloni"
	label.position = Vector2(-90.0, -78.0)
	label.custom_minimum_size = Vector2(180.0, 20.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.z_as_relative = false
	label.z_index = 20
	label.text = nama_koloni.to_upper()
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0))
	label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.08, 0.95))
	label.add_theme_constant_override("outline_size", 4)
	add_child(label)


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
	# Lahir di dalam sarang tetapi di sisi yang jauh daripada pemain, supaya
	# badan ratu tidak muncul tepat pada pemain dan menolaknya.
	var hala := Vector2.UP
	var pemain := get_tree().get_first_node_in_group("Player")
	if is_instance_valid(pemain):
		var jauh: Vector2 = global_position - pemain.global_position
		if jauh.length() > 1.0:
			hala = jauh.normalized()
	ratu.global_position = global_position + hala.rotated(randf_range(-0.6, 0.6)) * randf_range(24.0, 44.0)
	if ibu.has_method("daftar_ratu"):
		ibu.daftar_ratu(ratu)
	Sfx.mainkan_di(bunyi_ratu, global_position, -5.0)
	print("[SarangLebah] Ratu lebah keluar mempertahankan sarang!")


func _habis() -> void:
	if habis:
		return
	habis = true
	madu = 0
	if sprite:
		sprite.modulate = Color(0.62, 0.56, 0.5, 1.0)
	# Sarang habis dijarah: koloni mengamuk 30s, kemudian boleh tenang semula.
	marah = maxf(marah, 30.0)
	Sfx.mainkan_di(bunyi_habis, global_position, -6.0)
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
