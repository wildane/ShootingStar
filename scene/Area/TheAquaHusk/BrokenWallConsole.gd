class_name BrokenWallConsole
extends Area2D

const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const DropComponentRef := preload("res://scene/Mob/DropComponent.gd")
const ShaderRef := preload("res://scene/Area/TheAquaHusk/BrokenWallConsole.gdshader")
const GlowShaderRef := preload("res://scene/Area/TheAquaHusk/BrokenWallConsoleGlow.gdshader")
const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")
const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")

## Konsol dinding rosak TheAquaHusk.
##
## - Melekat pada dinding; ketukan sentuh macam meteor: ketukan pertama
##   serta-merta, kemudian setiap `sela_harvest` saat sehingga 5 ketukan.
##   Hanya bila pemain berada dalam jarak sentuh dekat badan pejal konsol
##   (16x6 + margin 8 px macam BentukLombong.JIDAR_DETEKSI + jejari badan).
## - Syarat: sekurang-kurangnya satu tangan kosong (kiri/kanan/both); tangan
##   lagi satu boleh memegang Flashlight atau alat lain.
## - Setiap ketukan: satu roll DropComponent (1 item), jumlah 5 item; konsol
##   habis selepas ketukan ke-5 + animasi percikan api + SFX scrap/logam +
##   chime `dapat_item`.
## - Bila habis, BrokenWallConsoleSpawner membuang konsol selepas animasi dan
##   spawn semula di titik dinding rawak selepas respawn_time (SP & server MP
##   guna spawner yang sama; klien MP ikut state server).
## - Art top-view nipis (16x6 px, lebih kecil daripada player), diletak rata
##   pada muka dinding: titik spawn ada di muka dinding dan Sprite2D beralih
##   3 px ke arah dinding (offset -Y lokal, ikut rotasi titik) supaya panel
##   melekat pada dinding, bukan tergantung di ruang. Panel hampir tak nampak
##   dalam gelap. Bila disuluh kon Flashlight/lampu Gun atau bulatan cahaya
##   kecil keliling pemain (KegelapanAquaHusk.disuluh_konsol()): terang/tajam,
##   skrin cyan menyala dan lapisan Glow (26x10) hanya membocorkan sedikit
##   cyan dari tepi skrin.
## - Ada badan pejal StaticBody2D (16x6, layer 2 sama macam dinding) yang duduk
##   dalam ruang dinding supaya player tak boleh lintas/tembus konsol tanpa
##   menyekat ruang, bucu atau peluru.
## - Konsol yang disekat kegelapan tunjuk popup merah gelap
##   "Can't harvest in the dark". Konsol dengan dua tangan penuh tunjuk popup
##   merah "Needs one free hand" (had 700 ms).
## - SP dan MP berkongsi logik ketukan/roll DropComponent yang sama (lihat
##   DropComponent.gulung_scene dan BrokenWallConsole.gulung_drop_server).

signal diharvest(jumlah_item: int)
## Isyarat untuk spawner: konsol baru habis selepas ketukan ke-5.
signal konsol_habis()

const BUNYI_SCRAP: String = "retak"
const BUNYI_ITEM: String = "dapat_item"
## Logik ketukan macam meteor: 5 ketukan (2 HP setiap ketukan), 1 drop setiap
## ketukan, jumlah 5 item. SP dan server MP guna kaunter yang sama.
const KETUKAN_MAKS: int = 5
const HP_SETIAP_KETUKAN: int = 2
const HP_MAKS: int = KETUKAN_MAKS * HP_SETIAP_KETUKAN
const BILANGAN_DROP: int = 1
const JEJARI_BADAN_PEMAIN: float = 6.0

@export var id_konsol: int = 1
## Konsol dinding TheAquaHusk hanya berada di lantai bawah (ID 1).
@export var id_lapisan_kawasan: int = 1
@export var sela_harvest: float = 1.0
@export var jarak_harvest: float = 8.0 # Margin luar badan pejal, sama BentukLombong.JIDAR_DETEKSI
@export var jumlah_roll_drop: int = BILANGAN_DROP
@export var bunyi_scrap: String = BUNYI_SCRAP
@export var bunyi_item: String = BUNYI_ITEM
@export var masa_animasi: float = 0.45
@export var kecerahan_gelap: float = 0.85
@export var kecerahan_terang: float = 3.2

## Keadaan semasa untuk ujian/UI: true bila konsol sedang disuluh Flashlight.
var disuluh: bool = false
var jumlah_harvest: int = 0
var animasi_aktif: bool = false
## Kaunter ketukan macam meteor (hp 10, tolak 2 setiap ketukan = 5 ketukan).
var hp: int = HP_MAKS
var hp_maks: int = HP_MAKS
var baki_ketukan: int = KETUKAN_MAKS
var jumlah_ketukan: int = 0
var habis: bool = false

