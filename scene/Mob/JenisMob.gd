class_name JenisMob
extends RefCounted

## Tiga jenis mob dan empat keadaan yang dikongsi oleh semua sistem
## (senjata, ikon tembak dan skrip mob sendiri).
##
## PASSIVE    - tidak menyerang pemain. Bila ditembak, lari daripada penembak
##              selama MASA_LARI saat, kemudian tenang semula berhampiran
##              tempat asal.
## NEUTRAL    - tenang selagi tidak dicederakan. Bila ditembak sekali, terus
##              jadi AGGRESSIVE dan balas serang.
## AGGRESSIVE - terus mengejar dan menyerang pemain bila pemain masuk jarak
##              deria, tanpa perlu ditembak.
##
## Keadaan:
## TENANG - tidak mengejar sesiapa.
## LARI   - lari daripada penembak (mob passive sahaja).
## KEJAR  - bergerak menuju pemain.
## SERANG - dalam jarak serangan.

enum Jenis { PASSIVE, NEUTRAL, AGGRESSIVE }
enum Keadaan { TENANG, LARI, KEJAR, SERANG }

## Mob passive lari selama ini selepas ditembak.
const MASA_LARI: float = 3.0
## Mob neutral kembali tenang selepas kehilangan pemain selama ini.
const MASA_HILANG_PEMAIN: float = 12.0
## Jarak pemain untuk ikon tembak mob neutral muncul. Ikut jarak tembakan
## dron (150 px): ikon tidak muncul untuk mob yang masih di luar jangkauan
## senjata automatik.
const JARAK_IKON: float = 150.0
## Saiz ikon tembak pada skrin (px).
const SAIZ_IKON: float = 36.0

## Kumpulan pusat: mob aggressive yang SEDANG mengejar atau menyerang pemain.
## Sfx menyemak kumpulan ini untuk muzik lawan. Mob passive dan mob neutral
## yang belum marah tidak masuk kumpulan ini.
const KUMPULAN_MENGEJAR: StringName = &"MobMengejar"

## Separation lembut mob: mob hanya ditolak oleh mob lain melalui halaju
## tambahan yang kecil (bukan collision fizik mob-mob). Layer badan mob = 128.
const LAYER_MOB: int = 1 << 7
const LAYER_PEMAIN: int = 1 << 0
## Semua lapisan fizik kecuali lapisan pemain (1) dan mob (128).
const MASK_BENDA_PEJAL_SPAWN: int = 0xFFFFFFFF ^ (LAYER_PEMAIN | LAYER_MOB)
## Ruang tambahan di sekeliling collider mob semasa semakan spawn.
const RUANG_KOLIDER_SPAWN: float = 4.0
## Jarak tambahan antara dua mob semasa spawn (selepas jejari kedua-dua collider).
const JARAK_TAMBAHAN_MOB_SPAWN: float = 8.0
const PISAH_HALAJU_MAKS: float = 32.0
## Jejari penderia minimum untuk mengesan jiran yang lebih besar (cth. boss).
const PISAH_JARAK_MINIMUM_SENSOR: float = 36.0
const PISAH_JARAK_TAMBAHAN: float = 2.0

## Jarak sentuh antara dua badan fizik: jejari badan A + jejari badan B + 2 px.
## Mob berhenti pada jarak ini supaya ia tidak berjalan masuk ke badan player
## atau kapal. Pemain kini boleh menembusi mob melalui exception; mob masih
## berhenti pada julat AI masing-masing, bukan bergantung pada collision.
static func jarak_sentuh(a: Node, b: Node) -> float:
	if a == null or b == null:
		return 16.0
	return _jejari_badan(a) + _jejari_badan(b) + 2.0

static func _jejari_badan(nod: Node) -> float:
	var bentuk := _cari_bentuk(nod)
	if bentuk is CircleShape2D:
		return (bentuk as CircleShape2D).radius
	if bentuk is CapsuleShape2D:
		var kapsul := bentuk as CapsuleShape2D
		return kapsul.radius + kapsul.height * 0.5
	if bentuk is RectangleShape2D:
		return minf((bentuk as RectangleShape2D).size.x, (bentuk as RectangleShape2D).size.y) * 0.5
	return 8.0

