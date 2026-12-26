class_name Lebah
extends CharacterBody2D

## Lebah biome: tiga spesies berkongsi skrip ini.
## - pekerja : terbang antara bunga nektar dan sarang, mengumpul madu.
## - pengawal: berlegar di keliling sarang dan menyerang pemain yang datang.
## - ratu    : menjaga sarang, melahirkan pengawal, menyengat dengan kuat.
## Setiap lebah mencari nod dalam kumpulan "SarangLebah" terdekat, jadi ia
## tak perlu dirujuk secara manual dalam scene.
##
## Serangan ikut prinsip animasi game aksi (Hollow Knight, Dead Cells,
## Street Fighter): telegraf jelas -> hentaman sepantas kilat -> follow-through.
##   bersedia -> badan menguncup (squash) sambil undur, warna jadi panas dan
##               dengung naik. Pemain dapat ~0.25-0.5s untuk mengelak.
##   lantun   -> badan memanjang (stretch) dan meluru; hanya fasa ini cedera.
##               Bayang jejak (smear) ditinggalkan supaya laju nampak laju.
##   hentam   -> hitstop 0.06s: badan beku dan mampat pada saat sengat kena.
##   pulih    -> masih meluru sedikit (follow-through) sebelum undur semula.

## Dihantar sebaik lebah mula mati; biome guna ini untuk jadual respawn.
signal mati

@export_group("Jenis Lebah")
@export_enum("pekerja", "pengawal", "ratu") var spesies: String = "pekerja"

@export_group("Jenis Mob")
## Jenis asal lebah. Lebah tidak menyerang selagi tidak dicederakan, jadi
## jenis asalnya NEUTRAL. Jenis asal tidak pernah ditukar secara kekal.
@export var jenis_asal: JenisMob.Jenis = JenisMob.Jenis.NEUTRAL
## Jenis semasa. Bertukar AGGRESSIVE bila lebah dicederakan.
var jenis: JenisMob.Jenis = JenisMob.Jenis.NEUTRAL
## Keadaan tingkah laku semasa.
var keadaan: JenisMob.Keadaan = JenisMob.Keadaan.TENANG
## Masa tanpa pemain sejak pemain terakhir dikesan.
var _masa_tanpa_pemain: float = 0.0

@export_group("Pergerakan")
@export var kelajuan_ziarah: float = 34.0
@export var kelajuan_kejar: float = 80.0
## Had jauh lebah dari sarang ketika merayau atau selepas menyerang.
## Kecil supaya pertarungan kekal dekat dengan sarang.
@export var jarak_sarang: float = 340.0
@export var masa_ubah_arah: float = 2.4
## Kelajuan meluru pulang selepas "patah balik". Jauh lebih laju daripada
## kelajuan_kejar supaya pemain tidak dapat mengejar lebah yang membelakangkan
## dia untuk menembaknya.
@export var kelajuan_pulang: float = 240.0

@export_group("Serangan")
## Jarak untuk mula menarik badan ke belakang (amaran) sebelum menyengat.
@export var jarak_mula_serang: float = 36.0
## Lama amaran. Semakin lama, semakin senang pemain mengelak.
@export var masa_bersedia: float = 0.34
## Tempoh minimum lantunan laju ke arah pemain. Tempoh sebenar dipanjangkan
## ikut jarak, jadi sengatan tetap sampai walaupun lebah sudah berundur.
@export var masa_lantun: float = 0.16
## Gandaan kelajuan semasa lantunan (kelajuan_kejar * ganda_lantun).
@export var ganda_lantun: float = 3.6
## Masa berundur selepas sengatan sebelum mula mengejar semula.
@export var masa_pulih: float = 0.42
## Lama badan beku (hitstop) ketika sengat kena. 0.05-0.08 terasa berat;
## lebih lama daripada itu pula nampak macam lag.
@export var masa_hentam: float = 0.06

@export_group("Pertahanan")
## Radius sengatan ketika melantun (jarak pusat ke pusat).
@export var jarak_sengat: float = 15.0
## Lebihan jarak supaya sengatan yang hampir-hampir kena tetap dikira.
## Badan lebah selebar ~30px, jadi larian yang melintas 1-3px dari badan
## memang patut dikira kena; tanpanya pemain rasa serangan "tak kena".
@export var toleransi_sengat: float = 5.0
@export var damage_sengat: int = 1
## Rehat antara dua sengatan.
@export var jeda_sengat: float = 0.9

@export_group("Ratu")
## Serangan jauh ratu: sengat yang ditembak lurus ke arah pemain.
@export var scene_sengat: PackedScene
@export var kelajuan_sengat: float = 320.0
@export var damage_sengat_jauh: int = 1
## Rehat antara dua tembakan sengat.
@export var jeda_sengat_jauh: float = 2.2
## Ratu hanya menembak dan memanggil bantuan selagi pemain dalam jarak ini.
@export var jarak_serang_jauh: float = 330.0
## Gerombolan bantuan ratu: 3 lebah besar (pengawal) + 2 lebah kecil (pekerja).
@export var scene_pekerja: PackedScene
@export var scene_pengawal: PackedScene
@export var jumlah_bantuan_besar: int = 3
@export var jumlah_bantuan_kecil: int = 2
## Rehat sebelum ratu memanggil gerombolan baharu selepas semua bantuan mati.
@export var jeda_bantuan: float = 20.0

@export_group("Bunyi")
## Nama bunyi dalam Sfx. Setiap koloni guna bunyi sendiri supaya serangan
## koloni Nila, Magma dan Amber boleh dibezakan dengan telinga.
@export var bunyi_dengung: String = "lebah"
@export var bunyi_amaran: String = "lebah_amaran"
@export var bunyi_sengat: String = "lebah_sengat"
@export var bunyi_ratu: String = "ratu"

@export_group("Pemulihan")
## Robot pulih nyawa bila ia tenang dan berada dalam jarak ini dari sarang.
## Cukup besar untuk meliputi bulatan jaga pengawal dan ratu.
@export var jarak_regen: float = 150.0

@export_group("Animasi Terbang")
## Bilangan bingkai dalam lembaran terbang (susun ke kanan). 1 = statik.
## Sayap dikepak dengan menukar bingkai, bukan dengan ubah saiz sprite.
@export var bingkai_terbang: int = 1
@export var fps_terbang: float = 14.0

