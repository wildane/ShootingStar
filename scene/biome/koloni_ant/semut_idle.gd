extends CharacterBody2D

const AnimasiMasukRef := preload("res://scene/kesan/AnimasiMasuk.gd")

## Semut hidup Koloni Ant (Part 3).
## Guna corak mob sedia ada: hp/max_hp, take_damage, SasaranPemain, JenisMob
## dan DropComponent. Tingkah laku: patrol sekitar sarang atas pulau, kejar
## pemain dalam jarak aggro, serang bila dekat, dan pulang ke sarang/patrol
## bila pemain jauh atau semut cedera. MP: server jalankan AI; klien cermin
## (dari_server) tiada AI dan hanya ikut snapshot server.

signal semut_mati(semut)

## Mayat boleh harvest yang ditinggalkan semua jenis semut (worker/soldier).
const MAYAT_SEMUT := preload("res://scene/biome/koloni_ant/MayatSemut.tscn")

@export_group("Jenis")
@export var jenis_semut: String = "worker"
@export var benih: int = 1

@export_group("Stat")
@export var max_hp: int = 3
@export var damage: int = 1
@export var kelajuan: float = 42.0
@export var kelajuan_kejar: float = 78.0
@export var jarak_aggro: float = 240.0
@export var jarak_serang: float = 26.0
@export var jeda_serang: float = 1.0

@export_group("Patrol")
@export var jarak_patrol: float = 280.0
@export var masa_cari: float = 2.5
@export var masa_hilang: float = 1.5
@export var jarak_pulang: float = 90.0
@export var ambang_cedera: float = 0.34
@export var masa_rehat: float = 3.0

@export_group("Bunyi")
@export var bunyi_idle: String = "semut_idle"
@export var bunyi_serang: String = "semut_serang"
@export var bunyi_luka: String = "semut_luka"
@export var bunyi_mati: String = "semut_mati"
@export var isipadu_idle: float = -22.0
@export var isipadu_serang: float = -10.0
@export var isipadu_luka: float = -8.0
@export var isipadu_mati: float = -8.0
@export var sela_bunyi_idle_min: float = 4.0
@export var sela_bunyi_idle_maks: float = 8.0

@export_group("Navigasi")
## Selang kira semula laluan A* semasa patrol dan semasa mengejar pemain.
@export var sela_kira_laluan_patrol: float = 0.8
@export var sela_kira_laluan_kejar: float = 0.25
@export var jarak_titik_laluan: float = 5.0

@export_group("Jenis Mob")
@export var jenis_asal: JenisMob.Jenis = JenisMob.Jenis.AGGRESSIVE
var jenis: JenisMob.Jenis = JenisMob.Jenis.AGGRESSIVE
var keadaan: JenisMob.Keadaan = JenisMob.Keadaan.TENANG

var hp: int = 3
var _dikecualikan: Array[Node] = []
var sedang_mati: bool = false
var is_dying: bool = false

var _rng := RandomNumberGenerator.new()
var _home: Vector2 = Vector2.ZERO
var _sasaran: Vector2 = Vector2.ZERO
var _menunggu: float = 0.0
var _masa_tanpa_sasaran: float = 0.0
var _masa_rehat: float = 0.0
var _cooldown_serang: float = 0.0
var _kejar: bool = false
var _skala_asal: Vector2 = Vector2.ONE
var _masa_bunyi_idle: float = 0.0
var _grid: Node = null
var _laluan: PackedVector2Array = PackedVector2Array()
var _laluan_i: int = 0
var _laluan_sasaran: Vector2 = Vector2.ZERO
var _laluan_ada: bool = false
var _laluan_tiba: bool = true
var _masa_kira_laluan: float = 0.0
@onready var _sprite: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D


func _ready() -> void:
	jenis = jenis_asal
	hp = max_hp
	add_to_group("SemutAnt")
	if not is_in_group("enemy"):
		add_to_group("enemy")
	if not is_in_group("enemies"):
		add_to_group("enemies")
	if not is_in_group("mob"):
		add_to_group("mob")
	if _sprite != null:
		_skala_asal = _sprite.scale
	_rng.seed = benih
	var ibu := get_parent()
	if ibu is Node2D:
		_home = (ibu as Node2D).global_position
	else:
		_home = global_position
	# Klien MP: cermin server, tiada AI/gerakan/drop tempatan.
	if bool(get_meta("dari_server", false)):
		set_physics_process(false)
		set_process(false)
		velocity = Vector2.ZERO
		return
	_masa_bunyi_idle = _rng.randf_range(0.8, 2.5)
	_grid = _cari_grid()
	_pilih_sasaran_patrol()


