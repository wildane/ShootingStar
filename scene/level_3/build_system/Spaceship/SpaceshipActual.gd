extends CharacterBody2D

const SafeArea := preload("res://scene/ui/SafeArea.gd")
const SusunRef := preload("res://scene/Inventory/InventoriSusun.gd")
const DurabilityRef := preload("res://scene/Item/Durability.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")

## Kapal angkasa kecil (2x2 tile).
##
## Bila pemain dekat kapal, satu ikon kapal muncul di tepi kanan skrin. Tekan
## ikon itu untuk naik. Ikon yang sama bertukar jadi ikon keluar, dan butang
## kawalan kapal (contoh rail gun) muncul di bawahnya. Semasa memandu, pemain
## disembunyi dan kapal bergerak dengan kawalan yang sama seperti pemain:
## joystick sentuh, klik/tap untuk gerak, dan WASD.

## Terbang ke tempat yang disentuh pada tanah: DIMATIKAN. Tukar kepada true
## untuk hidupkan semula. Kawalan lain (joystick, WASD, naik/turun kapal,
## tembak, pusing, zoom kamera dan UI) tidak terjejas.
var boleh_gerak_klik: bool = false

## Api ekzos di belakang kapal. Panjang api ikut kelajuan kapal: makin laju,
## makin panjang. Api berkelip sedikit supaya nampak hidup.
class ApiEkzos:
	extends Node2D

	## Kedudukan muncung enjin dalam ruang tempatan badan kapal.
	const ENJIN: Array[Vector2] = [Vector2(-4.0, 13.0), Vector2(0.0, 13.0), Vector2(4.0, 13.0)]
	const WARNA_LUAR := Color(0.30, 0.70, 1.0, 0.55)
	const WARNA_TENGAH := Color(0.55, 0.92, 1.0, 0.9)
	const WARNA_TERAS := Color(1.0, 1.0, 1.0, 0.95)

	var intensiti: float = 0.0
	var panjang_maks: float = 11.0
	var masa: float = 0.0

	func _draw() -> void:
		if intensiti <= 0.02:
			return
		# Kelip kecil supaya api nampak bergerak.
		var kelip: float = 0.85 + 0.15 * sin(masa * 34.0)
		var panjang: float = 2.0 + panjang_maks * intensiti * kelip
		for muncung in ENJIN:
			var hujung: Vector2 = muncung + Vector2(0.0, panjang)
			draw_colored_polygon(
				PackedVector2Array([muncung + Vector2(-2.0, 0.0), muncung + Vector2(2.0, 0.0),
					hujung + Vector2(0.8, 0.0), hujung + Vector2(-0.8, 0.0)]),
				WARNA_LUAR)
			draw_colored_polygon(
				PackedVector2Array([muncung + Vector2(-1.2, 0.0), muncung + Vector2(1.2, 0.0),
					hujung + Vector2(0.4, -1.0), hujung + Vector2(-0.4, -1.0)]),
				WARNA_TENGAH)
			draw_line(muncung, muncung + Vector2(0.0, panjang * 0.45), WARNA_TERAS, 1.4)

## Kesan teleport semasa naik atau keluar kapal: gelang cahaya mengembang,
## tiang cahaya nipis, dan percikan yang bergerak masuk atau keluar.
class KesanTeleport:
	extends Node2D

	const WARNA := Color(0.45, 0.9, 1.0, 1.0)
	const TEMPOH: float = 0.45

	## true = percikan bergerak masuk (naik), false = keluar (turun).
	var masuk: bool = true
	var _masa: float = 0.0

	func _ready() -> void:
		z_index = 6
		set_process(true)

	func _process(delta: float) -> void:
		_masa += delta
		queue_redraw()
		if _masa >= TEMPOH:
			queue_free()

	func _draw() -> void:
		var t: float = clampf(_masa / TEMPOH, 0.0, 1.0)
		var pudar: float = 1.0 - t
		# Gelang mengembang dari tengah kapal.
		for i in 2:
			var jejari: float = 5.0 + (16.0 + 7.0 * i) * t
			draw_arc(Vector2.ZERO, jejari, 0.0, TAU, 28,
				Color(WARNA.r, WARNA.g, WARNA.b, pudar * (0.75 - 0.25 * i)), 1.8)
		# Tiang cahaya menegak nipis.
		var tinggi: float = 24.0 * (0.5 + 0.5 * pudar)
		draw_line(Vector2(0.0, -tinggi), Vector2(0.0, tinggi),
			Color(WARNA.r, WARNA.g, WARNA.b, pudar * 0.45), 2.0)
		# Percikan kecil: masuk ke tengah atau keluar dari tengah.
		for i in 6:
			var sudut: float = TAU * float(i) / 6.0 + t * 1.6
			var jarak: float = lerpf(22.0, 2.0, t) if masuk else lerpf(2.0, 22.0, t)
			var titik := Vector2(cos(sudut), sin(sudut)) * jarak
			draw_circle(titik, 1.4, Color(WARNA.r, WARNA.g, WARNA.b, pudar))

## Kilat kecil di hujung laras. Ia menyala sekejap kemudian hilang sendiri.
class KilatMuncung:
	extends Node2D

	const WARNA_TERAS := Color(1.0, 1.0, 1.0, 1.0)
	const WARNA_CAHAYA := Color(0.45, 0.88, 1.0, 0.85)

	func _draw() -> void:
		# Bintang kecil yang menghala ke hadapan laras (-Y).
		draw_line(Vector2(0.0, 5.0), Vector2(0.0, -6.0), WARNA_TERAS, 1.4)
		draw_line(Vector2(-4.0, 2.0), Vector2(4.0, -2.0), WARNA_CAHAYA, 1.2)
		draw_line(Vector2(-2.5, 4.0), Vector2(2.5, -1.0), WARNA_CAHAYA, 1.2)
		draw_circle(Vector2(0.0, 0.0), 2.2, WARNA_CAHAYA)

	func nyala() -> void:
		scale = Vector2(1.3, 1.3)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(self, "scale", Vector2(0.3, 0.3), 0.12)
		tw.tween_property(self, "modulate:a", 0.0, 0.12)
		tw.chain().tween_callback(queue_free)

## Menara rail gun kecil: pangkal bulat dan laras panjang. Ia berpusing bebas
## 360 darjah untuk menghala ke musuh.
class MenaraRailgun:
	extends Node2D

	const PANJANG_LARAS: float = 9.0
	const WARNA_BESI := Color(0.20, 0.22, 0.27, 1.0)
	const WARNA_KELULI := Color(0.44, 0.48, 0.55, 1.0)
	const WARNA_CAHAYA := Color(0.42, 0.86, 1.0, 1.0)

	## Bila palsu, menara kelihatan mati: tiada cahaya dan tidak menembak.
	var aktif: bool = true

	## Hidupkan atau matikan cahaya menara.
	func set_aktif(nyala: bool) -> void:
		if aktif == nyala:
			return
		aktif = nyala
		queue_redraw()

	## Halakan laras ke sudut tempatan yang diberi. Laras menghala ke -Y.
	func halakan_rot(sudut: float, delta: float, kelajuan: float) -> void:
		rotation = lerp_angle(rotation, sudut, clampf(kelajuan * delta, 0.0, 1.0))

	## Arah laras dalam ruang tempatan menara (-Y) ditukar ke arah dunia.
	func arah_laras() -> Vector2:
		return Vector2.UP.rotated(global_rotation)

	## Titik hujung laras dalam koordinat dunia.
	func muncung() -> Vector2:
		return to_global(Vector2(0.0, -PANJANG_LARAS))

	## Kilat kecil di hujung laras.
	func kilat() -> void:
		var kesan := KilatMuncung.new()
		kesan.name = "KilatMuncung"
		kesan.position = Vector2(0.0, -PANJANG_LARAS - 1.0)
		add_child(kesan)
		kesan.nyala()

	func _draw() -> void:
		# Bila hidup: halo biru nipis di sekeliling pangkal, macam menyala.
		if aktif:
			draw_circle(Vector2.ZERO, 6.2, Color(0.42, 0.86, 1.0, 0.18))
			draw_circle(Vector2.ZERO, 4.9, Color(0.42, 0.86, 1.0, 0.22))
		var warna_besi: Color = WARNA_BESI if aktif else Color(0.16, 0.17, 0.20, 1.0)
		var warna_keluli: Color = WARNA_KELULI if aktif else Color(0.28, 0.30, 0.33, 1.0)
		var warna_cahaya: Color = WARNA_CAHAYA if aktif else Color(0.33, 0.35, 0.38, 1.0)
		draw_rect(Rect2(-1.5, -PANJANG_LARAS, 3.0, PANJANG_LARAS), warna_besi)
		draw_rect(Rect2(-1.0, -PANJANG_LARAS + 1.0, 2.0, PANJANG_LARAS - 1.0), warna_keluli)
		draw_rect(Rect2(-1.0, -PANJANG_LARAS - 2.0, 2.0, 2.0), warna_cahaya)
		draw_circle(Vector2.ZERO, 4.0, warna_besi)
		draw_circle(Vector2.ZERO, 3.0, warna_keluli)
		draw_circle(Vector2.ZERO, 1.6, warna_cahaya)

## Inventori kapal berubah (tambah/tolak). Panel inventori kapal yang sedang
## terbuka menyambung isyarat ini supaya paparan dikemas kini serta-merta.
signal simpanan_dikemaskini

const TEKSTUR := preload("res://scene/level_3/build_system/Spaceship/spaceship.png")
## Kesan teleport gate yang sama untuk animasi naik/keluar kapal multiplayer.
const KESAN_TELEPORT_GATE := preload("res://scene/level_3/build_system/doorway/KesanTeleport.gd")
## Sprite kapal rosak: lubang, retak, asap dan api kecil. Digunakan bila HP 0.
const TEKSTUR_ROSAK := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual_rosak.png")
const PELURU := preload("res://scene/level_3/build_system/Spaceship/SpaceshipBullet.tscn")
## Animasi scrap kapal musnah, sama gaya dengan kerja nyahbina dinding/perabot.
const ANIMASI_SCRAP := preload("res://scene/level_3/build_system/AnimasiScrap.gd")

@export_group("Pergerakan Kapal")
@export var kelajuan: float = 120.0
@export var rotation_speed: float = 12.0

@export_group("Tetapan Joystick")
@export var joystick_range: float = 60.0
@export var deadzone: float = 0.1

@export_group("Klik Untuk Gerak")
@export var click_to_move: bool = true
@export var jarak_berhenti: float = 4.0

@export_group("Papan Kekunci (WASD)")
@export var papan_kekunci_aktif: bool = true

@export_group("Senjata Kapal")
## Jarak kapal mengesan musuh. Sama konsep dengan dron: tembak hanya bila
## ada musuh dalam jarak ini dan laluan lurus tidak terhalang.
@export var detection_range: float = 220.0
# Lapisan dinding/pintu (2) dan persekitaran/meteorit (8) menghalang tembakan.
# Nilai bit: dinding = 2, meteorit/alam sekitar (layer 8) = 128. Nilai lama
# `2 | 8` tersasar ke layer 4, jadi meteorit tidak menghalang tembakan.
@export_flags_2d_physics var layers_that_block: int = 2 | 128
@export_flags_2d_physics var layers_for_enemies: int = 1
## Setiap sela ini kedua-dua menara rail gun tembak: satu peluru setiap
## menara. 1.0 = sekali sesaat.
@export var sela_tembakan: float = 1.0
## Jarak lekapan menara rail gun dari tengah kapal (kiri dan kanan).
@export var jarak_menara: float = 8.0
## Kelajuan menara berpusing menuju musuh.
@export var kelajuan_pusing_menara: float = 12.0
@export_group("HP dan Tenaga Kapal")
## HP maksimum kapal. HP ini BERASINGAN daripada HP pemain: serangan pada
## kapal menolak HP kapal, bukan HP pemain.
@export var hp_maks: float = 50.0
## Tenaga maksimum kapal.
@export var tenaga_maks: float = 100.0
## Kos tenaga semasa bergerak dan semasa menembak dibandingkan dengan regen:
## kapal pulih 6/s selepas jeda 0.6 saat, dan menembak setiap 1.0 saat,
## jadi antara dua voli pemain pulih ~2.4 tenaga. Kos tembakan mesti LEBIH
## BESAR daripada 2.4, kalau tidak tenaga tidak pernah habis semasa menembak
## sambil berhenti. Nilai 2.8 memberi turun bersih 0.4/s.
##
## Tenaga yang dipakai setiap saat semasa kapal bergerak.
## Sejarah: 12.0 (habis dalam 8.3 saat) -> 5.0 (20 saat) -> 2.5 (40 saat).
## Wildan kata turun 5.0 masih mendadak, jadi nilai diturunkan lagi ke 2.5.
@export var tenaga_gerak_saat: float = 2.5
## Tenaga yang dipakai setiap tembakan (satu voli dari kedua-dua menara).
## Sejarah: 4.0 -> 3.0 -> 2.8. Nilai 2.8 masih melebihi pulihan 2.4 antara
## dua voli, jadi tenaga masih turun walaupun kapal berhenti dan menembak
## tanpa henti. Ia tidak boleh diturunkan sampai 2.4 atau lebih rendah.
@export var kos_tenaga_tembakan: float = 2.8
## Tenaga yang pulih setiap saat bila kapal berhenti.
@export var tenaga_pulih_saat: float = 6.0
## Jeda sebelum tenaga mula pulih selepas kapal berhenti (saat).
@export var tenaga_jeda_pulih: float = 0.6

@export_group("Api Ekzos")
## Panjang maksimum api ekzos (px) bila kapal terbang laju penuh.
@export var panjang_ekzos: float = 11.0
## Saiz api ekzos ikut kelajuan semasa: 0 = berhenti, 1 = laju penuh.
var _intensiti_ekzos: float = 0.0
var _masa_api: float = 0.0

## Laras mesti dalam sudut ini (darjah) sebelum menembak. Ini menjamin muncung
## dan peluru menghala ke arah yang sama.
@export var toleransi_laras: float = 6.0

## Jarak sentuh pemain ke kapal untuk menu boleh dibuka (boarding/Exit).
## Nilai ini TIDAK dipakai oleh Scrap.
const JARAK_DEKAT: float = 56.0

## Jarak pemain untuk butang Scrap: hampir menyentuh badan kapal musnah.
## Badan kapal berjejari 16 px + pemain 6 px = bersentuh pada 22 px; 28 px
## memberi sedikit toleransi sentuhan tetapi jauh lebih dekat daripada boarding.
const JARAK_SCRAP: float = 28.0
## Part 14: kapal rosak yang tidak discrap hilang selepas 10 minit.
const MASA_DESPAWN_KAPAL_ROSAK: float = 600.0

## Mask perlanggaran kapal. Sama dengan mask pemain (astro2.tscn = 154) supaya
## kapal terhenti pada dinding dan halangan yang sama seperti pemain.
const MASK_GERAK: int = 154

## Jejari badan kapal untuk semakan perlanggaran (px). Sprite kapal 128 px
## dengan skala 0.25 = 32 px lebar, jadi jejari separuh lebar ialah 16 px.
## Nilai lama 12 px menyebabkan separuh badan kapal kelihatan masuk ke dalam
## meteorit dan dinding kilang walaupun badan fizik sudah berhenti.
const JEJARI_GERAK: float = 16.0

## Tempoh pudar masuk/keluar set HUD kapal (saat).
const TEMPOH_TUKAR_HUD: float = 0.2

## Toleransi sentuhan pada badan kapal (px). Jari tidak perlu tepat pada
## pusat badan: jejari badan (16 px) + toleransi kecil ini.
const JARAK_TEKAN_BADAN: float = 4.0


var _dipandu: bool = false
var _pemain: Node2D = null
var _mesin_state: Node = null
var _badan: Node2D = null
var _sprite: Sprite2D = null
var _menara: Array[MenaraRailgun] = []
var _ekzos: ApiEkzos = null
var _lapis: CanvasLayer = null
## Lajur butang HUD kapal (anak _lapis) yang dianimasikan alpha semasa tukar set.
var _kolum_sisi: VBoxContainer = null
## Cache kedudukan tengah menegak lajur HUD kanan kapal supaya offset tidak
## ditulis semula setiap bingkai bila viewport dan safe area tidak berubah.
var _tengah_skrin_y: float = -1.0
var _tengah_inset_atas: float = -1.0
var _tengah_inset_bawah: float = -1.0
var _tengah_tinggi_kolum: float = -1.0
var _hud_kapal_aktif: bool = false
var _hud_kapal_menunggu_hide: bool = false
var _tween_hud_kapal: Tween = null
## Badan fizik kapal (blok untuk peluru, lendir dan mob).

# Lapisan/mask asal pemain, dipulihkan selepas turun dari kapal.
var _lapisan_pemain: int = -1
var _mask_pemain: int = -1
var _butang_board: Button = null
## Butang Scrap di kedudukan butang Board, hanya untuk kapal musnah di luar kilang.
var _butang_scrap: Button = null
var _butang_railgun: Button = null
## Butang inventori kapal: muncul hanya semasa memandu, di bawah butang Exit.
var _butang_inventori: Button = null
## Panel inventori kapal (gaya Storage) dan latar gelapnya.
var _panel_inventori: Control = null
var _latar_inventori: ColorRect = null
## Cache calon Control untuk semakan _titik_atas_ui. Dikemas semula hanya bila
## nod ditambah/dibuang dalam pokok, bukan pada setiap tekan skrin.
var _calon_ui: Array = []
var _calon_ui_siap: bool = false
var _pokok_ui: SceneTree = null
## Pemilik kapal dalam MP (email); kosong dalam SP.
var _pemilik_kapal: String = ""
## Berat kapal daripada snapshot server (kapal cermin pemain lain).
var _berat_kapal_server: float = -1.0
## Level upgrade Small Spaceship (0 = asas, 1..5 setiap cabang) dan nilai asas
## kapal sebelum upgrade. Nilai asas diekod supaya kapal tanpa upgrade kekal
## dengan tetapan asal.
var _upgrade_kecil: Dictionary = {"tenaga": 0, "kelajuan": 0, "kerosakan": 0, "hp": 0}
var _kelajuan_asas_kecil: float = 120.0
var _tenaga_maks_asas_kecil: float = 100.0
var _hp_maks_asas_kecil: float = 50.0
## Isi inventori kapal INI sahaja: setiap entri
## {id, nama, ikon, ikon_path, scene_path, kuantiti}. Setiap kapal ada
## senarai sendiri, jadi barang kapal A tidak muncul dalam kapal B.
## Inventori ini HANYA menyimpan: tiada sambungan ke craft, BuildGrid atau
## bekalan bahan perabot.
var simpanan: Array[Dictionary] = []
## Rail gun hidup atau mati. Butang toggle mengubah nilai ini.
var _railgun_aktif: bool = true
# Simpan keadaan UI terakhir supaya gaya butang tidak dibina semula tiap frame.
var _ui_dekat: bool = false
## Kapal ini kapal paling dekat dengan pemain (butang Board hanya untuknya).
var _ui_terdekat: bool = false
## Pemain berada dalam jarak sentuh Scrap (JARAK_SCRAP) dengan kapal ini.
var _ui_dekat_scrap: bool = false
var _ui_dipandu: bool = false
var _ui_railgun: bool = true
## Pemain berada dalam kapal lain (dalam kumpulan DalamKapal). Disimpan supaya
## butang Board dikemas kini walaupun hanya keadaan ini berubah, contohnya
## selepas Exit membuang pemain dari kumpulan DalamKapal.
var _ui_dalam_lain: bool = false
## true semasa animasi naik/keluar berjalan. Elak tekan berganda.
var _sedang_board: bool = false
# Elak proses input pandu berganda antara _input dan _unhandled_input (web/Safari).
var _input_pandu_sudah: bool = false
var _input_pandu_bingkai: int = -1
# Diagnostik on-skrin untuk web/Safari (tanpa console).