var is_dying: bool = false
var _dikecualikan: Array[Node] = []
var sarang: Node2D = null
var bunga: Node2D = null
var pemain: Node2D = null
var membawa_madu: bool = false
var move_direction: Vector2 = Vector2.RIGHT
var current_speed: float = 0.0

var _fasa: String = "ke_bunga"
var _masa_hinggap: float = 0.0
var _masa_sengat: float = 0.0
var _masa_bantuan: float = 0.0
var _masa_sengat_jauh: float = 0.0
var _masa_ubah: float = 0.0
var _masa_fasa: float = 0.0
var _marah: float = 0.0
var _pulang_deras: bool = false
var _masa_pulang: float = 0.0
var _skala_asal: Vector2 = Vector2.ONE
var _masa_terbang: float = 0.0

# Keadaan kitaran serangan.
var _fasa_serang: String = ""
var _masa_fasa_serang: float = 0.0
var _arah_lantun: Vector2 = Vector2.RIGHT
var _laju_lantun: float = 0.0
var _kena_sengat: bool = false
var _hentam: float = 0.0
var _lantun_habis: bool = false
var _jejari_badan: float = 10.0
var _masa_jejak: float = 0.0
var _kepak: float = 0.0
var _skala_pose: Vector2 = Vector2.ONE
var _skala_sasaran: Vector2 = Vector2.ONE
var _laju_pose: float = 9.0
var _amaran: float = 0.0
var _lod_jauh: bool = false

static var _cache_frame: int = -1
static var _cache_pokok: int = 0
static var _cache_bunga: Array = []
static var _cache_sarang: Array = []
static var _cache_lebah: Array = []
static var _cache_bantuan: Array = []

static func _sedia_cache(pokok: SceneTree) -> void:
	var f: int = Engine.get_physics_frames()
	var pid: int = pokok.get_instance_id()
	if f == _cache_frame and pid == _cache_pokok:
		return
	_cache_frame = f
	_cache_pokok = pid
	_cache_bunga = pokok.get_nodes_in_group("BungaNektar")
	_cache_sarang = pokok.get_nodes_in_group("SarangLebah")
	_cache_lebah = pokok.get_nodes_in_group("Lebah")
	_cache_bantuan = pokok.get_nodes_in_group("BantuanRatu")

static func senarai_kumpulan(pokok: SceneTree, nama: String) -> Array:
	if pokok == null:
		return []
	if not Engine.is_in_physics_frame():
		return pokok.get_nodes_in_group(nama)
	_sedia_cache(pokok)
	match nama:
		"BungaNektar":
			return _cache_bunga
		"SarangLebah":
			return _cache_sarang
		"Lebah":
			return _cache_lebah
		"BantuanRatu":
			return _cache_bantuan
	return pokok.get_nodes_in_group(nama)

# Pose badan (squash & stretch). Sprite diputar 90 darjah, jadi paksi Y
# sprite = paksi badan (hidung ke sengat): Y>1 memanjang, X<1 menirus.
## Jarak (px) untuk LOD visual: lebah tenang yang jauh tidak mengemas kini
## pose/kepak sprite. Logik, fizik, masa dan sasaran tidak diubah.
const LOD_JARAK: float = 1100.0

const POSE_REGANG: Vector2 = Vector2(1.18, 0.82)
const POSE_LURU: Vector2 = Vector2(0.8, 1.28)
const POSE_HENTAM: Vector2 = Vector2(1.32, 0.7)
const WARNA_AMARAN: Color = Color(1.45, 0.72, 0.35, 1.0)

@onready var sprite: Sprite2D = $Sprite2D
@onready var _bentuk: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	add_to_group("Lebah")
	add_to_group("mob")
	jenis = jenis_asal
	if _bentuk != null and _bentuk.shape is CircleShape2D:
		_jejari_badan = (_bentuk.shape as CircleShape2D).radius
	if spesies == "pengawal":
		add_to_group("PengawalLebah")
	if sprite:
		_skala_asal = sprite.scale
		if bingkai_terbang > 1:
			sprite.hframes = bingkai_terbang
			sprite.vframes = 1
			sprite.frame = 0
	_masa_sengat = randf_range(0.0, 0.6)
	_pilih_arah()
	call_deferred("_cari_sarang")


func _cari_sarang() -> void:
	var terbaik: Node2D = null
	var jarak_terbaik: float = INF
	for nod in senarai_kumpulan(get_tree(), "SarangLebah"):
		if nod is Node2D and is_instance_valid(nod):
			var j: float = global_position.distance_to((nod as Node2D).global_position)
			if j < jarak_terbaik:
				jarak_terbaik = j
				terbaik = nod
	sarang = terbaik
	if sarang == null:
		_fasa = "merayau"
		return
	_fasa = "ke_bunga" if spesies == "pekerja" else "jaga"
	if spesies == "pekerja":
		_pilih_bunga()


