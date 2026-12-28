extends StaticBody2D

## Kilang angkasa (Space Factory).
##
## Perabot besar 8x8 tile (128 px) yang diletak di angkasa, sama konsep dengan
## panel solar (tidak perlu lantai). Pemain boleh berjalan di dalam dewan ini.
## Konsol di dinding dalam membuka menu kad kapal. Tekan Craft untuk menolak
## bahan dan memunculkan hologram di ruang bina 5x5 di tengah. Pemain mesti
## pergi dekat hologram dan ketuknya untuk mula bina; selepas kerja bina siap,
## kapal sebenar muncul di ruang itu.

const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")
const DialogSahkan := preload("res://scene/ui/DialogSahkan.gd")
const REPAIR := preload("res://scene/level_3/build_system/RepairStruktur.gd")
const PANEL_REPAIR := preload("res://scene/level_3/build_system/PanelRepair.gd")
const UpgradeLombong := preload("res://scene/level_3/build_system/Spaceship/UpgradeLombong.gd")
const UpgradeKapalKecil := preload("res://scene/level_3/build_system/Spaceship/UpgradeKapalKecil.gd")

const TEKSTUR := preload("res://scene/level_3/build_system/SpaceFactory/spac_factory.png")
const TEKSTUR_KAPAL := preload("res://scene/level_3/build_system/Spaceship/spaceship.png")

## Saiz dewan (tile 16 px).
const SAIZ_DEWAN: float = 128.0
const TEBAL_DINDING: float = 16.0
## Ruang bina hologram 5x5 tile.
const SAIZ_RUANG_BINA: float = 80.0
## Jarak sebenar dari PUSAT pemain ke PUSAT konsol supaya skrin menyala (px).
## 16 px lebih kurang satu panjang konsol: pemain mesti hampir menyentuh
## konsol. Nilai lama 34 px terlalu jauh, jadi skrin menyala dari jauh.
const JARAK_NYALA: float = 16.0
## Jarak sebenar dari PUSAT pemain ke PUSAT hologram supaya ketukan hologram
## mula membina (px). Sama dengan jarak nyala konsol.
const JARAK_HOLOGRAM: float = 16.0
## Kotak ketukan hologram dalam ruang tempatan kilang (hologram di (0, 4)).
const KOTAK_HOLOGRAM := Rect2(-18.0, -14.0, 36.0, 36.0)
## Warna kiraan bahan pada kad: hijau bila cukup, merah bila kurang.
const WARNA_CUKUP := Color(0.5, 0.95, 0.62, 1.0)
const WARNA_KURANG := Color(1.0, 0.44, 0.44, 1.0)
const WARNA_MAKLUMAT := Color(0.72, 0.86, 0.95, 1.0)
## Konsol kini sebahagian PNG kilang: monitor kecil pada dinding atas dewan.
## Lukisan PNG (98..158, 28..62) = 60 x 34 px PNG, iaitu 30 x 17 px dalam
## permainan. Tengahnya di sini.
const POSISI_KONSOL := Vector2(0.0, -41.5)
## Kotak ketukan: HANYA kawasan konsol dalam PNG, bukan seluruh dinding.
const KOTAK_KONSOL := Rect2(-15.0, -50.0, 30.0, 17.0)
## Kawasan skrin dalam PNG: dipakai untuk lapisan cahaya bila pemain dekat.
const KOTAK_SKRIN := Rect2(-13.0, -45.5, 26.0, 7.5)
## Susunan lukisan. Lantai di belakang semua, cahaya konsol di hadapannya.
const Z_LANTAI: int = -2
const Z_KONSOL: int = 2
const MASA_BINA: float = 3.0
const SELA_BUNYI_KERJA: float = 0.35
## Saiz panel menu, SAMA dengan panel vault/storage (Storage_Actual.tscn:
## offset -132..132 dan -236..236). Skrin permainan 280 x 480 px, jadi panel
## ini muat pada telefon.
const SAIZ_PANEL := Vector2(264.0, 472.0)
## Ikon popup penerangan upgrade Reinforced Drill (PNG lutsinar 128 x 128).
const IKON_UPGRADE_GERUDI: String = "res://scene/level_3/build_system/icons/upgrade_reinforced_drill.png"
const TEKS_PENERANGAN_UPGRADE: String = "Reinforced Drill strengthens the Mining Ship's drill with a red glow. It damages every enemy around the drill tip: 3 damage every 0.5 seconds in an area attack. It can also mine mob corpses."

## Saiz ikon kad: PNG kapal 128 x 128 dipaparkan 32 px, sama dengan saiz kapal
## dalam permainan (sprite 128 px x skala 0.25).
const SAIZ_IKON_KAPAL: float = 32.0
## Tinggi tetap setiap kad kapal (px). Semua kad sama tinggi walaupun
## bilangan bahan berbeza, jadi susunan tidak berubah bila kad ditukar.
const TINGGI_KAD: float = 68.0
## Saiz ikon bahan pada kad (px).
const SAIZ_IKON_BAHAN: float = 10.0

## Pintu masuk di dinding bawah. Ia melebar automatik bila kapal dekat supaya
## kapal 2x2 boleh masuk dan keluar tanpa tersangkut.
const LEBAR_PINTU_BIASA: float = 72.0
const LEBAR_PINTU_BESAR: float = 96.0
## Jarak kapal ke pintu untuk pintu mula terbuka (px).
const JARAK_PINTU_AUTO: float = 84.0
## Berapa cepat pintu terbuka atau tertutup (0..1 sesaat).
const LAJU_PINTU: float = 1.8

## Senarai blueprint yang pemain ada. Buat masa ini semua tersedia; nanti
## boleh dikunci ikut item blueprint yang dijumpai.
const BLUEPRINT: Array[Dictionary] = [
	{
		"id": "kapal_kecil",
		"nama": "Small Spaceship",
		"penerangan": "Small 2x2 ship. Board it to fly around.",
		"tekstur": "res://scene/level_3/build_system/Spaceship/spaceship.png",
		"scene": "res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn",
		"kos": [
			{
				"id": "item_0009", "nama": "Steel", "diperlukan": 25,
				"ikon": "res://scene/Item/0009Steel/Image_steel.png",
				"scene_path": "res://scene/Item/0009Steel/Steel.tscn",
			},
			{
				"id": "item_0003", "nama": "Raw Silica", "diperlukan": 10,
				"ikon": "res://scene/Item/0003RawSilica/Image_495.png",
				"scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn",
			},
		],
	},
	{
		"id": "kapal_lombong",
		"nama": "Mining Ship",
		"penerangan": "Small 2x2 mining ship. No weapons; the Mining Tool mines meteorites.",
		"tekstur": "res://scene/level_3/build_system/Spaceship/mining_ship.png",
		"scene": "res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn",
		"kos": [
			{
				"id": "item_0009", "nama": "Steel", "diperlukan": 20,
				"ikon": "res://scene/Item/0009Steel/Image_steel.png",
				"scene_path": "res://scene/Item/0009Steel/Steel.tscn",
			},
			{
				"id": "item_0003", "nama": "Raw Silica", "diperlukan": 12,
				"ikon": "res://scene/Item/0003RawSilica/Image_495.png",
				"scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn",
			},
			{
				"id": "item_0002", "nama": "Meteorite Ice", "diperlukan": 4,
				"ikon": "res://scene/Item/0002MeteoriteIce/Image_393.png",
				"scene_path": "res://scene/Item/0002MeteoriteIce/MeteoriteIce.tscn",
			},
		],
	},
]

## Bahan yang boleh dipakai untuk baiki kapal di kilang. Susunan sama dengan
## kad resipi: dua bahan pertama di lajur kiri, bahan ketiga di lajur kanan.
const BAHAN_REPAIR: Array[Dictionary] = [
	{"id": "item_0009", "nama": "Steel", "ikon": "res://scene/Item/0009Steel/Image_steel.png"},
	{"id": "item_0003", "nama": "Raw Silica", "ikon": "res://scene/Item/0003RawSilica/Image_495.png"},
	{"id": "item_0002", "nama": "Meteorite Ice", "ikon": "res://scene/Item/0002MeteoriteIce/Image_393.png"},
]

## Upgrade gerudi Mining Ship: nama dan kos bahan. Kad Upgrade guna susunan
## bahan yang sama seperti kad Repair (dua lajur, 68 px, tiada kotak).
const NAMA_UPGRADE: String = "Reinforced Drill"
const KOS_UPGRADE: Array[Dictionary] = [
	{"id": "item_0009", "nama": "Steel", "ikon": "res://scene/Item/0009Steel/Image_steel.png", "diperlukan": 10},
	{"id": "item_0003", "nama": "Raw Silica", "ikon": "res://scene/Item/0003RawSilica/Image_495.png", "diperlukan": 6},
	{"id": "item_0002", "nama": "Meteorite Ice", "ikon": "res://scene/Item/0002MeteoriteIce/Image_393.png", "diperlukan": 2},
]

## Semua upgrade Mining Ship dalam tab Upgrade. Setiap satu ada Level 1..10.
## Kad disusun menegak dalam halaman (bukan scroll); setiap kad tunjuk level
## semasa dan kos untuk naik ke level seterusnya.
const UPGRADE: Array[Dictionary] = [
	{
		"id": "gerudi",
		"nama": NAMA_UPGRADE,
		"ikon": UpgradeLombong.IKON_GERUDI,
		"teks": TEKS_PENERANGAN_UPGRADE,
		"kos": KOS_UPGRADE,
	},
	{
		"id": "efisien_tenaga",
		"nama": "Efficient Energy",
		"ikon": UpgradeLombong.IKON_EFISIEN,
		"teks": "Efficient Energy reduces the Mining Ship's energy use while moving. Each level saves more energy, so the ship can fly longer on a full energy bar.",
		"kos": [
			{"id": "item_0009", "nama": "Steel", "ikon": "res://scene/Item/0009Steel/Image_steel.png", "diperlukan": 8},
			{"id": "item_0003", "nama": "Raw Silica", "ikon": "res://scene/Item/0003RawSilica/Image_495.png", "diperlukan": 8},
			{"id": "item_0002", "nama": "Meteorite Ice", "ikon": "res://scene/Item/0002MeteoriteIce/Image_393.png", "diperlukan": 2},
		],
	},
	{
		"id": "reinforced_hull",
		"nama": "Reinforced Hull",
		"ikon": UpgradeLombong.IKON_HULL,
		"teks": "Reinforced Hull adds 25 max HP per level to the Mining Ship and restores its HP to the new maximum.",
		"kos": [
			{"id": "item_0009", "nama": "Steel", "ikon": "res://scene/Item/0009Steel/Image_steel.png", "diperlukan": 12},
			{"id": "item_0003", "nama": "Raw Silica", "ikon": "res://scene/Item/0003RawSilica/Image_495.png", "diperlukan": 4},
			{"id": "item_0002", "nama": "Meteorite Ice", "ikon": "res://scene/Item/0002MeteoriteIce/Image_393.png", "diperlukan": 3},
		],
	},
	{
		"id": "harvest_module",
		"nama": "Harvest Module",
		"ikon": UpgradeLombong.IKON_HARVEST,
		"teks": "Harvest Module increases mining yield by 25% per level. Every mined object and mob corpse gives more drops over time.",
		"kos": [
			{"id": "item_0009", "nama": "Steel", "ikon": "res://scene/Item/0009Steel/Image_steel.png", "diperlukan": 10},
			{"id": "item_0003", "nama": "Raw Silica", "ikon": "res://scene/Item/0003RawSilica/Image_495.png", "diperlukan": 8},
			{"id": "item_0002", "nama": "Meteorite Ice", "ikon": "res://scene/Item/0002MeteoriteIce/Image_393.png", "diperlukan": 4},
		],
	},
	{
		"id": "power_drill",
		"nama": "Power Drill",
		"ikon": UpgradeLombong.IKON_POWER,
		"teks": "Power Drill adds 2 damage to every drill hit on mobs per level. The area attack still hits every mob around the drill tip.",
		"kos": [
			{"id": "item_0009", "nama": "Steel", "ikon": "res://scene/Item/0009Steel/Image_steel.png", "diperlukan": 12},
			{"id": "item_0003", "nama": "Raw Silica", "ikon": "res://scene/Item/0003RawSilica/Image_495.png", "diperlukan": 10},
			{"id": "item_0002", "nama": "Meteorite Ice", "ikon": "res://scene/Item/0002MeteoriteIce/Image_393.png", "diperlukan": 4},
		],
	},
]
## Halaman kad Upgrade: 4 kad setiap halaman (4 x 68 px + 3 x 3 px = 281 px).
## Lima upgrade = 2 halaman (1/2, 2/2), tiada scroll dan tiada kad terpotong.
const KAD_UPGRADE_SEHALAMAN: int = 4
const TINGGI_HALAMAN_UPGRADE: float = 281.0
## Warna latar pejal popup (warna panel game, tanpa lutsinar dan tanpa border).
const WARNA_LATAR_POPUP := Color(0.043, 0.11, 0.165, 1.0)

var player_dekat: bool = false
## Konsol sedang menyala (pemain dalam JARAK_NYALA).
var menyala: bool = false
var masa_ketikan_terakhir: float = 0.0
const SELA_MASA_MINIMUM: float = 0.2