static func _cari_bentuk(nod: Node) -> Shape2D:
	for anak in nod.get_children():
		if anak is CollisionShape2D and (anak as CollisionShape2D).shape != null:
			return (anak as CollisionShape2D).shape
		var dalam := _cari_bentuk(anak)
		if dalam != null:
			return dalam
	return null

## Jejari badan dunia untuk separation (termasuk skala nod). Capsule dikira
## ikut hujung terpanjang supaya piranha/ikan yang diputar tidak terlalu besar.
static func _jejari_pisah(nod: Node) -> float:
	if nod == null or not is_instance_valid(nod):
		return 8.0
	var bentuk := _cari_bentuk(nod)
	var r: float = 8.0
	if bentuk is CircleShape2D:
		r = (bentuk as CircleShape2D).radius
	elif bentuk is CapsuleShape2D:
		var kapsul := bentuk as CapsuleShape2D
		r = maxf(kapsul.radius, kapsul.height * 0.5)
	elif bentuk is RectangleShape2D:
		var saiz := (bentuk as RectangleShape2D).size
		r = maxf(saiz.x, saiz.y) * 0.5
	if nod is Node2D:
		var skala: Vector2 = (nod as Node2D).global_scale
		r *= maxf(absf(skala.x), absf(skala.y))
	return maxf(r, 1.0)

## Jejari collider terbesar daripada scene mob (termasuk skala nod), ditambah
## ruang 4 px. Digunakan untuk semakan pertindihan pejal dan jarak sesama mob.
static func jejari_kolider_scene(scene: PackedScene, tambahan: float = RUANG_KOLIDER_SPAWN) -> float:
	if scene == null:
		return 8.0 + tambahan
	var contoh := scene.instantiate()
	if contoh == null:
		return 8.0 + tambahan
	var r: float = _jejari_kolider_karakter(contoh)
	contoh.free()
	return maxf(r, 1.0) + tambahan

## Jejari collider mob yang sudah wujud dalam dunia (termasuk skala nod),
## ditambah ruang 4 px. Abaikan badan fizik anak (contoh Penghalang husk).
static func jejari_kolider_mob(nod: Node, tambahan: float = RUANG_KOLIDER_SPAWN) -> float:
	if nod == null or not is_instance_valid(nod):
		return 8.0 + tambahan
	return maxf(_jejari_kolider_karakter(nod), 1.0) + tambahan

static func _jejari_kolider_karakter(akar: Node) -> float:
	if akar == null:
		return 0.0
	var skala := Vector2.ONE
	if akar is Node2D:
		var a := akar as Node2D
		skala = a.global_scale if a.is_inside_tree() else a.scale
	var maks: float = 0.0
	for anak in akar.get_children():
		maks = maxf(maks, _jejari_kolider_cabang(anak, skala, Vector2.ZERO))
	return maks

static func _jejari_kolider_cabang(nod: Node, skala_induk: Vector2, offset_induk: Vector2) -> float:
	# Jangan kira collider badan fizik lain di bawah mob (Penghalang/Kawasan).
	if nod is CollisionObject2D:
		return 0.0
	var skala := skala_induk
	var offset := offset_induk
	if nod is Node2D:
		var n := nod as Node2D
		offset = offset_induk + skala_induk * n.position
		skala = skala_induk * n.scale
	var maks: float = 0.0
	var skala_maks: float = maxf(absf(skala.x), absf(skala.y))
	if nod is CollisionShape2D:
		var cs := nod as CollisionShape2D
		if cs.shape != null:
			maks = maxf(maks, offset.length() + _jejari_bentuk_kolider(cs.shape) * skala_maks)
	elif nod is CollisionPolygon2D:
		var cp := nod as CollisionPolygon2D
		var r: float = 0.0
		for p in cp.polygon:
			r = maxf(r, p.length())
		maks = maxf(maks, offset.length() + r * skala_maks)
	for anak in nod.get_children():
		maks = maxf(maks, _jejari_kolider_cabang(anak, skala, offset))
	return maks