func _cari_grid() -> Node:
	var ibu := get_parent()
	if ibu == null:
		return null
	if ibu.has_method("grid_navigasi"):
		return ibu.call("grid_navigasi") as Node
	return ibu.get_node_or_null("GridNavigasi")


func _physics_process(delta: float) -> void:
	if sedang_mati:
		return
	JenisMob.kecualikan_pemain(self, _dikecualikan)
	# Semut idle: bunyi perlahan dan berkala semasa tenang.
	if keadaan == JenisMob.Keadaan.TENANG:
		_masa_bunyi_idle -= delta
		if _masa_bunyi_idle <= 0.0:
			_masa_bunyi_idle = _rng.randf_range(sela_bunyi_idle_min, sela_bunyi_idle_maks)
			_mainkan_bunyi(bunyi_idle, isipadu_idle)
	_cooldown_serang = maxf(0.0, _cooldown_serang - delta)
	_masa_rehat = maxf(0.0, _masa_rehat - delta)
	_menunggu = maxf(0.0, _menunggu - delta)

	# Cari sasaran pemain (atau kapal yang dipandu) seperti mob sedia ada.
	var target: Node2D = null
	var jarak := INF
	if _masa_rehat <= 0.0:
		target = SasaranPemain.cari(get_tree(), self)
		if is_instance_valid(target):
			jarak = global_position.distance_to(target.global_position)

	var dalam_aggro: bool = is_instance_valid(target) and _masa_rehat <= 0.0 \
		and jarak <= jarak_aggro
	if dalam_aggro:
		_kejar = true
		_masa_tanpa_sasaran = 0.0
	elif _kejar:
		# Pemain jauh atau hilang: ingat sekejap kemudian pulang ke sarang.
		if not is_instance_valid(target) or jarak > jarak_aggro + 80.0:
			_masa_tanpa_sasaran += delta
			if _masa_tanpa_sasaran >= masa_hilang:
				_kejar = false
				_masa_tanpa_sasaran = 0.0
				_sasaran = _home
		else:
			_masa_tanpa_sasaran = 0.0
			dalam_aggro = true

	if _kejar and dalam_aggro and is_instance_valid(target):
		_proses_kejar(target, delta)
	else:
		_kejar = false
		_proses_patrol(delta)


func _proses_kejar(target: Node2D, delta: float) -> void:
	JenisMob.set_mengejar(self, true)
	var ke: Vector2 = target.global_position - global_position
	var j: float = ke.length()
	var j_serang: float = maxf(jarak_serang, JenisMob.jarak_sentuh(self, target) + 4.0)
	if j <= j_serang:
		keadaan = JenisMob.Keadaan.SERANG
		velocity = Vector2.ZERO
		if ke.length_squared() > 0.001:
			_hadapi(ke.normalized())
		if _cooldown_serang <= 0.0:
			_serang(target)
			_cooldown_serang = jeda_serang
		return
	keadaan = JenisMob.Keadaan.KEJAR
	_ikut_laluan(target.global_position, kelajuan_kejar, delta, sela_kira_laluan_kejar)


func _proses_patrol(delta: float) -> void:
	keadaan = JenisMob.Keadaan.TENANG
	JenisMob.set_mengejar(self, false)
	var j_home: float = global_position.distance_to(_home)
	if j_home > jarak_patrol + 120.0:
		_ikut_laluan(_home, kelajuan, delta, sela_kira_laluan_patrol)
		return
	if _menunggu > 0.0:
		velocity = Vector2.ZERO
		return
	var ke: Vector2 = _sasaran - global_position
	if ke.length() <= 6.0:
		velocity = Vector2.ZERO
		_pilih_sasaran_patrol()
		_menunggu = _rng.randf_range(0.6, 1.8)
		return
	if _ikut_laluan(_sasaran, kelajuan, delta, sela_kira_laluan_patrol):
		velocity = Vector2.ZERO
		_pilih_sasaran_patrol()
		_menunggu = _rng.randf_range(0.6, 1.8)


func _pilih_sasaran_patrol() -> void:
	_menunggu = 0.0
	for _cuba in range(24):
		var sudut: float = _rng.randf() * TAU
		var jarak: float = _rng.randf_range(30.0, maxf(jarak_patrol, 30.0))
		var calon: Vector2 = _home + Vector2(cos(sudut), sin(sudut)) * jarak
		if not _dalam_pulau(calon):
			continue
		if _grid != null and is_instance_valid(_grid) and _grid.has_method("boleh_dilalui"):
			if not bool(_grid.call("boleh_dilalui", calon)):
				continue
		_sasaran = calon
		return
	_sasaran = _home


