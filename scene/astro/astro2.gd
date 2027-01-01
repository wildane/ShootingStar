extends CharacterBody2D

const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")

@onready var camera: Camera2D = $Camera2D
@onready var collision: CollisionShape2D = $CollisionShape2D

var target_pos: Vector2 = Vector2.ZERO
## ID lapisan kawasan pemain: 0 = luar (termasuk bumbung TheAquaHusk),
## 1 = dalam TheAquaHusk. Satu-satunya medan lapisan pada pemain.
var id_lapisan_kawasan: int = 0


## Tetapkan ID lapisan kawasan dan kemas kini collision mask dinding dalam.
func tetapkan_id_lapisan_kawasan(id: int) -> void:
	LapisanRef.tetapkan_id(self, id)


## Pulangkan ID lapisan ke luar (0) dan pulihkan collision mask asal.
func reset_lapisan_kawasan() -> void:
	LapisanRef.reset_pemain(self)

## Pusat kepala cut-out (kepala 87) dalam koordinat tempatan sprite aktif.
## Digunakan sebagai sandaran bila CutoutVisual tidak aktif.
const PUSAT_KEPALA_BASE := Vector2(0.0587188, -3.0620593)
const PUSAT_KEPALA_ANGKASA := Vector2(-0.1179188, 0.3129593)

func _ready() -> void:
	# Semua pemain astro2 (tempatan, proksi MP, bot/NPC) ikut resolver z
	# lapisan TheAquaHusk yang sama. Z asal disimpan sebelum diangkat.
	add_to_group(LapisanRef.GRUP_ENTITI_Z)
	LapisanRef.z_asal_entiti(self)
	_sediakan_komponen_tenaga()
	_sediakan_komponen_status()
	if bool(get_meta("local", true)):
		_sediakan_pemantau_berat()
		_sediakan_komponen_langkah()
	await get_tree().process_frame
	target_pos = global_position
	
	# Aktifkan kamera hanya untuk pemain tempatan (bukan pemain jauh).
	if camera and get_meta("local", true):
		camera.make_current()
		camera.enabled = true

## Selaraskan collider dengan siluet kepala cut-out yang sedang dipaparkan.
## Hanya geometri collider yang dikemas kini; gerakan dan kelajuan kekal.
func _physics_process(_delta: float) -> void:
	if _pos_pulih_menunggu_semak:
		_pos_pulih_menunggu_semak = false
		_pastikan_pos_pulih_bebas(_pos_platform_pulih)
	_kemas_kini_kolider()

# ==========================================================
# POSISI PULIH SELAMAT (SP & MP)
# ==========================================================
## Lapisan pejal yang menghalang pemain: dinding/bangunan (2), batu/alam (8)
## dan perabot/penghalang (16). Lapisan pemain lain (1) dan mob (128)
## diabaikan kerana server/exception mengurusnya.
const MASK_PEPEJAL_PULIH: int = 2 | 8 | 16
## Gelung carian titik bebas terdekat dari titik simpanan (jejari px).
const JEJARI_CARIAN_BEBAS: Array = [0.0, 3.0, 6.0, 9.0, 12.0, 16.0, 20.0, 24.0,
	28.0, 32.0, 36.0, 40.0, 46.0, 52.0, 60.0, 68.0, 80.0]
const BILANGAN_ARAH_CARIAN: int = 16

var _pos_pulih_menunggu_semak: bool = false
var _pos_platform_pulih: Vector2 = PlatformSpawn.POSISI_SPAWN

## Letak pemain di posisi pulih dan pastikan kapsul tidak bertindih collider
## pejal. Posisi dikekalkan jika sudah bebas. Jika bertindih, cari titik bebas
## terdekat; jika tiada, guna platform spawn selamat. Visual dan collider
## diselaraskan serta-merta supaya bingkai fizik pertama guna posisi betul.
func letak_pada_posisi_pulih(pos: Vector2, pos_platform: Vector2 = PlatformSpawn.POSISI_SPAWN) -> Vector2:
	# Teleport/pulih posisi sentiasa balik ke lapisan luar (ID 0).
	reset_lapisan_kawasan()
	_pos_platform_pulih = pos_platform
	global_position = pos
	_selaraskan_visual_dan_kolider()
	if collision != null and collision.shape != null and is_inside_tree():
		var ruang := get_world_2d().direct_space_state
		if ruang != null:
			var pos_bebas := _cari_titik_bebas(ruang, pos, pos_platform)
			if not pos_bebas.is_equal_approx(pos):
				global_position = pos_bebas
				_selaraskan_visual_dan_kolider()
	if self is CharacterBody2D:
		(self as CharacterBody2D).velocity = Vector2.ZERO
	# Semak sekali lagi pada bingkai fizik pertama (collider yang baru
	# ditambah semasa load mungkin belum berdaftar dalam ruang fizik).
	_pos_pulih_menunggu_semak = true
	return global_position

func _selaraskan_visual_dan_kolider() -> void:
	var visual := get_node_or_null("AuroraVisual")
	if visual != null and visual.has_method("_kemas_kini_lapisan"):
		visual.call("_kemas_kini_lapisan")
	_kemas_kini_kolider()