var _pemain_di_dalam: bool = false
var _pemain_harvest: Node2D = null
var _masa: float = 0.0
var _masa_animasi: float = 0.0
var _skala_asal: Vector2 = Vector2.ONE
var _rotasi_asal: float = 0.0
var _tween_anim: Tween = null

@onready var _sprite: Sprite2D = get_node_or_null("Sprite2D")
@onready var _glow: ColorRect = get_node_or_null("Glow") as ColorRect


func _ready() -> void:
	add_to_group("BrokenWallConsole")
	if _sprite != null:
		_skala_asal = _sprite.scale
		_rotasi_asal = _sprite.rotation
		_sediakan_material()
	_kemas_kini_glow(false)
	if NetworkManager.aktif or NetworkManager.mod_server:
		# Klien MP & server: sentuhan tidak diurus oleh collision tempatan.
		# Klien MP menghantar `konsol_harvest` melalui MultiplayerWorld.
		set_deferred("monitoring", false)
		set_deferred("monitorable", false)
		set_physics_process(false)
	_kemas_kini_cahaya()


func _sediakan_material() -> void:
	if _sprite == null:
		return
	if _sprite.material is ShaderMaterial:
		return
	var bahan := ShaderMaterial.new()
	bahan.shader = ShaderRef
	bahan.set_shader_parameter("kabur", 1.0)
	bahan.set_shader_parameter("kecerahan", kecerahan_gelap)
	_sprite.material = bahan


func _sediakan_glow() -> void:
	if _glow == null:
		return
	if _glow.material is ShaderMaterial:
		return
	var bahan := ShaderMaterial.new()
	bahan.shader = GlowShaderRef
	bahan.set_shader_parameter("keamatan", 0.0)
	_glow.material = bahan


## Lapisan glow cyan hanya menyala bila konsol disuluh kon Flashlight/lampu
## Gun atau bulatan cahaya kecil keliling pemain.
func _kemas_kini_glow(nilai: bool) -> void:
	if _glow == null:
		return
	_sediakan_glow()
	_glow.visible = nilai
	var bahan := _glow.material as ShaderMaterial
	if bahan != null:
		bahan.set_shader_parameter("keamatan", 1.0 if nilai else 0.0)


## Benar hanya dalam singleplayer; klien MP guna mesej konsol_harvest ke
## server dan server guna laluan _lombong_konsol.
func _boleh_harvest_tempatan() -> bool:
	return not NetworkManager.aktif and not NetworkManager.mod_server \
		and not bool(get_meta("dari_server", false))


## Cari kawasan TheAquaHusk yang memiliki sistem gelap/Flashlight.
func _cari_kawasan() -> Node:
	var nod := get_parent()
	while nod != null:
		if nod.has_method("disuluh_flashlight"):
			return nod
		nod = nod.get_parent()
	return null


func _process(delta: float) -> void:
	_kemas_kini_cahaya()
	if _masa_animasi > 0.0:
		_masa_animasi -= delta
		if _masa_animasi <= 0.0:
			_masa_animasi = 0.0
			animasi_aktif = false
			_pulih_sprite()
	if not _boleh_harvest_tempatan():
		_pemain_di_dalam = false
		_pemain_harvest = null
		return
	_kemas_kini_pemain_harvest(delta)


func _kemas_kini_cahaya() -> void:
	var kawasan := _cari_kawasan()
	if kawasan == null:
		return
	var lit: bool = false
	if kawasan.has_method("disuluh_konsol"):
		lit = bool(kawasan.call("disuluh_konsol", global_position))
	else:
		lit = bool(kawasan.call("disuluh_flashlight", global_position))
	set_disuluh_flashlight(lit)


## Tetapkan keadaan gelap/kabur atau terang/tajam pada shader konsol.
func set_disuluh_flashlight(nilai: bool) -> void:
	disuluh = nilai
	_kemas_kini_glow(nilai)
	if _sprite == null:
		return
	_sediakan_material()
	var bahan := _sprite.material as ShaderMaterial
	if bahan == null:
		return
	bahan.set_shader_parameter("kabur", 0.0 if nilai else 1.0)
	bahan.set_shader_parameter("kecerahan", kecerahan_terang if nilai else kecerahan_gelap)


func _cari_pemain_tempatan() -> Node2D:
	if not is_inside_tree():
		return null
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and is_instance_valid(p) and bool(p.get_meta("local", true)):
			return p as Node2D
	return null


## ID lapisan konsol (lantai bawah TheAquaHusk = 1).
func id_lapisan_konsol() -> int:
	return maxi(0, id_lapisan_kawasan)


