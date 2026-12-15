extends "res://scene/level_3/build_system/Spaceship/SpaceshipActual.gd"

## Kapal lombong (2x2 tile).
##
## Logik SAMA dengan kapal kecil: gerak, tenaga, HP, boarding, keluar kapal,
## inventori kapal dan bina di kilang. Semua itu diwarisi daripada
## SpaceshipActual.gd; fail ini hanya menukar tiga perkara:
##   1. PNG sendiri (badan kapal dengan gerudi di hadapan).
##   2. Tiada senjata: tiada menara rail gun, tiada peluru, tiada tembakan.
##   3. Butang rail gun diganti dengan butang "Mining Tool".
##
## Bila Mining Tool hidup, kapal melombong objek lombong yang dekat (meteorit
## dan batu lombong). Mayat mob, mob hidup dan binaan TIDAK boleh dilombong.
## Hasil masuk inventori kapal itu sendiri (simpanan kapal).

## PNG kapal lombong: badan perak, jalur oren dan gerudi di hadapan.
const TEKSTUR_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/mining_ship.png")
## PNG kapal lombong rosak: badan gelap, lubang dan percikan oren.
const TEKSTUR_LOMBONG_ROSAK := preload("res://scene/level_3/build_system/Spaceship/MiningShip_rosak.png")
## Ikon butang Mining Tool: gerudi sian dengan glow biru.
const IKON_ALAT_LOMBONG := preload("res://scene/ui/mining_tool_icon.png")
const WARNA_ALAT_LOMBONG := Color(0.37, 0.83, 1.0, 1.0)

## Kumpulan objek yang boleh dilombong. "Meteorit" = meteorit yang hanyut,
## "BatuLombong" = batu, bijih, kristal tenaga dan serpihan kapal di biome.
## Mayat mob ada kumpulan sendiri ("Mayat") dan TIDAK disenaraikan di sini.
const KUMPULAN_LOMBONG: Array[String] = ["Meteorit", "BatuLombong"]

## Gegaran kecil badan kapal semasa gerudi mengetuk (px).
const GEGAR_LOMBONG: float = 0.9

## Jidar sentuhan di hujung gerudi (px). Lombong hanya mula bila hujung
## gerudi berada dalam jidar ini dari sempadan objek lombong. Fixed.
const SENTUH_JIDAR: float = 2.0

## Kedudukan hujung gerudi dalam ruang badan kapal (px). Gerudi diletak pada
## y = -10 dan hujungnya (GerudiBerputar.HUJUNG_Y) ialah -5, jadi hujung gerudi
## berada 15 px di hadapan pusat badan kapal. Tujah kecil gerudi (rupa sahaja)
## tidak dikira supaya sasaran tidak berkelip.
const HUJUNG_GERUDI := Vector2(0.0, -15.0)

## Lapisan fizik objek lombong. Meteorit dan batu lombong (batu sarang, bijih,
## kristal tenaga, serpihan kapal) semuanya pada layer 8. Hanya bit inilah yang
## dibuka sementara supaya gerudi boleh masuk ke dalam objek lombong. Dinding,
## perabot, binaan dan pintu kekal pejal kerana layer mereka tidak disentuh.
const LAYER_LOMBONG: int = 8

## Berapa dalam badan kapal dibenarkan masuk ke dalam objek lombong (px).
## Fixed. Pusat kapal berhenti pada (jejari objek + JEJARI_GERAK - nilai ini),
## jadi hujung gerudi masuk kira-kira 7 px ke dalam permukaan batu dan kapal
## tidak melepasi ke sebelah sana.
const TEMBUS_MENDALAM: float = 8.0

## Jarak tambahan supaya kapal betul-betul terlepas dari objek selepas alat
## dimatikan (px). Fixed.
const JIDAR_KELUAR: float = 0.5

## Maksimum kapal ditolak keluar dari objek lombong dalam satu bingkai (px).
## Fixed.
const TOLAK_KELUAR_MAKS: float = 32.0

