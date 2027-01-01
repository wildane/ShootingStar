extends CharacterBody2D

const MAYAT_HUSK := preload("res://scene/Mob/MayatHusk.tscn")
const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")
const AnimasiMasukRef := preload("res://scene/kesan/AnimasiMasuk.gd")

# ==========================================================
# HUSK LURKER - binatang gua TheAquaHusk
# Merayau perlahan, kejar player bila nampak, tembak lendir dari jauh, lepas tu balik sarang.
# ==========================================================

@export_group("Pergerakan")
@export var wander_speed: float = 28.0
@export var chase_speed: float = 95.0
@export var home_speed: float = 60.0
@export var wander_change_time: float = 2.5

@export_group("Rayapan Dinding")
## Kelajuan menjalar sepanjang permukaan pejal. Jauh lebih perlahan daripada
## chase_speed lama (95 px/s) dan wander_speed lama (28 px/s).
@export var crawl_speed: float = 12.0
## Kelajuan merapati dinding terdekat bila husk berada di kawasan lapang.
@export var approach_wall_speed: float = 16.0
## Jarak maksimum pusat badan ke permukaan untuk mula/kekal melekat.
@export var jarak_lekat_dinding: float = 4.0
## Jejari carian dinding terdekat semasa husk belum melekat.
@export var jarak_cari_dinding: float = 1200.0
## Sela semakan semula dinding terdekat semasa merapati (saat).
@export var selang_cari_dinding: float = 0.25

@export_group("AI & Serangan Lendir")
@export var detection_radius: float = 220.0
@export var jarak_berhenti: float = 80.0       # Berhenti dekat-dekat player, tak sentuh
@export var jarak_tembak: float = 150.0        # Lendir jarak dekat, jadi kena dekat dulu
## Had minimum pilihan; lalai 0 = tiada zon mati supaya jarak dekat tetap tembak.
@export var jarak_min_tembak: float = 0.0
@export var cooldown_tembak: float = 1.6
@export var kerosakan_lendir: int = 1
@export var peluru_lendir: PackedScene

@export_group("Kesihatan & Sempadan")
@export var max_hp: int = 10
@export var max_radius: float = 520.0
@export var home_arrival_radius: float = 40.0

@export_group("Serangan Balas Pangkalan")
# true bila husk ini dihantar sistem serangan balas untuk menyerang pangkalan
# pemain. Ia abaikan sarang/zon dungeon dan terus menuju pangkalan.
@export var mod_penyerang: bool = false
@export var posisi_pangkalan: Vector2 = Vector2(141.0, 228.0)

@export_group("Zon Kurungan (Dungeon)")
# Kotak kawasan dungeon dalam koordinat dunia. Husk Lurker TIDAK boleh keluar dari sini.
@export var zona_batas: Rect2 = Rect2(-470, -1530, 880, 1460)
@export var jarak_amaran_sempadan: float = 40.0

@export_group("Pintu Masuk Dungeon")
# Posisi pintu masuk dalam koordinat dunia. Bila Husk Lurker dekat sini, ia patah balik.
@export var pintu_masuk: Vector2 = Vector2(-40, -140)
@export var jarak_pintu: float = 110.0

@export_group("Penglihatan (Mata)")
# Layer yang menyekat penglihatan (2 = wall). Player di sebalik layer ini tidak nampak.
@export_flags_2d_physics var layer_penghalang_penglihatan: int = 34
@export var masa_hilang_pandangan: float = 0.5

@export_group("Visual")
@export var chase_color: Color = Color(1.0, 0.45, 0.35)

## Jenis mob: husk terus mengejar pemain bila nampak dia, jadi jenis asalnya
## AGGRESSIVE. Jenis ini kekal walaupun pemain mati atau hilang; husk hanya
## berhenti mengejar (keadaan TENANG).
@export_group("Jenis Mob")
@export var jenis_asal: JenisMob.Jenis = JenisMob.Jenis.AGGRESSIVE
var jenis: JenisMob.Jenis = JenisMob.Jenis.AGGRESSIVE
var keadaan: JenisMob.Keadaan = JenisMob.Keadaan.TENANG

var hp: int = 3
var rumah: Vector2 = Vector2.ZERO
var arah: Vector2 = Vector2.RIGHT
var timer_rawak: float = 0.0
var cooldown_lendir: float = 0.0
var sedang_mati: bool = false
var sedang_balik: bool = false
var sedang_kejar: bool = false
var timer_hilang_pandangan: float = 0.0

# Tembus dinding semasa balik
var mask_asal: int = 3
var sedang_tembus: bool = false

# Badan (kapal SP dan semua pemain) yang husk tidak boleh berlanggar dengannya.
# Tanpa ini, kapal/pemain yang bergerak menyentuh husk akan menolak atau
# menyeret husk bersama-sama.
var _dikecualikan: Array[Node] = []
# Pemain yang dikecualikan daripada Penghalang (kapal kekal pejal).
var _dikecualikan_penghalang: Array[Node] = []