var _lapis: CanvasLayer = null
var _menu: PanelContainer = null
## Blueprint yang sedang dipilih pada kad (0 = kapal kecil, 1 = kapal lombong).
var _indeks_bp: int = 0
## Tab aktif: 0 = Build (dua kad kapal), 1 = Repair, 2 = Upgrade.
var _tab_semasa: int = 0
## Butang tab di bahagian atas panel.
var _butang_tab: Array[Button] = []
## Kad tab Repair: {panel, ikon, nama, status, bahan}.
var _kad_repair: Dictionary = {}
## Kad tab Upgrade pilihan pertama (Reinforced Drill): {panel, ikon, nama,
## status, bahan}. Kekal untuk keserasian ujian sedia ada.
var _kad_upgrade: Dictionary = {}
## Semua kad upgrade dalam tab Upgrade, ikut susunan UPGRADE.
var _kad_upgrade_senarai: Array[Dictionary] = []
## Indeks upgrade yang dipilih (0 = Reinforced Drill).
var _indeks_upgrade: int = 0
var _kad_upgrade_terpilih: bool = false
## Bekas kad upgrade untuk halaman semasa (bukan ScrollContainer).
var _bekas_upgrade: VBoxContainer = null
## Header kapal (ikon + nama Mining Ship) di atas kad pertama tab Upgrade.
var _kepala_upgrade: HBoxContainer = null
## Kawalan halaman kad upgrade: < [1/2] > di tengah.
var _kawalan_halaman_upgrade: HBoxContainer = null
var _butang_halaman_upgrade_sebelum: Button = null
var _butang_halaman_upgrade_seterusnya: Button = null
var _label_halaman_upgrade: Label = null
var _halaman_upgrade: int = 0
## Popup penerangan upgrade (di atas panel Space Factory).
var _popup_upgrade: Control = null
var _butang_tutup_popup: Button = null
var _popup_tajuk: Label = null
var _popup_ikon: TextureRect = null
var _popup_teks: Label = null
var _popup_teks_level: Label = null
var _popup_pengesahan: Control = null
var _pengesahan_tajuk: Label = null
var _pengesahan_level: Label = null
var _pengesahan_kos: Label = null
var _butang_sah_pengesahan: Button = null
var _butang_batal_pengesahan: Button = null
## Kawalan popup penerangan diabaikan sementara sehingga sentuhan baharu bermula.
var _popup_penerangan_terkunci: bool = false
var _popup_penerangan_kunci: Array = []
## Kapal tunggal yang dikesan di dalam kilang (null bila tiada atau lebih 1).
var _kapal_repair: Node2D = null
## Mining Ship tunggal di dalam kilang yang boleh di-upgrade (null bila tiada).
var _kapal_upgrade: Node2D = null
## Small Spaceship milik pemain di dalam kilang (4 cabang upgrade). Diutamakan
## jika kapal kecil dan Mining Ship kedua-duanya berada dalam kilang.
var _kapal_kecil_upgrade: Node2D = null
## Mod tab Upgrade aktif: "lombong" (Mining Ship), "kecil" (Small Spaceship)
## atau "" (tiada kapal boleh di-upgrade).
var _mod_upgrade: String = ""
## Semua kad upgrade Small Spaceship dalam tab Upgrade (4 kad, 1 halaman).
var _kad_upgrade_kecil_senarai: Array[Dictionary] = []
var _kad_upgrade_kecil: Dictionary = {}
var _ikon_kepala_upgrade: TextureRect = null
var _nama_kepala_upgrade: Label = null
## Blueprint yang sudah dibayar dan sedang menunggu hologram/bina.
var _bp_hologram: int = 0
## Satu entri bagi setiap kad kapal: {panel, ikon, nama, status, bahan}.
## Setiap kad mempunyai senarai bahan sendiri; tiada kad dibina semula.
var _kad_senarai: Array[Dictionary] = []
var _butang_craft: Button = null
var _butang_batal: Button = null
var _bar: ProgressBar = null
## Hologram sudah dibayar (bahan ditolak) dan menunggu pemain ketuk.
var _hologram_aktif: bool = false
var _membina: bool = false
var _kemajuan: float = 0.0
var _masa_bunyi: float = 0.0
var _hologram: Sprite2D = null
var _masa_hologram: float = 0.0
## Teks "Tap to build" di atas hologram; kelihatan hanya bila pemain dekat.
var _label_tap: Label = null
## Mesej ringkas di bawah skrin (contoh "A ship is already in the factory").
var _pesan: Label = null
## Kotak latar mesej ringkas supaya teks kekal jelas di atas panel besar.
var _kotak_pesan: PanelContainer = null
var _gen_pesan: int = 0
var _cache_ikon: Dictionary = {}
## Konsol: Area2D untuk ketukan dan zon jarak. Lukisannya dari PNG kilang.
var _konsol: Area2D = null
## Lapisan warna di atas kawasan skrin dalam PNG; menyala bila pemain dekat.
var _cahaya: Polygon2D = null
## Sinar lembut di sekeliling skrin (gradien dijana dalam kod).
var _sinar: Sprite2D = null
var _panel_repair = null
## Dua keping dinding bawah di kiri dan kanan pintu.
var _dinding_bawah: Array[CollisionShape2D] = []
## 0 = pintu biasa (28 px), 1 = pintu terbuka luas (96 px).
var _bukaan_pintu: float = 0.0
## Halangan fizik pintu: aktif bila kilang sudah ada satu kapal, jadi kapal
## kedua (jenis apa pun) tidak boleh masuk. Kapal penghuni dan pemain diberi
## pengecualian perlanggaran supaya mereka tetap boleh keluar/masuk.
var _halangan_pintu: StaticBody2D = null
var _bentuk_halangan_pintu: CollisionShape2D = null
var _badan_dikecualikan: Dictionary = {}
## Masa terakhir mesej "Only one ship..." dipaparkan (ms), untuk elak spam.
var _masa_mesej_penuh: int = -100000
## Kapal yang berada di zon amaran pintu pada bingkai fizik lepas.
var _kapal_pintu_penuh_sebelum: Dictionary = {}
## Amaran satu kapal sudah dipaparkan untuk cubaan semasa (elak pesanan
## server berulang melekatkan amaran yang sama).
var _amaran_penuh_berlaku: bool = false
## Keadaan pemain tempatan pada bingkai lepas untuk kesan keluar/masuk kapal.
var _ada_pemain_sebelum: bool = false
var _dalam_kenderaan_sebelum: bool = false
const JARAK_MESEJ_PINTU_PENUH: float = 56.0
const MESEJ_KILANG_PENUH: String = "Only one ship can be inside the Space Factory."
## Jarak pemain dari pusat kilang untuk padam amaran serta-merta.
const JARAK_PADAM_MESEJ_PEMAIN: float = SAIZ_DEWAN * 0.5 + 120.0
## Kapal yang diberi pengecualian kekal melintasi pintu sehingga pusatnya
## keluar dari kotak dewan yang dikembangkan sebanyak ini (px).
const JARAK_KELUAR_PINTU: float = 24.0

func _ready() -> void:
	add_to_group("SpaceFactory")
	collision_layer = 2
	collision_mask = 0
	_bina_rupa()
	_bina_menu()
	_bina_panel_repair()
	if Sfx != null and Sfx.has_method("pasang_klik_craft"):
		Sfx.pasang_klik_craft(_lapis)
	set_process(false)
	set_physics_process(true)

# ----------------------------------------------------------
# RUPA: sprite dewan, dinding dan konsol
# ----------------------------------------------------------
func _bina_rupa() -> void:
	var sprite := Sprite2D.new()
	sprite.name = "Sprite2D"
	sprite.texture = TEKSTUR
	sprite.scale = Vector2(0.5, 0.5)
	# Scene ini y_sort_enabled: anak dengan Y lebih kecil dilukis dahulu.
	# Lantai (Y=0) dulu menutup konsol (Y=-30). z_index kecil memaksa lantai
	# di belakang semua lukisan lain dalam dewan.
	sprite.z_index = Z_LANTAI
	add_child(sprite)

	# Dinding perimeter 1 tile. Dinding bawah dibahagi dua supaya ada pintu
	# masuk 28 px di tengah. Tiada dinding penuh di bawah: kalau ada, pemain
	# tidak boleh masuk ke dalam dewan.
	var separuh: float = SAIZ_DEWAN * 0.5
	var lebar_pintu: float = LEBAR_PINTU_BIASA
	var lebar_bawah: float = separuh - lebar_pintu * 0.5
	var dinding := [
		Vector2(SAIZ_DEWAN, TEBAL_DINDING),
		Vector2(TEBAL_DINDING, SAIZ_DEWAN),
		Vector2(TEBAL_DINDING, SAIZ_DEWAN),
		Vector2(lebar_bawah, TEBAL_DINDING),
		Vector2(lebar_bawah, TEBAL_DINDING),
	]
	var posisi := [
		Vector2(0.0, -separuh + TEBAL_DINDING * 0.5),
		Vector2(-separuh + TEBAL_DINDING * 0.5, 0.0),
		Vector2(separuh - TEBAL_DINDING * 0.5, 0.0),
		Vector2(-(lebar_pintu * 0.5 + lebar_bawah * 0.5), separuh - TEBAL_DINDING * 0.5),
		Vector2(lebar_pintu * 0.5 + lebar_bawah * 0.5, separuh - TEBAL_DINDING * 0.5),
	]
	for i in dinding.size():
		var bentuk := CollisionShape2D.new()
		var segi := RectangleShape2D.new()
		segi.size = dinding[i]
		bentuk.shape = segi
		bentuk.position = posisi[i]
		add_child(bentuk)
		# Dua keping dinding bawah (indeks 3 dan 4) ialah daun pintu.
		if i >= 3:
			_dinding_bawah.append(bentuk)

	# Halangan pintu berasingan (badan fizik sendiri) supaya pengecualian
	# perlanggaran hanya membuka pintu untuk kapal penghuni dan pemain, bukan
	# menembusi dinding kilang. Lapisan 2 sama dengan dinding; kapal memakai
	# mask MASK_GERAK yang termasuk lapisan ini (SP dan MP).
	_halangan_pintu = StaticBody2D.new()
	_halangan_pintu.name = "HalanganPintu"
	_halangan_pintu.collision_layer = 2
	_halangan_pintu.collision_mask = 0
	_bentuk_halangan_pintu = CollisionShape2D.new()
	_bentuk_halangan_pintu.name = "BentukHalanganPintu"
	var segi_halangan := RectangleShape2D.new()
	segi_halangan.size = Vector2(LEBAR_PINTU_BESAR + TEBAL_DINDING * 2.0, TEBAL_DINDING + 8.0)
	_bentuk_halangan_pintu.shape = segi_halangan
	_bentuk_halangan_pintu.position = Vector2(0.0, separuh - TEBAL_DINDING * 0.5)
	_bentuk_halangan_pintu.disabled = true
	_halangan_pintu.add_child(_bentuk_halangan_pintu)
	add_child(_halangan_pintu)

	# Zon larangan bina dan spawn: SELURUH ruang dalam dewan, termasuk ruang
	# tempat kapal duduk. Ia Area2D penanda sahaja (layer 6), tiada badan fizik
	# pejal, jadi pemain dan kapal masih boleh masuk dan keluar ikut pintu.
	# Saiz 96x96 = dewan 128 px tolak dinding 16 px di setiap sisi.
	var saiz_dalam: float = SAIZ_DEWAN - TEBAL_DINDING * 2.0
	ZonBinaan.cipta_segi(self, "ZonBinaan", Vector2(saiz_dalam, saiz_dalam))

	# Konsol: lukisannya sudah ada dalam PNG kilang, jadi di sini hanya kawasan
	# ketukan (Area2D tanpa collision: layer 0 dan mask 0, tidak menyekat
	# pemain, tembakan, mob, dron atau meteorit) dan lapisan cahaya skrin.
	_konsol = Area2D.new()
	_konsol.name = "Konsol"
	_konsol.position = POSISI_KONSOL
	_konsol.collision_layer = 0
	_konsol.collision_mask = 0
	_konsol.input_pickable = true
	var bentuk_k := CollisionShape2D.new()
	var segi_k := RectangleShape2D.new()
	segi_k.size = KOTAK_KONSOL.size
	bentuk_k.shape = segi_k
	_konsol.add_child(bentuk_k)

	# Skrin menyala: satu lapisan warna di atas kawasan skrin dalam PNG.
	# Tiada PNG baharu; lapisan ini hanya muncul bila pemain dekat.
	_cahaya = Polygon2D.new()
	_cahaya.name = "SkrinMenyala"
	_cahaya.polygon = PackedVector2Array([
		KOTAK_SKRIN.position,
		Vector2(KOTAK_SKRIN.end.x, KOTAK_SKRIN.position.y),
		KOTAK_SKRIN.end,
		Vector2(KOTAK_SKRIN.position.x, KOTAK_SKRIN.end.y),
	])
	_cahaya.color = Color(0.45, 0.92, 1.0, 0.6)
	_cahaya.z_index = Z_KONSOL
	_cahaya.visible = false
	add_child(_cahaya)

	# Sinar lembut di sekeliling skrin (gradien dijana dalam kod, tiada PNG).
	var gradien := Gradient.new()
	gradien.set_color(0, Color(0.4, 0.9, 1.0, 0.35))
	gradien.set_color(1, Color(0.4, 0.9, 1.0, 0.0))
	var tex_cahaya := GradientTexture2D.new()
	tex_cahaya.gradient = gradien
	tex_cahaya.fill = GradientTexture2D.FILL_RADIAL
	tex_cahaya.fill_from = Vector2(0.5, 0.5)
	tex_cahaya.fill_to = Vector2(1.0, 0.5)
	tex_cahaya.width = 64
	tex_cahaya.height = 64
	_sinar = Sprite2D.new()
	_sinar.name = "SinarKonsol"
	_sinar.texture = tex_cahaya
	_sinar.position = KOTAK_SKRIN.get_center()
	_sinar.scale = Vector2(0.7, 0.42)
	_sinar.z_index = Z_KONSOL - 1
	_sinar.visible = false
	add_child(_sinar)

	add_child(_konsol)

	# Hologram kapal di ruang bina 5x5.
	_hologram = Sprite2D.new()
	_hologram.name = "HologramKapal"
	_hologram.texture = TEKSTUR_KAPAL
	_hologram.scale = Vector2(0.25, 0.25)
	_hologram.position = Vector2(0.0, 4.0)
	_hologram.modulate = Color(0.35, 0.9, 1.0, 0.55)
	_hologram.visible = false
	add_child(_hologram)

	# Bar kemajuan bina diletak di dunia (di atas hologram), bukan dalam menu,
	# supaya ia kelihatan selepas menu konsol ditutup.
	_bar = ProgressBar.new()
	_bar.name = "BarBina"
	_bar.max_value = 1.0
	_bar.value = 0.0
	_bar.position = Vector2(-30.0, -18.0)
	_bar.size = Vector2(60.0, 5.0)
	_bar.custom_minimum_size = Vector2(60.0, 5.0)
	_bar.z_index = 6
	_bar.visible = false
	TemaPerabot.pasang(_bar)
	add_child(_bar)

	# Petunjuk kecil di atas hologram: hanya muncul bila pemain dalam
	# JARAK_HOLOGRAM dari pusat hologram.
	_label_tap = Label.new()
	_label_tap.name = "PetunjukHologram"
	_label_tap.text = "Tap to build"
	_label_tap.position = Vector2(-26.0, -30.0)
	_label_tap.size = Vector2(52.0, 9.0)
	_label_tap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_tap.add_theme_font_size_override("font_size", 6)
	_label_tap.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0, 1.0))
	_label_tap.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.1, 1.0))
	_label_tap.add_theme_constant_override("outline_size", 2)
	_label_tap.z_index = 6
	_label_tap.visible = false
	add_child(_label_tap)

# ----------------------------------------------------------
# PINTU AUTO: lebar bila kapal dekat
# ----------------------------------------------------------
func _physics_process(delta: float) -> void:
	_kemas_kini_pesan()
	_kemas_kini_halangan_kapal()
	_kemas_kini_pintu(delta)
	_kemas_kini_nyala()
	_kemas_kini_hologram()
	if _menu != null and _menu.visible:
		_segarkan_menu()

## Halangan satu kapal: pintu kilang ditutup secara fizik bila ada kapal di
## dalam dewan. Kapal di dalam (penghuni) dan pemain diberi pengecualian supaya
## mereka boleh keluar/masuk; kapal lain berhenti pada pintu dan diberi mesej.
func _kemas_kini_halangan_kapal() -> void:
	if _halangan_pintu == null or _bentuk_halangan_pintu == null:
		return
	var separuh: float = SAIZ_DEWAN * 0.5
	var tengah: Vector2 = to_global(Vector2.ZERO)
	var kotak_dewan := Rect2(tengah - Vector2(separuh, separuh), Vector2(SAIZ_DEWAN, SAIZ_DEWAN))
	var kotak_keluar := kotak_dewan.grow(JARAK_KELUAR_PINTU)
	var dalam: Array = []
	var semua: Array = []
	for kapal in get_tree().get_nodes_in_group("Spaceship"):
		if not is_instance_valid(kapal) or not (kapal is Node2D):
			continue
		if (kapal as Node).is_queued_for_deletion():
			continue
		semua.append(kapal)
		if kotak_dewan.has_point((kapal as Node2D).global_position):
			dalam.append(kapal)
	var diduduki: bool = not dalam.is_empty()
	_bentuk_halangan_pintu.set_deferred("disabled", not diduduki)

	# Senarai badan yang perlu dikecualikan daripada halangan pintu.
	var perlu: Dictionary = {}
	for pemain in get_tree().get_nodes_in_group("Player"):
		if is_instance_valid(pemain) and pemain is PhysicsBody2D:
			perlu[pemain.get_instance_id()] = pemain
	for kapal in dalam:
		perlu[(kapal as Node).get_instance_id()] = kapal
	# Kekalkan pengecualian kapal yang sedang keluar sehingga ia benar-benar
	# melepasi pintu, supaya tidak tersangkut pada badan halangan.
	for id in _badan_dikecualikan.keys():
		var badan = _badan_dikecualikan[id]
		if not is_instance_valid(badan) or not (badan is PhysicsBody2D):
			continue
		if badan is Node2D and kotak_keluar.has_point((badan as Node2D).global_position):
			if (badan as Node).is_in_group("Spaceship"):
				perlu[id] = badan
	for id in _badan_dikecualikan.keys():
		if perlu.has(id):
			continue
		var lama = _badan_dikecualikan[id]
		if is_instance_valid(lama) and lama is PhysicsBody2D:
			_halangan_pintu.remove_collision_exception_with(lama)
			(lama as PhysicsBody2D).remove_collision_exception_with(_halangan_pintu)
		_badan_dikecualikan.erase(id)
	for id in perlu.keys():
		if _badan_dikecualikan.has(id):
			continue
		var badan: PhysicsBody2D = perlu[id]
		_halangan_pintu.add_collision_exception_with(badan)
		badan.add_collision_exception_with(_halangan_pintu)
		_badan_dikecualikan[id] = badan

	if not diduduki:
		if not _kapal_pintu_penuh_sebelum.is_empty():
			_kapal_pintu_penuh_sebelum = {}
			_amaran_penuh_berlaku = false
		return
	var pusat_pintu: Vector2 = to_global(Vector2(0.0, separuh - TEBAL_DINDING * 0.5))
	var dekat_pintu: Dictionary = {}
	for kapal in semua:
		if dalam.has(kapal):
			continue
		if (kapal as Node2D).global_position.distance_to(pusat_pintu) <= JARAK_MESEJ_PINTU_PENUH:
			var id_kapal: int = (kapal as Node).get_instance_id()
			dekat_pintu[id_kapal] = true
			if not _kapal_pintu_penuh_sebelum.has(id_kapal) or not _amaran_penuh_berlaku:
				_beritahu_kilang_penuh()
	if dekat_pintu.is_empty() and not _kapal_pintu_penuh_sebelum.is_empty():
		_amaran_penuh_berlaku = false
	_kapal_pintu_penuh_sebelum = dekat_pintu