## Ikon butang Board TIDAK ditetapkan: ia diambil daripada sprite kapal itu
## sendiri (_tekstur_board), jadi kapal jenis lain terus guna PNG-nya.
## Ikon berwarna + glow: bentuk ikut PNG kapal, warna ikut fungsi butang.
const IkonWarna := preload("res://scene/ui/IkonWarna.gd")
const IKON_RAILGUN: Texture2D = preload("res://scene/ui/railgun_icon.svg")
## Ikon butang inventori kapal: kotak berjejari cyan, gaya sama dengan ikon
## board/unboard.
const IKON_INVENTORI: Texture2D = preload("res://scene/ui/ship_inventory_icon.svg")
## Ikon butang Scrap: PNG generik kapal pecah merah + glow merah (semua kapal).
const IKON_SCRAP: Texture2D = preload("res://scene/ui/ikon_kapal_scrap_merah.png")
const NAMA_KAPAL_LALAI: String = "Ship"
const NAMA_KAPAL_MAKS: int = 16
const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")
## Bug 002-5: jarak ikon beg untuk penentuan ikon terdekat (kapal vs beg).
const SkripBeg := preload("res://scene/level_3/build_system/beg/BegBarang.gd")
const IkonInteraksiRef := preload("res://scene/ui/IkonInteraksi.gd")
## Panel inventori kapal guna saiz panel Storage (264 x 472 px).
const SAIZ_PANEL_INVENTORI := Vector2(264.0, 472.0)
## Kapasiti inventori kapal: bilangan JENIS barang. 40 jenis = 2 halaman grid
## 5 x 4. Bila kapal penuh, barang baharu tidak dapat masuk.
const KAPASITI_JENIS_SIMPANAN: int = 40
## Panel UI inventori kapal (gaya Storage: dua grid, pager, keterangan).
const PanelInventoriKapal := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
## Upgrade Small Spaceship: peraturan kongsi (kesan stat dan simpanan SP).
const UpgradeKapalKecil := preload("res://scene/level_3/build_system/Spaceship/UpgradeKapalKecil.gd")
const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")
const ItemDibuangRef := preload("res://scene/Item/ItemDibuang.gd")
const WARNA_BOARD := Color(0.37, 0.83, 1.0)
const WARNA_UNBOARD := Color(1.0, 0.69, 0.35)
const WARNA_RAILGUN := Color(0.37, 0.83, 1.0)
const WARNA_INVENTORI := Color(0.37, 0.83, 1.0)
const WARNA_SCRAP := Color(1.0, 0.27, 0.27, 1.0)
const IKON_HP: Texture2D = preload("res://assets/ui/ikon_hp.png")
const IKON_TENAGA: Texture2D = preload("res://assets/ui/ikon_energy.png")
const IKON_BERAT: Texture2D = preload("res://scene/ui/ikon/weight_icon.png")
## Saiz ikon HP/tenaga pada skrin (px), sama dengan kotak ikon butang lain.
const SAIZ_IKON_STATUS: float = 30.0
## Saiz tetap ikon Weight HUD (px), sama dengan HUD pemain. Ikon heart/tenaga
## kekal SAIZ_IKON_STATUS; tekstur Weight dipotong padding lutsinarnya.
const SAIZ_IKON_BERAT: float = 22.0
const BERAT_REGION: Rect2 = Rect2(72.0, 72.0, 112.0, 112.0)
## Jarak menegak antara kumpulan butang tanpa nilai dan baris stat (HP, tenaga,
## berat), serta antara baris stat. Kekal seperti asal.
const SELA_BUTANG_SISI: int = 4
## Jarak rapat antara butang tanpa nilai (Board/Scrap, Ship Inventory, senjata),
## sama seperti HUD kanan pemain: 46 + (-8) = pitch 38 px, jarak visual ikon 8 px.
const SELA_BUTANG_TANPA_NILAI: int = -8
## Margin bingkai untuk setiap ikon butang: 46 - 2 x 8 = kotak ikon 30 px.
const JIDAR_IKON_BUTANG: float = 8.0
## Bug 002-1: ikon butang inventori kapal dikecilkan sedikit (46 - 2*11 = 24 px).
const JIDAR_IKON_INVENTORI: float = 11.0

## Cheat mode: HP dan tenaga kapal kekal penuh dan kapal tidak rosak.
## Dihidupkan oleh CheatMode (mod HP+EN) melalui set_cheat_penuh().
var _cheat_penuh: bool = false
## HP kapal semasa. 0 = kapal rosak.
var hp: float = 0.0
## Tenaga kapal semasa. 0 = tidak boleh bergerak atau menembak.
var tenaga: float = 0.0
## Nama kapal untuk tajuk panel Ship Inventory; kekal dalam simpanan SP dan
## snapshot MP (server menyimpan nama yang sama).
var nama_kapal: String = NAMA_KAPAL_LALAI
## Kapal sudah rosak: tidak boleh bergerak, menembak atau dinaiki lagi.
var _rosak: bool = false
## Masa kapal sudah berhenti (untuk pemulihan tenaga).
var _masa_rehat: float = 0.0
## Keadaan rosak terakhir yang dilukis pada butang (untuk kemas kini UI).
var _ui_rosak: bool = false
## Kapal berada di dalam bangunan Space Factory (untuk butang Scrap).
var _ui_dalam_kilang: bool = false
var _ui_terbuka: bool = false
## true semasa animasi scrap berjalan.
var _sedang_scrap: bool = false
## Baki masa (saat) sebelum kapal rosak despawn dalam singleplayer.
var _baki_despawn_rosak: float = 0.0
var _baris_hp: Control = null
var _label_hp: Label = null
var _baris_tenaga: Control = null
var _label_tenaga: Label = null
var _baris_berat: Control = null
var _label_berat: Label = null

# Keadaan kawalan sentuh, sama seperti AstroBaseState.
var _touches: Dictionary = {}
## Indeks sentuhan yang bermula di atas UI/HUD: tidak masuk joystick kapal.
var _sentuhan_ui: Dictionary = {}
var _mouse_ui: bool = false
var _touch_pernah: bool = false
var _touch_device: bool = false
var _joystick_id: int = -1
var _joystick_pusat: Vector2 = Vector2.ZERO
var _joystick_arah: Vector2 = Vector2.ZERO
## Sandaran lepas jari fizikal, sama seperti AstroStateMachine: event lepas
## boleh ditelan GUI/Button HUD sebelum sampai ke kapal.
var _pantau_lepas_fizikal: bool = false
var _tekan_fizikal_dilihat: bool = false
var _sasaran: Vector2 = Vector2.ZERO
var _ada_sasaran: bool = false
var _masa_tembak: float = 0.0
var _musuh: Node2D = null

func _ready() -> void:
	# Kapal cermin pemain jauh tidak masuk kumpulan Spaceship: ia bukan
	# kapal tempatan, jadi butang Board/Scrap dan semakan kapal terdekat
	# tidak boleh terkesan olehnya.
	if not get_meta("dari_server", false):
		add_to_group("Spaceship")
	# Semua kapal (termasuk cermin server) ada HUD kanan (_lapis); kumpulan
	# ini dipakai untuk sorok/tunjuk HUD bila panel inventori dibuka.
	add_to_group("ShipLapis")
	z_index = 5

	# Badan kapal berputar mengikut arah terbang. Sprite dan menara adalah
	# anak badan, jadi semuanya berpusing bersama.
	_badan = Node2D.new()
	_badan.name = "Badan"
	add_child(_badan)

	_sprite = Sprite2D.new()
	_sprite.name = "Sprite2D"
	_sprite.texture = _tekstur_kapal()
	_sprite.scale = Vector2(0.25, 0.25)
	_badan.add_child(_sprite)

	# Simpan nilai asas sebelum upgrade; kapal tanpa upgrade tidak berubah.
	_kelajuan_asas_kecil = kelajuan
	_tenaga_maks_asas_kecil = tenaga_maks
	_hp_maks_asas_kecil = hp_maks
	hp = hp_maks
	tenaga = tenaga_maks
	_bina_menara()
	_bina_ekzos()
	_sedia_badan_fizik()

	_lapis = CanvasLayer.new()
	_lapis.name = "CanvasLayer"
	_lapis.layer = 10
	add_child(_lapis)

	_bina_butang_sisi()
	_bina_panel_inventori()
	_segarkan_butang()
	# Jika panel inventori sudah terbuka (contoh pemain naik kapal semasa panel
	# buka), pastikan HUD kanan kapal ini terus tersembunyi.
	if _ada_panel_inventori_terbuka():
		if _lapis != null:
			_lapis.visible = false

## Nama kapal yang sah: ruang berlebihan dibuang, aksara kawalan dibuang,
## maksimum 16 aksara; kosong jadi "Ship".
static func nama_kapal_sah(nilai: String) -> String:
	var teks := ""
	for c in nilai.strip_edges():
		if c.unicode_at(0) < 32 or c.unicode_at(0) == 127:
			continue
		if c == " " or c == "\t":
			if teks != "" and not teks.ends_with(" "):
				teks += " "
			continue
		teks += c
	teks = teks.strip_edges()
	if teks.length() > NAMA_KAPAL_MAKS:
		teks = teks.substr(0, NAMA_KAPAL_MAKS).strip_edges()
	if teks == "":
		return NAMA_KAPAL_LALAI
	return teks

func nama_kapal_semasa() -> String:
	return nama_kapal_sah(nama_kapal)

func set_nama_kapal(nilai: String) -> void:
	var baharu := nama_kapal_sah(nilai)
	if baharu == nama_kapal:
		return
	nama_kapal = baharu
	if _panel_inventori != null and is_instance_valid(_panel_inventori) \
			and _panel_inventori.visible:
		_panel_inventori.call("segarkan")

## PNG kapal ini. Kapal jenis lain menukar kaedah ini kepada PNG sendiri.
func _tekstur_kapal() -> Texture2D:
	return TEKSTUR

## PNG kapal rosak. Kapal jenis lain menukar kaedah ini kepada PNG sendiri.
func _tekstur_rosak() -> Texture2D:
	return TEKSTUR_ROSAK

## Bina butang senjata di lajur butang sisi. Kapal kecil guna rail gun;
## kapal lombong menggantikannya dengan butang Mining Tool.
func _buat_butang_senjata(kolum: VBoxContainer) -> void:
	_butang_railgun = _buat_butang("ButangRailgun", IKON_RAILGUN)
	_butang_railgun.visible = false
	_butang_railgun.pressed.connect(_togol_railgun)
	kolum.add_child(_butang_railgun)

## Kemas kini rupa butang senjata (hidup/mati) ikut keadaan semasa.
func _segarkan_butang_senjata() -> void:
	if _butang_railgun != null and is_instance_valid(_butang_railgun):
		_butang_railgun.disabled = _ui_terbuka
		_letak_gaya(_butang_railgun, WARNA_RAILGUN, _railgun_aktif)

## Senjata HUD patut kelihatan? (visibiliti sebenar dikawal oleh peralihan kolum)
func _hud_senjata_aktif() -> bool:
	return _dipandu and not _rosak and not _ui_terbuka

func _tetapkan_butang_senjata_visible(nilai: bool) -> void:
	if _butang_railgun != null and is_instance_valid(_butang_railgun):
		_butang_railgun.visible = nilai

## Keadaan senjata berubah sejak segar semula terakhir? Butang disegarkan.
func _senjata_ui_berubah() -> bool:
	return _railgun_aktif != _ui_railgun

## Senjata dimatikan bila kapal rosak.
func _matikan_senjata() -> void:
	_railgun_aktif = false
	for menara in _menara:
		if is_instance_valid(menara):
			menara.set_aktif(false)

## Senjata dilepas bila pemain keluar dari kapal: rail gun kekal OFF.
func _senjata_dilepas() -> void:
	_matikan_senjata()

## Logik senjata setiap bingkai fizik. Kapal kecil menembak;
## kapal lombong melombong (lihat MiningShipActual.gd).
func _kemas_kini_senjata(delta: float) -> void:
	if _railgun_aktif and tenaga > 0.0:
		if _masa_tembak > 0.0:
			_masa_tembak -= delta
		_musuh = _cari_musuh()
		_halakan_menara(delta)
		if is_instance_valid(_musuh) and _masa_tembak <= 0.0:
			if _tembak(_musuh):
				_masa_tembak = sela_tembakan
	else:
		_musuh = null

func _bina_menara() -> void:
	_menara.clear()
	for tanda in [-1.0, 1.0]:
		var menara := MenaraRailgun.new()
		menara.name = "RailgunKiri" if tanda < 0.0 else "RailgunKanan"
		menara.position = Vector2(jarak_menara * tanda, 0.0)
		menara.set_aktif(_railgun_aktif)
		_badan.add_child(menara)
		_menara.append(menara)

# Badan fizik kapal. Kapal itu sendiri ialah CharacterBody2D, jadi ia disekat
# oleh dinding, meteorit dan objek pejal melalui move_and_slide(). Sebelum ini
# badan fizik ialah StaticBody2D berasingan dan kedudukan kapal ditulis terus,
# jadi halangan hanya disemak oleh satu query manual.
#
# Lapisan wall (2) dikekalkan supaya lendir dan peluru berhenti pada kapal,
# bukan menembusi pemain yang bersembunyi di dalamnya.
func _sedia_badan_fizik() -> void:
	collision_layer = 2
	collision_mask = MASK_GERAK
	motion_mode = MOTION_MODE_FLOATING
	var bentuk := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if bentuk == null:
		bentuk = CollisionShape2D.new()
		bentuk.name = "CollisionShape2D"
		add_child(bentuk)
	var bulatan := CircleShape2D.new()
	bulatan.radius = JEJARI_GERAK
	bentuk.shape = bulatan

func _bina_ekzos() -> void:
	_ekzos = ApiEkzos.new()
	_ekzos.name = "ApiEkzos"
	_ekzos.panjang_maks = panjang_ekzos
	_badan.add_child(_ekzos)

# ----------------------------------------------------------
# BUTANG SISI: ikon kapal dan kawalan kapal (menegak)
# ----------------------------------------------------------
# Satu lajur menegak di tepi kanan skrin. Butang atas ialah ikon kapal
# (naik/keluar). Butang di bawahnya muncul hanya semasa memandu.
func _bina_butang_sisi() -> void:
	var kolum := VBoxContainer.new()
	kolum.name = "ButangSisi"
	_kolum_sisi = kolum
	# Set kapal bermula tersembunyi; _segarkan_butang akan pudarkan masuk bila aktif.
	kolum.modulate = Color(1.0, 1.0, 1.0, 0.0)
	kolum.visible = false
	kolum.anchor_left = 1.0
	kolum.anchor_right = 1.0
	# Blok HUD kanan kapal berpusat menegak pada sisi kanan skrin, sama
	# seperti HUD kanan pemain sebelum naik kapal.
	kolum.anchor_top = 0.5
	kolum.anchor_bottom = 0.5
	kolum.offset_left = -58.0
	kolum.offset_right = -12.0
	kolum.offset_top = 0.0
	kolum.offset_bottom = 0.0
	kolum.grow_vertical = Control.GROW_DIRECTION_BOTH
	kolum.add_theme_constant_override("separation", SELA_BUTANG_SISI)
	kolum.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lapis.add_child(kolum)

	# Butang tanpa nilai (Board/Scrap, Ship Inventory, senjata) dalam bekas
	# sendiri yang rapat, macam HUD kanan pemain sebelum naik kapal.
	var butang := VBoxContainer.new()
	butang.name = "ButangTanpaNilai"
	butang.add_theme_constant_override("separation", SELA_BUTANG_TANPA_NILAI)
	butang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kolum.add_child(butang)

	_butang_board = _buat_butang("ButangBoard", _tekstur_board())
	_butang_board.tooltip_text = "Board"
	_butang_board.pressed.connect(_togol_board)
	butang.add_child(_butang_board)

	# Butang Scrap: kedudukan sama seperti butang Board (atas lajur kanan),
	# hanya kelihatan untuk kapal musnah di luar Space Factory.
	_butang_scrap = _buat_butang("ButangScrap", IKON_SCRAP)
	_butang_scrap.tooltip_text = "Scrap"
	_butang_scrap.visible = false
	_butang_scrap.disabled = true
	_butang_scrap.pressed.connect(_on_scrap)
	butang.add_child(_butang_scrap)

	# Inventori kapal: betul-betul DI BAWAH butang Exit semasa memandu.
	_butang_inventori = _buat_butang("ButangInventori", IKON_INVENTORI)
	_butang_inventori.tooltip_text = "Ship Inventory"
	_butang_inventori.visible = false
	_butang_inventori.pressed.connect(_togol_panel_inventori)
	butang.add_child(_butang_inventori)

	_buat_butang_senjata(butang)

	# Status kapal: ikon HP + nombor di bawah ikon toggle senjata, kemudian
	# ikon tenaga + nombor di bawah HP. Susunan menegak, jarak kecil.
	var baris_hp := _buat_baris_status("BarisHP",
		IkonWarna.ikon(IKON_HP, IkonWarna.BIRU, "hp_biru"))
	_baris_hp = baris_hp
	_baris_hp.visible = false
	_label_hp = _baris_hp.get_node_or_null("Nilai")
	kolum.add_child(_baris_hp)

	var baris_tenaga := _buat_baris_status("BarisTenaga",
		IkonWarna.ikon(IKON_TENAGA, IkonWarna.BIRU, "tenaga_biru"))
	_baris_tenaga = baris_tenaga
	_baris_tenaga.visible = false
	_label_tenaga = _baris_tenaga.get_node_or_null("Nilai")
	kolum.add_child(_baris_tenaga)

	var baris_berat := _buat_baris_status("BarisBerat", _tekstur_berat(), SAIZ_IKON_BERAT)
	_baris_berat = baris_berat
	_baris_berat.visible = false
	_label_berat = _baris_berat.get_node_or_null("Nilai")
	kolum.add_child(_baris_berat)
	_kemas_kini_status()
	_letak_kolum_sisi_tengah()

## Pusatkan seluruh blok HUD kanan kapal secara menegak pada sisi kanan skrin.
## Sama seperti HUD kanan pemain (IkonInteraksi): pusat dikira daripada saiz
## viewport sebenar dan blok tidak masuk inset safe area atas atau bawah.
func _letak_kolum_sisi_tengah() -> void:
	if _kolum_sisi == null or not is_instance_valid(_kolum_sisi):
		return
	var skrin: Vector2 = Vector2(480.0, 270.0)
	if is_inside_tree():
		skrin = get_viewport().get_visible_rect().size
	var tinggi: float = _kolum_sisi.get_combined_minimum_size().y
	if tinggi <= 0.0:
		tinggi = _kolum_sisi.size.y
	if tinggi <= 0.0:
		return
	var inset_atas: float = SafeArea.inset_atas()
	var inset_bawah: float = SafeArea.inset_bawah()
	if absf(skrin.y - _tengah_skrin_y) <= 0.01 \
			and absf(inset_atas - _tengah_inset_atas) <= 0.01 \
			and absf(inset_bawah - _tengah_inset_bawah) <= 0.01 \
			and absf(tinggi - _tengah_tinggi_kolum) <= 0.01:
		return
	_tengah_skrin_y = skrin.y
	_tengah_inset_atas = inset_atas
	_tengah_inset_bawah = inset_bawah
	_tengah_tinggi_kolum = tinggi
	var atas_selamat: float = clampf(inset_atas, 0.0, skrin.y)
	var bawah_selamat: float = maxf(atas_selamat, skrin.y - maxf(0.0, inset_bawah))
	var atas: float = skrin.y * 0.5 - tinggi * 0.5
	var atas_maks: float = bawah_selamat - tinggi
	if atas_maks < atas_selamat:
		atas = atas_selamat
	else:
		atas = clampf(atas, atas_selamat, atas_maks)
	var anchor_y: float = skrin.y * 0.5
	_kolum_sisi.offset_top = atas - anchor_y
	_kolum_sisi.offset_bottom = atas - anchor_y + tinggi

## Potong padding lutsinar weight_icon.png tanpa ubah fail asal (popup kekal).
func _tekstur_berat() -> Texture2D:
	var atlas := AtlasTexture.new()
	atlas.atlas = IKON_BERAT
	atlas.region = BERAT_REGION
	atlas.filter_clip = true
	return atlas