# Penghalang pejal untuk kapal. Ia berada pada lapisan perabot (16): kapal
# memeriksa lapisan itu, jadi kapal berhenti pada husk; pemain dikecualikan
# daripada Penghalang melalui exception. Peluru tidak memeriksa lapisan ini,
# jadi peluru tetap kena badan husk
# (lapisan 128). Badan husk sendiri tidak berlanggar dengan penghalang ini,
# dan ia dikecualikan daripada kapal/pemain, jadi husk pejal tetapi tidak
# boleh ditolak atau diseret.
const LAYER_PENGHALANG: int = 16
var _penghalang: StaticBody2D = null

## Permukaan pejal untuk rayapan: wall/bangunan/The Gate (2) dan batu (8).
## Badan pemain (1) dan kapal tidak dianggap dinding; kapal dikecualikan RID.
## Dinding/bangunan (2), batu/alam (8) dan dinding dalam kawasan (32).
const MASK_PERMUKAAN_DINDING: int = 2 | 8 | 32
## Tekanan kecil ke arah dinding supaya husk tidak terlepas atau terapung.
const TEKAN_LEKAT_DINDING: float = 3.0
## Radius sudut untuk ujian permukaan dekat / carian dinding jauh.
const BIL_ARAH_PROBE_DINDING: int = 12
const BIL_ARAH_CARI_DINDING: int = 32

## Mod rayap dinding. HuskLurkerRaider menetapkan ini false dalam _ready()
## supaya tingkah laku Raider (musuh lain) tidak berubah.
var _mod_rayap_dinding: bool = true
## Benar bila husk sedang melekat pada dinding/bangunan/batu/obstacle pejal.
var melekat_dinding: bool = false
## Normal permukaan terkini (menghala keluar dari dinding ke badan husk).
var normal_dinding: Vector2 = Vector2.ZERO
## Arah edaran sepanjang permukaan: +1 atau -1.
var arah_jalar: float = 1.0
var _jejari_dinding: float = 9.0
var _masa_cari_dinding: float = 0.0
var _titik_dinding_sasaran: Vector2 = Vector2.ZERO
var _ada_dinding_sasaran: bool = false
var _masa_tersekat_jalar: float = 0.0
var _pos_terakhir_jalar: Vector2 = Vector2.ZERO

# Pergerakan licin (anti-tersentak)
var arah_sasaran: Vector2 = Vector2.RIGHT
var kelajuan_semasa: float = 0.0
var berhenti_menembak: bool = false

# Animasi prosedur
var skala_asas: Vector2 = Vector2.ONE
var warna_semasa: Color = Color.WHITE
var denyut_fasa: float = 0.0
var lendir_fasa: float = 0.0
var kilat: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D

func _enter_tree() -> void:
	# Semua mob TheAquaHusk dianggap lapisan kawasan ID 1.
	if LapisanRef.dalam_kawasan_aqua(self):
		add_to_group(LapisanRef.GRUP_MOB_AQUA)

func _ready() -> void:
	jenis = jenis_asal
	hp = max_hp
	# Mob luar (ID 0) juga berlanggar penghalang bumbung TheAquaHusk; mob
	# dalam TheAquaHusk (ID 1) tidak supaya masih bergerak/merayap bebas.
	mask_asal = LapisanRef.mask_mob_dengan_penghalang(self, collision_mask)
	collision_mask = mask_asal
	# Gabung dalam kedua-dua group supaya kena tembak bullet player DAN dron
	if not is_in_group("enemy"):
		add_to_group("enemy")
	if not is_in_group("enemies"):
		add_to_group("enemies")
	if not is_in_group("mob"):
		add_to_group("mob")
	skala_asas = sprite.scale if sprite else Vector2.ONE
	# Cermin klien MP: paparan sahaja, tiada AI/rayapan tempatan.
	if bool(get_meta("dari_server", false)):
		set_physics_process(false)
		set_process(false)
	_bina_penghalang()
	_jejari_dinding = _jejari_badan_husk()
	_pos_terakhir_jalar = global_position
	call_deferred("_tetapkan_rumah")
	pilih_arah_rawak()
	print("HuskLurker: muncul di ", global_position)

func _tetapkan_rumah() -> void:
	rumah = global_position

