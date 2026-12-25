extends "res://scene/level_3/build_system/Spaceship/SpaceshipActual.gd"

const UpgradeLombong := preload("res://scene/level_3/build_system/Spaceship/UpgradeLombong.gd")
const BentukLombongRef := preload("res://scene/meteorite/bentuk_lombong.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")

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
## dan batu lombong). Tanpa upgrade, mayat mob, mob hidup dan binaan TIDAK
## boleh dilombong. Upgrade Reinforced Drill (dibeli di tab Upgrade Space
## Factory) menukar glow V dan alur gerudi menjadi merah, membolehkan gerudi
## mencederakan mob hidup dan melombong mayat mob. Hasil lombong masuk
## inventori kapal itu sendiri (simpanan kapal).

## PNG kapal lombong: badan perak, jalur oren dan gerudi di hadapan.
const TEKSTUR_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/mining_ship.png")
## PNG kapal lombong rosak: badan gelap, lubang dan percikan oren.
const TEKSTUR_LOMBONG_ROSAK := preload("res://scene/level_3/build_system/Spaceship/MiningShip_rosak.png")
## Ikon butang Mining Tool: gerudi sian dengan glow biru.
const IKON_ALAT_LOMBONG := preload("res://scene/ui/mining_tool_icon.png")
const WARNA_ALAT_LOMBONG := Color(0.37, 0.83, 1.0, 1.0)
## Warna glow V dan alur gerudi selepas upgrade: merah.
const WARNA_UPGRADE := Color(1.0, 0.22, 0.22, 1.0)
const WARNA_ALUR_UPGRADE := Color(1.0, 0.52, 0.46, 0.95)

## Kumpulan objek yang boleh dilombong. "Meteorit" = meteorit yang hanyut,
## "BatuLombong" = batu, bijih, kristal tenaga dan serpihan kapal di biome.
## Mayat mob ada kumpulan sendiri ("Mayat") dan TIDAK disenaraikan di sini.
const KUMPULAN_LOMBONG: Array[String] = ["Meteorit", "BatuLombong"]

## Kumpulan mob hidup yang boleh dicederakan gerudi selepas upgrade. Semua
## jenis mob (husk, raider, lebah, ikan, bos) berada dalam kumpulan "enemy";
## kumpulan lain disertakan sebagai jaring keselamatan. "enemies" TIDAK
## disenaraikan kerana meteorit juga berada dalam kumpulan itu.
const KUMPULAN_MOB: Array[String] = ["enemy", "Raider", "Lebah"]

## Gegaran kecil badan kapal semasa gerudi mengetuk (px).
const GEGAR_LOMBONG: float = 0.9

## Jidar sentuhan gerudi ikut BentukLombong.jidar_sentuh_gerudi(): objek
## berpoligon guna margin detection yang sama dengan Area2D, objek tanpa
## poligon (mob/mayat) kekal 2 px.

## Jidar tambahan untuk mob hidup (px). Kapal dan badan mob berhenti pada
## jarak jejari masing-masing, jadi hujung gerudi tetap sedikit di luar
## sempadan mob walaupun kapal sedang menekan mob itu. Jidar ini memastikan
## gerudi dianggap bersentuhan dan merosakkan mob secara berterusan.
const JIDAR_MOB: float = 10.0