## Gerudi di hadapan kapal. Bila Mining Tool hidup, gerudi menyala glow biru
## dan alur spiralnya bergerak ke bawah pada paksi panjang gerudi, jadi ia
## nampak berpusing seperti mengorek masuk. Bila ada objek lombong, gerudi
## menujah ke hadapan sedikit berulang kali, kapal bergegar dan objek lombong
## turut tersentak setiap ketukan.
class GerudiBerputar:
	extends Node2D

	const WARNA := Color(0.37, 0.83, 1.0, 1.0)
	## Laju alur spiral bergerak ke bawah semasa mengorek (px/saat). Fixed.
	const LAJU_ALUR := 14.0
	## Laju alur spiral bila alat hidup tetapi tiada objek lombong. Fixed.
	const LAJU_ALUR_LAHAN := 5.0
	## Kitaran tujah ke hadapan sesaat. Fixed.
	const LAJU_TUJAH := 6.0
	## Jarak tujah gerudi ke arah batu (px). Fixed.
	const JARAK_TUJAH := 2.5
	## Bentuk gerudi: hujung menunjuk -Y (hadapan kapal), pangkal di muncung
	## kapal. Saiz ini ikut gerudi dalam PNG (32 px) supaya tidak terlalu
	## panjang dan tidak menembusi badan kapal.
	const HUJUNG_Y := -5.0
	const PANGKAL_Y := 4.0
	const LEBAR_PANGKAL := 2.2
	## Jarak antara dua alur spiral pada badan gerudi (px).
	const JARAK_ALUR := 2.5
	## Glow berbentuk kon V yang menyelubungi gerudi: sempit di pangkal (di
	## muncung badan kapal) dan melebar ke arah hujung, melepasi hujung gerudi
	## sedikit supaya bentuk V jelas kelihatan pada skrin kecil. Saiz tetap
	## (fixed); koordinat dalam ruang tempatan gerudi.
	const GLOW_PANGKAL_Y := PANGKAL_Y + 0.5
	## Hujung kon 11.5 px melepasi mata gerudi: panjang kon 21 px.
	const GLOW_HUJUNG_Y := HUJUNG_Y - 11.5
	## Setengah lebar kon di hujung (px). Penuh 15 px = ~3.4 kali lebar gerudi.
	const GLOW_LEBAR_HUJUNG := 7.5
	## Bilangan jalur melintang untuk gradasi lembut dari tengah ke tepi.
	const GLOW_JALUR := 8
	## Alpha glow: paling terang di tengah, pudar ke tepi dan ke pangkal.
	const GLOW_ALFA_TENGAH := 0.72
	const GLOW_ALFA_PANGKAL := 0.12

	var hidup: bool = false
	## True bila gerudi sedang menusuk objek lombong: putaran laju + tujah.
	var menyentuh: bool = false
	var _masa: float = 0.0
	## Berapa jauh alur sudah bergerak ke bawah (px), sentiasa 0..JARAK_ALUR.
	var _alur: float = 0.0
	## Kedudukan asal gerudi pada badan kapal. Tujah bermula dari sini.
	var _asal: Vector2 = Vector2.ZERO

	func _ready() -> void:
		# Di atas sprite kapal (z 0) supaya kon kelihatan sepenuhnya.
		z_index = 2
		_asal = position
		set_process(true)

	func _process(delta: float) -> void:
		if not hidup:
			return
		_masa += delta
		var laju: float = LAJU_ALUR if menyentuh else LAJU_ALUR_LAHAN
		_alur = fmod(_alur + delta * laju, JARAK_ALUR)
		# Tujah: gerudi maju ke arah batu lalu berundur, hanya bila menyentuh.
		if menyentuh:
			var tujah: float = 0.5 - 0.5 * cos(_masa * TAU * LAJU_TUJAH)
			position = _asal + Vector2(0.0, -JARAK_TUJAH * tujah)
		else:
			position = _asal
		queue_redraw()

	## Geometri glow kon V dalam ruang tempatan gerudi. Setiap 3 titik ialah
	## satu segi tiga: apex sempit di pangkal, tapak lebar di hujung gerudi.
	## Warna ikut titik: tengah terang, tepi dan pangkal pudar (alpha rendah).
	## Pulangan kosong bila gerudi mati, jadi glow hilang bersama gerudi.
	func glow_kon(setengah: float = GLOW_LEBAR_HUJUNG,
			alfa_tengah: float = GLOW_ALFA_TENGAH,
			alfa_pangkal: float = GLOW_ALFA_PANGKAL) -> Dictionary:
		var titik := PackedVector2Array()
		var warna := PackedColorArray()
		if not hidup or setengah <= 0.0:
			return {"titik": titik, "warna": warna, "segitiga": 0}
		var akar := Vector2(0.0, GLOW_PANGKAL_Y)
		for i in GLOW_JALUR:
			var x0: float = -setengah + 2.0 * setengah * float(i) / float(GLOW_JALUR)
			var x1: float = -setengah + 2.0 * setengah * float(i + 1) / float(GLOW_JALUR)
			var t0: float = 1.0 - absf(x0) / setengah
			var t1: float = 1.0 - absf(x1) / setengah
			titik.append(akar)
			titik.append(Vector2(x0, GLOW_HUJUNG_Y))
			titik.append(Vector2(x1, GLOW_HUJUNG_Y))
			warna.append(Color(WARNA.r, WARNA.g, WARNA.b, alfa_pangkal))
			warna.append(Color(WARNA.r, WARNA.g, WARNA.b, alfa_tengah * t0))
			warna.append(Color(WARNA.r, WARNA.g, WARNA.b, alfa_tengah * t1))
		return {"titik": titik, "warna": warna, "segitiga": GLOW_JALUR}

	func _lukis_kon(glow: Dictionary) -> void:
		var titik: PackedVector2Array = glow["titik"]
		var warna: PackedColorArray = glow["warna"]
		for i in int(glow["segitiga"]):
			var j: int = i * 3
			draw_polygon(PackedVector2Array([titik[j], titik[j + 1], titik[j + 2]]),
				PackedColorArray([warna[j], warna[j + 1], warna[j + 2]]))

	func _draw() -> void:
		if not hidup:
			return
		var denyut: float = 0.88 + 0.12 * sin(_masa * 12.0)
		# Glow kon V biru sian: kon luar yang lembut dan kon dalam yang lebih
		# terang di tengah. Bentuk dan saiz kekal; ia ikut kedudukan dan
		# putaran gerudi kerana dilukis dalam ruang tempatan gerudi.
		_lukis_kon(glow_kon(GLOW_LEBAR_HUJUNG, GLOW_ALFA_TENGAH * denyut,
			GLOW_ALFA_PANGKAL * denyut))
		_lukis_kon(glow_kon(GLOW_LEBAR_HUJUNG * 0.45, GLOW_ALFA_TENGAH * 1.15 * denyut,
			GLOW_ALFA_PANGKAL * 0.8 * denyut))
		# Alur spiral: bergerak ke bawah badan gerudi dan miring bergilir,
		# jadi nampak berpusing pada paksi panjang, bukan seperti kipas.
		# Gerudi asal dalam PNG kekal kelihatan di bawah alur ini.
		var panjang: float = PANGKAL_Y - HUJUNG_Y
		var i: int = 0
		while true:
			var y: float = HUJUNG_Y + _alur + float(i) * JARAK_ALUR
			if y > PANGKAL_Y:
				break
			var lebar: float = LEBAR_PANGKAL * (y - HUJUNG_Y) / panjang
			var miring: float = 0.8 * sin(float(i) * 2.1 + _alur * 1.4)
			draw_line(Vector2(-lebar, y - miring), Vector2(lebar, y + miring),
				Color(0.62, 0.94, 1.0, 0.95), 1.0)
			i += 1
		# Mata gerudi di hujung.
		draw_circle(Vector2(0.0, HUJUNG_Y), 1.3, Color(1.0, 1.0, 1.0, 0.95))

