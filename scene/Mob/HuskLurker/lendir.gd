extends Area2D

const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")

# ==========================================================
# LENDIR - projektil Husk Lurker (jarak dekat)
# Terbang lurus jarak pendek, lepas tu PECAH jadi cebisan lendir.
# ==========================================================

@export var kelajuan: float = 125.0
@export var jarak_maksimum: float = 170.0
@export var hayat: float = 2.0
@export var kerosakan: int = 1
## ID lapisan kawasan penembak (mob TheAquaHusk = 1). Lendir hanya cedera
## pemain dengan ID lapisan yang sama.
var id_lapisan_penembak: int = 1

@export_group("Kesan Pecah")
@export var bilangan_cebisan: int = 6
@export var jarak_cebisan: float = 22.0

var arah: Vector2 = Vector2.RIGHT
var jarak_dilalui: float = 0.0
var masa_hidup: float = 0.0
var sudah_pecah: bool = false
## Klien multiplayer: hantar visual sahaja (tiada collision/damage tempatan).
var visual_mp: bool = false
## Bila lendir ditembak raider ke arah struktur pangkalan: callable ini dipanggil
## semasa lendir PECAH (kena sesuatu atau habis jarak), jadi struktur barulah
## hancur - bukan terus hilang bila raider menembak.
var sasaran_hancur: Callable = Callable()
## Badan yang terlanggar (untuk tahu dinding grid mana yang pecah).
var badan_kena: Node = null

@onready var sprite: Sprite2D = $Sprite2D

func _ready() -> void:
	# Z lendir ikut id_lapisan_penembak melalui resolver z TheAquaHusk:
	# lendir mob dalam (ID 1) kekal < 50; lendir luar (ID 0) di atas bumbung > 50.
	LapisanRef.daftar_entiti_z(self)
	LapisanRef.z_asal_entiti(self)
	if NetworkManager.mod_server:
		add_to_group("LendirServer")
	if visual_mp:
		collision_layer = 0
		collision_mask = 0
		set_deferred("monitoring", false)
		set_deferred("monitorable", false)
		return
	body_entered.connect(_on_body_entered)

func tembak(hala: Vector2, dmg: int = 1) -> void:
	Sfx.mainkan_di("lendir", global_position, -10.0)
	arah = hala.normalized()
	kerosakan = dmg
	rotation = arah.angle()

# Raider tembak struktur pangkalan: lendir terbang sejauh jarak ke sasaran,
# kemudian pecah dan barulah sasaran itu musnah.
func tembak_struktur(hala: Vector2, jarak: float, hancur: Callable) -> void:
	jarak_maksimum = maxf(20.0, jarak + 6.0)
	sasaran_hancur = hancur
	tembak(hala, 1)

func _physics_process(delta: float) -> void:
	if sudah_pecah:
		return

	var langkah: float = kelajuan * delta
	if _bergerak_dengan_collision(arah * langkah):
		return
	jarak_dilalui += langkah
	masa_hidup += delta

	# Denyut kecil semasa terbang
	if sprite:
		var denyut: float = 1.0 + sin(masa_hidup * 22.0) * 0.12
		sprite.scale = Vector2(0.5, 0.5) * denyut

	if jarak_dilalui >= jarak_maksimum or masa_hidup >= hayat:
		_pecah()

## Gerak dengan sapuan ray berbilang supaya lendir tidak tembus player atau
## struktur walaupun bergerak laju. Pulang true jika lendir pecah/berhenti.
func _bergerak_dengan_collision(gerak: Vector2) -> bool:
	if gerak.length_squared() <= 0.000001:
		return false
	var dunia := get_world_2d()
	var ruang := dunia.direct_space_state if dunia != null else null
	if ruang == null or collision_mask == 0:
		global_position += gerak
		return false
	var asal: Vector2 = global_position
	var akhir: Vector2 = asal + gerak
	var serenjang: Vector2 = arah.orthogonal()
	var radius: float = 5.5
	var hit_terbaik: Dictionary = {}
	var jarak_terbaik: float = INF
	for offset in [0.0, -radius, radius]:
		var mula: Vector2 = asal + serenjang * offset
		var tamat: Vector2 = akhir + serenjang * offset
		var query := PhysicsRayQueryParameters2D.create(mula, tamat, collision_mask)
		query.collide_with_bodies = true
		query.collide_with_areas = false
		query.exclude = [get_rid()]
		var hit: Dictionary = ruang.intersect_ray(query)
		if hit.is_empty():
			continue
		var titik: Vector2 = hit.get("position", tamat)
		var jarak: float = mula.distance_to(titik)
		if jarak < jarak_terbaik:
			jarak_terbaik = jarak
			hit_terbaik = hit
	if hit_terbaik.is_empty():
		global_position = akhir
		return false
	var collider = hit_terbaik.get("collider", null)
	if collider is Node:
		global_position = hit_terbaik.get("position", akhir)
		_cuba_kena_badan(collider as Node)
		if sudah_pecah:
			return true
	# Badan diabaikan (cth: sesama musuh atau pemain mati): teruskan gerak.
	global_position = akhir
	return false