func _pastikan_pos_pulih_bebas(pos_platform: Vector2) -> void:
	if collision == null or collision.shape == null or not is_inside_tree():
		return
	var ruang := get_world_2d().direct_space_state
	if ruang == null:
		return
	var pos_kini := global_position
	_selaraskan_visual_dan_kolider()
	var pos_bebas := _cari_titik_bebas(ruang, pos_kini, pos_platform)
	if not pos_bebas.is_equal_approx(pos_kini):
		global_position = pos_bebas
		_selaraskan_visual_dan_kolider()
		if self is CharacterBody2D:
			(self as CharacterBody2D).velocity = Vector2.ZERO

## Cari titik terdekat yang kapsul pemain tidak bertindih collider pejal.
## Posisi asal dipulangkan tanpa perubahan jika sudah bebas.
func _cari_titik_bebas(ruang: PhysicsDirectSpaceState2D, pos: Vector2, pos_platform: Vector2) -> Vector2:
	# Transform relatif kolider (pusat kepala) ikut posisi root pemain.
	var tf_rel: Transform2D = global_transform.affine_inverse() * collision.global_transform
	var topeng: int = collision_mask & ~1 & ~128
	if topeng == 0:
		topeng = MASK_PEPEJAL_PULIH
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = collision.shape
	q.collision_mask = topeng
	q.collide_with_bodies = true
	q.collide_with_areas = false
	var kecuali: Array[RID] = [get_rid()]
	q.exclude = kecuali
	for r in JEJARI_CARIAN_BEBAS:
		var jejari: float = float(r)
		var bilangan: int = 1 if jejari <= 0.0 else BILANGAN_ARAH_CARIAN
		for i in bilangan:
			var calon: Vector2 = pos
			if jejari > 0.0:
				var sudut: float = TAU * float(i) / float(BILANGAN_ARAH_CARIAN)
				calon = pos + Vector2.RIGHT.rotated(sudut) * jejari
			q.transform = Transform2D(global_rotation, calon) * tf_rel
			if ruang.intersect_shape(q, 1).is_empty():
				return calon
	return pos_platform

func _kemas_kini_kolider() -> void:
	if collision == null:
		return
	var di_angkasa: bool = _di_angkasa()
	var spr := get_node_or_null("SpriteAngkasa" if di_angkasa else "SpriteBase") as Node2D
	var kepala := _kepala_cutout()
	if kepala != null and kepala.visible:
		collision.global_position = kepala.global_position
		if spr != null:
			collision.global_rotation = spr.global_rotation
		return
	if spr == null:
		return
	var pusat: Vector2 = PUSAT_KEPALA_ANGKASA if di_angkasa else PUSAT_KEPALA_BASE
	collision.global_position = spr.to_global(pusat)
	collision.global_rotation = spr.global_rotation

func _di_angkasa() -> bool:
	var sm := get_node_or_null("StateMachine")
	if sm == null:
		return false
	var semasa = sm.get("state_sekarang")
	if semasa == null:
		return false
	return str(semasa.name).to_lower().contains("angkasa")

func _kepala_cutout() -> Sprite2D:
	var vis := get_node_or_null("AuroraVisual")
	if vis == null:
		return null
	var cut := vis.get_node_or_null("CutoutVisual") as Node2D
	if cut == null or not cut.visible:
		return null
	var kepala := cut.get_node_or_null("CutKepala") as Sprite2D
	if kepala == null or not kepala.visible:
		return null
	return kepala

## Tenaga pemain: dipakai untuk bergerak di angkasa dan untuk tembakan drone.
func _sediakan_komponen_tenaga() -> void:
	if get_node_or_null("EnergyComponent") != null:
		return
	var tenaga := Node.new()
	tenaga.name = "EnergyComponent"
	tenaga.set_script(load("res://scene/astro/EnergyComponent.gd"))
	add_child(tenaga)

## Pemantau popup amaran berat (90% / >100%) untuk pemain tempatan sahaja.
func _sediakan_pemantau_berat() -> void:
	if get_node_or_null("PemantauBerat") != null:
		return
	var pemantau := Node.new()
	pemantau.name = "PemantauBerat"
	pemantau.set_script(load("res://scene/ui/PemantauBerat.gd"))
	add_child(pemantau)

## Bunyi langkah pemain tempatan sahaja (SP & MP). Pemain jauh tidak dapat
## komponen ini supaya bunyi tidak diduplikasi atau dihantar ke klien lain.
func _sediakan_komponen_langkah() -> void:
	if get_node_or_null("FootstepComponent") != null:
		return
	var langkah := Node.new()
	langkah.name = "FootstepComponent"
	langkah.set_script(load("res://scene/astro/FootstepComponent.gd"))
	add_child(langkah)

## Status hunger dan thirsty pemain (sama untuk SP dan cermin pemain jauh MP).
func _sediakan_komponen_status() -> void:
	if get_node_or_null("StatusPemain") != null:
		return
	var status := Node.new()
	status.name = "StatusPemain"
	status.set_script(load("res://scene/astro/StatusPemain.gd"))
	add_child(status)