func _physics_process(delta: float) -> void:
	if sedang_mati:
		return

	_kemas_kini_pengecualian()

	if cooldown_lendir > 0.0:
		cooldown_lendir -= delta

	# Sasaran: kapal yang dipandu (pemain di dalamnya) atau pemain berjalan.
	var player: Node2D = SasaranPemain.cari(get_tree(), self)

	var jarak: float = 999999.0
	if is_instance_valid(player):
		jarak = global_position.distance_to(player.global_position)

	# Mod baharu Husk: melekat dan menjalar perlahan pada permukaan pejal.
	if _mod_rayap_dinding:
		_fizik_rayap_dinding(delta, player, jarak)
		return

	var jarak_sarang: float = global_position.distance_to(rumah)

	# --- STATE ---
	# Keluar dari kotak dungeon? Patah balik serta-merta.
	var luar_zona: bool = not zona_batas.has_point(global_position)
	var dekat_sempadan: bool = _dekat_sempadan()
	# Dah dekat pintu masuk? Patah balik awal, jangan sampai keluar dungeon.
	var dekat_pintu: bool = global_position.distance_to(pintu_masuk) <= jarak_pintu

	# Penyerang pangkalan tidak terikat pada sarang atau zon dungeon.
	if not mod_penyerang and (luar_zona or dekat_sempadan or dekat_pintu or jarak_sarang > max_radius):
		sedang_balik = true
		sedang_kejar = false

	if sedang_balik and jarak_sarang < home_arrival_radius:
		# Jangan normal semula kalau badan masih bertindih dengan dinding
		if _dalam_dinding():
			rumah = _cari_titik_selamat(global_position)
		else:
			sedang_balik = false
			pilih_arah_rawak()

	# Kalau tersangkut dalam dinding (sebab apa pun), keluar dulu sebelum normal
	if not mod_penyerang and not sedang_balik and _dalam_dinding():
		sedang_balik = true
		rumah = _cari_titik_selamat(global_position)

	# Tembus semua benda semasa balik, normal semula bila betul-betul selamat
	_set_tembus(sedang_balik)

	# --- MATA: hanya nampak player kalau tiada dinding menyekat ---
	var nampak_player: bool = false
	if is_instance_valid(player) and jarak <= detection_radius:
		nampak_player = _boleh_nampak(player)

	if nampak_player:
		timer_hilang_pandangan = 0.0
	else:
		timer_hilang_pandangan += delta

	var masih_ingat_player: bool = timer_hilang_pandangan <= masa_hilang_pandangan

	if not sedang_balik and not luar_zona:
		sedang_kejar = nampak_player or (is_instance_valid(player) and masih_ingat_player and jarak <= detection_radius)
	else:
		sedang_kejar = false

	# Keadaan jenis mob. Husk kekal AGGRESSIVE; bila tiada pemain ia cuma
	# berhenti mengejar.
	if sedang_kejar and is_instance_valid(player):
		keadaan = JenisMob.Keadaan.SERANG if jarak <= jarak_tembak else JenisMob.Keadaan.KEJAR
	else:
		keadaan = JenisMob.Keadaan.TENANG
	# Muzik lawan: husk masuk senarai sebaik mula mengejar pemain.
	JenisMob.set_mengejar(self, keadaan != JenisMob.Keadaan.TENANG)

	var kelajuan_sasaran: float = wander_speed

	if mod_penyerang:
		kelajuan_sasaran = _gerak_penyerang(delta, player, jarak, nampak_player)
	elif sedang_kejar and is_instance_valid(player):
		var arah_ke_player: Vector2 = (player.global_position - global_position).normalized()
		# Lerp antara arah bertentangan tepat (180 darjah) tidak berpusing, jadi
		# husk lari menjauhi player dan nampak macam "ditolak". Pusing terus
		# bila sudutnya terlalu lebar.
		if arah.dot(arah_ke_player) < -0.95:
			arah = arah_ke_player
		else:
			arah = arah.lerp(arah_ke_player, 7.0 * delta).normalized()

		# Histerisis: berhenti bila dekat, mula gerak balik hanya bila player jauh sikit.
		# Ini elak ia berhenti-bergerak-berhenti setiap frame.
		if jarak <= maxf(jarak_berhenti, JenisMob.jarak_sentuh(self, player)):
			berhenti_menembak = true
		elif jarak >= jarak_berhenti + 45.0:
			berhenti_menembak = false
		kelajuan_sasaran = 0.0 if berhenti_menembak else chase_speed

		if nampak_player and jarak <= jarak_tembak:
			_tembak_lendir(player)
	elif sedang_balik:
		kelajuan_sasaran = home_speed
		arah = arah.lerp((rumah - global_position).normalized(), 5.0 * delta).normalized()
	else:
		timer_rawak += delta
		if timer_rawak >= wander_change_time:
			pilih_arah_rawak()
		# Belok beransur, bukan pusing serta-merta
		arah = arah.lerp(arah_sasaran, 2.5 * delta).normalized()

	# Pecutan / nyahpecutan licin
	kelajuan_semasa = lerp(kelajuan_semasa, kelajuan_sasaran, 4.0 * delta)
	if kelajuan_semasa < 0.6:
		kelajuan_semasa = 0.0

	# --- ANIMASI: badan meriang masa gerak, regangan bila tembak, kilau bila kena tembak ---
	denyut_fasa += delta * (5.0 + kelajuan_semasa * 0.08)
	lendir_fasa = max(0.0, lendir_fasa - delta * 4.0)
	kilat = max(0.0, kilat - delta * 8.0)

	if sprite:
		var amplitud: float = 0.10 if kelajuan_semasa > 5.0 else 0.04
		var denyut: float = sin(denyut_fasa) * amplitud
		var regang_x: float = 1.0 + 0.30 * lendir_fasa
		var regang_y: float = 1.0 - 0.22 * lendir_fasa
		sprite.scale = skala_asas * Vector2(regang_x * (1.0 - denyut), regang_y * (1.0 + denyut))
		sprite.position = Vector2(0.0, sin(denyut_fasa * 2.0) * 1.5)
		sprite.rotation = sin(denyut_fasa * 0.5) * 0.12

		warna_semasa = warna_semasa.lerp(chase_color if sedang_kejar else Color.WHITE, 6.0 * delta)
		var kilau: float = 1.0 + 0.10 * sin(denyut_fasa * 1.5) + 2.6 * kilat
		sprite.modulate = Color(
			warna_semasa.r * kilau,
			warna_semasa.g * kilau,
			warna_semasa.b * kilau,
			1.0
		)

	# --- FIZIK ---
	var boleh_pisah: bool = not berhenti_menembak and cooldown_lendir <= 0.0
	if "_cooldown_serang" in self and float(get("_cooldown_serang")) > 0.0:
		boleh_pisah = false
	velocity = JenisMob.pisahkan_mob(self, arah * kelajuan_semasa, boleh_pisah)
	move_and_slide()

	if arah != Vector2.ZERO and kelajuan_semasa > 0.5:
		rotation = lerp_angle(rotation, arah.angle(), 6.0 * delta)