@export_group("Alat Melombong")
## Jarak penapis murah dari pusat kapal ke pusat objek lombong (px). Nilai ini
## BUKAN syarat melombong: ia hanya menghadkan objek yang disemak. Syarat
## sebenar ialah hujung gerudi menyentuh sempadan objek (SENTUH_JIDAR).
@export var jarak_lombong: float = 64.0
## Selang antara dua ketukan gerudi (saat). Satu ketukan = satu popup "+1"
## dan satu drop. 0.5 saat = dua popup sesaat.
@export var sela_lombong: float = 0.5
## HP objek yang ditolak setiap ketukan.
@export var kerosakan_lombong: int = 1

var _butang_lombong: Button = null
## Mining Tool hidup atau mati. Butang toggle mengubah nilai ini.
var _alat_aktif: bool = false
## Keadaan butang terakhir supaya gaya tidak dibina semula tiap bingkai.
var _ui_alat: bool = false
## Objek lombong yang sedang diketuk gerudi.
var _sasaran_lombong: Node2D = null
var _masa_lombong: float = 0.0
## Gerudi berpusing di hadapan kapal (rupa sahaja, tiada fizik).
var _gerudi: GerudiBerputar = null
## Objek lombong yang sedang bergegar kerana ketukan gerudi.
var _sasaran_gegar: Node2D = null
## true semasa gerudi dibenarkan menembus objek lombong (Mining Tool hidup).
var _tembus_aktif: bool = false