## Jejari AOE serangan gerudi upgrade terhadap mob HIDUP (px), diukur dari
## hujung gerudi ke pusat mob. Satu ketukan gerudi memberi damage kepada
## semua mob hidup dalam kawasan ini serentak. Objek lombong dan mayat tidak
## terjejas oleh AOE; mereka kekal diserang satu per satu.
const JEJARI_AOE_MOB: float = 56.0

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
	const WARNA_ALUR_BIRU := Color(0.62, 0.94, 1.0, 0.95)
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
	## Glow berbentuk GARISAN V sian: lebar di pangkal (menyelubungi pangkal
	## gerudi dekat badan kapal) dan menirus ke satu titik di hujung gerudi.
	## Kawasan dalam V kosong dan telus (tiada isian). Saiz tetap; koordinat
	## dalam ruang tempatan gerudi jadi ia ikut putaran dan kedudukan gerudi.
	## Pangkal V tepat di pangkal gerudi (muncung badan kapal), hujung tepat
	## di hujung gerudi.
	const GLOW_PANGKAL_Y := PANGKAL_Y
	const GLOW_HUJUNG_Y := HUJUNG_Y
	## Setengah lebar pangkal V (px). Penuh 9 px = ikut lebar gerudi (~8-10 px).
	const GLOW_LEBAR_PANGKAL := 4.5
	## Tebal garisan (px): teras nipis terang dengan dua lapis halo pudar.
	const GLOW_TEBAL_TERAS := 1.0
	const GLOW_TEBAL_HALO := 2.4
	const GLOW_TEBAL_HALO_LUAR := 3.6
	## Alpha rendah untuk halo supaya nampak bercahaya, bukan pepejal.
	const GLOW_ALFA_TERAS := 0.95
	const GLOW_ALFA_HALO := 0.26
	const GLOW_ALFA_HALO_LUAR := 0.12
	## Halo dipendekkan sedikit sebelum titik hujung supaya hujung V kekal
	## tajam (dua garisan teras bertemu) tanpa bonggol cahaya berbentuk dot.
	const GLOW_PENDEK_HALO := 2.6
	const GLOW_PENDEK_HALO_LUAR := 3.6

	## Warna semasa glow V dan alur. Bertukar merah selepas upgrade.
	var warna: Color = WARNA
	var warna_alur: Color = WARNA_ALUR_BIRU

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

	## Geometri glow GARISAN V dalam ruang tempatan gerudi. Dua garisan:
	## kiri dari (-GLOW_LEBAR_PANGKAL, GLOW_PANGKAL_Y) ke titik hujung
	## (0, GLOW_HUJUNG_Y), kanan cermin daripadanya. Tiada titik isi padu.
	## Pulangan kosong bila gerudi mati, jadi glow hilang bersama gerudi.
	func glow_v() -> Dictionary:
		if not hidup:
			return {}
		var hujung := Vector2(0.0, GLOW_HUJUNG_Y)
		return {
			"kiri": [Vector2(-GLOW_LEBAR_PANGKAL, GLOW_PANGKAL_Y), hujung],
			"kanan": [Vector2(GLOW_LEBAR_PANGKAL, GLOW_PANGKAL_Y), hujung],
			"titik_hujung": hujung,
			"lebar_pangkal": GLOW_LEBAR_PANGKAL * 2.0,
		}

	func _draw() -> void:
		if not hidup:
			return
		var denyut: float = 0.88 + 0.12 * sin(_masa * 12.0)
		# Glow GARISAN V sian: dua garisan nipis bercahaya dari pangkal lebar
		# ke satu titik tajam di hujung gerudi. Hanya garisan dilukis; dalam V
		# kekal kosong. Ia ikut kedudukan dan putaran gerudi kerana dilukis
		# dalam ruang tempatan gerudi.
		var v: Dictionary = glow_v()
		if not v.is_empty():
			for sisi in ["kiri", "kanan"]:
				var garisan: Array = v[sisi]
				var mula: Vector2 = garisan[0]
				var hujung: Vector2 = garisan[1]
				var arah: Vector2 = (hujung - mula).normalized()
				draw_line(mula, hujung - arah * GLOW_PENDEK_HALO_LUAR,
					Color(warna.r, warna.g, warna.b, GLOW_ALFA_HALO_LUAR * denyut),
					GLOW_TEBAL_HALO_LUAR, true)
				draw_line(mula, hujung - arah * GLOW_PENDEK_HALO,
					Color(warna.r, warna.g, warna.b, GLOW_ALFA_HALO * denyut),
					GLOW_TEBAL_HALO, true)
				draw_line(mula, hujung, Color(minf(warna.r * 1.4, 1.0), minf(warna.g * 1.08, 1.0),
					minf(warna.b * 1.08, 1.0), GLOW_ALFA_TERAS * denyut), GLOW_TEBAL_TERAS, true)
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
				warna_alur, 1.0)
			i += 1
		# Tiada titik bulat di hujung: hujung V ialah dua garisan yang bertemu.

@export_group("Alat Melombong")
## Jarak penapis murah dari pusat kapal ke pusat objek lombong (px). Nilai ini
## BUKAN syarat melombong: ia hanya menghadkan objek yang disemak. Syarat
## sebenar ialah hujung gerudi menyentuh sempadan objek
## (BentukLombong.jidar_sentuh_gerudi).
@export var jarak_lombong: float = 64.0
## Selang antara dua ketukan gerudi (saat). Satu ketukan = satu popup "+1"
## dan satu drop. 0.5 saat = dua popup sesaat.
@export var sela_lombong: float = 0.5
## HP objek lombong yang ditolak setiap ketukan. Kekal 1 untuk meteorit dan
## objek mineable lain; nilai ini TIDAK dipakai untuk mob hidup.
@export var kerosakan_lombong: int = 1
## Damage kepada MOB HIDUP setiap ketukan gerudi selepas upgrade. Kadar
## ketukan kekal `sela_lombong` (0.5 saat). Berasingan daripada
## `kerosakan_lombong` supaya kadar melombong objek tidak berubah.
@export var kerosakan_mob: int = 3

## Level setiap upgrade Mining Ship (0 = belum ada, 1..10 = level semasa;
## Reinforced Drill `gerudi` hanya 0 atau 1). Setiap level kekal melalui
## simpanan; semua level hilang bila kapal musnah (HP 0) atau discrap.
var _level_upgrade: Dictionary = {
	"gerudi": 0,
	"efisien_tenaga": 0,
	"reinforced_hull": 0,
	"harvest_module": 0,
	"power_drill": 0,
}

## HP maksimum asas kapal (sebelum upgrade Reinforced Hull).
var _hp_maks_asas: float = 50.0
## Hasil lombong terkumpul untuk pecahan peratus Harvest Module.
var _hasil_terkumpul: float = 0.0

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
## Kunci bunyi gelung gerudi kapal (satu pemain 2D per kapal).
var _kunci_gelung_lombong: String = ""
## true bila gelung bunyi gerudi kapal sedang diminta berbunyi.
var _gelung_lombong_berbunyi: bool = false
## Grace/histeresis keadaan menyentuh gerudi: hilang satu bingkai/sasaran
## pecah sekejap tidak terus mematikan gerudi; kekal true selama ini (saat).
## Nilai longgar ~0.4 s supaya bunyi drill berterusan tanpa mula/henti berulang.
const MASA_GRACE_SENTUH_GERUDI: float = 0.4
var _masa_sentuh_gerudi_terakhir: float = -1000.0
var _token_grace_sentuh: int = 0
var _timer_grace_sentuh_aktif: bool = false

# ----------------------------------------------------------
# Rupa: PNG sendiri + gerudi berpusing di hadapan
# ----------------------------------------------------------
## Gerudi dipasang selepas badan kapal dibina oleh induk.
func _ready() -> void:
	super()
	_hp_maks_asas = hp_maks
	if _badan == null or not is_instance_valid(_badan):
		return
	_gerudi = GerudiBerputar.new()
	_gerudi.name = "Gerudi"
	# Hadapan kapal ialah -Y dalam ruang badan kapal. Gerudi diletak pada
	# muncung supaya pangkalnya tertutup badan kapal.
	_gerudi.position = Vector2(0.0, -10.0)
	_badan.add_child(_gerudi)
	_kemas_kini_warna_gerudi()
	if not tree_exiting.is_connected(_henti_gelung_lombong):
		tree_exiting.connect(_henti_gelung_lombong)