## ---------- MOD DINDING STATIK (Husk biasa) ----------
## Husk merapati dinding/bangunan/The Gate/batu terdekat, kemudian kekal
## pegun pada dinding itu. Ia tidak merayap atau merayau lagi. Tembakan kekal
## guna julat, garis penglihatan, cooldown dan kerosakan yang sama.
func _fizik_rayap_dinding(delta: float, player: Node2D, jarak: float) -> void:
	if sedang_tembus:
		_set_tembus(false)
	# Jika badan tersangkut dalam dinding, pindah ke titik selamat terdekat.
	if _dalam_dinding():
		var selamat: Vector2 = _cari_titik_selamat(global_position)
		if selamat.distance_squared_to(global_position) > 0.01:
			global_position = selamat
		melekat_dinding = false
		normal_dinding = Vector2.ZERO
		_ada_dinding_sasaran = false

	# Pandangan dan keadaan sama seperti Husk lama.
	var nampak_player: bool = false
	if is_instance_valid(player) and jarak <= detection_radius:
		nampak_player = _boleh_nampak(player)
	if nampak_player:
		timer_hilang_pandangan = 0.0
	else:
		timer_hilang_pandangan += delta
	var masih_ingat_player: bool = timer_hilang_pandangan <= masa_hilang_pandangan
	sedang_balik = false
	sedang_kejar = nampak_player or (is_instance_valid(player) and masih_ingat_player and jarak <= detection_radius)
	if sedang_kejar and is_instance_valid(player):
		keadaan = JenisMob.Keadaan.SERANG if jarak <= jarak_tembak else JenisMob.Keadaan.KEJAR
	else:
		keadaan = JenisMob.Keadaan.TENANG
	JenisMob.set_mengejar(self, keadaan != JenisMob.Keadaan.TENANG)

	# Tembak macam sekarang: hanya bila player kelihatan dan dalam julat.
	# Bila jauh/keluar julat, tiada tembakan; rayapan diteruskan.
	if is_instance_valid(player) and nampak_player and jarak <= jarak_tembak:
		_tembak_lendir(player)

	# Cari dinding terdekat jika belum melekat.
	if not melekat_dinding:
		_cari_dinding_untuk_didekati(delta, player)

	# Semak permukaan dekat (dinding/bangunan/Gate/batu).
	var jarak_probe: float = _jejari_dinding + jarak_lekat_dinding + 1.0
	var dekat: Dictionary = _cari_permukaan_dekat(jarak_probe)
	if not dekat.is_empty():
		var normal_dekat: Vector2 = dekat.get("normal", Vector2.ZERO)
		if not melekat_dinding:
			if normal_dekat.length_squared() > 0.01:
				_mula_melekat(dekat, player)
		elif normal_dekat.length_squared() > 0.01:
			normal_dinding = normal_dekat.normalized()
	elif melekat_dinding and normal_dinding.length_squared() <= 0.01:
		normal_dinding = Vector2.UP

	var kelajuan_sasaran: float = 0.0
	var arah_gerak: Vector2 = arah
	if melekat_dinding:
		# Kekal pegun di dinding; tiada rayapan atau pusing arah.
		arah_gerak = Vector2.ZERO
		kelajuan_sasaran = 0.0
	elif _ada_dinding_sasaran:
		var ke_dinding: Vector2 = _titik_dinding_sasaran - global_position
		if ke_dinding.length_squared() > 0.01:
			var arah_sasaran: Vector2 = ke_dinding.normalized()
			if arah.dot(arah_sasaran) < -0.95:
				arah = arah_sasaran
			else:
				arah = arah.lerp(arah_sasaran, 4.0 * delta).normalized()
			arah_gerak = arah
		kelajuan_sasaran = maxf(minf(approach_wall_speed, wander_speed), 0.0)
	else:
		# Tiada dinding dalam julat carian: gerak bebas perlahan (jarang).
		# Hadkan ikut wander_speed supaya ujian lama yang menetapkan 0 kekal pegun.
		var laju_bebas: float = maxf(minf(approach_wall_speed, wander_speed), 0.0)
		if laju_bebas > 0.0:
			if is_instance_valid(player):
				var ke_player: Vector2 = player.global_position - global_position
				if ke_player.length_squared() > 0.01:
					var arah_player: Vector2 = ke_player.normalized()
					if arah.dot(arah_player) < -0.95:
						arah = arah_player
					else:
						arah = arah.lerp(arah_player, 2.5 * delta).normalized()
			else:
				timer_rawak += delta
				if timer_rawak >= wander_change_time:
					pilih_arah_rawak()
				arah = arah.lerp(arah_sasaran, 2.5 * delta).normalized()
			arah_gerak = arah
		kelajuan_sasaran = laju_bebas
	if arah_gerak.length_squared() > 0.0001:
		arah = arah_gerak.normalized()

	kelajuan_semasa = lerp(kelajuan_semasa, kelajuan_sasaran, 4.0 * delta)
	if kelajuan_semasa < 0.6:
		kelajuan_semasa = 0.0

	# Animasi sama seperti Husk lama.
	denyut_fasa += delta * (5.0 + kelajuan_semasa * 0.08)
	lendir_fasa = max(0.0, lendir_fasa - delta * 4.0)
	kilat = max(0.0, kilat - delta * 8.0)
	if sprite:
		var amplitud: float = 0.10 if kelajuan_semasa > 5.0 else 0.04
		var denyut: float = sin(denyut_fasa) * amplitud
		var regang_x: float = 1.0 + 0.30 * lendir_fasa
		var regang_y: float = 1.0 - 0.22 * lendir_fasa
		sprite.scale = skala_asas * Vector2(regang_x * (1.0 - denyut), regang_y * (1.0 + denyut))
		sprite.position = Vector2(0.0, sin(denyut_fasa * 2.0) * 1.5)
		sprite.rotation = sin(denyut_fasa * 0.5) * 0.12
		warna_semasa = warna_semasa.lerp(chase_color if sedang_kejar else Color.WHITE, 6.0 * delta)
		var kilau: float = 1.0 + 0.10 * sin(denyut_fasa * 1.5) + 2.6 * kilat
		sprite.modulate = Color(
			warna_semasa.r * kilau,
			warna_semasa.g * kilau,
			warna_semasa.b * kilau,
			1.0
		)

	# Fizik: bila melekat, husk berhenti sepenuhnya di dinding.
	if melekat_dinding:
		velocity = Vector2.ZERO
	else:
		velocity = arah_gerak * kelajuan_semasa
	move_and_slide()

	# Kemas kini normal daripada perlanggaran permukaan sebenar (sudut).
	if melekat_dinding:
		for i in get_slide_collision_count():
			var perlanggaran := get_slide_collision(i)
			if perlanggaran == null:
				continue
			var badan := perlanggaran.get_collider()
			if badan is CollisionObject2D \
					and ((badan as CollisionObject2D).collision_layer & MASK_PERMUKAAN_DINDING) != 0:
				var normal_langgar: Vector2 = perlanggaran.get_normal()
				if normal_langgar.length_squared() > 0.01:
					normal_dinding = normal_langgar.normalized()
				break

	if arah_gerak != Vector2.ZERO and kelajuan_semasa > 0.5:
		rotation = lerp_angle(rotation, arah_gerak.angle(), 6.0 * delta)