static func _jejari_bentuk_kolider(bentuk: Shape2D) -> float:
	if bentuk is CircleShape2D:
		return (bentuk as CircleShape2D).radius
	if bentuk is CapsuleShape2D:
		var kapsul := bentuk as CapsuleShape2D
		return maxf(kapsul.radius, kapsul.height * 0.5)
	if bentuk is RectangleShape2D:
		return (bentuk as RectangleShape2D).size.length() * 0.5
	if bentuk is ConvexPolygonShape2D:
		var r: float = 0.0
		for p in (bentuk as ConvexPolygonShape2D).points:
			r = maxf(r, p.length())
		return r
	if bentuk is ConcavePolygonShape2D:
		var r: float = 0.0
		for p in (bentuk as ConcavePolygonShape2D).segments:
			r = maxf(r, p.length())
		return r
	if bentuk is SegmentShape2D:
		var s := bentuk as SegmentShape2D
		return maxf(s.a.length(), s.b.length())
	if bentuk is SeparationRayShape2D:
		return maxf((bentuk as SeparationRayShape2D).length, 0.0)
	return 0.0

## Semak bulatan spawn terhadap semua badan pejal pada semua lapisan kecuali
## lapisan pemain (1) dan mob (128). Area2D tidak dikira (bukan pejal).
## tolak_mask: bit lapisan yang diabaikan (cth penghalang bumbung TheAquaHusk
## untuk spawner husk dalam kawasan dalam).
static func bertindih_benda_pejal(dunia: World2D, titik: Vector2, jejari: float,
		tolak_mask: int = 0) -> bool:
	if dunia == null:
		return false
	var ruang := dunia.direct_space_state
	if ruang == null:
		return false
	var bentuk := CircleShape2D.new()
	bentuk.radius = maxf(1.0, jejari)
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = bentuk
	q.transform = Transform2D(0.0, titik)
	q.collision_mask = MASK_BENDA_PEJAL_SPAWN & ~tolak_mask
	q.collide_with_bodies = true
	q.collide_with_areas = false
	return not ruang.intersect_shape(q, 1).is_empty()

## Adakah titik terlalu dekat dengan mob lain? Jarak minimum = jejari mob ini
## (sudah termasuk ruang 4 px) + jejari mob lain (termasuk 4 px) + 8 px.
static func terlalu_dekat_mob_lain(pokok: SceneTree, titik: Vector2, jejari_mob_ini: float,
		jarak_tambahan: float = JARAK_TAMBAHAN_MOB_SPAWN) -> bool:
	if pokok == null:
		return false
	var dilihat := {}
	for kumpulan in ["enemy", "mob"]:
		for nod in pokok.get_nodes_in_group(kumpulan):
			if not (nod is Node2D) or not is_instance_valid(nod):
				continue
			var id: int = nod.get_instance_id()
			if dilihat.has(id):
				continue
			dilihat[id] = true
			var n2 := nod as Node2D
			if n2.is_queued_for_deletion():
				continue
			var jejari_lain: float = jejari_kolider_mob(n2)
			if n2.global_position.distance_to(titik) < jejari_mob_ini + jejari_lain + jarak_tambahan:
				return true
	return false

## Berat tolakan ikut saiz/jenis: ikan kecil & lebah sedikit, Raider sederhana,
## boss AquaHusk dan Ratu tidak ditolak langsung.
static func berat_pisah(mob: Node) -> float:
	if mob == null or not is_instance_valid(mob):
		return 0.0
	if mob.is_in_group("miniboss"):
		return 0.0
	if "spesies" in mob and str(mob.get("spesies")) == "ratu":
		return 0.0
	if mob.is_in_group("Raider") or "_dalam_teleport" in mob:
		return 0.55
	var jejari: float = _jejari_pisah(mob)
	if jejari <= 10.5:
		return 0.25
	if jejari <= 13.0:
		return 0.35
	return 0.5