## Satu baris status: ikon (30 px lalai) + nombor di sebelahnya.
func _buat_baris_status(nama: String, ikon: Texture2D, saiz_ikon: float = SAIZ_IKON_STATUS) -> VBoxContainer:
	var baris := VBoxContainer.new()
	baris.name = nama
	# Jarak kecil antara ikon dan nombor.
	baris.add_theme_constant_override("separation", 1)
	baris.alignment = BoxContainer.ALIGNMENT_CENTER
	baris.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gambar := TextureRect.new()
	gambar.name = "Ikon"
	gambar.texture = ikon
	gambar.custom_minimum_size = Vector2(saiz_ikon, saiz_ikon)
	gambar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gambar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gambar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	gambar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris.add_child(gambar)
	var nilai := Label.new()
	nilai.name = "Nilai"
	nilai.text = ""
	# Fon kecil supaya "100/100" muat dalam lebar ikon 28 px.
	nilai.add_theme_font_size_override("font_size", 7)
	# Nombor kekal putih dengan garis luar gelap supaya jelas di atas ikon biru.
	nilai.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0, 1.0))
	nilai.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.1, 1.0))
	nilai.add_theme_constant_override("outline_size", 3)
	nilai.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nilai.size_flags_horizontal = Control.SIZE_FILL
	nilai.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris.add_child(nilai)
	return baris

## Nombor HP dan tenaga sentiasa nampak semasa memandu, contoh 50/50 dan
## 100/100. Warna jadi merah bila rendah atau habis.
func _kemas_kini_status() -> void:
	_letak_kolum_sisi_tengah()
	if _label_hp != null and is_instance_valid(_label_hp):
		var teks_hp: String = "%d/%d" % [int(round(hp)), int(round(hp_maks))]
		if _label_hp.text != teks_hp:
			_label_hp.text = teks_hp
		_label_hp.modulate = Color(1.0, 0.42, 0.38) if hp <= hp_maks * 0.3 else Color.WHITE
	if _label_tenaga != null and is_instance_valid(_label_tenaga):
		var teks_t: String = "%d/%d" % [int(round(tenaga)), int(round(tenaga_maks))]
		if _label_tenaga.text != teks_t:
			_label_tenaga.text = teks_t
		_label_tenaga.modulate = Color(1.0, 0.78, 0.35) if tenaga <= tenaga_maks * 0.3 else Color.WHITE
	if _label_berat != null and is_instance_valid(_label_berat):
		var berat_v: float = berat_kapal_berkesan()
		var had_v: float = StatusPemainRef.HAD_BERAT_KAPAL
		var teks_b: String = "%d/%d" % [int(round(berat_v)), int(round(had_v))]
		if _label_berat.text != teks_b:
			_label_berat.text = teks_b
		var kuning: bool = StatusPemainRef.berat_amaran(berat_v, had_v)
		_label_berat.modulate = StatusPemainRef.WARNA_BERAT_AMARAN if kuning else Color.WHITE

func _buat_butang(nama: String, ikon: Texture2D) -> Button:
	var butang := Button.new()
	butang.name = nama
	butang.icon = ikon
	butang.expand_icon = true
	butang.flat = true
	butang.focus_mode = Control.FOCUS_NONE
	butang.custom_minimum_size = Vector2(46.0, 46.0)
	return butang

# Gaya butang: menyala = sempadan terang + cahaya, mati = kelabu malap.
func _gaya_butang(warna: Color, menyala: bool, jidar: float = JIDAR_IKON_BUTANG) -> StyleBoxFlat:
	var gaya := StyleBoxFlat.new()
	gaya.set_border_width_all(2)
	gaya.set_corner_radius_all(10)
	gaya.set_content_margin_all(jidar)
	if menyala:
		gaya.bg_color = Color(0.06, 0.16, 0.24, 0.85)
		gaya.border_color = warna
		gaya.shadow_color = Color(warna.r, warna.g, warna.b, 0.45)
		gaya.shadow_size = 7
	else:
		gaya.bg_color = Color(0.05, 0.06, 0.08, 0.7)
		gaya.border_color = Color(0.32, 0.36, 0.40, 0.85)
	return gaya

func _letak_gaya(butang: Button, warna: Color, menyala: bool, jidar: float = JIDAR_IKON_BUTANG) -> void:
	butang.add_theme_stylebox_override("normal", _gaya_butang(warna, menyala, jidar))
	butang.add_theme_stylebox_override("hover", _gaya_butang(warna, menyala, jidar))
	butang.add_theme_stylebox_override("pressed", _gaya_butang(warna.darkened(0.2), menyala, jidar))
	butang.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	butang.modulate = Color.WHITE if menyala else Color(1.0, 1.0, 1.0, 0.62)

## Ada HUD kanan pemain bersatu dalam scene? Bila ada, slot atas/kedua HUD
## itu yang memaparkan Board/Scrap/Ship Inventory semasa pemain berjalan.
## Set kapal yang banyak hanya aktif semasa memandu.
func _ada_hud_pemain() -> bool:
	if not is_inside_tree():
		return false
	return get_tree().get_first_node_in_group("IkonInteraksi") != null

# Kemas kini rupa butang ikut keadaan semasa.
func _segarkan_butang() -> void:
	_ui_dekat = _dekat_pemain()
	_ui_terdekat = _ui_dekat and _kapal_terdekat()
	_ui_dekat_scrap = _dekat_scrap_pemain()
	_ui_dipandu = _dipandu
	_ui_railgun = _railgun_aktif
	_ui_rosak = _rosak
	_ui_dalam_lain = _pemain_dalam_kapal_lain()
	_ui_dalam_kilang = _dalam_kilang()
	_ui_terbuka = KetukanDunia.ada_ui_terbuka(self)

	# Tentukan butang mana yang patut kelihatan (logik asal, tanpa ubah syarat).
	var tunjuk_board: bool = false
	if _butang_board != null and is_instance_valid(_butang_board) and not _rosak:
		# Hanya kapal TERDEKAT tunjuk butang Board, supaya dua kapal
		# berdekatan tidak bertindih butang. Bila pemain sudah dalam kapal
		# lain, butang Board kapal ini disembunyi.
		tunjuk_board = not _ui_terbuka and (_dipandu or (_ui_terdekat \
			and not _pemain_dalam_kapal_lain()))
	var boleh_scrap: bool = _rosak and not _sedang_scrap and _ui_dekat_scrap \
		and _ui_terdekat and not _pemain_dalam_kapal_lain() and not _ui_dalam_kilang
	# Part 14: kapal rosak juga ada butang inventori di bawah butang Scrap,
	# supaya pemain boleh ambil barang sebelum kapal/ beg despawn.
	var boleh_rosak_inv: bool = _rosak and _ui_dekat_scrap and _ui_terdekat \
		and not _pemain_dalam_kapal_lain() and not _sedang_scrap
	# Kapal sihat berdekatan: butang Ship Inventory muncul di bawah Board
	# dengan jarak dan syarat yang sama seperti butang Board.
	var boleh_dekat_inv: bool = not _rosak and not _dipandu and _ui_terdekat \
		and not _pemain_dalam_kapal_lain()
	var boleh_inv: bool = (_dipandu and not _rosak) or boleh_dekat_inv or boleh_rosak_inv
	var tunjuk_scrap: bool = boleh_scrap and not _ui_terbuka \
		and _butang_scrap != null and is_instance_valid(_butang_scrap)
	var tunjuk_inv: bool = boleh_inv and not _ui_terbuka \
		and _butang_inventori != null and is_instance_valid(_butang_inventori)
	var tunjuk_senjata: bool = _hud_senjata_aktif()
	# Baris HP dan tenaga hanya nampak semasa memandu.
	var tunjuk_status: bool = _dipandu
	var guna_hud_pemain: bool = _ada_hud_pemain()
	if guna_hud_pemain:
		# Satu set HUD kanan: dekat kapal tanpa memandu guna HUD pemain
		# bersatu. Fade/set kapal banyak hanya bila pemain naik kapal.
		tunjuk_board = _dipandu and not _rosak and not _ui_terbuka
		tunjuk_scrap = false
		tunjuk_inv = _dipandu and not _rosak and not _ui_terbuka
		tunjuk_senjata = _hud_senjata_aktif()
		tunjuk_status = _dipandu
	var ada_hud: bool = tunjuk_board or tunjuk_scrap or tunjuk_inv \
		or tunjuk_senjata or tunjuk_status

	# Peralihan set HUD kapal: pudar alpha 0.2 saat, tiada pop serta-merta.
	if ada_hud != _hud_kapal_aktif:
		_hud_kapal_aktif = ada_hud
		if _tween_hud_kapal != null and _tween_hud_kapal.is_valid():
			_tween_hud_kapal.kill()
		_tween_hud_kapal = null
		if ada_hud:
			_hud_kapal_menunggu_hide = false
			if _kolum_sisi != null and is_instance_valid(_kolum_sisi):
				if not _kolum_sisi.visible or _kolum_sisi.modulate.a <= 0.001:
					_kolum_sisi.visible = true
					_kolum_sisi.modulate.a = 0.0
				if _kolum_sisi.modulate.a < 0.999:
					_tween_hud_kapal = create_tween()
					_tween_hud_kapal.tween_property(_kolum_sisi, "modulate:a", 1.0,
						TEMPOH_TUKAR_HUD)
		elif _kolum_sisi == null or not is_instance_valid(_kolum_sisi) \
				or not _kolum_sisi.visible or _kolum_sisi.modulate.a <= 0.001:
			_hud_kapal_menunggu_hide = false
			if not boleh_inv:
				_tutup_panel_inventori()
			_tetapkan_visibiliti_kapal(false, false, false, false, false)
			if _kolum_sisi != null and is_instance_valid(_kolum_sisi):
				_kolum_sisi.modulate.a = 0.0
				_kolum_sisi.visible = false
			_kemas_kini_status()
			# Dengan HUD pemain bersatu, teruskan kemas kini ikon/butang
			# (Board biru, Ship Inventory) walaupun kolum kapal tersembunyi.
			if not guna_hud_pemain:
				return
		else:
			# UI modal terbuka: sembunyi serta-merta supaya butang tidak boleh
			# ditekan di belakang UI (dan ujian UI sekat kekal lulus).
			if _ui_terbuka:
				_hud_kapal_menunggu_hide = false
				if not boleh_inv:
					_tutup_panel_inventori()
				_tetapkan_visibiliti_kapal(false, false, false, false, false)
				if _kolum_sisi != null and is_instance_valid(_kolum_sisi):
					_kolum_sisi.modulate.a = 0.0
					_kolum_sisi.visible = false
				if _butang_board != null and is_instance_valid(_butang_board):
					_butang_board.disabled = true
				if _butang_inventori != null and is_instance_valid(_butang_inventori):
					_butang_inventori.disabled = true
				_kemas_kini_status()
				if not guna_hud_pemain:
					return
			else:
				# Pudar keluar set lama dahulu; butang dikekalkan sehingga alpha 0.
				_hud_kapal_menunggu_hide = true
				if not boleh_inv:
					_tutup_panel_inventori()
				_tween_hud_kapal = create_tween()
				_tween_hud_kapal.tween_property(_kolum_sisi, "modulate:a", 0.0,
					TEMPOH_TUKAR_HUD)
				_tween_hud_kapal.tween_callback(_selesaikan_pudar_hud_kapal)
				return
	elif not ada_hud and _hud_kapal_menunggu_hide:
		# Masih dalam pudar keluar: jangan sembunyi butang awal.
		_kemas_kini_status()
		return

	if _butang_board != null and is_instance_valid(_butang_board):
		if _rosak:
			# Kapal rosak: tiada butang repair pada kapal. Kapal hanya boleh
			# dibaiki di Space Factory melalui tab Repair.
			_butang_board.disabled = true
		else:
			# Bentuk ikut PNG kapal ini; warna ikut fungsi butang: biru glow
			# untuk Board dan oren glow untuk Exit.
			_butang_board.icon = _ikon_warna(IkonWarna.OREN, "kapal_oren") if _dipandu \
				else _ikon_warna(IkonWarna.BIRU, "kapal_biru")
			_butang_board.tooltip_text = "Exit" if _dipandu else "Board"
			_letak_gaya(_butang_board, WARNA_UNBOARD if _dipandu else WARNA_BOARD, true,
				JIDAR_IKON_BUTANG)
			_butang_board.disabled = _ui_terbuka
	if _butang_scrap != null and is_instance_valid(_butang_scrap):
		_butang_scrap.disabled = (not boleh_scrap) or _ui_terbuka
		if boleh_scrap:
			_butang_scrap.icon = IKON_SCRAP
			_butang_scrap.tooltip_text = "Scrap"
			_letak_gaya(_butang_scrap, WARNA_SCRAP, true, JIDAR_IKON_BUTANG)
	if _butang_inventori != null and is_instance_valid(_butang_inventori):
		_butang_inventori.disabled = _ui_terbuka
		_butang_inventori.tooltip_text = "Ship Inventory"
		_letak_gaya(_butang_inventori, WARNA_INVENTORI, true, JIDAR_IKON_INVENTORI)
		# Kapal rosak: panel inventori ditutup supaya tidak tergantung terbuka.
		if not boleh_inv:
			_tutup_panel_inventori()
	_segarkan_butang_senjata()
	# Baris HP dan tenaga hanya nampak semasa memandu.
	_tetapkan_visibiliti_kapal(tunjuk_board, tunjuk_scrap, tunjuk_inv,
		tunjuk_senjata, tunjuk_status)
	_kemas_kini_status()

func _tetapkan_visibiliti_kapal(board: bool, scrap: bool, inv: bool,
		senjata: bool, status: bool) -> void:
	if _butang_board != null and is_instance_valid(_butang_board):
		_butang_board.visible = board
	if _butang_scrap != null and is_instance_valid(_butang_scrap):
		_butang_scrap.visible = scrap
	if _butang_inventori != null and is_instance_valid(_butang_inventori):
		_butang_inventori.visible = inv
	_tetapkan_butang_senjata_visible(senjata)
	if _baris_hp != null and is_instance_valid(_baris_hp):
		_baris_hp.visible = status
	if _baris_tenaga != null and is_instance_valid(_baris_tenaga):
		_baris_tenaga.visible = status
	if _baris_berat != null and is_instance_valid(_baris_berat):
		_baris_berat.visible = status

func _selesaikan_pudar_hud_kapal() -> void:
	_tween_hud_kapal = null
	if _hud_kapal_aktif:
		return
	_hud_kapal_menunggu_hide = false
	_tetapkan_visibiliti_kapal(false, false, false, false, false)
	if _kolum_sisi != null and is_instance_valid(_kolum_sisi):
		_kolum_sisi.modulate.a = 0.0
		_kolum_sisi.visible = false

# ----------------------------------------------------------
# INVENTORI KAPAL: IKON DI BAWAH EXIT + PANEL GAYA STORAGE
# ----------------------------------------------------------
# Panel ini hanya MENYIMPAN barang. Ia tidak memberi bahan kepada sistem bina,
# craft atau smelter, jadi perabot tetap tidak boleh ambil barang dari kapal.
func _bina_panel_inventori() -> void:
	var lapis := CanvasLayer.new()
	lapis.name = "LapisInventori"
	# Guna lapisan panel UI yang sama untuk semua panel.
	LapisanPanelUI.guna_lapis(lapis)
	add_child(lapis)

	_latar_inventori = ColorRect.new()
	_latar_inventori.name = "LatarInventori"
	_latar_inventori.color = Color(0.0, 0.0, 0.0, 0.55)
	_latar_inventori.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_latar_inventori.mouse_filter = Control.MOUSE_FILTER_STOP
	_latar_inventori.visible = false
	lapis.add_child(_latar_inventori)

	# Panel gaya Storage: grid isi kapal di atas, grid beg pemain di bawah,
	# pager, ruang keterangan dan butang Close.
	var panel = PanelInventoriKapal.new()
	panel.name = "PanelInventori"
	panel.add_to_group("UI_Dunia")
	panel.visible = false
	lapis.add_child(panel)
	panel.sediakan(self)
	panel.ditutup.connect(_tutup_panel_inventori)
	_panel_inventori = panel

## Buka panel inventori kapal dari luar (contoh butang Ship Inventory dalam
## paparan Player Inventory). Hanya buka; tidak menutup jika sudah terbuka.
func buka_panel_inventori() -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	if _panel_inventori == null or not is_instance_valid(_panel_inventori):
		return
	if _panel_inventori.visible:
		return
	_togol_panel_inventori()

func _togol_panel_inventori() -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	if _panel_inventori == null:
		return
	# Bug 002-7: jangan buka panel kapal di belakang UI lain.
	if not _panel_inventori.visible and KetukanDunia.ada_ui_terbuka(self, true):
		return
	var buka: bool = not _panel_inventori.visible
	_panel_inventori.visible = buka
	if _latar_inventori != null:
		_latar_inventori.visible = buka
	_sembunyi_hud_kanan(buka)
	if buka:
		_panel_inventori.move_to_front()
		if _panel_inventori.has_method("angkat_lapisan_seret"):
			_panel_inventori.call("angkat_lapisan_seret")
	Sfx.mainkan("menu_fabrikasi" if buka else "menu_tutup", -7.0)

func _tutup_panel_inventori() -> void:
	if _panel_inventori != null:
		_panel_inventori.visible = false
	if _latar_inventori != null:
		_latar_inventori.visible = false
	_sembunyi_hud_kanan(false)

func _ada_panel_inventori_terbuka() -> bool:
	var root = get_tree().current_scene
	if root != null:
		var inv = root.find_child("Inventory", true, false)
		if inv != null and inv is CanvasItem and inv.visible:
			return true
	for nod in get_tree().get_nodes_in_group("UI_Dunia"):
		if is_instance_valid(nod) and nod is CanvasItem and nod.visible:
			# Panel inventori kapal/beg guna nama "PanelInventori".
			if str(nod.name) == "PanelInventori":
				return true
	return false

func _sembunyi_hud_kanan(sembunyi: bool) -> void:
	if not sembunyi and _ada_panel_inventori_terbuka():
		return
	if sembunyi:
		# Inventori dibuka: tutup menu bina yang sedang terbuka (state ikut tutup).
		for g in get_tree().get_nodes_in_group("BuildGrid"):
			if is_instance_valid(g) and g.has_method("tutup_mod"):
				g.tutup_mod()
		# Tutup menu pilihan dron dengan cara yang betul (bukan sorok visible).
		for d in get_tree().get_nodes_in_group("DroneDeployer"):
			if is_instance_valid(d) and d.has_method("tutup_menu"):
				d.tutup_menu()
	var root = get_tree().current_scene
	if root == null:
		return
	var canvas = root.get_node_or_null("CanvasLayer")
	if canvas != null:
		for nod in canvas.get_children():
			if nod is CanvasItem and nod.name != "Inventory":
				if nod.has_meta("hud_urus_visible"):
					continue
				nod.visible = not sembunyi
	for hud in get_tree().get_nodes_in_group("HudKanan"):
		if is_instance_valid(hud):
			hud.visible = not sembunyi
	# HUD kanan kapal (_lapis) termasuk kapal ini sendiri dan kapal lain.
	for kapal in get_tree().get_nodes_in_group("ShipLapis"):
		if is_instance_valid(kapal):
			var lapis_kapal = kapal.get("_lapis")
			if lapis_kapal != null:
				lapis_kapal.visible = not sembunyi

# ----------------------------------------------------------
# STORAN KAPAL: HANYA SIMPAN BARANG
# ----------------------------------------------------------
# Kapal menyimpan barang sahaja. Tiada fungsi "ambil bahan" di sini, jadi
# sistem bina, craft, smelter dan perabot tidak boleh guna isi kapal.
## Bilangan satu jenis barang dalam inventori kapal ini.
func bilangan_simpanan(id_barang: String) -> int:
	var jumlah := 0
	for entri in simpanan:
		if str(entri.get("id", "")) == id_barang:
			jumlah += int(entri.get("kuantiti", 0))
	return jumlah

## Boleh simpan barang ini? Jenis baharu hanya diterima bila ada ruang.
## Item non-stack (equipment/Aurora/dron/weapon) perlukan satu slot setiap unit.
func boleh_simpan(id_barang: String) -> bool:
	if SusunRef.boleh_stack(id_barang):
		if _cari_entri_simpanan(id_barang) != null:
			return true
	return simpanan.size() < KAPASITI_JENIS_SIMPANAN