func _jejari_badan_husk() -> float:
	var bentuk := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if bentuk != null and bentuk.shape is CircleShape2D:
		return (bentuk.shape as CircleShape2D).radius
	return 9.0

func _mula_melekat(info: Dictionary, player: Node2D) -> void:
	melekat_dinding = true
	var n: Vector2 = info.get("normal", Vector2.ZERO)
	normal_dinding = n.normalized() if n.length_squared() > 0.01 else Vector2.UP
	_ada_dinding_sasaran = false
	_masa_tersekat_jalar = 0.0
	_pos_terakhir_jalar = global_position
	var tujuan: Vector2 = rumah
	if mod_penyerang:
		tujuan = posisi_pangkalan
	if is_instance_valid(player):
		tujuan = player.global_position
	var tangent: Vector2 = normal_dinding.orthogonal()
	if tangent.length_squared() > 0.0001:
		tangent = tangent.normalized()
	arah_jalar = 1.0 if (tujuan - global_position).dot(tangent) >= 0.0 else -1.0

func _cari_dinding_untuk_didekati(delta: float, _player: Node2D) -> void:
	_masa_cari_dinding -= delta
	if _masa_cari_dinding <= 0.0:
		_masa_cari_dinding = maxf(selang_cari_dinding, 0.05)
		var calon: Dictionary = _cari_permukaan_terdekat(jarak_cari_dinding, BIL_ARAH_CARI_DINDING)
		if calon.is_empty():
			_ada_dinding_sasaran = false
		else:
			_titik_dinding_sasaran = calon.get("titik", global_position)
			_ada_dinding_sasaran = true

## Cari permukaan pejal dekat melalui bentuk bulatan, termasuk sudut dinding.
## Mask hanya dinding/bangunan/The Gate (2) dan batu (8); player dan kapal
## dikecualikan.
func _cari_permukaan_dekat(jarak_maks: float) -> Dictionary:
	var dunia := get_world_2d()
	if dunia == null or jarak_maks <= 0.0:
		return {}
	var ruang := dunia.direct_space_state
	if ruang == null:
		return {}
	var bentuk := CircleShape2D.new()
	bentuk.radius = jarak_maks
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = bentuk
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = MASK_PERMUKAAN_DINDING
	var kecuali: Array[RID] = [get_rid()]
	kecuali.append_array(_rid_kapal())
	query.exclude = kecuali
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var info: Dictionary = ruang.get_rest_info(query)
	if info.is_empty():
		return {}
	var normal_info: Vector2 = info.get("normal", Vector2.ZERO)
	if normal_info.length_squared() < 0.01:
		return {}
	var titik: Vector2 = info.get("point", global_position)
	return {
		"jarak": global_position.distance_to(titik),
		"titik": titik,
		"normal": normal_info.normalized(),
	}