func _physics_process(delta: float) -> void:
	if is_dying:
		return
	JenisMob.kecualikan_pemain(self, _dikecualikan)
	_masa_sengat = maxf(_masa_sengat - delta, 0.0)
	var marah_sebelum: float = _marah
	_marah = maxf(_marah - delta, 0.0)
	# Patah balik: selepas bertarung (atau pemain keluar jangkauan) lebah
	# terus pulang dan mengabaikan pemain sampai ia sampai ke sarang.
	# Kemarahan tamat (masa, bukan jarak): barulah lebah pulang.
	if marah_sebelum > 0.0 and _marah <= 0.0 and _sah(sarang):
		_patah_balik()
	_hentam = maxf(_hentam - delta, 0.0)
	_masa_fasa += delta

	# Kapal yang dipandu jadi sasaran semasa pemain terbang.
	pemain = SasaranPemain.cari(get_tree(), self)
	# Pemain mati masih berada dalam scene sementara menunggu respawn.
	# Lebah mesti abaikan dia, kalau tidak mereka menyengat tempat kosong.
	if not _pemain_masih_hidup(pemain):
		pemain = null
		if _fasa_serang != "":
			_fasa_serang = ""
			_amaran = 0.0
			_kena_sengat = false
			_lantun_habis = false
			# Arah terbang TIDAK dikosongkan. Vektor sifar tidak boleh dipusing
			# semula oleh _pusing_ke (sudutnya sentiasa 0), jadi lebah akan
			# kaku selama-lamanya. Biar lebah terus ikut arah terakhirnya.
			if sprite:
				sprite.modulate = Color.WHITE
	_lod_jauh = is_instance_valid(pemain) and global_position.distance_squared_to(pemain.global_position) > LOD_JARAK * LOD_JARAK
	current_speed = 0.0
	# Muzik lawan: lebah yang marah dan sedang mengejar pemain masuk senarai.
	JenisMob.set_mengejar(self, _marah > 0.0 and is_instance_valid(pemain) and not _pulang_deras)

	# PERATURAN JENIS MOB: lebah neutral yang sudah marah kembali tenang bila
	# pemain mati (serta-merta) atau hilang selama 12 saat. Kapal yang dipandu
	# DIKIRA sebagai pemain, jadi masuk kapal bukan sebab untuk berhenti.
	# Jenis asal kekal NEUTRAL.
	if jenis == JenisMob.Jenis.AGGRESSIVE and jenis_asal == JenisMob.Jenis.NEUTRAL:
		if _pemain_mati():
			kembali_neutral()
		elif pemain == null:
			_masa_tanpa_pemain += delta
			if _masa_tanpa_pemain >= JenisMob.MASA_HILANG_PEMAIN:
				kembali_neutral()
		else:
			_masa_tanpa_pemain = 0.0

	# Hitstop: badan beku sekejap pada saat sengatan kena. Inilah yang buat
	# hentaman terasa berat, bukan sekadar sentuh.
	if _hentam > 0.0:
		velocity = Vector2.ZERO
		_animasi_badan(delta)
		return

	# Patah balik: abaikan pemain sepenuhnya sehingga sampai ke sarang.
	if _pulang_deras:
		_proses_pulang_deras(delta)
		_gerak(delta)
		_animasi_badan(delta)
		return

	# Robot yang pulang dan tenang dekat sarang memulih nyawanya semula.
	_proses_pemulihan(delta)

	# Kitaran serangan mengawal sepenuhnya pergerakan sementara ia berjalan.
	if _fasa_serang != "":
		_proses_serangan(pemain, delta)
		_gerak(delta)
		_animasi_badan(delta)
		return

	match spesies:
		"pekerja":
			_proses_pekerja(delta)
		"pengawal":
			_proses_pengawal(delta)
		"ratu":
			_proses_ratu(delta)
		_:
			_merayau(delta, kelajuan_ziarah)
	_gerak(delta)
	_animasi_badan(delta)


func _gerak(delta: float) -> void:
	# Jaring keselamatan: arah sifar bermakna lebah tidak boleh bergerak
	# (dan tidak boleh dipusing semula), jadi pilih arah baharu.
	if move_direction.length_squared() < 0.0001:
		_pilih_arah()
	var sebelum: Vector2 = global_position
	var laju: float = current_speed
	# Badan pemain tidak menolak lebah dan badan lebah tidak menolak pemain.
	var boleh_pisah: bool = _fasa_serang == "" and _hentam <= 0.0 and not _pulang_deras
	velocity = JenisMob.pisahkan_mob(self, move_direction * laju, boleh_pisah)
	if velocity != Vector2.ZERO:
		move_and_slide()
		# Sengatan diuji pada seluruh laluan frame ini, bukan hanya posisi
		# hujung. Lantunan laju boleh melangkau pemain di antara dua frame
		# (dan itulah punca sengatan kadang-kadang tidak mengena).
		if _fasa_serang == "lantun" and not _kena_sengat:
			_cuba_sengat_laluan(sebelum)
		if _lantun_habis:
			_lantun_habis = false
			if _fasa_serang == "lantun":
				_akhir_lantun()
		if get_slide_collision_count() > 0:
			move_direction = move_direction.bounce(get_slide_collision(0).get_normal()).normalized()
			_masa_ubah = 0.0
	if move_direction != Vector2.ZERO:
		rotation = lerp_angle(rotation, move_direction.angle(), 7.0 * delta)


# ---- pekerja ---------------------------------------------------------

func _proses_pekerja(delta: float) -> void:
	if _marah > 0.0 and _dalam_jangkauan_serang():
		_serang_atau_kejar(pemain, kelajuan_kejar, delta)
		return

	match _fasa:
		"kutip":
			# Hinggap pada bunga: badan berdenyut sambil mengumpul nektar.
			current_speed = 5.0
			_arah_hover(delta, 1.8)
			var denyut: float = sin(_masa_fasa * 9.0)
			_set_pose(Vector2(1.0 + 0.08 * denyut, 1.0 - 0.05 * denyut), 9.0)
			_masa_hinggap -= delta
			if _masa_hinggap <= 0.0:
				_set_pose(Vector2.ONE, 9.0)
				membawa_madu = true
				_fasa = "ke_sarang"
				Sfx.mainkan_di(bunyi_dengung, global_position, -18.0, 1.25)
		"ke_sarang":
			if not _sah(sarang):
				_cari_sarang()
				return
			if global_position.distance_to(sarang.global_position) <= jarak_sengat + 10.0:
				if sarang.has_method("tambah_madu"):
					sarang.tambah_madu(1)
				membawa_madu = false
				Sfx.mainkan_di("madu", global_position, -20.0, 1.2)
				_fasa = "ke_bunga"
				_pilih_bunga()
			else:
				_hala_ke(sarang.global_position, kelajuan_ziarah, delta)
		"ke_bunga":
			if not _sah(bunga):
				_pilih_bunga()
				if not _sah(bunga):
					_merayau(delta, kelajuan_ziarah)
					return
			if global_position.distance_to(bunga.global_position) <= jarak_sengat + 8.0:
				_fasa = "kutip"
				_masa_hinggap = 1.1
				_masa_fasa = 0.0
				Sfx.mainkan_di(bunyi_dengung, global_position, -20.0, 1.05)
			else:
				_hala_ke(bunga.global_position, kelajuan_ziarah, delta)
		_:
			_merayau(delta, kelajuan_ziarah)


# ---- pengawal --------------------------------------------------------

