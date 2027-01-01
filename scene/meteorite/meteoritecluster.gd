# ==========================================================
# FAIL: meteoritecluster.gd (Versi Penuh Bersatu - Bebas Ralat)
# ==========================================================
extends Area2D

const BentukLombongRef := preload("res://scene/meteorite/bentuk_lombong.gd")
const AnimasiMasukRef := preload("res://scene/kesan/AnimasiMasuk.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const DurabilityRef := preload("res://scene/Item/Durability.gd")
const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")
const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")

# Kelajuan perlahan mengikut kod base asal anda
var speed: float = 0.03
var rotation_speed: float = 0.03
var direction: Vector2 = Vector2.RIGHT
var max_radius: float = 300.0

# Menggunakan kedudukan global untuk ketepatan 100%
var global_center_position: Vector2 = Vector2.ZERO

# Pembolehubah untuk Mekanik Perlombongan (Mining HP)
# 10 unit HP = 1 drop setiap unit. Pemain berjalan kaki tolak 2 HP setiap
# ketukan (5 ketukan = 5 drop); kapal lombong tolak 1 HP setiap 0.5 saat
# (10 ketukan = 10 drop).
var hp: int = 10
const HP_SETIAP_KETUKAN_PEMAIN: int = 2
var is_being_mined: bool = false
var mine_timer: float = 0.0
var _pemain_sentuh: Node2D = null

# Berapa kali meteor ini dipukul. Tutorial membancuh kiraan ini untuk tahu
# pemain sudah mula melombong.
var jumlah_dilombong: int = 0

# Retak yang muncul sikit-sikit bila HP berkurang
var hp_maks: int = 10
var _keretakan: Array[Sprite2D] = []

# Gegaran sikit masa sedang dilombong (dan sentakan kecil setiap ketukan)
var _gegar_kuat: float = 0.0
const GEGAR_LOMBONG: float = 0.35
const GEGAR_KETUKAN: float = 1.6
const GEGAR_REDUP: float = 4.0

# Kilat pendek setiap kali meteor dipukul (bukan strobo berulang)
var _kilat_timer: float = 0.0
const MASA_KILAT: float = 0.09
const WARNA_KILAT: Color = Color(1.8, 1.8, 1.8)

@onready var sprite: Sprite2D = $Sprite2D 
@onready var spark_vfx: CPUParticles2D = $SparkVFX 

## Server multiplayer: HP meteorit hanya diubah oleh _lombong_meteorit
## (mesej "lombong" klien), bukan oleh sentuhan proksi pemain. Sama dengan
## SarangLebah/MayatMob: proksi dalam group Player tidak boleh mencetuskan
## perlombongan tempatan (yang menjatuhkan item ke inventori server).
func _mod_server() -> bool:
	return NetworkManager.mod_server

func _ready() -> void:
	# Kumpulan ini dipakai tutorial untuk menunjuk meteor terdekat.
	add_to_group("Meteorit")
	_sedia_poligon_sentuh()
	direction = Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized()
	rotation_speed = randf_range(-0.1, 0.1)
	
	hp_maks = hp
	_keretakan.clear()
	for nama in ["Crack1", "Crack2", "Crack3", "Crack4"]:
		var retak := get_node_or_null(nama) as Sprite2D
		if retak:
			retak.visible = false
			_keretakan.append(retak)
	
	# Menyambung isyarat perlanggaran (tidak pada server: elak proksi pemain
	# mencetuskan lombong tempatan di dunia server).
	if _mod_server():
		set_deferred("monitoring", false)
		set_deferred("monitorable", false)
	else:
		body_entered.connect(_on_objek_masuk)
		body_exited.connect(_on_objek_keluar)
		area_entered.connect(_on_objek_masuk)
		area_exited.connect(_on_objek_keluar)
	
	if spark_vfx:
		spark_vfx.emitting = false
		spark_vfx.visible = false
	if _boleh_tidur():
		set_physics_process(false)

## Poligon area sentuh (root Area2D) dikembangkan keluar sebanyak
## JIDAR_DETEKSI px dari siluet sebenar. StaticBody2D kekal siluet penuh,
## jadi pemain masuk area detection dahulu sebelum collide dengan batu.
func _sedia_poligon_sentuh() -> void:
	var bentuk := get_node_or_null("CollisionPolygon2D") as CollisionPolygon2D
	if bentuk == null or bentuk.polygon.size() < 3:
		return
	bentuk.polygon = BentukLombongRef.poligon_kembang(
		bentuk.polygon, BentukLombongRef.JIDAR_DETEKSI)

# Pergerakan dibuat dalam tick fizik, bukan tick render. Badan pejal meteorit
# (StaticBody2D) mesti bergerak pada masa yang sama dengan pemain supaya
# pengesanan perlanggaran tidak menggunakan posisi lama.
func _boleh_tidur() -> bool:
	var cermin: bool = bool(get_meta("dari_server", false))
	if _pemain_sentuh != null and is_instance_valid(_pemain_sentuh):
		return false
	if is_being_mined or _gegar_kuat > 0.0 or _kilat_timer > 0.0:
		return false
	if cermin:
		return true
	return speed == 0.0 and rotation_speed == 0.0

func _physics_process(delta: float) -> void:
	var cermin: bool = bool(get_meta("dari_server", false))
	if not cermin:
		global_position += direction * speed * delta
		rotate(rotation_speed * delta)
		
		var jarak_dari_pusat = global_position.distance_to(global_center_position)
		
		if jarak_dari_pusat > max_radius:
			global_position = global_center_position + (global_position - global_center_position).normalized() * max_radius
			direction = (global_center_position - global_position).normalized()
			direction = (direction + Vector2(randf_range(-0.1, 0.1), randf_range(-0.1, 0.1))).normalized()

	# Syarat arah hadap (SP/MP sama): mula dan terus melombong hanya bila
	# pemain yang bersentuh mengadap meteorit. Pemain yang pusing ke belakang
	# atau bahu/sisi tidak merosakkan meteorit.
	_kemas_kini_lombong_pemain()

	# Perlombongan tetap berjalan pada meteorit cermin: HP disahkan oleh
	# server melalui mesej "lombong".
	# Cermin (dari_server): HP dipegang server. Klien hantar ketukan melalui
	# MultiplayerWorld/MiningShip; meteorit cermin tidak boleh tolak HP sendiri.
	if is_being_mined and not cermin:
		_gegar_kuat = maxf(_gegar_kuat, GEGAR_LOMBONG)
		mine_timer += delta
		var sm_min := get_node_or_null("/root/SkillManager")
		var faktor_min: float = clampf(float(sm_min.call("darab", "mining_speed")), 0.2, 2.0) if sm_min != null else 1.0
		var tangan_tool: String = ""
		if _pemain_sentuh != null and is_instance_valid(_pemain_sentuh):
			tangan_tool = EquipSenjataRef.tangan_untuk_aksi(_pemain_sentuh, "lombong")
		var sela: float = EquipSenjataRef.sela_aksi(1.0 / faktor_min, tangan_tool != "")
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

	# Gegaran: offset rawak yang mengecil semula ke kedudukan asal
	_gegar_kuat = maxf(0.0, _gegar_kuat - delta * GEGAR_REDUP)
	_set_gegar(Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _gegar_kuat)

	# Padam kilat selepas seketika
	if _kilat_timer > 0.0:
		_kilat_timer = max(0.0, _kilat_timer - delta)
		if _kilat_timer == 0.0:
			if sprite:
				sprite.modulate = Color.WHITE
			if spark_vfx and not is_being_mined:
				spark_vfx.emitting = false
				spark_vfx.visible = false
	if _boleh_tidur():
		if sprite:
			sprite.position = Vector2.ZERO
		for retak in _keretakan:
			retak.position = Vector2.ZERO
		set_physics_process(false)

## Sentakan kecil bila gerudi Mining Ship mengetuk. Hanya rupa (sprite dan
## lapisan retak) yang bergerak; kedudukan global tidak berubah, jadi meteor
## tidak hanyut.
func gegar_dari_kapal() -> void:
	set_physics_process(true)
	_gegar_kuat = maxf(_gegar_kuat, GEGAR_KETUKAN)


## Hentikan sentakan serta-merta dan pulangkan rupa ke tempat asal.
func hentikan_gegar() -> void:
	_gegar_kuat = 0.0
	_set_gegar(Vector2.ZERO)


# Alih sprite meteor dan lapisan retak serentak supaya nampak bergegar.
func _set_gegar(ofset: Vector2) -> void:
	if sprite:
		sprite.position = ofset
	for retak in _keretakan:
		retak.position = ofset

# Retak ditambah mengikut nisbah HP yang hilang (1 hingga 4 lapis).
func _kemas_kini_keretakan() -> void:
	var nisbah: float = float(hp_maks - hp) / float(maxi(hp_maks, 1))
	var hilang: int = clampi(ceili(nisbah * float(_keretakan.size())), 0, _keretakan.size())
	for i in _keretakan.size():
		_keretakan[i].visible = i < hilang

func _kilat() -> void:
	set_physics_process(true)
	if sprite:
		sprite.modulate = WARNA_KILAT
	_kilat_timer = MASA_KILAT
	if spark_vfx:
		spark_vfx.emitting = true
		spark_vfx.visible = true

## jatuhkan_item = false dipakai server bila klien yang melombong; klien
## itu sendiri yang menjatuhkan item secara tempatan.
func take_damage(jatuhkan_item: bool = true) -> void:
	if AnimasiMasukRef.sedang_masuk(self):
		return
	if _pemain_sentuh != null and is_instance_valid(_pemain_sentuh) \
			and SuluhanRef.aksi_disekat_gelap(_pemain_sentuh, global_position, self):
		SuluhanRef.tunjuk_tolak(_pemain_sentuh, "lombong", global_position)
		_henti_melombong(_pemain_sentuh)
		return
	set_physics_process(true)
	hp = maxi(hp - HP_SETIAP_KETUKAN_PEMAIN, 0)
	jumlah_dilombong += 1
	print("MELOMBONG -> Baki HP Meteorite: ", hp)
	
	_kemas_kini_keretakan()
	_kilat()
	_gegar_kuat = maxf(_gegar_kuat, GEGAR_KETUKAN)
	# Bunyi ketuk lombong lama diganti gelung gerudi (LombongVisual) dan
	# chime +1 (dapat_item) apabila item dijatuhkan.
	if jatuhkan_item:
		_jatuhkan_item()
	# Mesej "lombong" untuk meteorit cermin dihantar oleh MultiplayerWorld
	# (jalan kaki) atau MiningShipActual (kapal), bukan di sini.
	
	if hp <= 0:
		destroy()

func _jatuhkan_item() -> void:
	var drop_comp = find_child("DropComponent", true, false)
	if drop_comp != null and drop_comp.has_method("trigger_drop"):
		var guna_alat: bool = true
		if _pemain_sentuh != null and is_instance_valid(_pemain_sentuh):
			guna_alat = EquipSenjataRef.tangan_untuk_aksi(_pemain_sentuh, "lombong") != ""
		var banyak: int = EquipSenjataRef.jumlah_drop_untuk_aksi(1, guna_alat)
		drop_comp.trigger_drop(banyak)
		Sfx.mainkan_di("dapat_item", global_position, -4.0)
	else:
		print("Sistem Meteor: AMARAN! Tiada DropComponent diletakkan sebagai anak di Inspector!")

## Semakan arah hadap + sentuh yang sedang aktif. Dipanggil bila pemain
## masuk area detection dan setiap bingkai fizik semasa masih bersentuh.
func _kemas_kini_lombong_pemain() -> void:
	if _mod_server():
		_pemain_sentuh = null
		if is_being_mined:
			_henti_melombong(null)
		return
	if AnimasiMasukRef.sedang_masuk(self):
		return
	var pemain := _pemain_sentuh
	if pemain == null or not is_instance_valid(pemain):
		_pemain_sentuh = null
		if is_being_mined:
			_henti_melombong(null)
		return
	if SuluhanRef.sasaran_lapisan_asing(pemain, self):
		_pemain_sentuh = null
		if is_being_mined:
			_henti_melombong(pemain)
		if pemain.has_meta("batu_lombong_aktif") and pemain.get_meta("batu_lombong_aktif") == self:
			pemain.remove_meta("batu_lombong_aktif")
		if bool(get_meta("dari_server", false)) and pemain.has_meta("sentuh_meteorit") \
				and str(pemain.get_meta("sentuh_meteorit")) == str(get_meta("id_server", "")):
			pemain.remove_meta("sentuh_meteorit")
		return
	var mengadap: bool = BentukLombongRef.pemain_mengadap_lombong(pemain, self) \
			and EquipSenjataRef.boleh_aksi_tangan(pemain, "lombong")
	if mengadap and SuluhanRef.aksi_disekat_gelap(pemain, global_position, self):
		if is_being_mined:
			_henti_melombong(pemain)
		if pemain.has_meta("batu_lombong_aktif") and pemain.get_meta("batu_lombong_aktif") == self:
			pemain.remove_meta("batu_lombong_aktif")
		if bool(get_meta("dari_server", false)) and pemain.has_meta("sentuh_meteorit") \
				and str(pemain.get_meta("sentuh_meteorit")) == str(get_meta("id_server", "")):
			pemain.remove_meta("sentuh_meteorit")
		SuluhanRef.tunjuk_tolak(pemain, "lombong", global_position)
		return
	if bool(get_meta("dari_server", false)):
		# Meteorit cermin (dari_server): sentuhan hanya tanda aktif dan mula
		# ketuk (MultiplayerWorld hantar mesej "lombong"). HP dan drop datang
		# dari server melalui mesej "dunia"/"drop" sahaja.
		if mengadap:
			pemain.set_meta("sentuh_meteorit", str(get_meta("id_server", "")))
		elif pemain.has_meta("sentuh_meteorit") \
				and str(pemain.get_meta("sentuh_meteorit")) == str(get_meta("id_server", "")):
			pemain.remove_meta("sentuh_meteorit")
		return
	if mengadap:
		if is_being_mined:
			return
		if pemain.has_meta("batu_lombong_aktif"):
			var meteor_lain = pemain.get_meta("batu_lombong_aktif")
			if is_instance_valid(meteor_lain) and meteor_lain != self:
				return
		pemain.set_meta("batu_lombong_aktif", self)
		is_being_mined = true
		mine_timer = 0.0
		set_physics_process(true)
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
	if spark_vfx:
		spark_vfx.emitting = false
		spark_vfx.visible = false


func _on_objek_masuk(target: Node2D) -> void:
	if _mod_server():
		return
	# Pemain dalam kapal tidak boleh melombong. Dia kena turun dulu.
	if target.is_in_group("DalamKapal"):
		return
	# Proksi pemain jauh/bot bukan kawalan tempatan; jangan cetuskan sentuhan
	# atau popup tempatan pada klien pemain ini.
	if target.has_meta("local") and not bool(target.get_meta("local")):
		return
	if target.name == "Player" or target.is_in_group("Player"):
		_pemain_sentuh = target
		_kemas_kini_lombong_pemain()
		set_physics_process(true)

func _on_objek_keluar(target: Node2D) -> void:
	if target.name == "Player" or target.is_in_group("Player"):
		if target == _pemain_sentuh:
			_pemain_sentuh = null
		if target.has_meta("batu_lombong_aktif") and target.get_meta("batu_lombong_aktif") == self:
			target.remove_meta("batu_lombong_aktif")
		if target.has_meta("sentuh_meteorit") and str(target.get_meta("sentuh_meteorit")) == str(get_meta("id_server", "")):
			target.remove_meta("sentuh_meteorit")
			
		if is_being_mined:
			is_being_mined = false
			if spark_vfx:
				spark_vfx.emitting = false
				spark_vfx.visible = false

func destroy() -> void:
	print("Sistem Meteor: Meteor hancur!")
	Sfx.mainkan_di("pecah", global_position, -3.0)

	# Tiada serpihan atau pecahan: meteor terus hilang bila HP habis.

	# Pembersihan metadata keselamatan
	var players = get_tree().get_nodes_in_group("Player")
	for p in players:
		if p.has_meta("batu_lombong_aktif") and p.get_meta("batu_lombong_aktif") == self:
			p.remove_meta("batu_lombong_aktif")
			
	var main_scene = get_tree().current_scene
	if main_scene:
		var spaceship = main_scene.find_child("SpaceShip", true, false)
		if spaceship and spaceship.has_meta("batu_lombong_aktif") and spaceship.get_meta("batu_lombong_aktif") == self:
			spaceship.remove_meta("batu_lombong_aktif")
			
		var player_node = main_scene.find_child("Player", true, false)
		if player_node and player_node.has_meta("batu_lombong_aktif") and player_node.get_meta("batu_lombong_aktif") == self:
			player_node.remove_meta("batu_lombong_aktif")
	
	queue_free()

# Pecahan kecil terbang keluar bila batu hancur.
func _serpihan_letup() -> void:
	var ibu = get_parent()
	if ibu == null:
		return
	var bunga = CPUParticles2D.new()
	bunga.position = position
	bunga.amount = 12
	bunga.lifetime = 0.45
	bunga.one_shot = true
	bunga.explosiveness = 1.0
	bunga.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	bunga.emission_sphere_radius = 12.0
	bunga.direction = Vector2(0, -1)
	bunga.spread = 180.0
	bunga.gravity = Vector2.ZERO
	bunga.initial_velocity_min = 40.0
	bunga.initial_velocity_max = 90.0
	bunga.scale_amount_min = 0.4
	bunga.scale_amount_max = 1.0
	bunga.color = Color(0.42, 0.46, 0.55)
	ibu.add_child(bunga)
	bunga.emitting = true
	bunga.finished.connect(bunga.queue_free)