func _beritahu_kilang_penuh() -> void:
	if not _papar_amaran_kilang_penuh():
		return
	_masa_mesej_penuh = Time.get_ticks_msec()
	_amaran_penuh_berlaku = true

func _papar_amaran_kilang_penuh() -> bool:
	if _pesan == null:
		return false
	var pemain := _pemain_tempatan()
	if pemain != null and global_position.distance_to(pemain.global_position) > JARAK_PADAM_MESEJ_PEMAIN:
		return false
	if _ada_ui_dunia_terbuka():
		return false
	_mesej(MESEJ_KILANG_PENUH)
	return true

## Kemas amaran: padam bila pemain jauh, tukar keadaan kenderaan, atau bila
## panel UI dunia (contoh Player Inventory) dibuka.
func _kemas_kini_pesan() -> void:
	var pemain := _pemain_tempatan()
	if pemain == null:
		if _ada_pemain_sebelum:
			_bersihkan_mesej()
		_ada_pemain_sebelum = false
		return
	var dalam: bool = _dalam_kenderaan(pemain)
	if _ada_pemain_sebelum and dalam != _dalam_kenderaan_sebelum:
		_bersihkan_mesej()
	_ada_pemain_sebelum = true
	_dalam_kenderaan_sebelum = dalam
	if global_position.distance_to(pemain.global_position) > JARAK_PADAM_MESEJ_PEMAIN:
		_bersihkan_mesej()
		if _kapal_pintu_penuh_sebelum.is_empty():
			_amaran_penuh_berlaku = false
	if _ada_ui_dunia_terbuka():
		_bersihkan_mesej()

func _pemain_tempatan() -> Node2D:
	var pertama: Node2D = null
	for p in get_tree().get_nodes_in_group("Player"):
		if not is_instance_valid(p) or not (p is Node2D):
			continue
		if bool(p.get_meta("local", false)):
			return p as Node2D
		if pertama == null:
			pertama = p as Node2D
	return pertama

func _dalam_kenderaan(pemain: Node2D) -> bool:
	return pemain.is_in_group("DalamKapal") or bool(pemain.get_meta("dalam_kapal", false))

func _ada_ui_dunia_terbuka() -> bool:
	for nod in get_tree().get_nodes_in_group("UI_Dunia"):
		if is_instance_valid(nod) and nod is CanvasItem and (nod as CanvasItem).is_visible_in_tree():
			return true
	return false

func _bersihkan_mesej() -> void:
	_gen_pesan += 1
	if _pesan != null:
		_pesan.text = ""
	if _kotak_pesan != null:
		_kotak_pesan.visible = false

## Petunjuk "Tap to build" hanya kelihatan bila hologram aktif dan pemain
## dalam JARAK_HOLOGRAM dari pusat hologram.
func _kemas_kini_hologram() -> void:
	if _label_tap == null:
		return
	_label_tap.visible = _hologram_aktif and _jarak_hologram() <= JARAK_HOLOGRAM

## Jarak sebenar (px) dari pemain terdekat ke pusat konsol, diukur setiap
## bingkai fizik. INF bila tiada pemain dalam scene.
func _jarak_pemain() -> float:
	var pusat: Vector2 = to_global(POSISI_KONSOL)
	var jarak: float = INF
	for pemain in get_tree().get_nodes_in_group("Player"):
		if pemain is Node2D and is_instance_valid(pemain):
			jarak = minf(jarak, (pemain as Node2D).global_position.distance_to(pusat))
	return jarak

## Jarak sebenar (px) dari pemain terdekat ke pusat hologram, diukur setiap
## bingkai fizik. INF bila tiada pemain dalam scene.
func _jarak_hologram() -> float:
	var pusat: Vector2 = to_global(Vector2(0.0, 4.0))
	var jarak: float = INF
	for pemain in get_tree().get_nodes_in_group("Player"):
		if pemain is Node2D and is_instance_valid(pemain):
			jarak = minf(jarak, (pemain as Node2D).global_position.distance_to(pusat))
	return jarak

## Adakah sudah ada kapal lain di dalam kawasan kilang atau dalam mana-mana
## zon binaan? Semakan ini menghalang dua kapal bertindih di ruang bina.
func _ada_kapal_dalam_kilang() -> bool:
	var separuh: float = SAIZ_DEWAN * 0.5
	var tengah: Vector2 = to_global(Vector2.ZERO)
	var kotak := Rect2(tengah - Vector2(separuh, separuh), Vector2(SAIZ_DEWAN, SAIZ_DEWAN))
	var dunia: World2D = get_world_2d()
	for kapal in get_tree().get_nodes_in_group("Spaceship"):
		if not is_instance_valid(kapal) or not (kapal is Node2D):
			continue
		var titik: Vector2 = (kapal as Node2D).global_position
		if kotak.has_point(titik):
			return true
		if ZonBinaan.titik_dalam_zon(dunia, titik):
			return true
	return false

## Konsol menyala bila pemain BERJALAN KAKI dekat konsol (jarak <= JARAK_NYALA).
## Semasa pemain menaiki kapal, konsol tidak menyala walaupun pemain dekat.
## Bila jauh atau dalam kapal, skrin dan sinar dipadam (visible = false).
func _kemas_kini_nyala() -> void:
	var dekat: bool = KetukanDunia.pemain_berjalan_kaki(self) \
		and _jarak_pemain() <= JARAK_NYALA
	menyala = dekat
	if _cahaya != null:
		_cahaya.visible = dekat
	if _sinar != null:
		_sinar.visible = dekat

func _ialah_pemain(badan: Node) -> bool:
	if badan == null or not is_instance_valid(badan):
		return false
	return badan.is_in_group("Player") or badan.name == "Player"

## Pintu bawah melebar bila kapal hampir, dan mengecil semula bila kapal jauh.
func _kemas_kini_pintu(delta: float) -> void:
	if _dinding_bawah.is_empty():
		return
	var sasaran: float = 1.0 if _kapal_dekat_pintu() else 0.0
	_bukaan_pintu = move_toward(_bukaan_pintu, sasaran, LAJU_PINTU * delta)
	var lebar_pintu: float = lerpf(LEBAR_PINTU_BIASA, LEBAR_PINTU_BESAR, _bukaan_pintu)
	var separuh: float = SAIZ_DEWAN * 0.5
	var lebar_bawah: float = separuh - lebar_pintu * 0.5
	var jarak_pusat: float = lebar_pintu * 0.5 + lebar_bawah * 0.5
	for i in _dinding_bawah.size():
		var bentuk := _dinding_bawah[i]
		if not is_instance_valid(bentuk):
			continue
		var segi := bentuk.shape as RectangleShape2D
		if segi == null:
			continue
		# set_deferred supaya perubahan bentuk selamat semasa fizik.
		segi.set_deferred("size", Vector2(lebar_bawah, TEBAL_DINDING))
		bentuk.set_deferred("position", Vector2(-jarak_pusat if i == 0 else jarak_pusat,
			separuh - TEBAL_DINDING * 0.5))

## Kapal dalam jarak pintu bawah?
func _kapal_dekat_pintu() -> bool:
	var pusat: Vector2 = to_global(Vector2(0.0, SAIZ_DEWAN * 0.5 - TEBAL_DINDING * 0.5))
	for kapal in get_tree().get_nodes_in_group("Spaceship"):
		if kapal is Node2D and is_instance_valid(kapal):
			if kapal.global_position.distance_to(pusat) <= JARAK_PINTU_AUTO:
				return true
	return false

# ----------------------------------------------------------
# MENU KONSOL
# ----------------------------------------------------------
func _bina_menu() -> void:
	_lapis = CanvasLayer.new()
	_lapis.name = "CanvasLayer"
	_lapis.layer = 10
	add_child(_lapis)

	_menu = PanelContainer.new()
	_menu.name = "MenuUI"
	# Saiz dan kedudukan panel vault: tengah skrin, 264 x 472 px.
	_menu.custom_minimum_size = SAIZ_PANEL
	_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_menu.offset_left = -SAIZ_PANEL.x * 0.5
	_menu.offset_top = -SAIZ_PANEL.y * 0.5
	_menu.offset_right = SAIZ_PANEL.x * 0.5
	_menu.offset_bottom = SAIZ_PANEL.y * 0.5
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu.visible = false
	_lapis.add_child(_menu)
	TemaPerabot.pasang(_menu)

	var susun := VBoxContainer.new()
	susun.name = "VBoxContainer"
	susun.add_theme_constant_override("separation", 3)
	_menu.add_child(susun)

	var tajuk := Label.new()
	tajuk.name = "Tajuk"
	tajuk.text = "SPACE FACTORY"
	tajuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tajuk.add_theme_font_size_override("font_size", 20)
	tajuk.add_theme_color_override("font_color", Color(0.72, 0.97, 1.0, 1.0))
	susun.add_child(tajuk)

	# Tiga tab: Build, Repair dan Upgrade. Tab Build memaparkan kedua-dua kad
	# kapal (Small Spaceship di atas, Mining Ship di bawah).
	var baris_tab := HBoxContainer.new()
	baris_tab.name = "PilihKapal"
	baris_tab.add_theme_constant_override("separation", 3)
	susun.add_child(baris_tab)
	_butang_tab.clear()
	var nama_tab: Array[String] = ["Build", "Repair", "Upgrade"]
	var nama_nod_tab: Array[String] = ["PilihBuild", "PilihRepair", "PilihUpgrade"]
	for i in nama_tab.size():
		var butang_tab := Button.new()
		butang_tab.name = nama_nod_tab[i]
		butang_tab.text = nama_tab[i]
		butang_tab.custom_minimum_size = Vector2(0.0, 20.0)
		butang_tab.add_theme_font_size_override("font_size", 8)
		butang_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		butang_tab.pressed.connect(_pilih_tab.bind(i))
		_gaya_butang_utama(butang_tab)
		baris_tab.add_child(butang_tab)
		_butang_tab.append(butang_tab)

	# Kad setiap blueprint, kad Repair dan kad Upgrade (satu paparan ikut tab).
	for i in BLUEPRINT.size():
		_bina_kad(susun, i)
	_bina_kad_repair(susun)
	_bina_kad_upgrade(susun)

	# Batal hologram: pulangkan bahan yang sudah dibayar pada langkah Craft.
	_butang_batal = Button.new()
	_butang_batal.name = "ButangBatal"
	_butang_batal.text = "Cancel hologram"
	_butang_batal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_butang_batal.add_theme_font_size_override("font_size", 10)
	_butang_batal.custom_minimum_size = Vector2(0.0, 24.0)
	_butang_batal.visible = false
	_butang_batal.pressed.connect(_batal_hologram)
	susun.add_child(_butang_batal)

	# Pengisi menghulur supaya baris halaman Upgrade, butang Craft dan baris
	# Close/Demolish sentiasa di dasar panel, sama seperti panel vault.
	var pengisi := Control.new()
	pengisi.name = "Pengisi"
	pengisi.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pengisi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	susun.add_child(pengisi)

	# Kawalan halaman < [1/2] > untuk kad Upgrade, di tengah dan TEPAT di atas
	# butang Upgrade (hanya kelihatan dalam tab Upgrade bila ada Mining Ship).
	_bina_kawalan_halaman_upgrade(susun)

	# Butang Craft lebar satu baris penuh, TEPAT di atas baris Close/Demolish.
	# Ia hanya menolak bahan dan memunculkan hologram; kapal dibina kemudian
	# dengan ketukan pada hologram.
	_butang_craft = Button.new()
	_butang_craft.name = "ButangCraft"
	_butang_craft.text = "Craft"
	_butang_craft.disabled = true
	_butang_craft.custom_minimum_size = Vector2(0.0, 22.0)
	_butang_craft.add_theme_font_size_override("font_size", 10)
	_butang_craft.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_butang_craft.pressed.connect(_on_butang_utama)
	_gaya_butang_utama(_butang_craft)
	susun.add_child(_butang_craft)

	var baris := HBoxContainer.new()
	baris.name = "BarisButang"
	baris.add_theme_constant_override("separation", 4)
	susun.add_child(baris)

	var tutup := Button.new()
	tutup.name = "ButangTutup"
	tutup.text = "Close"
	tutup.custom_minimum_size = Vector2(0.0, 30.0)
	tutup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tutup.pressed.connect(_tutup_menu)
	baris.add_child(tutup)

	var demolish := Button.new()
	demolish.name = "ButangDemolish"
	demolish.text = "Demolish"
	demolish.custom_minimum_size = Vector2(0.0, 30.0)
	demolish.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	demolish.pressed.connect(_on_demolish)
	baris.add_child(demolish)

	# Mesej ringkas (contoh "A ship is already in the factory"). Panel menu
	# kini menutup hampir seluruh skrin, jadi mesej diletak dalam kotak gelap
	# di tengah skrin sebagai toast, bukan di bawah skrin.
	_kotak_pesan = PanelContainer.new()
	_kotak_pesan.name = "KotakMesej"
	_kotak_pesan.set_anchors_preset(Control.PRESET_CENTER)
	_kotak_pesan.offset_left = -120.0
	_kotak_pesan.offset_right = 120.0
	_kotak_pesan.offset_top = 86.0
	_kotak_pesan.offset_bottom = 114.0
	_kotak_pesan.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_kotak_pesan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gaya_pesan := StyleBoxFlat.new()
	gaya_pesan.bg_color = Color(0.02, 0.06, 0.1, 0.92)
	gaya_pesan.border_color = Color(1.0, 0.6, 0.45, 0.8)
	gaya_pesan.set_border_width_all(1)
	gaya_pesan.set_corner_radius_all(4)
	gaya_pesan.set_content_margin_all(4.0)
	_kotak_pesan.add_theme_stylebox_override("panel", gaya_pesan)
	_kotak_pesan.visible = false
	_lapis.add_child(_kotak_pesan)

	_bina_popup_upgrade()
	_bina_popup_pengesahan_upgrade()

	_pesan = Label.new()
	_pesan.name = "Mesej"
	_pesan.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pesan.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pesan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pesan.add_theme_font_size_override("font_size", 10)
	_pesan.add_theme_color_override("font_color", Color(1.0, 0.75, 0.55, 1.0))
	_pesan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kotak_pesan.add_child(_pesan)

	if Sfx != null and Sfx.has_method("pasang_klik_craft"):
		Sfx.pasang_klik_craft(_lapis)