func _proses_pengawal(delta: float) -> void:
	# Hanya pengawal yang ditembak menyerang. Pengawal lain terus berjaga
	# walaupun pemain berdiri betul-betul di depan sarang.
	if _marah > 0.0 and is_instance_valid(pemain):
		_serang_atau_kejar(pemain, kelajuan_kejar, delta)
		return
	_jaga_sarang(delta, 74.0)


# ---- ratu ------------------------------------------------------------

func _proses_ratu(delta: float) -> void:
	_masa_bantuan = maxf(_masa_bantuan - delta, 0.0)
	_masa_sengat_jauh = maxf(_masa_sengat_jauh - delta, 0.0)
	# Ratu hanya menyerang bila dia sendiri ditembak, bukan kerana pemain
	# datang dekat atau kerana madu dikutip.
	var marah: bool = _marah > 0.0
	# Serangan jauh: sengat ditembak ke arah pemain.
	_tembak_sengat(marah)
	# Melee macam pengawal (sengat 3 damage), sambil memanggil bantuan.
	if marah and is_instance_valid(pemain) and _dalam_jangkauan_serang():
		_lahir_bantuan()
		_serang_atau_kejar(pemain, kelajuan_kejar * 0.85, delta)
		return
	# Pemain masih dalam jarak serang jauh: ratu kekal di sarang dan menembak,
	# sambil memanggil gerombolan bantuan.
	if marah and is_instance_valid(pemain) \
			and global_position.distance_to(pemain.global_position) <= jarak_serang_jauh:
		_lahir_bantuan()
	_jaga_sarang(delta, 52.0)


## Serangan jauh ratu: sengat terbang lurus ke arah pemain. Ia bukan melee,
## jadi pemain yang berdiri jauh dari sarang tetap ditekan.
func _tembak_sengat(marah: bool) -> void:
	if not marah or _masa_sengat_jauh > 0.0 or scene_sengat == null:
		return
	if not is_instance_valid(pemain) or _pulang_deras:
		return
	if global_position.distance_to(pemain.global_position) > jarak_serang_jauh:
		return
	var ibu := get_parent()
	if ibu == null:
		return
	_masa_sengat_jauh = jeda_sengat_jauh
	var sengat = scene_sengat.instantiate()
	ibu.add_child(sengat)
	var hala: Vector2 = (pemain.global_position - global_position)
	if hala == Vector2.ZERO:
		hala = move_direction
	sengat.global_position = global_position + hala.normalized() * (_jejari_badan + 8.0)
	if "kelajuan" in sengat:
		sengat.kelajuan = kelajuan_sengat
	if sengat.has_method("tembak"):
		sengat.tembak(hala, damage_sengat_jauh)
	# Pose regang sekejap sebagai isyarat ratu melepaskan sengat.
	_set_pose(POSE_REGANG, 40.0)


## Gerombolan bantuan ratu: 3 lebah besar (pengawal) + 2 lebah kecil (pekerja)
## lahir serentak, dan hanya dipanggil semula selepas semuanya mati.
func _lahir_bantuan() -> void:
	if _masa_bantuan > 0.0 or not is_instance_valid(pemain):
		return
	if global_position.distance_to(pemain.global_position) > jarak_serang_jauh:
		return
	var hidup: int = 0
	for b in senarai_kumpulan(get_tree(), "BantuanRatu"):
		if is_instance_valid(b) and not (b as Lebah).is_dying:
			hidup += 1
	if hidup > 0:
		return
	var ibu := get_parent()
	if ibu == null:
		return
	_masa_bantuan = jeda_bantuan
	var jumlah: int = jumlah_bantuan_besar + jumlah_bantuan_kecil
	var indeks: int = 0
	for i in jumlah_bantuan_besar:
		indeks = _lahir_satu_bantuan(ibu, scene_pengawal, indeks, jumlah, true)
	for i in jumlah_bantuan_kecil:
		indeks = _lahir_satu_bantuan(ibu, scene_pekerja, indeks, jumlah, false)
	Sfx.mainkan_di(bunyi_ratu, global_position, -12.0, 1.1)


## Lahirkan satu bantuan pada bulatan kecil sekeliling ratu.
func _lahir_satu_bantuan(ibu: Node, adegan: PackedScene, indeks: int, jumlah: int, besar: bool) -> int:
	if adegan == null:
		return indeks
	var baharu = adegan.instantiate()
	ibu.add_child(baharu)
	var sudut: float = TAU * float(indeks) / float(maxi(1, jumlah))
	var jarak: float = 26.0 if besar else 20.0
	baharu.global_position = global_position + Vector2(cos(sudut), sin(sudut)) * jarak
	baharu.add_to_group("BantuanRatu")
	if baharu.has_method("jadi_marah"):
		baharu.jadi_marah(12.0)
	return indeks + 1


# ---- pergerakan bersama ---------------------------------------------

func _jaga_sarang(delta: float, jejari: float) -> void:
	if not _sah(sarang):
		_merayau(delta, kelajuan_ziarah)
		return
	# Berlegar mengelilingi sarang pada sudut yang berbeza setiap lebah.
	var sudut: float = _masa_fasa * 0.35 + float(get_instance_id() % 628) * 0.01
	var sasaran: Vector2 = sarang.global_position + Vector2(cos(sudut), sin(sudut)) * jejari
	_hala_ke(sasaran, kelajuan_ziarah * 0.9, delta)


func _hala_ke(titik: Vector2, laju: float, delta: float) -> void:
	var arah: Vector2 = titik - global_position
	if arah.length() < 1.0:
		current_speed = 0.0
		return
	_pusing_ke(arah, delta)
	current_speed = laju


# Pusing move_direction ke arah sasaran dengan had darjah sesaat. Lerp biasa
# tidak boleh pusing 180 darjah (vektor bertentangan akan sentiasa ternormal
# kembali ke arah lama), jadi lebah akan terus terbang menjauhi pemain.
func _pusing_ke(arah: Vector2, delta: float, laju_pusing: float = 7.0) -> void:
	if arah == Vector2.ZERO:
		return
	# Keselamatan: arah sifar tidak boleh dipusing (angle_to sifar = 0), jadi
	# lebah akan kaku. Ambil arah sasaran terus bila itu berlaku.
	if move_direction.length_squared() < 0.0001:
		move_direction = arah.normalized()
		return
	var sudut: float = move_direction.angle_to(arah)
	var had: float = laju_pusing * delta
	move_direction = move_direction.rotated(clampf(sudut, -had, had)).normalized()