## Masukkan `banyak` keping ke inventori kapal. Pulangkan bilangan yang masuk
## (0 bila kapal penuh), jadi pemanggil tahu bila barang patut jatuh ke lantai.
func tambah_simpanan(data: Dictionary, banyak: int = 1) -> int:
	if banyak <= 0:
		return 0
	var id: String = str(data.get("id", ""))
	if id.is_empty():
		return 0
	var SPR = load("res://scene/astro/StatusPemain.gd")
	if not SusunRef.boleh_stack(id):
		var masuk := 0
		for i in banyak:
			if simpanan.size() >= KAPASITI_JENIS_SIMPANAN:
				break
			var entri_baru := {
				"id": id,
				"nama": str(data.get("nama", "Item")),
				"ikon": data.get("ikon"),
				"ikon_path": _laluan_ikon(data.get("ikon")),
				"scene_path": str(data.get("scene_path", "")),
				"kuantiti": 1,
			}
			DurabilityRef.salin_dura(data, entri_baru)
			if DurabilityRef.ada(id) and DurabilityRef.uid(entri_baru) == "":
				DurabilityRef.pastikan_uid(entri_baru)
			simpanan.append(entri_baru)
			masuk += 1
		if masuk > 0:
			DurabilityRef.pastikan_uid_senarai(simpanan)
			simpanan_dikemaskini.emit()
		return masuk
	var entri = _cari_entri_simpanan(id)
	if entri == null:
		if simpanan.size() >= KAPASITI_JENIS_SIMPANAN:
			return 0
		entri = {
			"id": id,
			"nama": str(data.get("nama", "Item")),
			"ikon": data.get("ikon"),
			"ikon_path": _laluan_ikon(data.get("ikon")),
			"scene_path": str(data.get("scene_path", "")),
			"kuantiti": 0,
		}
		DurabilityRef.salin_dura(data, entri)
		if DurabilityRef.ada(id) and DurabilityRef.uid(entri) == "":
			DurabilityRef.pastikan_uid(entri)
		simpanan.append(entri)
	entri.set("kuantiti", int(entri.get("kuantiti", 0)) + banyak)
	SPR.tambah_tamat(entri, banyak, data.get("masa_tamat", []), -1.0, true)
	simpanan_dikemaskini.emit()
	return banyak

## Ambil sehingga `banyak` keping dari inventori kapal. Pulangkan bilangan yang
## benar-benar diambil.
func tolak_simpanan(id_barang: String, banyak: int) -> int:
	if banyak <= 0:
		return 0
	var SPR = load("res://scene/astro/StatusPemain.gd")
	var diambil := 0
	var baki := banyak
	for i in range(simpanan.size() - 1, -1, -1):
		if baki <= 0:
			break
		var entri: Dictionary = simpanan[i]
		if str(entri.get("id", "")) != id_barang:
			continue
		var ada: int = int(entri.get("kuantiti", 0))
		var ambil: int = mini(ada, baki)
		if ambil <= 0:
			continue
		entri.set("kuantiti", ada - ambil)
		SPR.potong_tamat(entri, ambil)
		baki -= ambil
		diambil += ambil
		if int(entri.get("kuantiti", 0)) <= 0:
			simpanan.remove_at(i)
	if diambil > 0:
		simpanan_dikemaskini.emit()
	return diambil

func _cari_entri_simpanan(id_barang: String):
	for entri in simpanan:
		if str(entri.get("id", "")) == id_barang:
			return entri
	return null

func _laluan_ikon(ikon) -> String:
	if ikon is Texture2D and not ikon.resource_path.is_empty():
		return ikon.resource_path
	return ""

## Ikon dipulihkan dari laluan tekstur; kalau tiada, baca semula dari scene item.
func _muat_ikon_simpanan(ikon_path: String, scene_path: String) -> Texture2D:
	if not ikon_path.is_empty() and ResourceLoader.exists(ikon_path):
		return load(ikon_path) as Texture2D
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return null
	var scene := load(scene_path) as PackedScene
	if scene == null:
		return null
	var item := scene.instantiate()
	if item == null:
		return null
	var ikon = null
	if "ikon_barang" in item:
		ikon = item.get("ikon_barang")
	item.free()
	return ikon as Texture2D

## Isi inventori kapal ikut masuk fail simpanan melalui SaveComponent.
func get_data_simpanan_tambahan() -> Dictionary:
	var data: Dictionary = {"nama_kapal": nama_kapal_semasa()}
	if not simpanan.is_empty():
		var senarai: Array = []
		for entri in simpanan:
			var e_simpan := {
				"id": str(entri.get("id", "")),
				"nama": EquipAuroraRef.nama_kanonik(str(entri.get("id", "")), str(entri.get("nama", ""))),
				"ikon_path": str(entri.get("ikon_path", "")),
				"scene_path": str(entri.get("scene_path", "")),
				"kuantiti": int(entri.get("kuantiti", 0)),
			}
			DurabilityRef.siapkan(e_simpan, entri)
			if DurabilityRef.ada(str(entri.get("id", ""))):
				if DurabilityRef.uid(entri) == "":
					DurabilityRef.pastikan_uid(entri)
				if DurabilityRef.uid(e_simpan) == "":
					DurabilityRef.pastikan_uid(e_simpan)
			if entri.has("masa_tamat"):
				e_simpan["masa_tamat"] = entri.get("masa_tamat")
			if entri.has("timer_pause_mula"):
				e_simpan["timer_pause_mula"] = entri.get("timer_pause_mula")
			senarai.append(e_simpan)
		data["simpanan_kapal"] = senarai
	if jenis_kapal() == "kapal_kecil":
		for id_up in UpgradeKapalKecil.ID:
			data["level_upgrade_" + id_up] = level_upgrade(id_up)
	return data

func pakai_data_simpanan_tambahan(data: Dictionary) -> void:
	if data.has("nama_kapal"):
		set_nama_kapal(str(data.get("nama_kapal", NAMA_KAPAL_LALAI)))
	simpanan.clear()
	for entri in data.get("simpanan_kapal", []):
		if typeof(entri) != TYPE_DICTIONARY:
			continue
		if ItemDibuangRef.dibuang(str(entri.get("id", ""))):
			continue
		var banyak: int = int(entri.get("kuantiti", 0))
		if banyak <= 0:
			continue
		var ikon_path := str(entri.get("ikon_path", ""))
		var scene_path := str(entri.get("scene_path", ""))
		var e_baru := {
			"id": str(entri.get("id", "")),
			"nama": EquipAuroraRef.nama_kanonik(str(entri.get("id", "")), str(entri.get("nama", ""))),
			"ikon": _muat_ikon_simpanan(ikon_path, scene_path),
			"ikon_path": ikon_path,
			"scene_path": scene_path,
			"kuantiti": banyak,
		}
		DurabilityRef.siapkan(e_baru, entri)
		if DurabilityRef.ada(str(entri.get("id", ""))) and DurabilityRef.uid(e_baru) == "":
			DurabilityRef.pastikan_uid(e_baru)
		if DurabilityRef.ada(str(entri.get("id", ""))) and DurabilityRef.uid(e_baru) == "":
			DurabilityRef.pastikan_uid(e_baru)
		if StatusPemainRef.adalah_makanan_bertimer(str(entri.get("id", ""))):
			StatusPemainRef.muat_tamat_berhenti(e_baru, entri)
		simpanan.append(e_baru)
	DurabilityRef.pecah_senarai(simpanan)
	DurabilityRef.pastikan_uid_senarai(simpanan)
	simpanan_dikemaskini.emit()
	if _panel_inventori != null and is_instance_valid(_panel_inventori) \
			and _panel_inventori.visible:
		_panel_inventori.call("segarkan")
	if jenis_kapal() == "kapal_kecil":
		for id_up in UpgradeKapalKecil.ID:
			_upgrade_kecil[id_up] = UpgradeKapalKecil.hadkan_level(id_up,
				int(data.get("level_upgrade_" + id_up, 0)))
		_terapkan_stat_upgrade_kecil()
		if data.has("hp"):
			hp = clampf(float(data.get("hp", hp)), 0.0, hp_maks)
		if data.has("tenaga"):
			tenaga = clampf(float(data.get("tenaga", tenaga)), 0.0, tenaga_maks)
		_kemas_kini_status()
		_segarkan_butang()

# ----------------------------------------------------------
# UPGRADE SMALL SPACESHIP: LEVEL DAN KESAN STAT SEBENAR
# ----------------------------------------------------------
## Level upgrade semasa (0 = asas, 1..5). Mining Ship menukar kaedah ini.
## Pemilik kapal (email dalam MP; kosong dalam SP). Dipakai Space Factory
## untuk memilih kapal kecil milik pemain yang membuka panel.
func pemilik_kapal() -> String:
	return _pemilik_kapal

func level_upgrade(id: String) -> int:
	if not UpgradeKapalKecil.ID.has(id):
		return 0
	return UpgradeKapalKecil.hadkan_level(id, int(_upgrade_kecil.get(id, 0)))

func sudah_upgrade(id: String) -> bool:
	return level_upgrade(id) > 0

## Naikkan satu level upgrade Small Spaceship. Pulangkan level baharu.
## Kesannya terus dikenakan pada stat sebenar kapal (tenaga_maks, kelajuan,
## hp_maks dan damage peluru rail gun). Dipanggil panel selepas bahan ditolak
## (SP) atau selepas server sahkan dan hantar snapshot (MP).
func naik_level_upgrade(id: String) -> int:
	if not UpgradeKapalKecil.ID.has(id):
		return 0
	var arus: int = level_upgrade(id)
	if arus >= UpgradeKapalKecil.level_maks(id):
		return arus
	var baharu: int = arus + 1
	_upgrade_kecil[id] = baharu
	_terapkan_stat_upgrade_kecil()
	if id == "hp":
		hp = hp_maks
	elif id == "tenaga":
		tenaga = tenaga_maks
	_kemas_kini_status()
	_segarkan_butang()
	return baharu

## Kira semua stat terbitan daripada level upgrade Small Spaceship. Perbezaan
## dari nilai asas ditambah pada nilai asal eksport supaya kapal tanpa upgrade
## (level 0) kekal sama seperti tetapan asal.
func _terapkan_stat_upgrade_kecil() -> void:
	var l_t: int = UpgradeKapalKecil.hadkan_level("tenaga", int(_upgrade_kecil.get("tenaga", 0)))
	var l_k: int = UpgradeKapalKecil.hadkan_level("kelajuan", int(_upgrade_kecil.get("kelajuan", 0)))
	var l_d: int = UpgradeKapalKecil.hadkan_level("kerosakan", int(_upgrade_kecil.get("kerosakan", 0)))
	var l_h: int = UpgradeKapalKecil.hadkan_level("hp", int(_upgrade_kecil.get("hp", 0)))
	_upgrade_kecil["tenaga"] = l_t
	_upgrade_kecil["kelajuan"] = l_k
	_upgrade_kecil["kerosakan"] = l_d
	_upgrade_kecil["hp"] = l_h
	tenaga_maks = _tenaga_maks_asas_kecil + (UpgradeKapalKecil.tenaga_maks(l_t) - UpgradeKapalKecil.TENAGA_MAKS_ASAS)
	kelajuan = _kelajuan_asas_kecil + (UpgradeKapalKecil.kelajuan(l_k) - UpgradeKapalKecil.KELAJUAN_ASAS)
	hp_maks = _hp_maks_asas_kecil + (UpgradeKapalKecil.hp_maks(l_h) - UpgradeKapalKecil.HP_MAKS_ASAS)
	tenaga = clampf(tenaga, 0.0, tenaga_maks)
	hp = clampf(hp, 0.0, hp_maks)

## Damage setiap peluru rail gun kapal kecil (1 asas + 1 setiap level upgrade).
func kerosakan_peluru() -> float:
	return UpgradeKapalKecil.kerosakan(level_upgrade("kerosakan"))

# ----------------------------------------------------------
# SENTUH BADAN KAPAL = NAIK
# ----------------------------------------------------------
# Selain butang board, pemain boleh menekan badan kapal itu sendiri untuk
# naik. Kawasan sentuh guna bentuk perlanggaran yang sudah ada pada kapal
# (CollisionShape2D bulatan, JEJARI_GERAK), jadi tiada kawasan baharu yang
# bertindih dengan kawalan lain.
#
# Guna _input (bukan _unhandled_input) kerana AstroStateMachine menandakan
# klik sebagai handled dalam _unhandled_input. _input berjalan lebih awal, dan
# set_input_as_handled() di sini menghentikan arahan gerak klik (click to move)
# dan tembakan, jadi tekan pada kapal sentiasa jadi naik, bukan "jalan ke
# tempat yang ditekan". Butang UI diutamakan: klik pada butang/panel tidak
# sampai ke sini.
func _tekan_butang_tepi_kapal(event: InputEvent) -> bool:
	# Heretan jari (drag) tidak boleh disekat oleh butang sisi: ia adalah
	# arahan gerak kapal, bukan ketukan butang. Sekat hanya ketukan tekan.
	if event is InputEventScreenDrag:
		return false
	var pos := Vector2.INF
	if event is InputEventMouseButton:
		pos = event.position
	elif event is InputEventScreenTouch:
		pos = event.position
	if pos == Vector2.INF:
		return false
	return _titik_atas_ui(pos)

func _bila_node_ui_berubah(_nod: Node) -> void:
	_calon_ui_siap = false


## Senarai calon Control dikongsi untuk instance kapal ini; isyarat pokok
## membatalkan cache bila node ditambah/dibuang. Keadaan hidup setiap kawalan
## (keterlihatan, mouse_filter, rect) tetap disemak semasa pertanyaan.
func _calon_ui_semasa() -> Array:
	var pokok := get_tree()
	if pokok == null:
		return _calon_ui
	if _pokok_ui != pokok:
		_pokok_ui = pokok
		_calon_ui_siap = false
		if not pokok.node_added.is_connected(_bila_node_ui_berubah):
			pokok.node_added.connect(_bila_node_ui_berubah)
		if not pokok.node_removed.is_connected(_bila_node_ui_berubah):
			pokok.node_removed.connect(_bila_node_ui_berubah)
	if not _calon_ui_siap:
		_calon_ui = pokok.root.find_children("*", "Control", true, false)
		_calon_ui_siap = true
	return _calon_ui


## Adakah titik skrin berada di atas kawalan UI/HUD yang menerima sentuhan?
## Semakan posisi ini penting kerana _input berjalan sebelum fasa GUI dan
## sentuhan pada butang HUD tidak boleh mula atau menyekat joystick kapal.
func _titik_atas_ui(pos: Vector2) -> bool:
	for b in [_butang_board, _butang_railgun, _butang_inventori, _butang_scrap]:
		if b != null and is_instance_valid(b) and b.visible and not b.disabled:
			if b.get_global_rect().has_point(pos):
				return true
	var hovered := get_viewport().gui_get_hovered_control()
	if hovered != null and hovered.mouse_filter != Control.MOUSE_FILTER_IGNORE \
			and hovered.get_global_rect().has_point(pos):
		return true
	for c in _calon_ui_semasa():
		var kawalan := c as Control
		if kawalan == null or not is_instance_valid(kawalan) or not kawalan.is_visible_in_tree():
			continue
		if kawalan.mouse_filter != Control.MOUSE_FILTER_STOP:
			continue
		if kawalan.get_global_rect().has_point(pos):
			return true
	return false

func _input(event: InputEvent) -> void:
	if _dipandu:
		# Web/Safari: bezakan peranti sentuh dengan desktop. Pada peranti
		# sentuh, event tetikus tiruan (emulate_mouse_from_touch) diabaikan
		# supaya ia tidak dicampur sebagai "jari" tambahan. Sebaliknya,
		# desktop sebenar (tiada sentuhan sebenar) tetap guna tetikus.
		if event is InputEventScreenTouch or event is InputEventScreenDrag:
			if not _touch_device:
				_touch_device = true
				# Buang "jari" hantu (indeks 0) dari tetikus tiruan yang sempat
				# masuk sebelum sentuhan sebenar.
				if _touches.has(0) and (not ("index" in event) or int(event.index) != 0):
					_touches.erase(0)
					if _joystick_id == 0:
						_joystick_id = -1
						_joystick_pusat = Vector2.ZERO
						_joystick_arah = Vector2.ZERO
			_touch_pernah = true
		elif event is InputEventMouseButton or event is InputEventMouseMotion:
			if _touch_device:
				# Web/Safari: lepas jari kadang-kadang sampai sebagai tetikus
				# tiruan sahaja. Reset joystick kapal jika masih aktif.
				if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
						and not event.pressed and event.device == InputEvent.DEVICE_ID_EMULATION \
						and not _mouse_ui and _ada_kawalan_sentuh_kapal():
					_kosongkan_semua_sentuh_kapal()
				return
		if event is InputEventScreenTouch:
			_input_pandu_sudah = true
			_input_pandu_bingkai = Engine.get_process_frames()
			if event.pressed and not event.canceled:
				_tanda_tekan_fizikal()
				if _titik_atas_ui(event.position):
					# Sentuhan bermula pada butang/panel: biar GUI uruskan,
					# jangan mula atau ganggu joystick kapal.
					_sentuhan_ui[event.index] = true
					return
				_proses_touch_pandu(event)
			else:
				# Lepas/batal sentuhan mesti diproses walaupun di atas HUD;
				# jika tidak joystick kapal kekal tertekan.
				if _sentuhan_ui.has(event.index):
					_sentuhan_ui.erase(event.index)
					return
				_proses_touch_pandu(event)
			return
		if event is InputEventScreenDrag:
			_input_pandu_sudah = true
			_input_pandu_bingkai = Engine.get_process_frames()
			if _sentuhan_ui.has(event.index):
				return
			# Drag jari joystick yang sudah bermula diteruskan walaupun
			# melintasi HUD, supaya arah kapal tidak tersekat.
			_proses_touch_pandu(event)
			return
		if event is InputEventMouseButton:
			if event.button_index != MOUSE_BUTTON_LEFT:
				return
			_input_pandu_sudah = true
			_input_pandu_bingkai = Engine.get_process_frames()
			if event.pressed:
				_tanda_tekan_fizikal()
				if _titik_atas_ui(event.position):
					_mouse_ui = true
					return
				_mouse_ui = false
				_proses_touch_pandu(event)
			else:
				var dari_ui := _mouse_ui
				_mouse_ui = false
				if dari_ui:
					return
				_proses_touch_pandu(event)
			return
		if event is InputEventMouseMotion:
			if _mouse_ui:
				_input_pandu_sudah = true
				_input_pandu_bingkai = Engine.get_process_frames()
				return
			if not (_touches.has(0) or _joystick_id == 0):
				return
			_input_pandu_sudah = true
			_input_pandu_bingkai = Engine.get_process_frames()
			_proses_touch_pandu(event)
			return
		return
	# Satu laluan input sahaja: sentuhan sebenar atau tetikus sebenar. Tetikus
	# tiruan daripada sentuhan ditolak, jadi satu ketukan tidak menjadi dua.
	var pos := KetukanDunia.posisi_ketukan(event)
	if pos == Vector2.INF:
		return
	if not _tekan_badan_kapal(pos):
		return
	get_viewport().set_input_as_handled()

## Tekan pada badan kapal, sama seperti butang board. Pulangkan true kalau
## pemain betul-betul naik kapal (input ditelan oleh pemanggil).
func _tekan_badan_kapal(pos_skrin: Vector2) -> bool:
	# Bug 002-7: UI sedang terbuka -> ketukan dunia diabaikan.
	if KetukanDunia.ada_ui_terbuka(self, true):
		return false
	# Butang dan panel UI mengutamakan klik mereka sendiri.
	var kawalan := get_viewport().gui_get_hovered_control()
	if kawalan != null and kawalan.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return false
	# Semasa memandu, sentuhan pada kapal ialah arahan gerak biasa, dan
	# semasa animasi naik/keluar tekan berganda diabaikan.
	if _dipandu or _sedang_board:
		return false
	# Kapal rosak tidak boleh dinaiki. Peraturan sedia ada dikekalkan: pemain
	# mesti baiki dahulu melalui butang repair (butang board bertukar jadi
	# butang repair bila kapal rosak), jadi tekan pada badan kapal tidak buat
	# apa-apa.
	if _rosak:
		return false
	if not _dalam_badan_kapal(pos_skrin):
		return false
	# Hanya pemain yang cukup dekat, peraturan yang sama dengan butang board.
	if not _dekat_pemain():
		return false
	_naik()
	return true