## Bina satu kad kapal: ikon, nama, status dan senarai bahan dalam jadual
## dua lajur (lajur kiri dan kanan sama lebar, jarak sela tetap). Kad
## tanpa kotak dan tanpa latar, sama gaya kad resipi smelter.
func _bina_kad(susun: VBoxContainer, indeks: int) -> void:
	var bp: Dictionary = BLUEPRINT[indeks]
	var kad := PanelContainer.new()
	kad.name = "KadKapal%d" % indeks
	kad.add_theme_stylebox_override("panel", _gaya_kad())
	kad.custom_minimum_size = Vector2(0.0, TINGGI_KAD)
	kad.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	kad.mouse_filter = Control.MOUSE_FILTER_STOP
	kad.gui_input.connect(_on_kad_input.bind(indeks))
	susun.add_child(kad)

	var isi_kad := VBoxContainer.new()
	isi_kad.name = "KandunganKad"
	isi_kad.add_theme_constant_override("separation", 2)
	isi_kad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kad.add_child(isi_kad)

	var baris_atas := HBoxContainer.new()
	baris_atas.name = "BarisAtas"
	baris_atas.custom_minimum_size = Vector2(0.0, SAIZ_IKON_KAPAL)
	baris_atas.add_theme_constant_override("separation", 4)
	baris_atas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	isi_kad.add_child(baris_atas)

	# Ikon guna PNG kapal sebenar yang sama dengan sprite dalam permainan.
	var ikon_kapal := TextureRect.new()
	ikon_kapal.name = "IkonKapal"
	ikon_kapal.texture = _muat_ikon(str(bp["tekstur"]))
	ikon_kapal.custom_minimum_size = Vector2(SAIZ_IKON_KAPAL, SAIZ_IKON_KAPAL)
	ikon_kapal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ikon_kapal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ikon_kapal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ikon_kapal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ikon_kapal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris_atas.add_child(ikon_kapal)

	var label_nama := Label.new()
	label_nama.name = "NamaKapal"
	label_nama.text = str(bp["nama"])
	label_nama.add_theme_font_size_override("font_size", 10)
	label_nama.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label_nama.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label_nama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_nama.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris_atas.add_child(label_nama)

	var label_status := Label.new()
	label_status.name = "StatusKad"
	label_status.add_theme_font_size_override("font_size", 8)
	label_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris_atas.add_child(label_status)

	# Jadual bahan dua lajur. Setiap lajur sama lebar (EXPAND_FILL) dengan
	# jarak sela tetap 8 px. Dua bahan pertama sentiasa di lajur KIRI bertindih
	# atas-bawah (baris 1 dan baris 2). Lajur kanan kosong selagi kad hanya
	# ada dua bahan; bahan ketiga dan seterusnya masuk lajur kanan.
	var jadual := HBoxContainer.new()
	jadual.name = "JadualBahan"
	jadual.add_theme_constant_override("separation", 8)
	jadual.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jadual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	isi_kad.add_child(jadual)

	var lajur: Array[VBoxContainer] = []
	for k in 2:
		var kolum := VBoxContainer.new()
		kolum.name = "LajurKiri" if k == 0 else "LajurKanan"
		kolum.add_theme_constant_override("separation", 2)
		kolum.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kolum.size_flags_stretch_ratio = 1.0
		kolum.mouse_filter = Control.MOUSE_FILTER_IGNORE
		jadual.add_child(kolum)
		lajur.append(kolum)

	var baris_bahan: Array[Dictionary] = []
	var kos: Array = bp["kos"]
	for j in kos.size():
		var data: Dictionary = kos[j]
		var baris := HBoxContainer.new()
		baris.name = "Bahan" + str(data["nama"]).replace(" ", "")
		baris.add_theme_constant_override("separation", 3)
		baris.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lajur_ke: int = 0 if j < 2 else 1
		lajur[lajur_ke].add_child(baris)

		var ikon_bahan := TextureRect.new()
		ikon_bahan.custom_minimum_size = Vector2(SAIZ_IKON_BAHAN, SAIZ_IKON_BAHAN)
		ikon_bahan.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ikon_bahan.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ikon_bahan.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ikon_bahan.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ikon_bahan.texture = _muat_ikon(str(data.get("ikon", "")))
		ikon_bahan.mouse_filter = Control.MOUSE_FILTER_IGNORE
		baris.add_child(ikon_bahan)

		var label_bahan := Label.new()
		label_bahan.name = "LabelBahan"
		label_bahan.add_theme_font_size_override("font_size", 8)
		label_bahan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label_bahan.mouse_filter = Control.MOUSE_FILTER_IGNORE
		baris.add_child(label_bahan)

		baris_bahan.append({
			"label": label_bahan,
			"id": str(data["id"]),
			"nama": str(data["nama"]),
			"perlu": int(data["diperlukan"]),
		})

	_kad_senarai.append({
		"panel": kad,
		"ikon": ikon_kapal,
		"nama": label_nama,
		"status": label_status,
		"bahan": baris_bahan,
	})


## Bina kad tab Repair: ikon, nama kapal, status dan kos repair ikut HP hilang.
## Gaya sama dengan kad resipi (68 px, tiada kotak/border/latar).
func _bina_kad_repair(susun: VBoxContainer) -> void:
	_kad_repair = _bina_kad_kos(susun, "KadRepair")


## Bina kad tab Upgrade: semua upgrade Mining Ship dalam halaman (4 kad
## setiap halaman) dengan kawalan halaman < [1/2] > di tengah. Tiada
## ScrollContainer, tiada drag dan tiada kad terpotong.
func _bina_kad_upgrade(susun: VBoxContainer) -> void:
	var bekas := VBoxContainer.new()
	bekas.name = "SenaraiUpgrade"
	bekas.add_theme_constant_override("separation", 3)
	bekas.custom_minimum_size = Vector2(0.0, TINGGI_HALAMAN_UPGRADE)
	bekas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bekas.mouse_filter = Control.MOUSE_FILTER_STOP
	bekas.visible = false
	susun.add_child(bekas)
	_bekas_upgrade = bekas
	bekas.gui_input.connect(_on_upgrade_kawasan_input)

	# Header kapal di atas kad pertama: ikon Mining Ship dan nama kapal. Header
	# ini kekal kelihatan walaupun semua kad disembunyikan semasa popup dibuka.
	var kepala := HBoxContainer.new()
	kepala.name = "KepalaKapalUpgrade"
	kepala.alignment = BoxContainer.ALIGNMENT_CENTER
	kepala.add_theme_constant_override("separation", 4)
	kepala.custom_minimum_size = Vector2(0.0, 24.0)
	kepala.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bekas.add_child(kepala)
	_kepala_upgrade = kepala

	var ikon_kepala := TextureRect.new()
	ikon_kepala.name = "IkonKapalUpgrade"
	ikon_kepala.texture = _muat_ikon("res://scene/level_3/build_system/Spaceship/mining_ship.png")
	ikon_kepala.custom_minimum_size = Vector2(24.0, 24.0)
	ikon_kepala.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ikon_kepala.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ikon_kepala.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ikon_kepala.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ikon_kepala.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kepala.add_child(ikon_kepala)
	_ikon_kepala_upgrade = ikon_kepala

	var nama_kepala := Label.new()
	nama_kepala.name = "NamaKapalUpgrade"
	nama_kepala.text = "Mining Ship"
	nama_kepala.add_theme_font_size_override("font_size", 10)
	nama_kepala.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nama_kepala.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nama_kepala.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kepala.add_child(nama_kepala)
	_nama_kepala_upgrade = nama_kepala

	_kad_upgrade_senarai.clear()
	_kad_upgrade_kecil_senarai.clear()
	# Kad upgrade dibina dengan satu gelung untuk kedua-dua mod. Perbezaan
	# hanya set id kad (Mining Ship 5 kad; Small Ship 4 kad) dan had level.
	for mod in ["lombong", "kecil"]:
		var senarai: Array = _senarai_kad_upgrade(str(mod))
		for i in _bil_upgrade(str(mod)):
			var id_up: String = _id_upgrade(str(mod), i)
			var nama_nod: String
			if str(mod) == "kecil":
				nama_nod = "KadUpgradeKecil%d" % (i + 1)
			else:
				nama_nod = "KadUpgrade" if i == 0 else "KadUpgrade%d" % (i + 1)
			var kad: Dictionary = _bina_kad_kos(bekas, nama_nod)
			kad["id"] = id_up
			var panel: PanelContainer = kad.get("panel")
			if panel != null:
				panel.mouse_filter = Control.MOUSE_FILTER_STOP
				panel.gui_input.connect(_on_kad_upgrade_mod_input.bind(i, str(mod)))
			var lajur: Array = kad.get("lajur", [])
			if lajur.size() > 1:
				var label_level := Label.new()
				label_level.name = "LabelLevel"
				label_level.text = "Lv 0/%d" % _level_maks_upgrade(str(mod), id_up)
				label_level.add_theme_font_size_override("font_size", 8)
				label_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				label_level.mouse_filter = Control.MOUSE_FILTER_IGNORE
				(lajur[1] as VBoxContainer).add_child(label_level)
				kad["level"] = label_level
			senarai.append(kad)
			if i == 0:
				if str(mod) == "kecil":
					_kad_upgrade_kecil = kad
				else:
					_kad_upgrade = kad


## Kawalan halaman < [1/2] > di tengah, diletak dalam baris VBox utama TEPAT
## di atas butang Upgrade. Baris ini tersembunyi pada tab lain.
func _bina_kawalan_halaman_upgrade(susun: VBoxContainer) -> void:
	var nav := HBoxContainer.new()
	nav.name = "HalamanUpgrade"
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	nav.add_theme_constant_override("separation", 8)
	nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav.custom_minimum_size = Vector2(0.0, 20.0)
	nav.visible = false
	susun.add_child(nav)
	_kawalan_halaman_upgrade = nav

	var sebelum := Button.new()
	sebelum.name = "ButangHalamanSebelumUpgrade"
	sebelum.text = "<"
	sebelum.custom_minimum_size = Vector2(24.0, 18.0)
	sebelum.focus_mode = Control.FOCUS_NONE
	sebelum.add_theme_font_size_override("font_size", 9)
	sebelum.pressed.connect(_on_halaman_upgrade_sebelum)
	nav.add_child(sebelum)
	_butang_halaman_upgrade_sebelum = sebelum

	var label_hal := Label.new()
	label_hal.name = "LabelHalamanUpgrade"
	label_hal.text = "1/%d" % _jumlah_halaman_upgrade()
	label_hal.add_theme_font_size_override("font_size", 9)
	label_hal.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label_hal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav.add_child(label_hal)
	_label_halaman_upgrade = label_hal

	var seterusnya := Button.new()
	seterusnya.name = "ButangHalamanSeterusnyaUpgrade"
	seterusnya.text = ">"
	seterusnya.custom_minimum_size = Vector2(24.0, 18.0)
	seterusnya.focus_mode = Control.FOCUS_NONE
	seterusnya.add_theme_font_size_override("font_size", 9)
	seterusnya.pressed.connect(_on_halaman_upgrade_seterusnya)
	nav.add_child(seterusnya)
	_butang_halaman_upgrade_seterusnya = seterusnya


## Bilangan halaman kad upgrade (5 kad, 4 setiap halaman = 2 halaman).
func _jumlah_halaman_upgrade() -> int:
	return maxi(1, int(ceil(float(UPGRADE.size()) / float(KAD_UPGRADE_SEHALAMAN))))


func _on_halaman_upgrade_sebelum() -> void:
	_tukar_halaman_upgrade(-1)


func _on_halaman_upgrade_seterusnya() -> void:
	_tukar_halaman_upgrade(1)


## Tukar halaman kad upgrade. Kad pertama pada halaman baharu jadi pilihan.
func _tukar_halaman_upgrade(langkah: int) -> void:
	var baharu: int = clampi(_halaman_upgrade + langkah, 0, _jumlah_halaman_upgrade() - 1)
	if baharu == _halaman_upgrade:
		return
	_halaman_upgrade = baharu
	var mula: int = _halaman_upgrade * KAD_UPGRADE_SEHALAMAN
	_indeks_upgrade = clampi(mula, 0, UPGRADE.size() - 1)
	_kad_upgrade_terpilih = false
	_segarkan_menu()


## Ada popup upgrade (penerangan atau pengesahan) sedang dibuka?
func _ada_popup_upgrade() -> bool:
	return (_popup_upgrade != null and _popup_upgrade.visible) \
		or (_popup_pengesahan != null and _popup_pengesahan.visible)


## Papar hanya kad pada halaman semasa; kawalan halaman di tengah. Tiada
## kad terpotong kerana 4 kad setiap halaman muat penuh dalam bekas 281 px.
## Bila popup upgrade dibuka, SEMUA kad disembunyikan; hanya header kapal
## (ikon + nama Mining Ship) kekal kelihatan di belakang popup.
func _kemas_halaman_upgrade() -> void:
	var ada_kapal: bool = _kapal_upgrade != null and _tab_semasa == 2
	var ada_lombong: bool = ada_kapal and _mod_upgrade == "lombong"
	var popup_terbuka: bool = _ada_popup_upgrade()
	var jumlah_hal: int = _jumlah_halaman_upgrade() if _mod_upgrade == "lombong" else 1
	_halaman_upgrade = clampi(_halaman_upgrade, 0, jumlah_hal - 1)
	for mod in ["lombong", "kecil"]:
		var aktif: bool = ada_kapal and _mod_upgrade == str(mod)
		var senarai: Array = _senarai_kad_upgrade(str(mod))
		for i in senarai.size():
			var panel: Control = senarai[i].get("panel")
			if panel == null:
				continue
			var halaman_ok: bool = str(mod) == "kecil" \
				or int(i / KAD_UPGRADE_SEHALAMAN) == _halaman_upgrade
			panel.visible = aktif and not popup_terbuka and halaman_ok
	if _bekas_upgrade != null:
		_bekas_upgrade.visible = ada_kapal
	if _kepala_upgrade != null:
		_kepala_upgrade.visible = ada_kapal
	if _kawalan_halaman_upgrade != null:
		_kawalan_halaman_upgrade.visible = ada_lombong and _jumlah_halaman_upgrade() > 1
	if _label_halaman_upgrade != null:
		_label_halaman_upgrade.text = "%d/%d" % [_halaman_upgrade + 1, _jumlah_halaman_upgrade()]
	if _butang_halaman_upgrade_sebelum != null:
		_butang_halaman_upgrade_sebelum.disabled = _halaman_upgrade <= 0
	if _butang_halaman_upgrade_seterusnya != null:
		_butang_halaman_upgrade_seterusnya.disabled = _halaman_upgrade >= _jumlah_halaman_upgrade() - 1


## Kunci kawalan popup penerangan supaya sentuhan pembuka kad tidak menekan
## butang Close. Kunci dilepas bila sentuhan baharu bermula (lihat _input).
func _kunci_popup_penerangan() -> void:
	if _popup_upgrade == null:
		return
	_lepas_kunci_popup_penerangan()
	_popup_penerangan_terkunci = true
	_kumpul_kunci_popup(_popup_upgrade, _popup_penerangan_kunci)


func _kumpul_kunci_popup(nod: Node, simpan: Array) -> void:
	for anak in nod.get_children():
		if anak is Control:
			var kawalan := anak as Control
			simpan.append([kawalan, kawalan.mouse_filter])
			kawalan.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_kumpul_kunci_popup(anak, simpan)


func _lepas_kunci_popup_penerangan() -> void:
	if not _popup_penerangan_terkunci and _popup_penerangan_kunci.is_empty():
		return
	_popup_penerangan_terkunci = false
	for item in _popup_penerangan_kunci:
		var kawalan: Control = item[0]
		if is_instance_valid(kawalan):
			kawalan.mouse_filter = item[1]
	_popup_penerangan_kunci.clear()