func _merayau(delta: float, laju: float) -> void:
	_masa_ubah += delta
	if _masa_ubah >= masa_ubah_arah:
		_masa_ubah = 0.0
		_pilih_arah()
	current_speed = laju * 0.7


func _arah_hover(delta: float, laju: float) -> void:
	move_direction = move_direction.rotated(laju * delta)
	current_speed = 4.0


func _pilih_arah() -> void:
	move_direction = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
	if move_direction == Vector2.ZERO:
		move_direction = Vector2.RIGHT


func _pilih_bunga() -> void:
	var calon: Array = []
	for nod in senarai_kumpulan(get_tree(), "BungaNektar"):
		if not (nod is Node2D) or not is_instance_valid(nod):
			continue
		# Tiada had jarak: pekerja boleh terbang ke bunga di seluruh biome.
		calon.append(nod)
	if calon.is_empty():
		bunga = null
		_fasa = "merayau"
		return
	# Bunga rawak supaya lebah bertaburan, bukan beratur pada satu bunga.
	bunga = calon.pick_random()
	_fasa = "ke_bunga"


# ---- serangan (amaran -> lantun -> pulih) ---------------------------

## Mengejar pemain; bila cukup dekat, mula kitaran sengatan.
func _serang_atau_kejar(target: Node2D, laju: float, delta: float) -> void:
	if not is_instance_valid(target):
		return
	# Sedang bertarung: kekalkan kemarahan sekejap supaya lebah tidak
	# tiba-tiba pulang ke sarang di tengah-tengah pertarungan.
	_marah = maxf(_marah, 3.0)
	var j: float = global_position.distance_to(target.global_position)
	if _masa_sengat > 0.0 and j < jarak_mula_serang * 2.0:
		# Baru lepas menyengat: berlegar sedikit jauh, jangan lekat pada pemain.
		var jauh: Vector2 = (global_position - target.global_position).normalized()
		if jauh == Vector2.ZERO:
			jauh = Vector2.RIGHT
		_hala_ke(global_position + jauh * 40.0, laju * 0.75, delta)
		return
	if j <= maxf(jarak_mula_serang, JenisMob.jarak_sentuh(self, target)):
		_mula_bersedia(target)
		return
	_hala_ke(target.global_position, laju, delta)


func _proses_serangan(target: Node2D, delta: float) -> void:
	_masa_fasa_serang -= delta
	match _fasa_serang:
		"bersedia":
			# Amaran: badan menguncup dan undur sedikit, tetapi masih menghadap
			# pemain (macam menarik anak panah, bukan pusing belakang).
			current_speed = -26.0
			if is_instance_valid(target):
				_pusing_ke(target.global_position - global_position, delta, 10.0)
			_amaran = minf(_amaran + delta / maxf(masa_bersedia, 0.01), 1.0)
			if sprite:
				sprite.modulate = Color.WHITE.lerp(WARNA_AMARAN, _amaran)
			if _masa_fasa_serang <= 0.0:
				_mula_lantun(target)
		"lantun":
			move_direction = _arah_lantun
			current_speed = _laju_lantun
			_jejak_lantun(delta)
			if is_instance_valid(target) and global_position.distance_to(target.global_position) \
					<= jarak_sengat + toleransi_sengat + _jejari_sasaran(target):
				_sengat(target)
				_akhir_lantun()
			elif _masa_fasa_serang <= 0.0:
				# Jangan tamat di sini: biar langkah frame ini bergerak dan
				# diuji dahulu, baru _gerak menutup lantunan. Tanpanya lebah
				# berhenti ~6px lebih awal dan sengatan hampir kena terlepas.
				_lantun_habis = true
		"pulih":
			# Follow-through: badan masih meluru ke hadapan sedikit (makin
			# perlahan), baru undur sambil kekal menghadap pemain.
			var maju: float = 1.0 - clampf(_masa_fasa_serang / maxf(masa_pulih, 0.01), 0.0, 1.0)
			move_direction = _arah_lantun
			if maju < 0.35:
				current_speed = _laju_lantun * 0.3 * (1.0 - maju / 0.35)
			else:
				current_speed = -14.0
			if maju > 0.35 and sprite:
				sprite.modulate = sprite.modulate.lerp(Color.WHITE, 10.0 * delta)
			if _masa_fasa_serang <= 0.0:
				_fasa_serang = ""
				_amaran = 0.0
				_set_pose(Vector2.ONE, 9.0)
				if sprite:
					sprite.modulate = Color.WHITE


func _mula_bersedia(target: Node2D) -> void:
	_fasa_serang = "bersedia"
	_masa_fasa_serang = masa_bersedia * randf_range(0.9, 1.15)
	_kena_sengat = false
	_amaran = 0.0
	if is_instance_valid(target):
		var arah: Vector2 = target.global_position - global_position
		if arah != Vector2.ZERO:
			move_direction = arah.normalized()
	_set_pose(POSE_REGANG, 16.0)
	# Dengung naik: amaran bunyi, sampingan pose yang jelas.
	Sfx.mainkan_di(bunyi_amaran, global_position, -11.0)