static func _mob_sedang_mati(nod: Node) -> bool:
	for k in ["sedang_mati", "is_dying"]:
		if k in nod and bool(nod.get(k)):
			return true
	return false

## Kira halaju separation lembut sebelum move_and_slide. Pulangkan halaju asal
## + tolakan kecil menjauhi jiran dalam jejari ~2x jejari sendiri. Klien MP
## tidak mengira separation (ikuti snapshot server). `boleh_pisah=false` untuk
## mob yang sedang menyerang, dash, teleport atau rayap dinding.
static func pisahkan_mob(mob: CharacterBody2D, halaju: Vector2, boleh_pisah: bool = true) -> Vector2:
	if not boleh_pisah or mob == null or not is_instance_valid(mob) or not mob.is_inside_tree():
		return halaju
	if NetworkManager.aktif and not NetworkManager.mod_server:
		return halaju
	var berat: float = berat_pisah(mob)
	if berat <= 0.0:
		return halaju
	var dunia := mob.get_world_2d()
	if dunia == null:
		return halaju
	var ruang := dunia.direct_space_state
	if ruang == null:
		return halaju
	var jejari: float = _jejari_pisah(mob)
	var deria: float = maxf(jejari * 2.0, PISAH_JARAK_MINIMUM_SENSOR)
	var bulatan := CircleShape2D.new()
	bulatan.radius = deria
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = bulatan
	q.transform = Transform2D(0.0, mob.global_position)
	q.collision_mask = LAYER_MOB
	q.collide_with_bodies = true
	q.collide_with_areas = false
	q.exclude = [mob.get_rid()]
	var hasil: Array = ruang.intersect_shape(q, 16)
	if hasil.is_empty():
		return halaju
	var kedudukan: Vector2 = mob.global_position
	var id_saya: int = mob.get_instance_id()
	var jumlah: Vector2 = Vector2.ZERO
	for h in hasil:
		var lain = h.get("collider", null)
		if lain == null or not is_instance_valid(lain) or lain == mob:
			continue
		if not (lain is CharacterBody2D) or not (lain as Node).is_in_group("mob"):
			continue
		if bool((lain as Node).get_meta("dari_server", false)):
			continue
		if _mob_sedang_mati(lain):
			continue
		var pos_lain: Vector2 = (lain as Node2D).global_position
		var jarak: float = kedudukan.distance_to(pos_lain)
		var jarak_sentuh: float = jejari + _jejari_pisah(lain) + PISAH_JARAK_TAMBAHAN
		if jarak >= jarak_sentuh:
			continue
		var arah: Vector2
		if jarak > 0.5:
			arah = (kedudukan - pos_lain) / jarak
		else:
			# Titik sama: arah bertentangan ikut id supaya kedua-dua mob terpisah.
			var beza_id: int = id_saya - int((lain as Node).get_instance_id())
			if beza_id == 0:
				beza_id = 1
			var sudut: float = float(absi(beza_id) % 628) * 0.01
			arah = Vector2(cos(sudut), sin(sudut)) * (1.0 if beza_id > 0 else -1.0)
		var kekuatan: float = clampf(1.0 - jarak / jarak_sentuh, 0.0, 1.0)
		jumlah += arah * kekuatan
	if jumlah.length_squared() <= 0.000001:
		return halaju
	jumlah = jumlah.limit_length(1.0)
	return halaju + jumlah * (PISAH_HALAJU_MAKS * berat)

## Cache senarai pemain untuk pengecualian perlanggaran, sama corak dengan
## SasaranPemain/Lebah: satu carian group dikongsi setiap physics frame.
static var _cache_pemain_exc_frame: int = -1
static var _cache_pemain_exc_pokok: int = 0
static var _cache_pemain_exc: Array = []