# ----------------------------------------------------------
# Rupa: PNG sendiri + gerudi berpusing di hadapan
# ----------------------------------------------------------
## Gerudi dipasang selepas badan kapal dibina oleh induk.
func _ready() -> void:
	super()
	if _badan == null or not is_instance_valid(_badan):
		return
	_gerudi = GerudiBerputar.new()
	_gerudi.name = "Gerudi"
	# Hadapan kapal ialah -Y dalam ruang badan kapal. Gerudi diletak pada
	# muncung supaya pangkalnya tertutup badan kapal.
	_gerudi.position = Vector2(0.0, -10.0)
	_badan.add_child(_gerudi)


func _tekstur_kapal() -> Texture2D:
	return TEKSTUR_LOMBONG


func _tekstur_rosak() -> Texture2D:
	return TEKSTUR_LOMBONG_ROSAK


## Kapal lombong tiada senjata: tiada menara rail gun dibina langsung.
func _bina_menara() -> void:
	_menara.clear()

# ----------------------------------------------------------
# BUTANG MINING TOOL (ganti butang rail gun)
# ----------------------------------------------------------
## Butang ini diletak di tempat yang SAMA seperti ikon turret kapal kecil,
## iaitu dalam lajur butang sisi di bawah ikon Exit dan ikon inventori kapal.
func _buat_butang_senjata(kolum: VBoxContainer) -> void:
	_butang_lombong = _buat_butang("ButangMiningTool", IKON_ALAT_LOMBONG)
	_butang_lombong.tooltip_text = "Mining Tool"
	_butang_lombong.visible = false
	_butang_lombong.pressed.connect(_togol_alat_lombong)
	kolum.add_child(_butang_lombong)


func _segarkan_butang_senjata() -> void:
	_ui_alat = _alat_aktif
	if _butang_lombong == null or not is_instance_valid(_butang_lombong):
		return
	_butang_lombong.visible = _dipandu and not _rosak
	_butang_lombong.tooltip_text = "Mining Tool: on" if _alat_aktif else "Mining Tool: off"
	_letak_gaya(_butang_lombong, WARNA_ALAT_LOMBONG, _alat_aktif)


func _senjata_ui_berubah() -> bool:
	return _alat_aktif != _ui_alat


func _matikan_senjata() -> void:
	_alat_aktif = false
	_ui_alat = false
	_sasaran_lombong = null
	_masa_lombong = 0.0
	_set_gerudi_aktif(false)


## Alat dimatikan bila pemain keluar dari kapal, sama seperti rail gun berhenti.
func _senjata_dilepas() -> void:
	_alat_aktif = false
	_sasaran_lombong = null
	_masa_lombong = 0.0
	_set_gerudi_aktif(false)