## Benar bila event ini sentuhan/tetikus baharu yang menekan (bukan tetikus
## tiruan daripada sentuhan yang sama).
func _sentuh_baharu_popup(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		var sentuhan := event as InputEventScreenTouch
		return sentuhan.pressed and sentuhan.index == 0
	if event is InputEventMouseButton:
		var klik := event as InputEventMouseButton
		return klik.pressed and klik.button_index == MOUSE_BUTTON_LEFT \
			and klik.device != InputEvent.DEVICE_ID_EMULATION
	return false


## Popup penerangan upgrade: tajuk, ikon di kiri, teks di kanan, butang Close.
## Latar belakang PEJAL (warna panel game, alpha 1.0) tanpa border atau bingkai,
## jadi kad dan tulisan panel di belakang tidak kelihatan menembusi popup.
## Saiz 244 x 210 px supaya muat skrin telefon 280 x 480 tanpa terkeluar.
func _bina_popup_upgrade() -> void:
	var popup := Control.new()
	popup.name = "PopupUpgrade"
	popup.theme = TemaPerabot.bina_tema()
	popup.custom_minimum_size = Vector2(244.0, 0.0)
	popup.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	popup.offset_left = -122.0
	popup.offset_right = 122.0
	popup.offset_top = -105.0
	popup.offset_bottom = 105.0
	popup.grow_horizontal = Control.GROW_DIRECTION_BOTH
	popup.grow_vertical = Control.GROW_DIRECTION_BOTH
	popup.mouse_filter = Control.MOUSE_FILTER_STOP
	popup.visible = false
	_popup_upgrade = popup
	_lapis.add_child(_popup_upgrade)

	# Latar pejal tanpa border: menutup penuh kawasan popup supaya kandungan
	# panel Space Factory di belakang tidak menembusi teks penerangan.
	var latar := ColorRect.new()
	latar.name = "LatarPopup"
	latar.color = WARNA_LATAR_POPUP
	latar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	latar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.add_child(latar)

	# Margin 8 px sama seperti margin kandungan panel asal supaya susun atur
	# kandungan tidak berubah.
	var margin := MarginContainer.new()
	margin.name = "MarginPopup"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.add_child(margin)

	var susun := VBoxContainer.new()
	susun.name = "KandunganPopup"
	susun.add_theme_constant_override("separation", 6)
	margin.add_child(susun)

	var up_awal: Dictionary = UPGRADE[0]

	var tajuk := Label.new()
	tajuk.name = "TajukPopup"
	tajuk.text = str(up_awal["nama"])
	tajuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tajuk.add_theme_font_size_override("font_size", 14)
	tajuk.add_theme_color_override("font_color", Color(0.72, 0.97, 1.0, 1.0))
	susun.add_child(tajuk)
	_popup_tajuk = tajuk

	var baris := HBoxContainer.new()
	baris.name = "BarisPenerangan"
	baris.add_theme_constant_override("separation", 8)
	baris.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	susun.add_child(baris)

	var ikon := TextureRect.new()
	ikon.name = "IkonUpgrade"
	ikon.texture = _muat_ikon(str(up_awal["ikon"]))
	ikon.custom_minimum_size = Vector2(64.0, 64.0)
	ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ikon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ikon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	ikon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris.add_child(ikon)
	_popup_ikon = ikon

	var teks := Label.new()
	teks.name = "TeksPenerangan"
	teks.text = str(up_awal["teks"])
	teks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	teks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	teks.size_flags_vertical = Control.SIZE_EXPAND_FILL
	teks.add_theme_font_size_override("font_size", 9)
	teks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris.add_child(teks)
	_popup_teks = teks

	# Teks kesan level semasa dan level seterusnya (bahasa Inggeris).
	var teks_level := Label.new()
	teks_level.name = "TeksLevelPopup"
	teks_level.text = ""
	teks_level.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	teks_level.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	teks_level.add_theme_font_size_override("font_size", 9)
	teks_level.add_theme_color_override("font_color", Color(0.62, 0.9, 1.0, 1.0))
	teks_level.mouse_filter = Control.MOUSE_FILTER_IGNORE
	susun.add_child(teks_level)
	_popup_teks_level = teks_level

	_butang_tutup_popup = Button.new()
	_butang_tutup_popup.name = "ButangTutupPopup"
	_butang_tutup_popup.text = "Close"
	_butang_tutup_popup.custom_minimum_size = Vector2(0.0, 26.0)
	_butang_tutup_popup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_butang_tutup_popup.add_theme_font_size_override("font_size", 10)
	_butang_tutup_popup.pressed.connect(_tutup_popup_upgrade)
	susun.add_child(_butang_tutup_popup)


## Popup pengesahan sebelum upgrade: nama upgrade, level semasa -> level
## seterusnya dan senarai kos bahan. Gaya sama macam popup penerangan: latar
## pejal tanpa border, teks bahasa Inggeris, dua butang Upgrade dan Cancel.
func _bina_popup_pengesahan_upgrade() -> void:
	var popup := Control.new()
	popup.name = "PopupPengesahanUpgrade"
	popup.theme = TemaPerabot.bina_tema()
	popup.custom_minimum_size = Vector2(244.0, 0.0)
	popup.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	popup.offset_left = -122.0
	popup.offset_right = 122.0
	popup.offset_top = -82.0
	popup.offset_bottom = 82.0
	popup.grow_horizontal = Control.GROW_DIRECTION_BOTH
	popup.grow_vertical = Control.GROW_DIRECTION_BOTH
	popup.mouse_filter = Control.MOUSE_FILTER_STOP
	popup.visible = false
	_popup_pengesahan = popup
	_lapis.add_child(popup)

	var latar := ColorRect.new()
	latar.name = "LatarPopupPengesahan"
	latar.color = WARNA_LATAR_POPUP
	latar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	latar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.add_child(latar)

	var margin := MarginContainer.new()
	margin.name = "MarginPengesahan"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.add_child(margin)

	var susun := VBoxContainer.new()
	susun.name = "KandunganPengesahan"
	susun.add_theme_constant_override("separation", 6)
	margin.add_child(susun)

	var tajuk := Label.new()
	tajuk.name = "TajukPengesahan"
	tajuk.text = str(UPGRADE[0]["nama"])
	tajuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tajuk.add_theme_font_size_override("font_size", 14)
	tajuk.add_theme_color_override("font_color", Color(0.72, 0.97, 1.0, 1.0))
	susun.add_child(tajuk)
	_pengesahan_tajuk = tajuk

	var label_level := Label.new()
	label_level.name = "LevelPengesahan"
	label_level.text = ""
	label_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_level.add_theme_font_size_override("font_size", 11)
	label_level.add_theme_color_override("font_color", Color(0.62, 0.9, 1.0, 1.0))
	label_level.mouse_filter = Control.MOUSE_FILTER_IGNORE
	susun.add_child(label_level)
	_pengesahan_level = label_level

	var label_kos := Label.new()
	label_kos.name = "KosPengesahan"
	label_kos.text = ""
	label_kos.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_kos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_kos.size_flags_vertical = Control.SIZE_EXPAND_FILL
	label_kos.add_theme_font_size_override("font_size", 9)
	label_kos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	susun.add_child(label_kos)
	_pengesahan_kos = label_kos

	var baris := HBoxContainer.new()
	baris.name = "BarisButangPengesahan"
	baris.add_theme_constant_override("separation", 6)
	baris.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	susun.add_child(baris)

	_butang_batal_pengesahan = Button.new()
	_butang_batal_pengesahan.name = "ButangBatalPengesahan"
	_butang_batal_pengesahan.text = "Cancel"
	_butang_batal_pengesahan.custom_minimum_size = Vector2(0.0, 26.0)
	_butang_batal_pengesahan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_butang_batal_pengesahan.add_theme_font_size_override("font_size", 10)
	_butang_batal_pengesahan.pressed.connect(_batal_pengesahan_upgrade)
	baris.add_child(_butang_batal_pengesahan)

	_butang_sah_pengesahan = Button.new()
	_butang_sah_pengesahan.name = "ButangSahPengesahan"
	_butang_sah_pengesahan.text = "Upgrade"
	_butang_sah_pengesahan.custom_minimum_size = Vector2(0.0, 26.0)
	_butang_sah_pengesahan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_butang_sah_pengesahan.add_theme_font_size_override("font_size", 10)
	_gaya_butang_utama(_butang_sah_pengesahan)
	_butang_sah_pengesahan.pressed.connect(_sah_pengesahan_upgrade)
	baris.add_child(_butang_sah_pengesahan)


## Level upgrade kapal (0 bila tiada kapal atau belum dimiliki).
func _level_kapal_upgrade(kapal: Node, id: String) -> int:
	if kapal == null or not is_instance_valid(kapal) or not kapal.has_method("level_upgrade"):
		return 0
	return int(kapal.call("level_upgrade", id))


## Semua level upgrade kapal sebagai kamus {id: level}.
func _level_semua_kapal(kapal: Node) -> Dictionary:
	var hasil: Dictionary = {}
	for id in UpgradeLombong.ID:
		hasil[id] = _level_kapal_upgrade(kapal, id)
	return hasil


## Kesan satu upgrade pada satu level dalam bahasa Inggeris (untuk popup).
func _kesan_upgrade(id: String, level: int, levels: Dictionary) -> String:
	match id:
		"gerudi":
			if level <= 0:
				return "not owned"
			var dmg: int = UpgradeLombong.damage_gerudi(level, int(levels.get("power_drill", 0)))
			return "%d damage every 0.5 seconds in an area attack; can mine mob corpses" % dmg
		"efisien_tenaga":
			if level <= 0:
				return "not owned"
			return "%d%% less energy while moving" % int(round(UpgradeLombong.tokokan_tenaga(level) * 100.0))
		"reinforced_hull":
			if level <= 0:
				return "not owned"
			return "+%d max HP (%d HP maximum)" % [25 * level, int(round(UpgradeLombong.hp_maks(level)))]
		"harvest_module":
			if level <= 0:
				return "not owned"
			return "+%d%% mining yield" % int(round(UpgradeLombong.peratus_harvest(level) * 100.0))
		"power_drill":
			if level <= 0:
				return "not owned"
			var dmg2: int = UpgradeLombong.damage_gerudi(int(levels.get("gerudi", 0)), level)
			return "+%d drill damage to mobs (%d damage per hit)" % [UpgradeLombong.bonus_power_drill(level), dmg2]
	return ""


## Teks popup: kesan pada level semasa dan kesan pada level seterusnya.
func _teks_level_upgrade(id: String, levels: Dictionary) -> String:
	var arus: int = int(levels.get(id, 0))
	var maks: int = UpgradeLombong.level_maks(id)
	if arus >= maks:
		return "Current (Lv %d/%d): %s.\nNext: maximum level reached." \
			% [arus, maks, _kesan_upgrade(id, arus, levels)]
	var arus_teks: String
	if arus <= 0:
		arus_teks = "Current: not owned."
	else:
		arus_teks = "Current (Lv %d/%d): %s." % [arus, maks, _kesan_upgrade(id, arus, levels)]
	return "%s\nNext (Lv %d/%d): %s." % [arus_teks, arus + 1, maks,
		_kesan_upgrade(id, arus + 1, levels)]


## Kesan satu upgrade bagi mana-mana mod kapal (bahasa Inggeris).
func _kesan_upgrade_umum(mod: String, id: String, level: int, levels: Dictionary) -> String:
	if mod == "kecil":
		return UpgradeKapalKecil.kesan(id, level)
	return _kesan_upgrade(id, level, levels)


## Teks popup: level semasa, kesan level seterusnya dan kos bahan. Satu aliran
## yang sama untuk Mining Ship dan Small Ship; hanya data mod berbeza.
func _teks_level_upgrade_umum(mod: String, id: String, levels: Dictionary) -> String:
	var arus: int = int(levels.get(id, 0))
	var maks: int = _level_maks_upgrade(mod, id)
	var baris: Array[String] = []
	if arus >= maks:
		baris.append("Current (Lv %d/%d): %s." % [arus, maks,
			_kesan_upgrade_umum(mod, id, arus, levels)])
		baris.append("Next: maximum level reached.")
		return "\n".join(baris)
	baris.append("Current (Lv %d/%d): %s." % [arus, maks,
		_kesan_upgrade_umum(mod, id, arus, levels)])
	baris.append("Next (Lv %d/%d): %s." % [arus + 1, maks,
		_kesan_upgrade_umum(mod, id, arus + 1, levels)])
	# Popup Mining Ship tidak memaparkan senarai bahan (kekal susun atur asal).
	if mod != "kecil":
		return "\n".join(baris)
	var kos: Array = _kos_untuk_naik_upgrade(mod, id, arus)
	if not kos.is_empty():
		baris.append("Materials needed:")
		for data in kos:
			var id_item := str(data["id"])
			var ada: int = BahanBinaan.bilangan_tersedia(self, id_item)
			baris.append("%s x %d (you have %d)" % [str(data.get("nama", id_item)),
				int(data["diperlukan"]), ada])
	return "\n".join(baris)


## Isi popup dengan maklumat upgrade ke-indeks dan bukanya di atas panel.
func _buka_popup_upgrade(indeks: int) -> void:
	if _popup_upgrade == null:
		return
	var mod: String = _mod_upgrade if _mod_upgrade == "kecil" else "lombong"
	var i: int = clampi(indeks, 0, _bil_upgrade(mod) - 1)
	var id: String = _id_upgrade(mod, i)
	var up: Dictionary = _data_upgrade(mod, id)
	if _popup_tajuk != null:
		_popup_tajuk.text = str(up.get("nama", ""))
	if _popup_teks != null:
		_popup_teks.text = str(up.get("teks", ""))
	if _popup_ikon != null:
		_popup_ikon.texture = _muat_ikon(str(up.get("ikon", "")))
	if _popup_teks_level != null:
		_popup_teks_level.text = _teks_level_upgrade_umum(mod, id,
			_level_semua_upgrade(mod, _kapal_upgrade))
	_popup_upgrade.visible = true
	_lapis.move_child(_popup_upgrade, -1)
	_kunci_popup_penerangan()
	_kemas_halaman_upgrade()


## Teks popup upgrade Small Spaceship (keserasian ujian/API).
func _teks_level_upgrade_kecil(id_up: String) -> String:
	return _teks_level_upgrade_umum("kecil", id_up,
		_level_semua_upgrade("kecil", _kapal_upgrade))


## Tekan kad upgrade: tap pertama pilih, tap kedua buka popup penerangan.
## Satu aliran untuk semua mod kapal; kad yang diklik menentukan modnya.
func _on_kad_upgrade_kecil_input(event: InputEvent, indeks: int) -> void:
	_on_kad_upgrade_mod_input(event, indeks, "kecil")


func _on_kad_upgrade_input(event: InputEvent, indeks: int) -> void:
	_on_kad_upgrade_mod_input(event, indeks, "lombong")


func _on_kad_upgrade_mod_input(event: InputEvent, indeks: int, mod: String) -> void:
	var klik := event as InputEventMouseButton
	if klik == null or not klik.pressed or klik.button_index != MOUSE_BUTTON_LEFT:
		return
	if _tab_semasa != 2 or _menu == null or not _menu.visible:
		return
	if _mod_upgrade != mod:
		return
	if _popup_upgrade == null or _popup_upgrade.visible:
		return
	if _popup_pengesahan != null and _popup_pengesahan.visible:
		return
	indeks = clampi(indeks, 0, _bil_upgrade(mod) - 1)
	if not _kad_upgrade_terpilih or _indeks_upgrade != indeks:
		_indeks_upgrade = indeks
		_kad_upgrade_terpilih = true
		_segarkan_menu()
		Sfx.mainkan_craft_tekan()
		return
	_buka_popup_upgrade(indeks)
	Sfx.mainkan_craft_tekan()


## Tap di luar kad Upgrade: hilangkan pilihan (highlight) tanpa buka popup.
func _on_upgrade_kawasan_input(event: InputEvent) -> void:
	var klik := event as InputEventMouseButton
	if klik == null or not klik.pressed or klik.button_index != MOUSE_BUTTON_LEFT:
		return
	if _tab_semasa != 2 or not _kad_upgrade_terpilih:
		return
	_kad_upgrade_terpilih = false
	_segarkan_menu()

## Tutup popup penerangan sahaja; panel Space Factory kekal terbuka.
func _tutup_popup_upgrade() -> void:
	if _popup_upgrade != null:
		_popup_upgrade.visible = false
	_lepas_kunci_popup_penerangan()
	_kemas_halaman_upgrade()


## Tekan butang Upgrade: semak semua syarat dahulu, kemudian buka popup
## pengesahan. Tiada bahan ditolak dan tiada level naik di sini. Bila butang
## mati (bahan tak cukup atau Level 10), popup tidak dibuka.
func _minta_pengesahan_upgrade() -> void:
	if _tab_semasa != 2 or _membina or _hologram_aktif:
		return
	var pilih: Dictionary = _kapal_upgrade_semasa()
	if pilih.is_empty():
		_segarkan_menu()
		return
	_mod_upgrade = str(pilih.get("mod", ""))
	_kapal_upgrade = pilih.get("kapal", null) as Node2D
	_kapal_kecil_upgrade = _kapal_upgrade if _mod_upgrade == "kecil" else null
	var id_up: String = _id_upgrade(_mod_upgrade, _indeks_upgrade)
	var level_arus: int = _level_kapal_upgrade(_kapal_upgrade, id_up)
	if level_arus >= _level_maks_upgrade(_mod_upgrade, id_up):
		_segarkan_menu()
		return
	var kos: Array = _kos_untuk_naik_upgrade(_mod_upgrade, id_up, level_arus)
	if kos.is_empty() or not BahanBinaan.cukup_bahan(self, kos):
		_segarkan_menu()
		return
	_buka_popup_pengesahan_upgrade(_data_upgrade(_mod_upgrade, id_up), level_arus, kos)


## Isi dan buka popup pengesahan upgrade di atas semua panel lain.
func _buka_popup_pengesahan_upgrade(up: Dictionary, level_arus: int, kos: Array) -> void:
	if _popup_pengesahan == null:
		return
	if _pengesahan_tajuk != null:
		_pengesahan_tajuk.text = str(up["nama"])
	if _pengesahan_level != null:
		var maks_up: int = _level_maks_upgrade(_mod_upgrade, str(up["id"]))
		_pengesahan_level.text = "Lv %d/%d \u2192 Lv %d/%d" % [level_arus,
			maks_up, level_arus + 1, maks_up]
	if _pengesahan_kos != null:
		var baris: Array[String] = ["Materials to deduct:"]
		for data in kos:
			baris.append("%s x %d" % [str(data["nama"]), int(data["diperlukan"])])
		_pengesahan_kos.text = "\n".join(baris)
	_popup_pengesahan.visible = true
	_lapis.move_child(_popup_pengesahan, -1)
	_kemas_halaman_upgrade()


## Cancel: tutup popup pengesahan, tiada bahan ditolak dan level kekal.
func _batal_pengesahan_upgrade() -> void:
	_tutup_popup_pengesahan_upgrade()


## Upgrade pada popup pengesahan: tutup popup, kemudian tolak bahan dan naik
## level melalui _on_upgrade (yang menyemak syarat sekali lagi).
func _sah_pengesahan_upgrade() -> void:
	_tutup_popup_pengesahan_upgrade()
	_on_upgrade()


func _tutup_popup_pengesahan_upgrade() -> void:
	if _popup_pengesahan != null:
		_popup_pengesahan.visible = false
	_kemas_halaman_upgrade()


## Kad kos generik untuk Repair dan Upgrade: 68 px, tanpa kotak, tiada latar.
func _bina_kad_kos(susun: VBoxContainer, nama_kad: String) -> Dictionary:
	var kad := PanelContainer.new()
	kad.name = nama_kad
	kad.add_theme_stylebox_override("panel", _gaya_kad())
	kad.custom_minimum_size = Vector2(0.0, TINGGI_KAD)
	kad.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	kad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kad.visible = false
	susun.add_child(kad)

	var isi_kad := VBoxContainer.new()
	isi_kad.name = "KandunganKad"
	isi_kad.add_theme_constant_override("separation", 2)
	isi_kad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kad.add_child(isi_kad)

	var baris_atas := HBoxContainer.new()
	baris_atas.name = "BarisAtas"
	baris_atas.custom_minimum_size = Vector2(0.0, SAIZ_IKON_KAPAL)
	baris_atas.add_theme_constant_override("separation", 4)
	baris_atas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	isi_kad.add_child(baris_atas)

	var ikon_kapal := TextureRect.new()
	ikon_kapal.name = "IkonKapal"
	ikon_kapal.custom_minimum_size = Vector2(SAIZ_IKON_KAPAL, SAIZ_IKON_KAPAL)
	ikon_kapal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ikon_kapal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ikon_kapal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ikon_kapal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ikon_kapal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris_atas.add_child(ikon_kapal)

	var label_nama := Label.new()
	label_nama.name = "NamaKapal"
	label_nama.add_theme_font_size_override("font_size", 10)
	label_nama.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label_nama.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label_nama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_nama.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris_atas.add_child(label_nama)

	var label_status := Label.new()
	label_status.name = "StatusKad"
	label_status.add_theme_font_size_override("font_size", 8)
	label_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris_atas.add_child(label_status)

	var jadual := HBoxContainer.new()
	jadual.name = "JadualBahan"
	jadual.add_theme_constant_override("separation", 8)
	jadual.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jadual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	isi_kad.add_child(jadual)

	var lajur: Array[VBoxContainer] = []
	for k in 2:
		var kolum := VBoxContainer.new()
		kolum.name = "LajurKiri" if k == 0 else "LajurKanan"
		kolum.add_theme_constant_override("separation", 2)
		kolum.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kolum.size_flags_stretch_ratio = 1.0
		kolum.mouse_filter = Control.MOUSE_FILTER_IGNORE
		jadual.add_child(kolum)
		lajur.append(kolum)

	var baris_bahan: Array[Dictionary] = []
	for j in BAHAN_REPAIR.size():
		var data: Dictionary = BAHAN_REPAIR[j]
		var baris := HBoxContainer.new()
		baris.name = "Bahan" + str(data["nama"]).replace(" ", "")
		baris.add_theme_constant_override("separation", 3)
		baris.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lajur_ke: int = 0 if j < 2 else 1
		lajur[lajur_ke].add_child(baris)
		baris.visible = false

		var ikon_bahan := TextureRect.new()
		ikon_bahan.name = "IkonBahan"
		ikon_bahan.custom_minimum_size = Vector2(SAIZ_IKON_BAHAN, SAIZ_IKON_BAHAN)
		ikon_bahan.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ikon_bahan.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ikon_bahan.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ikon_bahan.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ikon_bahan.texture = _muat_ikon(str(data.get("ikon", "")))
		ikon_bahan.mouse_filter = Control.MOUSE_FILTER_IGNORE
		baris.add_child(ikon_bahan)

		var label_bahan := Label.new()
		label_bahan.name = "LabelBahan"
		label_bahan.add_theme_font_size_override("font_size", 8)
		label_bahan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label_bahan.mouse_filter = Control.MOUSE_FILTER_IGNORE
		baris.add_child(label_bahan)

		baris_bahan.append({
			"baris": baris,
			"label": label_bahan,
			"id": str(data["id"]),
			"nama": str(data["nama"]),
		})

	return {
		"panel": kad,
		"ikon": ikon_kapal,
		"nama": label_nama,
		"status": label_status,
		"bahan": baris_bahan,
		"lajur": lajur,
	}

## Blueprint yang sedang dipilih pada kad.
func _bp() -> Dictionary:
	return BLUEPRINT[clampi(_indeks_bp, 0, BLUEPRINT.size() - 1)]


## Ketukan pada kad: pilih kapal itu. Craft kemudian guna kapal yang dipilih.
func _on_kad_input(event: InputEvent, indeks: int) -> void:
	var klik := event as InputEventMouseButton
	if klik == null or not klik.pressed or klik.button_index != MOUSE_BUTTON_LEFT:
		return
	_pilih_bp(indeks)


## Pilih tab: 0 = Build, 1 = Repair, 2 = Upgrade.
func _pilih_tab(indeks: int) -> void:
	if indeks < 0 or indeks > 2:
		return
	if indeks == _tab_semasa:
		return
	if _membina or _hologram_aktif:
		return
	_tab_semasa = indeks
	if indeks != 2:
		_kad_upgrade_terpilih = false
	_segarkan_menu()


## Ketuk kad kapal pada tab Build untuk pilih kapal yang akan di-Craft.
func _pilih_bp(indeks: int) -> void:
	if _tab_semasa != 0 or _membina or _hologram_aktif:
		return
	if indeks == _indeks_bp or indeks < 0 or indeks >= BLUEPRINT.size():
		return
	_indeks_bp = indeks
	_segarkan_menu()
	Sfx.mainkan_craft_tekan()


## Titik dunia berada di dalam bangunan kilang?
func ada_di_dalam(titik: Vector2) -> bool:
	var separuh: float = SAIZ_DEWAN * 0.5
	var tengah: Vector2 = to_global(Vector2.ZERO)
	return Rect2(tengah - Vector2(separuh, separuh), Vector2(SAIZ_DEWAN, SAIZ_DEWAN)).has_point(titik)

## Kapal tunggal yang berada di dalam bangunan kilang. Pulangkan null bila
## tiada kapal atau lebih daripada satu kapal (tiada kapal dikesan).
func _kapal_tunggal_dalam_kilang() -> Node2D:
	var separuh: float = SAIZ_DEWAN * 0.5
	var tengah: Vector2 = to_global(Vector2.ZERO)
	var kotak := Rect2(tengah - Vector2(separuh, separuh), Vector2(SAIZ_DEWAN, SAIZ_DEWAN))
	var calon: Node2D = null
	for kapal in get_tree().get_nodes_in_group("Spaceship"):
		if not is_instance_valid(kapal) or not (kapal is Node2D):
			continue
		if (kapal as Node).is_queued_for_deletion():
			continue
		if not kotak.has_point((kapal as Node2D).global_position):
			continue
		if calon != null:
			return null
		calon = kapal as Node2D
	return calon


## Small Spaceship di dalam kilang. Kilang hanya mengenal SATU kapal: bila ada
## lebih daripada satu kapal (jenis apa pun), pulangkan null dan jangan teka
## kapal mana satu. Tiada semakan pemilik: semua pemain boleh membuka kad
## upgrade untuk kapal dalam kilang (sistem pemilik akan ditambah kemudian).
func _kapal_kecil_pemain_dalam_kilang() -> Node2D:
	var tunggal: Node2D = _kapal_tunggal_dalam_kilang()
	if tunggal == null:
		return null
	if not tunggal.has_method("jenis_kapal") \
			or str(tunggal.call("jenis_kapal")) != "kapal_kecil":
		return null
	return tunggal


## Kapal tunggal dalam kilang dan mod upgrade yang sepadan. Pulangkan kamus
## kosong bila tiada kapal, lebih daripada satu kapal, atau kapal bukan jenis
## yang boleh di-upgrade. Semua aliran upgrade menggunakan fungsi ini.
func _kapal_upgrade_semasa() -> Dictionary:
	var kapal: Node2D = _kapal_tunggal_dalam_kilang()
	if kapal == null or not is_instance_valid(kapal):
		return {}
	if not kapal.has_method("jenis_kapal") or not kapal.has_method("naik_level_upgrade"):
		return {}
	var jenis: String = str(kapal.call("jenis_kapal"))
	if jenis == "kapal_lombong":
		return {"mod": "lombong", "kapal": kapal}
	if jenis == "kapal_kecil":
		if _kapal_kecil_pemain_dalam_kilang() != kapal:
			return {}
		return {"mod": "kecil", "kapal": kapal}
	return {}


## Bilangan kad upgrade bagi satu mod kapal.
func _bil_upgrade(mod: String) -> int:
	if mod == "kecil":
		return UpgradeKapalKecil.ID.size()
	return UPGRADE.size()


## Id upgrade pada indeks tertentu bagi mod kapal.
func _id_upgrade(mod: String, indeks: int) -> String:
	if mod == "kecil":
		return UpgradeKapalKecil.ID[clampi(indeks, 0, UpgradeKapalKecil.ID.size() - 1)]
	return str(UPGRADE[clampi(indeks, 0, UPGRADE.size() - 1)]["id"])


## Data paparan upgrade (id, nama, ikon, teks) bagi mod kapal.
func _data_upgrade(mod: String, id: String) -> Dictionary:
	if mod == "kecil":
		return {
			"id": id,
			"nama": UpgradeKapalKecil.nama(id),
			"ikon": UpgradeKapalKecil.ikon(id),
			"teks": UpgradeKapalKecil.teks(id),
		}
	for up in UPGRADE:
		if str(up["id"]) == id:
			return up
	return {}


func _level_maks_upgrade(mod: String, id: String) -> int:
	if mod == "kecil":
		return UpgradeKapalKecil.level_maks(id)
	return UpgradeLombong.level_maks(id)


func _kos_untuk_naik_upgrade(mod: String, id: String, level_semasa: int) -> Array:
	if mod == "kecil":
		return UpgradeKapalKecil.kos_untuk_naik(id, level_semasa)
	return UpgradeLombong.kos_untuk_naik(id, level_semasa)


func _senarai_kad_upgrade(mod: String) -> Array:
	if mod == "kecil":
		return _kad_upgrade_kecil_senarai
	return _kad_upgrade_senarai


func _label_kapal_upgrade(mod: String) -> String:
	return "Small Ship" if mod == "kecil" else "Mining Ship"


## Semua level upgrade bagi mod kapal sebagai kamus {id: level}.
func _level_semua_upgrade(mod: String, kapal: Node) -> Dictionary:
	var hasil: Dictionary = {}
	var senarai_id: Array = UpgradeKapalKecil.ID if mod == "kecil" else UpgradeLombong.ID
	for id in senarai_id:
		hasil[str(id)] = _level_kapal_upgrade(kapal, str(id))
	return hasil


## Indeks blueprint bagi kapal ini (0 = Small Spaceship, 1 = Mining Ship).
func _indeks_kapal(kapal: Node) -> int:
	var jenis: String = ""
	if kapal != null and kapal.has_method("jenis_kapal"):
		jenis = str(kapal.call("jenis_kapal"))
	for i in BLUEPRINT.size():
		if str(BLUEPRINT[i]["id"]) == jenis:
			return i
		if kapal is Node and str(BLUEPRINT[i]["scene"]) == str(kapal.get("scene_file_path")):
			return i
	return 0


## Kos repair kapal: kos bina kapal itu × nisbah HP yang hilang. Setiap bahan
## dibundarkan seperti RepairStruktur: 0.5 atau lebih naik, 0.4 atau kurang
## turun. Kapal penuh HP tiada kos.
func _kos_repair_kapal(kapal: Node) -> Array:
	var hasil: Array = []
	if kapal == null or not is_instance_valid(kapal):
		return hasil
	var maks: float = float(kapal.get("hp_maks"))
	var hp_semasa: float = float(kapal.get("hp"))
	var rosak: bool = bool(kapal.get("_rosak"))
	if maks <= 0.0:
		return hasil
	var nisbah: float = clampf((maks - hp_semasa) / maks, 0.0, 1.0)
	if rosak and hp_semasa <= 0.0:
		nisbah = 1.0
	if nisbah <= 0.0:
		return hasil
	var bp: Dictionary = BLUEPRINT[_indeks_kapal(kapal)]
	for data in bp["kos"]:
		var perlu: int = roundi(float(data["diperlukan"]) * nisbah)
		if perlu <= 0:
			continue
		var salinan: Dictionary = (data as Dictionary).duplicate()
		salinan["diperlukan"] = perlu
		hasil.append(salinan)
	return hasil


# Kad tanpa kotak, tanpa bingkai dan tanpa latar: sama gaya kad resipi
# smelter. Latar panel kelihatan di belakang kad.
func _gaya_kad() -> StyleBoxFlat:
	var gaya := StyleBoxFlat.new()
	gaya.bg_color = Color(0, 0, 0, 0)
	gaya.draw_center = false
	gaya.set_border_width_all(0)
	gaya.set_corner_radius_all(0)
	gaya.set_content_margin_all(3.0)
	return gaya

# Butang Craft biru terang seperti butang Craft smelter.
func _gaya_butang_utama(butang: Button) -> void:
	if butang == null:
		return
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.24, 0.64, 0.8, 1.0)
	normal.border_color = Color(0.72, 0.98, 1, 1)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(5)
	normal.set_content_margin_all(4.0)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.33, 0.78, 0.95, 1.0)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.16, 0.5, 0.65, 1.0)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.09, 0.17, 0.22, 1.0)
	disabled.border_color = Color(0.28, 0.45, 0.53, 0.6)
	var fokus := normal.duplicate() as StyleBoxFlat
	fokus.draw_center = false
	fokus.bg_color = Color(0, 0, 0, 0)
	butang.add_theme_stylebox_override("normal", normal)
	butang.add_theme_stylebox_override("hover", hover)
	butang.add_theme_stylebox_override("pressed", pressed)
	butang.add_theme_stylebox_override("disabled", disabled)
	butang.add_theme_stylebox_override("focus", fokus)
	butang.add_theme_color_override("font_color", Color(0.02, 0.09, 0.13, 1))
	butang.add_theme_color_override("font_hover_color", Color(0.01, 0.05, 0.08, 1))
	butang.add_theme_color_override("font_pressed_color", Color(0.75, 0.95, 1, 1))
	butang.add_theme_color_override("font_disabled_color", Color(0.4, 0.52, 0.6, 1))