static func _senarai_pemain_exc(pokok: SceneTree) -> Array:
	if pokok == null:
		return []
	if not Engine.is_in_physics_frame():
		return pokok.get_nodes_in_group("Player")
	var f: int = Engine.get_physics_frames()
	var pid: int = pokok.get_instance_id()
	if f == _cache_pemain_exc_frame and pid == _cache_pemain_exc_pokok:
		return _cache_pemain_exc
	_cache_pemain_exc_frame = f
	_cache_pemain_exc_pokok = pid
	_cache_pemain_exc = pokok.get_nodes_in_group("Player")
	return _cache_pemain_exc

## Tambah exception dua hala antara dua badan fizik.
static func tambah_exception_dua_hala(a: PhysicsBody2D, b: PhysicsBody2D) -> void:
	if a == null or b == null or a == b or not is_instance_valid(a) or not is_instance_valid(b):
		return
	a.add_collision_exception_with(b)
	b.add_collision_exception_with(a)

## Kecualikan badan (mob atau Penghalang) daripada semua pemain dua hala.
## Kulit peluru/LOS dan kapal tidak disentuh. Cache menyimpan pemain yang
## sudah dikecualikan supaya exception hanya ditambah sekali.
static func kecualikan_pemain(badan: PhysicsBody2D, cache: Array) -> void:
	if badan == null or not is_instance_valid(badan):
		return
	var i: int = cache.size() - 1
	while i >= 0:
		var nod = cache[i]
		if nod == null or not is_instance_valid(nod) or not (nod is PhysicsBody2D):
			cache.remove_at(i)
		i -= 1
	var pokok := badan.get_tree()
	if pokok == null:
		return
	for p in _senarai_pemain_exc(pokok):
		if p == null or not is_instance_valid(p) or p == badan or not (p is PhysicsBody2D):
			continue
		if cache.has(p):
			continue
		cache.append(p)
		tambah_exception_dua_hala(badan, p as PhysicsBody2D)

## Tanda/nyah tanda mob dalam senarai pusat. Selamat dipanggil setiap frame.
static func set_mengejar(mob: Node, mengejar: bool) -> void:
	if mob == null or not mob.is_inside_tree():
		return
	if mengejar == mob.is_in_group(KUMPULAN_MENGEJAR):
		return
	if mengejar:
		mob.add_to_group(KUMPULAN_MENGEJAR)
	else:
		mob.remove_from_group(KUMPULAN_MENGEJAR)

## Pemain tempatan untuk ujian jarak muzik lawan. Utamakan nod ber-meta
## "local"; jika tiada (ujian/SP), guna nod Player pertama yang sah.
static func pemain_tempatan_untuk_muzik(mob: Node) -> Node2D:
	if mob == null or not is_instance_valid(mob):
		return null
	var pokok := mob.get_tree()
	if pokok == null:
		return null
	var pemain_pertama: Node2D = null
	for p in pokok.get_nodes_in_group("Player"):
		if p == null or not is_instance_valid(p) or not (p is Node2D):
			continue
		if bool(p.get_meta("local", false)):
			return p as Node2D
		if pemain_pertama == null:
			pemain_pertama = p as Node2D
	return pemain_pertama

## Radius deria munasabah untuk muzik lawan ikut jenis mob. Nilai diambil
## daripada sifat deria/jarak yang memang digunakan AI mob masing-masing.
static func radius_mengejar(mob: Node) -> float:
	if mob == null or not is_instance_valid(mob):
		return 0.0
	# Lebah: jarak serang jauh; hanya marah apabila pemain menghampiri.
	if "_marah" in mob:
		var sj = mob.get("jarak_serang_jauh")
		if (typeof(sj) == TYPE_FLOAT or typeof(sj) == TYPE_INT) and float(sj) > 0.0:
			return float(sj)
		return 330.0
	# Boss AquaHusk: mula mengejar apabila pemain dalam jarak_jaga.
	if mob.is_in_group("miniboss"):
		for k in ["jarak_jaga", "jarak_serang"]:
			var v = mob.get(k)
			if (typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT) and float(v) > 0.0:
				return float(v)
		return 320.0
	# Husk (detection_radius), Raider (jarak_cari_sasaran), Piranha
	# (detection_radius), Semut (jarak_aggro).
	for k in ["detection_radius", "jarak_cari_sasaran", "jarak_aggro", "jarak_lihat"]:
		if k in mob:
			var v = mob.get(k)
			if (typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT) and float(v) > 0.0:
				return float(v)
	return 300.0