func _togol_alat_lombong() -> void:
	_alat_aktif = not _alat_aktif
	if not _alat_aktif:
		_sasaran_lombong = null
		_masa_lombong = 0.0
		_set_gerudi_aktif(false)
	_segarkan_butang()
	if _alat_aktif:
		Sfx.mainkan("railgun_on", -6.0)
	else:
		Sfx.mainkan("railgun_off", -6.0)

## Setiap bingkai fizik: had tembus objek lombong disemak SELEPAS kapal
## bergerak, supaya gerudi berhenti tepat di dalam batu.
func _physics_process(delta: float) -> void:
	super(delta)
	_kawal_tembus()


# ----------------------------------------------------------
# MELOMBONG
# ----------------------------------------------------------
## Setiap bingkai fizik: cari objek lombong yang hujung gerudinya SENTUH,
## kemudian ketuk gerudi setiap `sela_lombong` saat. Bila alat mati, tiada
## lombong.
func _kemas_kini_senjata(delta: float) -> void:
	if not _alat_aktif or _rosak or not _dipandu:
		_sasaran_lombong = null
		_masa_lombong = 0.0
		_set_gerudi_aktif(false)
		return
	var calon := _cari_bahan_lombong()
	if calon != _sasaran_lombong:
		# Sasaran bertukar atau hilang: sentakan objek lama dihentikan.
		_hentikan_gegar_sasaran()
		_sasaran_lombong = calon
		_masa_lombong = 0.0
	# Alat hidup: gerudi sentiasa menyala. Bila hujung gerudi TIDAK menyentuh
	# batu, gerudi hanya berpusing perlahan: tiada ketukan, tiada popup,
	# tiada gegaran dan HP objek tidak berkurang.
	_set_gerudi_aktif(true)
	if _sasaran_lombong == null or not is_instance_valid(_sasaran_lombong):
		_sasaran_lombong = null
		_set_gerudi_menyentuh(false)
		_hentikan_gegar_sasaran()
		_hentikan_gegar_badan()
		return
	_set_gerudi_menyentuh(true)
	_gegar_badan(GEGAR_LOMBONG)
	_masa_lombong += delta
	while _masa_lombong >= sela_lombong and is_instance_valid(_sasaran_lombong):
		_masa_lombong -= sela_lombong
		_ketuk_sasaran()


## Objek lombong terdekat dalam jarak_lombong. Hanya kumpulan lombong yang
## disemak, jadi mob hidup dan mayat mob tidak pernah jadi sasaran.
## Gegaran kecil badan kapal semasa gerudi mengetuk.
func _gegar_badan(kekuatan: float) -> void:
	if _badan == null or not is_instance_valid(_badan):
		return
	_badan.position = Vector2(randf_range(-kekuatan, kekuatan),
		randf_range(-kekuatan, kekuatan))


## Hentikan gegaran badan kapal serta-merta: hujung gerudi tidak lagi
## menyentuh batu, jadi kapal tidak boleh terus bergegar.
func _hentikan_gegar_badan() -> void:
	if _badan == null or not is_instance_valid(_badan):
		return
	_badan.position = Vector2.ZERO


## Sentakan kecil objek lombong setiap ketukan gerudi kapal. Hanya rupa objek
## yang bergerak; kedudukan globalnya tidak diubah, jadi ia tidak hanyut.
func _gegar_ketukan_sasaran(sasaran: Node2D) -> void:
	if sasaran == null or not is_instance_valid(sasaran):
		return
	if not sasaran.has_method("gegar_dari_kapal"):
		return
	_sasaran_gegar = sasaran
	sasaran.call("gegar_dari_kapal")


## Hentikan sentakan objek lombong serta-merta: alat dimatikan atau objek hilang.
func _hentikan_gegar_sasaran() -> void:
	var sasaran := _sasaran_gegar
	_sasaran_gegar = null
	if sasaran == null or not is_instance_valid(sasaran):
		return
	if sasaran.has_method("hentikan_gegar"):
		sasaran.call("hentikan_gegar")