# Ikon dimuatkan sekali sahaja dan diguna semula oleh kad dan popup bahan.
func _muat_ikon(laluan: String) -> Texture2D:
	if laluan.is_empty():
		return null
	if _cache_ikon.has(laluan):
		return _cache_ikon[laluan]
	if not ResourceLoader.exists(laluan):
		return null
	var tekstur: Texture2D = load(laluan)
	_cache_ikon[laluan] = tekstur
	return tekstur

func _bina_panel_repair() -> void:
	if _menu == null:
		return
	_panel_repair = PANEL_REPAIR.new()
	_menu.get_child(0).add_child(_panel_repair)
	# Selepas tajuk, baris tab, dua kad kapal dan kad Repair; sebelum butang.
	_menu.get_child(0).move_child(_panel_repair, 5)
	_panel_repair.sediakan(self)

# ----------------------------------------------------------
# INTERAKSI KONSOL
# ----------------------------------------------------------
func _input(event: InputEvent) -> void:
	# Lepas kunci popup penerangan hanya bila sentuhan baharu bermula.
	if _popup_penerangan_terkunci and _sentuh_baharu_popup(event):
		_lepas_kunci_popup_penerangan()
	# Satu laluan input sahaja: sentuhan sebenar atau tetikus sebenar. Tetikus
	# tiruan daripada sentuhan ditolak, jadi satu ketukan tidak menjadi dua.
	var pos := KetukanDunia.posisi_ketukan(event)
	if pos == Vector2.INF:
		return
	# Konsol dan hologram hanya untuk pemain berjalan kaki, bukan dari dalam kapal.
	if not KetukanDunia.pemain_berjalan_kaki(self):
		return
	if _menu != null and _menu.visible:
		return
	var kawalan := get_viewport().gui_get_hovered_control()
	if kawalan != null and kawalan.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return
	# Hologram dahulu: ketukan pada hologram mula membina kapal.
	if _hologram_aktif and KOTAK_HOLOGRAM.has_point(_ke_tempatan(pos)):
		if not KetukanDunia.mula_tindakan():
			return
		_ketuk_hologram()
		get_viewport().set_input_as_handled()
		return
	# Kawasan ketukan HANYA konsol dalam PNG, bukan seluruh dinding.
	if not _tap_konsol(pos):
		return
	# Satu tindakan bagi setiap bingkai.
	if not KetukanDunia.mula_tindakan():
		return
	# Konsol hanya membuka menu bila ia menyala (pemain dekat). Jarak disemak
	# semula di sini, bukan hanya nilai bingkai lepas. Ketukan pada konsol
	# padam tetap ditelan supaya pemain tidak berjalan ke arah konsol.
	if _jarak_pemain() > JARAK_NYALA:
		menyala = false
		if _cahaya != null:
			_cahaya.visible = false
		if _sinar != null:
			_sinar.visible = false
		get_viewport().set_input_as_handled()
		return
	_buka_menu()
	get_viewport().set_input_as_handled()