## Mob cermin MP: tentukan keahlian kumpulan muzik lawan daripada keadaan
## yang dihantar server DAN jarak kepada pemain tempatan. Mob jauh atau yang
## hanya mengejar pemain lain tidak mencetuskan muzik lawan. Peraturan
## keadaan sama dengan mob SP masing-masing, jadi Sfx.muzik_lawan dan pudar
## ambien dikongsi tanpa logik audio berasingan.
static func mengejar_dari_state_server(mob: Node, keadaan: int, marah: float) -> bool:
	if mob == null or not is_instance_valid(mob):
		return false
	var pemain := pemain_tempatan_untuk_muzik(mob)
	if pemain == null:
		return false
	if not (mob is Node2D):
		return false
	if (mob as Node2D).global_position.distance_to(pemain.global_position) > radius_mengejar(mob):
		return false
	# Lebah: marah dan masih ada pemain (SP: _marah > 0 dan pemain sah).
	if "_marah" in mob:
		return marah > 0.0
	# Boss AquaHusk guna enum sendiri: DUDUK=0, KEJAR=1, BALIK=2.
	if mob.is_in_group("miniboss"):
		return keadaan == 1
	# Husk/Raider/Piranha/Semut: mengejar atau menyerang, bukan TENANG.
	return keadaan != Keadaan.TENANG

static func nama_jenis(jenis: int) -> String:
	match jenis:
		Jenis.PASSIVE:
			return "PASSIVE"
		Jenis.NEUTRAL:
			return "NEUTRAL"
		Jenis.AGGRESSIVE:
			return "AGGRESSIVE"
	return "AGGRESSIVE"

static func nama_keadaan(keadaan: int) -> String:
	match keadaan:
		Keadaan.TENANG:
			return "TENANG"
		Keadaan.LARI:
			return "LARI"
		Keadaan.KEJAR:
			return "KEJAR"
		Keadaan.SERANG:
			return "SERANG"
	return "TENANG"

## Jenis semasa mob. Nod yang tiada medan `jenis` dianggap AGGRESSIVE, iaitu
## tingkah laku lama: semua senjata automatik menembaknya.
static func jenis_nod(nod: Node) -> int:
	if nod == null or not is_instance_valid(nod):
		return Jenis.AGGRESSIVE
	if not ("jenis" in nod):
		return Jenis.AGGRESSIVE
	var nilai = nod.get("jenis")
	if typeof(nilai) != TYPE_INT:
		return Jenis.AGGRESSIVE
	return int(nilai)

## Keadaan semasa mob (TENANG kalau nod tiada medan `keadaan`).
static func keadaan_nod(nod: Node) -> int:
	if nod == null or not is_instance_valid(nod) or not ("keadaan" in nod):
		return Keadaan.TENANG
	var nilai = nod.get("keadaan")
	if typeof(nilai) != TYPE_INT:
		return Keadaan.TENANG
	return int(nilai)

## Boleh ditembak secara automatik? Mob NEUTRAL tidak, sehingga pemain
## menekan ikon tembak dan mob itu bertukar jadi AGGRESSIVE.
static func boleh_tembak_auto(nod: Node) -> bool:
	return jenis_nod(nod) != Jenis.NEUTRAL

static func neutral(nod: Node) -> bool:
	return jenis_nod(nod) == Jenis.NEUTRAL

static func pasif(nod: Node) -> bool:
	return jenis_nod(nod) == Jenis.PASSIVE