## Titik skrin berada di dalam badan kapal? Guna bentuk perlanggaran sedia ada.
func _dalam_badan_kapal(pos_skrin: Vector2) -> bool:
	var titik: Vector2 = to_local(_skrin_ke_dunia(pos_skrin))
	var jejari: float = JEJARI_GERAK
	var bentuk := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if bentuk != null and bentuk.shape is CircleShape2D:
		jejari = (bentuk.shape as CircleShape2D).radius
	return titik.length() <= jejari + JARAK_TEKAN_BADAN

# Butang ikon yang sama untuk naik dan keluar.
func _togol_board() -> void:
	# Bug 002-7: UI lain sedang terbuka -> Board/Exit tidak boleh dicetuskan.
	if KetukanDunia.ada_ui_terbuka(self, true):
		return
	# Kapal rosak tidak boleh dinaiki atau dibaiki dari sini.
	if _rosak:
		return
	if _dipandu:
		_keluar()
	else:
		_naik()

# ----------------------------------------------------------
# SCRAP KAPAL MUSNAH (HANYA DI LUAR SPACE FACTORY)
# ----------------------------------------------------------
## Kapal berada di dalam bangunan Space Factory? Guna sempadan bangunan yang
## sama dengan pengesanan Repair di SpaceFactoryActual.
func _dalam_kilang() -> bool:
	if not is_inside_tree():
		return false
	for kilang in get_tree().get_nodes_in_group("SpaceFactory"):
		if kilang == null or not is_instance_valid(kilang):
			continue
		if kilang.has_method("ada_di_dalam"):
			if bool(kilang.call("ada_di_dalam", global_position)):
				return true
		elif kilang is Node2D:
			var separuh: float = 64.0
			var kotak := Rect2((kilang as Node2D).global_position - Vector2(separuh, separuh),
				Vector2(separuh * 2.0, separuh * 2.0))
			if kotak.has_point(global_position):
				return true
	return false