## Cari titik permukaan pejal terdekat melalui pancaran bulatan. Mask hanya
## dinding/bangunan/The Gate (2) dan batu (8); player dan kapal dikecualikan.
func _cari_permukaan_terdekat(jarak_maks: float, bil_arah: int = BIL_ARAH_PROBE_DINDING) -> Dictionary:
	var dunia := get_world_2d()
	if dunia == null or jarak_maks <= 0.0:
		return {}
	var ruang := dunia.direct_space_state
	if ruang == null:
		return {}
	var kecuali: Array[RID] = [get_rid()]
	kecuali.append_array(_rid_kapal())
	var terbaik: Dictionary = {}
	var jarak_terbaik: float = INF
	var asal: Vector2 = global_position
	var jumlah_arah: int = maxi(1, bil_arah)
	for i in jumlah_arah:
		var arah_ray: Vector2 = Vector2.RIGHT.rotated(TAU * float(i) / float(jumlah_arah))
		var query := PhysicsRayQueryParameters2D.create(
			asal, asal + arah_ray * jarak_maks, MASK_PERMUKAAN_DINDING, kecuali)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var hit: Dictionary = ruang.intersect_ray(query)
		if hit.is_empty():
			continue
		var normal_hit: Vector2 = hit.get("normal", Vector2.ZERO)
		if normal_hit.length_squared() < 0.01:
			continue
		var titik: Vector2 = hit.get("position", asal)
		var jarak: float = asal.distance_to(titik)
		if jarak < jarak_terbaik:
			jarak_terbaik = jarak
			terbaik = {"jarak": jarak, "titik": titik, "normal": normal_hit.normalized()}
	return terbaik

# ---------- PENYERANG PANGKALAN ----------
# Bergerak menuju pangkalan pemain. Bila player kelihatan, tukar sasaran
# kepadanya supaya serangan terasa hidup, bukan sekadar berbaris di pangkalan.
func _gerak_penyerang(delta: float, player: Node2D, jarak: float, nampak: bool) -> float:
	sedang_kejar = true

	var sasaran: Vector2 = posisi_pangkalan
	var dekat_sasaran: float = global_position.distance_to(posisi_pangkalan)

	if is_instance_valid(player) and nampak and jarak <= detection_radius:
		sasaran = player.global_position
		dekat_sasaran = jarak
		if jarak <= jarak_tembak:
			_tembak_lendir(player)

	var ke_sasaran: Vector2 = sasaran - global_position
	if ke_sasaran.length() > 0.5:
		var arah_sasaran: Vector2 = ke_sasaran.normalized()
		# lerp antara arah bertentangan tepat (180 darjah) tidak berpusing;
		# pusing terus bila sudutnya terlalu lebar.
		if arah.dot(arah_sasaran) < -0.95:
			arah = arah_sasaran
		else:
			arah = arah.lerp(arah_sasaran, 6.0 * delta).normalized()

	# Berhenti pada jarak sentuh bila sasaran ialah player/kapal, supaya tidak
	# berjalan masuk ke badannya.
	var jarak_berhenti_penyerang: float = 26.0
	if is_instance_valid(player) and sasaran == player.global_position:
		jarak_berhenti_penyerang = maxf(jarak_berhenti_penyerang, JenisMob.jarak_sentuh(self, player))
	if dekat_sasaran <= jarak_berhenti_penyerang:
		return 0.0
	return chase_speed

func _boleh_nampak(player: Node2D) -> bool:
	# Dinding menyekat penglihatan. Badan kapal sasaran tidak dikira dinding,
	# kalau tidak husk tak nampak pemain yang sedang memandu kapal.
	return not SasaranPemain.ada_halangan(self, player, layer_penghalang_penglihatan)

func _dekat_sempadan() -> bool:
	var margin: float = jarak_amaran_sempadan
	return (
		global_position.x - zona_batas.position.x < margin
		or zona_batas.end.x - global_position.x < margin
		or global_position.y - zona_batas.position.y < margin
		or zona_batas.end.y - global_position.y < margin
	)

func _set_tembus(aktif: bool) -> void:
	if aktif == sedang_tembus:
		return
	sedang_tembus = aktif
	# Semasa menembus dinding, player mesti kekal menghalang: layer 1 sahaja.
	collision_mask = LapisanRef.mask_mob_dengan_penghalang(self, 1) if aktif else mask_asal