## Ikut laluan A* ke `sasaran`. Pulangkan true bila sampai (atau tiada laluan).
## Jika grid tiada, guna pergerakan terus lama.
func _ikut_laluan(sasaran: Vector2, laju: float, delta: float, sela_kira: float) -> bool:
	if _grid == null or not is_instance_valid(_grid):
		return _gerak_terus(sasaran, laju, delta)
	_masa_kira_laluan = maxf(0.0, _masa_kira_laluan - delta)
	var sama: bool = _laluan_ada and _laluan_sasaran.distance_to(sasaran) <= 18.0
	if sama and _laluan_tiba:
		return true
	if not sama or _laluan.is_empty() or _masa_kira_laluan <= 0.0:
		_laluan = PackedVector2Array(_grid.call("cari_laluan", global_position, sasaran))
		_laluan_i = 0
		_laluan_sasaran = sasaran
		_laluan_ada = true
		_laluan_tiba = false
		_masa_kira_laluan = sela_kira
	if _laluan.is_empty():
		velocity = Vector2.ZERO
		_laluan_tiba = true
		return true
	while _laluan_i < _laluan.size() - 1 \
			and global_position.distance_to(_laluan[_laluan_i]) <= jarak_titik_laluan:
		_laluan_i += 1
	var titik: Vector2 = _laluan[_laluan_i]
	var ke: Vector2 = titik - global_position
	if ke.length() <= jarak_titik_laluan:
		if _laluan_i >= _laluan.size() - 1:
			velocity = Vector2.ZERO
			_laluan_tiba = true
			_laluan = PackedVector2Array()
			return true
		_laluan_i += 1
		titik = _laluan[_laluan_i]
		ke = titik - global_position
	if ke.length_squared() < 0.000001:
		velocity = Vector2.ZERO
		return false
	var pos_sebelum: Vector2 = global_position
	_gerak_arah(ke, laju, delta)
	if global_position.distance_to(pos_sebelum) < 0.3:
		# Tersekat (badan fizik bergerak dll.): kira semula laluan segera.
		_masa_kira_laluan = 0.0
	return false


func _gerak_terus(sasaran: Vector2, laju: float, delta: float) -> bool:
	var ke: Vector2 = sasaran - global_position
	if ke.length() <= 6.0:
		velocity = Vector2.ZERO
		return true
	_gerak_ke(sasaran, laju, delta)
	return false


func _dalam_pulau(pos_dunia: Vector2) -> bool:
	var ibu := get_parent()
	if ibu != null and ibu.has_method("dalam_asteroid"):
		return bool(ibu.call("dalam_asteroid", pos_dunia))
	return true


func _gerak_ke(posisi: Vector2, laju: float, delta: float) -> void:
	var ke: Vector2 = posisi - global_position
	if ke.length() <= 0.5:
		velocity = Vector2.ZERO
		return
	_gerak_arah(ke, laju, delta)


func _gerak_arah(arah: Vector2, laju: float, delta: float) -> void:
	if arah.length_squared() < 0.000001:
		velocity = Vector2.ZERO
		return
	var arah_n: Vector2 = arah.normalized()
	velocity = arah_n * laju
	velocity = JenisMob.pisahkan_mob(self, velocity, keadaan != JenisMob.Keadaan.SERANG)
	var pos_sebelum: Vector2 = global_position
	move_and_slide()
	# Jangan sekali-kali keluar dari tanah pulau.
	if not _dalam_pulau(global_position):
		global_position = pos_sebelum
		velocity = Vector2.ZERO
		_pilih_sasaran_patrol()
	_hadapi(arah_n)


func _hadapi(arah: Vector2) -> void:
	if arah.length_squared() < 0.000001:
		return
	# Tekstur semut menghadap atas (-Y), jadi tambah 90 darjah. Putaran akar
	# dipakai supaya snapshot MP (global_rotation) membawa orientasi yang sama
	# seperti singleplayer tanpa logik putaran berasingan.
	rotation = arah.angle() + PI * 0.5


func _mainkan_bunyi(nama: String, isipadu_db: float) -> void:
	if nama == "" or bool(get_meta("dari_server", false)):
		return
	var sfx: Node = get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan_di"):
		sfx.call("mainkan_di", nama, global_position, isipadu_db)


func _serang(target: Node2D) -> void:
	if not is_instance_valid(target):
		return
	_mainkan_bunyi(bunyi_serang, isipadu_serang)
	var hc = target.get_node_or_null("HealthComponent")
	if hc != null and hc.has_method("take_damage"):
		hc.call("take_damage", float(damage), true)
	elif target.has_method("take_damage"):
		target.call("take_damage", float(damage))