## Kos bina asal kapal (dipakai untuk 10% pulangan bahan scrap).
func kos_bina() -> Array:
	return [
		{"id": "item_0009", "nama": "Steel", "ikon": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn", "diperlukan": 25},
		{"id": "item_0003", "nama": "Raw Silica", "ikon": "res://scene/Item/0003RawSilica/Image_495.png", "scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn", "diperlukan": 10},
	]

## Tekan butang Scrap: mula animasi demolish; kapal hilang dan bahan
## dipulangkan hanya pada penghujung animasi (_selesai_scrap).
func _on_scrap() -> void:
	if not _rosak or _sedang_scrap:
		return
	if not _dekat_scrap_pemain() or _pemain_dalam_kapal_lain():
		return
	var pemain_scrap := get_tree().get_first_node_in_group("Player") as Node2D
	if pemain_scrap != null and is_instance_valid(pemain_scrap) \
			and SuluhanRef.tolak_jika_gelap(pemain_scrap, "scrap", global_position, self):
		return
	if _dalam_kilang():
		_segarkan_butang()
		return
	if _kapal_mp_server():
		# Server sahkan jarak/kilang/penunggang dan siar kesan mula scrap.
		NetworkManager.send({"type": "kapal_scrap", "kapal": _id_server_kapal()})
		return
	_sedang_scrap = true
	_segarkan_butang()
	_mula_animasi_scrap()

func _mula_animasi_scrap() -> void:
	var animasi = ANIMASI_SCRAP.new()
	animasi.name = "AnimasiScrap"
	animasi.position = Vector2(0.0, -22.0)
	add_child(animasi)
	animasi.selesai.connect(_selesai_scrap)

## Mula animasi scrap daripada arahan server (semua klien nampak bar yang sama).
func mula_animasi_scrap_server() -> void:
	if _sedang_scrap or not _rosak:
		return
	_sedang_scrap = true
	_segarkan_butang()
	_mula_animasi_scrap()

## Scrap siap: pulangkan 10% bahan binaan asal (bundarkan ke bawah), kemudian
## buang kapal. Guna BahanBinaan.pulangkan_senarai, cara yang sama dengan
## pulangan bahan demolish/batal hologram.
func _selesai_scrap() -> void:
	if _kapal_mp_server():
		# Server buang kapal dan pulangkan bahan; tunggu snapshot seterusnya.
		return
	_sedang_scrap = false
	var senarai: Array = []
	for data in kos_bina():
		var asal: int = int(data.get("diperlukan", 0))
		var banyak: int = int(floor(float(asal * 10) / 100.0))
		if banyak <= 0:
			continue
		var salinan: Dictionary = (data as Dictionary).duplicate()
		salinan["diperlukan"] = banyak
		senarai.append(salinan)
	# Part 14: barang yang belum diambil jatuh sebagai beg di tepi kapal,
	# tidak bertindih dengan badan kapal, pemain atau entiti lain.
	if not simpanan.is_empty():
		var _Beg = load("res://scene/level_3/build_system/beg/BegBarang.gd")
		if _Beg != null:
			var _ibu: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
			# Beg kapal musnah mesti di coordinate tepat lokasi kapal.
			_Beg.spawn(_ibu, global_position, simpanan.duplicate(true))
		simpanan.clear()
	BahanBinaan.pulangkan_senarai(self, senarai, global_position + Vector2(0.0, -10.0))
	queue_free()

# ----------------------------------------------------------
# BAIKI KAPAL (HANYA MELALUI SPACE FACTORY)
# ----------------------------------------------------------
## ID blueprint kapal ini. Kapal lombong menukar nilai ini kepada "kapal_lombong".
func jenis_kapal() -> String:
	return "kapal_kecil"

## Kapal rosak atau HP kurang daripada HP maksimum?
func perlu_baiki() -> bool:
	return _rosak or hp < hp_maks - 0.001

## Pulihkan kapal sepenuhnya: HP penuh, PNG normal dan tidak rosak lagi.
## Hanya dipanggil oleh panel Repair Space Factory (atau cheat/ujian).
func baiki_penuh() -> void:
	_pulihkan_penuh()
	_kemas_kini_status()
	_segarkan_butang()

## Nama lama untuk ujian sedia ada; kini hanya memulihkan kapal penuh.
func _selesai_baiki_kapal() -> void:
	baiki_penuh()

# Hidup/matikan rail gun. Bila mati, menara tidak menyala dan tidak menembak.
func _togol_railgun() -> void:
	if _kapal_mp_server():
		NetworkManager.send({"type": "kapal_railgun", "id": _id_server_kapal(), "aktif": not _railgun_aktif})
		return
	_railgun_aktif = not _railgun_aktif
	for menara in _menara:
		if is_instance_valid(menara):
			menara.set_aktif(_railgun_aktif)
	if not _railgun_aktif:
		_musuh = null
	_segarkan_butang()
	if _railgun_aktif:
		Sfx.mainkan("railgun_on", -6.0)
	else:
		Sfx.mainkan("railgun_off", -6.0)

# Butang hanya nampak bila pemain dekat kapal (atau sedang memandu).
func _process(delta: float) -> void:
	_semak_lepas_fizikal()
	# Part 14 (SP): kapal rosak despawn 10 minit selepas musnah. Server MP
	# mengurus despawn kapal rosak melalui _tick_kapal.
	if not NetworkManager.aktif and _rosak and not _sedang_scrap:
		_baki_despawn_rosak = maxf(0.0, _baki_despawn_rosak - delta)
		if _baki_despawn_rosak <= 0.0:
			queue_free()
			return
	# Kapal cermin pemain jauh: tiada UI, tiada semakan pemain tempatan.
	if get_meta("dari_server", false):
		if has_meta("id_server") and _mp_klien():
			_kemas_kini_gerakan_kapal_server(delta)
		_kemas_kini_status()
		return
	# Kapal sendiri dalam multiplayer: gerakan dilicin ikut snapshot server.
	if _kapal_mp_server():
		_kemas_kini_gerakan_kapal_server(delta)
	# Cheat HP+EN: kekalkan HP dan tenaga kapal penuh setiap frame, termasuk
	# selepas kapal rosak atau selepas ia dibaiki.
	if _cheat_penuh:
		_pulihkan_penuh()
	_kemas_kini_status()
	if _butang_board == null or not is_instance_valid(_butang_board):
		return
	var dekat: bool = _dekat_pemain()
	# Jarak Scrap berasingan daripada boarding: ikon Scrap mesti muncul/hilang
	# bila pemain melintasi JARAK_SCRAP walaupun boarding "dekat" tidak berubah.
	var dekat_scrap: bool = _dekat_scrap_pemain()
	# Kapal terdekat boleh bertukar walaupun keadaan "dekat" tidak berubah
	# (pemain berjalan antara dua kapal), jadi ia juga disemak setiap bingkai.
	var terdekat: bool = dekat and _kapal_terdekat()
	var dalam_lain: bool = _pemain_dalam_kapal_lain()
	var dalam_kilang: bool = _dalam_kilang()
	var ui_terbuka: bool = KetukanDunia.ada_ui_terbuka(self)
	if dekat != _ui_dekat or dekat_scrap != _ui_dekat_scrap \
			or terdekat != _ui_terdekat \
			or _dipandu != _ui_dipandu or _senjata_ui_berubah() \
			or _rosak != _ui_rosak or dalam_lain != _ui_dalam_lain \
			or dalam_kilang != _ui_dalam_kilang \
			or ui_terbuka != _ui_terbuka:
		_segarkan_butang()

## Kapal sedang dipandu? Musuh guna ini untuk tahu kapal ialah sasaran.
func dipandu() -> bool:
	return _dipandu

## RID badan fizik kapal. Musuh kecualikan RID ini semasa semak penglihatan,
## kalau tidak kapal sendiri dianggap dinding.
func rid_badan() -> RID:
	return get_rid()

## Hidupkan/matikan cheat HP+EN pada kapal. Semasa hidup, HP dan tenaga
## kekal penuh dan kapal tidak rosak. Bila dimatikan, nilai berfungsi biasa.
func set_cheat_penuh(aktif: bool) -> void:
	if aktif == _cheat_penuh:
		return
	_cheat_penuh = aktif
	if aktif:
		_pulihkan_penuh()
		_segarkan_butang()

## Isi HP dan tenaga kapal ke maksimum. Kalau kapal sudah rosak, hidupkan
## semula (sama seperti selepas baiki) supaya cheat berkesan dalam semua
## keadaan.
func _pulihkan_penuh() -> void:
	hp = hp_maks
	tenaga = tenaga_maks
	_baki_despawn_rosak = 0.0
	if not _rosak:
		return
	_rosak = false
	_railgun_aktif = true
	for menara in _menara:
		if is_instance_valid(menara):
			menara.set_aktif(true)
	if _sprite != null and is_instance_valid(_sprite):
		_sprite.texture = _tekstur_kapal()
	if _badan != null and is_instance_valid(_badan):
		_badan.modulate = Color.WHITE
	_segarkan_butang()

## Musuh menembak atau menyengat kapal: HP KAPAL yang turun, bukan HP pemain.
## Pemain duduk di dalam kapal, jadi dia tidak cedera selagi kapal berfungsi.
func take_damage(jumlah: float) -> void:
	if _cheat_penuh:
		_pulihkan_penuh()
		return
	if _rosak:
		return
	hp = maxf(0.0, hp - maxf(0.0, jumlah))
	papar_kesan_kerosakan(jumlah)
	_kemas_kini_status()
	if hp <= 0.0:
		_rosakkan_kapal()

## Kesan kena serang kapal: kilat merah dan nombor damage. Dikongsi dengan
## multiplayer (server hantar kesan ini bila HP kapal turun).
func papar_kesan_kerosakan(jumlah: float) -> void:
	_kilat_kena()
	DamageNumber.tunjuk(self, global_position, jumlah)

## Kapal habis HP: ia rosak. Kapal berhenti, tidak menembak, dan pemain
## diturunkan dengan HP pemain yang masih ada. Kapal tidak boleh dinaiki lagi.
func _rosakkan_kapal() -> void:
	if _rosak:
		return
	_rosak = true
	if not NetworkManager.aktif:
		_baki_despawn_rosak = MASA_DESPAWN_KAPAL_ROSAK
	hp = 0.0
	_musuh = null
	_matikan_senjata()
	velocity = Vector2.ZERO
	_kemas_kini_ekzos(Vector2.ZERO, 0.0)
	if _sprite != null and is_instance_valid(_sprite):
		_sprite.texture = _tekstur_rosak()
	if _badan != null and is_instance_valid(_badan):
		_badan.modulate = Color.WHITE
	Sfx.mainkan_di("roboh_siap", global_position, -4.0)
	_kemas_kini_status()
	if _dipandu:
		_keluar()

## Kilat muncung pada menara terdekat dengan titik tembakan (pemain lain
## melihat tembakan rail gun yang sama tanpa peluru tempatan).
func kilat_menara_di(pos: Vector2) -> void:
	var terdekat = null
	var jarak_terdekat := 999.0
	for menara in _menara:
		if not is_instance_valid(menara):
			continue
		var j: float = menara.global_position.distance_to(pos)
		if j < jarak_terdekat:
			jarak_terdekat = j
			terdekat = menara
	if terdekat != null:
		terdekat.kilat()

## Kilat merah sekejap pada badan kapal bila kena tembak.
func _kilat_kena() -> void:
	if _badan == null or not is_instance_valid(_badan):
		return
	_badan.modulate = Color(1.7, 0.55, 0.55)
	var tw := create_tween()
	tw.tween_property(_badan, "modulate", Color.WHITE, 0.18)

## Beritahu semua butang dron sama ada pemain sedang memandu kapal.
## Dron dimatikan dan dikunci OFF semasa dalam kapal.
func _set_dron_dalam_kapal(dalam: bool) -> void:
	for d in get_tree().get_nodes_in_group("DroneDeployer"):
		if d.has_method("set_dalam_kapal"):
			d.call("set_dalam_kapal", dalam)

func _dekat_pemain() -> bool:
	if get_meta("dari_server", false):
		return false
	var pemain := get_tree().get_first_node_in_group("Player") as Node2D
	return pemain != null and is_instance_valid(pemain) \
		and global_position.distance_to(pemain.global_position) <= JARAK_DEKAT

## Scrap perlukan pemain hampir menyentuh badan kapal musnah (JARAK_SCRAP),
## berasingan daripada jarak boarding JARAK_DEKAT.
func _dekat_scrap_pemain() -> bool:
	var pemain := get_tree().get_first_node_in_group("Player") as Node2D
	return pemain != null and is_instance_valid(pemain) \
		and global_position.distance_to(pemain.global_position) <= JARAK_SCRAP

## Tekstur ikon butang Board: PNG/sprite kapal ini sendiri. Ikon diambil
## daripada Sprite2D kapal, bukan nilai tetap, jadi kapal jenis lain yang
## memakai PNG berbeza terus dapat ikon yang betul.
func _tekstur_board() -> Texture2D:
	if _sprite != null and is_instance_valid(_sprite) and _sprite.texture != null:
		return _sprite.texture
	return TEKSTUR

## Ikon berwarna + glow daripada PNG kapal ini sendiri. Kapal jenis lain
## (PNG berbeza) dijana sendiri, jadi ikon sentiasa ikut bentuk kapal itu.
func _ikon_warna(warna: Color, jenis: String) -> Texture2D:
	return IkonWarna.ikon(_tekstur_board(), warna, jenis)

## Pemain sudah berada dalam kapal LAIN? Hanya satu kapal boleh aktif pada
## satu masa, jadi kapal ini tidak menawarkan butang Board.
func _pemain_dalam_kapal_lain() -> bool:
	if _dipandu:
		return false
	var pemain := get_tree().get_first_node_in_group("Player") as Node2D
	return pemain != null and is_instance_valid(pemain) and pemain.is_in_group("DalamKapal")

## Ada kapal lain yang sedang dipandu? Semakan keselamatan supaya hanya satu
## kapal aktif walaupun group DalamKapal belum dikemas kini.
func _kapal_lain_dipandu() -> bool:
	for kapal in get_tree().get_nodes_in_group("Spaceship"):
		if kapal == self or not is_instance_valid(kapal):
			continue
		if kapal.get_meta("dari_server", false):
			continue
		if kapal.has_method("dipandu") and bool(kapal.call("dipandu")):
			return true
	return false

## True bila kapal ini yang paling dekat dengan pemain. Dua kapal berdekatan:
## hanya kapal terdekat memaparkan butang Board.
## Bug 002-5: jika ikon beg lebih dekat, ikon kapal disembunyikan supaya
## hanya satu ikon interaksi dipaparkan.
func _kapal_terdekat() -> bool:
	if get_meta("dari_server", false):
		return false
	var pemain := get_tree().get_first_node_in_group("Player") as Node2D
	if pemain == null or not is_instance_valid(pemain):
		return false
	var jarak_ini: float = global_position.distance_to(pemain.global_position)
	# Had ikon kapal ini: Scrap/inventori kapal rosak guna JARAK_SCRAP.
	var had_sendiri: float = JARAK_SCRAP if _rosak else JARAK_DEKAT
	for kapal in get_tree().get_nodes_in_group("Spaceship"):
		if not is_instance_valid(kapal) or kapal == self or not (kapal is Node2D):
			continue
		if kapal.get_meta("dari_server", false):
			continue
		var jarak_lain: float = (kapal as Node2D).global_position.distance_to(pemain.global_position)
		var had_lain: float = JARAK_SCRAP if bool(kapal.get("_rosak")) else JARAK_DEKAT
		# Hanya kapal lain yang ikonnya benar-benar dalam julat boleh menang.
		if jarak_lain <= had_lain + 0.001 and jarak_lain < jarak_ini:
			return false
	if jarak_ini > had_sendiri + 0.001:
		return false
	if _beg_lebih_dekat(pemain, jarak_ini):
		return false
	# Perabot yang lebih dekat memenangi satu slot ikon interaksi yang sama.
	return not IkonInteraksiRef.perabot_lebih_dekat(pemain, jarak_ini)

## True bila ada beg dalam julat ikonnya dan lebih dekat daripada kapal ini.
func _beg_lebih_dekat(pemain: Node2D, jarak_kapal: float) -> bool:
	if pemain.is_in_group("DalamKapal") or bool(pemain.get_meta("dalam_kapal", false)):
		return false
	for beg in get_tree().get_nodes_in_group("BegBarang"):
		if not is_instance_valid(beg) or not (beg is Node2D) or beg.is_queued_for_deletion():
			continue
		var jarak_beg: float = (beg as Node2D).global_position.distance_to(pemain.global_position)
		if jarak_beg <= SkripBeg.JARAK_IKON + 0.001 and jarak_beg < jarak_kapal - 0.001:
			return true
	return false

# ----------------------------------------------------------
# NAIK / KELUAR
# ----------------------------------------------------------
func _naik() -> void:
	if _kapal_mp_server():
		if _rosak or _sedang_board:
			return
		NetworkManager.send({"type": "kapal_naik", "id": _id_server_kapal()})
		return
	var pemain := get_tree().get_first_node_in_group("Player") as Node2D
	if pemain == null or not is_instance_valid(pemain) or _sedang_board:
		return
	# Kapal rosak tidak boleh dinaiki lagi.
	if _rosak:
		return
	# Hanya satu kapal aktif pada satu masa. Bila pemain sudah dalam kapal
	# (termasuk kapal ini), tekan kapal lain tidak membuat apa-apa. Pemain
	# mesti keluar kapal dahulu melalui butang Exit.
	if pemain.is_in_group("DalamKapal") or _kapal_lain_dipandu():
		return
	_pemain = pemain
	# Naik kapal: lapisan kawasan pemain sentiasa balik ke luar (ID 0).
	if pemain.has_method("reset_lapisan_kawasan"):
		pemain.call("reset_lapisan_kawasan")
	_mesin_state = pemain.get_node_or_null("StateMachine")
	# Kapal kecil: senjata kapal (rail gun) sentiasa OFF bila pemain naik.
	# Dron (senjata pemain) dimatikan dan dikunci OFF dalam kapal.
	if jenis_kapal() == "kapal_kecil":
		_matikan_senjata()
		_segarkan_butang()
	_set_dron_dalam_kapal(true)
	_dipandu = true
	_sedang_board = true
	# Pemain tidak boleh melombong semasa menaiki kapal. Badan fiziknya
	# dimatikan supaya mayat/meteorit tidak lagi mengesan sentuhan.
	_set_fizik_pemain(false)
	if not pemain.is_in_group("DalamKapal"):
		pemain.add_to_group("DalamKapal")
	pemain.velocity = Vector2.ZERO
	if _mesin_state != null:
		_mesin_state.set_process_input(false)
		_mesin_state.set_process_unhandled_input(false)
		_mesin_state.set_physics_process(false)
	_kosongkan_semua_sentuh_kapal()
	_masa_tembak = 0.0
	_segarkan_butang()
	Sfx.mainkan("kapal_board", -6.0)
	_mainkan_kesan(true)
	_pulsa_badan()

	# Animasi: pemain ditarik masuk ke kapal sambil mengecil dan pudar.
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(pemain, "global_position", global_position, 0.28) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(pemain, "scale", Vector2(0.15, 0.15), 0.28) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(pemain, "modulate:a", 0.0, 0.24)
	await tw.finished

	if pemain != null and is_instance_valid(pemain):
		pemain.visible = false
		pemain.scale = Vector2.ONE
		pemain.modulate = Color.WHITE
	_sedang_board = false
	_ikut_pemain()
	set_physics_process(true)
	set_process_input(true)
	set_process_unhandled_input(true)
	var kamera_naik := _pemain.get_node_or_null("Camera2D") if _pemain != null and is_instance_valid(_pemain) else null
	if kamera_naik != null and kamera_naik.has_method("_kosongkan_sentuhan"):
		kamera_naik.call("_kosongkan_sentuhan")

func _keluar() -> void:
	if _kapal_mp_server():
		NetworkManager.send({"type": "kapal_keluar"})
		return
	if _sedang_board:
		return
	_tutup_panel_inventori()
	# Keluar kapal: senjata pemain (dron) dimatikan automatik, senjata kapal
	# kekal OFF (lihat _senjata_dilepas).
	_set_dron_dalam_kapal(false)
	_dipandu = false
	_musuh = null
	_senjata_dilepas()
	_kosongkan_semua_sentuh_kapal()
	_segarkan_butang()
	set_physics_process(false)
	set_process_unhandled_input(false)
	Sfx.mainkan("kapal_unboard", -6.0)
	_mainkan_kesan(false)
	_pulsa_badan()

	var pemain := _pemain
	if pemain == null or not is_instance_valid(pemain):
		return
	_sedang_board = true
	# Animasi: pemain muncul dari kapal sambil membesar dan terang semula.
	var tempat := global_position + Vector2(0.0, 26.0)
	pemain.global_position = global_position
	pemain.velocity = Vector2.ZERO
	pemain.visible = true
	pemain.scale = Vector2(0.15, 0.15)
	pemain.modulate = Color(1.0, 1.0, 1.0, 0.0)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(pemain, "global_position", tempat, 0.28) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(pemain, "scale", Vector2.ONE, 0.26) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(pemain, "modulate:a", 1.0, 0.26)
	await tw.finished

	pemain.scale = Vector2.ONE
	pemain.modulate = Color.WHITE
	_sedang_board = false
	# Pemain boleh melombong semula selepas turun.
	if pemain.is_in_group("DalamKapal"):
		pemain.remove_from_group("DalamKapal")
	_set_fizik_pemain(true)
	if _mesin_state != null and is_instance_valid(_mesin_state):
		_kosongkan_semua_sentuh_kapal()
		_mesin_state.set_process_input(true)
		_mesin_state.set_process_unhandled_input(true)
		_mesin_state.set_physics_process(true)
	# Kemas kini butang serta-merta selepas pemain keluar dari kumpulan
	# DalamKapal: pemain sudah berada dekat kapal, jadi butang Board mesti
	# terus muncul tanpa perlu bergerak jauh dan patah balik.
	_segarkan_butang()

## Hidup/matikan badan fizik pemain semasa naik dan turun kapal.
func _set_fizik_pemain(aktif: bool) -> void:
	if _pemain == null or not is_instance_valid(_pemain) or not (_pemain is CollisionObject2D):
		return
	var badan := _pemain as CollisionObject2D
	if aktif:
		if _lapisan_pemain >= 0:
			badan.set_deferred("collision_layer", _lapisan_pemain)
			badan.set_deferred("collision_mask", _mask_pemain)
		return
	if _lapisan_pemain < 0:
		_lapisan_pemain = badan.collision_layer
		_mask_pemain = badan.collision_mask
	badan.set_deferred("collision_layer", 0)
	badan.set_deferred("collision_mask", 0)

## Kesan cahaya teleport di tengah kapal.
func _mainkan_kesan(masuk: bool) -> void:
	var kesan := KesanTeleport.new()
	kesan.name = "KesanTeleport"
	kesan.masuk = masuk
	add_child(kesan)

## Kapal membesar sedikit sekejap sebagai tindak balas pada animasi.
func _pulsa_badan() -> void:
	if _badan == null or not is_instance_valid(_badan):
		return
	_badan.scale = Vector2.ONE
	var tw := create_tween()
	tw.tween_property(_badan, "scale", Vector2(1.16, 1.16), 0.09)
	tw.tween_property(_badan, "scale", Vector2.ONE, 0.16)

func _ikut_pemain() -> void:
	if _pemain == null or not is_instance_valid(_pemain):
		return
	_pemain.global_position = global_position

# ----------------------------------------------------------
# KAPAL MULTIPLAYER: KLIEN HANTAR INPUT, SERVER TENTUKAN KEADAAN
# ----------------------------------------------------------
func _mp_klien() -> bool:
	return NetworkManager.aktif and not NetworkManager.mod_server

func _kapal_mp_server() -> bool:
	return _mp_klien() and has_meta("id_server")

func _id_server_kapal() -> int:
	return int(get_meta("id_server", 0))

## Klien pemandu hantar posisi/putaran sendiri ke server (Hz dihadkan).
## Server terus terima dan siarkan kepada semua klien tanpa validasi gerakan.
const SELA_HANTAR_POS_KAPAL: float = 0.04
var _masa_hantar_pos_kapal: float = 0.0
var _rv_kapal: float = 0.0
var _tanda_simpanan_server: String = ""
## Buffer snapshot gerakan kapal daripada server (20 Hz): {t, pos, rot, vel, rv}.
## Klien render pada masa sekarang tolak lengah interpolasi kecil, dan guna
## ekstrapolasi pendek (dengan had) bila snapshot lewat atau hilang.
var _buf_snapshot_kapal: Array = []
var _ada_sasaran_server: bool = false
## Jarak lompat yang terus di-snap, bukan dilicin (px).
const JARAK_SNAP_SASARAN_KAPAL: float = 80.0
## Lengah interpolasi: masa render di belakang snapshot terkini (saat).
const INTERP_DELAY_KAPAL: float = 0.07
## Had ekstrapolasi bila snapshot lewat/hilang (saat), supaya tiada hanyut.
const EXTRAPOLASI_MAKS_KAPAL: float = 0.09
## Simpan sedikit snapshot lama untuk interpolasi; selebihnya dibuang.
const INTERP_SIMPAN_KAPAL: float = 0.6
## Prediksi kapal sendiri: ralat besar terus di-snap, ralat kecil dilicin.
const JARAK_SNAP_PREDIKSI_KAPAL: float = 64.0
## Had kelajuan pembetulan render (px/saat, rad/saat). Sedikit atas kelajuan
## maksimum kapal (120 px/s, 12 rad/s): gerakan biasa diikut tepat, lompatan
## kecil daripada snapshot lewat diserap licin tanpa gelombang atau hanyut.
const KADAR_SERAP_RENDER_KAPAL: float = 180.0
const KADAR_SERAP_ROT_KAPAL: float = 40.0
## Kapal sendiri sedang bergerak dengan input tempatan (prediksi aktif).
var _sedang_prediksi_kapal: bool = false
## Kelajuan terkini daripada snapshot server (untuk api ekzos kapal lain).
var _vel_kapal_server: Vector2 = Vector2.ZERO

func _masa_kapal_kini() -> float:
	return Time.get_ticks_usec() / 1000000.0

## Mask gerakan untuk prediksi tempatan (Mining Ship buka layer lombong).
## Multiplayer: tambah lapisan pemain (1) supaya kapal pejal terhadap pemain.
func _mask_gerak_mp() -> int:
	return MASK_GERAK | 1

## Tambah satu snapshot gerakan ke buffer dan buang yang terlalu lama.
func _tambah_snapshot_kapal(pos: Vector2, rot: float, vel: Vector2, rv: float, masa: float) -> void:
	_buf_snapshot_kapal.append({"t": masa, "pos": pos, "rot": rot, "vel": vel, "rv": rv})
	while _buf_snapshot_kapal.size() > 1 and float(_buf_snapshot_kapal[1]["t"]) < masa - INTERP_SIMPAN_KAPAL:
		_buf_snapshot_kapal.pop_front()
	while _buf_snapshot_kapal.size() > 32:
		_buf_snapshot_kapal.pop_front()

## Kira posisi dan putaran kapal pada masa render: interpolasi antara dua
## snapshot, atau ekstrapolasi pendek (di-clamp) bila snapshot terkini lewat.
func _sampel_snapshot_kapal(masa_render: float) -> Dictionary:
	if _buf_snapshot_kapal.is_empty():
		var rot_semasa: float = _badan.rotation if _badan != null and is_instance_valid(_badan) else 0.0
		return {"pos": global_position, "rot": rot_semasa}
	var sasaran: float = masa_render - INTERP_DELAY_KAPAL
	var pertama: Dictionary = _buf_snapshot_kapal[0]
	if sasaran <= float(pertama["t"]):
		return {"pos": pertama["pos"], "rot": float(pertama["rot"])}
	var n: int = _buf_snapshot_kapal.size()
	for i in range(n - 1):
		var a: Dictionary = _buf_snapshot_kapal[i]
		var b: Dictionary = _buf_snapshot_kapal[i + 1]
		if sasaran <= float(b["t"]):
			var span: float = float(b["t"]) - float(a["t"])
			var alpha: float = 1.0 if span <= 0.000001 else clampf((sasaran - float(a["t"])) / span, 0.0, 1.0)
			return {
				"pos": (a["pos"] as Vector2).lerp(b["pos"], alpha),
				"rot": lerp_angle(float(a["rot"]), float(b["rot"]), alpha),
			}
	var akhir: Dictionary = _buf_snapshot_kapal[n - 1]
	var lewat: float = clampf(sasaran - float(akhir["t"]), 0.0, EXTRAPOLASI_MAKS_KAPAL)
	var vel: Vector2 = akhir.get("vel", Vector2.ZERO)
	var rv: float = clampf(float(akhir.get("rv", 0.0)), -40.0, 40.0)
	return {
		"pos": (akhir["pos"] as Vector2) + vel * lewat,
		"rot": float(akhir["rot"]) + rv * lewat,
	}

## Gerakkan kapal sendiri dengan input tempatan (prediksi) memakai peraturan
## singleplayer yang sama. Server kekal authoritatif; snapshot membetulkan.
func _prediksi_gerak_kapal(arah: Vector2, delta: float) -> void:
	var mask: int = _mask_gerak_mp()
	if collision_mask != mask:
		collision_mask = mask
	_gerak_kapal(arah * kelajuan * faktor_kelajuan_kapal() * delta)
	if _badan != null and is_instance_valid(_badan):
		_badan.rotation = lerp_angle(_badan.rotation,
			arah.angle() + PI * 0.5, clampf(rotation_speed * delta, 0.0, 1.0))

## Hampiri posisi/putaran sasaran dengan had kelajuan. Bila dalam lingkungan
## langkah (gerakan biasa), terus sampai tepat; bila lompatan lebih cepat,
## serap secara licin. Ini tiada lengah kekal dan berhenti tepat.
func _gerak_ke_sasaran_kapal(pos_s: Vector2, rot_s: float, delta: float) -> void:
	var beza: Vector2 = pos_s - global_position
	var jarak: float = beza.length()
	var langkah: float = KADAR_SERAP_RENDER_KAPAL * delta
	if jarak <= maxf(langkah, 0.0001):
		global_position = pos_s
	else:
		global_position += beza / jarak * langkah
	var beza_rot: float = angle_difference(_badan.rotation, rot_s)
	var langkah_rot: float = KADAR_SERAP_ROT_KAPAL * delta
	if absf(beza_rot) <= maxf(langkah_rot, 0.0001):
		_badan.rotation = rot_s
	else:
		_badan.rotation += signf(beza_rot) * langkah_rot

## Kemas kini paparan gerakan kapal MP setiap bingkai render. Kapal lain dan
## kapal sendiri yang tidak dipandu terus ikut buffer snapshot. Kapal sendiri
## yang dipandu guna prediksi input tempatan, dengan pembetulan lembut ke
## arah state server. Logik singleplayer tidak terjejas.
func _kemas_kini_gerakan_kapal_server(delta: float) -> void:
	# Kapal sendiri yang sedang dipandu: gerakan ialah autoritatif klien,
	# jadi jangan tarik balik ke snapshot server. Snapshot masih mengemas kini
	# HP/tenaga/inventori/alat dalam pakai_state_kapal_server().
	if _kapal_mp_server() and _dipandu and not get_meta("dari_server", false):
		return
	var sendiri_prediksi: bool = _kapal_mp_server() and _dipandu and not get_meta("dari_server", false)
	if not _ada_sasaran_server or _buf_snapshot_kapal.is_empty():
		if not sendiri_prediksi:
			_kemas_kini_ekzos_server(delta, Vector2.ZERO)
		return
	if _badan == null or not is_instance_valid(_badan):
		return
	var hasil: Dictionary = _sampel_snapshot_kapal(_masa_kapal_kini())
	var pos_s: Vector2 = hasil["pos"]
	var rot_s: float = hasil["rot"]
	var sendiri_dipandu: bool = _kapal_mp_server() and _dipandu and not get_meta("dari_server", false)
	if not sendiri_dipandu:
		_kemas_kini_ekzos_server(delta, _vel_kapal_server)
		_gerak_ke_sasaran_kapal(pos_s, rot_s, delta)
		return
	var jarak: float = global_position.distance_to(pos_s)
	if _sedang_prediksi_kapal:
		# Sedang memandu: jangan tarik balik ke snapshot lama setiap bingkai.
		# Hanya snap bila ralat besar (perlanggaran/teleport/desync).
		if jarak > JARAK_SNAP_PREDIKSI_KAPAL:
			global_position = pos_s
			_badan.rotation = rot_s
		return
	# Tidak memandu: tunggu server berhenti dahulu (snapshot masih bergerak
	# selepas input dilepas), kemudian betulkan baki ralat dengan lembut.
	var akhir: Dictionary = _buf_snapshot_kapal[_buf_snapshot_kapal.size() - 1]
	var vel_akhir: Vector2 = akhir.get("vel", Vector2.ZERO)
	if jarak > JARAK_SNAP_SASARAN_KAPAL:
		global_position = pos_s
		_badan.rotation = rot_s
	elif vel_akhir.length() > 1.0:
		return
	else:
		_gerak_ke_sasaran_kapal(pos_s, rot_s, delta)

func _hantar_pos_kapal(delta: float, bergerak: bool) -> void:
	if not _kapal_mp_server() or get_meta("dari_server", false):
		return
	_masa_hantar_pos_kapal += delta
	if _masa_hantar_pos_kapal < SELA_HANTAR_POS_KAPAL:
		return
	_masa_hantar_pos_kapal = 0.0
	var rot: float = _badan.rotation if _badan != null and is_instance_valid(_badan) else 0.0
	NetworkManager.send({
		"type": "kapal_pos", "id": _id_server_kapal(),
		"x": global_position.x, "y": global_position.y, "rot": rot,
		"vx": velocity.x, "vy": velocity.y, "rv": _rv_kapal,
		"bergerak": bergerak,
	})

## Gerakan kapal sendiri dalam multiplayer: klien pemandu mengira gerakan dan
## collision sendiri dengan logik singleplayer (_gerak_kapal/move_and_slide),
## kemudian hantar posisi ke server. Server tidak lagi mengira gerakan.
func _fizik_kapal_mp(delta: float) -> void:
	# Topeng pejal MP sentiasa betul: termasuk lapisan pemain (1) dan, untuk
	# Mining Ship dengan alat hidup, buka lapisan lombong (8).
	var mask: int = _mask_gerak_mp()
	if collision_mask != mask:
		collision_mask = mask
	if not _dipandu:
		velocity = Vector2.ZERO
		_sedang_prediksi_kapal = false
		return
	if _rosak:
		velocity = Vector2.ZERO
		_rv_kapal = 0.0
		_sedang_prediksi_kapal = false
		_kemas_kini_ekzos(Vector2.ZERO, delta)
		_hantar_pos_kapal(delta, false)
		return
	if _cubit_zoom_aktif():
		velocity = Vector2.ZERO
		_rv_kapal = 0.0
		_sedang_prediksi_kapal = false
		_kemas_kini_ekzos(Vector2.ZERO, delta)
		_ikut_pemain()
		_hantar_pos_kapal(delta, false)
		return
	# Joystick sentuh diutamakan, kemudian WASD, kemudian klik/tap (jika aktif).
	var arah: Vector2 = _joystick_arah
	if arah.length() <= 0.01:
		arah = arah_papan_kekunci()
		if arah != Vector2.ZERO:
			_ada_sasaran = false
	if boleh_gerak_klik and arah.length() == 0.0 and _ada_sasaran:
		var ke_sasaran: Vector2 = _sasaran - global_position
		if ke_sasaran.length() <= jarak_berhenti:
			_ada_sasaran = false
		else:
			arah = ke_sasaran.normalized()
	if arah.length() > 1.0:
		arah = arah.normalized()
	var faktor_beban: float = faktor_kelajuan_kapal()
	var cuba_gerak_berat: bool = arah.length() > 0.01
	if faktor_beban <= 0.0:
		arah = Vector2.ZERO
	var bergerak := false
	if arah.length() > 0.01 and tenaga > 0.0:
		_sedang_prediksi_kapal = true
		var rot_lama: float = _badan.rotation if _badan != null and is_instance_valid(_badan) else 0.0
		_prediksi_gerak_kapal(arah, delta)
		var rot_baru: float = _badan.rotation if _badan != null and is_instance_valid(_badan) else rot_lama
		_rv_kapal = angle_difference(rot_lama, rot_baru) / delta if delta > 0.0 else 0.0
		bergerak = true
	else:
		velocity = Vector2.ZERO
		_rv_kapal = 0.0
		_sedang_prediksi_kapal = false
		if arah.length() > 0.01 and tenaga <= 0.0:
			_ada_sasaran = false
	_lapor_cubaan_gerak_kapal(cuba_gerak_berat)
	_kemas_kini_ekzos(arah if bergerak else Vector2.ZERO, delta)
	_ikut_pemain()
	_kemas_kini_status()
	_hantar_pos_kapal(delta, bergerak)

func _pakai_simpanan_server(senarai: Array) -> void:
	var tanda := JSON.stringify(senarai)
	if tanda == _tanda_simpanan_server:
		return
	_tanda_simpanan_server = tanda
	simpanan.clear()
	for entri in senarai:
		if typeof(entri) != TYPE_DICTIONARY:
			continue
		var banyak := int(entri.get("kuantiti", 0))
		if banyak <= 0:
			continue
		var ikon_path := str(entri.get("ikon_path", ""))
		if ikon_path.is_empty():
			ikon_path = NetworkManager.laluan_ikon_item(entri)
		var scene_path := str(entri.get("scene_path", ""))
		var e_baru := {
			"id": str(entri.get("id", "")),
			"nama": EquipAuroraRef.nama_kanonik(str(entri.get("id", "")), str(entri.get("nama", "Item"))),
			"ikon": _muat_ikon_simpanan(ikon_path, scene_path),
			"ikon_path": ikon_path,
			"scene_path": scene_path,
			"kuantiti": banyak,
		}
		# Snapshot server mesti kekalkan durability dan uid sebenar salinan.
		DurabilityRef.siapkan(e_baru, entri)
		if DurabilityRef.ada(str(entri.get("id", ""))) and DurabilityRef.uid(e_baru) == "":
			DurabilityRef.pastikan_uid(e_baru)
		if StatusPemainRef.adalah_makanan_bertimer(str(entri.get("id", ""))):
			StatusPemainRef.muat_tamat_berhenti(e_baru, entri)
		simpanan.append(e_baru)
	DurabilityRef.pecah_senarai(simpanan)
	DurabilityRef.pastikan_uid_senarai(simpanan)
	simpanan_dikemaskini.emit()
	if _panel_inventori != null and is_instance_valid(_panel_inventori) and _panel_inventori.visible:
		_panel_inventori.call("segarkan")

func _masuk_kapal_server() -> void:
	var pemain := get_tree().get_first_node_in_group("Player") as Node2D
	if pemain == null or not is_instance_valid(pemain):
		return
	var pos_asal: Vector2 = pemain.global_position
	var pos_kapal: Vector2 = global_position
	_pemain = pemain
	# Naik kapal (server): lapisan kawasan pemain balik ke luar (ID 0).
	if pemain.has_method("reset_lapisan_kawasan"):
		pemain.call("reset_lapisan_kawasan")
	_mesin_state = pemain.get_node_or_null("StateMachine")
	if jenis_kapal() == "kapal_kecil":
		_matikan_senjata()
		_segarkan_butang()
	_set_dron_dalam_kapal(true)
	_dipandu = true
	_sedang_board = false
	_set_fizik_pemain(false)
	if not pemain.is_in_group("DalamKapal"):
		pemain.add_to_group("DalamKapal")
	if pemain is CharacterBody2D:
		(pemain as CharacterBody2D).velocity = Vector2.ZERO
	if _mesin_state != null and is_instance_valid(_mesin_state):
		_mesin_state.set_process_input(false)
		_mesin_state.set_process_unhandled_input(false)
		_mesin_state.set_physics_process(false)
	pemain.visible = false
	pemain.scale = Vector2.ONE
	pemain.modulate = Color.WHITE
	_kosongkan_semua_sentuh_kapal()
	_masa_tembak = 0.0
	_masa_hantar_pos_kapal = 0.0
	_rv_kapal = 0.0
	_sedang_prediksi_kapal = false
	_ikut_pemain()
	set_physics_process(true)
	set_process_input(true)
	set_process_unhandled_input(true)
	var kamera_masuk := _pemain.get_node_or_null("Camera2D") if _pemain != null and is_instance_valid(_pemain) else null
	if kamera_masuk != null and kamera_masuk.has_method("_kosongkan_sentuhan"):
		kamera_masuk.call("_kosongkan_sentuhan")
	_segarkan_butang()
	# Animasi teleport gate: hilang di tempat asal, muncul di kapal.
	_main_kesan_gate_kapal(pos_asal, false)
	Sfx.mainkan_di("teleport", pos_asal, -5.0)
	_main_kesan_gate_kapal(pos_kapal, true)
	Sfx.mainkan_di("teleport", pos_kapal, -10.0, 1.08)
	Sfx.mainkan("kapal_board", -6.0)

## Logik kongsi SP/MP: lepaskan pemain dari kapal tanpa memindahkan posisi
## (respawn yang tetapkan posisi platform), tanpa animasi/teleport/sfx keluar.
func lepaskan_pemain_untuk_respawn() -> void:
	_tutup_panel_inventori()
	_set_dron_dalam_kapal(false)
	_dipandu = false
	_sedang_board = false
	set_physics_process(false)
	set_process_unhandled_input(false)
	_sedang_prediksi_kapal = false
	_masa_hantar_pos_kapal = 0.0
	_rv_kapal = 0.0
	velocity = Vector2.ZERO
	_musuh = null
	_senjata_dilepas()
	_kosongkan_semua_sentuh_kapal()
	_masa_tembak = 0.0
	var pemain := _pemain
	if pemain != null and is_instance_valid(pemain):
		pemain.velocity = Vector2.ZERO
		pemain.visible = true
		pemain.scale = Vector2.ONE
		pemain.modulate = Color.WHITE
		if pemain.is_in_group("DalamKapal"):
			pemain.remove_from_group("DalamKapal")
		_set_fizik_pemain(true)
		if _mesin_state != null and is_instance_valid(_mesin_state):
			_kosongkan_semua_sentuh_kapal()
			_mesin_state.set_process_input(true)
			_mesin_state.set_process_unhandled_input(true)
			_mesin_state.set_physics_process(true)
	_segarkan_butang()

func _keluar_kapal_server() -> void:
	var pos_kapal_asal: Vector2 = global_position
	lepaskan_pemain_untuk_respawn()
	var pemain := _pemain
	if pemain != null and is_instance_valid(pemain):
		pemain.global_position = global_position + Vector2(0.0, 26.0)
		var pos_keluar: Vector2 = pemain.global_position
		# Animasi teleport gate: hilang di kapal, muncul di luar kapal.
		_main_kesan_gate_kapal(pos_kapal_asal, false)
		Sfx.mainkan_di("teleport", pos_kapal_asal, -5.0)
		_main_kesan_gate_kapal(pos_keluar, true)
		Sfx.mainkan_di("teleport", pos_keluar, -10.0, 1.08)
		_kelip_badan_gate(pemain)
	Sfx.mainkan("kapal_unboard", -6.0)

## Kesan teleport gate untuk naik/keluar kapal multiplayer (semua jenis kapal).
func _main_kesan_gate_kapal(pada: Vector2, muncul: bool) -> void:
	var kesan := KESAN_TELEPORT_GATE.new() as Node2D
	if kesan == null:
		return
	kesan.muncul = muncul
	var induk := get_parent()
	if induk == null or not is_instance_valid(induk):
		return
	induk.add_child(kesan)
	kesan.global_position = pada

func _kelip_badan_gate(body: Node2D) -> void:
	if body == null or not is_instance_valid(body):
		return
	var asal: Color = body.modulate
	body.modulate = Color(2.0, 2.0, 2.0, 0.35)
	var tw := body.create_tween()
	tw.tween_property(body, "modulate", Color(2.0, 2.0, 2.0, 1.0), 0.12)
	tw.tween_property(body, "modulate", asal, 0.2)

## Terapkan snapshot kapal daripada server. Kapal pemilik sendiri guna UI
## tempatan; kapal pemain lain hanya cermin visual (meta dari_server).
func pakai_state_kapal_server(d: Dictionary) -> void:
	if not _mp_klien():
		return
	var id_srv := int(d.get("id", _id_server_kapal()))
	if id_srv > 0:
		set_meta("id_server", id_srv)
	# Simpan snapshot ke buffer; render setiap bingkai guna interpolasi +
	# ekstrapolasi pendek. Snap terus bila diminta (join/reconnect) atau
	# posisi melompat jauh.
	var pos_srv := Vector2(float(d.get("x", global_position.x)), float(d.get("y", global_position.y)))
	var rot_srv := float(d.get("rot", _badan.rotation if _badan != null else 0.0))
	var vel_srv := Vector2(float(d.get("vx", 0.0)), float(d.get("vy", 0.0)))
	_vel_kapal_server = vel_srv
	var rv_srv := float(d.get("rv", 0.0))
	var masa_srv := _masa_kapal_kini()
	var peng_srv := str(d.get("penunggang", "")) if not get_meta("dari_server", false) else ""
	var saya_srv := str(NetworkManager.user_id)
	var sendiri_dipandu := peng_srv != "" and peng_srv == saya_srv
	if sendiri_dipandu:
		# Klien pemandu ialah autoritatif untuk posisi/putaran kapal sendiri.
		_buf_snapshot_kapal.clear()
		_sedang_prediksi_kapal = false
		_ada_sasaran_server = true
	else:
		var snap := bool(get_meta("snap_kapal", false)) or not _ada_sasaran_server \
			or _buf_snapshot_kapal.is_empty() \
			or global_position.distance_to(pos_srv) > JARAK_SNAP_SASARAN_KAPAL
		if snap:
			_buf_snapshot_kapal.clear()
			_tambah_snapshot_kapal(pos_srv, rot_srv, vel_srv, rv_srv, masa_srv)
			global_position = pos_srv
			if _badan != null and is_instance_valid(_badan):
				_badan.rotation = rot_srv
			_sedang_prediksi_kapal = false
		else:
			_tambah_snapshot_kapal(pos_srv, rot_srv, vel_srv, rv_srv, masa_srv)
		_ada_sasaran_server = true
	# Upgrade Small Spaceship daripada snapshot server: level upgrade menentukan
	# kelajuan serta stat tenaga/HP; nilai hp_maks/tenaga_maks server di bawah
	# kekal sebagai nilai autoritatif untuk paparan.
	if jenis_kapal() == "kapal_kecil":
		var up_mentah = d.get("upgrade", {})
		if typeof(up_mentah) == TYPE_DICTIONARY:
			for id_up in UpgradeKapalKecil.ID:
				_upgrade_kecil[id_up] = UpgradeKapalKecil.hadkan_level(id_up,
					int((up_mentah as Dictionary).get(id_up, 0)))
			_terapkan_stat_upgrade_kecil()
	_pemilik_kapal = str(d.get("pemilik", _pemilik_kapal))
	_berat_kapal_server = float(d.get("berat", _berat_kapal_server))
	if d.has("nama"):
		set_nama_kapal(str(d.get("nama", NAMA_KAPAL_LALAI)))
	hp = float(d.get("hp", hp))
	hp_maks = float(d.get("hp_maks", hp_maks))
	tenaga = float(d.get("tenaga", tenaga))
	tenaga_maks = float(d.get("tenaga_maks", tenaga_maks))
	if d.has("baki_rosak"):
		_baki_despawn_rosak = clampf(float(d.get("baki_rosak", 0.0)), 0.0, MASA_DESPAWN_KAPAL_ROSAK)
	var rosak_baru := bool(d.get("rosak", _rosak))
	if rosak_baru != _rosak:
		_rosak = rosak_baru
		if _rosak:
			_musuh = null
			_matikan_senjata()
			velocity = Vector2.ZERO
			_kemas_kini_ekzos(Vector2.ZERO, 0.0)
			if _sprite != null and is_instance_valid(_sprite):
				_sprite.texture = _tekstur_rosak()
			if _badan != null and is_instance_valid(_badan):
				_badan.modulate = Color.WHITE
		else:
			if _sprite != null and is_instance_valid(_sprite):
				_sprite.texture = _tekstur_kapal()
			if _badan != null and is_instance_valid(_badan):
				_badan.modulate = Color.WHITE
	_railgun_aktif = bool(d.get("railgun_aktif", _railgun_aktif))
	var sudut_menara = d.get("menara", [])
	var ada_sudut: bool = typeof(sudut_menara) == TYPE_ARRAY
	for i in _menara.size():
		var menara = _menara[i]
		if is_instance_valid(menara):
			if ada_sudut and i < (sudut_menara as Array).size():
				menara.rotation = float((sudut_menara as Array)[i])
			menara.set_aktif(_railgun_aktif and not _rosak)
	var mentah_simpanan = d.get("simpanan", []) if d.has("simpanan") else []
	if typeof(mentah_simpanan) == TYPE_ARRAY:
		_pakai_simpanan_server(mentah_simpanan)
	if has_method("set_keadaan_lombong"):
		call("set_keadaan_lombong", bool(d.get("alat_hidup", false)),
			bool(d.get("alat_menyentuh", false)),
			str(d.get("warna", "")), str(d.get("warna_alur", "")))
	if not get_meta("dari_server", false):
		var peng := str(d.get("penunggang", ""))
		var saya := str(NetworkManager.user_id)
		if peng != "" and peng == saya:
			if not _dipandu:
				_masuk_kapal_server()
		elif _dipandu:
			_keluar_kapal_server()
		_segarkan_butang()
	_kemas_kini_status()

# ----------------------------------------------------------
# KAWALAN MEMANDU: joystick sentuh, klik/tap gerak, WASD
# ----------------------------------------------------------
func _kosongkan_sentuhan() -> void:
	_touches.clear()
	_sentuhan_ui.clear()
	_mouse_ui = false
	_touch_pernah = false
	_joystick_id = -1
	_joystick_pusat = Vector2.ZERO
	_joystick_arah = Vector2.ZERO
	_ada_sasaran = false
	_pantau_lepas_fizikal = false
	_tekan_fizikal_dilihat = false
	_input_pandu_sudah = false
	_input_pandu_bingkai = -1
	velocity = Vector2.ZERO

func _ada_kawalan_sentuh_kapal() -> bool:
	return _joystick_id != -1 or not _touches.is_empty()

## Sapu semua state sentuh yang berkaitan dengan pemanduan: kapal, mesin
## state pemain dan kamera. Dipakai semasa naik/keluar kapal dan bila event
## lepas ditelan HUD supaya tiada joystick kekal tertekan.
func _kosongkan_semua_sentuh_kapal() -> void:
	_kosongkan_sentuhan()
	var pemain := _pemain
	if pemain == null or not is_instance_valid(pemain):
		pemain = get_tree().get_first_node_in_group("Player") as Node2D
	if pemain == null or not is_instance_valid(pemain):
		return
	var sm = pemain.get_node_or_null("StateMachine")
	if sm != null and sm.has_method("_kosongkan_semua_sentuhan"):
		sm.call("_kosongkan_semua_sentuhan")
	var kamera = pemain.get_node_or_null("Camera2D")
	if kamera != null and kamera.has_method("_kosongkan_sentuhan"):
		kamera.call("_kosongkan_sentuhan")

func _tanda_tekan_fizikal() -> void:
	_pantau_lepas_fizikal = true
	_tekan_fizikal_dilihat = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

## Sandaran lepas jari fizikal: jika butang sudah dilepas tetapi event lepas
## ditelan GUI/Button HUD, reset semua sentuhan kapal dan hentikan kapal.
func _semak_lepas_fizikal() -> void:
	if not _pantau_lepas_fizikal:
		return
	if not _dipandu:
		_pantau_lepas_fizikal = false
		_tekan_fizikal_dilihat = false
		return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_tekan_fizikal_dilihat = true
		return
	if not _tekan_fizikal_dilihat:
		return
	_pantau_lepas_fizikal = false
	_tekan_fizikal_dilihat = false
	if not _ada_kawalan_sentuh_kapal():
		return
	_kosongkan_semua_sentuh_kapal()

# Klik kiri + herek mouse ditukar jadi sentuhan maya (jari 0), sama seperti
# AstroStateMachine, supaya joystick sentuh berfungsi di desktop.
func _input_sentuhan(event: InputEvent) -> InputEvent:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var sentuhan := InputEventScreenTouch.new()
		sentuhan.index = 0
		sentuhan.position = event.position
		sentuhan.pressed = event.pressed
		return sentuhan
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		var heret := InputEventScreenDrag.new()
		heret.index = 0
		heret.position = event.position
		heret.relative = event.relative
		return heret
	return event

func _unhandled_input(event: InputEvent) -> void:
	if not _dipandu:
		return
	# Elak proses berganda bila _input sudah proses bingkai ini (web/Safari).
	if _input_pandu_sudah and _input_pandu_bingkai == Engine.get_process_frames():
		_input_pandu_sudah = false
		return
	_proses_touch_pandu(event)

func _proses_touch_pandu(event: InputEvent) -> void:
	# Abaikan tetikus tiruan pada peranti sentuh (web) supaya _touches tidak
	# mengandungi indeks palsu yang menyebabkan touches=2.
	if _touch_device and (event is InputEventMouseButton or event is InputEventMouseMotion):
		return
	# Tekan pada butang HUD tidak mula joystick; lepas sentuhan tetap mesti
	# diproses supaya joystick tidak kekal tertekan.
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed \
			and _tekan_butang_tepi_kapal(event):
		return
	# Semasa mencubit dua jari untuk zoom, kapal tidak menerima kawalan:
	# zoom hanya ubah kamera, kapal dan pemain tidak bergerak.
	if _cubit_zoom_aktif():
		_kosongkan_sentuhan()
		return
	# Pulihkan joystick id yang tersangkut. Dalam web/Safari, indeks sentuh
	# antara tekan dan lepas boleh tidak sepadan, lalu _joystick_id lama tidak
	# pernah reset dan semua sentuhan baharu diabaikan. Jangan sandarkan pada
	# padanan indeks sahaja: bila tinggal satu jari, ambil alih tanpa semak id.
	if _joystick_id != -1 and _touches.is_empty():
		_joystick_id = -1
		_joystick_pusat = Vector2.ZERO
		_joystick_arah = Vector2.ZERO
		velocity = Vector2.ZERO
	if _touches.size() == 1 and _joystick_id != -1 and not _touches.has(_joystick_id):
		# indeks berubah (web): pindah id ke satu-satunya jari yang tinggal
		_joystick_id = _touches.keys()[0]
	var ev := _input_sentuhan(event)

	if ev is InputEventScreenTouch:
		# Sentuhan yang dibatalkan sistem dikira lepas jari.
		if ev.pressed and not ev.canceled:
			_touches[ev.index] = ev.position
			# Jari kedua = cubitan zoom. Joystick dibatalkan supaya kapal
			# berhenti semasa zoom, sama seperti mode angkasa dan base state.
			if _touches.size() >= 2:
				_joystick_id = -1
				_joystick_arah = Vector2.ZERO
				_ada_sasaran = false
			# Pulihkan kalau joystick id tersangkut atau indeks berubah (web).
			if _joystick_id != -1 and not _touches.has(_joystick_id):
				if _touches.size() == 1:
					_joystick_id = _touches.keys()[0]
				else:
					_joystick_id = -1
					_joystick_pusat = Vector2.ZERO
					_joystick_arah = Vector2.ZERO
			if _joystick_id == -1:
				_joystick_id = ev.index
				_joystick_pusat = ev.position
				_joystick_arah = Vector2.ZERO
				# CLICK TO MOVE: tekan = terbang ke titik yang ditekan.
				# Dimatikan oleh boleh_gerak_klik.
				if boleh_gerak_klik and click_to_move:
					_sasaran = _skrin_ke_dunia(ev.position)
					_ada_sasaran = true
		else:
			_sentuhan_ui.erase(ev.index)
			# Web: indeks lepas boleh tak sepadan. Bila indeks tak wujud tapi
			# tinggal satu jari, anggap lepas itu untuk jari itu.
			if not _touches.has(ev.index) and _touches.size() == 1:
				var k_satu: Variant = _touches.keys()[0]
				_touches.erase(k_satu)
			else:
				_touches.erase(ev.index)
			# Reset joystick bila tiada lagi sentuhan aktif, atau bila id lama
			# sudah tidak aktif. Bila tinggal satu jari, ambil alih terus (web).
			if _touches.is_empty():
				_joystick_id = -1
				_joystick_pusat = Vector2.ZERO
				_joystick_arah = Vector2.ZERO
				_pantau_lepas_fizikal = false
				_tekan_fizikal_dilihat = false
				velocity = Vector2.ZERO
			elif _joystick_id == ev.index or not _touches.has(_joystick_id):
				if _touches.size() == 1:
					_joystick_id = _touches.keys()[0]
					_joystick_pusat = _touches[_joystick_id]
					_joystick_arah = Vector2.ZERO
				else:
					_joystick_id = -1
					_joystick_pusat = Vector2.ZERO
					_joystick_arah = Vector2.ZERO

	elif ev is InputEventScreenDrag:
		# Web/Safari: drag boleh datang dengan indeks yang berbeza daripada
		# tekan. Jangan abaikan hanya kerana indeks tak sepadan: bila tinggal
		# satu jari, anggap drag ini milik jari itu.
		if not _touches.has(ev.index):
			if _touches.size() == 1:
				# pindah rekod sentuh ke indeks drag (web)
				var k_lama: Variant = _touches.keys()[0]
				var pos_lama: Vector2 = _touches[k_lama]
				_touches.erase(k_lama)
				_touches[ev.index] = ev.position
				if _joystick_id == k_lama or _joystick_id == -1:
					_joystick_id = ev.index
				if _joystick_pusat == Vector2.ZERO:
					_joystick_pusat = pos_lama
			elif _touches.is_empty():
				# drag tanpa tekan sebelumnya (web): mulakan dari posisi ini
				_touches[ev.index] = ev.position
				if _joystick_id == -1:
					_joystick_id = ev.index
					_joystick_pusat = ev.position
					_joystick_arah = Vector2.ZERO
			else:
				return
		else:
			_touches[ev.index] = ev.position
		# Dua jari pada skrin = cubitan zoom. Jangan gerakkan kapal.
		if _touches.size() >= 2:
			_joystick_arah = Vector2.ZERO
			return
		# Bila tiada joystick aktif tetapi ada satu jari, ambil alih terus (web).
		if _joystick_id == -1 and _touches.size() == 1:
			_joystick_id = _touches.keys()[0]
			_joystick_pusat = ev.position
			_joystick_arah = Vector2.ZERO
		# Tentukan jari yang memandu: indeks drag jika ada, atau satu-satunya
		# jari yang tinggal.
		var id_memandu: int = ev.index
		if not _touches.has(id_memandu) and _touches.size() == 1:
			id_memandu = _touches.keys()[0]
		if _joystick_id == -1:
			_joystick_id = id_memandu
			_joystick_pusat = ev.position
			_joystick_arah = Vector2.ZERO
		# Kendalikan drag bila ia milik joystick, atau bila tinggal satu jari
		# (web: indeks sentuh tidak sepadan).
		if id_memandu == _joystick_id or _touches.size() == 1:
			var delta: Vector2 = ev.position - _joystick_pusat
			if delta.length() > joystick_range:
				delta = delta.limit_length(joystick_range)
			var normalized: Vector2 = delta / joystick_range
			if normalized.length() < deadzone:
				_joystick_arah = Vector2.ZERO
			else:
				_joystick_arah = normalized
				_ada_sasaran = false # joystick ambil alih kawalan

func arah_papan_kekunci() -> Vector2:
	if not papan_kekunci_aktif:
		return Vector2.ZERO
	var arah := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A):
		arah.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		arah.x += 1.0
	if Input.is_physical_key_pressed(KEY_W):
		arah.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		arah.y += 1.0
	if arah == Vector2.ZERO:
		return Vector2.ZERO
	return arah.normalized()