func _mula_lantun(target: Node2D) -> void:
	_fasa_serang = "lantun"
	_masa_fasa_serang = masa_lantun
	_kena_sengat = false
	_laju_lantun = kelajuan_kejar * ganda_lantun
	_arah_lantun = move_direction
	_lantun_habis = false
	var jarak: float = 0.0
	if is_instance_valid(target):
		jarak = global_position.distance_to(target.global_position)
		# Sasarkan sedikit ke hadapan arah pemain bergerak. Tapi tolakan
		# sengatan boleh melonjakkan halaju pemain jauh melebihi larian biasa
		# (~50px/s), dan sasaran hadapan yang terlalu jauh itulah yang membuat
		# lantunan melintas di sebelah pemain. Jadi hadkan lead.
		var titik: Vector2 = target.global_position
		if target is CharacterBody2D:
			var laju_pemain: Vector2 = (target as CharacterBody2D).velocity
			if laju_pemain.length() > 90.0:
				laju_pemain = laju_pemain.normalized() * 90.0
			titik += laju_pemain * 0.1
		var arah: Vector2 = titik - global_position
		if arah != Vector2.ZERO:
			_arah_lantun = arah.normalized()
	# Amaran tadi membuat lebah berundur, jadi jarak sebenar boleh jadi lebih
	# jauh daripada jarak_mula_serang. Kalau tempoh lantun tetap, ia tamat
	# sebelum sengat sampai - itu punca serangan "tak kena". Jadi tempoh
	# dikira daripada jarak yang perlu dilalui (dengan lebihan sikit).
	if jarak > 0.0:
		var tempoh: float = (jarak + jarak_sengat + 6.0) / maxf(_laju_lantun, 1.0)
		_masa_fasa_serang = clampf(tempoh, masa_lantun, masa_lantun * 2.5)
	move_direction = _arah_lantun
	current_speed = _laju_lantun
	# Pose "luru": badan memanjang dan menirus, sama macam pose hujung
	# hayunan dalam animasi serangan pedang. Ia ditukar serta-merta.
	_skala_pose = POSE_REGANG
	_set_pose(POSE_LURU, 46.0)
	_masa_jejak = 0.0


func _akhir_lantun() -> void:
	_fasa_serang = "pulih"
	_masa_fasa_serang = masa_pulih
	_masa_sengat = jeda_sengat


# Dipanggil HealthComponent sebelum animasi mati, supaya pose serangan tidak
# bertembung dengan animasi kematian.
func hentikan_serangan() -> void:
	_fasa_serang = ""
	_masa_fasa_serang = 0.0
	_hentam = 0.0
	_lantun_habis = false
	_amaran = 0.0
	_skala_pose = Vector2.ONE
	_skala_sasaran = Vector2.ONE
	if sprite:
		sprite.scale = _skala_asal
		sprite.modulate = Color.WHITE


## Cermin klien: keadaan pertempuran (jenis, keadaan, kemarahan, fasa serangan)
## ditentukan server melalui snapshot. Hanya visual yang dikemas kini di sini;
## AI/logik lebah cermin tidak berjalan.
func pakai_state_server(state: Dictionary) -> void:
	if is_dying:
		return
	if state.has("marah"):
		_marah = float(state.get("marah", 0.0))
	if state.has("fasa"):
		_fasa_serang = str(state.get("fasa", ""))
	if state.has("amaran"):
		_amaran = float(state.get("amaran", 0.0))
	if sprite == null:
		return
	if _fasa_serang == "bersedia":
		sprite.modulate = Color.WHITE.lerp(WARNA_AMARAN, clampf(_amaran, 0.0, 1.0))
	elif _fasa_serang == "lantun":
		sprite.modulate = Color.WHITE.lerp(WARNA_AMARAN, 0.75)
	else:
		sprite.modulate = Color.WHITE


## Cermin MP: guna semula animasi badan dan timing SP setiap physics tick
## walaupun AI cermin dimatikan. Rupa sprite tidak diubah.
func animasi_cermin(delta: float) -> void:
	if is_dying:
		return
	_animasi_badan(delta)


## Pemain mati: lebah berhenti menyerang dan pulang ke sarang tanpa bunyi.
## Dipanggil BiomeLebah supaya tiada ancaman menunggu pemain di tempat respawn.
func tenang_dan_pulang() -> void:
	if is_dying:
		return
	_marah = 0.0
	_hentam = 0.0
	_fasa_serang = ""
	_amaran = 0.0
	_kena_sengat = false
	_lantun_habis = false
	_skala_pose = Vector2.ONE
	_skala_sasaran = Vector2.ONE
	if sprite:
		sprite.modulate = Color.WHITE
	_mula_pulang_deras(false)


# ---- tolakan badan ---------------------------------------------------

## Pemain menolak lebah apabila badannya menyentuh lebah. Tolakan diredup
## perlahan-lahan supaya lebah tersesar sedikit, bukan terpelanting.
# ---- animasi badan ---------------------------------------------------

## Tukar pose. Laju besar = bertukar hampir serta-merta (kena pada frame
## hentaman); laju kecil = pose mengalir masuk (amaran, pulih).
func _set_pose(pose: Vector2, laju: float) -> void:
	_skala_sasaran = pose
	_laju_pose = laju


## Squash & stretch + kepak sayap. Kepak berdenyut sikit sepanjang masa
## supaya lebah tidak pernah kelihatan beku, walaupun pose sedang menahan.
func _animasi_badan(delta: float) -> void:
	if sprite == null:
		return
	# LOD visual sahaja: jauh + tenang -> elak kemas kini sprite.
	if _lod_jauh and _marah <= 0.0 and _fasa_serang == "" and not _pulang_deras and _hentam <= 0.0:
		return
	_skala_pose = _skala_pose.lerp(_skala_sasaran, 1.0 - exp(-_laju_pose * delta))
	_kepak += delta * 26.0
	var denyut: float = 0.04 * sin(_kepak)
	if bingkai_terbang > 1:
		_masa_terbang += delta
		sprite.frame = int(_masa_terbang * fps_terbang) % bingkai_terbang
	sprite.scale = _skala_asal * Vector2(_skala_pose.x * (1.0 - denyut),
			_skala_pose.y * (1.0 + denyut))


## Bayang jejak (smear) semasa melantun: salinan sprite yang pudar. Teknik
## animasi 2D lama untuk menunjukkan gerakan laju tanpa banyak frame.
func _jejak_lantun(delta: float) -> void:
	_masa_jejak -= delta
	if _masa_jejak > 0.0 or sprite == null or sprite.texture == null:
		return
	_masa_jejak = 0.035
	var ibu := get_parent()
	if not (ibu is Node2D):
		return
	var hantu := Sprite2D.new()
	hantu.texture = sprite.texture
	# Salin potongan bingkai, kalau tidak hantu papar seluruh lembaran animasi.
	hantu.hframes = sprite.hframes
	hantu.vframes = sprite.vframes
	hantu.frame = sprite.frame
	hantu.flip_h = sprite.flip_h
	hantu.flip_v = sprite.flip_v
	hantu.offset = sprite.offset
	hantu.global_position = global_position
	hantu.global_rotation = global_rotation + sprite.rotation
	hantu.scale = sprite.scale
	hantu.modulate = Color(1.0, 0.86, 0.5, 0.4)
	ibu.add_child(hantu)
	var tw := hantu.create_tween()
	tw.set_parallel(true)
	tw.tween_property(hantu, "modulate:a", 0.0, 0.16)
	tw.tween_property(hantu, "scale", hantu.scale * 0.75, 0.16)
	tw.finished.connect(hantu.queue_free)