## Hidupkan atau matikan rupa gerudi. Bila mati, kedudukan badan dipulihkan.
func _set_gerudi_aktif(aktif: bool) -> void:
	if _gerudi != null and is_instance_valid(_gerudi):
		_gerudi.hidup = aktif
		_gerudi.menyentuh = aktif and _gerudi.menyentuh
		_gerudi.queue_redraw()
	_set_tembus(aktif)
	if aktif:
		return
	if _badan != null and is_instance_valid(_badan):
		_badan.position = Vector2.ZERO
	if _gerudi != null and is_instance_valid(_gerudi):
		_gerudi.menyentuh = false
	_hentikan_gegar_sasaran()


## Gerudi menusuk objek (putaran laju + tujah) atau hanya berpusing perlahan.
func _set_gerudi_menyentuh(sentuh: bool) -> void:
	if _gerudi == null or not is_instance_valid(_gerudi):
		return
	_gerudi.menyentuh = sentuh


# ----------------------------------------------------------
# TEMBUS OBJEK LOMBONG: GERUDI MASUK KE DALAM BATU
# ----------------------------------------------------------
## Alat hidup: layer objek lombong dibuka dari mask kapal, jadi gerudi boleh
## masuk ke dalam batu. Alat mati: mask dipulihkan dan kapal ditolak keluar,
## jadi kapal tidak tersangkut dalam collision lama.
func _set_tembus(aktif: bool) -> void:
	if aktif == _tembus_aktif:
		return
	_tembus_aktif = aktif
	if aktif:
		collision_mask = MASK_GERAK & ~LAYER_LOMBONG
		return
	collision_mask = MASK_GERAK
	_tolak_keluar_lombong()


## Had tembus disemak setiap bingkai fizik. Hanya Mining Ship yang dipandu.
func _kawal_tembus() -> void:
	if not _dipandu:
		return
	if _tembus_aktif:
		_had_tembus()
	else:
		_tolak_keluar_lombong()


## Pusat kapal tidak dibenarkan lebih dekat daripada
## (jejari objek + JEJARI_GERAK - TEMBUS_MENDALAM) ke pusat objek lombong.
## Jadi badan kapal masuk 8 px sahaja ke dalam batu.
func _had_tembus() -> void:
	for _ulang in 2:
		var ditolak: bool = false
		for calon in _senarai_lombong_dekat():
			var objek := calon as Node2D
			var arah: Vector2 = global_position - objek.global_position
			var jarak: float = arah.length()
			var had: float = _jejari_lombong(calon) + JEJARI_GERAK - TEMBUS_MENDALAM
			if jarak >= had:
				continue
			global_position += _arah_tolak(arah, jarak) * (had - jarak)
			ditolak = true
		if not ditolak:
			return


## Tolak kapal keluar dari objek lombong supaya tidak tersangkut dalam
## collision lama selepas alat dimatikan atau objek habis.
func _tolak_keluar_lombong() -> void:
	for _ulang in 2:
		var ditolak: bool = false
		for calon in _senarai_lombong_dekat():
			var objek := calon as Node2D
			var arah: Vector2 = global_position - objek.global_position
			var jarak: float = arah.length()
			var had: float = _jejari_lombong(calon) + JEJARI_GERAK + JIDAR_KELUAR
			if jarak >= had:
				continue
			global_position += _arah_tolak(arah, jarak) * minf(had - jarak, TOLAK_KELUAR_MAKS)
			ditolak = true
		if not ditolak:
			return


## Arah menolak kapal keluar dari objek. Bila pusat bertindih tepat, guna
## arah hadapan kapal.
func _arah_tolak(arah: Vector2, jarak: float) -> Vector2:
	if jarak <= 0.001:
		return Vector2.UP
	return arah / jarak