func _skrin_ke_dunia(pos_skrin: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * pos_skrin

## Kamera sedang mencubit dua jari untuk zoom? Zoom hanya ubah kamera, jadi
## kapal tidak bergerak dan pemain tidak bergerak semasa zoom in / zoom out.
func _cubit_zoom_aktif() -> bool:
	# Gerakan kapal dengan satu jari tidak boleh tersekat oleh keadaan kamera;
	# hanya bila benar-benar ada >=2 jari pada skrin.
	if _touches.size() < 2:
		return false
	if _pemain == null or not is_instance_valid(_pemain):
		return false
	var kamera = _pemain.get_node_or_null("Camera2D")
	return kamera != null and bool(kamera.get("pinch_mode"))

## Senarai inventori pemain tempatan (SP atau MP yang diselaraskan server).
func _senarai_inventori_pemain_tempatan() -> Array:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv != null:
		var senarai = inv.get("senarai_barang")
		if typeof(senarai) == TYPE_ARRAY:
			return senarai
	return []

## Berat kapal berkesan: inventori kapal + inventori pemain pemilik. Dalam SP
## dan kapal sendiri MP, guna logik kongsi StatusPemain; kapal cermin guna nilai
## server yang dikira dengan logik kongsi yang sama.
func berat_kapal_berkesan() -> float:
	if get_meta("dari_server", false) and _berat_kapal_server >= 0.0:
		return _berat_kapal_server
	return StatusPemainRef.berat_kapal(simpanan, _senarai_inventori_pemain_tempatan())

func berat_had_kapal() -> float:
	return StatusPemainRef.HAD_BERAT_KAPAL

func peratus_kelajuan_kapal() -> int:
	return StatusPemainRef.peratus_kelajuan(berat_kapal_berkesan(), StatusPemainRef.HAD_BERAT_KAPAL)

## Nilai asas kelajuan kapal sebelum sebarang upgrade (px/s).
func kelajuan_asas_kapal() -> float:
	return _kelajuan_asas_kecil

## Kelajuan gerak sebenar kapal (px/s) termasuk semua upgrade yang dipasang.
## Ini nilai yang didarab dengan faktor_kelajuan_kapal() dalam logik gerak.
func kelajuan_sebenar_kapal() -> float:
	return kelajuan

func faktor_kelajuan_kapal() -> float:
	return StatusPemainRef.faktor_kelajuan(berat_kapal_berkesan(), StatusPemainRef.HAD_BERAT_KAPAL)

## Lapor cubaan gerak kapal kepada pemantau berat pemain tempatan. Popup
## amaran berat hanya keluar bila pemandu cuba bergerak.
func _lapor_cubaan_gerak_kapal(aktif: bool) -> void:
	if _pemain == null or not is_instance_valid(_pemain):
		return
	var pemantau := _pemain.get_node_or_null("PemantauBerat")
	if pemantau != null and pemantau.has_method("cuba_gerak"):
		pemantau.call("cuba_gerak", aktif)

func _physics_process(delta: float) -> void:
	if get_meta("dari_server", false):
		return
	if _kapal_mp_server():
		_fizik_kapal_mp(delta)
		return
	if not _dipandu:
		return
	# Kapal rosak tidak bergerak dan tidak menembak, walaupun pemain masih
	# di dalam (contoh rosak semasa animasi naik kapal).
	if _rosak:
		velocity = Vector2.ZERO
		_kemas_kini_ekzos(Vector2.ZERO, delta)
		return
	# Semasa zoom (cubitan dua jari), kamera sahaja bergerak.
	if _cubit_zoom_aktif():
		velocity = Vector2.ZERO
		_kemas_kini_ekzos(Vector2.ZERO, delta)
		_ikut_pemain()
		return

	# Joystick sentuh diutamakan, kemudian WASD.
	var arah: Vector2 = _joystick_arah
	if arah.length() <= 0.01:
		arah = arah_papan_kekunci()
		if arah != Vector2.ZERO:
			_ada_sasaran = false

	# CLICK TO MOVE: kalau tiada arahan manual, pergi ke titik yang ditekan.
	if boleh_gerak_klik and arah.length() == 0.0 and _ada_sasaran:
		var ke_sasaran: Vector2 = _sasaran - global_position
		if ke_sasaran.length() <= jarak_berhenti:
			_ada_sasaran = false
		else:
			arah = ke_sasaran.normalized()

	# Penalti berat kapal: 90%..100% had = separuh kelajuan; >100% = berhenti.
	var faktor_beban: float = faktor_kelajuan_kapal()
	var cuba_gerak_berat: bool = arah.length() > 0.01
	if faktor_beban <= 0.0:
		arah = Vector2.ZERO

	# Tenaga: bergerak makan tenaga setiap saat. Bila tenaga habis, kapal
	# tidak boleh bergerak atau menembak sehingga tenaga pulih.
	var bergerak: bool = false
	if arah.length() > 0.01:
		if tenaga > 0.0:
			# Gerak dengan semakan perlanggaran, jadi kapal berhenti pada dinding
			# dan halangan, sama seperti pemain. Kapal tidak menembusi apa-apa.
			_gerak_kapal(arah * kelajuan * faktor_beban * delta)
			if _badan != null:
				_badan.rotation = lerp_angle(_badan.rotation,
					arah.angle() + PI * 0.5, rotation_speed * delta)
			tenaga = maxf(0.0, tenaga - _kos_tenaga_gerak() * delta)
			bergerak = true
		else:
			# Tenaga habis: kapal berhenti. Arahan masih disimpan, jadi ia
			# bergerak semula sendiri selepas tenaga pulih sedikit.
			velocity = Vector2.ZERO
			_ada_sasaran = false

	_lapor_cubaan_gerak_kapal(cuba_gerak_berat)

	# Pemulihan tenaga: hanya bila kapal berhenti, selepas jeda pendek.
	if bergerak:
		_masa_rehat = 0.0
	else:
		_masa_rehat += delta
		if _masa_rehat >= tenaga_jeda_pulih:
			tenaga = minf(tenaga_maks, tenaga + tenaga_pulih_saat * delta)

	# Api ekzos: panjang ikut kelajuan sebenar kapal.
	_kemas_kini_ekzos(arah if bergerak else Vector2.ZERO, delta)

	# Senjata: dua menara rail gun berpusing 360 darjah. Tembak hanya bila ada
	# musuh dalam jarak dan laluan lurus bebas dinding.
	# Kapal lombong menukar blok ini dengan alat melombong (lihat
	# MiningShipActual.gd), jadi logik tembakan kekal di sini sahaja.
	_kemas_kini_senjata(delta)

	_kemas_kini_status()

	_ikut_pemain()

## Kos tenaga semasa bergerak (setiap saat). Kapal jenis lain boleh menukar
## nilai ini, contohnya Mining Ship dengan upgrade Efficient Energy.
func _kos_tenaga_gerak() -> float:
	return tenaga_gerak_saat


## Gerak kapal dengan semakan bentuk (bulatan) pada mask yang sama dengan
## pemain. Bila terkena dinding, baki gerakan dibuang komponen yang menuju
## dinding, jadi kapal gelongsor ikut permukaan, sama seperti pemain.
func _gerak_kapal(jarak_gerak: Vector2) -> void:
	if jarak_gerak.length() <= 0.001:
		return
	var delta: float = get_physics_process_delta_time()
	if delta <= 0.0:
		return
	# Kapal bergerak sebagai CharacterBody2D sebenar. move_and_slide() yang
	# menyekat kapal pada dinding kilang, meteorit, perabot dan mob, dan ia
	# menggelongsor ikut permukaan. Tiada lagi tulisan global_position terus.
	var pos_lama: Vector2 = global_position
	velocity = jarak_gerak / delta
	move_and_slide()
	# Sempadan TheAquaHusk: kapal tidak boleh menyeberang masuk kawasan gelap.
	# Logik sama untuk SP dan klien MP (prediksi guna fungsi ini).
	if not SuluhanRef.kapal_boleh_ke(self, global_position):
		global_position = pos_lama
		velocity = Vector2.ZERO

func _kemas_kini_ekzos(arah: Vector2, delta: float) -> void:
	_kemas_kini_api_ekzos(arah, delta)

## Api ekzos kapal lain (multiplayer): intensiti ikut kelajuan snapshot server.
func _kemas_kini_ekzos_server(delta: float, vel: Vector2) -> void:
	var nisbah: float = 0.0
	if not _rosak and hp > 0.0:
		nisbah = clampf(vel.length() / maxf(kelajuan, 1.0), 0.0, 1.0)
	_kemas_kini_api_ekzos(Vector2(0.0, nisbah), delta)

## Logik api ekzos asas yang sama dengan singleplayer.
func _kemas_kini_api_ekzos(arah: Vector2, delta: float) -> void:
	if _ekzos == null or not is_instance_valid(_ekzos):
		return
	_masa_api += delta
	# Kapal rosak atau HP habis: api mesti padam serta-merta, walaupun kapal
	# masih bergerak atau arah diberikan. Api tidak menyala semula sehingga
	# kapal dibaiki (HP > 0 dan tidak rosak).
	if _rosak or hp <= 0.0:
		_intensiti_ekzos = 0.0
		_ekzos.intensiti = 0.0
		_ekzos.masa = _masa_api
		_ekzos.queue_redraw()
		return
	# Nisbah kelajuan semasa berbanding kelajuan maksimum kapal.
	var sasaran: float = 0.0
	if arah.length() > 0.01:
		sasaran = clampf(arah.length(), 0.0, 1.0)
	_intensiti_ekzos = move_toward(_intensiti_ekzos, sasaran, 3.0 * delta)
	_ekzos.intensiti = _intensiti_ekzos
	_ekzos.masa = _masa_api
	_ekzos.queue_redraw()

# Arah muncung kapal (hadapan kapal).
func _arah_hadapan() -> Vector2:
	if _badan == null:
		return Vector2.UP
	return Vector2.UP.rotated(_badan.rotation)

func _halakan_menara(delta: float) -> void:
	if _menara.is_empty():
		return
	for menara in _menara:
		if not is_instance_valid(menara):
			continue
		var sasaran_arah: Vector2 = _arah_hadapan()
		if is_instance_valid(_musuh):
			sasaran_arah = _musuh.global_position - menara.global_position
		if sasaran_arah.length() < 0.001:
			continue
		# rotation menara adalah tempatan kepada badan, jadi tolak putaran badan.
		var sudut: float = sasaran_arah.angle() + PI * 0.5
		if _badan != null:
			sudut -= _badan.rotation
		menara.halakan_rot(sudut, delta, kelajuan_pusing_menara)

# Musuh terdekat dalam detection_range dengan laluan lurus bebas dinding.
# Pandangan 360 darjah kerana menara rail gun boleh berpusing penuh.
func _cari_musuh() -> Node2D:
	var terdekat: Node2D = null
	var jarak_terdekat: float = detection_range
	# Singleplayer: hanya kumpulan "enemy", tiada dedupe perlu.
	if not NetworkManager.aktif:
		for calon in get_tree().get_nodes_in_group("enemy"):
			if not is_instance_valid(calon) or calon is not Node2D:
				continue
			if calon.get("is_dying") == true:
				continue
			if not JenisMob.boleh_tembak_auto(calon):
				continue
			var jarak: float = global_position.distance_to(calon.global_position)
			if jarak <= 0.01 or jarak >= jarak_terdekat:
				continue
			if _laluan_jelas(calon) and jarak < jarak_terdekat:
				jarak_terdekat = jarak
				terdekat = calon
		return terdekat
	# Multiplayer: musuh dimiliki server sebagai cermin "enemy_mp"; dedupe
	# diperlukan kerana cermin boleh berada dalam lebih satu kumpulan.
	var dilihat := {}
	for nama_kumpulan in ["enemy", "enemy_mp"]:
		for calon in get_tree().get_nodes_in_group(nama_kumpulan):
			if not is_instance_valid(calon) or calon is not Node2D:
				continue
			var id_c: int = calon.get_instance_id()
			if dilihat.has(id_c):
				continue
			dilihat[id_c] = true
			if calon.get("is_dying") == true:
				continue
			# Mob NEUTRAL tidak ditembak automatik oleh rail gun. Ia jadi sasaran
			# selepas pemain menekan ikon tembak (jenis bertukar AGGRESSIVE).
			if not JenisMob.boleh_tembak_auto(calon):
				continue
			var jarak: float = global_position.distance_to(calon.global_position)
			if jarak <= 0.01 or jarak >= jarak_terdekat:
				continue
			if _laluan_jelas(calon) and jarak < jarak_terdekat:
				jarak_terdekat = jarak
				terdekat = calon
	return terdekat

## Boleh tembak mob ini sekarang? Dipakai oleh ikon tembak. Hanya bila kapal
## sedang dipandu DAN rail gun dihidupkan. Garis pandang guna ray senjata
## kapal sendiri (_laluan_jelas).
func boleh_sasar(mob: Node2D) -> bool:
	if _rosak or not _dipandu or not _railgun_aktif:
		return false
	if _menara.is_empty():
		return false
	if mob == null or not is_instance_valid(mob):
		return false
	if global_position.distance_to(mob.global_position) > detection_range:
		return false
	return _laluan_jelas(mob)

## Lepaskan SATU tembakan ke arah mob (dipanggil ikon tembak). Laras dipusing
## terus ke mob, jadi peluru keluar dari muncung ke arah sasaran.
## Mob TIDAK ditukar jadi aggressive di sini. Ia jadi aggressive hanya bila
## peluru betul-betul kena.
func tembak_ke(mob: Node2D) -> bool:
	if not boleh_sasar(mob):
		return false
	if _masa_tembak > 0.0 or tenaga < kos_tenaga_tembakan:
		return false
	for menara in _menara:
		if not is_instance_valid(menara):
			continue
		var arah: Vector2 = mob.global_position - menara.global_position
		if arah.length() < 0.001:
			continue
		var sudut: float = arah.angle() + PI * 0.5
		if _badan != null:
			sudut -= _badan.rotation
		menara.rotation = sudut
	if _tembak(mob):
		_masa_tembak = sela_tembakan
		return true
	return false

func _laluan_jelas(musuh: Node2D) -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position, musuh.global_position)
	query.collision_mask = layers_that_block | layers_for_enemies
	# Abaikan badan fizik kapal sendiri, kalau tidak ray sentiasa terhalang.
	query.exclude = [get_rid()]
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var hasil := get_world_2d().direct_space_state.intersect_ray(query)
	if hasil.is_empty():
		return true
	var kena = hasil.get("collider")
	return kena == musuh or (kena != null and kena.get_parent() == musuh)