## Benar bila pemain berada pada lapisan floor yang sama dengan konsol.
## Nod ujian lama tanpa medan/meta lapisan dianggap sah (tiada maklumat
## lapisan); pemain sebenar astro2 sentiasa ada id_lapisan_kawasan.
func lapisan_sama_dengan(pemain: Node) -> bool:
	if pemain == null or not is_instance_valid(pemain):
		return false
	var lap_pemain := -1
	if "id_lapisan_kawasan" in pemain:
		lap_pemain = maxi(0, int(pemain.get("id_lapisan_kawasan")))
	elif pemain.has_meta(LapisanRef.META_ID_LAPISAN):
		lap_pemain = maxi(0, int(pemain.get_meta(LapisanRef.META_ID_LAPISAN)))
	if lap_pemain < 0:
		return true
	return lap_pemain == id_lapisan_konsol()


## Pemain tempatan dalam jarak sentuh konsol (tanpa semak tangan kosong).
func _cari_pemain_dalam_jidar() -> Node2D:
	if not is_inside_tree():
		return null
	for p in get_tree().get_nodes_in_group("Player"):
		if not (p is Node2D) or not is_instance_valid(p):
			continue
		if not bool(p.get_meta("local", true)):
			continue
		if not lapisan_sama_dengan(p as Node):
			continue
		if dalam_jidar_harvest((p as Node2D).global_position):
			return p as Node2D
	return null


## Jarak bertanda dari titik dunia ke segi empat badan pejal konsol (16x6 di
## (0,-3)), dalam ruang tempatan konsol supaya ikut rotasi dinding.
func _jarak_ke_badan_konsol(pos_dunia: Vector2) -> float:
	var lokal := to_local(pos_dunia)
	var pusat := Vector2.ZERO
	var separuh := Vector2(8.0, 3.0)
	var badan := get_node_or_null("BadanPejal") as Node2D
	if badan != null:
		pusat = badan.position
		var cs := badan.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if cs != null:
			pusat += cs.position
			if cs.shape is RectangleShape2D:
				separuh = (cs.shape as RectangleShape2D).size * 0.5
	var terdekat := Vector2(
		clampf(lokal.x, pusat.x - separuh.x, pusat.x + separuh.x),
		clampf(lokal.y, pusat.y - separuh.y, pusat.y + separuh.y))
	return lokal.distance_to(terdekat)


## Jarak sentuh kongsi SP/MP: badan pejal konsol <= margin jarak_harvest
## (8 px, sama BentukLombong.JIDAR_DETEKSI) + jejari badan pemain.
func dalam_jidar_harvest(pos_dunia: Vector2) -> bool:
	return _jarak_ke_badan_konsol(pos_dunia) <= maxf(jarak_harvest, 0.0) + JEJARI_BADAN_PEMAIN


func _kemas_kini_pemain_harvest(delta: float) -> void:
	if habis:
		_pemain_di_dalam = false
		_pemain_harvest = null
		_masa = 0.0
		return
	var calon := _cari_pemain_dalam_jidar()
	if calon == null:
		_pemain_di_dalam = false
		_pemain_harvest = null
		_masa = 0.0
		return
	if SuluhanRef.konsol_disekat_gelap(calon, global_position):
		SuluhanRef.tunjuk_tolak(calon, "harvest", global_position)
		_pemain_di_dalam = false
		_pemain_harvest = null
		_masa = 0.0
		return
	if not EquipSenjataRef.tangan_kosong(calon):
		SuluhanRef.tunjuk_tolak(calon, "tangan", global_position)
		_pemain_di_dalam = false
		_pemain_harvest = null
		_masa = 0.0
		return
	if calon != _pemain_harvest:
		_pemain_harvest = calon
		_pemain_di_dalam = true
		_masa = 0.0
		harvest(calon)
		return
	_pemain_di_dalam = true
	_masa += delta
	if _masa >= maxf(sela_harvest, 0.05):
		_masa = 0.0
		harvest(calon)


## Guna satu ketukan (SP dan server MP). Pulangkan false bila konsol habis.
func ambil_ketukan() -> bool:
	if habis or baki_ketukan <= 0:
		return false
	baki_ketukan = maxi(baki_ketukan - 1, 0)
	hp = baki_ketukan * HP_SETIAP_KETUKAN
	jumlah_ketukan = KETUKAN_MAKS - baki_ketukan
	habis = baki_ketukan <= 0
	if habis:
		emit_signal("konsol_habis")
	return true


## Kemas kini kaunter daripada state server MP (tanpa menambah ketukan).
func pakai_baki_server(baki: int) -> void:
	baki_ketukan = clampi(baki, 0, KETUKAN_MAKS)
	hp = baki_ketukan * HP_SETIAP_KETUKAN
	jumlah_ketukan = KETUKAN_MAKS - baki_ketukan
	habis = baki_ketukan <= 0