## Senarai objek lombong yang cukup dekat untuk menyentuh kapal. Objek lain
## (jauh) tidak disemak, jadi semakan ini murah walaupun banyak meteorit.
func _senarai_lombong_dekat() -> Array[Node2D]:
	var senarai: Array[Node2D] = []
	var jarak_semak: float = _jarak_semak()
	for kumpulan in KUMPULAN_LOMBONG:
		for calon in get_tree().get_nodes_in_group(kumpulan):
			if calon == null or not is_instance_valid(calon) or not (calon is Node2D):
				continue
			var objek := calon as Node2D
			if objek.is_queued_for_deletion():
				continue
			if objek.is_in_group("Mayat") or objek.is_in_group("enemy"):
				continue
			if not ("hp" in objek):
				continue
			if global_position.distance_to(objek.global_position) > jarak_semak:
				continue
			senarai.append(objek)
	return senarai


## Jejari fizik objek lombong (px). Badan pejal StaticBody2D diutamakan kerana
## itulah sempadan yang menghalang kapal (meteorit 25.5 px, batu 22 px).
## Bila tiada bulatan, guna JEJARI_GERAK supaya tembus kekal kecil.
func _jejari_lombong(objek: Node) -> float:
	for anak in objek.get_children():
		if anak is CollisionObject2D:
			var jejari: float = _jejari_anak_bentuk(anak)
			if jejari > 0.0:
				return jejari
	var jejari_luar: float = _jejari_anak_bentuk(objek)
	if jejari_luar > 0.0:
		return jejari_luar
	return JEJARI_GERAK


## Jejari bulatan perlanggaran pertama dalam senarai anak `ibu`.
func _jejari_anak_bentuk(ibu: Node) -> float:
	for anak in ibu.get_children():
		if not (anak is CollisionShape2D):
			continue
		var bentuk = (anak as CollisionShape2D).shape
		if bentuk is CircleShape2D:
			return (bentuk as CircleShape2D).radius * (anak as Node2D).global_scale.x
	return 0.0


## Jarak penapis murah dari pusat kapal ke pusat objek lombong (px). Hujung
## gerudi hanya 15 px di hadapan pusat, jadi objek jauh tidak mungkin
## bersentuh. Nilai ini BUKAN syarat melombong.
func _jarak_semak() -> float:
	return jarak_lombong + 48.0


## Kedudukan hujung gerudi dalam dunia. Gerudi ialah anak badan kapal, jadi
## kedudukannya ikut putaran badan. Badan kapal yang tiada (contoh semasa ujian)
## guna arah hadapan kapal.
func _hujung_gerudi() -> Vector2:
	if _badan != null and is_instance_valid(_badan):
		return _badan.to_global(HUJUNG_GERUDI)
	return global_position + Vector2.UP.rotated(rotation) * absf(HUJUNG_GERUDI.y)


## Jarak dari hujung gerudi ke SEMPADAN objek lombong (px), bukan ke pusat
## kapal. Negatif bermakna hujung gerudi sudah masuk ke dalam batu.
func _jarak_hujung_ke_sempadan(objek: Node2D) -> float:
	return _hujung_gerudi().distance_to(objek.global_position) - _jejari_lombong(objek)


## Hujung gerudi benar-benar menyentuh permukaan objek lombong?
func _hujung_gerudi_menyentuh(objek: Node2D) -> bool:
	return _jarak_hujung_ke_sempadan(objek) <= SENTUH_JIDAR


## Objek lombong yang hujung gerudinya sentuh dan paling hampir. Objek yang
## hujung gerudi tidak sentuh TIDAK dipulangkan, jadi tiada ketukan, tiada
## popup dan HP objek kekal. Jarak pusat kapal hanya penapis murah.
func _cari_bahan_lombong() -> Node2D:
	var terdekat: Node2D = null
	var jarak_terdekat: float = INF
	for kumpulan in KUMPULAN_LOMBONG:
		for calon in get_tree().get_nodes_in_group(kumpulan):
			if calon == null or not is_instance_valid(calon) or not (calon is Node2D):
				continue
			if (calon as Node).is_queued_for_deletion():
				continue
			# Mayat dan mob tidak boleh dilombong (peringkat keselamatan).
			if calon.is_in_group("Mayat") or calon.is_in_group("enemy"):
				continue
			if not ("hp" in calon):
				continue
			var objek := calon as Node2D
			if global_position.distance_to(objek.global_position) > _jarak_semak():
				continue
			# Syarat sebenar: hujung gerudi mesti menyentuh sempadan objek.
			var jarak: float = _jarak_hujung_ke_sempadan(objek)
			if jarak > SENTUH_JIDAR or jarak >= jarak_terdekat:
				continue
			jarak_terdekat = jarak
			terdekat = objek
	return terdekat