## Tembak satu peluru dari setiap menara yang larasnya sudah menghala ke musuh.
## Peluru ikut arah laras, jadi muncung dan peluru sentiasa searah.
## Pulangkan true kalau sekurang-kurangnya satu peluru keluar.
func _tembak(musuh: Node2D) -> bool:
	if tenaga <= 0.0 or tenaga < kos_tenaga_tembakan:
		return false
	# Multiplayer: sasaran cermin server. Server sahkan jarak/cooldown/garis
	# pandang dan simulasikan peluru; klien tidak spawn peluru tempatan.
	var net = get_node_or_null("/root/NetworkManager")
	if net != null and bool(net.get("aktif")) and is_instance_valid(musuh) \
			and bool(musuh.get_meta("dari_server", false)) \
			and int(musuh.get_meta("id_server", 0)) > 0:
		return _tembak_server(net, musuh)
	var induk: Node = get_tree().current_scene
	if induk == null:
		induk = get_parent()
	if induk == null:
		return false
	var ditembak: bool = false
	for menara in _menara:
		if not is_instance_valid(menara):
			continue
		var muncung: Vector2 = menara.muncung()
		var arah_laras: Vector2 = menara.arah_laras()
		var ke_musuh: Vector2 = musuh.global_position - muncung
		if ke_musuh.length() < 0.001:
			continue
		# Jangan tembak selagi laras belum menghala ke musuh. Ini elak peluru
		# keluar ke arah lain daripada muncung.
		if absf(arah_laras.angle_to(ke_musuh)) > deg_to_rad(toleransi_laras):
			continue
		var peluru = PELURU.instantiate()
		induk.add_child(peluru)
		peluru.global_position = muncung
		peluru.damage = kerosakan_peluru()
		peluru.arah = arah_laras
		# Kapal kini badan fizik sebenar pada layer dinding, jadi peluru sendiri
		# mesti dikecualikan supaya ia tidak memecah pada badan kapal.
		if peluru.has_method("add_collision_exception_with"):
			peluru.add_collision_exception_with(self)
		menara.kilat()
		ditembak = true
	if ditembak:
		tenaga = maxf(0.0, tenaga - kos_tenaga_tembakan)
		# Tembakan menahan pemulihan tenaga sekejap, jadi menembak sambil
		# berhenti masih menghabiskan tenaga.
		_masa_rehat = 0.0
		_kemas_kini_status()
		Sfx.mainkan_di("kapal_tembak", global_position, -9.0)
	return ditembak

## Tembakan rail gun multiplayer: hanya menara yang larasnya sudah menghala
## ke musuh melepaskan peluru (sama seperti singleplayer). Server yang buat
## kerosakan sebenar; klien kongsi tenaga dan cooldown tempatan.
func _tembak_server(net: Node, musuh: Node2D) -> bool:
	var asal: Array = []
	for menara in _menara:
		if not is_instance_valid(menara):
			continue
		var muncung: Vector2 = menara.muncung()
		var arah_laras: Vector2 = menara.arah_laras()
		var ke_musuh: Vector2 = musuh.global_position - muncung
		if ke_musuh.length() < 0.001:
			continue
		if absf(arah_laras.angle_to(ke_musuh)) > deg_to_rad(toleransi_laras):
			continue
		asal.append([muncung.x, muncung.y])
	if asal.is_empty():
		return false
	net.call("send", {
		"type": "ship_shot",
		"id": int(musuh.get_meta("id_server", 0)),
		"asal": asal,
	})
	tenaga = maxf(0.0, tenaga - kos_tenaga_tembakan)
	_masa_rehat = 0.0
	_kemas_kini_status()
	# Kilat muncung dan bunyi tembakan datang sekali sahaja daripada siaran
	# ship_shot server (termasuk kepada penembak), supaya tiada kesan berganda.
	return true