# Bina penghalang pejal (StaticBody2D) yang mengikut kedudukan husk.
# Jejari sama dengan badan husk supaya kapal/pemain berhenti tepat di
# permukaan husk.
func _bina_penghalang() -> void:
	var jejari: float = 9.0
	var bentuk_husk := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if bentuk_husk != null and bentuk_husk.shape is CircleShape2D:
		jejari = (bentuk_husk.shape as CircleShape2D).radius
	_penghalang = StaticBody2D.new()
	_penghalang.name = "Penghalang"
	_penghalang.collision_layer = LAYER_PENGHALANG
	_penghalang.collision_mask = 0
	var bentuk := CollisionShape2D.new()
	var bulatan := CircleShape2D.new()
	bulatan.radius = jejari
	bentuk.shape = bulatan
	_penghalang.add_child(bentuk)
	add_child(_penghalang)

# Hidup/matikan penghalang pejal husk (contoh: semasa raider berteport atau
# selepas husk mati, husk tidak boleh menghalang sesiapa).
func _set_penghalang_aktif(aktif: bool) -> void:
	if _penghalang == null or not is_instance_valid(_penghalang):
		return
	_penghalang.set_deferred("collision_layer", LAYER_PENGHALANG if aktif else 0)
	_penghalang.set_deferred("collision_mask", 0)

# Badan husk dikecualikan daripada kapal (SP) dan semua pemain (SP/server)
# supaya husk tidak boleh ditolak atau diseret. Penghalang pejal di atas
# menghentikan kapal sahaja: pemain dikecualikan daripada Penghalang juga.
# Pengecualian dipasang dua hala; badan baharu (kapal dibina kemudian atau
# pemain yang muncul) terus dikecualikan pada bingkai berikutnya.
func _kemas_kini_pengecualian() -> void:
	var masih_sah: Array[Node] = []
	for nod in _dikecualikan:
		if is_instance_valid(nod) and nod is PhysicsBody2D:
			masih_sah.append(nod)
	_dikecualikan = masih_sah

	# Kapal hanya dikecualikan daripada badan husk dalam SP; dalam server MP
	# kapal kekal berlanggar dengan husk seperti sebelumnya. Penghalang tidak
	# pernah dikecualikan daripada kapal.
	var calon: Array[Node] = []
	if not NetworkManager.mod_server:
		for kapal in get_tree().get_nodes_in_group("Spaceship"):
			calon.append(kapal)
	for nod in calon:
		if not (nod is PhysicsBody2D) or not is_instance_valid(nod):
			continue
		if nod == self or _dikecualikan.has(nod):
			continue
		_dikecualikan.append(nod)
		add_collision_exception_with(nod)
		(nod as PhysicsBody2D).add_collision_exception_with(self)

	# Semua pemain (termasuk proksi server) menembusi badan husk.
	JenisMob.kecualikan_pemain(self, _dikecualikan)
	# Pemain juga menembusi Penghalang; kapal kekal berhenti padanya.
	if _penghalang != null and is_instance_valid(_penghalang):
		JenisMob.kecualikan_pemain(_penghalang, _dikecualikan_penghalang)

# RID semua kapal dalam scene. Kapal berada pada lapisan dinding (2), jadi
# kapal mesti dikecualikan daripada semakan dinding: husk yang dilanggar
# kapal tidak boleh dianggap "dalam dinding".
func _rid_kapal() -> Array[RID]:
	var senarai: Array[RID] = []
	for kapal in get_tree().get_nodes_in_group("Spaceship"):
		if is_instance_valid(kapal) and kapal is CollisionObject2D:
			senarai.append((kapal as CollisionObject2D).get_rid())
	return senarai

func _buat_query_dinding(pos: Vector2) -> PhysicsShapeQueryParameters2D:
	var bentuk := CircleShape2D.new()
	bentuk.radius = 8.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = bentuk
	query.transform = Transform2D(0.0, pos)
	query.collision_mask = 2 | 32  # Layer dinding
	var kecuali: Array[RID] = [get_rid()]
	kecuali.append_array(_rid_kapal())
	query.exclude = kecuali
	query.collide_with_areas = false
	query.collide_with_bodies = true
	return query

func _dalam_dinding() -> bool:
	var dunia := get_world_2d()
	if dunia == null:
		return false
	var query := _buat_query_dinding(global_position)
	return not dunia.direct_space_state.intersect_shape(query, 1).is_empty()

func _cari_titik_selamat(dari: Vector2) -> Vector2:
	# Cari titik terdekat yang tidak bertindih dengan dinding
	var dunia := get_world_2d()
	if dunia == null:
		return dari
	var query := _buat_query_dinding(dari)
	for jarak in range(10, 241, 10):
		for i in range(16):
			var calon: Vector2 = dari + Vector2.RIGHT.rotated(TAU * float(i) / 16.0) * float(jarak)
			query.transform = Transform2D(0.0, calon)
			if dunia.direct_space_state.intersect_shape(query, 1).is_empty():
				return calon
	return dari

func pilih_arah_rawak() -> void:
	timer_rawak = 0.0
	arah_sasaran = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()