## Ketukan pada konsol dalam PNG.
func _tap_konsol(pos_skrin: Vector2) -> bool:
	return KOTAK_KONSOL.has_point(_ke_tempatan(pos_skrin))

func _ke_tempatan(pos_skrin: Vector2) -> Vector2:
	return to_local(get_viewport().get_canvas_transform().affine_inverse() * pos_skrin)

func _buka_menu() -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	if _popup_upgrade != null:
		_popup_upgrade.visible = false
	_lepas_kunci_popup_penerangan()
	_tutup_popup_pengesahan_upgrade()
	_kad_upgrade_terpilih = false
	_menu.visible = true
	_segarkan_menu()
	# Sentuhan pembuka tidak boleh terus menekan butang di dalam menu.
	KunciMenuSentuh.kunci(_menu)
	Sfx.mainkan("menu_fabrikasi", -7.0)

func _tutup_menu() -> void:
	if _popup_upgrade != null:
		_popup_upgrade.visible = false
	_lepas_kunci_popup_penerangan()
	_tutup_popup_pengesahan_upgrade()
	_kad_upgrade_terpilih = false
	_menu.visible = false

# ----------------------------------------------------------
# KAD KAPAL: CRAFT, BATAL, DAN KETUKAN HOLOGRAM
# ----------------------------------------------------------
## Segarkan semua kad: kiraan bahan (hijau/merah), status setiap kad,
## tanda kad dipilih, dan butang Craft (hanya untuk kad yang dipilih).
func _segarkan_menu() -> void:
	if _butang_craft == null:
		return
	if _kad_senarai.is_empty():
		return
	# Tab: aktif menyala, lain malap; dikunci semasa hologram menunggu/bina.
	for i in _butang_tab.size():
		var tab: Button = _butang_tab[i]
		if tab == null or not is_instance_valid(tab):
			continue
		tab.disabled = _membina or _hologram_aktif
		tab.modulate = Color.WHITE if i == _tab_semasa else Color(1.0, 1.0, 1.0, 0.55)

	var kurang_pilih: Array[String] = []
	for i in _kad_senarai.size():
		var kad: Dictionary = _kad_senarai[i]
		var panel: PanelContainer = kad["panel"]
		if panel != null:
			panel.visible = _tab_semasa == 0
		var dipilih: bool = i == _indeks_bp
		var label_nama: Label = kad["nama"]
		var ikon: TextureRect = kad["ikon"]
		if label_nama != null:
			label_nama.add_theme_color_override("font_color",
				Color(1.0, 1.0, 1.0, 1.0) if dipilih else Color(1.0, 1.0, 1.0, 0.45))
		if ikon != null:
			ikon.modulate = Color(1.0, 1.0, 1.0, 1.0) if dipilih else Color(1.0, 1.0, 1.0, 0.4)
		var kurang: Array[String] = []
		for baris in kad["bahan"]:
			var ada: int = BahanBinaan.bilangan_tersedia(self, str(baris["id"]))
			var perlu: int = int(baris["perlu"])
			var label: Label = baris["label"]
			if label != null:
				label.text = "%s %d/%d" % [str(baris["nama"]), ada, perlu]
				label.add_theme_color_override("font_color", WARNA_CUKUP if ada >= perlu else WARNA_KURANG)
			if ada < perlu:
				kurang.append("%d %s" % [perlu - ada, str(baris["nama"])])
		if dipilih:
			kurang_pilih = kurang
		var label_status: Label = kad["status"]
		if label_status != null:
			if i == _bp_hologram and _membina:
				label_status.text = "Building..."
				label_status.tooltip_text = "The ship is being built at the hologram."
				label_status.add_theme_color_override("font_color", WARNA_MAKLUMAT)
			elif i == _bp_hologram and _hologram_aktif:
				label_status.text = "Hologram ready"
				label_status.tooltip_text = "Go to the hologram and tap it to build."
				label_status.add_theme_color_override("font_color", WARNA_MAKLUMAT)
			elif kurang.is_empty():
				label_status.text = "Ready"
				label_status.tooltip_text = "Tap Craft to make a hologram."
				label_status.add_theme_color_override("font_color", WARNA_CUKUP)
			else:
				label_status.text = "Not enough materials"
				label_status.tooltip_text = "Need " + ", ".join(kurang)
				label_status.add_theme_color_override("font_color", WARNA_KURANG)

	# Kad Repair: hanya tepat satu kapal di dalam kilang.
	_kapal_repair = _kapal_tunggal_dalam_kilang()
	var kos_repair: Array = []
	var kurang_repair: Array[String] = []
	var kad_r: Dictionary = _kad_repair
	var panel_r: PanelContainer = kad_r.get("panel")
	if panel_r != null:
		panel_r.visible = _tab_semasa == 1 and _kapal_repair != null
	if _kapal_repair != null and not kad_r.is_empty():
		var bp_r: Dictionary = BLUEPRINT[_indeks_kapal(_kapal_repair)]
		var ikon_r: TextureRect = kad_r.get("ikon")
		if ikon_r != null:
			var tekstur_kad: Texture2D = _muat_ikon(str(bp_r["tekstur"]))
			ikon_r.texture = tekstur_kad
		var nama_r: Label = kad_r.get("nama")
		if nama_r != null:
			nama_r.text = str(bp_r["nama"])
		kos_repair = _kos_repair_kapal(_kapal_repair)
		var peta: Dictionary = {}
		for data in kos_repair:
			peta[str(data["id"])] = int(data["diperlukan"])
		for baris in kad_r["bahan"]:
			var row: Control = baris.get("baris")
			var perlu_r: int = int(peta.get(str(baris["id"]), 0))
			if row != null:
				row.visible = perlu_r > 0
			if perlu_r <= 0:
				continue
			var ada_r: int = BahanBinaan.bilangan_tersedia(self, str(baris["id"]))
			var lbl_r: Label = baris["label"]
			if lbl_r != null:
				lbl_r.text = "%s %d/%d" % [str(baris["nama"]), ada_r, perlu_r]
				lbl_r.add_theme_color_override("font_color", WARNA_CUKUP if ada_r >= perlu_r else WARNA_KURANG)
			if ada_r < perlu_r:
				kurang_repair.append("%d %s" % [perlu_r - ada_r, str(baris["nama"])])
		var status_r: Label = kad_r.get("status")
		if status_r != null:
			if kos_repair.is_empty():
				status_r.text = "No repair needed"
				status_r.tooltip_text = "This ship is already at full HP."
				status_r.add_theme_color_override("font_color", WARNA_CUKUP)
			elif kurang_repair.is_empty():
				status_r.text = "Ready"
				status_r.tooltip_text = "Tap Repair to repair this ship."
				status_r.add_theme_color_override("font_color", WARNA_CUKUP)
			else:
				status_r.text = "Not enough materials"
				status_r.tooltip_text = "Need " + ", ".join(kurang_repair)
				status_r.add_theme_color_override("font_color", WARNA_KURANG)

	# Kad Upgrade: satu aliran untuk semua mod. Mod dipilih daripada kapal
	# tunggal dalam kilang; lebih daripada satu kapal bermakna tiada kad.
	var pilih_up: Dictionary = _kapal_upgrade_semasa()
	var mod_baharu: String = str(pilih_up.get("mod", ""))
	var kapal_baharu: Node2D = pilih_up.get("kapal", null) as Node2D
	_kapal_kecil_upgrade = kapal_baharu if mod_baharu == "kecil" else null
	if mod_baharu != _mod_upgrade:
		_mod_upgrade = mod_baharu
		_kad_upgrade_terpilih = false
		_indeks_upgrade = 0
		_halaman_upgrade = 0
	_kapal_upgrade = kapal_baharu
	var kurang_upgrade: Array[String] = []
	var level_pilih: int = 0
	var up_pilih: Dictionary = {}
	if mod_baharu != "" and kapal_baharu != null:
		_indeks_upgrade = clampi(_indeks_upgrade, 0, _bil_upgrade(mod_baharu) - 1)
		var id_pilih: String = _id_upgrade(mod_baharu, _indeks_upgrade)
		up_pilih = _data_upgrade(mod_baharu, id_pilih)
		if _ikon_kepala_upgrade != null:
			var tekstur_kepala: String = str(BLUEPRINT[0]["tekstur"]) if mod_baharu == "kecil" \
				else "res://scene/level_3/build_system/Spaceship/mining_ship.png"
			_ikon_kepala_upgrade.texture = _muat_ikon(tekstur_kepala)
		if _nama_kepala_upgrade != null:
			_nama_kepala_upgrade.text = "Small Spaceship" if mod_baharu == "kecil" else "Mining Ship"
		var levels: Dictionary = _level_semua_upgrade(mod_baharu, kapal_baharu)
		var senarai: Array = _senarai_kad_upgrade(mod_baharu)
		for i in senarai.size():
			var kad_u: Dictionary = senarai[i]
			var id_up: String = _id_upgrade(mod_baharu, i)
			var data_up: Dictionary = _data_upgrade(mod_baharu, id_up)
			var maks_up: int = _level_maks_upgrade(mod_baharu, id_up)
			var level: int = int(levels.get(id_up, 0))
			var ikon_u: TextureRect = kad_u.get("ikon")
			if ikon_u != null:
				var laluan_ikon: String = str(data_up.get("ikon_kad", data_up.get("ikon", "")))
				ikon_u.texture = _muat_ikon(laluan_ikon)
			var nama_u: Label = kad_u.get("nama")
			if nama_u != null:
				nama_u.text = str(data_up.get("nama", id_up))
				nama_u.add_theme_color_override("font_color",
					Color(1.0, 1.0, 1.0, 1.0) if (_kad_upgrade_terpilih and i == _indeks_upgrade) else Color(1.0, 1.0, 1.0, 0.55))
			var label_level: Label = kad_u.get("level")
			if label_level != null:
				label_level.text = "Lv %d/%d" % [level, maks_up]
			var kos_naik: Array = _kos_untuk_naik_upgrade(mod_baharu, id_up, level)
			var peta_u: Dictionary = {}
			for data_u in kos_naik:
				peta_u[str(data_u["id"])] = int(data_u["diperlukan"])
			var kurang_kad: Array[String] = []
			for baris in kad_u["bahan"]:
				var row_u: Control = baris.get("baris")
				var perlu_u: int = int(peta_u.get(str(baris["id"]), 0))
				if row_u != null:
					row_u.visible = perlu_u > 0
				if perlu_u <= 0:
					continue
				var ada_u: int = BahanBinaan.bilangan_tersedia(self, str(baris["id"]))
				var lbl_u: Label = baris["label"]
				if lbl_u != null:
					lbl_u.text = "%s %d/%d" % [str(baris["nama"]), ada_u, perlu_u]
					lbl_u.add_theme_color_override("font_color", WARNA_CUKUP if ada_u >= perlu_u else WARNA_KURANG)
				if ada_u < perlu_u:
					kurang_kad.append("%d %s" % [perlu_u - ada_u, str(baris["nama"])])
			var status_u: Label = kad_u.get("status")
			if status_u != null:
				if level >= maks_up:
					status_u.text = "Max Level"
					status_u.tooltip_text = "%s is at maximum level." % str(data_up.get("nama", id_up))
					status_u.add_theme_color_override("font_color", WARNA_MAKLUMAT)
				elif not kurang_kad.is_empty():
					if level > 0:
						status_u.text = "Upgraded"
						status_u.tooltip_text = "Need %s for the next level." % ", ".join(kurang_kad)
						status_u.add_theme_color_override("font_color", WARNA_CUKUP)
					else:
						status_u.text = "Not enough materials"
						status_u.tooltip_text = "Need " + ", ".join(kurang_kad)
						status_u.add_theme_color_override("font_color", WARNA_KURANG)
				else:
					status_u.text = "Ready"
					status_u.tooltip_text = "Tap Upgrade to reach Lv %d." % mini(level + 1, maks_up)
					status_u.add_theme_color_override("font_color", WARNA_CUKUP)
			if i == _indeks_upgrade:
				kurang_upgrade = kurang_kad
				level_pilih = level
		for mod_lain in ["lombong", "kecil"]:
			if str(mod_lain) == mod_baharu:
				continue
			for kad_l in _senarai_kad_upgrade(str(mod_lain)):
				var panel_l: PanelContainer = kad_l.get("panel")
				if panel_l != null:
					panel_l.visible = false
	else:
		up_pilih = _data_upgrade("lombong", _id_upgrade("lombong", 0))
		for mod_lain in ["lombong", "kecil"]:
			for kad_l in _senarai_kad_upgrade(str(mod_lain)):
				var panel_l: PanelContainer = kad_l.get("panel")
				if panel_l != null:
					panel_l.visible = false
	_kemas_halaman_upgrade()

	if _tab_semasa == 1:
		_butang_craft.text = "Repair"
		var boleh: bool = _kapal_repair != null and not kos_repair.is_empty() \
			and kurang_repair.is_empty() and not (_membina or _hologram_aktif)
		_butang_craft.disabled = not boleh
		if _kapal_repair == null:
			_butang_craft.tooltip_text = "Place exactly one ship inside the factory."
		elif kos_repair.is_empty():
			_butang_craft.tooltip_text = "This ship does not need repair."
		elif not kurang_repair.is_empty():
			_butang_craft.tooltip_text = "Not enough materials"
		else:
			_butang_craft.tooltip_text = ""
	elif _tab_semasa == 2:
		var maks_pilih: int = 0
		if not up_pilih.is_empty():
			if _mod_upgrade == "kecil":
				maks_pilih = UpgradeKapalKecil.level_maks(str(up_pilih["id"]))
			else:
				maks_pilih = UpgradeLombong.level_maks(str(up_pilih["id"]))
		var boleh_u: bool = _kapal_upgrade != null \
				and _kad_upgrade_terpilih \
				and not up_pilih.is_empty() \
				and level_pilih < maks_pilih \
				and kurang_upgrade.is_empty() and not (_membina or _hologram_aktif)
		_butang_craft.disabled = not boleh_u
		_butang_craft.text = "Upgrade"
		if _kapal_upgrade == null:
			_butang_craft.tooltip_text = "Place exactly one ship inside the factory."
		elif level_pilih >= maks_pilih:
			_butang_craft.tooltip_text = "%s is at maximum level." % str(up_pilih["nama"])
		elif not kurang_upgrade.is_empty():
			_butang_craft.tooltip_text = "Not enough materials"
		else:
			_butang_craft.tooltip_text = ""
	else:
		_butang_craft.text = "Craft"
		_butang_craft.disabled = _membina or _hologram_aktif or not kurang_pilih.is_empty()
		_butang_craft.tooltip_text = "" if kurang_pilih.is_empty() else "Not enough materials"
	if _butang_batal != null:
		_butang_batal.visible = _hologram_aktif