func jenis_kapal() -> String:
	return "kapal_lombong"

## Alat tangan wajib ikut aksi. Nod pemain tiada (ujian/legasi tanpa pemandu)
## kekal seperti sedia ada; dalam permainan pemain sentiasa ada semasa memandu.
func _pemain_ada_alat_untuk_aksi(aksi: String) -> bool:
	if _pemain == null or not is_instance_valid(_pemain):
		return true
	return EquipSenjataRef.ada_alat_untuk_aksi(_pemain, aksi)

func _ada_alat_kapal() -> bool:
	return _pemain_ada_alat_untuk_aksi("lombong") \
			or _pemain_ada_alat_untuk_aksi("harvest")


## Keadaan alat lombong untuk multiplayer. Klien lain mainkan rupa gerudi
## yang sama (glow, alur, tujah, gegaran badan) daripada nilai ini.
func keadaan_lombong() -> Dictionary:
	var menyentuh: bool = _gerudi != null and is_instance_valid(_gerudi) and _gerudi.menyentuh
	return {
		"hidup": _alat_aktif and _ada_alat_kapal() and not _rosak and _dipandu,
		"menyentuh": menyentuh,
		"warna": _gerudi.warna.to_html(false) if _gerudi != null and is_instance_valid(_gerudi) else "",
		"warna_alur": _gerudi.warna_alur.to_html(false) if _gerudi != null and is_instance_valid(_gerudi) else "",
	}


## Cermin keadaan alat lombong daripada pemain lain. Tiada logik lombong:
## hanya rupa gerudi yang dimainkan.
func set_keadaan_lombong(hidup: bool, menyentuh: bool, warna_html: String = "", warna_alur_html: String = "") -> void:
	if _gerudi == null or not is_instance_valid(_gerudi):
		return
	if warna_html != "":
		_gerudi.warna = Color.html(warna_html)
	if warna_alur_html != "":
		_gerudi.warna_alur = Color.html(warna_alur_html)
	_gerudi.hidup = hidup
	if not hidup:
		# Alat dimatikan: bersih serta-merta tanpa grace.
		_batalkan_grace_sentuh()
		_gerudi.menyentuh = false
		_gerudi.queue_redraw()
		_henti_gelung_lombong()
		_hentikan_gegar_badan()
		return
	# Cermin MP guna grace yang sama: satu snapshot "tidak menyentuh" tidak
	# terus mematikan gelung jika sentuhan kembali dalam ~0.4 saat.
	_set_gerudi_menyentuh(menyentuh)
	_gerudi.queue_redraw()
	if not _gerudi.menyentuh:
		_hentikan_gegar_badan()


## Level upgrade semasa (0 = belum ada, 1..10 = level).
func level_upgrade(id: String) -> int:
	return int(_level_upgrade.get(id, 0))


## Adakah kapal ini sudah ada upgrade dengan id ini (level >= 1)?
func sudah_upgrade(id: String) -> bool:
	return level_upgrade(id) > 0


## True bila Mining Ship ini sudah mempunyai upgrade gerudi (level >= 1).
func sudah_upgrade_gerudi() -> bool:
	return sudah_upgrade("gerudi")


func sudah_upgrade_efisien_tenaga() -> bool:
	return sudah_upgrade("efisien_tenaga")


func sudah_upgrade_reinforced_hull() -> bool:
	return sudah_upgrade("reinforced_hull")


func sudah_upgrade_harvest_module() -> bool:
	return sudah_upgrade("harvest_module")


func sudah_upgrade_power_drill() -> bool:
	return sudah_upgrade("power_drill")


## Naikkan level upgrade `id` sebanyak 1 (maksimum ikut id; Reinforced Drill
## hanya sekali). Pulangkan level baharu. Dipanggil Space Factory selepas bahan
## untuk level itu ditolak.
func naik_level_upgrade(id: String) -> int:
	if not _level_upgrade.has(id):
		return 0
	var arus: int = int(_level_upgrade[id])
	if arus >= UpgradeLombong.level_maks(id):
		return arus
	var baharu: int = arus + 1
	_level_upgrade[id] = baharu
	match id:
		"gerudi":
			# Warna glow merah hanya menandakan upgrade gerudi sudah dimiliki.
			_kemas_kini_warna_gerudi()
		"reinforced_hull":
			var asas: float = _hp_maks_asas if _hp_maks_asas > 0.0 else 50.0
			hp_maks = asas + UpgradeLombong.hp_maks(baharu) - 50.0
			hp = hp_maks
			_kemas_kini_status()
			_segarkan_butang()
	return baharu


## Pasang/set upgrade mengikut id. Sama dengan naik satu level; dikekalkan
## untuk panggilan lama dan ujian.
func pasang_upgrade(id: String) -> void:
	naik_level_upgrade(id)


## Pasang upgrade gerudi Level 1: warna glow V dan alur bertukar merah, dan
## gerudi boleh mencederakan mob hidup serta melombong mayat mob.
func pasang_upgrade_gerudi() -> void:
	if level_upgrade("gerudi") <= 0:
		naik_level_upgrade("gerudi")


func pasang_upgrade_efisien_tenaga() -> void:
	naik_level_upgrade("efisien_tenaga")


func pasang_upgrade_reinforced_hull() -> void:
	naik_level_upgrade("reinforced_hull")