func _tembak_lendir(player: Node2D) -> void:
	if cooldown_lendir > 0.0 or not is_instance_valid(player) or peluru_lendir == null:
		return

	var hala: Vector2 = (player.global_position - global_position).normalized()
	if hala == Vector2.ZERO:
		return
	# Sedikit serakan supaya tak 100% tepat setiap kali
	hala = hala.rotated(randf_range(-0.12, 0.12))
	var jarak_player: float = global_position.distance_to(player.global_position)
	var jarak_min: float = maxf(jarak_min_tembak, 0.0)
	# Lendir dan husk tidak boleh muncul terlalu dekat muka player jika had
	# minimum ditetapkan; lalai 0 = tiada had (jarak dekat tetap menembak).
	if jarak_min > 0.0 and (jarak_player <= jarak_min \
			or (global_position + hala * 12.0).distance_to(player.global_position) <= jarak_min):
		return
	# Muncung lendir tidak melepasi pemain pada jarak dekat.
	var jarak_muncul: float = minf(12.0, maxf(jarak_player * 0.5, 0.0))
	var posisi_muncul: Vector2 = global_position + hala * jarak_muncul

	var lendir := peluru_lendir.instantiate()
	if lendir == null:
		return
	cooldown_lendir = cooldown_tembak
	lendir_fasa = 1.0

	get_tree().current_scene.add_child(lendir)
	if "id_lapisan_penembak" in lendir:
		lendir.set("id_lapisan_penembak", LapisanRef.id_dari_nod(self))
	if lendir is Node2D:
		lendir.global_position = posisi_muncul
	if lendir.has_method("tembak"):
		lendir.tembak(hala, kerosakan_lendir)

	print("HuskLurker: tembak lendir ke player")

# Dipanggil oleh bullet player / dron
func take_damage(amount: float) -> void:
	if sedang_mati:
		return
	# Multiplayer: server mob (cermin) mati tanpa side effect (mayat/threat).
	if get_meta("dari_server", false):
		hp -= int(amount)
		if hp <= 0:
			sedang_mati = true
			queue_free()
		return
	hp -= int(amount)
	print("HuskLurker: HP ", hp, "/", max_hp)

	if hp <= 0:
		_mati()
	else:
		kilat = 1.0

func _mati() -> void:
	sedang_mati = true
	Sfx.mainkan_di("letupan", global_position, -8.0)

	# Setiap husk yang tumbang di kawasan TheAquaHusk menambah seorang
	# penyerang untuk serangan balas ke pangkalan pemain. Penyerang yang
	# dihantar oleh sistem tidak dikira semula.
	if not mod_penyerang:
		# Dalam MP server, threat/raider dikendalikan berasingan; jangan tambah
		# threat atau cetus raider bila husk dibunuh.
		var net = get_node_or_null("/root/NetworkManager")
		var mp_server = net != null and bool(net.get("mod_server"))
		if not mp_server:
			# Kiraan disimpan pada stor static, jadi menu threat tetap berubah
			# walaupun autoload SeranganBalas belum siap.
			StorThreat.daftar_bunuh()
			print("HuskLurker: lapor bunuh, jumlah husk=", StorThreat.bunuh)
			var serangan := get_node_or_null("/root/SeranganBalas")
			if serangan != null and serangan.has_method("daftar_bunuh_husk"):
				serangan.daftar_bunuh_husk(global_position)
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	_set_penghalang_aktif(false)
	velocity = Vector2.ZERO
	print("HuskLurker: musnah")

	# Tinggalkan mayat yang boleh dilombong; item TIDAK terus masuk ke
	# inventori pemain. Mayat guna tekstur mob ini (husk, raider, dll.).
	_tinggalkan_mayat()

	if sprite:
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(sprite, "modulate:a", 0.0, 0.45)
		tw.tween_property(sprite, "scale", Vector2(0.4, 0.4), 0.45)
	await get_tree().create_timer(0.45).timeout
	queue_free()


## Animasi mati cermin klien: pudar dan mengecil seperti _mati(), tanpa
## threat, bunyi atau mayat tempatan (bunyi letupan disiarkan server).
func mainkan_mati_klien() -> void:
	if sedang_mati:
		return
	sedang_mati = true
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	_set_penghalang_aktif(false)
	velocity = Vector2.ZERO
	if sprite:
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(sprite, "modulate:a", 0.0, 0.45)
		tw.tween_property(sprite, "scale", Vector2(0.4, 0.4), 0.45)
	await get_tree().create_timer(0.45).timeout
	if is_instance_valid(self):
		set_meta("mati_klien_selesai", true)
		queue_free()


## Cipta mayat boleh lombong di kedudukan kematian. Mayat mewarisi tekstur
## dan saiz sprite mob, dan boleh dilombong pemain atau gerudi Mining Ship.
func _tinggalkan_mayat() -> void:
	var ibu := get_parent()
	if ibu == null or MAYAT_HUSK == null:
		return
	var mayat = MAYAT_HUSK.instantiate()
	if mayat == null:
		return
	mayat.jumlah_harvest = maxi(max_hp, 1)
	ibu.add_child(mayat)
	if mayat is Node2D:
		(mayat as Node2D).global_position = global_position
		(mayat as Node2D).global_rotation = global_rotation
	if sprite and mayat.has_method("guna_rupa"):
		mayat.guna_rupa(sprite, skala_asas)
	AnimasiMasukRef.mainkan(mayat, AnimasiMasukRef.JENIS_MAYAT)