## Butang utama di dasar panel: Repair pada tab Repair, Upgrade pada tab
## Upgrade, Craft pada tab Build.
func _on_butang_utama() -> void:
	if _tab_semasa == 1:
		_on_repair()
	elif _tab_semasa == 2:
		_minta_pengesahan_upgrade()
	else:
		_on_craft()

## Repair kapal tunggal yang dikesan di dalam kilang. Tolak bahan, pulihkan
## HP penuh dan PNG normal.
func _on_repair() -> void:
	if _tab_semasa != 1 or _membina or _hologram_aktif:
		return
	_kapal_repair = _kapal_tunggal_dalam_kilang()
	if _kapal_repair == null or not is_instance_valid(_kapal_repair):
		_segarkan_menu()
		return
	if NetworkManager.aktif and not NetworkManager.mod_server and _kapal_repair.has_meta("id_server"):
		NetworkManager.send({"type": "kapal_baiki", "kapal": int(_kapal_repair.get_meta("id_server", 0))})
		_mesej("Ship repaired.")
		_segarkan_menu()
		return
	var kos: Array = _kos_repair_kapal(_kapal_repair)
	if kos.is_empty():
		_segarkan_menu()
		return
	if not BahanBinaan.cukup_bahan(self, kos):
		_segarkan_menu()
		return
	if not BahanBinaan.tolak_bahan(self, kos):
		_segarkan_menu()
		return
	if _kapal_repair.has_method("baiki_penuh"):
		_kapal_repair.call("baiki_penuh")
	else:
		_kapal_repair.set("hp", float(_kapal_repair.get("hp_maks")))
		_kapal_repair.set("_rosak", false)
	Sfx.mainkan_di("baiki_siap", global_position, -3.0)
	_mesej("Ship repaired.")
	_segarkan_menu()

## Adakah kapal ini sudah ada upgrade dengan id ini?
func _kapal_sudah_upgrade(kapal: Node, id: String) -> bool:
	if kapal == null or not kapal.has_method("sudah_upgrade"):
		return false
	return bool(kapal.call("sudah_upgrade", id))


## Upgrade kapal tunggal dalam kilang. Satu aliran untuk Mining Ship dan
## Small Ship: mod menentukan set upgrade, kos dan kesan. SP tolak bahan dan
## naik level pada kapal; MP hantar permintaan ke server untuk pengesahan.
func _on_upgrade() -> void:
	if _tab_semasa != 2 or _membina or _hologram_aktif:
		return
	var pilih: Dictionary = _kapal_upgrade_semasa()
	if pilih.is_empty():
		_segarkan_menu()
		return
	_mod_upgrade = str(pilih.get("mod", ""))
	_kapal_upgrade = pilih.get("kapal", null) as Node2D
	_kapal_kecil_upgrade = _kapal_upgrade if _mod_upgrade == "kecil" else null
	if _kapal_upgrade == null or not is_instance_valid(_kapal_upgrade):
		_segarkan_menu()
		return
	var id_up: String = _id_upgrade(_mod_upgrade, _indeks_upgrade)
	var level_arus: int = _level_kapal_upgrade(_kapal_upgrade, id_up)
	if level_arus >= _level_maks_upgrade(_mod_upgrade, id_up):
		_segarkan_menu()
		return
	var kos: Array = _kos_untuk_naik_upgrade(_mod_upgrade, id_up, level_arus)
	if kos.is_empty() or not BahanBinaan.cukup_bahan(self, kos):
		_segarkan_menu()
		return
	if NetworkManager.aktif and not NetworkManager.mod_server and _kapal_upgrade.has_meta("id_server"):
		NetworkManager.send({"type": "kapal_upgrade", "kapal": int(_kapal_upgrade.get_meta("id_server", 0)),
			"upgrade": id_up})
		_mesej("Upgrading %s..." % _label_kapal_upgrade(_mod_upgrade))
		_segarkan_menu()
		return
	if not BahanBinaan.tolak_bahan(self, kos):
		_segarkan_menu()
		return
	_kapal_upgrade.call("naik_level_upgrade", id_up)
	Sfx.mainkan_di("baiki_siap", _kapal_upgrade.global_position, -4.0)
	_mesej("%s upgraded." % _label_kapal_upgrade(_mod_upgrade))
	_segarkan_menu()


## Nama lama untuk keserasian: kini terus guna aliran upgrade yang sama.
func _on_upgrade_kecil() -> void:
	_on_upgrade()


## Hasil upgrade Small Spaceship daripada server (MP): papar mesej dan
## segarkan kad supaya level serta stat terkini kelihatan.
func terima_hasil_upgrade_kapal(berjaya: bool, mesej: String) -> void:
	if mesej != "":
		_mesej(mesej)
	if berjaya:
		Sfx.mainkan_di("baiki_siap", global_position, -4.0)
	_segarkan_menu()


## Craft: tolak bahan SEKALI sahaja, kemudian munculkan hologram. Kapal belum
## dibina di sini; pemain mesti ketuk hologram itu nanti.
## Klien multiplayer dengan kilang milik server: semua tindakan Craft,
## hologram, bina, repair, upgrade dan roboh disahkan server.
func _mp_klien_factory() -> bool:
	return NetworkManager.aktif and not NetworkManager.mod_server \
		and bool(get_meta("server_spawned", false))

## Terapkan state hologram kilang daripada server (MP).
func pakai_state_factory(data: Dictionary) -> void:
	if not _mp_klien_factory():
		return
	var h = data.get("hologram", {})
	if typeof(h) != TYPE_DICTIONARY:
		h = {}
	var jenis := str(h.get("jenis", ""))
	var aktif := bool(h.get("aktif", false)) and jenis != ""
	var membina := bool(h.get("membina", false)) and aktif
	var kemajuan := clampf(float(h.get("kemajuan", 0.0)), 0.0, 1.0)
	var indeks := -1
	for i in BLUEPRINT.size():
		if str(BLUEPRINT[i]["id"]) == jenis:
			indeks = i
			break
	if indeks >= 0:
		_bp_hologram = indeks
	_hologram_aktif = aktif
	_membina = membina
	_kemajuan = kemajuan if membina else 0.0
	if _hologram != null:
		if aktif and indeks >= 0:
			_hologram.texture = _muat_ikon(str(BLUEPRINT[indeks]["tekstur"]))
			_hologram.visible = true
		else:
			_hologram.visible = false
	if _bar != null:
		_bar.visible = membina
		_bar.value = kemajuan
	if _label_tap != null:
		_label_tap.visible = aktif and not membina and _jarak_hologram() <= JARAK_HOLOGRAM
	if _butang_batal != null:
		_butang_batal.visible = aktif and not membina
	_kemas_bunyi_craft()
	if _menu != null and _menu.visible:
		_segarkan_menu()

func factory_ralat(mesej: String) -> void:
	if mesej == "":
		return
	if mesej == MESEJ_KILANG_PENUH:
		if _amaran_penuh_berlaku:
			return
		if not _papar_amaran_kilang_penuh():
			return
		_amaran_penuh_berlaku = true
		_masa_mesej_penuh = Time.get_ticks_msec()
		return
	_mesej(mesej)

func _on_craft() -> void:
	if _tab_semasa != 0 or _membina or _hologram_aktif:
		return
	var bp: Dictionary = _bp()
	if _mp_klien_factory():
		NetworkManager.send({"type": "factory_craft", "x": global_position.x, "y": global_position.y,
			"jenis": str(bp["id"])})
		_mesej("Crafting %s..." % str(bp["nama"]))
		_segarkan_menu()
		return
	if not BahanBinaan.cukup_bahan(self, bp["kos"]):
		_segarkan_menu()
		return
	if not BahanBinaan.tolak_bahan(self, bp["kos"]):
		_segarkan_menu()
		return
	_bp_hologram = _indeks_bp
	_hologram.texture = _muat_ikon(str(bp["tekstur"]))
	_hologram_aktif = true
	_hologram.visible = true
	_masa_hologram = 0.0
	_bar.visible = false
	_bar.value = 0.0
	set_process(true)
	_segarkan_menu()
	_tutup_menu()
	_mesej("Hologram created. Tap it to build.")

## Batal hologram: bahan yang dibayar pada langkah Craft dipulangkan.
## Kerja bina yang sudah bermula tidak boleh dibatalkan.
func _batal_hologram() -> void:
	if not _hologram_aktif or _membina:
		return
	if _mp_klien_factory():
		NetworkManager.send({"type": "factory_hologram_batal", "x": global_position.x, "y": global_position.y})
		return
	_hologram_aktif = false
	_hologram.visible = false
	_bar.visible = false
	_kemajuan = 0.0
	if _label_tap != null:
		_label_tap.visible = false
	BahanBinaan.pulangkan_senarai(self, BLUEPRINT[_bp_hologram]["kos"], to_global(Vector2(0.0, 4.0)))
	Sfx.henti_craft_progres(self)
	_mesej("Hologram cancelled. Materials returned.")
	_segarkan_menu()

## Ketukan pada hologram: mula bina hanya bila pemain dekat dan tiada kapal
## lain di dalam kilang. Bahan TIDAK ditolak lagi (sudah dibayar pada Craft).
func _ketuk_hologram() -> void:
	if not _hologram_aktif or _membina:
		return
	if _mp_klien_factory():
		NetworkManager.send({"type": "factory_hologram_bina", "x": global_position.x, "y": global_position.y})
		return
	if _jarak_hologram() > JARAK_HOLOGRAM:
		_mesej("Move closer to the hologram to build.")
		return
	if _ada_kapal_dalam_kilang():
		_mesej("A ship is already in the factory")
		return
	_membina = true
	_kemajuan = 0.0
	_masa_bunyi = 0.0
	_bar.visible = true
	_bar.value = 0.0
	if _label_tap != null:
		_label_tap.visible = false
	set_process(true)
	Sfx.mainkan("klik", -7.0)
	_kemas_bunyi_craft()

## Gelung progres bina hanya semasa bar kemajuan bergerak.
func _kemas_bunyi_craft() -> void:
	if _membina:
		Sfx.mula_craft_progres(self)
	else:
		Sfx.henti_craft_progres(self)

func _process(delta: float) -> void:
	_kemas_bunyi_craft()
	if _hologram != null and _hologram.visible:
		_masa_hologram += delta
		_hologram.modulate.a = 0.4 + 0.2 * sin(_masa_hologram * 3.0)
	# MP: masa bina dan hasil kapal ditentukan server; klien hanya papar state.
	if _mp_klien_factory():
		return
	if not _membina:
		if _hologram == null or not _hologram.visible:
			set_process(false)
		return
	_kemajuan = clampf(_kemajuan + delta / MASA_BINA, 0.0, 1.0)
	if _bar != null:
		_bar.value = _kemajuan
	_masa_bunyi -= delta
	if _masa_bunyi <= 0.0:
		_masa_bunyi = SELA_BUNYI_KERJA
		Sfx.mainkan_di("bina", to_global(Vector2(0.0, 4.0)), -7.0)
	if _kemajuan >= 1.0:
		_selesai_bina()

func _selesai_bina() -> void:
	_membina = false
	_hologram_aktif = false
	Sfx.henti_craft_progres(self)
	_bar.visible = false
	_hologram.visible = false
	if _label_tap != null:
		_label_tap.visible = false
	# Bunyi siap sama untuk semua perabot (Craft/Repair/Scrap).
	Sfx.mainkan_dapat_item_ui()
	# MP: kapal dicipta oleh server melalui factory_hologram_bina; klien tidak
	# spawn kapal secara tempatan.
	if _mp_klien_factory():
		return
	var adegan := load(str(BLUEPRINT[_bp_hologram]["scene"])) as PackedScene
	if adegan == null:
		_mesej("Could not load the ship scene.")
		_segarkan_menu()
		return
	var induk: Node = get_parent()
	if induk == null:
		_mesej("Could not place the ship here.")
		_segarkan_menu()
		return
	var kapal := adegan.instantiate() as Node2D
	induk.add_child(kapal)
	kapal.global_position = to_global(Vector2(0.0, 4.0))
	_mesej("%s built." % str(BLUEPRINT[_bp_hologram]["nama"]))
	_segarkan_menu()

## Mesej ringkas di bawah skrin; hilang sendiri selepas 2.5 saat. Hanya mesej
## terbaru kekal (generasi dikira supaya mesej lama tidak memadam mesej baru).
func _mesej(teks: String) -> void:
	if _pesan == null:
		return
	# Mesej sama yang masih kelihatan tidak dilanjutkan masanya.
	if _kotak_pesan != null and _kotak_pesan.visible and _pesan.text == teks:
		return
	_gen_pesan += 1
	var gen: int = _gen_pesan
	_pesan.text = teks
	if _kotak_pesan != null:
		_kotak_pesan.visible = true
	await get_tree().create_timer(2.5).timeout
	if not is_instance_valid(self) or not is_inside_tree() or _kotak_pesan == null:
		return
	if gen == _gen_pesan:
		_kotak_pesan.visible = false

# ----------------------------------------------------------
# DEMOLISH
# ----------------------------------------------------------
func _on_demolish() -> void:
	DialogSahkan.tanya(self, "DEMOLISH", "Demolish Space Factory?", "Demolish", _roboh, "Cancel", true)

func _roboh() -> void:
	if _mp_klien_factory():
		NetworkManager.send({"type": "factory_demolish", "x": global_position.x, "y": global_position.y})
		return
	if not REPAIR.rosak(self):
		BahanBinaan.pulangkan(self)
	Sfx.mainkan_di("roboh_siap", global_position, -3.0)
	queue_free()

func _exit_tree() -> void:
	_gen_pesan += 1
	Sfx.henti_craft_progres(self)
	# MP: server yang pulangkan bahan hologram/kilang; klien jangan pulangkan
	# dua kali ke dalam beg tempatan.
	if _mp_klien_factory():
		return
	# Kilang dibuang (demolish atau tukar level) semasa hologram masih menunggu:
	# bahan yang sudah dibayar dipulangkan supaya pemain tidak rugi.
	if _hologram_aktif:
		_hologram_aktif = false
		BahanBinaan.pulangkan_senarai(self, BLUEPRINT[_bp_hologram]["kos"], global_position)

# Kos bina kilang, dipakai oleh BahanBinaan.pulangkan semasa demolish.
func kos_bina() -> Array:
	return [
		{"id": "item_0001", "nama": "Basic Iron Ore", "ikon": load("res://scene/Item/0001BasicIronOre/Image_959.png"), "scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn", "diperlukan": 20},
		{"id": "item_0003", "nama": "Raw Silica", "ikon": load("res://scene/Item/0003RawSilica/Image_495.png"), "scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn", "diperlukan": 10},
		{"id": "item_0009", "nama": "Steel", "ikon": load("res://scene/Item/0009Steel/Image_steel.png"), "scene_path": "res://scene/Item/0009Steel/Steel.tscn", "diperlukan": 10},
	]