# Lendir yang terlanggar tile grid binaan (dinding/pintu) merosakkannya.
func _serang_struktur(body: Node) -> void:
	if not body.has_meta("grid_sel"):
		return
	var grid := get_tree().get_first_node_in_group("BuildGrid")
	if grid != null and grid.has_method("kena_serangan"):
		grid.call("kena_serangan", body.get_meta("grid_sel"))

func _on_body_entered(body: Node) -> void:
	_cuba_kena_badan(body)

## Proses badan yang terkena lendir. Pulang true jika lendir pecah/berhenti.
func _cuba_kena_badan(body: Node) -> bool:
	if sudah_pecah or not is_instance_valid(body):
		return false

	# Jangan cedera sesama sendiri
	if body.is_in_group("enemy") or body.is_in_group("enemies"):
		return false

	# Pemain mati masih dalam scene: lendir terbang lepas, tidak kena sesiapa.
	if not SasaranPemain.hidup(body):
		return false

	# Lapisan kawasan: lendir mob bawah (ID 1) tidak cedera pemain bumbung (ID 0).
	if body.is_in_group("Player") or ("id_lapisan_kawasan" in body):
		if LapisanRef.id_dari_nod(body) != id_lapisan_penembak:
			return false
		if bool(body.get_meta("sedang_transisi", false)):
			return false

	# Kapal angkasa: badan fiziknya menerima kerosakan untuk pemain di dalam.
	if body.has_method("take_damage"):
		body.take_damage(kerosakan)
		print("Lendir: kena kapal! (-", kerosakan, " hp)")
		_pecah()
		return true

	# Dinding / objek pejal -> lendir pecah (dan struktur yang kena hancur)
	if body is StaticBody2D:
		badan_kena = body
		# Lendir yang tersasar pada dinding/pintu pangkalan (contoh: player dok
		# di tepi dinding) tetap merosakkan struktur itu.
		if not sasaran_hancur.is_valid():
			_serang_struktur(body)
		_pecah()
		return true

	if body.has_node("HealthComponent"):
		var hc = body.get_node("HealthComponent")
		if hc.has_method("take_damage"):
			hc.take_damage(kerosakan, true)
			print("Lendir: kena player! (-", kerosakan, " hp)")
			_pecah()
			return true

	if body.has_method("take_damage"):
		body.take_damage(kerosakan)
		print("Lendir: kena player! (-", kerosakan, " hp)")
		_pecah()
		return true

	if "health" in body:
		body.health -= kerosakan
		print("Lendir: kena player! (-", kerosakan, " hp)")
		_pecah()
		return true
	return false

# --- SPLAT: blob kembang, pudar, + cebisan terbang ---
func _pecah() -> void:
	if sudah_pecah:
		return
	sudah_pecah = true

	# Struktur sasaran hancur sekarang - bukan semasa raider menembak.
	if sasaran_hancur.is_valid():
		var panggil := sasaran_hancur
		sasaran_hancur = Callable()
		panggil.call(badan_kena)
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	set_physics_process(false)

	if sprite:
		sprite.global_rotation = 0.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(sprite, "scale", sprite.scale * 1.7, 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(sprite, "modulate:a", 0.0, 0.3)

	for i in range(bilangan_cebisan):
		_buat_cebisan(i)

	await get_tree().create_timer(0.34).timeout
	if is_instance_valid(self):
		queue_free()

func _buat_cebisan(indeks: int) -> void:
	if sprite == null or sprite.texture == null:
		return

	var induk := get_parent()
	if induk == null:
		return

	var cebisan := Sprite2D.new()
	cebisan.texture = sprite.texture
	cebisan.z_index = z_index
	induk.add_child(cebisan)
	cebisan.global_position = global_position
	cebisan.global_rotation = 0.0

	# Saiz rawak kecil
	var saiz_awal: float = randf_range(0.12, 0.3)
	cebisan.scale = Vector2(saiz_awal, saiz_awal)

	# Arah semburan: ke belakang sedikit (pantulan) + serakan ke semua arah
	var sudut_sisi: float = (TAU / float(max(1, bilangan_cebisan))) * float(indeks)
	var serakan: Vector2 = Vector2.RIGHT.rotated(sudut_sisi) * randf_range(0.45, 1.0)
	var hala: Vector2 = (-arah * 0.55 + serakan).normalized()
	var jarak: float = randf_range(jarak_cebisan * 0.4, jarak_cebisan)

	var tw := cebisan.create_tween().set_parallel(true)
	tw.tween_property(cebisan, "global_position", global_position + hala * jarak, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(cebisan, "scale", Vector2(0.02, 0.02), 0.3)
	tw.tween_property(cebisan, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(cebisan.queue_free)