func pasang_upgrade_harvest_module() -> void:
	naik_level_upgrade("harvest_module")


func pasang_upgrade_power_drill() -> void:
	naik_level_upgrade("power_drill")


## Mask gerakan prediksi klien: alat hidup buka layer lombong, sama seperti
## server dan singleplayer. Multiplayer tambah lapisan pemain (1).
func _mask_gerak_mp() -> int:
	if bool(get("_alat_aktif")) and _ada_alat_kapal() and not _rosak:
		return (MASK_GERAK | 1) & ~LAYER_LOMBONG
	return MASK_GERAK | 1


## Prediksi kapal sendiri: selepas gerak, had tembus batu sama seperti server
## dan singleplayer supaya kapal tidak masuk jauh ke dalam objek lombong.
func _prediksi_gerak_kapal(arah: Vector2, delta: float) -> void:
	super(arah, delta)
	if bool(get("_alat_aktif")) and _ada_alat_kapal() and not _rosak:
		_had_tembus()


## Kos tenaga bergerak bagi kapal ini. Efficient Energy kurangkan ikut level.
func _kos_tenaga_gerak() -> float:
	var kadar: float = UpgradeLombong.faktor_tenaga(level_upgrade("efisien_tenaga"))
	return tenaga_gerak_saat * kadar


## Damage gerudi kepada mob hidup setiap ketukan. Reinforced Drill dan Power
## Drill menambah damage ikut level masing-masing.
func pakai_state_kapal_server(d: Dictionary) -> void:
	_alat_aktif = bool(d.get("alat_aktif", _alat_aktif))
	var up = d.get("upgrade", {})
	if typeof(up) == TYPE_DICTIONARY:
		for id_up in UpgradeLombong.ID:
			_level_upgrade[id_up] = UpgradeLombong.hadkan_level(id_up, int(up.get(id_up, 0)))
	super(d)
	if _gerudi != null and is_instance_valid(_gerudi):
		_kemas_kini_warna_gerudi()
		_gerudi.queue_redraw()
	if not get_meta("dari_server", false):
		_segarkan_butang()

func _kerosakan_mob_berkesan() -> int:
	return UpgradeLombong.damage_gerudi(level_upgrade("gerudi"), level_upgrade("power_drill"))


func _kemas_kini_warna_gerudi() -> void:
	if _gerudi == null or not is_instance_valid(_gerudi):
		return
	var ada: bool = sudah_upgrade("gerudi")
	_gerudi.warna = WARNA_UPGRADE if ada else GerudiBerputar.WARNA
	_gerudi.warna_alur = WARNA_ALUR_UPGRADE if ada else GerudiBerputar.WARNA_ALUR_BIRU
	_gerudi.queue_redraw()


## Kapal musnah (HP 0): semua upgrade hilang bersama kapal yang rosak dan
## HP maksimum kembali ke nilai asas.
func _rosakkan_kapal() -> void:
	super()
	var ada_upgrade: bool = false
	for id in UpgradeLombong.ID:
		if int(_level_upgrade.get(id, 0)) > 0:
			ada_upgrade = true
		_level_upgrade[id] = 0
	hp_maks = _hp_maks_asas if _hp_maks_asas > 0.0 else 50.0
	_hasil_terkumpul = 0.0
	_kemas_kini_warna_gerudi()
	_kemas_kini_status()
	if ada_upgrade:
		_segarkan_butang()


## Semua level upgrade ikut masuk fail simpanan melalui SaveComponent. Kunci
## bool lama (upgrade_gerudi dll.) dikekalkan untuk keserasian data lama.
func get_data_simpanan_tambahan() -> Dictionary:
	var data: Dictionary = super()
	for id in UpgradeLombong.ID:
		data["level_upgrade_" + id] = level_upgrade(id)
	data["upgrade_gerudi"] = sudah_upgrade("gerudi")
	data["upgrade_efisien_tenaga"] = sudah_upgrade("efisien_tenaga")
	data["upgrade_reinforced_hull"] = sudah_upgrade("reinforced_hull")
	data["upgrade_harvest_module"] = sudah_upgrade("harvest_module")
	data["upgrade_power_drill"] = sudah_upgrade("power_drill")
	return data


func pakai_data_simpanan_tambahan(data: Dictionary) -> void:
	super(data)
	for id in UpgradeLombong.ID:
		var lvl: int = 0
		var kunci_level: String = "level_upgrade_" + id
		if data.has(kunci_level):
			lvl = UpgradeLombong.hadkan_level(id, int(data.get(kunci_level, 0)))
		else:
			# Data simpanan lama: bool true bermakna Level 1.
			var kunci_bool: String = "upgrade_" + id
			if bool(data.get(kunci_bool, false)):
				lvl = 1
		_level_upgrade[id] = UpgradeLombong.hadkan_level(id, lvl)
	var asas: float = _hp_maks_asas if _hp_maks_asas > 0.0 else 50.0
	hp_maks = asas + (UpgradeLombong.hp_maks(level_upgrade("reinforced_hull")) - 50.0)
	if data.has("hp"):
		hp = clampf(float(data["hp"]), 0.0, hp_maks)
	_kemas_kini_warna_gerudi()
	_kemas_kini_status()
	_segarkan_butang()