## Pemain yang sudah mati tidak dikira sebagai sasaran. Nod pemain masih wujud
## dalam scene sehingga butang respawn ditekan, jadi komponen HP disemak.
func _pemain_masih_hidup(target: Node) -> bool:
	return SasaranPemain.hidup(target)


func _dalam_jangkauan_serang() -> bool:
	# Tiada had jarak dari sarang: lebah yang marah terus mengejar pemain
	# sehingga kemarahannya tamat, walaupun jauh dari sarang.
	return true


## Patah balik: lebah meluru lurus ke sarang dengan kelajuan_pulang dan
## mengabaikan pemain (tidak mengejar, tidak menyengat). Pemain tidak sempat
## mengejar untuk menembaknya, jadi lebah yang pulang bukan lagi sasaran
## percuma.
func _proses_pulang_deras(delta: float) -> void:
	if not _sah(sarang):
		_pulang_deras = false
		return
	_masa_pulang += delta
	var jauh: float = global_position.distance_to(sarang.global_position)
	if jauh <= jarak_sengat + 12.0:
		_pulang_deras = false
		_masa_pulang = 0.0
		_sampai_sarang()
		return
	# Keselamatan: kalau tersangkut pada dinding, jangan terkunci selamanya.
	if _masa_pulang > 6.0:
		_pulang_deras = false
		_masa_pulang = 0.0
		return
	# Pusing lebih pantas daripada biasa (14 rad/s): lebah terus membelakangkan
	# pemain, bukan melengkung lama-lama sebelum pulang.
	var arah: Vector2 = sarang.global_position - global_position
	if arah.length() < 1.0:
		current_speed = 0.0
		return
	_pusing_ke(arah, delta, 14.0)
	current_speed = kelajuan_pulang


func _mula_pulang_deras(bersuara: bool = true) -> void:
	if _pulang_deras or not _sah(sarang):
		return
	_pulang_deras = true
	_masa_pulang = 0.0
	_fasa_serang = ""
	_amaran = 0.0
	if sprite:
		sprite.modulate = Color.WHITE
	_set_pose(Vector2.ONE, 9.0)
	if bersuara:
		Sfx.mainkan_di(bunyi_dengung, global_position, -18.0, 1.2)


## Hanya lebah ini yang patah balik. Lebah lain kekal dengan tugasan masing-
## masing: pekerja terus mengutip nektar dan pengawal yang belum menyerang
## terus berjaga. Sarang hanya jadi tenang bila tiada lebah lain yang masih
## bertarung, supaya tiada siapa pulang secara tiba-tiba.
func _patah_balik() -> void:
	_marah = 0.0
	_mula_pulang_deras()
	if _sah(sarang) and sarang.has_method("tenang") and not _ada_lebah_bertarung():
		sarang.tenang()


## Masih ada lebah lain dalam koloni yang sama sedang marah atau menyerang?
func _ada_lebah_bertarung() -> bool:
	for nod in senarai_kumpulan(get_tree(), "Lebah"):
		if nod == self or not is_instance_valid(nod) or not (nod is Lebah):
			continue
		if nod.is_dying or nod.sarang != sarang:
			continue
		if nod._marah > 0.0 or nod._fasa_serang != "":
			return true
	return false


## Pemulihan nyawa: hanya berlaku bila robot tidak marah, tidak menyerang,
## tidak meluru pulang, dan sudah dekat dengan sarang.
func _proses_pemulihan(delta: float) -> void:
	if is_dying or _pulang_deras or _marah > 0.0 or _fasa_serang != "":
		return
	if not _sah(sarang):
		return
	if global_position.distance_to(sarang.global_position) > jarak_regen:
		return
	var hc = get_node_or_null("HealthComponent")
	if hc != null and hc.has_method("pulih"):
		hc.pulih(delta)


func _sampai_sarang() -> void:
	# Sampai rumah: tenang semula dan buat rutin biasa. Lebah hanya
	# menyerang lagi bila pemain datang balik dan menembak.
	_marah = 0.0
	_fasa_serang = ""
	_amaran = 0.0
	jenis = jenis_asal
	keadaan = JenisMob.Keadaan.TENANG
	_masa_tanpa_pemain = 0.0
	if sprite:
		sprite.modulate = Color.WHITE
	if spesies == "pekerja":
		membawa_madu = false
		_pilih_bunga()
	else:
		_fasa = "jaga"


func _dekat_sarang() -> bool:
	if not _sah(sarang):
		return true
	return global_position.distance_to(sarang.global_position) <= jarak_sarang


func _sengat(target: Node2D) -> void:
	if _kena_sengat or not is_instance_valid(target):
		return
	_kena_sengat = true
	# Hentaman: badan mampat, beku sekejap, dan berkilat putih.
	_hentam = masa_hentam
	_set_pose(POSE_HENTAM, 60.0)
	if sprite:
		sprite.modulate = Color(2.0, 1.6, 1.0, 1.0)
	Sfx.mainkan_di(bunyi_sengat, global_position, -8.0)
	var hc = target.get_node_or_null("HealthComponent")
	if hc != null and hc.has_method("take_damage"):
		hc.take_damage(damage_sengat, true)
	elif target.has_method("take_damage"):
		target.take_damage(damage_sengat)

	# Pemain tidak ditolak oleh sengatan; hanya kesan visual/bunyi dan
	# goncangan kamera yang menandakan hentaman.
	# Server: siar kesan kena kepada semua klien (bunyi sudah disiarkan Sfx).
	if NetworkManager.mod_server:
		var kedudukan: Vector2 = target.global_position
		var srv := get_tree().get_first_node_in_group("ServerUtama")
		if srv != null and srv.has_method("_siar_kesan"):
			srv.call("_siar_kesan", {
				"type": "kesan", "kesan": "lebah_sengat_kena",
				"x": kedudukan.x, "y": kedudukan.y,
			})
	else:
		_kesan_sengat(target.global_position)
		_goncang_kamera()