## Satu ketukan tempatan SP: satu roll DropComponent (1 item), animasi,
## SFX scrap + chime item. Pulangkan true bila ketukan berlaku.
func harvest(pemain: Node = null) -> bool:
	if not _boleh_harvest_tempatan():
		return false
	if habis or baki_ketukan <= 0:
		return false
	var p: Node = pemain
	if p == null or not is_instance_valid(p):
		p = _cari_pemain_tempatan()
	if not (p is Node2D) or not dalam_jidar_harvest((p as Node2D).global_position):
		return false
	if not lapisan_sama_dengan(p as Node):
		return false
	if SuluhanRef.konsol_disekat_gelap(p as Node2D, global_position):
		SuluhanRef.tunjuk_tolak(p as Node2D, "harvest", global_position)
		return false
	if p != null and not EquipSenjataRef.tangan_kosong(p):
		SuluhanRef.tunjuk_tolak(p as Node2D, "tangan", global_position)
		return false
	var drop := get_node_or_null("DropComponent")
	if drop == null:
		return false
	var senarai = drop.get("drop_scenes")
	if typeof(senarai) != TYPE_ARRAY or (senarai as Array).is_empty():
		return false
	if not ambil_ketukan():
		return false
	drop.call("trigger_drop", 1)
	_masa = 0.0
	jumlah_harvest += 1
	main_animasi_harvest()
	_main_bunyi(true)
	emit_signal("diharvest", 1)
	return true


## Satu roll DropComponent (tepat 1 item) untuk server MP; pulangkan data
## drop JSON-safe. Tidak menyentuh InventoryManager atau kaunter ketukan.
func gulung_drop_server() -> Array:
	var hasil: Array = []
	var drop := get_node_or_null("DropComponent")
	if drop == null:
		return hasil
	var senarai = drop.get("drop_scenes")
	if typeof(senarai) != TYPE_ARRAY or (senarai as Array).is_empty():
		return hasil
	var peratus = drop.get("drop_percentages")
	var pilih: PackedScene = DropComponentRef.gulung_scene(senarai, peratus)
	var data: Dictionary = DropComponentRef.data_drop_scene(pilih)
	if not data.is_empty():
		hasil.append(data)
	return hasil


## Kesan harvest yang disiarkan server: semua klien main animasi + SFX
## scrap; pengharvest tempatan dapat chime `dapat_item` sekali.
func kesan_harvest_server(untuk_tempatan: bool = true) -> void:
	main_animasi_harvest()
	_main_bunyi(untuk_tempatan)


func _main_bunyi(termasuk_chime: bool = true) -> void:
	if bunyi_scrap != "":
		Sfx.mainkan_di(bunyi_scrap, global_position, -4.0)
	if termasuk_chime and bunyi_item != "":
		Sfx.mainkan_di(bunyi_item, global_position, -4.0)


func main_animasi_harvest() -> void:
	animasi_aktif = true
	_masa_animasi = maxf(masa_animasi, 0.05)
	if _sprite != null:
		if _tween_anim != null and _tween_anim.is_valid():
			_tween_anim.kill()
		_sprite.rotation = _rotasi_asal + 0.04
		_sprite.scale = _skala_asal * 1.06
		_tween_anim = create_tween()
		_tween_anim.tween_property(_sprite, "rotation", _rotasi_asal - 0.03, 0.08)
		_tween_anim.tween_property(_sprite, "rotation", _rotasi_asal, 0.12)
		_tween_anim.tween_property(_sprite, "rotation", _rotasi_asal,
			maxf(_masa_animasi - 0.20, 0.05))
		var t_skala := create_tween()
		t_skala.tween_property(_sprite, "scale", _skala_asal, _masa_animasi)
	_buat_percikan()


func _buat_percikan() -> void:
	var lama := get_node_or_null("PercikanApi")
	if lama != null:
		lama.queue_free()
	var p := CPUParticles2D.new()
	p.name = "PercikanApi"
	p.one_shot = true
	p.amount = 16
	p.lifetime = 0.45
	p.explosiveness = 0.95
	p.randomness = 0.4
	p.direction = Vector2(1, 0.3)
	p.spread = 75.0
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 95.0
	p.gravity = Vector2(0, 60)
	p.scale_amount_min = 1.2
	p.scale_amount_max = 2.4
	p.color = Color(1.0, 0.78, 0.25, 1.0)
	# Titik luka/wayar tercabut pada art top-view: sudut kanan bawah panel kecil
	# (Sprite2D beralih -3 px ke arah dinding).
	p.position = Vector2(4.0, -1.5)
	p.z_index = 2
	add_child(p)
	p.emitting = true


func _pulih_sprite() -> void:
	if _sprite == null:
		return
	if _tween_anim != null and _tween_anim.is_valid():
		_tween_anim.kill()
	_tween_anim = null
	_sprite.rotation = _rotasi_asal
	_sprite.scale = _skala_asal