func kos_bina() -> Array:
	return [
		{"id": "item_0009", "nama": "Steel", "ikon": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn", "diperlukan": 20},
		{"id": "item_0003", "nama": "Raw Silica", "ikon": "res://scene/Item/0003RawSilica/Image_495.png", "scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn", "diperlukan": 12},
		{"id": "item_0002", "nama": "Meteorite Ice", "ikon": "res://scene/Item/0002MeteoriteIce/Image_393.png", "scene_path": "res://scene/Item/0002MeteoriteIce/MeteoriteIce.tscn", "diperlukan": 4},
	]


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
	var mahu: bool = not _alat_aktif
	if mahu and not _ada_alat_kapal():
		return
	if _kapal_mp_server():
		NetworkManager.send({"type": "kapal_alat", "id": _id_server_kapal(), "aktif": mahu})
		return
	_alat_aktif = mahu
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
	if _gerudi != null and is_instance_valid(_gerudi):
		if _gerudi.hidup and _gerudi.menyentuh:
			_gegar_badan(GEGAR_LOMBONG)
		else:
			_hentikan_gegar_badan()
	if _kapal_mp_server():
		# Klien pemandu mengira gerakan sendiri; had tembus batu kekal sama
		# seperti singleplayer tetapi hanya untuk klien pemandu MP.
		if _dipandu and not _rosak:
			if bool(get("_alat_aktif")):
				_had_tembus()
			else:
				_tolak_keluar_lombong()
		return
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
	if not _ada_alat_kapal():
		_alat_aktif = false
		_sasaran_lombong = null
		_masa_lombong = 0.0
		_set_gerudi_aktif(false)
		_segarkan_butang()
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


## Api ekzos semasa menggerudi: kekuatan kecil tetap (0..1). Api ini guna
## ApiEkzos yang sama seperti kapal bergerak, jadi warna dan gayanya sama.
const EKZOS_LOMBONG_INTENSITI: float = 0.4


## Api ekzos kapal lombong. Bila Mining Tool hidup dan gerudi benar-benar
## sedang menggerudi objek lombong (sasaran sah + gerudi menujah, keadaan sama
## dengan gegaran kapal/objek), api kecil keluar di belakang kapal walaupun
## kapal berhenti. Bila Mining Tool hidup tetapi tiada objek, tiada api. Bila
## kapal sedang bergerak, kekuatan api ikut kelajuan seperti biasa (tidak
## dikurangkan). Bila Mining Tool mati, tingkah laku asal dikekalkan.
func _kemas_kini_ekzos(arah: Vector2, delta: float) -> void:
	var menggerudi: bool = _alat_aktif and not _rosak and _dipandu \
			and _gerudi != null and is_instance_valid(_gerudi) and _gerudi.menyentuh \
			and (_sasaran_lombong != null and is_instance_valid(_sasaran_lombong) or _kapal_mp_server())
	if menggerudi and arah.length() < EKZOS_LOMBONG_INTENSITI:
		arah = Vector2(0.0, -EKZOS_LOMBONG_INTENSITI)
	_kemas_kini_api_ekzos(arah, delta)


## Api ekzos Mining Ship pemain lain dalam multiplayer: ikut kelajuan snapshot
## dan menyala kecil semasa gerudi benar-benar menyentuh objek lombong.
func _kemas_kini_ekzos_server(delta: float, vel: Vector2) -> void:
	var menggerudi: bool = _alat_aktif and not _rosak \
			and _gerudi != null and is_instance_valid(_gerudi) and _gerudi.hidup \
			and _gerudi.menyentuh
	var nisbah: float = 0.0
	if not _rosak and hp > 0.0:
		nisbah = clampf(vel.length() / maxf(kelajuan, 1.0), 0.0, 1.0)
	if menggerudi:
		nisbah = maxf(nisbah, EKZOS_LOMBONG_INTENSITI)
	_kemas_kini_api_ekzos(Vector2(0.0, nisbah), delta)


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
	if not aktif:
		_batalkan_grace_sentuh()
	if _gerudi != null and is_instance_valid(_gerudi):
		_gerudi.hidup = aktif
		_gerudi.menyentuh = aktif and _gerudi.menyentuh
		_gerudi.queue_redraw()
	# Alat hidup sahaja (belum menyentuh sasaran) tidak memainkan gelung
	# gerudi. Hanya bunyi butang aktifkan dimainkan oleh _togol_alat_lombong.
	if not aktif:
		_henti_gelung_lombong()
	_set_tembus(aktif)
	if aktif:
		return
	if _badan != null and is_instance_valid(_badan):
		_badan.position = Vector2.ZERO
	if _gerudi != null and is_instance_valid(_gerudi):
		_gerudi.menyentuh = false
	_hentikan_gegar_sasaran()


## Gelung gerudi kapal: berbunyi berulang hanya bila gerudi benar-benar
## menggerudi/menuai sasaran, dan dihentikan bila sasaran hilang, alat mati,
## pemain turun atau kapal musnah.
func _kunci_bunyi_gelung_lombong() -> String:
	if _kunci_gelung_lombong == "":
		_kunci_gelung_lombong = "kapal_lombong_%d" % get_instance_id()
	return _kunci_gelung_lombong

func _kemas_kini_gelung_lombong() -> void:
	if _gelung_lombong_berbunyi:
		Sfx.kemas_kini_gelung(_kunci_bunyi_gelung_lombong(), global_position)
		return
	_gelung_lombong_berbunyi = true
	Sfx.mula_gelung(_kunci_bunyi_gelung_lombong(), "mining_drill", global_position, -5.0)

func _henti_gelung_lombong() -> void:
	if _kunci_gelung_lombong != "" and _gelung_lombong_berbunyi:
		Sfx.henti_gelung(_kunci_gelung_lombong, 0.10)
	_gelung_lombong_berbunyi = false


## Gerudi menusuk objek (putaran laju + tujah) atau hanya berpusing perlahan.
## Keadaan menyentuh mempunyai grace ~0.4 s: kehilangan satu bingkai/sasaran
## pecah tidak terus mematikan putaran laju; sentuh semula dalam tempoh itu
## menyambung tanpa jeda. Gelung bunyi kekal berterusan selagi alat hidup
## (walaupun sasaran pecah); alat dimatikan memaksa false dan henti serta-merta.
func _set_gerudi_menyentuh(sentuh: bool) -> void:
	if _gerudi == null or not is_instance_valid(_gerudi):
		return
	if sentuh:
		_masa_sentuh_gerudi_terakhir = Time.get_ticks_msec() / 1000.0
		_token_grace_sentuh += 1
		_timer_grace_sentuh_aktif = false
		_pakai_menyentuh_gerudi(true)
		return
	if not _gerudi.menyentuh:
		_batalkan_grace_sentuh()
		return
	if Time.get_ticks_msec() / 1000.0 - _masa_sentuh_gerudi_terakhir < MASA_GRACE_SENTUH_GERUDI:
		_jadual_grace_sentuh()
		return
	_batalkan_grace_sentuh()
	_pakai_menyentuh_gerudi(false)

func _pakai_menyentuh_gerudi(sentuh: bool) -> void:
	if _gerudi == null or not is_instance_valid(_gerudi):
		return
	var dulu: bool = _gerudi.menyentuh
	_gerudi.menyentuh = sentuh
	_gerudi.queue_redraw()
	if sentuh:
		_kemas_kini_gelung_lombong()
	elif dulu:
		# Sasaran pecah/hilang bukan sebab untuk mematikan bunyi gerudi:
		# gelung hanya berhenti bila alat dimatikan (_set_gerudi_aktif(false)
		# atau set_keadaan_lombong(hidup=false)).
		if _gerudi.hidup:
			_kemas_kini_gelung_lombong()
		else:
			_henti_gelung_lombong()
		_hentikan_gegar_badan()

func _batalkan_grace_sentuh() -> void:
	_token_grace_sentuh += 1
	_timer_grace_sentuh_aktif = false
	_masa_sentuh_gerudi_terakhir = -1000.0

func _jadual_grace_sentuh() -> void:
	if _timer_grace_sentuh_aktif:
		return
	_timer_grace_sentuh_aktif = true
	var token: int = _token_grace_sentuh
	var sisa: float = maxf(0.0, MASA_GRACE_SENTUH_GERUDI - (Time.get_ticks_msec() / 1000.0 - _masa_sentuh_gerudi_terakhir))
	if not is_inside_tree():
		_selesai_grace_sentuh(token)
		return
	get_tree().create_timer(sisa).timeout.connect(_selesai_grace_sentuh.bind(token))

func _selesai_grace_sentuh(token: int) -> void:
	if token != _token_grace_sentuh:
		return
	_timer_grace_sentuh_aktif = false
	if _gerudi == null or not is_instance_valid(_gerudi):
		return
	if Time.get_ticks_msec() / 1000.0 - _masa_sentuh_gerudi_terakhir < MASA_GRACE_SENTUH_GERUDI - 0.001:
		_jadual_grace_sentuh()
		return
	if _gerudi.menyentuh:
		_pakai_menyentuh_gerudi(false)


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
	var mask_asal := (MASK_GERAK | 1) if _mp_klien() else MASK_GERAK
	if aktif:
		collision_mask = mask_asal & ~LAYER_LOMBONG
		return
	collision_mask = mask_asal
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
			var tolak: Vector2 = BentukLombongRef.tolak_bulatan(
				calon, global_position, JEJARI_GERAK - TEMBUS_MENDALAM)
			if tolak == Vector2.ZERO:
				continue
			global_position += tolak
			ditolak = true
		if not ditolak:
			return


## Tolak kapal keluar dari objek lombong supaya tidak tersangkut dalam
## collision lama selepas alat dimatikan atau objek habis.
func _tolak_keluar_lombong() -> void:
	for _ulang in 2:
		var ditolak: bool = false
		for calon in _senarai_lombong_dekat():
			var tolak: Vector2 = BentukLombongRef.tolak_bulatan(
				calon, global_position, JEJARI_GERAK + JIDAR_KELUAR)
			if tolak == Vector2.ZERO:
				continue
			global_position += tolak.limit_length(TOLAK_KELUAR_MAKS)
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
	var kumpulan_semak: Array[String] = []
	for k in KUMPULAN_LOMBONG:
		kumpulan_semak.append(k)
	# Klien MP: meteorit cermin server tiada dalam kumpulan "Meteorit" (supaya
	# tidak dilombong tempatan), jadi sertakan untuk had tembus 8 px sahaja.
	if _mp_klien():
		kumpulan_semak.append("MeteoritLombongMP")
	for kumpulan in kumpulan_semak:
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
	return BentukLombongRef.jarak_bertanda(objek, _hujung_gerudi())


## Hujung gerudi benar-benar menyentuh permukaan objek lombong?
func _hujung_gerudi_menyentuh(objek: Node2D) -> bool:
	return _jarak_hujung_ke_sempadan(objek) <= BentukLombongRef.jidar_sentuh_gerudi(objek)


## Objek lombong yang hujung gerudinya sentuh dan paling hampir. Objek yang
## hujung gerudi tidak sentuh TIDAK dipulangkan, jadi tiada ketukan, tiada
## popup dan HP objek kekal. Jarak pusat kapal hanya penapis murah.
func _cari_bahan_lombong() -> Node2D:
	var terdekat: Node2D = null
	var jarak_terdekat: float = INF
	var ada_gerudi: bool = _pemain_ada_alat_untuk_aksi("lombong")
	var ada_kapak: bool = _pemain_ada_alat_untuk_aksi("harvest")
	var kumpulan: Array[String] = ["Meteorit", "BatuLombong"]
	# Upgrade membuka mayat mob dan mob hidup sebagai sasaran gerudi.
	if sudah_upgrade("gerudi"):
		kumpulan.append("Mayat")
		for kumpulan_mob in KUMPULAN_MOB:
			kumpulan.append(kumpulan_mob)
	var sudah: Dictionary = {}
	for kumpulan_semasa in kumpulan:
		for calon in get_tree().get_nodes_in_group(kumpulan_semasa):
			if calon == null or not is_instance_valid(calon) or not (calon is Node2D):
				continue
			if (calon as Node).is_queued_for_deletion():
				continue
			if sudah.has(calon):
				continue
			sudah[calon] = true
			if calon.is_in_group("Mayat"):
				if not ada_kapak or not sudah_upgrade("gerudi") or not _adalah_sasaran_upgrade(calon):
					continue
			elif _ialah_mob(calon):
				if not ada_gerudi or not sudah_upgrade("gerudi") or not _adalah_mob_hidup(calon):
					continue
			elif not ada_gerudi or not ("hp" in calon):
				continue
			var objek := calon as Node2D
			if global_position.distance_to(objek.global_position) > _jarak_semak():
				continue
			# Syarat arah hadap: kapal mesti mengadap objek (gerudi di hadapan).
			if not BentukLombongRef.kapal_mengadap_lombong(self, objek):
				continue
			# Syarat sebenar: hujung gerudi mesti menyentuh sempadan objek.
			var jarak: float = _jarak_hujung_ke_sempadan(objek)
			var jidar_sentuh: float = BentukLombongRef.jidar_sentuh_gerudi(objek)
			if _ialah_mob(objek):
				jarak -= JIDAR_MOB
			if jarak > jidar_sentuh or jarak >= jarak_terdekat:
				continue
			jarak_terdekat = jarak
			terdekat = objek
	return terdekat


## Mayat mob yang masih ada hasil harvest boleh dilombong gerudi selepas upgrade.
func _adalah_mayat_boleh_lombong(calon: Node) -> bool:
	if not calon.is_in_group("Mayat"):
		return false
	if not calon.has_method("harvest") or not calon.has_method("baki_harvest"):
		return false
	return int(calon.call("baki_harvest")) > 0


## Nod ini mob hidup (bukan mayat, kapal, pemain atau binaan)?
func _ialah_mob(calon: Node) -> bool:
	if calon == null or not is_instance_valid(calon):
		return false
	if calon.is_in_group("Mayat"):
		return false
	for kumpulan_mob in KUMPULAN_MOB:
		if calon.is_in_group(kumpulan_mob):
			return true
	return false


## Mob hidup yang boleh dicederakan gerudi selepas upgrade. Semua mob hidup
## dikira, termasuk mob NEUTRAL dan PASSIVE. Sokong mob yang ada take_damage
## pada akar (HuskLurker, bos) atau pada HealthComponent (Lebah, Piranha,
## PutterFish).
func _adalah_mob_hidup(calon: Node) -> bool:
	if not _ialah_mob(calon):
		return false
	if calon.is_queued_for_deletion():
		return false
	if "_dalam_teleport" in calon and bool(calon.get("_dalam_teleport")):
		return false
	if "sedang_mati" in calon and bool(calon.get("sedang_mati")):
		return false
	if "is_dying" in calon and bool(calon.get("is_dying")):
		return false
	if calon.has_method("take_damage"):
		if "hp" in calon and int(calon.get("hp")) <= 0:
			return false
		return true
	var hc: Node = calon.get_node_or_null("HealthComponent")
	if hc != null and hc.has_method("take_damage"):
		if "hp" in hc and int(hc.get("hp")) <= 0:
			return false
		return true
	return false


func _adalah_sasaran_upgrade(calon: Node) -> bool:
	return _adalah_mayat_boleh_lombong(calon) or _adalah_mob_hidup(calon)


## Satu ketukan gerudi: tolak HP objek, tunjuk retak/kilat, dan beri hasil.
## Bila HP habis, objek pecah dan hilang.
func _ketuk_sasaran() -> void:
	var sasaran := _sasaran_lombong
	if sasaran == null or not is_instance_valid(sasaran):
		_sasaran_lombong = null
		return
	var ada_gerudi: bool = _pemain_ada_alat_untuk_aksi("lombong")
	var ada_kapak: bool = _pemain_ada_alat_untuk_aksi("harvest")
	# Mayat mob: satu ketukan = satu harvest. Drop masuk inventori KAPAL,
	# bukan beg pemain, dan mayat tidak memanggil DropComponent pemain.
	if sasaran.is_in_group("Mayat"):
		if not ada_kapak or not sudah_upgrade("gerudi") or not _adalah_mayat_boleh_lombong(sasaran):
			_sasaran_lombong = null
			_masa_lombong = 0.0
			return
		if sasaran.has_method("harvest_untuk_kapal"):
			sasaran.call("harvest_untuk_kapal")
		else:
			sasaran.call("harvest")
		_beri_hasil(sasaran)
		if not is_instance_valid(sasaran) or sasaran.is_queued_for_deletion() \
				or not _adalah_mayat_boleh_lombong(sasaran):
			_sasaran_lombong = null
			_masa_lombong = 0.0
		return
	# Mob hidup: satu ketukan = serangan AOE gerudi kepada SEMUA mob hidup
	# dalam kawasan di sekeliling hujung gerudi dengan damage sedia ada.
	if _ialah_mob(sasaran):
		if not ada_gerudi or not sudah_upgrade("gerudi") or not _adalah_mob_hidup(sasaran):
			_sasaran_lombong = null
			_masa_lombong = 0.0
			return
		var terkena: Array[Node2D] = _mob_dalam_aoe()
		if terkena.is_empty():
			terkena.append(sasaran)
		var damage_gerudi: int = _kerosakan_mob_berkesan()
		for mob in terkena:
			if not is_instance_valid(mob) or not _adalah_mob_hidup(mob):
				continue
			_serang_mob(mob)
			DamageNumber.tunjuk(mob, mob.global_position, float(damage_gerudi))
			var hp_mob: Vector2i = _hp_dan_maks_mob(mob)
			if hp_mob.y > 0:
				DamageNumber.tunjuk_hp(mob, maxi(0, hp_mob.x), hp_mob.y)
		if not _adalah_mob_hidup(sasaran):
			_sasaran_lombong = null
			_masa_lombong = 0.0
		return
	if not ada_gerudi:
		_sasaran_lombong = null
		_masa_lombong = 0.0
		return
	# Multiplayer: meteorit cermin milik server. Hantar ketukan dan tunggu
	# mesej "drop" server; HP dan item tidak diubah tempatan.
	if sasaran.get_meta("dari_server", false):
		if sasaran.has_method("_kilat"):
			sasaran.call("_kilat")
		_gegar_ketukan_sasaran(sasaran)
		NetworkManager.send({"type": "lombong", "id": int(sasaran.get_meta("id_server", 0))})
		return
	var baki: int = int(sasaran.get("hp")) - kerosakan_lombong
	sasaran.set("hp", maxi(baki, 0))
	# Objek lombong sedia ada lukis retak dan kilat dalam kaedah sendiri.
	if sasaran.has_method("_kemas_kini_keretakan"):
		sasaran.call("_kemas_kini_keretakan")
	if sasaran.has_method("_kilat"):
		sasaran.call("_kilat")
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


## HP semasa dan HP maksimum mob: ambil daripada HealthComponent (Lebah,
## Piranha, PutterFish) atau terus daripada akar mob (HuskLurker, bos).
func _hp_dan_maks_mob(mob: Node) -> Vector2i:
	var sumber: Array = [mob.get_node_or_null("HealthComponent"), mob]
	for nod in sumber:
		if nod == null or not is_instance_valid(nod):
			continue
		if "hp" in nod and "max_hp" in nod:
			return Vector2i(int(nod.get("hp")), int(nod.get("max_hp")))
	return Vector2i(-1, -1)


## Semua mob hidup dalam kawasan AOE di sekeliling hujung gerudi, termasuk
## mob neutral dan passive. Mayat dan objek lombong tidak disenaraikan.
func _mob_dalam_aoe() -> Array[Node2D]:
	var hasil: Array[Node2D] = []
	var pusat: Vector2 = _hujung_gerudi()
	var sudah: Dictionary = {}
	for kumpulan_mob in KUMPULAN_MOB:
		for calon in get_tree().get_nodes_in_group(kumpulan_mob):
			if calon == null or not is_instance_valid(calon) or not (calon is Node2D):
				continue
			if sudah.has(calon):
				continue
			sudah[calon] = true
			if not _adalah_mob_hidup(calon):
				continue
			var mob := calon as Node2D
			if pusat.distance_to(mob.global_position) <= JEJARI_AOE_MOB:
				hasil.append(mob)
	return hasil


## Serang satu mob hidup dengan satu ketukan gerudi.
func _serang_mob(mob: Node2D) -> void:
	var damage: float = float(_kerosakan_mob_berkesan())
	# Multiplayer: mob cermin milik server; hantar damage ke server.
	if mob.get_meta("dari_server", false):
		var id_musuh := int(mob.get_meta("id_server", 0))
		if id_musuh > 0:
			NetworkManager.send({"type": "musuh", "id": id_musuh, "damage": damage})
		return
	if mob.has_method("take_damage"):
		mob.call("take_damage", damage)
		return
	var hc: Node = mob.get_node_or_null("HealthComponent")
	if hc != null and hc.has_method("take_damage"):
		hc.call("take_damage", damage)


## Hasil lombong masuk inventori KAPAL ini, bukan beg pemain. Item dipilih
## daripada DropComponent objek itu, sama jadual dengan lombong pemain.
## Harvest Module menambah hasil ikut level (+25% setiap level): pecahan
## dikumpul, jadi Lv1 memberi 5 drop bagi setiap 4 ketukan.
func _beri_hasil(sasaran: Node) -> void:
	var data := _pilih_drop(sasaran)
	if data.is_empty():
		return
	var jumlah: int = 1
	var kadar: float = UpgradeLombong.pengganda_harvest(level_upgrade("harvest_module"))
	if kadar > 1.0001:
		_hasil_terkumpul += kadar
		jumlah = int(floor(_hasil_terkumpul + 0.0001))
		_hasil_terkumpul = maxf(0.0, _hasil_terkumpul - float(jumlah))
	var banyak: int = tambah_simpanan(data, jumlah)
	if banyak <= 0:
		return
	var ikon = data.get("ikon")
	var teks_popup: String = "+%d %s" % [banyak, str(data.get("nama", "Item"))]
	var pos_dunia: Vector2 = (sasaran as Node2D).global_position
	DropComponent.tunjuk_popup_terapung(ikon, teks_popup, pos_dunia, self)
	# Chime +1 yang sama untuk mining dan harvest.
	Sfx.mainkan_di("dapat_item", pos_dunia, -4.0)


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
	var ikon = barang.get("ikon_barang")
	var ikon_path := ""
	if ikon is Texture2D:
		ikon_path = (ikon as Texture2D).resource_path
	var data := {
		"id": str(barang.get("id_barang")),
		"nama": str(barang.get("nama_barang")),
		"ikon": ikon,
		"ikon_path": ikon_path,
		"scene_path": pilih.resource_path,
	}
	barang.free()
	if data["id"].is_empty():
		return {}
	return data