## Uji sama ada pemain berada dalam jarak sengat di mana-mana titik pada
## laluan lebah sepanjang frame ini.
func _cuba_sengat_laluan(sebelum: Vector2) -> void:
	if not is_instance_valid(pemain):
		return
	var radius: float = jarak_sengat + toleransi_sengat + _jejari_sasaran(pemain)
	if _jarak_ke_segmen(pemain.global_position, sebelum, global_position) <= radius:
		_sengat(pemain)
		_akhir_lantun()


## Jejari badan sasaran. Kapal ialah badan fizik bulatan 16 px, jadi lebah
## mesti menyengat 16 px lebih awal supaya sengat sampai ke badan kapal dan
## bukan berhenti pada badannya sendiri.
func _jejari_sasaran(target: Node) -> float:
	if target == null or not is_instance_valid(target):
		return 0.0
	var bentuk := target.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if bentuk == null or bentuk.shape == null:
		return 0.0
	var s = bentuk.shape
	if s is CircleShape2D:
		return (s as CircleShape2D).radius
	if s is CapsuleShape2D:
		return (s as CapsuleShape2D).radius
	if s is RectangleShape2D:
		return (s as RectangleShape2D).size.length() * 0.5
	return 0.0


## Jarak terdekat antara satu titik dengan segmen A-B.
func _jarak_ke_segmen(titik: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var panjang: float = ab.length_squared()
	if panjang <= 0.0001:
		return titik.distance_to(a)
	var t: float = clampf((titik - a).dot(ab) / panjang, 0.0, 1.0)
	return titik.distance_to(a + ab * t)


# Percikan kecil pada titik sengatan supaya pukulan nampak bersambung.
func _kesan_sengat(titik: Vector2) -> void:
	kesan_sengat_di(get_parent(), titik)

## Percikan sengat yang sama untuk singleplayer, server (tidak digunakan di
## headless) dan cermin klien daripada kesan server.
static func kesan_sengat_di(ibu: Node, titik: Vector2) -> void:
	if not (ibu is Node2D):
		return
	var percikan := CPUParticles2D.new()
	percikan.position = (ibu as Node2D).to_local(titik)
	percikan.amount = 9
	percikan.lifetime = 0.32
	percikan.one_shot = true
	percikan.explosiveness = 1.0
	percikan.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	percikan.emission_sphere_radius = 3.0
	percikan.direction = Vector2.ZERO
	percikan.spread = 180.0
	percikan.gravity = Vector2.ZERO
	percikan.initial_velocity_min = 45.0
	percikan.initial_velocity_max = 120.0
	percikan.scale_amount_min = 0.7
	percikan.scale_amount_max = 1.6
	percikan.color = Color(1.0, 0.84, 0.36, 0.95)
	ibu.add_child(percikan)
	percikan.emitting = true
	percikan.finished.connect(percikan.queue_free)


func _goncang_kamera() -> void:
	if not is_instance_valid(pemain):
		return
	var kamera = pemain.get_node_or_null("Camera2D")
	if kamera != null and kamera.has_method("goncang"):
		kamera.goncang(3.5, 0.22)


## Satu lebah ditembak: seluruh koloni bangkit menyerang. Dipanggil oleh
## HealthComponent setiap kali ada lebah cedera (termasuk tembakan drone).
# Dipanggil HealthComponent bila lebah cedera.
func jadi_marah(masa: float = 6.0) -> void:
	if is_dying:
		return
	_marah = maxf(_marah, masa)
	# Mob neutral yang dicederakan terus jadi AGGRESSIVE dan balas serang.
	jenis = JenisMob.Jenis.AGGRESSIVE
	keadaan = JenisMob.Keadaan.SERANG
	_masa_tanpa_pemain = 0.0
	# Ditembak semasa pulang pun ia tidak berpatah balik; ia terus pulang dan
	# hanya bertindak semula selepas sampai ke sarang.
	if spesies == "pekerja" and not _pulang_deras:
		_fasa = "ke_sarang" if membawa_madu else "ke_bunga"


## Dipanggil ikon tembak: pemain mahu lebah neutral ini ditembak. Lebah terus
## jadi aggressive dan membalas.
func jadi_aggressive() -> void:
	jadi_marah(JenisMob.MASA_HILANG_PEMAIN)


## Kembali ke jenis asal (NEUTRAL) dan tenang semula. Hanya berkesan untuk
## mob yang asalnya NEUTRAL; jenis asal tidak pernah ditukar.
func kembali_neutral() -> void:
	if is_dying or jenis_asal != JenisMob.Jenis.NEUTRAL:
		return
	jenis = JenisMob.Jenis.NEUTRAL
	keadaan = JenisMob.Keadaan.TENANG
	_masa_tanpa_pemain = 0.0
	tenang_dan_pulang()


## Pemain dalam scene sudah mati (menunggu respawn)?
func _pemain_mati() -> bool:
	var nod := SasaranPemain.pemain_pertama(get_tree())
	return nod != null and not SasaranPemain.hidup(nod)


# Dipanggil HealthComponent sebelum lebah hilang.
func matikan() -> void:
	emit_signal("mati")
	if spesies != "ratu":
		return
	Sfx.mainkan_di(bunyi_ratu, global_position, -7.0, 0.95)
	# Ratu mati: koloni mengamuk 30s, tetapi masih boleh tenang semula supaya
	# pemain boleh berundur dan lebah boleh patah balik.
	if _sah(sarang) and sarang.has_method("bangunkan"):
		sarang.bangunkan(30.0)


## Semua lebah (pekerja, pengawal, ratu) berada pada layer musuh seperti mob
## lain untuk peluru/dron. Pemain dikecualikan daripada badan lebah melalui
## JenisMob.kecualikan_pemain, jadi pemain boleh menembusi lebah dan lebah
## tidak terpental oleh pemain. Serangan sengat kekal ikut jarak dan jeda.
func _sah(nod) -> bool:
	return nod != null and is_instance_valid(nod) and (nod as Node).is_inside_tree()