## Satu ketukan gerudi: tolak HP objek, tunjuk retak/kilat, dan beri hasil.
## Bila HP habis, objek pecah dan hilang.
func _ketuk_sasaran() -> void:
	var sasaran := _sasaran_lombong
	if sasaran == null or not is_instance_valid(sasaran):
		_sasaran_lombong = null
		return
	var baki: int = int(sasaran.get("hp")) - kerosakan_lombong
	sasaran.set("hp", maxi(baki, 0))
	# Objek lombong sedia ada lukis retak dan kilat dalam kaedah sendiri.
	if sasaran.has_method("_kemas_kini_keretakan"):
		sasaran.call("_kemas_kini_keretakan")
	if sasaran.has_method("_kilat"):
		sasaran.call("_kilat")
	Sfx.mainkan_di("lombong", sasaran.global_position, -4.0)
	_beri_hasil(sasaran)
	if baki > 0:
		_gegar_ketukan_sasaran(sasaran)
		return
	# Objek pecah: meteorit guna destroy(), batu lombong guna hancur().
	# Tiada serpihan dan tiada popup "Batu pecah": objek terus hilang.
	if sasaran.has_method("destroy"):
		sasaran.call("destroy")
	elif sasaran.has_method("hancur"):
		sasaran.call("hancur")
	_sasaran_lombong = null
	_masa_lombong = 0.0
	_set_gerudi_aktif(false)


## Hasil lombong masuk inventori KAPAL ini, bukan beg pemain. Item dipilih
## daripada DropComponent objek itu, sama jadual dengan lombong pemain.
func _beri_hasil(sasaran: Node) -> void:
	var data := _pilih_drop(sasaran)
	if data.is_empty():
		return
	var banyak: int = tambah_simpanan(data, 1)
	if banyak <= 0:
		return
	var ikon = data.get("ikon")
	DropComponent.tunjuk_popup_terapung(ikon, "+1 %s" % str(data.get("nama", "Item")),
		(sasaran as Node2D).global_position, self)


## Pilih satu item daripada DropComponent objek lombong, ikut peratus drop
## yang sama seperti lombong pemain. Pulangan {} bila objek tiada drop
## (contoh batu lombok biome yang memang tiada item).
func _pilih_drop(sasaran: Node) -> Dictionary:
	var komponen: Node = sasaran.find_child("DropComponent", true, false)
	if komponen == null:
		return {}
	var senarai: Array = komponen.get("drop_scenes")
	if senarai == null or senarai.is_empty():
		return {}
	var peratus: Array = komponen.get("drop_percentages")
	var jumlah: float = 0.0
	for i in senarai.size():
		jumlah += float(peratus[i]) if i < peratus.size() else 10.0
	var baling: float = randf() * jumlah
	var jalan: float = 0.0
	var pilih: PackedScene = null
	for i in senarai.size():
		jalan += float(peratus[i]) if i < peratus.size() else 10.0
		if baling <= jalan:
			pilih = senarai[i]
			break
	if pilih == null:
		pilih = senarai[0]
	if pilih == null:
		return {}
	var barang = pilih.instantiate()
	if barang == null:
		return {}
	var data := {
		"id": str(barang.get("id_barang")),
		"nama": str(barang.get("nama_barang")),
		"ikon": barang.get("ikon_barang"),
		"scene_path": pilih.resource_path,
	}
	barang.free()
	if data["id"].is_empty():
		return {}
	return data