func take_damage(amount: float) -> void:
	if sedang_mati or bool(get_meta("dari_server", false)):
		return
	hp -= int(amount)
	if hp <= 0:
		_mati()
		return
	_mainkan_bunyi(bunyi_luka, isipadu_luka)
	if _sprite != null:
		var tw := create_tween()
		tw.tween_property(_sprite, "modulate", Color(2.0, 0.5, 0.4, 1.0), 0.08)
		tw.tween_property(_sprite, "modulate", Color.WHITE, 0.18)
	# Semut "kalah": HP rendah, undur balik ke sarang dan rehat sekejap.
	if hp <= int(ceil(float(max_hp) * ambang_cedera)):
		_masa_rehat = masa_rehat
		_kejar = false
		_masa_tanpa_sasaran = 0.0
		_sasaran = _home
		_menunggu = 0.0


func _mati() -> void:
	if sedang_mati:
		return
	sedang_mati = true
	keadaan = JenisMob.Keadaan.TENANG
	JenisMob.set_mengejar(self, false)
	velocity = Vector2.ZERO
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	_mainkan_bunyi(bunyi_mati, isipadu_mati)
	semut_mati.emit(self)

	# SP dan server MP sama-sama tinggalkan mayat boleh harvest. Klien cermin
	# tidak spawn mayat sendiri; mayat diurus server melalui snapshot.
	if not bool(get_meta("dari_server", false)):
		_tinggal_mayat()

	if _sprite != null:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_sprite, "modulate:a", 0.0, 0.45)
		tw.tween_property(_sprite, "scale", _skala_asal * 0.4, 0.45)
	await get_tree().create_timer(0.45).timeout
	queue_free()


## Spawn mayat di posisi dan orientasi semut. Loot, radius collision dan rupa
## disalin daripada semut hidup supaya semua jenis semut kekal betul.
func _tinggal_mayat() -> void:
	if MAYAT_SEMUT == null:
		return
	var ibu := get_parent()
	if ibu == null:
		return
	var mayat := MAYAT_SEMUT.instantiate()
	if mayat == null:
		return
	mayat.jumlah_harvest = maxi(max_hp, 1)
	var drop_src := get_node_or_null("DropComponent")
	var drop_dst := mayat.get_node_or_null("DropComponent")
	if drop_src != null and drop_dst != null:
		var senarai = drop_src.get("drop_scenes")
		if typeof(senarai) == TYPE_ARRAY:
			drop_dst.set("drop_scenes", senarai.duplicate())
		var peratus = drop_src.get("drop_percentages")
		if typeof(peratus) == TYPE_ARRAY:
			drop_dst.set("drop_percentages", peratus.duplicate())
	var bentuk_src := get_node_or_null("CollisionShape2D") as CollisionShape2D
	var bentuk_dst := mayat.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if bentuk_src != null and bentuk_dst != null and bentuk_src.shape is CircleShape2D:
		bentuk_dst.shape = (bentuk_src.shape as CircleShape2D).duplicate()
	mayat.set_meta("posisi_asas", global_position)
	mayat.set_meta("rotasi_asas", global_rotation)
	ibu.add_child(mayat)
	if mayat is Node2D:
		(mayat as Node2D).global_position = global_position
		(mayat as Node2D).global_rotation = global_rotation
		mayat.set_meta("posisi_asas", (mayat as Node2D).global_position)
		mayat.set_meta("rotasi_asas", (mayat as Node2D).global_rotation)
	if _sprite != null and mayat.has_method("guna_rupa"):
		mayat.call("guna_rupa", _sprite, _skala_asal)
	AnimasiMasukRef.mainkan(mayat, AnimasiMasukRef.JENIS_MAYAT)


## Animasi mati cermin klien (tanpa drop/bunyi tempatan).
func mainkan_mati_klien() -> void:
	if sedang_mati:
		return
	sedang_mati = true
	is_dying = true
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	velocity = Vector2.ZERO
	if _sprite != null:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_sprite, "modulate:a", 0.0, 0.45)
		tw.tween_property(_sprite, "scale", _skala_asal * 0.4, 0.45)
	await get_tree().create_timer(0.45).timeout
	if is_instance_valid(self):
		set_meta("mati_klien_selesai", true)
		queue_free()


## Dipanggil MultiplayerWorld untuk state tempur cermin.
func pakai_state_server(state: Dictionary) -> void:
	if not state.is_empty():
		keadaan = int(state.get("keadaan", 0)) as JenisMob.Keadaan
